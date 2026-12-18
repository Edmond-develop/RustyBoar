shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float span;
uniform float power;
uniform bool first_person;
void fragment() {
	float x = (UV.x-.5)*2.;
	float s = UV.y * span;
	float t = TIME*19.;
	float phase = s*8.0-t;
	float d = abs(x);
	float hot = exp(-d*d*135.);
	float haze = exp(-d*d*7.)*.29 + exp(-d*d*27.)*.6;
	float twist = .32*sin(phase)+.05*sin(s*15.-t*1.6);
	float arcs = exp(-pow(abs(d-abs(twist))*25.,2.))*(.45+.32*cos(phase));
	float pulse = pow(max(.0,cos(s*4.2-t*1.8)),12.);
	float muzzle = smoothstep(0.,first_person ? .78 : .085,s);
	float end = smoothstep(0.,.04,span-s);
	vec3 ice = vec3(.034,.49,1.);
	ALBEDO = vec3(1.,1.55,1.8)*hot*1.75 + ice*(haze*(1.15+pulse)+arcs)
		+ vec3(.22,.84,1.)*exp(-d*d*45.)*.6;
	ALPHA = power*muzzle*end*(1.-smoothstep(.76,1.,d));
}
