class_name Fighter
extends Node3D
## One unit on the battlefield (a team member or an enemy).
## Builds a placeholder anime body unless the FighterData has a model_scene.

signal died(fighter: Fighter)

const ENERGY_MAX := 100.0
const ENERGY_PER_ATTACK := 14.0
const ENERGY_PER_HIT := 6.0

var data: FighterData
var level := 1
var stars := 1
var slot := -1
var is_enemy := false
var max_hp := 100.0
var hp := 100.0
var atk := 10.0
## Fraction: 0.2 = attacks 20% faster.
var speed := 0.0
## Fraction: 0.1 = 10% crit chance.
var crit := 0.05
var energy := 0.0
var gold_value := 0
var body_scale := 1.0
var alive := true
## Seconds of taunt left: while > 0, every enemy must attack this fighter.
var taunt_left := 0.0
var _taunt_fx: Node3D
## Damage absorbed before HP (from Shield supports).
var shield_hp := 0.0
var _shield_fx: MeshInstance3D
## Temporary team buff (from Buff supports).
var buff_left := 0.0
var buff_atk := 0.0
var buff_speed := 0.0
var _buff_fx: GPUParticles3D
var _revives_left := 0
## The Battle node. Untyped to avoid a circular class reference.
var battle
var home_position := Vector3.ZERO

var _cooldown := 0.0
var _busy := false
var _ulting := false
var _attack_count := 0
var _phase := 0.0
var _time := 0.0
var _body: Node3D
var _visual: Node3D
var _flash_meshes: Array[GeometryInstance3D] = []
var _bar_pivot: Node3D
var _bar_fill: MeshInstance3D
var _bar_mat: StandardMaterial3D
var _energy_fill: MeshInstance3D
var _ready_ring: MeshInstance3D
var _action_tween: Tween
var _flash_tween: Tween
## Animations from an imported model (empty names = the model doesn't have that one).
var _anim: AnimationPlayer
var _anim_names := {}


func setup(p_data: FighterData, p_level: int, p_enemy: bool, p_hp: float, p_atk: float, p_battle, p_scale := 1.0) -> void:
	data = p_data
	level = p_level
	is_enemy = p_enemy
	max_hp = p_hp
	hp = p_hp
	atk = p_atk
	battle = p_battle
	body_scale = p_scale


func attack_interval() -> float:
	return data.attack_interval / maxf(1.0 + speed + buff_speed, 0.2)


