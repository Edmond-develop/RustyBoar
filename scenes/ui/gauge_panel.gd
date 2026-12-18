extends Control
## Компактные показатели в левом нижнем углу: три тонкие светящиеся дуги.
##  * внешняя, из сегментов — КОРПУС (зелёный → жёлтый → красный), в центре — число;
##  * средняя — ПАР (выносливость), тёплая; выдохся — мигает красным;
##  * внутренняя — ХОЛОД, ледяная, с метками ступеней (нога, нога, рука) и красной
##    чертой 70%; в глыбе по ней бежит золотая дуга — сколько льда откололи;
##  * когда несёшь груз, справа появляется тонкий уровень с пузырьком — УСТОЙЧИВОСТЬ.
## Когда всё в порядке, значок почти прозрачный; меняется что-то — вспыхивает.
## Дуги и свечение рисуются одним проходом SDF-шейдера (без SubViewport — без просадок на D3D12),
## поверх при необходимости дорисовываются текст, иконки и полоска устойчивости.

var player: Node

const SZ := Vector2(240, 128)
const C := Vector2(62, 64)
const R_HP := 52.0
const R_ST := 43.0
const R_FR := 35.0
const A0 := PI * 0.75          ## дуги начинаются слева внизу …
const SWEEP := PI * 1.5        ## … и идут по часовой на 270°

