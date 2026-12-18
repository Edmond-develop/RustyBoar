shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// Оптимизированный шейдер северных снежных зон, пропасти Снежной горы, Лавинной долины и Пика:
// 8 сэмплеров вместо 14, без ветвлений луга/почвы/углей, быстрый хэш без sin(), ранний выход на чистых скалах.

uniform sampler2D snow_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_nrm : filter_linear_mipmap, repeat_enable;
uniform sampler2D snow2_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow2_nrm : filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_nrm : filter_linear_mipmap, repeat_enable;
uniform sampler2D hill_rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D hill_rock_nrm : filter_linear_mipmap, repeat_enable;

uniform float snow2_on = 0.0;
uniform float cliff_on = 0.0;
uniform float hill_rock_on = 0.0;
uniform float ground_scale = 0.3;
uniform float normal_strength = 1.1;

uniform vec3 snow_tint : source_color = vec3(0.72, 0.75, 0.82);
uniform vec3 ice_color : source_color = vec3(0.42, 0.7, 0.92);
uniform float sparkle_amount = 1.6;
uniform vec4 ice_wall_rect = vec4(0.0, 0.0, 0.0, 0.0);
uniform float peak_z = -4320.0;
uniform vec4 granite_rect = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 valley_rect = vec4(0.0, 0.0, 0.0, 0.0);

// Следы лавин в координатах склона. Маска остаётся на самом рельефе при смене LOD.
uniform int runout_count = 0;
uniform vec4 runouts[10]; // верх и низ по X, центр по Z, ширина
varying vec2 drift_mask;
varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 tex2_fast(sampler2D t, vec2 p, float detail_lod) {
	vec3 a = texture(t, p).rgb;
	if (detail_lod < 0.05) {
		return a * (0.88 + 0.24 * vnoise(p * 0.11));
	}
	vec3 b = texture(t, p * 0.27 + vec2(0.37, 0.71)).rgb;
	return mix(a, b, 0.35 * detail_lod) * (0.85 + 0.3 * vnoise(p * 0.11));
}

