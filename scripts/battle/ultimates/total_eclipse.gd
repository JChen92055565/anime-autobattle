extends UltimateScene
## Kuroha. The sun goes dark, a hand reaches for the sword... and nobody is there anymore.
## The cuts hang in the air until the sword clicks shut. Then they all land at once.

const ECLIPSE := preload("res://shaders/eclipse.gdshader")
const CUTS := 11
## Kuroha appears again here, seen from the middle of the enemies: past them, near the camera.
const BEHIND := Vector3(0.9, 0, 3.2)

var _sun: MeshInstance3D
var _waiting: Array = []   # [position, angle] of the cuts that have not landed yet


func _script() -> void:
	length = 4.3
	var c := foe_center()
	at(0.0, _rise)
	at(0.95, _close_up)
	at(1.55, _vanish.bind(c))
	for i in CUTS:
		at(1.68 + 0.075 * i, _cut_the_air.bind(c, i))
	at(2.62, _behind_them.bind(c))
	at(3.38, _click)
	at(3.5, _all_at_once.bind(c))
	at(3.95, func(): dim(0.0, 0.35))


## The black sun always hangs far behind whatever the camera looks at.
func _hang_sun(side: float, height: float, size: float) -> void:
	var ahead := (cam_target - cam_position).normalized()
	var right := ahead.cross(Vector3.UP).normalized()
	var spot := cam_position + ahead * 34.0 + right * side + Vector3.UP * height
	_sun.look_at_from_position(spot, cam_position, Vector3.UP)
	_sun.scale = Vector3.ONE * size


func _rise() -> void:
	look_at_hero()
	Sfx.play("eclipse_rise")
	dim(0.9, 0.5)
	hero.scene_move("Blade_Draw", 0.0, 1.45, 1.0)
	cut(MARK + Vector3(2.5, 0.35, 2.3), MARK + Vector3(0, 1.15, 0), 40.0)
	glide(MARK + Vector3(2.0, 0.5, 2.0), MARK + Vector3(0.1, 1.2, 0), 38.0, 1.0)
	_sun = show_mesh(MeshKit.quad(1.0), picture(ECLIPSE, accent, 1.3), Vector3.ZERO)
	_sun.material_override.set_shader_parameter("amount", 0.0)
	_hang_sun(-3.0, 5.0, 30.0)
	fade(_sun, "amount", 1.0, 0.7)
	light(MARK + Vector3(-1.2, 1.8, -1.0), accent, 2.0, 5.0)
	VFX.shockwave(self, MARK + Vector3(0, 0.05, 0), accent, 6.0)
	shards(MARK + Vector3(0, 0.9, 0), accent, 16, 2.6, 0.9, true)


func _close_up() -> void:
	var face := MARK + Vector3(0.1, 1.42, 0.05)
	cut(face + Vector3(1.25, 0.0, 0.85), face, 30.0)
	glide(face + Vector3(1.1, -0.02, 0.75), face, 26.0, 0.6)
	_hang_sun(-3.0, 2.0, 26.0)


func _vanish(c: Vector3) -> void:
	Sfx.play("blade_vanish")
	look_at_foes()
	flash(Color.BLACK, 0.9, 0.25)
	cut(Vector3(c.x - 0.8, 1.5, 7.2), Vector3(c.x, 1.35, 0), 40.0)
	glide(Vector3(c.x + 0.5, 1.4, 6.6), Vector3(c.x, 1.35, 0), 38.0, 1.1)
	_hang_sun(0.0, 5.0, 30.0)


## One cut appears and stays. Nobody has noticed yet.
func _cut_the_air(c: Vector3, i: int) -> void:
	Sfx.play("blade_cut", -7.0 + i * 0.4, 0.9 + 0.04 * i)
	var list := foes()
	var middle := c
	if not list.is_empty():
		middle = list[i % list.size()].home_position
	var spot := middle + Vector3(randf_range(-0.3, 0.3), randf_range(0.7, 1.9), 0.5)
	var angle := i * 67.0 + randf_range(-12, 12)
	var line := cut_line(spot, angle, randf_range(4.0, 6.5), accent.lightened(0.55), 3.5 - (1.68 + 0.075 * i))
	line.scale.y = 0.7
	_waiting.append([spot, angle])


func _behind_them(c: Vector3) -> void:
	look_at_foes(true)
	hero.teleport(Vector3(c.x, 0, 0) + BEHIND, Vector3(1, 0, 0.75))
	hero.scene_move("Blade_Sheathe", 0.35, 2.4, 1.6)
	var p := hero.position
	cut(p + Vector3(1.9, 0.75, 2.7), p + Vector3(-0.7, 1.05, -0.4), 40.0)
	glide(p + Vector3(1.65, 0.8, 2.4), p + Vector3(-0.7, 1.05, -0.4), 38.0, 0.9)
	_hang_sun(2.0, 6.0, 30.0)
	light(p + Vector3(0.6, 1.6, -1.2), accent, 1.8, 4.0)


func _click() -> void:
	Sfx.play("blade_click", 2.0, 1.0, 0.0)
	var p := hero.position + Vector3(0.1, 0.95, 0.1)
	burst(p, accent.lightened(0.6), 0.7, 0.25)
	cut_line(p, 0.0, 3.0, Color.WHITE, 0.25)


func _all_at_once(c: Vector3) -> void:
	look_at_foes()
	cut(Vector3(c.x - 1.2, 1.7, 7.6), Vector3(c.x, 1.3, 0), 44.0)
	_hang_sun(0.0, 6.0, 34.0)
	Sfx.play("blade_storm", 2.0)
	flash(accent.lightened(0.7), 0.85, 0.3)
	for w in _waiting:
		cut_line(w[0], w[1], 9.0, Color.WHITE, 0.3)
		shards(w[0], accent.lightened(0.3), 5, 2.6)
	for foe in foes():
		VFX.hit_burst(self, foe.position + Vector3(0, 1.1, 0), accent, true)
	final_blow()
	fade(_sun, "amount", 0.0, 0.5)
