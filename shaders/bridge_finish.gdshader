shader_type spatial;

// В моделях UV хранит металличность и шероховатость. Минус у древесины.
uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 local;
varying vec3 face;

void vertex() {
	local = VERTEX;
	face = NORMAL;
}

void fragment() {
	vec3 col = COLOR.rgb;
	float rough = abs(UV.y);
	if (UV.y < 0.0) {
		// Ворота стоят по Y. У щита обе доски идут вдоль Z.
		bool upright = abs(local.x) > 0.85 && local.y < 2.69;
		vec2 uv = upright ? vec2(local.y, local.x + local.z) :
			(abs(local.z) < 0.17 && local.y > 2.69 ?
			vec2(local.x, local.y + local.z) : vec2(local.z, local.x + local.y));
		uv = uv * vec2(0.46, 0.33) + vec2(0.17, 0.5);
		vec3 texel = texture(grain, uv).rgb;
		col = mix(texel * (0.51 + 1.32 * col), col, 0.24);
		rough = 0.84 - 0.22 * texel.r;
	} else if (UV.y < 1.0) {
		vec2 uv = abs(face.x) > 0.65 ? local.zy : vec2(local.x, local.y + local.z);
		float wear = texture(grain, uv * 0.41).r - 0.22;
		col *= 1.0 + wear * 0.42;
		rough += wear * 0.24;
	}
	ALBEDO = col;
	METALLIC = UV.x;
	ROUGHNESS = clamp(rough, 0.19, 0.95);
	EMISSION = col * (UV.y > 1.0 ? 2.4 : 0.055);
}
