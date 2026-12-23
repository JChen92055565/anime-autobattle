extends UltimateScene
## Vael. A wall of light rises in front of the team, he lifts his sword, and the sky
## answers with one the size of a tower. The enemies are pressed to their knees first.

var _sword: Node3D
var _sword_glow: Array[MeshInstance3D] = []


func _script() -> void:
	length = 4.6
	var c := foe_center()
	at(0.0, _raise_wall)
	at(0.95, _to_the_sky)
	at(1.7, _sword_appears.bind(c))
	at(2.55, _command)
	at(2.86, _falls.bind(c))
	at(3.02, _impact.bind(c))
	at(3.16, _shine.bind(c))
	at(4.1, func(): dim(0.0, 0.4))


func _raise_wall() -> void:
	look_at_hero()
	Sfx.play("light_wall")
	dim(0.8, 0.5)
	hero.scene_move("Guard_Raise", 0.0, 3.2)
	var s := hero.body_scale
	cut(MARK + Vector3(3.6, 0.5, 2.6), MARK + Vector3(0, 1.0 * s, 0), 42.0)
	glide(MARK + Vector3(3.0, 0.4, 2.3), MARK + Vector3(0, 1.15 * s, 0), 42.0, 1.0)
	light(MARK + Vector3(2.4, 2.6, 3.0), accent.lerp(Color.WHITE, 0.7), 0.8, 8.0)
	# The wall stands behind him, between the team and the enemies.
	for i in 7:
		var panel := show_mesh(MeshKit.cylinder(0.62, 0.62, 0.04, 6), VFX.glow(accent, 0.7, 0.0), Vector3(-0.35, 0.9 + (i % 2) * 1.05, 1.9 - i * 0.62), Vector3(0, 0, 90))
		var t := panel.create_tween()
		t.tween_interval(0.12 + i * 0.05)
		t.tween_property(panel.material_override, "shader_parameter/alpha", 0.45, 0.12)
		t.tween_interval(2.2)
		t.tween_property(panel.material_override, "shader_parameter/alpha", 0.0, 0.4)
	VFX.shockwave(self, MARK + Vector3(0, 0.05, 0), accent, 7.0)


## Along the raised sword, up into a shaft of light.
func _to_the_sky() -> void:
	Sfx.play("light_charge")
	var s := hero.body_scale
	var tip := MARK + Vector3(0.1, 2.3 * s, 0)
	cut(MARK + Vector3(1.9, 0.9, 1.6), tip, 46.0)
	glide(MARK + Vector3(2.1, 0.7, 1.8), tip + Vector3(0, 0.7, 0), 50.0, 0.75)
	var shaft := show_mesh(MeshKit.cylinder(0.3, 0.3, 16.0, 20), VFX.glow(accent.lightened(0.15), 1.3, 0.0), tip + Vector3(0, 7.0, 0))
	shaft.scale = Vector3(0.2, 1, 0.2)
	shaft.create_tween().tween_property(shaft, "scale", Vector3(1.5, 1, 1.5), 0.7)
	var t := shaft.create_tween()
	t.tween_property(shaft.material_override, "shader_parameter/alpha", 0.6, 0.3)
	t.tween_interval(0.4)
	t.tween_property(shaft.material_override, "shader_parameter/alpha", 0.0, 0.15)
	t.tween_callback(shaft.queue_free)
	burst(tip, accent.lightened(0.2), 1.3, 0.35)
	shards(tip, accent.lightened(0.4), 26, 3.0, 0.7, true)


