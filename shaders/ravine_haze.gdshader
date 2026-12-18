shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 half_size;
varying vec3 origin;
varying vec3 local;

void vertex() {
	origin = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	local = VERTEX;
}

void fragment() {
	// Длина видимого участка луча внутри ущелья до первой непрозрачной поверхности.
	float z = textureLod(depth_map, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z = z * 2.0 - 1.0;
#endif
	vec4 point = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec3 ray = local - origin;
	vec3 safe = mix(vec3(0.00001), ray, greaterThan(abs(ray), vec3(0.00001)));
	vec3 near_t = min((-half_size - origin) / safe, (half_size - origin) / safe);
	float a = max(0.0, max(near_t.x, max(near_t.y, near_t.z)));
	float b = min(1.0, length(point.xyz) / max(point.w * length(ray), 0.00001));
	vec3 mid = origin + ray * ((a + b) * 0.5);
	float low = smoothstep(0.0, 0.73, 0.5 - mid.y / (2.0 * half_size.y));
	vec2 blend = smoothstep(vec2(0.0), vec2(7.0), half_size.xz - abs(mid.xz));
	float path = max(b - a, 0.0) * length(ray) * blend.x * blend.y;
	float density = low * (0.059 + 0.008 * sin(dot(mid, vec3(0.32,0.64,0.23)) + TIME * 0.23));
	ALBEDO = mix(vec3(0.28, 0.365, 0.46), vec3(0.038, 0.079, 0.14), low);
	ALPHA = 1.0 - exp(-density * path);
}
