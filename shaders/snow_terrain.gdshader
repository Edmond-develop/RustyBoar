shader_type spatial;
render_mode cull_disabled;
// Земля всего мира (рельеф terrain.gd). Настоящие текстуры с объёмом (нормали):
//  * Борея: снег с ветровой рябью, на крутых склонах — слоистые скалы;
//    в глубине ущелий — голубой лёд; на снегу искрятся снежинки;
//  * база (юг): инопланетный мох подушками, голая влажная почва с камешками,
//    фиолетовый лишайник; снег на переходе держится пятнами;
// Скалы натягиваются с трёх сторон (не растягиваются на отвесных стенах).
// Чтобы плитка текстуры не повторялась заметно, каждая текстура смешивается
// сама с собой в другом масштабе.

uniform sampler2D moss_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
// шаг 132: в горах (ледник, мост) — второй снег, фото-текстура ambientCG Snow013: наст, гребни от ветра
uniform sampler2D snow2_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow2_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float snow2_on = 0.0;
uniform sampler2D cliff_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float cliff_on = 0.0;
uniform sampler2D hill_rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hill_rock_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float hill_rock_on = 0.0;

uniform float detail_range = 1.;
uniform float ground_scale = 0.3;     // плиток на метр: 0.3 — плитка ~3.3 м
uniform vec2 meadow_spawn;
uniform float rock_scale = 0.18;
uniform float normal_strength = 1.1;

uniform vec3 snow_tint : source_color = vec3(0.72, 0.75, 0.82);
uniform vec3 rock_tint : source_color = vec3(0.64, 1.02, 1.67);
uniform vec3 alien_rock_tint : source_color = vec3(0.62, 0.58, 0.68);
uniform vec3 moss_tint : source_color = vec3(1.25, 1.25, 1.25);
uniform vec3 soil_tint : source_color = vec3(1.6, 1.5, 1.5);
uniform vec3 violet_color : source_color = vec3(0.42, 0.2, 0.62);
uniform vec3 ice_color : source_color = vec3(0.42, 0.7, 0.92);
uniform float sparkle_amount = 1.6;
// Ледяной каньон: в этом прямоугольнике (x0, z0, x1, z1) скалы — это слоистый лёд
uniform vec4 ice_wall_rect = vec4(0.0, 0.0, 0.0, 0.0);
uniform float meadow_start_z = 545.0;
// Шаг 73: Пик — севернее этой z скалы альпийские: гранит со слоями, светлые потёки льда,
// снег цепляется за уступы пятнами, выше — больше снега
uniform float peak_z = -4320.0;
// шаг 143: пропасть у Снежной горы — та же «настоящая» скала, что на Пике (z от y до w)
uniform vec4 granite_rect = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 valley_rect = vec4(0.0, 0.0, 0.0, 0.0);
uniform float meadow_full_z = 615.0;

varying vec3 world_pos;
varying vec3 world_normal;

