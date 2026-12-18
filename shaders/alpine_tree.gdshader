shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 local;
void vertex() {
	local = VERTEX;
}
void fragment() {
	// На коре вытягиваем рисунок по стволу. На хвое разбиваем сплошной
	// цвет веток, оставляя ровные светлые подушки снега.
	float bark = step(COLOR.g * 1.35, COLOR.r);
	vec2 needle_uv = local.xz * 1.6 + local.y * vec2(0.7, -1.9);
	vec2 trunk_uv = vec2((local.x + local.z * 0.71) * 4.0, local.y * 0.32);
	vec3 sample_col = texture(grain, mix(needle_uv, trunk_uv, bark)).rgb;
	float tone = clamp(dot(sample_col, vec3(1.3, 2.1, 1.2)), 0.35, 1.8);
	ALBEDO = COLOR.rgb * mix(tone, 1.0, smoothstep(0.15, 0.54, COLOR.b));
	ROUGHNESS = 0.94;
	SPECULAR = 0.16;
}
