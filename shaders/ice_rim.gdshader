shader_type spatial;
render_mode depth_draw_opaque, cull_disabled, specular_schlick_ggx;
// Непрозрачная вертикальная кромка ледяного среза полыньи (без blend_mix — не просвечивает и не мерцает с водой).

uniform vec3 frost_color : source_color = vec3(0.88, 0.94, 1.0);

varying vec3 wpos;

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 15731.743);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash1(i), hash1(i + vec2(1.0, 0.0)), f.x),
		mix(hash1(i + vec2(0.0, 1.0)), hash1(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float u_w = wpos.x * 0.72 + wpos.z * 0.69;
	float strata = vnoise(vec2(u_w * 0.85, wpos.y * 5.2)) * 0.65 + vnoise(vec2(u_w * 2.4, wpos.y * 11.0)) * 0.35;
	float fissure = 1.0 - smoothstep(0.0, 0.09, abs(vnoise(vec2(u_w * 1.9, wpos.y * 2.8)) - 0.5));
	float lip = smoothstep(-0.08, 0.01, wpos.y);
	float waterline = 1.0 - smoothstep(-0.56, -0.34, wpos.y);
	vec3 cut_col = mix(vec3(0.08, 0.26, 0.38), vec3(0.42, 0.66, 0.78), strata);
	cut_col = mix(cut_col, vec3(0.76, 0.90, 0.98), fissure * 0.48);
	cut_col = mix(cut_col, frost_color, lip * 0.72);
	cut_col = mix(cut_col, vec3(0.02, 0.09, 0.14), waterline * 0.84);
	ALBEDO = cut_col;
	ROUGHNESS = mix(0.18, 0.74, lip * 0.85);
	SPECULAR = 0.50;
}