const GAUGE_SHADER := """
shader_type canvas_item;

uniform vec2 panel_size = vec2(240.0, 128.0);
uniform vec2 center = vec2(62.0, 64.0);
uniform float alpha = 0.4;
uniform float hp = 1.0;
uniform float st = 1.0;
uniform float fr = 0.0;
uniform float br = 0.0;
uniform float frozen = 0.0;
uniform float doom_frost = 0.7;
uniform vec3 hc = vec3(0.45, 1.0, 0.6);
uniform vec3 sc = vec3(1.0, 0.86, 0.55);
uniform vec3 fc = vec3(0.55, 0.85, 1.0);

const float A0 = 2.35619449;
const float SWEEP = 4.71238898;
const float R_HP = 52.0;
const float R_ST = 43.0;
const float R_FR = 35.0;

vec4 blend_over(vec4 dst, vec4 src) {
	vec3 pm = src.rgb * src.a;
	return vec4(pm + dst.rgb * (1.0 - src.a), src.a + dst.a * (1.0 - src.a));
}

vec2 arc_dist(vec2 d, float r, float v0, float v1) {
	float mid = A0 + 0.5 * (v0 + v1) * SWEEP;
	float half_a = 0.5 * (v1 - v0) * SWEEP;
	float cm = cos(mid);
	float sm = sin(mid);
	vec2 q = vec2(d.x * cm + d.y * sm, abs(-d.x * sm + d.y * cm));
	float ang = atan(q.y, q.x);
	float dr = abs(length(d) - r);
	float da = (ang - half_a) * r;
	return vec2(dr, da);
}

vec4 stroke_arc(vec4 dst, vec2 d, float r, float v0, float v1, float w, vec4 col) {
	if (v1 <= v0 + 0.001 || col.a <= 0.001) return dst;
	vec2 ad = arc_dist(d, r, v0, v1);
	float sd = max(ad.x - w * 0.5, ad.y);
	float cov = 1.0 - smoothstep(-0.6, 0.6, sd);
	return cov > 0.001 ? blend_over(dst, vec4(col.rgb, col.a * cov)) : dst;
}

vec4 glow_arc(vec4 dst, vec2 d, float r, float v0, float v1, float w, vec4 col) {
	if (v1 <= v0 + 0.001 || col.a <= 0.001) return dst;
	vec2 ad = arc_dist(d, r, v0, v1);
	float sd_g2 = max(ad.x - (w + 6.0) * 0.5, ad.y - 2.0);
	float sd_g1 = max(ad.x - (w + 2.5) * 0.5, ad.y - 0.8);
	float sd_c = max(ad.x - w * 0.5, ad.y);
	float c2 = 1.0 - smoothstep(-0.7, 0.7, sd_g2);
	float c1 = 1.0 - smoothstep(-0.6, 0.6, sd_g1);
	float c0 = 1.0 - smoothstep(-0.55, 0.55, sd_c);
	if (c2 > 0.001) dst = blend_over(dst, vec4(col.rgb, col.a * 0.18 * c2));
	if (c1 > 0.001) dst = blend_over(dst, vec4(col.rgb, col.a * 0.35 * c1));
	if (c0 > 0.001) dst = blend_over(dst, vec4(col.rgb, col.a * c0));
	return dst;
}

vec4 draw_tick(vec4 dst, vec2 d, float r, float v, float len, float w, vec4 col) {
	float a = A0 + clamp(v, 0.0, 1.0) * SWEEP;
	float ca = cos(a);
	float sa = sin(a);
	vec2 q = vec2(d.x * ca + d.y * sa - r, abs(-d.x * sa + d.y * ca));
	float sd = max(abs(q.x) - len * 0.5, q.y - w * 0.5);
	float cov = 1.0 - smoothstep(-0.55, 0.55, sd);
	return cov > 0.001 ? blend_over(dst, vec4(col.rgb, col.a * cov)) : dst;
}

void fragment() {
	vec2 p = UV * panel_size;
	vec2 d = p - center;
	float dist = length(d);
	if (dist > R_HP + 14.0 || alpha <= 0.002) {
		COLOR = vec4(0.0);
	} else {
		vec4 out_pm = vec4(0.0);
		vec3 bg = vec3(0.02, 0.03, 0.05);
		out_pm = blend_over(out_pm, vec4(bg, 0.22 * alpha * (1.0 - smoothstep(R_HP + 9.4, R_HP + 10.6, dist))));
		out_pm = blend_over(out_pm, vec4(bg, 0.30 * alpha * (1.0 - smoothstep(R_HP + 6.4, R_HP + 7.6, dist))));
		out_pm = blend_over(out_pm, vec4(bg, 0.35 * alpha * (1.0 - smoothstep(R_FR - 6.6, R_FR - 5.4, dist))));
		float ring = 1.0 - smoothstep(-0.6, 0.6, abs(dist - (R_HP + 7.5)) - 0.5);
		if (ring > 0.001) out_pm = blend_over(out_pm, vec4(1.0, 1.0, 1.0, 0.1 * alpha * ring));

		vec4 track = vec4(1.0, 1.0, 1.0, 0.12 * alpha);
		out_pm = stroke_arc(out_pm, d, R_HP, 0.0, 1.0, 5.0, track);
		out_pm = stroke_arc(out_pm, d, R_ST, 0.0, 1.0, 3.0, track);
		out_pm = stroke_arc(out_pm, d, R_FR, 0.0, 1.0, 3.0, track);

		// HP segments (20) — проверяем только 3 ближайших по углу сегмента
		if (hp > 0.001 && abs(dist - R_HP) < 8.0) {
			float mid0 = A0 + 0.5 * SWEEP;
			vec2 q0 = vec2(d.x * cos(mid0) + d.y * sin(mid0), -d.x * sin(mid0) + d.y * cos(mid0));
			float ang0 = atan(q0.y, q0.x);
			float u = (ang0 + 0.5 * SWEEP) / SWEEP;
			int kc = clamp(int(floor(u * 20.0)), 0, 19);
			for (int off = -1; off <= 1; off++) {
				int k = kc + off;
				if (k < 0 || k >= 20) continue;
				float v0 = float(k) / 20.0 + 0.006;
				float v1 = min(float(k + 1) / 20.0 - 0.006, hp);
				out_pm = glow_arc(out_pm, d, R_HP, v0, v1, 5.0, vec4(hc, alpha));
			}
		}

		if (st > 0.001 && abs(dist - R_ST) < 6.0) {
			out_pm = glow_arc(out_pm, d, R_ST, 0.0, st, 3.0, vec4(sc, alpha));
		}
		if (fr > 0.001 && abs(dist - R_FR) < 6.0) {
			out_pm = glow_arc(out_pm, d, R_FR, 0.0, fr, 3.0, vec4(fc, alpha));
		}
		if (frozen > 0.5 && br > 0.001 && abs(dist - R_FR) < 6.0) {
			out_pm = glow_arc(out_pm, d, R_FR, 0.0, br, 3.0, vec4(1.0, 0.8, 0.3, alpha));
		}
		if (abs(dist - R_FR) < 6.0) {
			vec4 tk = vec4(0.85, 0.95, 1.0, 0.55 * alpha);
			out_pm = draw_tick(out_pm, d, R_FR, 0.25, 7.0, 1.4, tk);
			out_pm = draw_tick(out_pm, d, R_FR, 0.50, 7.0, 1.4, tk);
			out_pm = draw_tick(out_pm, d, R_FR, 0.75, 7.0, 1.4, tk);
			out_pm = draw_tick(out_pm, d, R_FR, doom_frost, 9.0, 2.2, vec4(1.0, 0.3, 0.25, 0.9 * alpha));
		}
		COLOR = vec4(out_pm.rgb / max(out_pm.a, 1e-4), out_pm.a);
	}
}
"""

