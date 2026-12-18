shader_type spatial;
// Лёд Пика: рассеяние на светлых включениях, холодный блик под углом.
render_mode cull_disabled;

uniform sampler2D tex_color : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_rough : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float uv_scale = 0.22;
uniform vec4 tint : source_color = vec4(0.62, 0.85, 1.0, 1.0);
uniform float glow = 0.22;          // светится сам — видно в темноте
uniform float sparkle = 2.6;
uniform bool wall_uv = false;      // шаг 123: лёд на отвесной стене — текстура по x/y

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = (wall_uv ? wpos.xy : wpos.xz) * uv_scale;
	vec3 c = texture(tex_color, uv).rgb;
	vec3 c2 = texture(tex_color, uv * 0.31 + vec2(0.37, 0.11)).rgb;
	c = mix(c, c2, 0.35);
	NORMAL_MAP = texture(tex_normal, uv).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	float r = texture(tex_rough, uv).r;
	// Светлые включения рассеивают свет, чистые участки отражают небо.
	float frost = smoothstep(0.30, 0.67, c.r * 0.75 + r * 0.25);
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	fres *= fres;
	vec3 body = c * tint.rgb * mix(vec3(0.48, 0.78, 0.94), vec3(1.0), frost);
	ALBEDO = mix(body, vec3(0.57, 0.78, 0.88), frost * 0.46);
	ROUGHNESS = mix(0.08 + 0.13 * r, 0.56, frost);
	SPECULAR = 0.62;
	CLEARCOAT = 0.52 * (1.0 - frost);
	CLEARCOAT_ROUGHNESS = 0.14;
	float glint = smoothstep(0.52, 0.78, c2.r) * fres * sparkle * 0.13;
	EMISSION = tint.rgb * glow * (0.35 + 0.65 * c.b) + vec3(0.52, 0.88, 1.0) * (fres * 0.14 + glint);
}
