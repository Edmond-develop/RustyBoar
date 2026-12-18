shader_type spatial;
render_mode specular_schlick_ggx;

// На стенках ледника координата вдоль пласта идёт по радиусу горы.
// Вершинный RGB задаёт толщу льда, альфа — примёрзший снежный карниз.
uniform vec2 center;
uniform sampler2D ice : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D frost : repeat_enable, filter_linear_mipmap;
varying vec2 uv_ice;
varying vec2 strata;
varying vec3 bump_x;
varying vec3 bump_y;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec2 radial = wp.xz - center;
	vec2 axis = normalize(radial);
	float cap = smoothstep(0.46, 0.91, abs(n.y));
	uv_ice = vec2(length(radial), wp.y) * vec2(0.39, 0.29);
	if (abs(dot(n.xz, axis)) > 0.88) {
		axis = vec2(-axis.y, axis.x);
		uv_ice.x = dot(radial, vec2(0.79, 0.61)) * 0.51;
	}
	uv_ice = mix(uv_ice, wp.xz * 0.38, cap);
	strata = vec2(wp.y * 12.0 + uv_ice.x * 2.7, max(n.y, 0.0));
	bump_x = mat3(VIEW_MATRIX) * mix(vec3(axis.x, 0.0, axis.y), vec3(1.0, 0.0, 0.0), cap);
	bump_y = mat3(VIEW_MATRIX) * vec3(0.0, 1.0 - cap, cap);
}

void fragment() {
	vec2 uv = uv_ice;
	vec3 base = texture(ice, uv).rgb;
	vec3 grain = texture(ice, uv * mat2(vec2(1.7, 0.54), vec2(-0.49, 2.45))).rgb;
	float rough = texture(frost, uv).r;
	vec2 slope = texture(relief, uv).xy * 2.0 - 1.0;
	vec3 ripple = bump_x * slope.x + bump_y * slope.y;
	float lip = 1.0 - COLOR.a;
	float snow = max(smoothstep(0.25, 0.83, lip + 0.38 * (grain.g - 0.4)), 0.86 * strata.y);
	float near = 1.0 - smoothstep(8.0, 40.0, length(VERTEX));
	float folded=strata.x*.61+sin(uv.x*2.4+uv.y)*2.1+2.7*grain.r+1.6*base.r;
	float layer=sin(folded);
	float fault=abs(sin(uv.x*8.7+uv.y*2.42+sin(uv.y*3.24)+grain.g*1.5));
	float fissure=(1.-smoothstep(.018,.087,fault))*smoothstep(.28,.65,rough)*near;
	float seam = smoothstep(0.78, 0.99, layer) * (0.25 + 0.75 * rough);
	vec3 blue = mix(vec3(0.045, 0.21, 0.34), vec3(0.48, 0.80, 0.95), base.g);
	blue *= .66+.57*grain.g-.4*fissure;
	blue += vec3(.052,.109,.13)*pow(abs(cos(folded*.36)),8.)*near;
	blue += vec3(0.19, 0.26, 0.28) * seam * near;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 col = mix(blue + rim * vec3(0.15, 0.23, 0.25), vec3(0.79, 0.88, 0.96) * (0.76 + 0.33 * grain.g), snow);
	ALBEDO = col * COLOR.rgb;
	vec3 cap_normal=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
	NORMAL=normalize(mix(NORMAL,cap_normal,.63*smoothstep(.72,.99,lip))+ripple*(.12+.32*near));
	ROUGHNESS = mix(0.16 + 0.43 * rough, 0.84, snow);
	SPECULAR = 0.48;
	EMISSION = ALBEDO * vec3(0.015, 0.042, 0.059) * (1.0 - snow);
}
