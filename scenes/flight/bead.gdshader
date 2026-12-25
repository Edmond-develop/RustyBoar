shader_type spatial;
render_mode cull_disabled;
uniform float front;
uniform float glow;
uniform float leak;
uniform float reseat;

void fragment(){
    float u=abs(2.*UV.y-1.);
    float d=front-UV.x;
    float ripple=.5+.5*cos(592.*UV.x+6.*u*u);
    float gap=(1.-smoothstep(.0,.027,abs(UV.x-leak)))*(1.-reseat);
    float seam=smoothstep(-.006,.002,d)*(1.-smoothstep(.48,.98,u+.19*ripple));
    ALBEDO=mix(vec3(.016,.01,.012),vec3(.32,.33,.36)*(.52+.48*ripple),seam*(1.-gap));
    METALLIC=.69;
    ROUGHNESS=.39+.23*u;
    EMISSION=vec3(3.9,.51,.034)*(seam*glow*exp(-abs(d)*26.)+.41*gap);
}