func _ready() -> void:
	home_position = position
	_phase = randf() * TAU
	_cooldown = randf_range(0.3, attack_interval())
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
		if data.toon_shading:
			_flash_meshes.append_array(ModelKit.toonify(model))
		_setup_anims(model)
	else:
		_build_placeholder()
	if data.rarity >= Rarity.LEGENDARY and not is_enemy:
		add_child(VFX.aura(Rarity.color_of(data.rarity), 0.6 * body_scale))
		var glow_light := OmniLight3D.new()
		glow_light.light_color = Rarity.color_of(data.rarity)
		glow_light.light_energy = 1.2
		glow_light.omni_range = 2.5
		glow_light.position = Vector3(0, 1.0, 0)
		add_child(glow_light)
	if not is_enemy:
		_build_ready_ring()
	_build_bar()
	# Pop in.
	scale = Vector3.ONE * 0.01
	var t := create_tween()
	t.tween_property(self, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_time += delta
	_face_bar_to_camera()
	if taunt_left > 0.0:
		taunt_left -= delta
		if _taunt_fx:
			_taunt_fx.rotation.y += delta * 3.0
			_taunt_fx.scale = Vector3.ONE * (1.0 + 0.06 * sin(_time * 10.0))
		if taunt_left <= 0.0 or not alive:
			taunt_left = 0.0
			_end_taunt_fx()
	if buff_left > 0.0:
		buff_left -= delta
		if buff_left <= 0.0:
			_clear_buff()
	if _shield_fx:
		_shield_fx.rotation.y += delta
	if _ready_ring:
		_ready_ring.visible = alive and ult_ready()
		_ready_ring.rotation.y += delta * 2.0
	if not alive:
		return
	if _body and not _ulting:
		_body.position.y = sin(_time * 3.0 + _phase) * 0.04
	if _busy or battle == null or not battle.is_fighting():
		return
	if not is_enemy and ult_ready() and Game.settings.get("auto_ult", false):
		battle.trigger_ultimate(self)
		return
	_cooldown -= delta
	if _cooldown <= 0.0:
		var target = battle.pick_target(self)
		if target:
			_cooldown = attack_interval()
			_attack(target)


# --- Look -------------------------------------------------------------------------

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

	match data.role:
		0:
			# Melee: a glowing blade held out in front (forward is -Z).
			var blade := BoxMesh.new()
			blade.size = Vector3(0.07, 1.0, 0.03)
			_add_part(blade, VFX.toon(data.accent_color, 2.0, true, 0.012), Vector3(0.42, 0.95, -0.28), Vector3(-35, 0, -10))
			var hilt := BoxMesh.new()
			hilt.size = Vector3(0.22, 0.05, 0.08)
			_add_part(hilt, body_mat, Vector3(0.42, 0.55, -0.02), Vector3(-35, 0, -10))
		1:
			# Ranged: a floating orb beside the shoulder.
			var orb := SphereMesh.new()
			orb.radius = 0.14
			orb.height = 0.28
			var orb_mi := _add_part(orb, VFX.glow(data.accent_color, 3.0), Vector3(0.48, 1.25, -0.2))
			_flash_meshes.erase(orb_mi)
		2:
			# Healer: a staff topped with a glowing ring.
			var staff := CylinderMesh.new()
			staff.top_radius = 0.025
			staff.bottom_radius = 0.025
			staff.height = 1.5
			_add_part(staff, body_mat, Vector3(0.45, 0.85, -0.1))
			var ring := TorusMesh.new()
			ring.inner_radius = 0.1
			ring.outer_radius = 0.14
			var ring_mi := _add_part(ring, VFX.glow(data.accent_color, 3.0), Vector3(0.45, 1.66, -0.1), Vector3(90, 0, 0))
			_flash_meshes.erase(ring_mi)


func _build_ready_ring() -> void:
	_ready_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.7
	torus.rings = 48
	torus.ring_segments = 6
	_ready_ring.mesh = torus
	_ready_ring.material_override = VFX.glow(data.accent_color, 4.0)
	_ready_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ready_ring.position.y = 0.04
	_ready_ring.scale = Vector3(1, 0.2, 1)
	_ready_ring.visible = false
	add_child(_ready_ring)


func _build_bar() -> void:
	var height := (data.model_height if data.model_scene else 2.15) * body_scale
	_bar_pivot = Node3D.new()
	_bar_pivot.position = Vector3(0, height + 0.15, 0)
	add_child(_bar_pivot)

	var bg := MeshInstance3D.new()
	var bg_quad := QuadMesh.new()
	bg_quad.size = Vector2(1.04, 0.13 if is_enemy else 0.19)
	bg.mesh = bg_quad
	bg.position.y = 0.0 if is_enemy else -0.03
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

	if not is_enemy:
		_energy_fill = MeshInstance3D.new()
		var eq := QuadMesh.new()
		eq.size = Vector2(1.0, 0.04)
		_energy_fill.mesh = eq
		_energy_fill.material_override = VFX.flat(Color(0.4, 0.8, 1.0), 2)
		_energy_fill.position.y = -0.08
		_energy_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bar_pivot.add_child(_energy_fill)

	var label := Label3D.new()
	var star_text := "" if stars <= 1 else "  " + "*".repeat(stars)
	label.text = data.display_name if is_enemy else "%s  Lv%d%s" % [data.display_name, level, star_text]
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.004
	label.modulate = Color(1, 0.75, 0.75) if is_enemy else Rarity.color_of(data.rarity).lightened(0.3)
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
	if _energy_fill:
		var e := clampf(energy / ENERGY_MAX, 0.0, 1.0)
		_energy_fill.scale.x = maxf(e, 0.001)
		_energy_fill.position.x = -(1.0 - e) * 0.5


func _face_bar_to_camera() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and _bar_pivot:
		_bar_pivot.global_transform.basis = cam.global_transform.basis


# --- Energy & ultimate ------------------------------------------------------------

func ult_ready() -> bool:
	return energy >= ENERGY_MAX and not _ulting


func add_energy(amount: float) -> void:
	if is_enemy or not alive:
		return
	energy = minf(energy + amount, ENERGY_MAX)
	_update_bar()


## Called by Battle. Charges up (slow-mo happens in Main), then unleashes.
func ultimate() -> void:
	if not ult_ready():
		return
	energy = 0.0
	_ulting = true
	_busy = true
	_update_bar()
	play_anim("ultimate")
	if _action_tween:
		_action_tween.kill()
	position = home_position
	var color := data.accent_color
	_action_tween = create_tween()
	_action_tween.tween_property(_body, "position:y", 0.9, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_action_tween.tween_callback(func(): VFX.hit_burst(get_parent(), position + Vector3(0, 1.8, 0), color, true))
	_action_tween.tween_interval(0.12)
	_action_tween.tween_callback(_ultimate_strike)
	_action_tween.tween_interval(0.3)
	_action_tween.tween_property(_body, "position:y", 0.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_action_tween.tween_callback(func():
		_ulting = false
		_busy = false)


func _ultimate_strike() -> void:
	if battle == null:
		return
	var parent := get_parent()
	var amount := atk * (1.0 + buff_atk) * data.ultimate_mult
	if data.role == 2:
		for ally in battle.allies_of(self):
			VFX.beam(parent, ally.position, data.accent_color)
			ally.heal(amount * 0.5)
	else:
		for foe in battle.enemies_of(self):
			VFX.beam(parent, foe.position, data.accent_color)
			foe.take_damage(amount * randf_range(0.95, 1.05), true, data.accent_color, true)
	battle.on_hit(true, is_enemy)
	Sfx.play("ult_impact")
	if data.role != 2:
		match data.ability_style:
			5: start_taunt()
			6: _buff_team(1.5)
			7: _shield_team(2.0)
			8: _revive_allies(99)


# --- Combat -----------------------------------------------------------------------

func _attack(target: Fighter) -> void:
	_busy = true
	_attack_count += 1
	add_energy(ENERGY_PER_ATTACK)
	var is_ability := data.ability_every > 0 and _attack_count % data.ability_every == 0
	play_anim("ability" if is_ability else "attack")
	if is_ability:
		battle.announce_ability(self)
	if data.role == 2:
		_heal_cast(target, is_ability)
		return
	var is_crit := randf() < crit
	var dmg := atk * (1.0 + buff_atk) * (data.ability_mult if is_ability else 1.0) * randf_range(0.9, 1.1) * (2.0 if is_crit else 1.0)
	if data.role == 0:
		_melee(target, dmg, is_ability, is_crit)
	else:
		_ranged(target, dmg, is_ability, is_crit)


func _melee(target: Fighter, dmg: float, is_ability: bool, is_crit: bool) -> void:
	var dir := target.position - position
	dir.y = 0.0
	var strike_pos := target.position - dir.normalized() * (0.9 * target.body_scale)
	strike_pos.y = home_position.y
	_action_tween = create_tween()
	if is_ability and is_heavy():
		# Big wind-up: leap high, hang, then slam down.
		_action_tween.tween_property(self, "position", home_position - dir.normalized() * 0.6 + Vector3(0, 2.2, 0), 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_action_tween.tween_interval(0.12)
	elif is_ability:
		# Wind up: hop back, then dash in.
		_action_tween.tween_property(self, "position", home_position - dir.normalized() * 0.4 + Vector3(0, 0.3, 0), 0.18).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "position", strike_pos, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_action_tween.tween_callback(_land_hit.bind(target, dmg, is_ability, is_crit))
	_action_tween.tween_interval(0.1)
	_action_tween.tween_property(self, "position", home_position, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_action_tween.tween_callback(_end_action)


func _shoot(target: Fighter, big: bool, on_arrive: Callable) -> float:
	var proj := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.22 if big else 0.11
	s.height = s.radius * 2.0
	proj.mesh = s
	proj.material_override = VFX.glow(data.accent_color, 6.0 if big else 4.0)
	proj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(proj)
	proj.position = position + Vector3(0, 1.25 * body_scale, 0)
	var end := target.position + Vector3(0, 1.0 * target.body_scale, 0)
	var flight := 0.32 if big else 0.24
	var pt := proj.create_tween()
	pt.tween_property(proj, "position", end, flight).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	pt.tween_callback(on_arrive)
	pt.tween_callback(proj.queue_free)
	return flight


func _ranged(target: Fighter, dmg: float, is_ability: bool, is_crit: bool) -> void:
	var flight := _shoot(target, is_ability, _land_hit.bind(target, dmg, is_ability, is_crit))
	_recoil(flight)


func _heal_cast(target: Fighter, is_ability: bool) -> void:
	if is_ability:
		for ally in battle.allies_of(self):
			ally.heal(atk * data.ability_mult * 0.5)
		VFX.shockwave(get_parent(), Vector3(position.x, 0.05, position.z), data.accent_color, 4.0)
		_recoil(0.2)
	else:
		var amount := atk * 1.2
		var flight := _shoot(target, false, func():
			if is_instance_valid(target) and target.alive:
				target.heal(amount))
		_recoil(flight)


func _recoil(wait: float) -> void:
	var back := Vector3(0.25 if is_enemy else -0.25, 0, 0)
	_action_tween = create_tween()
	_action_tween.tween_property(self, "position", home_position + back, 0.08)
	_action_tween.tween_property(self, "position", home_position, 0.2)
	_action_tween.tween_interval(maxf(0.0, wait - 0.2))
	_action_tween.tween_callback(_end_action)


func _end_action() -> void:
	_busy = false


func _land_hit(target, dmg: float, is_ability: bool, is_crit := false) -> void:
	if target == null or not is_instance_valid(target) or not target.alive:
		return
	if is_ability:
		_ability_payload(target, dmg, is_crit)
	else:
		_deal(target, dmg, false, is_crit)
	if battle:
		battle.on_hit(is_ability, is_enemy)
	Sfx.play("crit" if is_crit else "hit", -4.0 if not is_ability else 0.0)


## Abilities with a multiplier this big count as HEAVY hits.
const HEAVY_MULT := 8.0


func is_heavy() -> bool:
	return data.role != 2 and data.ability_mult >= HEAVY_MULT


## What an ability does when it lands, by ability_style.
func _ability_payload(target: Fighter, dmg: float, is_crit: bool) -> void:
	var heavy := is_heavy()
	var parent := get_parent()
	match data.ability_style:
		1:  # Cleave: everyone
			VFX.shockwave(parent, Vector3(target.position.x, 0.05, target.position.z), data.accent_color, 5.0)
			for foe in battle.enemies_of(self):
				_deal(foe, dmg, true, is_crit, heavy)
		2:  # Barrage: rapid hits on random enemies
			_deal(target, dmg, true, is_crit)
			for i in range(1, maxi(1, data.ability_hits)):
				get_tree().create_timer(0.09 * i, false).timeout.connect(_barrage_hit.bind(dmg))
		3:  # Execute: more damage the lower their health
			var missing := 1.0 - target.hp / maxf(target.max_hp, 1.0)
			_deal(target, dmg * (1.0 + 2.0 * missing), true, is_crit or missing > 0.5, heavy)
		4:  # Drain: heal for the damage dealt
			_deal(target, dmg, true, is_crit, heavy)
			heal(dmg)
		5:  # Taunt: pull every enemy onto me and patch myself up
			_deal(target, dmg, true, is_crit, heavy)
			start_taunt()
		6:  # Buff the team
			_deal(target, dmg, true, is_crit, heavy)
			_buff_team(1.0)
		7:  # Shield the team
			_deal(target, dmg, true, is_crit, heavy)
			_shield_team(1.0)
		8:  # Revive a fallen ally, or just hit
			if _revives_left <= 0 or _revive_allies(1) == 0:
				_deal(target, dmg, true, is_crit, heavy)
		_:  # Strike
			_deal(target, dmg, true, is_crit, heavy)
	if heavy:
		Engine.set_meta("last_heavy_hit", Time.get_ticks_msec())  # used by the --shot-on-heavy dev flag
		if OS.get_cmdline_user_args().has("--log-heavy"):
			print("HEAVY %s on %s for %d at %.2fs" % [data.id, target.data.id, int(dmg), Engine.get_process_frames() / 60.0])
		VFX.shockwave(parent, Vector3(target.position.x, 0.05, target.position.z), data.accent_color.lightened(0.3), 7.0)
		VFX.hit_burst(parent, target.position + Vector3(0, 1.2, 0), data.accent_color, true)
		battle.on_hit(true, is_enemy)
		Sfx.play("ult_impact", -4.0, 1.15)


## Forces all enemies to target this fighter for taunt_seconds and heals taunt_heal of max HP.
func start_taunt() -> void:
	if not alive:
		return
	taunt_left = data.taunt_seconds
	var hp_before := hp
	heal(max_hp * data.taunt_heal)
	Engine.set_meta("last_taunt", Time.get_ticks_msec())  # used by the --shot-on-taunt dev flag
	if OS.get_cmdline_user_args().has("--log-heavy"):
		print("TAUNT %s healed %d (%d%% -> %d%%) at %.2fs" % [data.id, int(hp - hp_before), int(100 * hp_before / max_hp), int(100 * hp / max_hp), Engine.get_process_frames() / 60.0])
	var parent := get_parent()
	VFX.shockwave(parent, Vector3(position.x, 0.05, position.z), data.accent_color, 6.0)
	VFX.float_text(parent, position + Vector3(0, 2.6 * body_scale, 0), "TAUNT!", data.accent_color.lightened(0.4), 140)
	if battle:
		battle.on_hit(true, is_enemy)
	Sfx.play("boss", -8.0, 1.6)
	_end_taunt_fx()
	# Two glowing rings orbiting the body while the taunt lasts.
	_taunt_fx = Node3D.new()
	for i in 2:
		var ring := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.95 * body_scale
		t.outer_radius = 1.05 * body_scale
		ring.mesh = t
		ring.material_override = VFX.glow(data.accent_color, 2.2)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position.y = (0.5 + 0.9 * i) * body_scale
		ring.rotation_degrees.x = 12.0 if i == 0 else -12.0
		_taunt_fx.add_child(ring)
	add_child(_taunt_fx)


func _end_taunt_fx() -> void:
	if _taunt_fx and is_instance_valid(_taunt_fx):
		_taunt_fx.queue_free()
	_taunt_fx = null


# --- Support --------------------------------------------------------------------------

## Called by Battle when a wave starts.
func on_wave_start() -> void:
	_revives_left = data.revives_per_wave
	if data.ability_style == 7 and data.role != 2:
		_shield_team(1.0)


func _log(msg: String) -> void:
	if OS.get_cmdline_user_args().has("--log-heavy"):
		print("%s %s at %.2fs" % [data.id, msg, Engine.get_process_frames() / 60.0])


func _buff_team(strength: float) -> void:
	if battle == null:
		return
	_log("BUFF x%.1f" % strength)
	VFX.float_text(get_parent(), position + Vector3(0, 2.6 * body_scale, 0), "RALLY!", data.accent_color.lightened(0.4), 120)
	VFX.shockwave(get_parent(), Vector3(position.x, 0.05, position.z), data.accent_color, 5.0)
	for ally in battle.allies_of(self):
		ally.receive_buff(data.buff_atk * strength, data.buff_speed * strength, data.buff_seconds * strength, data.accent_color)
	Sfx.play("level_up", -6.0, 1.2)


func receive_buff(p_atk: float, p_speed: float, seconds: float, color: Color) -> void:
	buff_atk = maxf(buff_atk, p_atk)
	buff_speed = maxf(buff_speed, p_speed)
	buff_left = maxf(buff_left, seconds)
	if _buff_fx == null:
		_buff_fx = VFX.aura(color, 0.7 * body_scale)
		add_child(_buff_fx)


func _clear_buff() -> void:
	buff_left = 0.0
	buff_atk = 0.0
	buff_speed = 0.0
	if _buff_fx and is_instance_valid(_buff_fx):
		_buff_fx.queue_free()
	_buff_fx = null


func _shield_team(strength: float) -> void:
	if battle == null:
		return
	_log("SHIELD x%.1f" % strength)
	VFX.float_text(get_parent(), position + Vector3(0, 2.6 * body_scale, 0), "SHIELDS UP!", data.accent_color.lightened(0.4), 110)
	for ally in battle.allies_of(self):
		ally.receive_shield(ally.max_hp * data.shield_pct * strength, data.accent_color)
	Sfx.play("ui_open", -2.0, 0.7)


func receive_shield(amount: float, color: Color) -> void:
	if not alive:
		return
	shield_hp = maxf(shield_hp, amount)
	if _shield_fx == null:
		_shield_fx = MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.95 * body_scale
		s.height = 2.3 * body_scale
		_shield_fx.mesh = s
		_shield_fx.material_override = VFX.glow(color, 0.9, 0.18)
		_shield_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shield_fx.position.y = 1.1 * body_scale
		add_child(_shield_fx)


func _break_shield() -> void:
	shield_hp = 0.0
	if _shield_fx and is_instance_valid(_shield_fx):
		_shield_fx.queue_free()
	_shield_fx = null


## Brings back up to `count` fallen allies. Returns how many came back.
func _revive_allies(count: int) -> int:
	if battle == null or is_enemy:
		return 0
	var n := 0
	while n < count:
		var f: Fighter = battle.revive_one(data.revive_hp)
		if f == null:
			break
		n += 1
		VFX.beam(get_parent(), f.position, data.accent_color)
		VFX.float_text(get_parent(), f.position + Vector3(0, 2.4 * f.body_scale, 0), "REVIVED!", data.accent_color.lightened(0.4), 120)
	if n > 0:
		_log("REVIVED %d" % n)
		if count == 1:
			_revives_left -= 1  # ultimates don't use up the per-wave revives
		Sfx.play("awaken", -4.0)
		battle.on_hit(true, false)
	return n


func _barrage_hit(dmg: float) -> void:
	if not alive or battle == null:
		return
	var foes: Array = battle.enemies_of(self)
	if foes.is_empty():
		return
	var foe: Fighter = foes.pick_random()
	if data.role == 1:
		_shoot(foe, false, _deal.bind(foe, dmg, true, false))
	else:
		_deal(foe, dmg, true, false)
		Sfx.play("hit", -6.0, 1.3)


## Applies damage to one target, plus this fighter's lifesteal.
func _deal(target, dmg: float, big: bool, is_crit: bool, huge := false) -> void:
	if target == null or not is_instance_valid(target) or not target.alive:
		return
	var color := data.accent_color if not is_enemy else Color(1.0, 0.35, 0.3)
	target.take_damage(dmg, big or is_crit, color, is_crit, huge)
	if data.lifesteal > 0.0:
		heal(dmg * data.lifesteal)


func take_damage(amount: float, big: bool, color: Color, is_crit := false, huge := false) -> void:
	if not alive:
		return
	amount *= 1.0 - clampf(data.armor, 0.0, 0.9)
	if shield_hp > 0.0:
		var absorbed := minf(shield_hp, amount)
		shield_hp -= absorbed
		amount -= absorbed
		VFX.float_text(get_parent(), position + Vector3(randf_range(-0.3, 0.3), 1.7 * body_scale, 0), str(int(round(absorbed))), Color(0.6, 0.85, 1.0), 64)
		if shield_hp <= 0.5:
			_break_shield()
		if amount <= 0.0:
			_flash()
			return
	hp = maxf(hp - amount, 0.0)
	add_energy(ENERGY_PER_HIT)
	_update_bar()
	_flash()
	if not _busy and hp > 0.0:
		play_anim("hit")
	var parent := get_parent()
	VFX.hit_burst(parent, position + Vector3(0, 1.0 * body_scale, 0), color, big)
	var num_pos := position + Vector3(randf_range(-0.3, 0.3), 2.0 * body_scale, 0)
	if huge:
		# Mid-body height so it stays on screen even on giant bosses.
		VFX.float_text(parent, position + Vector3(randf_range(-0.2, 0.2), 1.3 + 0.4 * body_scale, 0.6), "%s!!" % UIKit.fmt(int(round(amount))), Color(1.0, 0.3, 0.2), 230)
	elif is_crit:
		VFX.float_text(parent, num_pos, "%d!" % int(round(amount)), Color(1.0, 0.45, 0.2), 130)
	else:
		VFX.damage_number(parent, num_pos, amount, big)
	# Knockback wiggle on the body.
	if _body:
		var push := 0.18 if is_enemy else -0.18
		var kt := create_tween()
		kt.tween_property(_body, "position:x", push, 0.05)
		kt.tween_property(_body, "position:x", 0.0, 0.12)
	if hp <= 0.0:
		_die()


func heal(amount: float) -> void:
	if not alive:
		return
	var before := hp
	hp = minf(hp + amount, max_hp)
	_update_bar()
	var healed := hp - before
	if healed >= 1.0:
		VFX.float_text(get_parent(), position + Vector3(randf_range(-0.3, 0.3), 2.0 * body_scale, 0), "+%d" % int(healed), Color(0.45, 1.0, 0.55), 70)
		VFX.hit_burst(get_parent(), position + Vector3(0, 1.0, 0), Color(0.45, 1.0, 0.55), false)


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
	if play_anim("death"):
		# The model has its own death animation: let it play, then sink away.
		t.tween_interval(_anim.current_animation_length)
		t.tween_property(self, "scale", Vector3.ZERO, 0.3)
	else:
		t.tween_property(self, "scale", Vector3(1.4, 0.05, 1.4), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		t.tween_interval(0.8)
	t.tween_callback(queue_free)


# --- Model animations ---------------------------------------------------------------
# Name your Blender actions idle / attack / ability / ultimate / hit / death (any case;
# prefixes like "Armature|" are fine). Missing ones fall back sensibly or are skipped.

const _ANIM_KEYS := {
	"idle": ["idle", "stand", "breath"],
	"attack": ["attack", "slash", "punch", "shoot", "cast"],
	"ability": ["ability", "skill", "special"],
	"ultimate": ["ultimate", "ult", "super"],
	"hit": ["hit", "hurt", "damage", "flinch"],
	"death": ["death", "die", "dead", "ko"],
}


func _setup_anims(model: Node) -> void:
	_anim = ModelKit.find_anim_player(model)
	if _anim == null:
		return
	for key in _ANIM_KEYS:
		_anim_names[key] = ModelKit.find_anim(_anim, _ANIM_KEYS[key])
	# Fallbacks: ability -> attack, ultimate -> ability -> attack.
	if _anim_names["ability"] == "":
		_anim_names["ability"] = _anim_names["attack"]
	if _anim_names["ultimate"] == "":
		_anim_names["ultimate"] = _anim_names["ability"]
	var idle: String = _anim_names["idle"]
	if idle != "":
		_anim.get_animation(idle).loop_mode = Animation.LOOP_LINEAR
		_anim.animation_finished.connect(func(_n):
			if alive:
				_anim.play(idle, 0.15))
		_anim.play(idle)


## Plays one of the named animations if the model has it. Returns true if it played.
func play_anim(key: String) -> bool:
	if _anim == null:
		return false
	var anim_name: String = _anim_names.get(key, "")
	if anim_name == "":
		return false
	_anim.play(anim_name, 0.1)
	return true