static var _shader: Shader

var _t := 0.0
var _hp := 1.0
var _st := 1.0
var _fr := 0.0
var _br := 0.0
var _last := Vector3(1, 1, 0)  ## прошлые значения (корпус, пар, холод)
var _wake := [0.0, 0.0, 0.0]  ## вспышка каждой дуги (0..1)
var _hit := 0.0
var _alpha := 0.4
var _lvl := 0.0
var _bubble := 0.0
var _font: Font
var _rings: ColorRect
var _ring_mat: ShaderMaterial
var _painter: Control
var _sig := ""


class Painter extends Control:
	var owner_gauge: Control
	func _draw() -> void:
		owner_gauge._paint(self)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.0
	anchor_right = 0.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 14.0
	offset_right = 14.0 + SZ.x
	offset_top = -SZ.y - 12.0
	offset_bottom = -12.0
	_font = ThemeDB.fallback_font
	if _shader == null:
		_shader = Shader.new()
		_shader.code = GAUGE_SHADER
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = _shader
	_ring_mat.set_shader_parameter("panel_size", SZ)
	_ring_mat.set_shader_parameter("center", C)
	_rings = ColorRect.new()
	_rings.size = SZ
	_rings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rings.color = Color.WHITE
	_rings.material = _ring_mat
	add_child(_rings)
	_painter = Painter.new()
	_painter.owner_gauge = self
	_painter.size = SZ
	_painter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_painter)


func _colors(frozen: bool) -> Array:
	var hp := _hp
	var hc := Color(1.0, 0.25, 0.2).lerp(Color(1.0, 0.78, 0.25), clampf(hp * 2.0, 0.0, 1.0)).lerp(Color(0.45, 1.0, 0.6), clampf(hp * 2.0 - 1.0, 0.0, 1.0))
	if hp < 0.25 and fmod(_t, 0.5) < 0.25:
		hc = hc.lightened(0.4)
	hc = hc.lerp(Color(1, 1, 1), _hit * 0.6)
	var exhausted := float(player._exhausted_timer) > 0.0
	var sc := Color(1.0, 0.86, 0.55)
	if exhausted:
		sc = Color(1.0, 0.3, 0.25) if fmod(_t, 0.4) < 0.2 else Color(1.0, 0.55, 0.4)
	var fc := Color(0.55, 0.85, 1.0)
	if bool(player.doomed) and fmod(_t, 0.35) < 0.17:
		fc = Color(0.9, 0.95, 1.0)
	return [hc, sc, fc, exhausted, frozen]