vec2 nrm2_fast(sampler2D t, vec2 p, float detail_lod) {
	vec2 a = texture(t, p).rg * 2.0 - 1.0;
	if (detail_lod < 0.08) {
		return a;
	}
	vec2 b = texture(t, p * 0.27 + vec2(0.37, 0.71)).rg * 2.0 - 1.0;
	return a + b * (0.5 * detail_lod);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	drift_mask = vec2(0.0);
	if (runout_count > 0 && world_pos.z > valley_rect.y && world_pos.z < valley_rect.w && abs(world_pos.x) < 510.0) {
		for (int i = 0; i < runout_count; i++) {
			vec4 path = runouts[i];
			float t = (world_pos.x - path.x) / (path.y - path.x);
			float edge = abs(world_pos.z - path.z) / (path.w * (0.36 + 0.22 * clamp(t, 0.0, 1.0)));
			float ends = smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.84, 1.0, t));
			drift_mask = max(drift_mask, ends * vec2(1.0 - smoothstep(0.43, 0.87, edge),
				1.0 - smoothstep(0.0, 0.24, abs(edge - 0.76))));
		}
	}
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 N = normalize(world_normal);
	if (!FRONT_FACING) {
		N = -N;
	}
	float cam_dist = length(CAMERA_POSITION_WORLD - world_pos);
	float n_lod = 1.0 - smoothstep(80.0, 220.0, cam_dist);
	float cliff_nlod = 1.0 - smoothstep(120.0, 360.0, cam_dist);
	float slope = 1.0 - N.y;

	vec3 an = abs(N);
	// Двухосевая проекция (основная стена X/Z + верхняя плоскость) — минимум выборок
	float side_z = step(an.x, an.z);
	vec2 uv_side = mix(world_pos.zy, world_pos.xy, side_z);
	float w_up = pow(an.y, 4.0);
	float n = vnoise((world_pos.xz + world_pos.y * vec2(0.41, -0.73)) * 0.14);
	float big = vnoise(world_pos.xz * 0.035);

	float rock = smoothstep(0.30, 0.48, slope + (n - 0.5) * 0.12);
	float deep = smoothstep(-2.0, -12.0, world_pos.y);
	float in_val = smoothstep(valley_rect.x - 30.0, valley_rect.x, world_pos.x) * smoothstep(valley_rect.z + 30.0, valley_rect.z, world_pos.x)
		* smoothstep(valley_rect.y - 25.0, valley_rect.y + 15.0, world_pos.z) * smoothstep(valley_rect.w + 25.0, valley_rect.w - 15.0, world_pos.z);
	float alp_peak = smoothstep(peak_z + 30.0, peak_z - 30.0, world_pos.z);
	float in_gr = smoothstep(granite_rect.x - 120.0, granite_rect.x + 80.0, world_pos.x) * smoothstep(granite_rect.z + 120.0, granite_rect.z - 80.0, world_pos.x)
		* smoothstep(granite_rect.y - 55.0, granite_rect.y + 45.0, world_pos.z) * smoothstep(granite_rect.w + 70.0, granite_rect.w - 50.0, world_pos.z);
	float alp = max(alp_peak, max(in_gr, in_val));

	float n_tri = 0.5;
	float wall_band = 0.0;
	if (alp > 0.001) {
		n_tri = mix(vnoise(uv_side * 0.045), vnoise(world_pos.xz * 0.045), w_up);
		if (in_gr > 0.001) {
			float edge_jit = (n_tri - 0.5) * 28.0;
			wall_band = in_gr * smoothstep(-62.0 + edge_jit, -36.0 + edge_jit, world_pos.y)
				* (1.0 - smoothstep(480.0 + edge_jit, 680.0 + edge_jit, world_pos.y));
			rock = max(rock, wall_band * smoothstep(0.08, 0.24, slope + (n_tri - 0.5) * 0.09));
		}
		// Объёмные выходы альпийского гранита по склонам и рёбрам боковых гор Снежной горы (без монохромных белых плоскостей)
		float flank_ridge = smoothstep(240.0, 520.0, abs(world_pos.x)) * smoothstep(140.0, 290.0, world_pos.y)
			* smoothstep(420.0, 120.0, world_pos.z) * smoothstep(-2320.0, -1800.0, world_pos.z);
		float rib_pat = vnoise(world_pos.xz * 0.022 + vec2(n_tri * 1.6, -n_tri));
		float crest_rock = smoothstep(0.032, 0.11, slope + (rib_pat - 0.34) * 0.14);
		rock = max(rock, flank_ridge * crest_rock);
		wall_band = max(wall_band, flank_ridge);
	}

	// --- Скалы ---
	vec3 rock_col = vec3(0.42);
	vec3 rock_pert = vec3(0.0);
	if (rock > 0.001) {
		float mac_v = mix(vnoise(uv_side * 0.017 + 4.1), vnoise(world_pos.xz * 0.017), w_up);
		vec2 uv_base = uv_side;

		if (wall_band > 0.5 && hill_rock_on > 0.5) {
			// Стена Снежной горы: колотый альпийский гранит без горизонтальных полос
			vec2 ua = vec2(uv_base.x * 0.86 - uv_base.y * 0.34, uv_base.y * 0.88 + uv_base.x * 0.34) * 0.085 + (mac_v - 0.5) * 0.28;
			vec3 hc = texture(hill_rock_tex, ua).rgb;
			float rock_tone = smoothstep(0.18, 0.78, dot(hc, vec3(0.33)));
			hc = mix(hc * 0.72, hc * 1.12, rock_tone);
			vec2 ub = vec2(0.0);
			if (n_lod > 0.05) {
				ub = vec2(uv_base.x * 0.64 + uv_base.y * 0.52, uv_base.y * 0.72 - uv_base.x * 0.48) * 0.39 - (mac_v - 0.5) * 0.45;
				hc = mix(hc, texture(hill_rock_tex, ub).rgb, 0.46 * n_lod);
			}
			float hc_l = dot(hc, vec3(0.33, 0.47, 0.20));
			float crack_m = smoothstep(0.045, 0.27, hc_l);
			vec3 alpine = mix(vec3(0.035, 0.05, 0.075), vec3(0.26, 0.31, 0.36), crack_m);
			alpine = mix(alpine, hc * vec3(0.67, 1.08, 1.82), 0.46);
			float strata = smoothstep(0.23, 0.76, mac_v * 0.58 + n_tri * 0.42);
			float blot = mix(vnoise(uv_side * 0.031 + 2.7), vnoise(world_pos.xz * 0.031), w_up);
			alpine *= mix(0.88, 1.05, strata) * mix(0.68, 1.15, blot);
			// На выступах гранита остаются языки фирна.
			float ledge = smoothstep(0.54, 0.75, N.y + (crack_m - 0.5) * 0.23 + (blot - 0.5) * 0.18);
			alpine = mix(alpine, snow_tint * (0.52 + 0.32 * hc_l), ledge);
			rock_col = alpine;
			if (cliff_nlod > 0.04) {
				vec2 hnm = texture(hill_rock_nrm, ua).rg * 2.0 - 1.0;
				if (n_lod > 0.08) {
					hnm = mix(hnm, texture(hill_rock_nrm, ub).rg * 2.0 - 1.0, 0.45 * n_lod);
				}
				rock_pert = mix(vec3(0.0, hnm.y, hnm.x), vec3(hnm.x, hnm.y, 0.0), side_z) * (0.95 * cliff_nlod);
			}
		} else {
			// Лавинная долина, Пик и ледовые каньоны
			vec2 ruv = uv_base * mix(0.081, 0.065, in_val) + (mac_v - 0.5) * 0.41;
			vec3 c1 = cliff_on > 0.5 ? texture(cliff_tex, ruv).rgb : vec3(0.42);
			if (cliff_on > 0.5 && n_lod > 0.06) {
				vec2 ruv2 = vec2(uv_base.x * 0.79 - uv_base.y * 0.61, uv_base.y * 0.92 + uv_base.x * 0.39) * 0.36 - (mac_v - 0.5) * 0.7;
				c1 = mix(c1, texture(cliff_tex, ruv2).rgb, 0.45 * n_lod);
			}
			float in_ice = step(ice_wall_rect.x, world_pos.x) * step(world_pos.x, ice_wall_rect.z)
				* step(ice_wall_rect.y, world_pos.z) * step(world_pos.z, ice_wall_rect.w);
			if (in_ice > 0.5) {
				float st_ice = sin(world_pos.y * 0.9 + big * 6.0) * 0.5 + 0.5;
				float vein = 1.0 - smoothstep(0.0, 0.04, abs(vnoise(world_pos.xz * 0.21 + world_pos.y * 0.13) - 0.5));
				c1 = mix(mix(vec3(0.07, 0.24, 0.42), vec3(0.36, 0.64, 0.84), st_ice * 0.65 + n * 0.35), vec3(0.8, 0.93, 1.0), vein * 0.22);
			} else if (alp > 0.001) {
				float crevice = smoothstep(0.075, 0.48, c1.r * 0.62 + mac_v * 0.38);
				vec3 dark_cr = mix(vec3(0.14, 0.18, 0.25), vec3(0.32, 0.36, 0.46), in_val);
				c1 *= mix(dark_cr, vec3(0.95, 0.96, 1.0), crevice);
				float lum = dot(c1, vec3(0.3, 0.5, 0.2));
				vec3 tone = mix(vec3(0.72, 0.76, 0.84), vec3(0.56, 0.61, 0.69), in_val);
				c1 = mix(vec3(lum), c1, 0.24) * tone;
				float strata = smoothstep(0.23, 0.76, mac_v * 0.58 + n_tri * 0.42);
				float blot = mix(vnoise(uv_side * 0.031 + 2.7), vnoise(world_pos.xz * 0.031), w_up);
				c1 *= mix(0.66, 1.16, strata) * mix(0.68, 1.15, blot);
				float stain = smoothstep(0.54, 0.80, vnoise(uv_base * 0.048 + 11.0));
				c1 = mix(c1, c1 * vec3(0.84, 0.62, 0.44), stain * 0.42);
				float steep = smoothstep(0.30, 0.82, slope);
				float streak = smoothstep(0.64, 0.86, vnoise(vec2(world_pos.x * 0.08 + world_pos.y * 0.03, world_pos.y * 0.025 + world_pos.z * 0.06)));
				c1 = mix(c1, vec3(0.70, 0.82, 0.96), streak * steep * 0.35);
				float hi = smoothstep(180.0, 620.0, world_pos.y) * alp_peak;
				float cn = n_tri * 0.72 + blot * 0.28;
				float cling_min = mix(0.60, 0.54, hi);
				float cling = smoothstep(cling_min, cling_min + 0.12, N.y + (cn - 0.5) * 0.25);
				rock *= 1.0 - cling * 0.90 * alp;
			}
			rock_col = c1;
			if (cliff_on > 0.5 && cliff_nlod > 0.04) {
				vec2 cnm = texture(cliff_nrm, ruv).rg * 2.0 - 1.0;
				rock_pert = mix(vec3(0.0, cnm.y, cnm.x), vec3(cnm.x, cnm.y, 0.0), side_z) * (0.92 * cliff_nlod);
			}
		}
	}

	// --- Снег (пропускаем полностью на чистых скалах) ---
	vec3 ground = rock_col;
	vec2 ground_n = vec2(0.0);
	if (rock < 0.995) {
		vec2 gp = world_pos.xz * (ground_scale * 0.8);
		vec3 snow = tex2_fast(snow_tex, gp, n_lod) * snow_tint;
		vec2 snow_n = n_lod > 0.02 ? nrm2_fast(snow_nrm, gp, n_lod) * n_lod : vec2(0.0);
		if (snow2_on > 0.5) {
			float north_snow = smoothstep(10.0, -60.0, world_pos.z) * 0.35;
			float hk = max(max(smoothstep(35.0, 100.0, world_pos.y), in_val * 0.72), north_snow);
			float w2 = hk * (0.48 + 0.46 * vnoise(world_pos.xz * 0.025 + 13.0));
			if (w2 > 0.001) {
				vec2 gp2 = world_pos.xz * (ground_scale * 0.46);
				vec3 s2 = tex2_fast(snow2_tex, gp2, n_lod) * snow_tint * 1.06;
				float drift = smoothstep(0.22, 0.78, big * 0.62 + n * 0.38);
				snow = mix(snow, s2 * mix(vec3(0.86, 0.93, 1.0), vec3(1.05, 1.03, 1.0), drift), w2);
				if (n_lod > 0.02) {
					snow_n = mix(snow_n, nrm2_fast(snow2_nrm, gp2, n_lod) * 1.2 * n_lod, w2);
				}
			}
		}
		ground = snow;
		ground_n = snow_n;
	}

	vec3 col = mix(ground, rock_col, rock);
	vec3 pert = mix(vec3(ground_n.x, 0.0, ground_n.y), rock_pert * 1.25, rock);

	col = mix(col, ice_color * (0.6 + 0.4 * n), deep * 0.85);
	col *= mix(1.0, mix(0.28, 0.92, in_gr), smoothstep(-22.0, -58.0, world_pos.y));

	vec3 nw = normalize(N + pert * normal_strength * mix(0.85, 1.52, 1.0 - rock));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	if (drift_mask.x + drift_mask.y > 0.001) {
		float groove = vnoise(vec2((abs(world_pos.x) + world_pos.y) * 0.029, world_pos.z * 0.24 + big));
		vec3 firn = mix(vec3(0.22,0.31,0.43),vec3(0.68,0.79,0.88),groove);
		col = mix(col, firn, drift_mask.x * (0.31 + n * 0.35));
		col = mix(col, vec3(0.79,0.88,0.98), drift_mask.y * (0.25 + groove * 0.44));
	}
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.86, 0.84 - 0.14 * big, 1.0 - rock), 0.95, rock);
	SPECULAR = mix(0.25, 0.42, 1.0 - rock) * (0.3 + 0.7 * n_lod);

	float sp_fade = 1.0 - smoothstep(22.0, 58.0, cam_dist);
	float sparkle = 0.0;
	if (sp_fade > 0.01 && rock < 0.98) {
		// Кристаллы проявляются на гранях крупинок и гаснут при смене ракурса.
		float g = smoothstep(0.20, 0.34, dot(ground_n, ground_n)) * clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		sparkle = g * 0.52 * (1.0 - rock) * (1.0 - deep) * sp_fade;
	}
	EMISSION = vec3(sparkle * sparkle_amount);
}
