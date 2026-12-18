shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Натуральный замёрзший водопад / ледопад на скалах пропасти:
// глубокий ледниковый синий цвет в толще сосулек, внутренние трещины и мокрая тёмная кромка у камня (без белых наклеек).

uniform sampler2D ice_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ice_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ice_rough : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wpos;
varying vec3 wnrm;
varying vec4 vcol;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vcol = COLOR;
}

void fragment() {
	vec3 N = normalize(wnrm);
	if (!FRONT_FACING) {
		N = -N;
	}
	float dist = length(CAMERA_POSITION_WORLD - wpos);
	float n_lod = 1.0 - smoothstep(90.0, 460.0, dist);
	// Маска толщины льда из вершины (r: центр потока -> 1, утопленные края в скалу -> 0)
	float thick = clamp(vcol.r, 0.0, 1.0);
	float warp = vnoise(vec2(wpos.x * 0.25, wpos.y * 0.08)) * 0.35;
	vec2 uv_flow = vec2(wpos.x * 0.14 + warp, wpos.y * 0.045);
	vec2 uv_fine = vec2(wpos.x * 0.34 - warp * 0.5, wpos.y * 0.16);
	vec3 tex1 = texture(ice_tex, uv_flow).rgb;
	vec3 tex2 = n_lod > 0.05 ? texture(ice_tex, uv_fine).rgb : tex1;
	vec3 tex = mix(tex1, tex2, 0.42 * n_lod);

	// Глубокий тёмно-ледниковый тон: мокрый камень по краям и прозрачный тёмно-синий лёд в колоннах (без «белой краски» издалека)
	vec3 wet_slate = vec3(0.08, 0.11, 0.15);
	vec3 deep_ice = vec3(0.05, 0.16, 0.28);
	vec3 mid_ice = vec3(0.11, 0.27, 0.42);
	vec3 frost_vein = vec3(0.42, 0.58, 0.72);

	float flutes = smoothstep(0.12, 0.49, tex1.g * 0.72 + tex2.b * 0.28);
	float cracks = smoothstep(0.32, 0.64, tex.r) * (1.0 - smoothstep(120.0, 320.0, dist) * 0.65);
	vec3 ice_col = mix(deep_ice, mid_ice, clamp(tex.b * 0.65 + flutes * 0.32, 0.0, 1.0));
	ice_col = mix(ice_col, frost_vein, cracks * 0.36 * thick);
	// Край потока тёмный и мокрый — мягко вживается в гранит без светлой полосы
	vec3 col = mix(wet_slate, ice_col, smoothstep(0.08, 0.58, thick));
	col *= mix(1.0, 0.32, smoothstep(-25.0, -64.0, wpos.y));

	if (n_lod > 0.02) {
		vec2 nm = (texture(ice_nrm, uv_flow).rg * 2.0 - 1.0) * 0.65 + (texture(ice_nrm, uv_fine).rg * 2.0 - 1.0) * 0.5;
		vec3 tang = normalize(cross(N, vec3(0.0, 1.0, 0.01)));
		vec3 bitang = normalize(cross(tang, N));
		vec3 nw = normalize(N + (tang * nm.x + bitang * nm.y) * 0.55 * n_lod);
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	} else {
		NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	}

	float rmap = texture(ice_rough, uv_flow).r;
	float edge_fade = smoothstep(0.05, 0.45, thick);
	ALBEDO = col;
	ROUGHNESS = mix(0.46, mix(0.14, 0.34, rmap), edge_fade);
	SPECULAR = mix(0.45, 0.85, edge_fade);
	RIM = 0.25 * edge_fade;
	RIM_TINT = 0.7;
}