func _process(delta: float) -> void:
	_t += delta
	if player == null or not is_instance_valid(player):
		return
	var hp: float = clampf(float(player.health) / float(player.max_health), 0.0, 1.0)
	var st: float = clampf(float(player.stamina) / float(player.stamina_max), 0.0, 1.0)
	var frozen: bool = player.is_frozen
	var fr: float = 1.0 if frozen else clampf(float(player.frost) / float(player.frost_max), 0.0, 1.0)
	var now := Vector3(hp, st, fr)
	for k in 3:
		if absf(now[k] - _last[k]) > 0.0005:
			_wake[k] = 1.0
		else:
			_wake[k] = maxf(_wake[k] - delta * 0.35, 0.0)
	if hp < _last.x - 0.004:
		_hit = 1.0
	_last = now
	_hit = maxf(_hit - delta * 2.5, 0.0)
	_hp = lerpf(_hp, hp, clampf(delta * 6.0, 0.0, 1.0))
	_st = lerpf(_st, st, clampf(delta * 8.0, 0.0, 1.0))
	_fr = lerpf(_fr, fr, clampf(delta * 6.0, 0.0, 1.0))
	_br = lerpf(_br, float(player._break_progress) if frozen else 0.0, clampf(delta * 8.0, 0.0, 1.0))
	# насколько видно: всё хорошо — еле-еле; что-то меняется или плохо — ярко
	var need := 0.32
	need = maxf(need, float(_wake.max()))
	if hp < 0.4 or fr > 0.01 or st < 0.98 or frozen:
		need = maxf(need, 0.85)
	var carrying: bool = player.held_parcel != null and int(player._carry_mode()) != 2
	if carrying:
		need = 1.0
	_alpha = move_toward(_alpha, need, delta * (3.0 if need > _alpha else 0.8))
	_lvl = move_toward(_lvl, 1.0 if carrying else 0.0, delta * 4.0)
	var inst: float = float(player.instability) if carrying else 0.0
	var wob := clampf(sin(_t * 1.7) * 1.4 + sin(_t * 4.3) * 0.3, -1.0, 1.0)
	_bubble = lerpf(_bubble, clampf(inst * wob * 1.15, -1.0, 1.0), clampf(delta * 6.0, 0.0, 1.0))
	visible = not bool(player.is_dead)
	if not visible:
		return

	var cols := _colors(frozen)
	var hc: Color = cols[0]
	var sc: Color = cols[1]
	var fc: Color = cols[2]
	if _ring_mat != null:
		_ring_mat.set_shader_parameter("alpha", _alpha)
		_ring_mat.set_shader_parameter("hp", _hp)
		_ring_mat.set_shader_parameter("st", _st)
		_ring_mat.set_shader_parameter("fr", _fr)
		_ring_mat.set_shader_parameter("br", _br)
		_ring_mat.set_shader_parameter("frozen", 1.0 if frozen else 0.0)
		_ring_mat.set_shader_parameter("doom_frost", float(player.doom_frost))
		_ring_mat.set_shader_parameter("hc", Vector3(hc.r, hc.g, hc.b))
		_ring_mat.set_shader_parameter("sc", Vector3(sc.r, sc.g, sc.b))
		_ring_mat.set_shader_parameter("fc", Vector3(fc.r, fc.g, fc.b))
	if _hit > 0.01:
		var jit := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _hit * 3.0
		_rings.position = jit
		_painter.position = jit
	elif _rings.position != Vector2.ZERO:
		_rings.position = Vector2.ZERO
		_painter.position = Vector2.ZERO

	# Текст, иконки и уровень устойчивости перерисовываются только при реальном изменении (никаких дуг/SubViewport)
	var blink := ""
	if _hp < 0.25:
		blink += "h%d" % int(fmod(_t, 0.5) < 0.25)
	if bool(cols[3]):
		blink += "e%d" % int(fmod(_t, 0.4) < 0.2)
	if bool(player.doomed):
		blink += "d%d" % int(fmod(_t, 0.35) < 0.17)
	var sig := "%d|%d|%d|%d|%s|%d|%d" % [roundi(_hp * 100.0), roundi(_alpha * 40.0),
		roundi(_lvl * 40.0), roundi(_bubble * 60.0), blink, int(bool(cols[3])), int(bool(player.doomed))]
	if carrying:
		sig += "|%d" % roundi(float(player.instability) * 30.0)
	if _hit > 0.01:
		sig += "#%d" % roundi(_hit * 20.0)
	if sig != _sig:
		_sig = sig
		_painter.queue_redraw()


var ci: CanvasItem


