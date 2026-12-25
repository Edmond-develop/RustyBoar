shader_type spatial;
uniform sampler2D alloy : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 paint : source_color;
uniform float metal;
uniform float finish;
uniform bool deck=false;
uniform bool bulkhead=false;
varying vec3 local;
varying vec3 axis;
void vertex(){
    local=VERTEX;
    axis=NORMAL;
}
// Analytic reflections of the low marker lamps. SSR cannot resolve subpixel
// strips at the bottom of the walls or emitters outside the camera frustum.
float glint(float dx, float width) {
    float x=dx/width;
    return exp(-x*x)+.16*exp(-abs(x)*.39);
}
vec3 runway(vec3 ray, float grain) {
    vec3 orange=vec3(1.,.275,.043);
    vec3 cool=vec3(.265,.556,1.);
    vec3 sum=vec3(0.);
    if (ray.z>.04) {
        vec3 hit=local+ray*((6.985-local.z)/ray.z);
        float w=.099+hit.y*.091;
        float x=mod(hit.x+1.1655,2.331)-1.1655;
        sum+=mix(cool,orange,smoothstep(-1.22,-1.09,hit.x))
             *glint(abs(x)-.554,w)*exp(-abs(hit.y-.193)*1.69)*(1.-smoothstep(3.21,3.55,abs(hit.x)));
    }
    if (abs(ray.x)>.04) {
        float side=sign(ray.x);
        vec3 hit=local+ray*((side*3.446-local.x)/ray.x);
        float spacing=side>0.?2.09:1.773;
        float center=side>0.?3.64:4.51;
        float x=mod(hit.z-center+spacing*.5,spacing)-spacing*.5;
        sum+=(side>0.?orange:cool)*glint(x,.084+.063*hit.y)*exp(-abs(hit.y-.49)*1.194)
             *smoothstep(.41,1.56,hit.z)*(1.-smoothstep(6.88,7.23,hit.z));
    }
    return sum*(.265+1.47*grain);
}
void fragment(){
    if(bulkhead && local.z>7.72 && abs(local.x)<3.18 && local.y>0. && local.y<4.24) discard;
    vec3 w=pow(abs(axis),vec3(6.));
    w/=max(dot(w,vec3(1.)),.001);
    vec3 p=local*.64;
    vec3 a=texture(alloy,p.zy).rgb;
    vec3 b=texture(alloy,p.xz).rgb;
    vec3 c=texture(alloy,p.xy).rgb;
    float grain=dot(w,vec3(a.r,b.r,c.r));
    vec3 grad=w.x*vec3(0.,a.b-.5,a.g-.5)+w.y*vec3(b.g-.5,0.,b.b-.5)+w.z*vec3(c.gb-.5,0.);
    NORMAL=normalize(NORMAL+.48*(VIEW_MATRIX*MODEL_MATRIX*vec4(grad,0.)).xyz);
    if (deck && axis.y>.97) {
        vec3 eye=(transpose(VIEW_MATRIX*MODEL_MATRIX)*vec4(VIEW,0.)).xyz;
        vec3 normal=normalize(axis+grad*.407);
        EMISSION=runway(reflect(-eye,normal),grain);
    }
    float scuff=smoothstep(.71,.97,grain);
    ALBEDO=mix(paint*(.78+.39*grain),vec3(.23,.24,.25),.28*scuff);
    METALLIC=metal;
    ROUGHNESS=clamp(finish+.25*(grain-.38)+.12*scuff,.17,.91);
}
