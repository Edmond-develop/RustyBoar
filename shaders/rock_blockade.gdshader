shader_type spatial;
render_mode specular_schlick_ggx;

// Трипланарный скальный шейдер для каменистого завала на озере и смыкающихся стен (CC0 Poly Haven + игровой снег).
uniform sampler2D cliff_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_a_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_b_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_nrm : filter_linear_mipmap_anisotropic, repeat_enable;

uniform float rock_scale = 0.117;
uniform float detail_scale = 0.52;
uniform float snow_thresh = 0.60;
uniform float stress_glow = 0.0;        // лёгкая ледяная осыпь/подсветка трения у движущихся стен

varying vec3 wpos;
varying vec3 stone_pos;
varying vec3 wnrm;

float hash2(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 tri_sample(sampler2D t, vec3 p, vec3 w) {
	vec3 r = vec3(0.0);
	if (w.x > 0.04) r += texture(t, p.zy).rgb * w.x;
	if (w.y > 0.04) r += texture(t, p.xz).rgb * w.y;
	if (w.z > 0.04) r += texture(t, p.xy).rgb * w.z;
	return r;
}

vec3 tri_normal(sampler2D t, vec3 p, vec3 w) {
	vec3 r = vec3(0.0);
	if (w.x > 0.04) {
		vec2 nx = texture(t, p.zy).rg * 2.0 - 1.0;
		r += vec3(0.0, nx.y, nx.x) * w.x;
	}
	if (w.y > 0.04) {
		vec2 ny = texture(t, p.xz).rg * 2.0 - 1.0;
		r += vec3(ny.x, 0.0, ny.y) * w.y;
	}
	if (w.z > 0.04) {
		vec2 nz = texture(t, p.xy).rg * 2.0 - 1.0;
		r += vec3(nz.x, nz.y, 0.0) * w.z;
	}
	return r;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// Монолит движется вместе с рисунком породы. Статичные чанки имеют общую проекцию.
	stone_pos = stress_glow > 0.0 ? VERTEX + vec3(0.0, 0.0, MODEL_MATRIX[3].z) : wpos;
}

void fragment() {
	vec3 N = normalize(wnrm);
	if (!FRONT_FACING) N = -N;
	float dist = length(CAMERA_POSITION_WORLD - wpos);
	float d_lod = 1.0 - smoothstep(45.0, 190.0, dist);

	vec3 w = pow(abs(N), vec3(4.0));
	w /= max(w.x + w.y + w.z, 0.0001);

	float n_mac = vnoise(stone_pos.xz * 0.032) * w.y + vnoise(stone_pos.xy * 0.032 + 4.2) * w.z + vnoise(stone_pos.zy * 0.032 + 8.7) * w.x;
	float seam = stone_pos.y + dot(stone_pos.xz, vec2(0.19, -0.29)) + n_mac * 6.2;
	float strata = vnoise(vec2(seam * 0.62, (stone_pos.x + stone_pos.z) * 0.055));
	vec3 warp = vec3(n_mac - 0.5) * 0.72;

	vec3 p1 = stone_pos * rock_scale + warp * 0.4;
	vec3 col_a = tri_sample(cliff_a, p1, w);
	vec3 nrm_w = tri_normal(cliff_a_nrm, p1, w) * 0.94;
	if (d_lod > 0.03) {
		vec3 p2 = (stone_pos + vec3(0.37, 0.16, -0.29) * n_mac) * detail_scale;
		vec3 col_b = tri_sample(cliff_b, p2, w);
		// Мелкие сколы модулируют основной рисунок, не размывая крупные разломы.
		float grit = dot(col_b, vec3(0.30, 0.50, 0.20));
		col_a *= 1.0 + clamp((grit - 0.126) * 2.45, -0.28, 0.36) * d_lod;
		nrm_w += tri_normal(cliff_b_nrm, p2, w) * (0.32 * d_lod);
	}

	// Глубокий оттенок морозного базальта и тёмных расщелин
	float lum = dot(col_a, vec3(0.3, 0.5, 0.2));
	vec3 granite = mix(vec3(lum), col_a, 0.22) * mix(vec3(0.63, 0.80, 1.0), vec3(0.96, 1.04, 1.15), strata * 0.42 + n_mac * 0.58);
	float exposed = smoothstep(0.045, 0.29, lum);
	granite *= mix(0.78, 1.32, exposed);
	float joint = 1.0 - smoothstep(0.018, 0.096, abs(strata - 0.46));
	granite *= 1.0 - joint * (0.32 - 0.19 * exposed) * d_lod;

	// У кромки льда — обмерзание и мокрый тёмный базальт от брызг
	float wet_band = 1.0 - smoothstep(0.15, 1.45, wpos.y);
	float frost_line = smoothstep(0.1, 0.9, wpos.y) * (1.0 - smoothstep(1.3, 2.8, wpos.y)) * (0.4 + 0.6 * vnoise(stone_pos.xz * 0.45));
	granite = mix(granite, granite * vec3(0.36, 0.42, 0.52), wet_band * 0.65);
	granite = mix(granite, vec3(0.68, 0.84, 0.96), frost_line * 0.32);

	// Снег на верхних уступах и плечах гряды
	float snow_mask = smoothstep(snow_thresh - 0.14, snow_thresh + 0.10, N.y + (n_mac - 0.5) * 0.24 + clamp(nrm_w.y, -0.24, 0.24) * 0.62) * smoothstep(1.1, 2.8, wpos.y);
	vec3 col = granite;
	float rough = mix(0.94 - exposed * 0.21, 0.28, wet_band * 0.7 + frost_line * 0.5);
	if (snow_mask > 0.01) {
		vec3 sn = texture(snow_tex, stone_pos.xz * 0.28).rgb * vec3(0.76, 0.81, 0.90);
		vec2 snn = texture(snow_nrm, stone_pos.xz * 0.28).rg * 2.0 - 1.0;
		col = mix(col, sn, snow_mask);
		nrm_w = mix(nrm_w, vec3(snn.x, 0.0, snn.y), snow_mask * 0.75);
		rough = mix(rough, 0.76, snow_mask);
	}
	if (stress_glow > 0.001) {
		float vein = smoothstep(0.38, 0.76, N.y + nrm_w.y * 0.55 + strata * 0.19) * (1.0 - wet_band);
		col = mix(col, vec3(0.75, 0.86, 0.95), vein * stress_glow * 0.72);
	}

	nrm_w -= N * dot(N, nrm_w);
	vec3 nw = normalize(N + nrm_w * mix(1.05, 0.35, snow_mask) * (0.35 + 0.65 * d_lod));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.38, 0.62, wet_band + frost_line * 0.5);
}