func _sword_appears(c: Vector3) -> void:
	look_at_foes()
	cut(Vector3(c.x - 2.4, 0.8, 8.2), Vector3(c.x, 3.4, 0), 56.0)
	glide(Vector3(c.x - 1.8, 0.7, 7.8), Vector3(c.x, 3.1, 0), 54.0, 1.0)
	_build_sword(c + Vector3(0, 9.0, 0))
	_sword.create_tween().tween_property(_sword, "position:y", 6.6, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	light(c + Vector3(0, 4.0, 2.0), accent, 5.0, 9.0)
	for i in 3:
		var ring := show_mesh(MeshKit.torus(0.96, 1.0, 64, 6), VFX.glow(accent, 1.8, 0.8), c + Vector3(0, 3.6 + i * 1.3, 0))
		ring.scale = Vector3.ONE * 0.1
		var t := ring.create_tween()
		t.tween_property(ring, "scale", Vector3.ONE * (2.6 - i * 0.6), 0.35).set_delay(i * 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_interval(0.9)
		t.tween_property(ring, "scale", Vector3.ONE * 0.05, 0.12)
	for foe in foes():
		HitReaction.play(foe, HitReaction.KNEEL, c + Vector3(0, 6, 0))


## A sword of light pointing down. Its tip is at the holder's origin minus 2.6.
func _build_sword(pos: Vector3) -> void:
	_sword = Node3D.new()
	add_child(_sword)
	_sword.position = pos
	var edge := accent.lightened(0.1)
	for part in [
		[MeshKit.cylinder(0.42, 0.0, 1.2, 4), Vector3(0, -2.0, 0), 1.1],
		[MeshKit.cylinder(0.42, 0.42, 3.8, 4), Vector3(0, 0.5, 0), 1.1],
		[_diamond(1.0, 0.3), Vector3(0.75, 2.25, 0), 1.6, -28.0],
		[_diamond(1.0, 0.3), Vector3(-0.75, 2.25, 0), 1.6, 28.0],
		[_diamond(0.6, 0.18), Vector3(0.6, 2.75, 0), 1.6, 34.0],
		[_diamond(0.6, 0.18), Vector3(-0.6, 2.75, 0), 1.6, -34.0],
		[MeshKit.cylinder(0.14, 0.14, 1.3, 10), Vector3(0, 3.3, 0), 1.1],
		[MeshKit.sphere(0.3), Vector3(0, 4.05, 0), 2.0],
	]:
		var mi := show_mesh(part[0], VFX.glow(edge, part[2], 0.0), part[1], Vector3(0, 0, part[3] if part.size() > 3 else 0.0), _sword)
		mi.scale.z = 0.45
		fade(mi, "alpha", 0.75, 0.4)
		_sword_glow.append(mi)


func _command() -> void:
	look_at_hero()
	hero.scene_move("Guard_Judgement", 0.0, 1.7)
	var s := hero.body_scale
	cut(MARK + Vector3(2.6, 1.0, 1.7), MARK + Vector3(0, 1.35 * s, 0), 40.0)


func _falls(c: Vector3) -> void:
	look_at_foes()
	Sfx.play("light_fall", 2.0)
	cut(Vector3(c.x - 1.6, 1.5, 8.4), Vector3(c.x, 1.9, 0), 48.0)
	_sword.create_tween().tween_property(_sword, "position:y", 1.7, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for foe in foes():
		strike(foe, 0.25, HitReaction.KNEEL)


func _impact(c: Vector3) -> void:
	Sfx.play("light_impact", 3.0)
	flash(accent.lightened(0.7), 0.85, 0.35)
	shake()
	var pillar := show_mesh(MeshKit.cylinder(1.0, 1.0, 16.0, 32), VFX.glow(accent, 1.4, 0.6), c + Vector3(0, 8, 0))
	pillar.scale = Vector3(0.4, 1, 0.4)
	pillar.create_tween().tween_property(pillar, "scale", Vector3(2.8, 1, 2.8), 0.25).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	fade(pillar, "alpha", 0.0, 0.6, true)
	VFX.shockwave(self, c + Vector3(0, 0.08, 0), accent, 12.0)
	shards(c + Vector3(0, 0.4, 0), accent.lightened(0.5), 44, 6.0, 0.9)
	_crack_floor(c)
	final_blow(HitReaction.LAUNCH, c)


## Glowing cracks run outward from where the sword went in.
func _crack_floor(c: Vector3) -> void:
	for i in 12:
		var angle := TAU * i / 12.0 + randf_range(-0.2, 0.2)
		var crack := show_mesh(_diamond(1.0, 0.07), VFX.glow(accent.lightened(0.3), 3.0), c + Vector3(cos(angle), 0, sin(angle)) * 0.4 + Vector3(0, 0.05, 0))
		crack.rotation = Vector3(-PI / 2.0, -angle, 0)
		crack.scale = Vector3(0.1, 1, 1)
		var reach := randf_range(1.6, 3.2)
		crack.create_tween().tween_property(crack, "scale", Vector3(reach, 1, 1), 0.18).set_ease(Tween.EASE_OUT)
		fade(crack, "alpha", 0.0, 1.3)


## The sword stays in the ground for a moment and dissolves.
func _shine(c: Vector3) -> void:
	glide(Vector3(c.x - 2.2, 1.9, 9.2), Vector3(c.x, 1.6, 0), 48.0, 0.9)
	for mi in _sword_glow:
		fade(mi, "alpha", 0.0, 0.8)
