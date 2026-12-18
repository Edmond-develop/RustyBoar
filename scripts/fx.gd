class_name FX
extends RefCounted
## Помощник: быстро создаёт простые системы частиц из кода
## (осколки, брызги, снег, искры), чтобы не описывать их вручную в сценах.


## one_shot = true — разовый всплеск (вызывай restart()), false — постоянный поток.
static func particles(color: Color, amount: int, lifetime: float, size: float,
		speed_min: float, speed_max: float, gravity: Vector3,
		spread: float = 180.0, one_shot: bool = true, emissive: bool = false) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = one_shot
	p.explosiveness = 0.95 if one_shot else 0.0
	p.emitting = false

	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = spread
	pm.initial_velocity_min = speed_min
	pm.initial_velocity_max = speed_max
	pm.gravity = gravity
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = curve
	pm.scale_curve = curve_tex
	p.process_material = pm

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emissive:
		mat.emission_enabled = true
		mat.emission = Color(color.r, color.g, color.b)
		mat.emission_energy_multiplier = 3.0
	else:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = mat
	p.draw_pass_1 = mesh
	return p


## Задать частицам область появления в виде коробки.
static func set_box(p: GPUParticles3D, extents: Vector3) -> void:
	var pm := p.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents


# При ударе отрываются до двух деталей. Эмиттеры независимые, но их
# материалы, кривые и сетки одинаковы и готовятся при сборке костюма.
enum LimbFX { OIL, BOLTS, STEAM, SPARK, DRIP }
static var _limb_fx := []


static func prepare_limb_fx() -> void:
	if not _limb_fx.is_empty():
		return
	for p in [
		particles(Color(0.28, 0.16, 0.05, 0.95), 26, 0.9, 0.022, 2.0, 4.5, Vector3(0, -9, 0), 50.0),
		particles(Color(0.72, 0.72, 0.75, 1.0), 8, 1.2, 0.02, 2.5, 5.0, Vector3(0, -12, 0), 80.0),
		particles(Color(0.95, 0.97, 1.0, 0.4), 16, 1.4, 0.12, 0.4, 1.2, Vector3(0, 0.8, 0), 40.0),
		particles(Color(1.0, 0.78, 0.35, 1.0), 10, 0.3, 0.012, 1.0, 2.4, Vector3(0, -9, 0), 70.0, true, true),
		particles(Color(0.32, 0.18, 0.05, 0.9), 6, 0.8, 0.014, 0.0, 0.3, Vector3(0, -6, 0), 15.0, false),
	]:
		_limb_fx.append([p.amount, p.lifetime, p.one_shot, p.explosiveness, p.process_material, p.draw_pass_1])
		p.free()


static func limb_particles(kind: LimbFX) -> GPUParticles3D:
	prepare_limb_fx()
	var config: Array = _limb_fx[kind]
	var p := GPUParticles3D.new()
	p.amount = config[0]
	p.lifetime = config[1]
	p.one_shot = config[2]
	p.explosiveness = config[3]
	p.emitting = false
	p.process_material = config[4]
	p.draw_pass_1 = config[5]
	return p
