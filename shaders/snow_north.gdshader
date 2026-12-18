shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// Оптимизированный шейдер северных снежных зон, пропасти Снежной горы, Лавинной долины и Пика:
// без ветвлений луга/почвы/углей, быстрый хэш без sin(), ранний выход на чистых скалах.

uniform sampler2D snow_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow2_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow2_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hill_rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hill_rock_nrm : filter_linear_mipmap_anisotropic, repeat_enable;

uniform float snow2_on = 0.0;
uniform float cliff_on = 0.0;
uniform float hill_rock_on = 0.0;
uniform float detail_range = 1.;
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

#include "res://shaders/drift.gdshaderinc"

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
	world_normal = surface_normal(mat3(MODEL_MATRIX), NORMAL);
}

void fragment() {
	vec3 N = normalize(world_normal);
	if (!FRONT_FACING) {
		N = -N;
	}
	float cam_dist = length(CAMERA_POSITION_WORLD - world_pos) / detail_range;
	float n_lod = 1.0 - smoothstep(80.0, 220.0, cam_dist);
	float cliff_nlod = 1.0 - smoothstep(120.0, 360.0, cam_dist);
	// На крутом срезе интерполяция нормалей с горизонтальной полки
	// давала вытянутые белые треугольники на отвесной породе.
	vec3 geom=cross(dFdx(world_pos),dFdy(world_pos));
	geom*=inversesqrt(max(dot(geom,geom),1.e-16));
	float cut=smoothstep(.39,.8,1.-abs(geom.y))*smoothstep(4300.,4370.,-world_pos.z);
	float slope=max(1.-N.y,cut*.72);
	if(cut>.01) N=normalize(mix(N,geom*sign(dot(geom,N)),.36*cut));

	// Stable fracture masks across slopes; changing the normal never flips UVs.
	vec2 strata_uv = world_pos.xz+world_pos.y*vec2(.47,-.73);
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
		n_tri = vnoise(strata_uv*.045);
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
		float mac_v = vnoise(strata_uv * .019 + 4.1);
		float blot = vnoise(strata_uv * .042 + 2.7);
		float cliff_mix = clamp(wall_band*hill_rock_on,0.,1.);
		float scale = mix(.087, .055, cliff_mix) * mix(1.,.86,in_val);
		vec3 c1 = exposed_stone(cliff_tex,cliff_nrm,world_pos,N,scale,cliff_nlod,mac_v,rock_pert);
		float fault = bedrock(world_pos,N,cliff_nlod,rock_pert);
		float lum = dot(c1,vec3(.3,.5,.2));
		float stripe = smoothstep(.18,.75,mac_v*.58+n_tri*.42);
		float seam = clamp(1.+fault*1.52,.38,1.29);
		vec3 granite = mix(vec3(lum),c1,.28)*mix(vec3(.69,.78,.92),vec3(.58,.65,.73),in_val);
		granite *= mix(.74,1.22,stripe)*mix(.66,1.25,blot)*seam;
		float oxide = smoothstep(.62,.88,blot+.45*fault);
		granite *= mix(vec3(1.),vec3(1.19,.88,.68),oxide*.72);
		float mineral = smoothstep(.49,.74,N.y+(n_tri-.5)*.19+fault*.36+rock_pert.y*.09);
		float high = smoothstep(170.,590.,world_pos.y)*alp_peak;
		float cap = smoothstep(.52-high*.08,.8,N.y+(blot-.5)*.19+fault*.36);
		rock *= 1.-cap*.85*alp;
		granite = mix(granite,snow_tint*(.48+.38*lum),mineral*cliff_mix*.66);
		float in_ice = step(ice_wall_rect.x,world_pos.x)*step(world_pos.x,ice_wall_rect.z)
			*step(ice_wall_rect.y,world_pos.z)*step(world_pos.z,ice_wall_rect.w);
		if(in_ice>.5) {
			float s=.5+.5*sin(world_pos.y*.9+big*6.);
			vec3 ice=mix(vec3(.07,.24,.42),vec3(.36,.64,.84),s*.65+n*.35);
			granite=mix(ice,vec3(.76,.91,1.),smoothstep(.09,.24,-fault)*.4);
		}
		rock_col=mix(c1*seam,granite,max(alp,in_ice));
	}

	vec3 ground = rock_col;
	vec2 ground_n = vec2(0.0);
	if (rock < 0.995) {
		vec3 snow;
		vec2 snow_n;
		snowfield(world_pos,n_lod,in_val,snow,snow_n);
		ground = snow;
		ground_n = snow_n;
	}

	vec3 col = mix(ground, rock_col, rock);
	vec3 pert = mix(vec3(ground_n.x, 0.0, ground_n.y), rock_pert * 1.25, rock);

	col = mix(col, ice_color * (0.6 + 0.4 * n), deep * 0.85);
	col *= mix(1.0, mix(0.28, 0.92, in_gr), smoothstep(-22.0, -58.0, world_pos.y));

	wind_crust(world_pos, 1.0 - rock, n_lod, col, pert);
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
