shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, cull_back, shadows_disabled;
uniform vec3 contact = vec3(1.,0.,0.);
varying vec3 radial;
void vertex() {
	radial = normalize((MODEL_MATRIX * vec4(VERTEX,0.)).xyz);
}
void fragment() {
	float r = distance(normalize(radial),contact);
	float ring = fract(r*3.1-TIME*2.);
	float edge = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
	float pulse = (1.-smoothstep(.0,.08,ring))*exp(-r*2.8);
	ALBEDO = vec3(1.,.31,.04)*(exp(-r*8.)*2.+pulse)+vec3(.04,.51,.93)*edge*.52;
	ALPHA = 1.;
}