func _icon(kind: int, p: Vector2, col: Color) -> void:
	match kind:
		0:
			# щиток корпуса
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-3.5, -4), p + Vector2(3.5, -4), p + Vector2(3.5, 0), p + Vector2(0, 4.5), p + Vector2(-3.5, 0)]), col)
		1:
			# струйки пара
			for k in 3:
				var x := -3.0 + k * 3.0
				ci.draw_polyline(PackedVector2Array([p + Vector2(x, 4), p + Vector2(x + 1.2, 1.5), p + Vector2(x - 0.8, -1), p + Vector2(x + 0.6, -4)]), col, 1.2, true)
		_:
			# снежинка
			for k in 3:
				var a := k * PI / 3.0
				var d := Vector2(cos(a), sin(a)) * 4.0
				ci.draw_line(p - d, p + d, col, 1.3, true)


func _text(s: String, at: Vector2, sz: int, col: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	ci.draw_string(_font, at - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _paint(canvas: CanvasItem) -> void:
	ci = canvas
	if player == null or not is_instance_valid(player):
		return
	var al := _alpha
	if al <= 0.002:
		return
	var cols := _colors(bool(player.is_frozen))
	var hc: Color = cols[0]
	var sc: Color = cols[1]
	var fc: Color = cols[2]
	var exhausted := bool(cols[3])
	var doomed := bool(player.doomed)

	# --- значки в нижнем промежутке между концами дуг: щиток, пар, снежинка
	var ends := [[0, hc], [1, sc], [2, fc]]
	for k in 3:
		var col: Color = ends[k][1]
		col.a = 0.9 * al
		_icon(int(ends[k][0]), C + Vector2(-15.0 + k * 15.0, R_HP - 3.0), col)

	# --- число в центре
	var num := str(roundi(_hp * 100.0))
	_text(num, C + Vector2(0, 7), 20, Color(1, 1, 1, 0.92 * al))
	_text("корпус", C + Vector2(0, 18), 8, Color(1, 1, 1, 0.55 * al))
	if exhausted:
		_text("выдохся", C + Vector2(0, -12), 8, Color(1.0, 0.5, 0.4, al))
	elif doomed:
		_text("вмерзаю!", C + Vector2(0, -12), 8, Color(0.75, 0.9, 1.0, al))

	# --- уровень устойчивости (с грузом)
	if _lvl > 0.01:
		var k2 := smoothstep(0.0, 1.0, _lvl)
		var x0 := C.x + R_HP + 16.0
		var y := C.y + 2.0
		var w := 104.0 * k2
		var stab := 1.0 - (float(player.instability) if player.held_parcel != null else 0.0)
		var lc := Color(0.75, 1.0, 0.5).lerp(Color(1.0, 0.3, 0.25), clampf((0.6 - stab) / 0.4, 0.0, 1.0))
		lc.a = k2
		ci.draw_rect(Rect2(x0 - 2, y - 9, w + 4, 18), Color(0.02, 0.03, 0.05, 0.35 * k2))
		ci.draw_line(Vector2(x0, y), Vector2(x0 + w, y), Color(1, 1, 1, 0.18 * k2), 6.0, true)
		ci.draw_line(Vector2(x0, y - 7), Vector2(x0, y + 7), Color(1, 1, 1, 0.5 * k2), 1.5)
		ci.draw_line(Vector2(x0 + w, y - 7), Vector2(x0 + w, y + 7), Color(1, 1, 1, 0.5 * k2), 1.5)
		var mid := x0 + w * 0.5
		ci.draw_line(Vector2(mid - 9, y - 6), Vector2(mid - 9, y + 6), Color(1, 1, 1, 0.35 * k2), 1.0)
		ci.draw_line(Vector2(mid + 9, y - 6), Vector2(mid + 9, y + 6), Color(1, 1, 1, 0.35 * k2), 1.0)
		var bx := mid + _bubble * (w * 0.5 - 8.0)
		ci.draw_line(Vector2(bx - 7, y), Vector2(bx + 7, y), Color(lc.r, lc.g, lc.b, 0.3 * k2), 12.0, true)
		ci.draw_line(Vector2(bx - 6, y), Vector2(bx + 6, y), lc, 6.0, true)
		ci.draw_string(_font, Vector2(x0, y - 12), "устойчивость", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, 0.6 * k2))
