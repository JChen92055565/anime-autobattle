class_name Fighter
extends Node3D
## One unit on the battlefield (a team member or an enemy).
## Builds a placeholder anime body unless the FighterData has a model_scene.

signal died(fighter: Fighter)

var data: FighterData
var level := 1
var is_enemy := false
var max_hp := 100.0
var hp := 100.0
var atk := 10.0
var body_scale := 1.0
var alive := true
## The Battle node. Untyped to avoid a circular class reference.
var battle
var home_position := Vector3.ZERO

var _cooldown := 0.0
var _busy := false
var _attack_count := 0
var _phase := 0.0
var _time := 0.0
var _body: Node3D
var _visual: Node3D
var _flash_meshes: Array[GeometryInstance3D] = []
var _bar_pivot: Node3D
var _bar_fill: MeshInstance3D
var _bar_mat: StandardMaterial3D
var _action_tween: Tween
var _flash_tween: Tween


func setup(p_data: FighterData, p_level: int, p_enemy: bool, p_hp: float, p_atk: float, p_battle, p_scale := 1.0) -> void:
	data = p_data
	level = p_level
	is_enemy = p_enemy
	max_hp = p_hp
	hp = p_hp
	atk = p_atk
	battle = p_battle
	body_scale = p_scale


func _ready() -> void:
	home_position = position
	_phase = randf() * TAU
	_cooldown = randf_range(0.3, data.attack_interval)
	_body = Node3D.new()
	add_child(_body)
	# Face the other side: team looks toward +X, enemies toward -X.
	_body.rotation.y = PI / 2.0 if is_enemy else -PI / 2.0
	_visual = Node3D.new()
	_visual.scale = Vector3.ONE * body_scale
	_body.add_child(_visual)
	if data.model_scene:
		var model := data.model_scene.instantiate()
		_visual.add_child(model)
		if model is Node3D:
			(model as Node3D).scale = Vector3.ONE * data.model_scale
			# glTF models face +Z (Blender's front view, -Y). Turn to this body's -Z forward.
			(model as Node3D).rotation.y = PI
	else:
		_build_placeholder()
	if data.rarity >= Rarity.LEGENDARY and not is_enemy:
		var a := VFX.aura(Rarity.color_of(data.rarity), 0.6 * body_scale)
		add_child(a)
		var glow_light := OmniLight3D.new()
		glow_light.light_color = Rarity.color_of(data.rarity)
		glow_light.light_energy = 1.2
		glow_light.omni_range = 2.5
		glow_light.position = Vector3(0, 1.0, 0)
		add_child(glow_light)
	_build_bar()
	# Pop in.
	scale = Vector3.ONE * 0.01
	var t := create_tween()
	t.tween_property(self, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_time += delta
	_face_bar_to_camera()
	if not alive:
		return
	if _body:
		_body.position.y = sin(_time * 3.0 + _phase) * 0.04
	if _busy or battle == null or not battle.is_fighting():
		return
	_cooldown -= delta
	if _cooldown <= 0.0:
		var target = battle.pick_target(self)
		if target:
			_cooldown = data.attack_interval
			_attack(target)


# --- Look -----------------------------------------------------------------------

func _add_part(mesh: Mesh, mat: Material, pos: Vector3, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	_visual.add_child(mi)
	_flash_meshes.append(mi)
	return mi


func _build_placeholder() -> void:
	var body_mat := VFX.toon(data.body_color)
	var skin_mat := VFX.toon(Color(1.0, 0.86, 0.76))
	var accent_emit := 1.5 if data.rarity >= Rarity.LEGENDARY else 0.6
	var accent_mat := VFX.toon(data.accent_color, accent_emit)
	var hair_mat := VFX.toon(data.accent_color.darkened(0.25), 0.2)

	var torso := CapsuleMesh.new()
	torso.radius = 0.3
	torso.height = 1.05
	_add_part(torso, body_mat, Vector3(0, 0.72, 0))

	var head := SphereMesh.new()
	head.radius = 0.25
	head.height = 0.5
	_add_part(head, skin_mat, Vector3(0, 1.5, 0))

	# Spiky anime hair: a few cones around the top of the head.
	var spikes := [
		[Vector3(0, 1.72, 0.05), Vector3(-20, 0, 0)],
		[Vector3(0.13, 1.68, 0.02), Vector3(-10, 0, -35)],
		[Vector3(-0.13, 1.68, 0.02), Vector3(-10, 0, 35)],
		[Vector3(0, 1.62, 0.18), Vector3(-70, 0, 0)],
		[Vector3(0.08, 1.7, -0.1), Vector3(25, 0, -20)],
	]
	for s in spikes:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.11
		cone.height = 0.32
		cone.radial_segments = 8
		_add_part(cone, hair_mat, s[0], s[1])

	# Scarf / collar in the accent colour.
	var collar := TorusMesh.new()
	collar.inner_radius = 0.16
	collar.outer_radius = 0.27
	_add_part(collar, accent_mat, Vector3(0, 1.22, 0))

	if data.role == 0:
		# Melee: a glowing blade held out in front (forward is -Z).
		var blade := BoxMesh.new()
		blade.size = Vector3(0.07, 1.0, 0.03)
		_add_part(blade, VFX.toon(data.accent_color, 2.0, true, 0.012), Vector3(0.42, 0.95, -0.28), Vector3(-35, 0, -10))
		var hilt := BoxMesh.new()
		hilt.size = Vector3(0.22, 0.05, 0.08)
		_add_part(hilt, body_mat, Vector3(0.42, 0.55, -0.02), Vector3(-35, 0, -10))
	else:
		# Ranged: a floating orb beside the shoulder.
		var orb := SphereMesh.new()
		orb.radius = 0.14
		orb.height = 0.28
		var orb_mi := _add_part(orb, VFX.glow(data.accent_color, 3.0), Vector3(0.48, 1.25, -0.2))
		_flash_meshes.erase(orb_mi)


func _build_bar() -> void:
	var height := (data.model_height if data.model_scene else 2.15) * body_scale
	_bar_pivot = Node3D.new()
	_bar_pivot.position = Vector3(0, height + 0.15, 0)
	add_child(_bar_pivot)

	var bg := MeshInstance3D.new()
	var bg_quad := QuadMesh.new()
	bg_quad.size = Vector2(1.04, 0.13)
	bg.mesh = bg_quad
	bg.material_override = VFX.flat(Color(0.03, 0.02, 0.06, 0.75), 1)
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar_pivot.add_child(bg)

	_bar_fill = MeshInstance3D.new()
	var fill_quad := QuadMesh.new()
	fill_quad.size = Vector2(1.0, 0.09)
	_bar_fill.mesh = fill_quad
	_bar_mat = VFX.flat(Color(1, 0.25, 0.3) if is_enemy else Color(0.3, 1.0, 0.45), 2)
	_bar_fill.material_override = _bar_mat
	_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar_pivot.add_child(_bar_fill)

	var label := Label3D.new()
	label.text = "%s  Lv%d" % [data.display_name, level] if not is_enemy else data.display_name
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.004
	label.modulate = Rarity.color_of(data.rarity).lightened(0.3) if not is_enemy else Color(1, 0.75, 0.75)
	label.no_depth_test = true
	label.render_priority = 3
	label.outline_render_priority = 2
	label.position = Vector3(0, 0.17, 0)
	_bar_pivot.add_child(label)
	_update_bar()


func _update_bar() -> void:
	if _bar_fill == null:
		return
	var pct := clampf(hp / max_hp, 0.0, 1.0)
	_bar_fill.scale.x = maxf(pct, 0.001)
	_bar_fill.position.x = -(1.0 - pct) * 0.5
	if not is_enemy:
		_bar_mat.albedo_color = Color(1, 0.3, 0.3).lerp(Color(0.3, 1.0, 0.45), pct)


func _face_bar_to_camera() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and _bar_pivot:
		_bar_pivot.global_transform.basis = cam.global_transform.basis


# --- Combat ---------------------------------------------------------------------

func _attack(target: Fighter) -> void:
	_busy = true
	_attack_count += 1
	var is_ability := data.ability_every > 0 and _attack_count % data.ability_every == 0
	var dmg := atk * (data.ability_mult if is_ability else 1.0) * randf_range(0.9, 1.1)
	if is_ability:
		battle.announce_ability(self)
	if data.role == 0:
		_melee(target, dmg, is_ability)
	else:
		_ranged(target, dmg, is_ability)


func _melee(target: Fighter, dmg: float, is_ability: bool) -> void:
	var dir := target.position - position
	dir.y = 0.0
	var strike_pos := target.position - dir.normalized() * (0.9 * target.body_scale)
	strike_pos.y = home_position.y
	_action_tween = create_tween()
	if is_ability:
		# Wind up: hop back, then dash in.
		_action_tween.tween_property(self, "position", home_position - dir.normalized() * 0.4 + Vector3(0, 0.3, 0), 0.18).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "position", strike_pos, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_action_tween.tween_callback(_land_hit.bind(target, dmg, is_ability))
	_action_tween.tween_interval(0.1)
	_action_tween.tween_property(self, "position", home_position, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_action_tween.tween_callback(_end_action)


func _ranged(target: Fighter, dmg: float, is_ability: bool) -> void:
	var proj := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.22 if is_ability else 0.11
	s.height = s.radius * 2.0
	proj.mesh = s
	proj.material_override = VFX.glow(data.accent_color, 6.0 if is_ability else 4.0)
	proj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(proj)
	proj.position = position + Vector3(0, 1.25 * body_scale, 0)
	var end := target.position + Vector3(0, 1.0 * target.body_scale, 0)
	var flight := 0.32 if is_ability else 0.24
	var pt := proj.create_tween()
	pt.tween_property(proj, "position", end, flight).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	pt.tween_callback(_land_hit.bind(target, dmg, is_ability))
	pt.tween_callback(proj.queue_free)
	# Small recoil on the caster.
	var back := Vector3(0.25 if is_enemy else -0.25, 0, 0)
	_action_tween = create_tween()
	_action_tween.tween_property(self, "position", home_position + back, 0.08)
	_action_tween.tween_property(self, "position", home_position, 0.2)
	_action_tween.tween_interval(maxf(0.0, flight - 0.2))
	_action_tween.tween_callback(_end_action)


func _end_action() -> void:
	_busy = false


func _land_hit(target, dmg: float, is_ability: bool) -> void:
	if target == null or not is_instance_valid(target) or not target.alive:
		return
	var color := data.accent_color if not is_enemy else Color(1.0, 0.35, 0.3)
	target.take_damage(dmg, is_ability, color)
	if battle:
		battle.on_hit(is_ability, is_enemy)


func take_damage(amount: float, big: bool, color: Color) -> void:
	if not alive:
		return
	hp = maxf(hp - amount, 0.0)
	_update_bar()
	_flash()
	var parent := get_parent()
	VFX.hit_burst(parent, position + Vector3(0, 1.0 * body_scale, 0), color, big)
	VFX.damage_number(parent, position + Vector3(randf_range(-0.3, 0.3), 2.0 * body_scale, 0), amount, big)
	# Knockback wiggle on the body.
	if _body:
		var push := 0.18 if is_enemy else -0.18
		var kt := create_tween()
		kt.tween_property(_body, "position:x", push, 0.05)
		kt.tween_property(_body, "position:x", 0.0, 0.12)
	if hp <= 0.0:
		_die()


func heal_full() -> void:
	hp = max_hp
	_update_bar()


func _flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_method(_set_flash, 1.0, 0.0, 0.2)


func _set_flash(v: float) -> void:
	for m in _flash_meshes:
		if is_instance_valid(m):
			m.set_instance_shader_parameter("flash", v)


func _die() -> void:
	alive = false
	_busy = true
	if _action_tween:
		_action_tween.kill()
	died.emit(self)
	var t := create_tween()
	t.tween_property(self, "scale", Vector3(1.4, 0.05, 1.4), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_interval(0.8)
	t.tween_callback(queue_free)
