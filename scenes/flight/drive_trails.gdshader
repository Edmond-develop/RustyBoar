shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;

uniform float phase;
uniform float force;
varying float strength;

void vertex() {
	float t = fract(phase - VERTEX.z);
	float seed = fract(VERTEX.x * 17.73);
	vec2 tangent = normalize(vec2(-VERTEX.y, VERTEX.x));
	VERTEX.xy += tangent * (UV.x - .5) * (.034 + seed * .084);
	VERTEX.z = mix(-86., -7., t) - UV.y * (.7 + force * (3. + seed * 6.));
	strength = smoothstep(.02,.24,t) * (1.-smoothstep(.85,1.,t)) * (.3+.7*seed);
}

void fragment() {
	float band = 1.-abs(UV.x*2.-1.);
	ALBEDO = mix(vec3(1.38,1.9,2.4),vec3(.11,.49,1.2),UV.y);
	ALPHA = strength * band * (1.-UV.y) * force * .84;
}
