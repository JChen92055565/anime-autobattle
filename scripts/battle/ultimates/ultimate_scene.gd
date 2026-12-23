class_name UltimateScene
extends Node3D
## The base of every ultimate cutscene. The fight stands still, the lights go down, and
## the hero gets a few seconds of their own. Each hero's scene is its own file next to
## this one: it lists what happens when in _script(), using the helpers below.
##
## The damage is the same as without a scene. strike(share) deals a part of it, and
## whatever is left is dealt at the end (also when the player skips).

## Every scene there is, in the order of FighterData.ultimate_scene (0 = none).
const LIST := [
	"",
	"res://scripts/battle/ultimates/total_eclipse.gd",
	"res://scripts/battle/ultimates/foxfire_dominion.gd",
	"res://scripts/battle/ultimates/final_supper.gd",
	"res://scripts/battle/ultimates/last_light.gd",
]
const SOFT_BALL := preload("res://shaders/soft_ball.gdshader")
## Where the hero stands during the scene: in front of everyone, so nobody is in the way.
const MARK := Vector3(-1.3, 0, 2.7)
## Light of a scene that is fully dark, as a share of the normal light.
const DARKEST := 0.1

var battle: Battle
var hero: Fighter
var accent := Color.WHITE

## Read by Main every frame.
var cam_position := Vector3(0, 2, 8)
var cam_target := Vector3(0, 1, 0)
var cam_fov := 40.0
## 0 = the light of the world, 1 = nearly black.
var darkness := 0.0

var length := 4.0
var _clock := 0.0
## [second, Callable], in the order they were added.
var _events: Array = []
## Damage each enemy still has to take. Fighter -> amount.
var _owed := {}
var _cam_tween: Tween
var _over := false
## A hero the scene hid, or enemies it moved, are put back at the end.
var _moved: Array[Fighter] = []


## The scene of this fighter, or null if they have none.
static func create(f: Fighter) -> UltimateScene:
	if f.data.ultimate_scene == 0:
		return null
	var out: UltimateScene = load(LIST[f.data.ultimate_scene]).new()
	out.hero = f
	out.battle = f.battle
	out.accent = f.data.accent_color
	return out


func _ready() -> void:
	var amount := hero.attack_power() * hero.data.ultimate_mult
	for foe in battle.enemies_of(hero):
		_owed[foe] = amount * randf_range(0.95, 1.05)
	hero.begin_scene()
	hero.teleport(MARK, Vector3(1, 0, 0.35))
	_script()
	_everyone(func(f: Fighter): f.show_extras(false))


## What happens when. Filled in by each scene.
func _script() -> void:
	pass


func _process(delta: float) -> void:
	_clock += delta
	if not is_instance_valid(hero) or not hero.alive:
		finish()
		return
	while not _events.is_empty() and _events[0][0] <= _clock and not _over:
		var event: Array = _events.pop_front()
		(event[1] as Callable).call()
	if _clock >= length:
		finish()


## The player tapped: straight to the damage.
func skip() -> void:
	finish()


func finish() -> void:
	if _over:
		return
	_over = true
	if is_instance_valid(hero) and hero.alive:
		_pay_all()
	# Freed enemies stay out of this: is_instance_valid first.
	for f in _moved:
		if is_instance_valid(f) and f.alive:
			f.position = f.home_position
	look_at_everyone()
	_everyone(func(f: Fighter): f.show_extras(true))
	if is_instance_valid(hero) and hero.alive:
		hero.end_scene()
	battle.end_scene(self)
	if is_instance_valid(hero) and hero.alive:
		hero.ultimate_extra()
	queue_free()


# --- Who is in the picture --------------------------------------------------------------

func _everyone(what: Callable) -> void:
	for f in battle.team + battle.enemies:
		if is_instance_valid(f):
			what.call(f)


## Only the hero is visible.
func look_at_hero() -> void:
	_everyone(func(f: Fighter): f.visible = f == hero)
	battle.show_pet(false)


## Only the enemies are visible (and the hero, if with_hero).
func look_at_foes(with_hero := false) -> void:
	_everyone(func(f: Fighter): f.visible = f.is_enemy or (with_hero and f == hero))
	battle.show_pet(false)


