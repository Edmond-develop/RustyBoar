shader_type spatial;
render_mode unshaded,fog_disabled,cull_disabled,blend_add,depth_draw_never;
uniform sampler2D noise_tex : repeat_enable;
uniform float burn = 0.;
void fragment(){
	float l=clamp(UV.y*2.,0.,1.);
	float noise=texture(noise_tex,vec2(UV.x*4.,l-TIME*1.65)).r;
	ALBEDO=mix(vec3(.2,.62,1.),vec3(1.,.18,.023),burn)*(.88+noise*1.42);
	ALPHA=(1.-smoothstep(.05,.94,l+.16*(noise-.5)))*(.23+.49*noise)*(.83+.17*cos(l*26.-TIME*3.));
}
