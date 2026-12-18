shader_type spatial;
render_mode cull_disabled;
// Шаг 141: валун (текстуры Poly Haven) со снегом на всём, что смотрит вверх, и инеем в складках
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform int rough_channel = 1;          // ARM: зелёный — шероховатость; отдельная карта — красный
uniform vec3 tint : source_color = vec3(0.92, 0.94, 1.0);
uniform vec3 snow_col : source_color = vec3(0.93, 0.96, 1.0);
uniform float snow_amount = 0.55;       // 0 — без снега, 1 — сугроб
uniform float uv_scale = 1.0;
// Обвал: снежная корка фиксирована на вращающейся глыбе.
uniform bool rolling = false;
uniform bool carved = false;
varying vec3 wn;
varying vec3 wp;

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wn = rolling ? NORMAL : normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = rolling ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 rock = texture(albedo_tex, uv).rgb * tint;
	vec4 rt = texture(rough_tex, uv);
	float rough = rough_channel == 1 ? rt.g : rt.r;
	float nz = n2(wp.xz * 1.7) * 0.6 + n2(wp.xz * 5.0) * 0.4;
	float up = wn.y + (nz - 0.5) * 0.35;
	float has_snow = clamp(snow_amount * 4.0, 0.0, 1.0);
	float snow = smoothstep(0.62 - snow_amount * 0.45, 0.8 - snow_amount * 0.4, up) * has_snow;
	// у самого льда — тонкая кромка инея (только на уровне озера, не в глубоком ущелье)
	if (!rolling) snow = max(snow, (1.0 - smoothstep(0.0, 0.25, abs(wp.y - 0.05))) * 0.35 * has_snow);
	if (rolling) {
		float cut = smoothstep(0.03, 0.28, dot(rock, vec3(0.3, 0.5, 0.2)));
		rock *= mix(vec3(0.68, 0.78, 0.92), vec3(1.34, 1.21, 1.13), cut);
		snow *= 0.65 + 0.35 * nz;
	}
	if (carved) {
		// В новых моделях затемнение трещин запечено в цвет вершин.
		rock *= mix(vec3(0.11, 0.15, 0.21), vec3(1.0), COLOR.r);
		float frost = smoothstep(0.36, 0.72, nz + (1.0 - COLOR.r) * 0.24);
		snow = max(snow, 0.34 * frost) * smoothstep(0.08, 0.82, COLOR.r);
	}
	ALBEDO = mix(rock, snow_col, snow);
	ROUGHNESS = mix(rough, 0.82, snow);
	NORMAL_MAP = mix(texture(normal_tex, uv).rgb, vec3(0.5, 0.5, 1.0), snow * 0.8);
	SPECULAR = mix(0.4, 0.25, snow);
}