func look_at_everyone() -> void:
	_everyone(func(f: Fighter): f.visible = true)
	battle.show_pet(true)


# --- Timeline -------------------------------------------------------------------------

## Calls `what` when the scene is `second` seconds old. Add them in the right order.
func at(second: float, what: Callable) -> void:
	_events.append([second, what])


# --- Damage ---------------------------------------------------------------------------

func foes() -> Array[Fighter]:
	return battle.enemies_of(hero)


## Middle of the enemies, on the ground.
func foe_center() -> Vector3:
	var list := foes()
	if list.is_empty():
		return Vector3(2.5, 0, 0)
	var sum := Vector3.ZERO
	for f in list:
		sum += f.home_position
	return sum / list.size()


## Deals a share of the damage to one enemy. Nobody dies before the last blow: a hit that
## would kill waits until then.
func strike(foe: Fighter, share: float, reaction := HitReaction.FLINCH, from := Vector3.INF) -> void:
	if not is_instance_valid(foe) or not foe.alive or not _owed.has(foe):
		return
	HitReaction.play(foe, reaction, hero.position if from == Vector3.INF else from)
	var damage: float = minf(hero.attack_power() * hero.data.ultimate_mult * share, _owed[foe])
	if damage < foe.hp + foe.shield_hp:
		_owed[foe] -= damage
		foe.take_damage(damage, false, accent, false, false, hero.uid, HitFX.kind_of(hero.data))


## The last blow: everything that is still owed, to everybody.
func final_blow(reaction := HitReaction.LAUNCH, from := Vector3.INF) -> void:
	for foe in foes():
		HitReaction.play(foe, reaction, hero.position if from == Vector3.INF else from)
	_pay_all()
	battle.on_hit(true, false)


func _pay_all() -> void:
	for foe in foes():
		var owed: float = _owed.get(foe, 0.0)
		_owed.erase(foe)
		if owed > 0.0:
			foe.take_damage(owed, true, accent, true, false, hero.uid, HitFX.kind_of(hero.data))


# --- Camera and light -----------------------------------------------------------------

## Jumps to a new shot.
func cut(from: Vector3, to: Vector3, fov := 40.0) -> void:
	if _cam_tween:
		_cam_tween.kill()
	cam_position = from
	cam_target = to
	cam_fov = fov


## Moves the camera from the shot it is in.
func glide(from: Vector3, to: Vector3, fov: float, seconds: float) -> void:
	if _cam_tween:
		_cam_tween.kill()
	_cam_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cam_tween.tween_property(self, "cam_position", from, seconds)
	_cam_tween.tween_property(self, "cam_target", to, seconds)
	_cam_tween.tween_property(self, "cam_fov", fov, seconds)


func dim(amount: float, seconds: float) -> void:
	create_tween().tween_property(self, "darkness", amount, seconds)


func shake(big := true) -> void:
	battle.on_hit(big, false)


## A flash over the whole screen. Follows the Flashes setting.
func flash(color: Color, strength := 0.8, seconds := 0.35) -> void:
	battle.screen_flash.emit(color, strength, seconds)


