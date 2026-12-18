shader_type spatial;
render_mode cull_disabled;

void vertex() {
	float t = TIME * 5.2 + VERTEX.x * 0.42 - UV.x * 5.1;
	VERTEX.z += UV.x * (0.12 * sin(t) + 0.047 * sin(2.4 * t));
	VERTEX.y += UV.x * (0.042 * cos(1.6 * t) - 0.10);
}
void fragment() {
	float tape = step(0.22, UV.x) - step(0.34, UV.x);
	vec3 cloth = mix(vec3(0.62, 0.034, 0.007), vec3(0.95, 0.8, 0.48), tape);
	ALBEDO = cloth;
	ROUGHNESS = 0.89;
	EMISSION = cloth * (0.16 + 0.45 * tape);
}
