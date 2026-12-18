shader_type spatial;
// Лёд Пика: рассеяние на светлых включениях, холодный блик под углом.
// COLOR.a задаёт толщину натёка от края к центру.
render_mode blend_mix, cull_back, depth_draw_opaque;

uniform sampler2D tex_color : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_rough : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float uv_scale = 0.35;
uniform vec4 tint : source_color = vec4(0.6, 0.86, 1.0, 1.0);
uniform float glow = 0.05;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xy * uv_scale;
	vec3 c = texture(tex_color, uv).rgb;
	vec3 c2 = texture(tex_color, uv * 0.37 + vec2(0.21, 0.6)).rgb;
	c = mix(c, c2, 0.4);
	NORMAL_MAP = texture(tex_normal, uv * vec2(1.0, 0.45)).rgb;     // вытянуто вниз — лёд натекал
	NORMAL_MAP_DEPTH = 1.0;
	float r = texture(tex_rough, uv).r;
	float core = COLOR.a;
	float frost = smoothstep(0.28, 0.64, c.r * 0.65 + r * 0.35);
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	fres *= fres;
	vec3 body = c * tint.rgb * vec3(0.48, 0.92, 1.0);
	vec3 veins = mix(body, vec3(0.49, 0.76, 0.86), frost * 0.65);
	ALBEDO = mix(vec3(0.09, 0.15, 0.21), veins, 0.45 + 0.45 * core);
	ROUGHNESS = mix(0.08 + 0.11 * r, 0.49, frost);
	SPECULAR = 0.68;
	CLEARCOAT = 0.6 * (1.0 - frost);
	CLEARCOAT_ROUGHNESS = 0.12;
	EMISSION = tint.rgb * glow * (0.3 + 0.7 * c.b) * core + vec3(0.43, 0.82, 1.0) * fres * 0.17;
	ALPHA = clamp(0.12 + 0.6 * smoothstep(0.0, 0.8, core) + fres * 0.25, 0.0, 0.9);     // скала просвечивает
}