## A coloured light, for faces and floors in the dark. Fades out if `seconds` is given.
func light(pos: Vector3, color: Color, energy := 3.0, reach := 6.0, seconds := 0.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	add_child(l)
	l.position = pos
	if seconds > 0.0:
		var t := l.create_tween()
		t.tween_property(l, "light_energy", 0.0, seconds)
		t.tween_callback(l.queue_free)
	return l


# --- Effects --------------------------------------------------------------------------

## Any shape with any material. It disappears with the scene.
func show_mesh(mesh: Mesh, material: Material, pos: Vector3, rotation_deg := Vector3.ZERO, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(mi)
	mi.position = pos
	mi.rotation_degrees = rotation_deg
	return mi


## A flat square for the shaders made for these scenes (eclipse, maw, foxfire).
static func picture(shader: Shader, color: Color, energy := 3.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("energy", energy)
	m.set_shader_parameter("amount", 1.0)
	return m


## Fades a glowing or picture material in or out, and can remove its mesh afterwards.
func fade(mi: MeshInstance3D, setting: String, to: float, seconds: float, remove := false) -> void:
	var t := mi.create_tween()
	t.tween_property(mi.material_override, "shader_parameter/" + setting, to, seconds)
	if remove:
		t.tween_callback(mi.queue_free)


## A thin line of light, as if the air was cut. angle: degrees, as seen from the camera.
func cut_line(pos: Vector3, angle: float, size: float, color: Color, seconds: float) -> MeshInstance3D:
	var mi := show_mesh(_blade_shape(), VFX.glow(color, 2.2), pos)
	mi.look_at_from_position(pos, cam_position, Vector3.UP)
	mi.rotate_object_local(Vector3.BACK, deg_to_rad(angle))
	mi.scale = Vector3(0.05, 1.0, 1.0)
	var t := mi.create_tween()
	t.tween_property(mi, "scale", Vector3(size, 1.0, 1.0), 0.07).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_interval(maxf(seconds - 0.22, 0.0))
	t.tween_property(mi, "scale", Vector3(size * 1.15, 0.01, 1.0), 0.15).set_ease(Tween.EASE_IN)
	t.tween_callback(mi.queue_free)
	return mi


## A long diamond, 1 unit wide: the shape of a cut.
static func _blade_shape() -> Mesh:
	return _diamond(0.5, 0.035)


## A flat diamond in the X/Y plane.
static func _diamond(half_width: float, half_height: float) -> ArrayMesh:
	var key := [half_width, half_height]
	if not _shapes.has(key):
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-half_width, 0, 0), Vector3(0, half_height, 0), Vector3(half_width, 0, 0), Vector3(0, -half_height, 0)])
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_shapes[key] = mesh
	return _shapes[key]


static var _shapes := {}


## A ball of light that grows and fades.
func burst(pos: Vector3, color: Color, size: float, seconds := 0.35) -> void:
	size *= 1.6  # the edge is so soft that it looks smaller than it is
	var mi := show_mesh(MeshKit.quad(1.0), picture(SOFT_BALL, color, 2.4), pos)
	mi.scale = Vector3.ONE * size * 0.2
	mi.create_tween().tween_property(mi, "scale", Vector3.ONE * size, seconds).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	fade(mi, "amount", 0.0, seconds, true)


## Pieces of light that fly apart (or together, with inward).
func shards(pos: Vector3, color: Color, count: int, reach: float, seconds := 0.7, inward := false) -> void:
	count = int(count * [0.0, 0.5, 1.0][Options.num("effects")])
	var material := VFX.shared_glow(color, 4.0)
	for i in count:
		var away := Vector3(randf_range(-1, 1), randf_range(-0.2 if inward else 0.1, 1.2), randf_range(-1, 1)).normalized() * reach * randf_range(0.5, 1.0)
		var mi := show_mesh(MeshKit.box(Vector3(0.05, 0.05, 0.3)), material, pos + (away if inward else Vector3.ZERO), Vector3(randf() * 360, randf() * 360, 0))
		var t := mi.create_tween().set_parallel(true)
		var end := pos if inward else pos + away
		t.tween_property(mi, "position", end, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN if inward else Tween.EASE_OUT)
		t.tween_property(mi, "scale", Vector3.ONE * 0.05, seconds).set_ease(Tween.EASE_IN)
		t.tween_property(mi, "rotation", mi.rotation + Vector3(3, 4, 0), seconds)
		t.chain().tween_callback(mi.queue_free)


## Draws the shaders of the scenes once, out of sight (see VFX.warm_up).
static func warm_up(parent: Node, pos: Vector3) -> void:
	for file in ["eclipse", "maw", "foxfire", "soft_ball"]:
		var mi := MeshInstance3D.new()
		mi.mesh = MeshKit.quad(0.2)
		mi.material_override = picture(load("res://shaders/%s.gdshader" % file), Color.WHITE)
		parent.add_child(mi)
		mi.position = pos
		parent.get_tree().create_timer(1.0).timeout.connect(mi.queue_free)
