shader_type canvas_item;
// Стекло визора изнутри (только у своего игрока):
//  * frost 0..1 — с краёв нарастают морозные узоры («папоротники»), чем сильнее обледенение;
//  * wet 0..1 — после воды по стеклу ползут капли и стекают вниз;
//  * splash 0..1 — миг всплеска: стекло заливает водой.

uniform float frost : hint_range(0.0, 1.0) = 0.0;
uniform float wet : hint_range(0.0, 1.0) = 0.0;
uniform float splash : hint_range(0.0, 1.0) = 0.0;
uniform float frozen : hint_range(0.0, 1.0) = 0.0;
uniform float jolt : hint_range(0.0, 1.0) = 0.0;
uniform float freeze_flash : hint_range(0.0, 1.0) = 0.0;
uniform float aspect = 1.777;

vec2 h22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// Грани кристалла Вороного: x = расстояние до ребра, y = id грани
vec2 crystal_cells(vec2 p) {
	vec2 ip = floor(p);
	vec2 fp = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = h22(ip + g);
			vec2 r = g + o - fp;
			float d = dot(r, r);
			if (d < f1) {
				f2 = f1;
				f1 = d;
				id = o.x;
			} else if (d < f2) {
				f2 = d;
			}
		}
	}
	return vec2(sqrt(f2) - sqrt(f1), id);
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		s += noise(p) * a;
		p = p * 2.07 + vec2(3.1, 1.7);
		a *= 0.5;
	}
	return s;
}

// капли: сетка ячеек, в каждой — своя капля, которая медленно сползает
vec2 drops(vec2 uv, float t, float scale) {
	vec2 g = uv * vec2(scale * aspect, scale);
	vec2 id = floor(g);
	float r = h21(id);
	g.y += t * (0.05 + r * 0.25);
	id = floor(g);
	vec2 f = fract(g) - 0.5;
	float rr = h21(id + 7.0);
	vec2 c = vec2(rr - 0.5, h21(id + 13.0) - 0.5) * 0.6;
	float d = length((f - c) * vec2(1.0, 0.8));
	float size = 0.08 + 0.18 * rr;
	float on = step(0.8, h21(id + 3.0));
	float drop = smoothstep(size, size * 0.6, d) * on;
	float rim = (smoothstep(size, size * 0.85, d) - smoothstep(size * 0.85, size * 0.6, d)) * on;
	return vec2(drop, rim);
}

void fragment() {
	vec2 uv = UV;
	vec2 c = (uv - 0.5) * vec2(aspect, 1.0);
	float edge = length(c) / length(vec2(aspect, 1.0) * 0.5);       // 0 в центре, 1 в углу
	vec4 col = vec4(0.0);

	// иней с краёв (мягкие морозные узоры без квадратных стыков)
	if (frost > 0.01) {
		float ang_f = atan(c.y, c.x);
		float n = fbm(uv * vec2(aspect, 1.0) * 4.5 + 3.7);
		float n2 = fbm(vec2(cos(ang_f) * 3.2 + sin(ang_f * 5.0) * 0.35, sin(ang_f) * 3.2) + edge * 2.4);
		float reach = mix(1.06, 0.62, frost);
		float m = smoothstep(reach, reach + 0.24, edge + (n - 0.5) * 0.22);
		float feather = smoothstep(0.38, 0.82, n * 0.6 + n2 * 0.4);
		float a = m * (0.20 + 0.45 * feather) * (0.45 + 0.45 * frost);
		col = mix(col, vec4(0.86, 0.94, 1.0, a), a);
	}
	// капли воды
	if (wet > 0.01) {
		vec2 d1 = drops(uv, TIME, 6.0);
		vec2 d2 = drops(uv + 0.37, TIME * 1.3, 11.0);
		float dr = max(d1.x, d2.x * 0.6);
		float rim = max(d1.y, d2.y * 0.6);
		float a = (dr * 0.12 + rim * 0.3) * wet;
		col = mix(col, vec4(0.85, 0.95, 1.0, a), a);
	}
	// всплеск
	if (splash > 0.01) {
		float w = fbm(uv * vec2(aspect, 1.0) * 3.0 + TIME * 2.0);
		float a = splash * (0.45 + 0.35 * w);
		col = mix(col, vec4(0.55, 0.75, 0.82, a), a);
	}
	// кристальные грани льда по краям экрана + резкая вспышка замерзания (в 1-м лице сразу ясно, что ты в глыбе)
	if (frozen > 0.01) {
		float ang = atan(c.y, c.x);
		vec2 vc = crystal_cells(c * 4.8 + vec2(3.1, 7.4));
		vec2 vc_fine = crystal_cells(c * 11.5 - vec2(1.7, 5.2));
		float plate_edge = 1.0 - smoothstep(0.0, 0.085, vc.x);
		float fine_crack = (1.0 - smoothstep(0.0, 0.055, vc_fine.x)) * 0.55;
		float shards = abs(sin(ang * 7.0 + 0.6)) * 0.14 + abs(cos(ang * 13.0 - 1.1)) * 0.07;
		float frame = smoothstep(0.62, 1.04, edge + shards*.74);
		float inner_veil = smoothstep(0.37, 0.84, edge) * 0.075;
		float ring_flash = freeze_flash * (0.045 + 0.32 * smoothstep(0.0, 0.55, edge + plate_edge * 0.4));
		float fa = clamp(frozen * (frame * (0.42 + 0.24 * vc.y + 0.34 * plate_edge + fine_crack) + inner_veil) + ring_flash, 0.0, 0.72);
		vec3 ice_deep = mix(vec3(0.18, 0.54, 0.80), vec3(0.40, 0.76, 0.96), vc.y);
		vec3 fcol = mix(ice_deep, vec3(0.90, 0.98, 1.0), clamp(plate_edge * 0.78 + fine_crack * 0.5 + jolt * 0.55 + freeze_flash * 0.65, 0.0, 1.0));
		col = mix(col, vec4(fcol, fa), fa);
	}
	COLOR = col;
}
