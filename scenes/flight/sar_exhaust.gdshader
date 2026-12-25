shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, blend_add, depth_draw_never;
uniform sampler2D noise_tex : repeat_enable;
varying float distance_from_nozzle;
void vertex(){
    distance_from_nozzle=clamp(.5-VERTEX.y,0.,1.);
}
void fragment(){
    float t=distance_from_nozzle;
    float n=texture(noise_tex,vec2(UV.x*3.,t-TIME*1.87)).r;
    float pulse=.87+.13*cos(t*34.-TIME*5.);
    ALBEDO=mix(vec3(2.35,3.54,5.),vec3(.21,.49,2.5),smoothstep(.03,.61,t));
    ALPHA=(1.-smoothstep(.08,.98,t+.13*(n-.5)))*(.3+.45*n)*pulse;
}
