shader_type spatial;
render_mode cull_disabled;
uniform sampler2D alloy: repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D ash: repeat_enable,filter_linear_mipmap;
uniform float severity = 0.0;
uniform float side = 1.0;
uniform float bay_z = -5.62;
uniform float progress = 0.0;
uniform float heat = 0.0;
uniform bool frame = false;
uniform vec3 strike = vec3(0.);
varying vec3 p;
varying vec3 axis;
varying float strain;

void vertex(){
    p=VERTEX;
    axis=NORMAL;
    vec3 q=vec3(p.x*side,p.yz);
    float stress=severity*(1.-smoothstep(.15,.88,progress));
    // Buckle the leading edges away from the impulse, leaving the spars intact.
    float wing=smoothstep(8.35,11.67,q.x)*smoothstep(2.,6.,q.z);
    float fin=smoothstep(4.2,7.2,q.y)*smoothstep(5.8,6.6,q.x)*smoothstep(5.,7.,q.z);
    float prow=smoothstep(7.5,11.6,-q.z)*smoothstep(-2.,2.,q.x);
    float crease=sin(q.x*4.+q.z*7.)*.13;
    strain=smoothstep(1.4,4.,stress)*(wing+fin+prow);
    VERTEX.y-=strain*(.18+crease+.63*wing);
    VERTEX.x+=side*strain*(.94*fin+.13*crease);
}

float sphere(vec3 d,vec3 r){ return length(d/r); }
void fragment(){
    // Through passage in place of the centre nozzle.
    if(p.z>7.75 && p.z<8.53 && abs(p.x)<3.18 && p.y>-.025 && p.y<4.24) discard;
    if(p.z>7.75 && abs(p.x)<1.83 && p.y>-.025 && p.y<3.61) discard;
    vec3 n=normalize(axis);
    vec3 w=pow(abs(n),vec3(5.));
    w/=max(.001,dot(w,vec3(1.)));
    vec3 a=texture(alloy,p.zy*.53).rgb;
    vec3 b=texture(alloy,p.xz*.53).rgb;
    vec3 c=texture(alloy,p.xy*.53).rgb;
    float grain=dot(w,vec3(a.r,b.r,c.r));
    vec3 grad=w.x*vec3(0.,a.b-.5,a.g-.5)+w.y*vec3(b.g-.5,0.,b.b-.5)+w.z*vec3(c.gb-.5,0.);
    vec3 base=pow(COLOR.rgb,vec3(2.2));
    vec3 q=vec3(p.x*side,p.yz);
    float metal=UV.x;
    float polish=smoothstep(.69,.94,grain);
    vec2 tiled=p.zy*w.x+p.xz*w.y+p.xy*w.z;
    float grime=texture(ash,tiled*.89).r;
    float scuff=smoothstep(.64,.83,grime+.25*(grain-.5));
    float speck=smoothstep(.67,.91,texture(ash,tiled*10.4).r);
    base*=.91+.18*grime;
    base=mix(base,vec3(.045,.037,.036),scuff*speck*.71);
    ALBEDO=mix(base*(.79+.41*grain),vec3(.31,.28,.26),polish*.48);
    NORMAL=normalize((FRONT_FACING?NORMAL:-NORMAL)+.39*mat3(VIEW_MATRIX*MODEL_MATRIX)*grad);
    METALLIC=min(.85,metal);
    ROUGHNESS=clamp(.555-metal*.31+.24*(grain-.5),.19,.71);
    // Cold reflected sky and worn edges of the satin clear coat.
    float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
    EMISSION=(base*.092+vec3(.008,.009,.013))*(1.+n.y*.38)+rim*vec3(.056,.076,.106);
    if(metal>1.5) EMISSION=base*metal*.56;
    if(severity>0.){
        float s=severity*(1.-smoothstep(.15,.9,progress));
        float aft=step(-2.,bay_z);
        float bow=step(bay_z,-4.);
        float dent=sphere(q-vec3(5.86,.13,bay_z),vec3(.32,.43,.83));
        float nose=sphere(q-vec3(2.04,-.23,-11.25),vec3(1.36,1.42,1.51));
        float pod=sphere(q-vec3(7.98,1.91,1.82+aft*3.86),vec3(1.03,1.43,2.4));
        float wing=sphere(q-vec3(10.,.15,5.47),vec3(1.18,.74,1.13));
        float stub=sphere(q-vec3(7.72,-.53,-5.27),vec3(.72,.85,.67));
        float keel=sphere(q-vec3(6.78,6.57,8.52),vec3(1.36,1.31,1.67));
        float hit=length((p-strike)*vec3(.79,1.,.79));
        float d=min(dent-.25*s,hit-.31*s);
        d=min(d,min(pod+.51-.31*s-.24*aft,nose+.47-.38*s-.27*bow));
        d=min(d,min(wing+.32-.34*s,stub+.58-.39*s));
        d=min(d,keel+1.79-.81*s);
        d=min(d,sphere(q-vec3(3.21,.2,-8.93),vec3(3.13,1.34,2.17))+2.37-.91*s);
        d=min(d,sphere(q-vec3(8.13,1.74,5.64),vec3(.94,1.35,3.15))+1.59-.67*s);
        vec2 st=q.zy+vec2(q.x*.62,-q.x*.47);
        float soot=texture(ash,st*.83).r;
        float chips=texture(ash,st*4.32).r;
        float ragged=d+(soot-.5)*.81+(chips-.5)*.27+(grain-.5)*.19;
        float scar=1.-smoothstep(.01,.47,ragged);
        // The seam mesh supplies the opening and closes it from one end.
        bool weld_zone=abs(q.z-bay_z)<.87 && abs(q.y-.14)<.51 && abs(q.x-5.86)<.42;
        if(!frame && !weld_zone && s>1.05 && ragged<-.09) discard;
        float edge=(1.-smoothstep(.012,.065,abs(ragged+.07)))*step(1.05,s);
        float worn=smoothstep(.0,.62,s)*scar*(frame?.43:1.);
        ALBEDO=mix(ALBEDO,vec3(.019,.012,.014)*(.3+1.8*grain),worn);
        ALBEDO+=edge*vec3(.33,.31,.29)*chips;
        EMISSION*=1.-worn;
        EMISSION+=vec3(1.18,.18,.018)*heat*(edge*.31+float(frame)*scar*.011)*soot*(.86+.14*sin(TIME*19.+q.x*5.));
        // The torn pressure frame glows locally around the sheared bow.
        float hot=1.-smoothstep(.15,2.1,length(q-vec3(3.43,-.11,-8.94)));
        EMISSION+=vec3(4.2,.81,.062)*hot*heat*smoothstep(2.6,4.,s)
                *(edge+float(frame)*scar)*(.3+chips)*(.84+.16*sin(TIME*24.+q.z));
        ROUGHNESS=mix(ROUGHNESS,.91,worn*(1.-edge));
        METALLIC=mix(METALLIC,.16,worn*(1.-edge));
        // Fresh parallel scoring on a grazing strike.
        float line=abs(st.y+.39*st.x-.39*bay_z+.042*(chips-.5));
        float scratch=(1.-smoothstep(.004,.012,abs(mod(line,.12)-.06)))*scar;
        ALBEDO+=vec3(.35,.33,.31)*scratch*(1.-smoothstep(.8,1.8,s))*grain;
    }
}
