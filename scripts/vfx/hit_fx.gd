class_name HitFX
## What you see where a blow lands: a drawn flash whose shape depends on the attack, and
## thin streaks flying off. HitFX.play(parent, position, color, HitFX.Kind.SLASH)

## SLASH = blades, BLUNT = fists, hammers and tanks, MAGIC = shots and spells, HEAL,
## BLOCK = a shield took it, EMBER = damage over time (streaks only).
enum Kind { SLASH, BLUNT, MAGIC, HEAL, BLOCK, EMBER }

## Size of the flash in the world, for a normal and a big hit.
const SIZE := 1.5
const BIG_SIZE := 2.7
## Cuts are thin, so they are drawn larger than the rest.
const SLASH_SCALE := 1.45
## Seconds the flash lasts.
const TIME := 0.24
const BIG_TIME := 0.36
## How many streaks fly off with the effects on Full.
const STREAKS := 7
const BIG_STREAKS := 16
## The shape each kind draws (see impact.gdshader). -1 = none.
const SHAPES := [0.0, 1.0, 2.0, 3.0, 2.0, -1.0]

static var _material: ShaderMaterial
static var _motion := {}


## The kind of a fighter's own attacks.
static func kind_of(data: FighterData) -> int:
	match UltFX.style_of(data):
		UltFX.Style.HEAVY: return Kind.BLUNT
		UltFX.Style.BLADE: return Kind.SLASH
	return Kind.MAGIC


static func play(parent: Node, pos: Vector3, color: Color, kind: int, big := false) -> void:
	if Options.num("effects") == 0:
		return
	if SHAPES[kind] >= 0.0:
		_flash(parent, pos, color, kind, big)
	if kind != Kind.HEAL:
		_streaks(parent, pos, color, big)


static func _flash(parent: Node, pos: Vector3, color: Color, kind: int, big: bool) -> void:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/impact.gdshader")
		_material.render_priority = 10  # over the fighters, under the numbers
	var mi := MeshInstance3D.new()
	mi.mesh = MeshKit.quad(1.0)
	mi.material_override = _material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.position = pos
	mi.scale = Vector3.ONE * (BIG_SIZE if big else SIZE) * randf_range(0.9, 1.1) * (SLASH_SCALE if kind == Kind.SLASH else 1.0)
	mi.set_instance_shader_parameter("tint", color)
	mi.set_instance_shader_parameter("kind", SHAPES[kind])
	mi.set_instance_shader_parameter("seed", randf())
	mi.set_instance_shader_parameter("angle", _angle(kind))
	var seconds := BIG_TIME if big else TIME
	if kind == Kind.HEAL:
		seconds = 0.7
	var t := mi.create_tween()
	t.tween_method(func(v: float): mi.set_instance_shader_parameter("progress", v), 0.0, 1.0, seconds)
	t.tween_callback(mi.queue_free)


## Cuts go diagonally, from either side. The other shapes can point anywhere.
static func _angle(kind: int) -> float:
	if kind != Kind.SLASH:
		return randf() * TAU if kind == Kind.BLUNT else 0.0
	return deg_to_rad(randf_range(25.0, 50.0)) * (1.0 if randf() < 0.5 else -1.0)


static func _streaks(parent: Node, pos: Vector3, color: Color, big: bool) -> void:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = BIG_STREAKS if big else STREAKS
	if Options.num("effects") == 1:
		p.amount /= 2
	p.lifetime = 0.34 if big else 0.24
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	p.process_material = _streak_motion(big)
	p.draw_pass_1 = MeshKit.box(Vector3(0.035, 0.6, 0.035) if big else Vector3(0.025, 0.36, 0.025))
	p.material_override = VFX.shared_glow(color.lightened(0.35), 2.5)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.position = pos
	p.emitting = true
	VFX.free_later(p, p.lifetime + 0.3)


## Fast at first, then braking hard. Shared: a new one per hit would compile its shader every time.
static func _streak_motion(big: bool) -> ParticleProcessMaterial:
	if _motion.has(big):
		return _motion[big]
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.25 if big else 0.15
	m.direction = Vector3(0, 1, 0)
	m.spread = 180.0
	m.initial_velocity_min = 7.0 if big else 4.5
	m.initial_velocity_max = 14.0 if big else 9.0
	m.gravity = Vector3.ZERO
	m.damping_min = 22.0
	m.damping_max = 30.0
	m.scale_min = 0.6
	m.scale_max = 1.3
	m.scale_curve = VFX.fade_curve()
	_motion[big] = m
	return m


## Shows every shape once out of sight, so its first use doesn't stutter (see VFX.warm_up).
static func warm_up(parent: Node, pos: Vector3) -> void:
	for big in [false, true]:
		play(parent, pos, Color.WHITE, Kind.SLASH, big)
