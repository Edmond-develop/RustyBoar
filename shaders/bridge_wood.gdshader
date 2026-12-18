shader_type spatial;
render_mode world_vertex_coords;
// Шаг 102: доски моста — один MultiMesh (один вызов отрисовки), форму моста считает видеокарта.
// INSTANCE_CUSTOM = (t середины доски, состояние 0 нет / 1 старая / 2 новая, укладка 0…1, зерно случайности)
#include "res://shaders/bridge_deform.gdshaderinc"
uniform vec3 old_col : source_color = vec3(0.36, 0.3, 0.24);
uniform vec3 new_col : source_color = vec3(0.72, 0.55, 0.34);
uniform float half_w = 0.86;
uniform float plank_len = 0.5;
// шаг 132: фото-текстура досок (Poly Haven wood_planks): каждая доска моста — одна полоса текстуры
uniform sampler2D wood_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D wood_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float use_tex = 0.0;
varying float v_state;
varying vec3 v_loc;
varying vec3 finish;
varying float metal;
varying vec2 plank_uv;
varying float tint_var;

float h1(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float st = c.y;
	float fill = clamp(c.z, 0.0, 1.0);
	float sd0 = c.w;
	bool old = st < 1.5;
	float width = old ? mix(0.963, 1.035, h1(sd0)) : 1.0;
	float len = (old ? mix(0.82, 0.91, h1(sd0 + 1.7)) : 0.946) * plank_len;
	float yaw = old ? mix(-0.022, 0.022, h1(sd0 + 3.1)) : 0.0;
	float rl = old ? mix(-0.014, 0.014, h1(sd0 + 5.3)) : 0.0;
	vec3 v = VERTEX;
	float lx2 = v.x * width - v.z * yaw;
	float lz2 = v.z * len / 0.443 + v.x * yaw;
	float lift = 1.0 - smoothstep(0.0, 1.0, fill);
	float ly = v.y + lx2 * rl + lift * (0.068 + 0.062 * lx2) - 0.009 * sin(PI * fill);
	vec3 o;
	vec3 sd;
	vec3 up;
	vec3 tg;
	br_frame(clamp(c.x + lz2 / br_len, 0.0, 1.0), o, sd, up, tg);
	if (st < 0.5) {
		VERTEX = o - up * 50.0;
	} else {
		VERTEX = o + sd * lx2 + up * ly;
	}
	NORMAL = normalize(sd * NORMAL.x + up * NORMAL.y + tg * NORMAL.z);
	TANGENT = normalize(abs(dot(NORMAL,sd)) < 0.92 ? sd - dot(sd,NORMAL)*NORMAL : tg - dot(tg,NORMAL)*NORMAL);
	BINORMAL = normalize(cross(TANGENT, NORMAL));
	v_state = st;
	v_loc = v;
	metal = UV.x;
	finish = COLOR.rgb;
	float stripe = floor(h1(sd0 + 4.4) * 9.0);
	plank_uv = vec2(v.x * 0.33 + h1(sd0 + 6.6), (stripe + 0.5 + v.z * 1.78 + v.y * 0.65) / 9.0);
	tint_var = 0.88 + 0.21 * h1(sd0 + 11.0);
}

void fragment() {
	vec3 col = v_state > 1.5 ? new_col : old_col;
	if (metal > 0.3) {
		float head = 1.0 - smoothstep(0.018, 0.024, length(abs(v_loc.xz) - vec2(0.706,0.106)));
		col = mix(finish,vec3(0.42,0.39,0.35),head);
	} else if (use_tex > 0.5) {
		vec3 tx = texture(wood_tex, plank_uv).rgb;
		vec3 tint = v_state > 1.5 ? vec3(1.38, 1.08, 0.85) : vec3(0.84, 0.79, 0.74);
		col = tx * tint * tint_var;
		if (v_state < 1.5) {
			col = mix(col, vec3(dot(col, vec3(0.33))), 0.42);
			float frost = smoothstep(0.69, 0.94, abs(v_loc.x)+tx.r*0.37) * smoothstep(-0.018, -0.003, v_loc.y);
			col = mix(col, vec3(0.65, 0.73, 0.82), frost * 0.58);
		}
		NORMAL_MAP = texture(wood_nrm, plank_uv).rgb;
	}
	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = metal > 0.3 ? 0.42 : (v_state > 1.5 ? 0.78 : 0.93);
	SPECULAR = 0.25;
}
