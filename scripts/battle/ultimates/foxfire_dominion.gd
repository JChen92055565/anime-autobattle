extends UltimateScene
## Shirabi. Nine small suns light up behind her, one for each tail. She rises, points her
## fan, and they fall on the enemies one after the other. The last one is the biggest.

const FOXFIRE := preload("res://shaders/foxfire.gdshader")
const SUNS := 9
## How high she floats.
const RISE := 0.9

var _suns: Array[MeshInstance3D] = []


func _script() -> void:
	length = 4.7
	var c := foe_center()
	at(0.0, _begin)
	for i in SUNS:
		at(0.3 + 0.1 * i, _light_sun.bind(i))
	at(1.3, _close_up)
	at(1.85, _command)
	at(2.15, _over_them.bind(c))
	for i in SUNS - 1:
		at(2.2 + 0.11 * i, _drop.bind(i, c))
	at(3.12, _last_sun.bind(c))
	at(3.42, _explode.bind(c))
	at(4.2, func(): dim(0.0, 0.4))


func _begin() -> void:
	look_at_hero()
	Sfx.play("fox_rise")
	dim(0.88, 0.5)
	hero.scene_move("Fan_Rise", 0.0, 2.6)
	hero.create_tween().tween_property(hero, "position:y", RISE, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cut(MARK + Vector3(2.7, 0.6, 3.4), MARK + Vector3(-0.2, 1.3, 0), 44.0)
	glide(MARK + Vector3(2.5, 1.1, 3.6), MARK + Vector3(-0.2, 2.1, 0), 46.0, 1.3)
	light(MARK + Vector3(2.4, 2.6, 3.2), accent.lerp(Color.WHITE, 0.7), 1.1, 8.0)
	VFX.shockwave(self, MARK + Vector3(0, 0.05, 0), accent, 6.0)


## The suns stand in a half circle behind her, seen from the camera.
func _sun_spot(i: int) -> Vector3:
	var angle := lerpf(-0.12, 1.12, float(i) / (SUNS - 1)) * PI
	var back := Vector3(-0.55, 0, -0.8) * 0.9
	var side := Vector3(0.8, 0, -0.55)
	return MARK + Vector3(0, RISE + 1.25, 0) + back + (side * -cos(angle) + Vector3.UP * sin(angle)) * 1.75


func _light_sun(i: int) -> void:
	Sfx.play("fox_ignite", -4.0, 0.8 + 0.07 * i, 0.0)
	var sun := show_mesh(MeshKit.quad(1.0), picture(FOXFIRE, accent, 1.2), _sun_spot(i))
	sun.scale = Vector3.ONE * 0.1
	sun.create_tween().tween_property(sun, "scale", Vector3.ONE * 1.05, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_suns.append(sun)


func _close_up() -> void:
	var face := MARK + Vector3(0.05, RISE + 1.45, 0)
	cut(face + Vector3(1.5, -0.1, 1.5), face + Vector3(0, 0.1, 0), 34.0)
	glide(face + Vector3(1.3, -0.1, 1.3), face + Vector3(0, 0.05, 0), 32.0, 0.6)


func _command() -> void:
	hero.scene_move("Fan_Command", 0.0, 1.8)
	Sfx.play("fox_command")
	cut(MARK + Vector3(3.2, 1.3, 2.6), MARK + Vector3(0, RISE + 1.2, 0), 42.0)


func _over_them(c: Vector3) -> void:
	look_at_foes()
	cut(Vector3(c.x - 1.2, 1.7, 8.0), Vector3(c.x - 0.2, 1.7, 0), 48.0)
	glide(Vector3(c.x - 0.7, 1.6, 7.4), Vector3(c.x - 0.1, 1.5, 0), 46.0, 0.95)
	for i in _suns.size():
		var angle := TAU * i / SUNS
		_suns[i].position = c + Vector3(cos(angle) * 2.6 - 0.8, 4.4 + 0.5 * sin(i * 2.0), sin(angle) * 1.4)
		_suns[i].scale = Vector3.ONE * 1.3


func _drop(i: int, c: Vector3) -> void:
	var list := foes()
	if i >= _suns.size():
		return
	var foe: Fighter = null if list.is_empty() else list[i % list.size()]
	var end := (c if foe == null else foe.position) + Vector3(0, 0.8, 0)
	var t := _suns[i].create_tween()
	t.tween_property(_suns[i], "position", end, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(_sun_hits.bind(_suns[i], foe, list.size()))


func _sun_hits(sun: MeshInstance3D, foe, count: int) -> void:
	Sfx.play("fox_burst", -2.0)
	shake(false)
	burst(sun.position, accent, 1.5, 0.22)
	light(sun.position, accent, 5.0, 4.0, 0.3)
	VFX.shockwave(self, Vector3(sun.position.x, 0.06, sun.position.z), accent, 3.0)
	shards(sun.position, accent.lightened(0.2), 7, 2.0, 0.5)
	if foe != null and is_instance_valid(foe):
		strike(foe, 0.06 * count, HitReaction.STAGGER)
	sun.queue_free()


## The ninth sun grows over their heads.
func _last_sun(c: Vector3) -> void:
	Sfx.play("fox_last")
	if _suns.size() < SUNS:
		return
	var sun := _suns[SUNS - 1]
	cut(Vector3(c.x - 1.4, 0.9, 8.4), Vector3(c.x, 2.4, 0), 52.0)
	sun.position = c + Vector3(0, 5.2, 0)
	var t := sun.create_tween()
	t.tween_property(sun, "scale", Vector3.ONE * 6.5, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(sun, "position", c + Vector3(0, 1.0, 0), 0.14).set_ease(Tween.EASE_IN)


func _explode(c: Vector3) -> void:
	Sfx.play("ult_impact", 3.0, 0.85)
	flash(accent.lightened(0.5), 0.85, 0.4)
	if _suns.size() == SUNS:
		_suns[SUNS - 1].queue_free()
	burst(c + Vector3(0, 0.8, 0), accent.lightened(0.2), 6.0, 0.35)
	var pillar := show_mesh(MeshKit.cylinder(1.0, 1.0, 16.0, 32), VFX.glow(accent, 1.3, 0.55), c + Vector3(0, 8, 0))
	pillar.scale = Vector3(0.5, 1, 0.5)
	pillar.create_tween().tween_property(pillar, "scale", Vector3(2.4, 1, 2.4), 0.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	fade(pillar, "alpha", 0.0, 0.45, true)
	VFX.shockwave(self, c + Vector3(0, 0.08, 0), accent, 12.0)
	shards(c + Vector3(0, 0.5, 0), accent.lightened(0.3), 44, 6.0, 0.9)
	final_blow(HitReaction.LAUNCH, c)
