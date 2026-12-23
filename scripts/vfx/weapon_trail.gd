class_name WeaponTrail
extends MeshInstance3D
## The glowing ribbon a weapon leaves behind during a swing. It follows two points on the
## weapon and only does anything between swing() and the end of the fade.

## How long a piece of the ribbon stays visible, in seconds.
const LIFE := 0.13
## Extra points between two frames, so a fast swing is round instead of angular.
const SMOOTH := 4

var _weapon: Node3D
var _low := 0.0
var _high := 1.0
var _color := Color.WHITE
var _left := 0.0
var _points: Array = []   # [lower point, upper point, age]
var _ribbon := ImmediateMesh.new()


## The ribbon runs from `low` to `high` on the weapon's own Y axis.
func setup(weapon: Node3D, low: float, high: float, color: Color) -> void:
	_weapon = weapon
	_low = low
	_high = high
	# Strong and saturated, or the light it adds looks grey on a coloured background.
	# The ribbon's own colours are not converted by Godot, hence srgb_to_linear().
	_color = Color.from_hsv(color.h, maxf(color.s, 0.75), 1.0).srgb_to_linear()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _ribbon
	material_override = VFX.shared_trail()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The ribbon changes every frame, so give it one big box instead of measuring it.
	custom_aabb = AABB(Vector3(-15, -2, -15), Vector3(30, 12, 30))
	set_process(false)


## Draws the ribbon for the next `seconds`.
func swing(seconds: float) -> void:
	if Options.num("effects") == 0:
		return
	_left = seconds
	set_process(true)


func _process(delta: float) -> void:
	_left -= delta
	for p in _points:
		p[2] += delta
	while not _points.is_empty() and _points[0][2] > LIFE:
		_points.pop_front()
	if _left > 0.0 and is_instance_valid(_weapon):
		var spot := _weapon.global_transform
		_points.append([spot * Vector3(0, _low, 0), spot * Vector3(0, _high, 0), 0.0])
	_ribbon.clear_surfaces()
	if _points.size() >= 2:
		_draw_ribbon()
	elif _left <= 0.0:
		_points.clear()
		set_process(false)


func _draw_ribbon() -> void:
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _points.size() - 1:
		for step in SMOOTH:
			_add_edge(i, float(step) / SMOOTH)
	_add_edge(_points.size() - 2, 1.0)
	_ribbon.surface_end()


## One edge of the ribbon, `t` of the way from point i to the next.
func _add_edge(i: int, t: float) -> void:
	var a: Array = _points[i]
	var b: Array = _points[i + 1]
	var before: Array = _points[maxi(i - 1, 0)]
	var after: Array = _points[mini(i + 2, _points.size() - 1)]
	var fresh := 1.0 - clampf(lerpf(a[2], b[2], t) / LIFE, 0.0, 1.0)
	var low: Vector3 = (a[0] as Vector3).cubic_interpolate(b[0], before[0], after[0], t)
	var high: Vector3 = (a[1] as Vector3).cubic_interpolate(b[1], before[1], after[1], t)
	_ribbon.surface_set_color(Color(_color, 0.0))
	_ribbon.surface_add_vertex(low.lerp(high, 1.0 - fresh * 0.8))  # gets thinner while it fades
	_ribbon.surface_set_color(Color(_color, fresh * fresh))
	_ribbon.surface_add_vertex(high)
