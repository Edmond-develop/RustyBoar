shader_type spatial;
render_mode cull_back, depth_draw_never;
uniform sampler2D alloy:repeat_enable;
uniform float severity = 0.;
uniform float side = 1.;
uniform float progress = 0.;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
    float f=pow(1.-abs(dot(NORMAL,VIEW)),3.);
    vec2 uv=vec2(p.z+p.x*.18,p.y);
    float g=texture(alloy,uv*.63).r;
    float glint=smoothstep(.96,1.,sin(uv.x*2.1+uv.y*2.7));
    vec2 d=vec2(p.z+5.73,p.y-2.58);
    float a=atan(d.y,d.x);
    float r=length(d);
    float k=severity*(1.-smoothstep(.18,.8,progress));
    float crack=1.-smoothstep(.005,.027,abs(sin(a*6.5+.7*sin(a*11.)+r*1.6+.17*g))*r);
    crack*=smoothstep(2.18,2.99,k)*(1.-smoothstep(.09,.93,r))*step(4.8,p.x*side);
    if(k>3.36 && p.x*side>4.8 && r<(.58+.23*g)*(k-3.36)) discard;
    ALBEDO=vec3(.026,.043,.066)+vec3(.08,.14,.21)*f;
    EMISSION=vec3(.013,.023,.032)+glint*.021+crack*.42;
    ROUGHNESS=.19;
    ALPHA=clamp(.56+.31*f+.07*g+crack,.0,.98);
}
