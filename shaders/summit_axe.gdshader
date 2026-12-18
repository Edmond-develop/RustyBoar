shader_type spatial;
// Линейный цвет хранится в вершинах. UV задаёт металличность и шероховатость.
varying vec3 local;
void vertex() {
	local = VERTEX;
}
void fragment() {
	vec3 cell = floor(local * vec3(820.0, 660.0, 260.0));
	vec3 q = fract(cell * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + 19.19);
	float grain = fract((q.x + q.y) * q.z) - 0.5;
	float rim = 1.0 - clamp(dot(NORMAL,VIEW),0.0,1.0);
	ALBEDO = COLOR.rgb * (0.98 + grain*0.054);
	METALLIC = UV.x;
	ROUGHNESS = UV.y + grain*0.095;
	EMISSION = COLOR.rgb * (0.045 + 0.13*rim*rim);
}