// Integer lattice coordinates give adjacent cells identical corner values,
// including on GPUs which contract dot products differently across lanes.
float lattice(ivec2 cell) {
	uvec2 c = uvec2(cell);
	uint h = c.x * 1597334677u + c.y * 3812015801u;
	h = (h ^ (h >> 16u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	return float(h ^ (h >> 16u)) * (1.0 / 4294967296.0);
}

float vnoise(vec2 p) {
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	f = f*f*f*(f*(f*6.0-15.0)+10.0);
	float a = mix(lattice(i),lattice(i+ivec2(1,0)),f.x);
	float b = mix(lattice(i+ivec2(0,1)),lattice(i+ivec2(1,1)),f.x);
	return mix(a,b,f.y);
}

// Текстура в двух масштабах — прячет повторы (на дистанции > 110 м обходится 1 выборкой)
vec3 tex2(sampler2D t, vec2 p, float detail_lod) {
	vec3 a = texture(t, p).rgb;
	if (detail_lod < 0.04) {
		return a * (0.85 + 0.3 * vnoise(p * 0.11));
	}
	vec3 b = texture(t, p * 0.27 + vec2(0.37, 0.71)).rgb;
	return mix(a, b, 0.35 * detail_lod) * (0.85 + 0.3 * vnoise(p * 0.11));
}

// Нормаль из карты: на дистанции > 110 м хватает 1 выборки
vec2 nrm2(sampler2D t, vec2 p, float detail_lod) {
	vec2 a = texture(t, p).rg * 2.0 - 1.0;
	if (detail_lod < 0.04) {
		return a;
	}
	vec2 b = texture(t, p * 0.27 + vec2(0.37, 0.71)).rg * 2.0 - 1.0;
	return a + b * (0.5 * detail_lod);
}

// Быстрая трипланарная выборка с пропуском осей с весом < 0.035 (в 2–3× меньше чтений памяти на стенах)
vec3 tri_tex(sampler2D t, vec3 p, vec3 w) {
	vec3 r = vec3(0.0);
	if (w.x > 0.035) r += texture(t, p.zy).rgb * w.x;
	if (w.y > 0.035) r += texture(t, p.xz).rgb * w.y;
	if (w.z > 0.035) r += texture(t, p.xy).rgb * w.z;
	return r;
}

vec3 tri_nrm(sampler2D t, vec3 p, vec3 w) {
	vec3 r = vec3(0.0);
	if (w.x > 0.035) {
		vec2 nx = texture(t, p.zy).rg * 2.0 - 1.0;
		r += vec3(0.0, nx.y, nx.x) * w.x;
	}
	if (w.y > 0.035) {
		vec2 ny = texture(t, p.xz).rg * 2.0 - 1.0;
		r += vec3(ny.x, 0.0, ny.y) * w.y;
	}
	if (w.z > 0.035) {
		vec2 nz = texture(t, p.xy).rg * 2.0 - 1.0;
		r += vec3(nz.x, nz.y, 0.0) * w.z;
	}
	return r;
}

#include "res://shaders/drift.gdshaderinc"

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = surface_normal(mat3(MODEL_MATRIX), NORMAL);
}

void fragment() {
	vec3 N = normalize(world_normal);
	if (!FRONT_FACING) {
		N = -N;
	}
	float cam_dist = length(CAMERA_POSITION_WORLD - world_pos) / detail_range;
	float n_lod = 1.0 - smoothstep(45.0, 210.0, cam_dist);
	float cliff_nlod = 1.0 - smoothstep(80.0, 360.0, cam_dist);
	vec2 gp = world_pos.xz * ground_scale;
	float slope = 1.0 - N.y;
	float n = vnoise(world_pos.xz * 0.12) * 0.6 + vnoise(world_pos.xz * 0.7) * 0.4;
	if (slope > 0.055) {
		vec3 ws = abs(N);
		ws /= max(ws.x + ws.y + ws.z, 0.0001);
		float n_xy = vnoise(world_pos.xy * 0.12) * 0.6 + vnoise(world_pos.xy * 0.7) * 0.4;
		float n_zy = vnoise(world_pos.zy * 0.12) * 0.6 + vnoise(world_pos.zy * 0.7) * 0.4;
		n = mix(n, n_zy * ws.x + n * ws.y + n_xy * ws.z, smoothstep(.055,.25,slope));
	}
	vec2 wind = textureLod(wind_field,world_pos.xz*.0033,2.).gb-.5;
	vec2 drift_uv = mat2(vec2(.8,.6),vec2(-.6,.8))*world_pos.xz + wind*13.;
	float big = vnoise(drift_uv*.028)*.68+vnoise(drift_uv*.072)*.32;
	float rock = smoothstep(0.27, 0.50, slope + (n - 0.5) * 0.12);
	float thaw = world_pos.z + (big-.5)*29. + (n-.5)*5.;
	float meadow = smoothstep(meadow_start_z,meadow_full_z,thaw);
	float basin = smoothstep(1660.,1870.,world_pos.z);
	float alpine = basin * smoothstep(1.0,15.0,world_pos.y);
	meadow *= 1. - smoothstep(3.,22.,world_pos.y + (big-.5)*6. + slope*5.);
	// Snow collects on benches and on the lee side of each broken spur.
	float shale = 0.;
	if (alpine > .001) {
		vec2 uv = vec2(dot(world_pos.xz,vec2(.65,.76)),world_pos.y + dot(world_pos.xz,vec2(.18,-.21)));
		float fold = vnoise(uv*.029);
		shale = vnoise(uv*vec2(.085,.42) + fold*3.);
		vec2 joint_uv = uv*vec2(.045,.018)+vec2(.34,-.16)*fold;
		float fissure = abs(vnoise(joint_uv + .17*big)-.5);
		float channel = smoothstep(.015,.18,fissure);
		shale = mix(shale,channel,.36);
		float exposure = slope + .22*(channel-.52) + .085*N.x - .054*N.z + (fold-.5)*.24 + (shale-.5)*.17 + (n-.5)*.19;
		rock = mix(rock,smoothstep(.224,.45,exposure-.18*smoothstep(55.,170.,world_pos.y)),alpine);
	}
	float deep = smoothstep(-2.0, -12.0, world_pos.y);
	float in_val = smoothstep(valley_rect.x - 30.0, valley_rect.x, world_pos.x) * smoothstep(valley_rect.z + 30.0, valley_rect.z, world_pos.x)
		* smoothstep(valley_rect.y - 25.0, valley_rect.y + 15.0, world_pos.z) * smoothstep(valley_rect.w + 25.0, valley_rect.w - 15.0, world_pos.z);

	vec3 w = pow(abs(N), vec3(4.0));
	w /= max(w.x + w.y + w.z, 0.0001);
	float alp_peak = smoothstep(peak_z + 30.0, peak_z - 30.0, world_pos.z);
	float in_gr = smoothstep(granite_rect.x - 20.0, granite_rect.x, world_pos.x) * smoothstep(granite_rect.z + 20.0, granite_rect.z, world_pos.x)
		* smoothstep(granite_rect.y - 4.0, granite_rect.y + 4.0, world_pos.z) * smoothstep(granite_rect.w + 4.0, granite_rect.w - 4.0, world_pos.z);
	float alp = max(alp_peak, max(in_gr, in_val));
	float n_tri = 0.5;
	float wall_band = 0.0;
	if (alp > 0.001) {
		n_tri = vnoise(world_pos.zy * 0.045) * w.x + vnoise(world_pos.xz * 0.045) * w.y + vnoise(world_pos.xy * 0.045) * w.z;
		if (in_gr > 0.001) {
			float edge_jit = (n_tri - 0.5) * 14.0;
			wall_band = in_gr * smoothstep(-60.0 + edge_jit, -40.0 + edge_jit, world_pos.y) * (1.0 - smoothstep(282.0 + edge_jit, 297.0 + edge_jit * 0.6, world_pos.y));
			rock = max(rock, wall_band * smoothstep(0.06, 0.24, slope + (n_tri - 0.5) * 0.08));
		}
	}

	// --- Скалы (с трёх сторон): на крутых скалах считаем породу до снега ---
	vec3 rock_col = vec3(0.42);
	vec3 rock_pert = vec3(0.0);
	float blot = 0.5;
	if (rock > 0.001) {
		float cliff_k = cliff_on > 0.5 ? alp : 0.0;
		// На стене Снежной горы с hill_rock_on пропускаем лишние cliff_tex/rock_tex/big_rock чтения
		float hill_only = (hill_rock_on > 0.5) ? step(0.96, wall_band) : 0.0;
		if (cliff_k < 0.98 && hill_only < 0.5) {
			float folds = vnoise(world_pos.xz*.023 + world_pos.y*vec2(.036,-.018));
			rock_col = exposed_stone(rock_tex,rock_nrm,world_pos,N,rock_scale,n_lod,folds,rock_pert);
			vec3 tint = mix(rock_tint, alien_rock_tint, meadow);
			vec3 slate = vec3(.21,.36,.59)*mix(.57,1.34,shale);
			rock_col *= mix(tint,slate,alpine)*mix(.74,1.22,folds);
		}

		// стены ущелий каньона — синий слоистый лёд с трещинами
		float in_ice = step(ice_wall_rect.x, world_pos.x) * step(world_pos.x, ice_wall_rect.z)
			* step(ice_wall_rect.y, world_pos.z) * step(world_pos.z, ice_wall_rect.w);
		if (in_ice > 0.5) {
			float strata = sin(world_pos.y * 0.9 + vnoise(world_pos.xz * 0.05) * 6.0) * 0.5 + 0.5;
			float vein = 1.0 - smoothstep(0.0, 0.04, abs(vnoise(world_pos.xz * 0.21 + world_pos.y * 0.13) - 0.5));
			vec3 ice_wall = mix(vec3(0.07, 0.24, 0.42), vec3(0.36, 0.64, 0.84), strata * 0.65 + n * 0.35);
			ice_wall = mix(ice_wall, vec3(0.8, 0.93, 1.0), vein * 0.22);
			rock_col = mix(rock_col, ice_wall, 0.88);
		}
		// --- Снежная гора, Лавинная долина и Пик: выразительные альпийские скалы ---
		if (alp > 0.001) {
			float steep = mix(smoothstep(0.30, 0.82, slope), smoothstep(0.18, 0.62, slope), max(in_val, wall_band));
			vec3 base_r = rock_col;
			float mac_v = vnoise(world_pos.zy * 0.017 + 4.1) * w.x + vnoise(world_pos.xz * 0.017) * w.y + vnoise(world_pos.xy * 0.017 + 8.3) * w.z;
			vec3 warp = vec3(mac_v - 0.5) * 2.1;
			if (hill_only < 0.5) {
				if (cliff_k < 0.98) {
					vec3 big_rock = tri_tex(rock_tex, world_pos * 0.042, w);
					base_r = mix(rock_col, big_rock, 0.6);
				}
				if (cliff_k > 0.001) {
					vec3 rpc = world_pos * mix(0.081, 0.065, in_val) + warp * 0.21;
					vec3 c1 = tri_tex(cliff_tex, rpc, w);
					vec3 strata = c1;
					if (n_lod > 0.06) {
						vec3 wp_rot = vec3(world_pos.x * 0.79 - world_pos.z * 0.61, world_pos.y * 0.92 + world_pos.x * 0.39, world_pos.x * 0.61 + world_pos.z * 0.79);
						vec3 c2 = tri_tex(cliff_tex, wp_rot * 0.36 - warp * 0.35, w);
						strata = mix(c1, c2, 0.45 * n_lod);
					}
					float crevice = smoothstep(0.075, 0.48, strata.r * 0.62 + mac_v * 0.38);
					vec3 dark_cr = mix(vec3(0.14, 0.18, 0.25), vec3(0.32, 0.36, 0.46), in_val);
					vec3 rock_rich = strata * mix(dark_cr, vec3(0.95, 0.96, 1.0), crevice);
					steep = clamp(mix(steep, smoothstep(0.20, 0.64, slope + (mac_v - 0.5) * 0.16), max(in_val, wall_band)), 0.0, 1.0);
					base_r = mix(base_r, rock_rich, clamp(cliff_k * (1.0 - wall_band * 0.62), 0.0, 1.0));
					if (cliff_nlod > 0.02) {
						vec3 cliff_pert = tri_nrm(cliff_nrm, rpc, w);
						float c_str = mix(1.05, 0.45, wall_band);
						rock_pert = mix(rock_pert, cliff_pert * c_str * cliff_nlod, cliff_k * 0.90);
					}
				}
			}
			float lum = dot(base_r, vec3(0.3, 0.5, 0.2));
			float sat = mix(mix(0.58, 0.24, cliff_k), 0.26, wall_band);
			vec3 tone = mix(vec3(0.72, 0.76, 0.84), vec3(0.56, 0.61, 0.69), max(in_val, wall_band));
			vec3 granite = mix(vec3(lum), base_r, sat) * tone;
			if (wall_band > 0.01 && hill_rock_on > 0.5) {
				// На Снежной горе — бесшовный колотый альпийский гранит (Rock Face 03) с быстрым отсечением осей
				vec3 wp_a = vec3(world_pos.x * 0.86 - world_pos.y * 0.34, world_pos.y * 0.88 + world_pos.x * 0.34, world_pos.z) * 0.085 + warp * 0.35;
				vec3 hc1 = tri_tex(hill_rock_tex, wp_a, w);
				vec3 hc = hc1;
				vec3 wp_b = vec3(0.0);
				if (n_lod > 0.04) {
					wp_b = vec3(world_pos.x * 0.64 + world_pos.y * 0.52, world_pos.y * 0.72 - world_pos.z * 0.48, world_pos.z * 0.77 + world_pos.x * 0.45) * 0.39 - warp * 0.25;
					hc = mix(hc1, tri_tex(hill_rock_tex, wp_b, w), 0.48 * n_lod);
				}
				float hc_l = dot(hc, vec3(0.33, 0.47, 0.20));
				float crack_m = smoothstep(0.045, 0.27, hc_l);
				vec3 alpine_stone = mix(vec3(0.035, 0.05, 0.075), vec3(0.26, 0.31, 0.36), crack_m);
				alpine_stone = mix(alpine_stone, hc * vec3(0.67, 1.08, 1.82), 0.46);
				granite = mix(granite, alpine_stone, wall_band * (hill_only > 0.5 ? 1.0 : 0.88));
				if (cliff_nlod > 0.02) {
					vec3 h_pert = tri_nrm(hill_rock_nrm, wp_a, w);
					if (n_lod > 0.06) {
						h_pert = mix(h_pert, tri_nrm(hill_rock_nrm, wp_b, w), 0.45 * n_lod);
					}
					rock_pert = mix(rock_pert, h_pert * 0.95 * cliff_nlod, wall_band * (hill_only > 0.5 ? 1.0 : 0.85));
				}
			}
			// изогнутые пласты породы с 3D-трипланарным шумом (на wall_band плавные, без горизонтальных полос)
			float sn = n_tri * 8.5 + (vnoise(world_pos.xy * 0.065) * w.z + vnoise(world_pos.zy * 0.065) * w.x) * 2.2;
			float strata = sin(world_pos.y * 0.24 + (world_pos.x - world_pos.z * 0.35) * 0.055 + sn) * 0.5 + 0.5;
			granite *= mix(mix(0.66, 0.88, wall_band), mix(1.16, 1.05, wall_band), strata);
			// пятна мокрого гранита, базальта и минеральных жил
			blot = vnoise(world_pos.zy * 0.031 + 2.7) * w.x + vnoise(world_pos.xz * 0.031) * w.y + vnoise(world_pos.xy * 0.031 + 5.1) * w.z;
			granite *= mix(0.68, 1.15, blot);
			if (wall_band < 0.95) {
				float stain_n = vnoise(world_pos.zy * 0.048 + 11.0) * w.x + vnoise(world_pos.xz * 0.048 + 11.0) * w.y + vnoise(world_pos.xy * 0.048 + 11.0) * w.z;
				float stain = smoothstep(0.54, 0.80, stain_n);
				granite = mix(granite, granite * vec3(0.84, 0.62, 0.44), stain * 0.45 * (1.0 - wall_band * 0.75));
				float st_n = vnoise(vec2(world_pos.x * 0.08 + world_pos.y * 0.03, world_pos.y * 0.025 + world_pos.z * 0.06));
				float streak = smoothstep(0.64, 0.86, st_n);
				granite = mix(granite, vec3(0.70, 0.82, 0.96), streak * steep * 0.38 * (1.0 - wall_band));
			}
			granite *= mix(1.0, 0.70, wall_band * smoothstep(0.56, 0.86, blot) * 0.60);
			rock_col = mix(rock_col, granite, alp);
			// снег на полках Пика; на стене Снежной горы — никаких рваных белых полос посреди скалы
			if (wall_band < 0.95) {
				float hi = smoothstep(180.0, 620.0, world_pos.y) * alp_peak;
				float cn = n_tri * 0.72 + blot * 0.28;
				float cling_min = mix(mix(0.60, 0.92, wall_band), 0.54, hi);
				float cling = smoothstep(cling_min, cling_min + 0.12, N.y + (cn - 0.5) * 0.25);
				rock *= 1.0 - cling * mix(0.90, 0.0, wall_band) * alp;
			}
		}
	}

	// --- Снег и луг: не сэмплируются на чистых скалах (rock >= 0.995) ---
	vec3 ground = rock_col;
	vec2 ground_n = vec2(0.0);
	float snow_left = 1.0;
	vec3 soil = vec3(0.0);
	vec2 soil_n = vec2(0.0);
	if (rock < 0.995) {
		vec3 snow;
		vec2 snow_n;
		snowfield(world_pos,n_lod,in_val,snow,snow_n);
		if (meadow > 0.001) {
			soil = tex2(soil_tex, gp * 1.3, n_lod) * soil_tint;
			soil_n = n_lod > 0.01 ? nrm2(soil_nrm, gp * 1.3, n_lod) * n_lod : vec2(0.0);
		}
		ground = snow;
		ground_n = snow_n;
		if (meadow > 0.001) {
			// Crushed stone and exposed earth bleed into low patches of moss.
			vec2 world = world_pos.xz;
			vec3 climate = textureLod(wind_field,world*.0041,2.4).rgb-.5;
			vec2 uv = world*.225+climate.gb*.62;
			vec2 cross_uv = vec2(.6*uv.x+.8*uv.y,.6*uv.y-.8*uv.x)*2.21;
			vec3 moss = texture(moss_tex,uv).rgb;
			vec3 fine = texture(moss_tex,cross_uv).rgb;
			moss = mix(moss,fine,smoothstep(-.32,.37,climate.r)) * moss_tint;
			vec2 moss_n = texture(moss_nrm,uv).rg*2.-1.;
			vec2 fine_n = texture(moss_nrm,cross_uv).rg*2.-1.;
			moss_n = mix(moss_n,vec2(.6*fine_n.x-.8*fine_n.y,.8*fine_n.x+.6*fine_n.y),smoothstep(-.32,.37,climate.r));
			vec3 gravel = texture(moraine,world*.44+climate.bg*.21).rgb-.5;
			float gap = vnoise(world*.21+climate.rg);
			float clearing = 1.-smoothstep(1.2,5.1,length(world-meadow_spawn)+gap*1.3);
			float path = 1.-smoothstep(.85,3.8,abs(world.x-meadow_spawn.x+1.-sin(world.y*.121)*2.)+gap*1.12);
			float bare = smoothstep(.32,.68,.27+.27*gap+.56*climate.g+.47*climate.r+gravel.r*.22+max(clearing,path)*.39);
			float lichen = smoothstep(.04,.31,climate.b+.31*(gap-.5));
			float lum = dot(moss,vec3(.29,.55,.16));
			vec3 foliage = mix(moss,lum*vec3(.78,1.04,.63),.39+lichen*.27);
			foliage = mix(foliage,lum*violet_color*2.7,smoothstep(.33,.51,climate.r)*.45);
			vec3 dirt = mix(soil*vec3(.81,.8,.86),vec3(.225,.179,.127),.24);
			float stones = smoothstep(-.02,.16,gravel.r);
			vec3 meadow_col = mix(foliage,dirt,bare);
			meadow_col = mix(meadow_col,vec3(.176,.138,.093)*(.58+gravel.r),stones*(.06+.53*bare)*smoothstep(.21,.78,gap+climate.b*.47));
			meadow_col *= clamp(1.05+gravel.r*.61+climate.g*.37,.71,1.31);
			vec2 meadow_n = mix(moss_n*.43,soil_n*.57,bare) + gravel.gb*(.38+.96*bare)*n_lod;
			// Thin, wet snow reveals gravel and earth before the moss appears.
			float margin = 4.*meadow*(1.-meadow);
			float scatter = .23*(gap-.5) + .13*gravel.r + .12*(n-.5);
			float cover = clamp(1.-meadow + margin*scatter,0.,1.);
			snow_left = smoothstep(.04,.96,cover);
			float slush = 4.*snow_left*(1.-snow_left);
			meadow_col = mix(meadow_col,dirt*(.78+gravel.r*.38),slush*.66);
			snow *= 1.-.33*slush;
			ground = mix(meadow_col, snow, snow_left);
			ground_n = mix(meadow_n, snow_n, snow_left);
		}
	}
	if(rock>.002) rock_col*=clamp(1.+bedrock(world_pos,N,cliff_nlod,rock_pert)*1.46,.4,1.3);
	vec3 col = mix(ground, rock_col, rock);
	vec3 pert = mix(vec3(ground_n.x, 0.0, ground_n.y), rock_pert * 1.25, rock);

	// Глубина трещин и ущелий — голубой лёд
	col = mix(col, ice_color * (0.6 + 0.4 * n), deep * 0.85);
	// Пропасть каньона: чем глубже, тем темнее — видно, что дна не достать
	col *= mix(1.0, mix(0.16, 0.62, smoothstep(granite_rect.x - 20.0, granite_rect.x, world_pos.x) * smoothstep(granite_rect.z + 20.0, granite_rect.z, world_pos.x) * smoothstep(granite_rect.y - 4.0, granite_rect.y + 4.0, world_pos.z) * smoothstep(granite_rect.w + 4.0, granite_rect.w - 4.0, world_pos.z)), smoothstep(-22.0, -58.0, world_pos.y));

	// --- Нормаль: наклон из текстур поверх формы рельефа (затухает вдали, не выворачивая нормаль вниз) ---
	float snowy = snow_left * (1.0 - rock);
	wind_crust(world_pos, snowy, n_lod, col, pert);
	if (alpine>.001) {
		// Cold ambient occlusion in gullies, brighter wind-polished faces.
		float light = dot(N,normalize(vec3(-.44,.63,.59)));
		col *= mix(vec3(1.), mix(vec3(.54,.65,.76),vec3(1.15,1.12,1.09),smoothstep(-.23,.94,light)),alpine);
	}
	vec3 nw = normalize(N + pert * normal_strength * mix(0.85, 1.52, snowy));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	ALBEDO = col;
	float snowness = snowy;
	ROUGHNESS = mix(mix(0.86, 0.84 - 0.14 * big, snowness), 0.95, rock);
	SPECULAR = mix(0.25, 0.42, snowness) * (0.3 + 0.7 * n_lod);

	// Искорки на снегу (только вблизи — без мерцания вдали)
	float sp_fade = 1.0 - smoothstep(22.0, 62.0, cam_dist);
	float sparkle = 0.0;
	if (sp_fade > 0.01 && rock < 0.98) {
		// Кристаллы проявляются на гранях крупинок и гаснут при смене ракурса.
		float g = smoothstep(0.20, 0.34, dot(ground_n, ground_n)) * clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		sparkle = g * 0.52 * (1.0 - rock) * (1.0 - deep) * snowness * sp_fade;
	}
	EMISSION = vec3(sparkle * sparkle_amount);
}
