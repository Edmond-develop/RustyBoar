shader_type spatial;
render_mode unshaded,fog_disabled,cull_disabled,blend_add,depth_draw_never;
uniform sampler2D noise_tex : repeat_enable;
uniform float burn = 0.;
void fragment(){
	float l=UV.y;
	float noise=texture(noise_tex,vec2(UV.x*4.,l-TIME*1.65)).r;
	ALBEDO=mix(vec3(.2,.62,1.),vec3(1.,.18,.023),burn)*(2.+noise*2.);
	ALPHA=(1.-smoothstep(.05,.94,l+.16*(noise-.5)))*(.23+.6*noise);
}
