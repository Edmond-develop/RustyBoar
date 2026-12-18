shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;
// Спокойная тёмная арктическая вода без полосатого мерцания:
//  * изотропная мелкая рябь с фазовым смещением (нет параллельных зебровых бликов);
//  * мягкий пасмурный блик и умеренная шероховатость;
//  * снизу из-под воды — светлое окно Снеллиуса.

uniform vec3 water_color : source_color = vec3(0.016, 0.058, 0.098);
uniform vec3 shallow_tint : source_color = vec3(0.055, 0.165, 0.235);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * 0.65;
	vec2 p = wpos.xz;

	// Мягкая вихревая рябь: взаимная модуляция фаз убирает линейные «ребра» волн
	float w1 = sin(p.x * 1.15 + cos(p.y * 0.92 + t * 0.85) * 1.4 + t * 0.95);
	float w2 = sin(p.y * 1.38 + cos(p.x * 1.07 - t * 0.72) * 1.4 - t * 1.10);
	float a3 = dot(p, vec2(2.35, -1.85)) + t * 1.65 + 0.6 * w1;
	float a4 = dot(p, vec2(-1.72, -2.55)) - t * 1.95 + 0.6 * w2;
	float a5 = dot(p, vec2(3.60, 2.95)) + t * 2.40 + 0.4 * sin(a3 * 0.6);

	float hc = (w1 + w2) * 0.24 + sin(a3) * 0.22 + sin(a4) * 0.18 + sin(a5) * 0.12;
	vec2 slope = vec2(cos(a3) * 2.35 - cos(a4) * 1.72 + cos(a5) * 3.60 * 0.6,
		-cos(a3) * 1.85 - cos(a4) * 2.55 + cos(a5) * 2.95 * 0.6) * 0.011;
	slope += vec2(cos(p.x * 1.15 + t * 0.95), cos(p.y * 1.38 - t * 1.10)) * 0.012;

	vec3 wn = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - wpos);
	float ndv = clamp(dot(wn, view_dir), 0.0, 1.0);
	float fresnel = 0.02 + 0.42 * pow(1.0 - ndv, 3.8);

	float crest = smoothstep(-0.45, 0.55, hc);
	vec3 deep_col = mix(water_color, shallow_tint, crest * 0.42);
	vec3 sky_refl = mix(vec3(0.28, 0.40, 0.50), vec3(0.56, 0.66, 0.75), crest * 0.35 + 0.3);

	ALBEDO = mix(deep_col, sky_refl, fresnel);
	ROUGHNESS = 0.24;
	SPECULAR = 0.34;
	ALPHA = clamp(0.88 + fresnel * 0.10, 0.0, 0.97);

	if (!FRONT_FACING) {
		float caust = smoothstep(0.15, 0.75, hc) * 0.14;
		ALBEDO = mix(vec3(0.18, 0.42, 0.48), vec3(0.46, 0.68, 0.74), ndv) + vec3(caust);
		EMISSION = vec3(0.05, 0.14, 0.17) + vec3(caust * 0.6);
		ROUGHNESS = 0.20;
		ALPHA = mix(0.42, 0.78, 1.0 - ndv);
	}
}
