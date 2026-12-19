shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, cull_back;
uniform sampler2D noise_tex : repeat_enable;
varying float distance_from_nozzle;

void vertex() {
	distance_from_nozzle = .5 - VERTEX.y;
}

void fragment() {
	float t = distance_from_nozzle;
	float eddy = texture(noise_tex, vec2(UV.x * 4., t - TIME * 2.4)).r;
	float envelope = 1. - smoothstep(.03, 1., t + .18 * (eddy - .5));
	float falloff = smoothstep(.03, .87, dot(VIEW, NORMAL));
	float wave = .89 + .11 * cos(29. * t - TIME * 8.);
	float core = falloff * envelope;
	ALBEDO = mix(vec3(.006,.11,1.),vec3(.09,1.05,2.4), core * core);
	ALPHA = envelope * (.09 + falloff) * wave * (.78 + eddy * .53);
}
