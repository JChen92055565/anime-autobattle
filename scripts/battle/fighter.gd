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
## Roster uid of a team member, -1 for enemies. Used by BattleStats.
var uid := -1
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
## Roster uid of whoever gave the shield, for BattleStats.
var _shield_from := -1
var _shield_fx: MeshInstance3D
## Temporary team buff (from Buff supports).
var buff_left := 0.0
var buff_atk := 0.0
var buff_speed := 0.0
var _buff_fx: GPUParticles3D
var _revives_left := 0
## Status effects right now: Status id -> {"left": seconds, "power": percent, "damage": per second, "from": uid}
var statuses: Dictionary = {}
var _status_tick := 1.0
var _status_labels: Node3D
## Gear worn by a team member (inventory items). Empty for enemies.
var gear_items: Array = []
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
## The bars without the name, so each can be hidden in Settings.
var _bars: Node3D
var _name_label: Label3D
## Rarity glow around Legendary and better.
var _aura: GPUParticles3D
var _glow_light: OmniLight3D
var awakened := false
var _awake_fx: GPUParticles3D
var _bar_fill: MeshInstance3D
var _bar_mat: StandardMaterial3D
var _energy_fill: MeshInstance3D
var _ready_ring: MeshInstance3D
var _action_tween: Tween
var _flash_tween: Tween
## Animations from an imported model (empty names = the model doesn't have that one).
var _anim: AnimationPlayer
# Placeholder (stand-in) body parts.
var _eyes: Array = []
var _weapon_pivot: Node3D
var _wrist: Node3D
var _body_twist: Node3D
var _blink_in := 3.0
var _anim_names := {}
## How long the animation that played last takes, in seconds.
var _move_time := 0.0
## What HeroModel.build() returned. Empty for placeholder bodies.
var _model := {}
## The ribbon behind the weapon. Null for bodies without a weapon.
var _trail: WeaponTrail
var _pose_tween: Tween
var _hair_world: Node3D
var _hair_spot := Transform3D.IDENTITY
## Used by HitReaction while the body staggers or flies.
var react_tween: Tween
var react_kind := 0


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
	return data.attack_interval / maxf(1.0 + speed + buff_speed + status_power("haste"), 0.2)


func _ready() -> void:
	home_position = position
	_phase = randf() * TAU
	_cooldown = randf_range(0.3, attack_interval())
	_body = Node3D.new()
	add_child(_body)
	# Face the other side (team toward +X, enemies toward -X), turned partly
	# toward the camera so faces show: a three-quarter view.
	_face_camera()
	_visual = Node3D.new()
	_visual.scale = Vector3.ONE * body_scale
	_body.add_child(_visual)
	if data.model_scene:
		_model = HeroModel.build(_visual, data)
		_flash_meshes.append_array(_model["meshes"])
		_setup_anims()
	else:
		_build_placeholder()
	if data.rarity >= Rarity.LEGENDARY and not is_enemy:
		_aura = VFX.aura(Rarity.color_of(data.rarity), 0.6 * body_scale)
		add_child(_aura)
		_glow_light = OmniLight3D.new()
		_glow_light.light_color = Rarity.color_of(data.rarity)
		_glow_light.light_energy = 1.2 if _model.is_empty() else 0.4  # real models have details to see
		_glow_light.omni_range = 2.5
		_glow_light.position = Vector3(0, 1.0, 0)
		add_child(_glow_light)
	if awakened:
		_show_awakened()
	_add_trail()
	if not is_enemy:
		_build_ready_ring()
	_build_bar()
	Game.settings_changed.connect(_apply_settings)
	_apply_settings()
	# Pop in.
	scale = Vector3.ONE * 0.01
	var t := create_tween()
	t.tween_property(self, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _face_camera() -> void:
	var turn := PI / 2.0 + deg_to_rad(StageView.current()["turn"])
	_body.rotation.y = turn if is_enemy else -turn


## Moves this fighter's spot (another Battle view was picked).
func move_home(spot: Vector3) -> void:
	if spot == home_position:
		return
	home_position = spot
	_face_camera()
	if not _busy:  # otherwise _end_action() moves it
		position = spot


func _process(delta: float) -> void:
	_face_bar_to_camera()
	_carry_hair(HAIR_CALM)
	if battle and battle.scene:
		return  # the whole fight holds its breath during an ultimate scene
	_time += delta
	_update_blink(delta)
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
	if _body and not _ulting and not _has_shared_moves():  # those breathe by themselves
		_body.position.y = sin(_time * 3.0 + _phase) * 0.04
	if battle == null or not battle.is_fighting():
		return
	_update_statuses(delta)
	if not alive or _busy or statuses.has("stun"):
		return
	if not is_enemy and ult_ready() and Game.settings.get("auto_ult", false):
		battle.trigger_ultimate(self, true)
		return
	_cooldown -= delta
	if _cooldown <= 0.0:
		var target = battle.pick_target(self)
		if target:
			_cooldown = attack_interval()
			_attack(target)


## Shows or hides the parts the player can turn off in Settings.
func _apply_settings() -> void:
	_bars.visible = Options.num("fighter_bars") >= 1
	_name_label.visible = Options.num("fighter_bars") >= 2
	if _status_labels:
		_status_labels.visible = Options.on("status_labels")
	for fx in [_aura, _awake_fx, _buff_fx]:
		if fx and is_instance_valid(fx):
			fx.visible = Options.num("effects") > 0
			fx.amount_ratio = 1.0 if Options.num("effects") == 2 else 0.4


# --- Look -------------------------------------------------------------------------

func _build_placeholder() -> void:
	_body_twist = Node3D.new()
	_visual.add_child(_body_twist)
	var parts := StandIn.build(_body_twist, data, is_enemy, is_heavy())
	_flash_meshes.append_array(parts["meshes"])
	_eyes = parts["eyes"]
	_weapon_pivot = parts["weapon_pivot"]
	if data.role == 0:  # bows and orbs leave no ribbon
		_wrist = parts["wrist"]
	_blink_in = randf_range(1.0, 4.0)


## Placeholder bodies and VRoid heroes: blink now and then.
func _update_blink(delta: float) -> void:
	if _eyes.is_empty() and _model.get("face") == null:
		return
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink_in = randf_range(2.0, 5.0)
		if _model.get("face"):
			var close := create_tween()
			close.tween_property(_model["face"], _model["blink"], 1.0, 0.06)
			close.tween_property(_model["face"], _model["blink"], 0.0, 0.1)
		for e in _eyes:
			var t := create_tween()
			t.tween_property(e, "scale:y", 0.1, 0.05)
			t.tween_property(e, "scale:y", 1.0, 0.08)


## The swings of a placeholder body, one after the other. raise / end: the weapon arm
## before and after the blow (X lifts it, Z takes it out to the side), and twist: how far
## the body turns away first. All in degrees.
const SWINGS := [
	{"raise": Vector3(150, 0, 25), "end": Vector3(0, 0, -25), "twist": 38.0},    # down across the body
	{"raise": Vector3(-35, 0, -20), "end": Vector3(150, 0, 30), "twist": -30.0},  # up from below
	{"raise": Vector3(85, 0, 95), "end": Vector3(75, 0, -60), "twist": 55.0},    # flat from the side
]


## Placeholder bodies: swing the weapon arm and turn the body along with it (models play
## their own animation instead). lead: seconds until the blow lands.
func _swing(big: bool, lead := 0.2) -> void:
	if _weapon_pivot == null:
		return
	if _pose_tween:
		_pose_tween.kill()
	_pose_tween = create_tween()
	var t := _pose_tween
	var rest := Vector3(StandIn.ARM_REST, 0, 0)
	if data.role == 0:
		var move: Dictionary = SWINGS[0 if big else _attack_count % SWINGS.size()]
		var windup := lead * 0.6
		t.tween_property(_weapon_pivot, "rotation_degrees", move["raise"], windup).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(_body_twist, "rotation_degrees:y", -float(move["twist"]), windup).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(_weapon_pivot, "rotation_degrees", move["end"], lead - windup + 0.04).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(_body_twist, "rotation_degrees:y", float(move["twist"]) * 0.8, lead - windup + 0.04).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_interval(0.06)
	else:
		t.tween_property(_weapon_pivot, "rotation_degrees", Vector3(100, 0, 20), 0.08).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(_body_twist, "rotation_degrees:y", 22.0, 0.08).set_ease(Tween.EASE_OUT)
		t.tween_interval(0.12)
	t.tween_property(_weapon_pivot, "rotation_degrees", rest, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(_body_twist, "rotation_degrees:y", 0.0, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Puts the ribbon on the weapon of the model or placeholder body.
func _add_trail() -> void:
	var weapon: Node3D = _model.get("weapon", _wrist)
	if weapon == null or data.role == 2:
		return
	var top: float = _model.get("weapon_top", 1.05)
	_trail = WeaponTrail.new()
	_trail.setup(weapon, top * 0.6, top, data.accent_color)
	add_child(_trail)


## Placeholder look of an awakened hero: a glowing ring on the ground and more sparks.
## A real awakened form can replace it once there is a model for it.
func _show_awakened() -> void:
	var ring := MeshInstance3D.new()
	ring.mesh = MeshKit.torus(0.78, 0.86)
	ring.material_override = VFX.glow(data.accent_color.lightened(0.2), 2.5)
	ring.position.y = 0.04
	add_child(ring)
	_awake_fx = VFX.aura(data.accent_color.lightened(0.3), 0.9 * body_scale)
	add_child(_awake_fx)


func _build_ready_ring() -> void:
	_ready_ring = MeshInstance3D.new()
	_ready_ring.mesh = MeshKit.torus(0.62, 0.7, 48, 6)
	_ready_ring.material_override = VFX.glow(data.accent_color, 4.0)
	_ready_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ready_ring.position.y = 0.04
	_ready_ring.scale = Vector3(1, 0.2, 1)
	_ready_ring.visible = false
	add_child(_ready_ring)


func _build_bar() -> void:
	var top: float = _model.get("height", 2.15)
	var height := top * body_scale
	_bar_pivot = Node3D.new()
	_bar_pivot.position = Vector3(0, height + 0.15, 0)
	add_child(_bar_pivot)
	_bars = Node3D.new()
	_bar_pivot.add_child(_bars)

	var bg := MeshInstance3D.new()
	var bg_quad := QuadMesh.new()
	bg_quad.size = Vector2(1.04, 0.13 if is_enemy else 0.19)
	bg.mesh = bg_quad
	bg.position.y = 0.0 if is_enemy else -0.03
	bg.material_override = VFX.flat(Color(0.03, 0.02, 0.06, 0.75), 1)
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bars.add_child(bg)

	_bar_fill = MeshInstance3D.new()
	var fill_quad := QuadMesh.new()
	fill_quad.size = Vector2(1.0, 0.09)
	_bar_fill.mesh = fill_quad
	_bar_mat = VFX.flat(Color(1, 0.25, 0.3) if is_enemy else Color(0.3, 1.0, 0.45), 2)
	_bar_fill.material_override = _bar_mat
	_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bars.add_child(_bar_fill)

	if not is_enemy:
		_energy_fill = MeshInstance3D.new()
		var eq := QuadMesh.new()
		eq.size = Vector2(1.0, 0.04)
		_energy_fill.mesh = eq
		_energy_fill.material_override = VFX.flat(Color(0.4, 0.8, 1.0), 2)
		_energy_fill.position.y = -0.08
		_energy_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bars.add_child(_energy_fill)

	var label := Label3D.new()
	label.text = _name_text()
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.004
	label.modulate = Color(1, 0.75, 0.75) if is_enemy else Rarity.color_of(data.rarity).lightened(0.3)
	label.no_depth_test = true
	label.render_priority = 3
	label.outline_render_priority = 2
	label.position = Vector3(0, 0.17, 0)
	_bar_pivot.add_child(label)
	_name_label = label
	_update_bar()


func _name_text() -> String:
	if is_enemy:
		return data.display_name
	return "%s  Lv%d%s" % [data.display_name, level, "" if stars <= 1 else "  " + "*".repeat(stars)]


## Takes over the hero's new level, stars and gear in the middle of a fight.
## They keep the share of HP they had. s: see Game.combat_stats()
func upgrade(e: Dictionary, s: Dictionary) -> void:
	var share := hp / max_hp
	max_hp = s["hp"]
	hp = max_hp * share
	atk = s["atk"]
	take_entry(e, s)
	_name_label.text = _name_text()
	if awakened and _awake_fx == null:
		_show_awakened()
		_apply_settings()
	_update_bar()


## Copies everything from the roster entry except HP and attack.
func take_entry(e: Dictionary, s: Dictionary) -> void:
	level = int(e["level"])
	speed = s["speed"]
	crit = s["crit"]
	stars = int(e.get("stars", 1))
	awakened = e.get("awakened", false)
	gear_items = Game.worn_items(e)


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
	if not play_anim("ultimate", 0.47):
		_swing(true)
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
		_end_action())


func _ultimate_strike() -> void:
	if battle == null:
		return
	var parent := get_parent()
	var amount := attack_power() * data.ultimate_mult
	var spots: Array = []
	if data.role == 2:
		for ally in battle.allies_of(self):
			spots.append(ally.position)
			ally.heal(amount * 0.5, uid)
	else:
		for foe in battle.enemies_of(self):
			spots.append(foe.position)
			HitReaction.play(foe, HitReaction.STAGGER, position)
			foe.take_damage(amount * randf_range(0.95, 1.05), true, data.accent_color, true, false, uid, HitFX.kind_of(data))
	UltFX.impact(parent, position, spots, data.accent_color, UltFX.style_of(data))
	battle.on_ultimate_hit(self, spots)
	battle.on_hit(true, is_enemy)
	Sfx.play("ult_impact")
	ultimate_extra()


## What a supporter's ultimate does on top of the damage.
func ultimate_extra() -> void:
	if data.role == 2:
		return
	match data.ability_style:
		5: start_taunt()
		6: _buff_team(1.5)
		7: _shield_team(2.0)
		8: _revive_allies(99)


## An ultimate scene takes over this fighter (see UltimateScene).
func begin_scene() -> void:
	energy = 0.0
	_ulting = true
	_busy = true
	_update_bar()
	if _action_tween:
		_action_tween.kill()
	HitReaction.stop(self)


func end_scene() -> void:
	_ulting = false
	position = home_position
	_face_camera()
	_carry_hair(1.0)
	_end_action()
	play_anim("idle")


## Hides what doesn't belong in a scene: the health bar, the name and the rarity light.
func show_extras(on: bool) -> void:
	_bar_pivot.visible = on
	if _glow_light:
		_glow_light.visible = on


## Plays a part of one of the moves made for the scenes. Placeholder bodies swing instead.
func scene_move(clip: String, from := 0.0, to := -1.0, speed := 1.0) -> void:
	if _anim == null or not _anim.has_animation("secret/" + clip):
		_swing(true)
		return
	_anim.stop(true)
	_anim.play_section("secret/" + clip, from, to, 0.1, speed)


## Jumps to a spot and turns toward a direction. Only for scenes.
func teleport(spot: Vector3, dir: Vector3) -> void:
	position = spot
	_body.rotation.y = atan2(-dir.x, -dir.z)
	_carry_hair(1.0)


## How much of a hero's movement their hair and cape ignore. 0 = a dash throws the cape
## over the head, 1 = it only moves with the animation.
const HAIR_CALM := 0.85


## VRoid models only: hair and capes swing by where they were a moment ago, so a dash or a
## jump would throw them around wildly. Here the world they live in moves along.
func _carry_hair(share: float) -> void:
	var model: Node = _model.get("model")
	if model == null or not HeroModel.is_vrm(model):
		return
	var turn := _body.global_rotation.y + _visual.rotation.y
	var now := Transform3D(Basis(Vector3.UP, turn), _visual.global_position)
	if _hair_world == null:
		_hair_world = Node3D.new()
		_hair_world.top_level = true
		add_child(_hair_world)
		_hair_world.global_transform = Transform3D.IDENTITY
		model.default_springbone_center = _hair_world
	else:
		var moved := now * _hair_spot.affine_inverse()
		_hair_world.global_transform = Transform3D.IDENTITY.interpolate_with(moved, share) * _hair_world.global_transform
	_hair_spot = now


# --- Combat -----------------------------------------------------------------------

func _attack(target: Fighter) -> void:
	_busy = true
	_attack_count += 1
	HitReaction.settle(self)
	add_energy(ENERGY_PER_ATTACK)
	var is_ability := data.ability_every > 0 and _attack_count % data.ability_every == 0
	var lead := _strike_delay(is_ability)
	if not play_anim("ability" if is_ability else "attack", lead):
		_swing(is_ability, lead)
	if _trail and data.role == 0:
		_trail.swing(lead + 0.12)
	if data.role == 0:
		_swing_sound(is_ability)
	if is_ability:
		battle.announce_ability(self)
	if data.role == 2:
		_heal_cast(target, is_ability)
		return
	var is_crit := randf() < crit
	var dmg := attack_power() * (data.ability_mult if is_ability else 1.0) * randf_range(0.9, 1.1) * (2.0 if is_crit else 1.0)
	if data.role == 0:
		_melee(target, dmg, is_ability, is_crit)
	else:
		_ranged(target, dmg, is_ability, is_crit)


## Enemies are a bit quieter, so your own team stands out.
const ENEMY_VOLUME := -4.0


func _swing_sound(is_ability: bool) -> void:
	var volume := -8.0 + (ENEMY_VOLUME if is_enemy else 0.0)
	if is_ability and is_heavy():
		Sfx.play("swing_heavy", volume + 3.0)
	else:
		Sfx.play("swing", volume, 0.75 if is_heavy() else 1.0, 0.12)


## The sound of a blow landing: the attack's own, or a shield's if one was in the way.
func _hit_sound(blocked: bool, is_ability: bool, is_crit: bool) -> void:
	var volume := (0.0 if is_ability else -4.0) + (ENEMY_VOLUME if is_enemy else 0.0)
	if is_ability and is_heavy():
		Sfx.play("hit_heavy", volume)
	elif blocked:
		Sfx.play("block", volume)
	else:
		Sfx.play(HIT_SOUNDS[HitFX.kind_of(data)], volume)
	if is_crit:
		Sfx.play("crit", volume - 1.0)


## One per HitFX.Kind that fighters attack with.
const HIT_SOUNDS := { HitFX.Kind.SLASH: "hit_slash", HitFX.Kind.BLUNT: "hit_blunt", HitFX.Kind.MAGIC: "hit_magic" }


## A normal melee attack, in seconds: a small step back to gather speed, the dash, the
## moment of impact, and the way back. Together 0.48: changing that changes how strong
## fast attackers are.
const STEP_BACK := 0.07
const DASH := 0.13
const IMPACT := 0.08
const WALK_BACK := 0.2


## Seconds from the start of an attack until it lands (see _melee), so the
## animation can hit at the same moment. Shots leave right away.
func _strike_delay(is_ability: bool) -> float:
	if data.role != 0:
		return 0.06
	if not is_ability:
		return STEP_BACK + DASH
	return 0.58 if is_heavy() else 0.32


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
	else:
		_action_tween.tween_property(self, "position", home_position - dir.normalized() * 0.22, STEP_BACK).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "position", strike_pos, 0.14 if is_ability else DASH).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_action_tween.tween_callback(_land_hit.bind(target, dmg, is_ability, is_crit))
	if is_ability or is_crit:
		_action_tween.tween_callback(_hit_stop)
	# Keeps sliding a little: a dead stop looks stiff.
	_action_tween.tween_property(self, "position", strike_pos + dir.normalized() * 0.12, 0.1 if is_ability else IMPACT).set_ease(Tween.EASE_OUT)
	var back := 0.24 if is_ability else WALK_BACK
	_action_tween.tween_property(self, "position", home_position, back).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_action_tween.parallel().tween_property(_visual, "position:y", 0.22, back * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_action_tween.parallel().tween_property(_visual, "position:y", 0.0, back * 0.5).set_delay(back * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_action_tween.tween_callback(_end_action)


## Strong blows bite: the attacker's animation sticks for a moment.
func _hit_stop() -> void:
	if _anim == null:
		return
	_anim.speed_scale = 0.05
	var t := create_tween()
	t.tween_interval(0.07)
	t.tween_property(_anim, "speed_scale", 1.0, 0.03)


func _shoot(target: Fighter, big: bool, on_arrive: Callable) -> float:
	var proj := MeshInstance3D.new()
	proj.mesh = MeshKit.sphere(0.22 if big else 0.11)
	proj.material_override = VFX.shared_glow(data.accent_color, 6.0 if big else 4.0)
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
	Sfx.play("shoot", -8.0 + (ENEMY_VOLUME if is_enemy else 0.0), 0.8 if is_ability else 1.0)
	var flight := _shoot(target, is_ability, _land_hit.bind(target, dmg, is_ability, is_crit))
	_recoil(flight)


func _heal_cast(target: Fighter, is_ability: bool) -> void:
	Sfx.play("heal", -4.0 if is_ability else -9.0)
	if is_ability:
		for ally in battle.allies_of(self):
			ally.heal(atk * data.ability_mult * 0.5, uid)
		VFX.shockwave(get_parent(), Vector3(position.x, 0.05, position.z), data.accent_color, 4.0)
		_recoil(0.2)
	else:
		var amount := atk * 1.2
		var flight := _shoot(target, false, func():
			if is_instance_valid(target) and target.alive:
				target.heal(amount, uid))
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
	if not HitReaction.is_playing(self):
		_visual.position = Vector3.ZERO
	position = home_position  # the spot may have moved during the attack (Battle view)


func _land_hit(target, dmg: float, is_ability: bool, is_crit := false) -> void:
	if target == null or not is_instance_valid(target) or not target.alive:
		return
	var blocked: bool = target.shield_hp > 0.0
	if is_ability:
		_ability_payload(target, dmg, is_crit)
	else:
		_deal(target, dmg, false, is_crit)
	_gear_passives(0, target)
	if battle:
		battle.on_hit(is_ability, is_enemy)
	_hit_sound(blocked, is_ability, is_crit)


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
			heal(dmg, uid)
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


## Forces all enemies to target this fighter for taunt_seconds and heals taunt_heal of max HP.
func start_taunt() -> void:
	if not alive:
		return
	taunt_left = data.taunt_seconds
	var hp_before := hp
	heal(max_hp * data.taunt_heal, uid)
	Engine.set_meta("last_taunt", Time.get_ticks_msec())  # used by the --shot-on-taunt dev flag
	if OS.get_cmdline_user_args().has("--log-heavy"):
		print("TAUNT %s healed %d (%d%% -> %d%%) at %.2fs" % [data.id, int(hp - hp_before), int(100 * hp_before / max_hp), int(100 * hp / max_hp), Engine.get_process_frames() / 60.0])
	var parent := get_parent()
	VFX.shockwave(parent, Vector3(position.x, 0.05, position.z), data.accent_color, 6.0)
	VFX.effect_word(parent, position + Vector3(0, 2.6 * body_scale, 0), "TAUNT!", data.accent_color.lightened(0.4), 140)
	if battle:
		battle.on_hit(true, is_enemy)
	Sfx.play("taunt", -3.0)
	_end_taunt_fx()
	# Two glowing rings orbiting the body while the taunt lasts.
	_taunt_fx = Node3D.new()
	for i in 2:
		var ring := MeshInstance3D.new()
		ring.mesh = MeshKit.torus(0.95 * body_scale, 1.05 * body_scale)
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


# --- Status effects -------------------------------------------------------------------

## Attack with buffs counted in.
func attack_power() -> float:
	return atk * (1.0 + buff_atk + status_power("might"))


## Strength of a status as a fraction (0.2 = 20%), 0 if the fighter doesn't have it.
func status_power(id: String) -> float:
	return float(statuses[id]["power"]) / 100.0 if statuses.has(id) else 0.0


## Starts a status, or refreshes it. The stronger and longer one wins.
func apply_status(id: String, power: float, seconds: float, from: Fighter) -> void:
	if not alive:
		return
	if id == "stun" and is_enemy and battle and battle.is_boss_wave():
		seconds *= Status.BOSS_STUN_SHARE
	var old: Dictionary = statuses.get(id, {"left": 0.0, "power": 0.0, "damage": 0.0})
	statuses[id] = {
		"left": maxf(old["left"], seconds), "power": maxf(old["power"], power),
		"damage": maxf(old["damage"], from.attack_power() * power / 100.0), "from": from.uid,
	}
	if old["left"] <= 0.0:
		VFX.effect_word(get_parent(), position + Vector3(randf_range(-0.4, 0.4), 2.5 * body_scale, 0), Status.NAMES[id], Status.COLORS[id], 56)
		_show_statuses()


func _update_statuses(delta: float) -> void:
	if statuses.is_empty():
		return
	_status_tick -= delta
	if _status_tick <= 0.0:
		_status_tick += 1.0
		_burn_and_regen()
	var changed := false
	for id in statuses.keys():
		statuses[id]["left"] -= delta
		if statuses[id]["left"] <= 0.0:
			statuses.erase(id)
			changed = true
	if changed:
		_show_statuses()


func _burn_and_regen() -> void:
	if statuses.has("regen"):
		heal(max_hp * status_power("regen"), statuses["regen"]["from"])
	if statuses.has("burn"):
		take_damage(statuses["burn"]["damage"], false, Status.COLORS["burn"], false, false, statuses["burn"]["from"], HitFX.Kind.EMBER)


## Coloured words above the name.
func _show_statuses() -> void:
	if _status_labels:
		_status_labels.queue_free()
	_status_labels = Node3D.new()
	_status_labels.position.y = 0.42
	_status_labels.visible = Options.on("status_labels")
	_bar_pivot.add_child(_status_labels)
	var row := 0
	for id in statuses:
		var l := Label3D.new()
		l.text = Status.NAMES[id]
		l.font_size = 34
		l.outline_size = 10
		l.pixel_size = 0.004
		l.modulate = Status.COLORS[id]
		l.no_depth_test = true
		l.render_priority = 3
		l.outline_render_priority = 2
		l.position.y = 0.16 * row
		_status_labels.add_child(l)
		row += 1


# --- Gear passives and abilities --------------------------------------------------------

## when: 0 = hit an enemy, 1 = a wave started.
func _gear_passives(when: int, target) -> void:
	for it in gear_items:
		var g: GearData = Content.gear[it["id"]]
		if g.passive == null or g.passive_when != when or int(it["rarity"]) < GearData.PASSIVE_RARITY:
			continue
		if randf() * 100.0 < g.passive_chance:
			_gear_effect(g.passive, target)


## Called by Battle when a gear ability is tapped or fires on Auto.
func use_gear_ability(g: GearData) -> void:
	var parent := get_parent()
	VFX.effect_word(parent, position + Vector3(0, 2.8 * body_scale, 0), g.ability.display_name + "!", g.color.lightened(0.3), 110)
	VFX.shockwave(parent, Vector3(position.x, 0.05, position.z), g.color, 4.0)
	_swing(true)
	_gear_effect(g.ability, battle.first_enemy(self))
	battle.on_hit(true, is_enemy)
	Sfx.play("hit_heavy" if g.ability.damage > 0.0 else "buff", -3.0)


func _gear_effect(e: GearEffect, enemy) -> void:
	var targets: Array = []
	match e.target:
		0: targets = [enemy]
		1: targets = battle.enemies_of(self)
		2: targets = [self]
		3: targets = battle.allies_of(self)
	for t in targets:
		if t == null or not is_instance_valid(t) or not t.alive:
			continue
		if e.damage > 0.0:
			t.take_damage(attack_power() * e.damage / 100.0, true, data.accent_color, false, false, uid, HitFX.Kind.MAGIC)
		if e.heal > 0.0:
			t.heal(t.max_hp * e.heal / 100.0, uid)
		if e.shield > 0.0:
			t.receive_shield(t.max_hp * e.shield / 100.0, data.accent_color, uid)
		if e.status != "none":
			t.apply_status(e.status, e.power, e.seconds, self)


# --- Support --------------------------------------------------------------------------

## Called by Battle when a wave starts.
func on_wave_start() -> void:
	_revives_left = data.revives_per_wave
	if data.ability_style == 7 and data.role != 2:
		_shield_team(1.0)
	_gear_passives(1, null)


func _log(msg: String) -> void:
	if OS.get_cmdline_user_args().has("--log-heavy"):
		print("%s %s at %.2fs" % [data.id, msg, Engine.get_process_frames() / 60.0])


func _buff_team(strength: float) -> void:
	if battle == null:
		return
	_log("BUFF x%.1f" % strength)
	VFX.effect_word(get_parent(), position + Vector3(0, 2.6 * body_scale, 0), "RALLY!", data.accent_color.lightened(0.4), 120)
	VFX.shockwave(get_parent(), Vector3(position.x, 0.05, position.z), data.accent_color, 5.0)
	for ally in battle.allies_of(self):
		ally.receive_buff(data.buff_atk * strength, data.buff_speed * strength, data.buff_seconds * strength, data.accent_color)
	Sfx.play("buff", -3.0)


func receive_buff(p_atk: float, p_speed: float, seconds: float, color: Color) -> void:
	buff_atk = maxf(buff_atk, p_atk)
	buff_speed = maxf(buff_speed, p_speed)
	buff_left = maxf(buff_left, seconds)
	if _buff_fx == null:
		_buff_fx = VFX.aura(color, 0.7 * body_scale)
		add_child(_buff_fx)
		_apply_settings()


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
	VFX.effect_word(get_parent(), position + Vector3(0, 2.6 * body_scale, 0), "SHIELDS UP!", data.accent_color.lightened(0.4), 110)
	for ally in battle.allies_of(self):
		ally.receive_shield(ally.max_hp * data.shield_pct * strength, data.accent_color, uid)
	Sfx.play("shield", -5.0)


func receive_shield(amount: float, color: Color, from_uid := -1) -> void:
	if not alive:
		return
	if amount >= shield_hp:
		_shield_from = from_uid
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
		battle.stats.add(uid, "healed", f.hp)
		VFX.beam(get_parent(), f.position, data.accent_color)
		VFX.effect_word(get_parent(), f.position + Vector3(0, 2.4 * f.body_scale, 0), "REVIVED!", data.accent_color.lightened(0.4), 120)
	if n > 0:
		_log("REVIVED %d" % n)
		if count == 1:
			_revives_left -= 1  # ultimates don't use up the per-wave revives
		Sfx.play("revive", -2.0)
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
		Sfx.play(HIT_SOUNDS[HitFX.kind_of(data)], -6.0, 1.15)


## Applies damage to one target, plus this fighter's lifesteal.
func _deal(target, dmg: float, big: bool, is_crit: bool, huge := false) -> void:
	if target == null or not is_instance_valid(target) or not target.alive:
		return
	var color := data.accent_color if not is_enemy else Color(1.0, 0.35, 0.3)
	target.take_damage(dmg, big or is_crit, color, is_crit, huge, uid, HitFX.kind_of(data))
	if data.lifesteal > 0.0:
		heal(dmg * data.lifesteal, uid)


## from_uid: roster uid of the attacker (-1 for enemies), for BattleStats.
## kind: the shape of the flash (HitFX.Kind).
func take_damage(amount: float, big: bool, color: Color, is_crit := false, huge := false, from_uid := -1, kind := HitFX.Kind.BLUNT) -> void:
	if not alive:
		return
	amount *= (1.0 - clampf(data.armor, 0.0, 0.9)) * (1.0 + status_power("break")) * (1.0 - minf(status_power("guard"), 0.8))
	if shield_hp > 0.0:
		var absorbed := minf(shield_hp, amount)
		shield_hp -= absorbed
		amount -= absorbed
		_count_damage(absorbed, from_uid)
		if battle:
			battle.stats.add(_shield_from, "shielded", absorbed)
		VFX.support_number(get_parent(), position + Vector3(randf_range(-0.3, 0.3), 1.7 * body_scale, 0), VFX.number(absorbed), Color(0.6, 0.85, 1.0), 64)
		if shield_hp <= 0.5:
			_break_shield()
		if amount <= 0.0:
			HitFX.play(get_parent(), position + Vector3(0, 1.1 * body_scale, 0), Color(0.6, 0.85, 1.0), HitFX.Kind.BLOCK)
			_flash()
			return
	_count_damage(minf(hp, amount), from_uid)
	hp = maxf(hp - amount, 0.0)
	add_energy(ENERGY_PER_HIT)
	_update_bar()
	_flash()
	if not _busy and hp > 0.0:
		play_anim("hit")
	var parent := get_parent()
	VFX.hit_burst(parent, position + Vector3(0, 1.0 * body_scale, 0), color, big, kind)
	_show_damage(amount, big, is_crit, huge)
	_recoil_from_hit(big or huge)
	if hp <= 0.0:
		_die()


## A normal blow makes the body flinch, a big one makes it stagger back. Whoever is busy
## attacking, or already flying, isn't interrupted.
func _recoil_from_hit(big: bool) -> void:
	if _busy or HitReaction.is_playing(self, HitReaction.LAUNCH) or (HitReaction.is_playing(self) and not big):
		return
	var from := position + Vector3(-1.0 if is_enemy else 1.0, 0, 0)
	HitReaction.play(self, HitReaction.STAGGER if big else HitReaction.FLINCH, from)


## The number over a fighter that was hit. Settings: Off, Big hits or All.
func _show_damage(amount: float, big: bool, is_crit: bool, huge: bool) -> void:
	var wanted := Options.num("damage_numbers")
	if wanted == 0 or (wanted == 1 and not (big or is_crit or huge)):
		return
	var parent := get_parent()
	var num_pos := position + Vector3(randf_range(-0.3, 0.3), 2.0 * body_scale, 0)
	if huge:
		# Mid-body height so it stays on screen even on giant bosses.
		var text := VFX.number(amount) if Options.on("short_numbers") else UIKit.fmt(roundi(amount))
		VFX.float_text(parent, position + Vector3(randf_range(-0.2, 0.2), 1.3 + 0.4 * body_scale, 0.6), text + "!!", Color(1.0, 0.3, 0.2), 230)
	elif is_crit:
		VFX.float_text(parent, num_pos, VFX.number(amount) + "!", Color(1.0, 0.45, 0.2), 130)
	else:
		VFX.damage_number(parent, num_pos, amount, big)


func _count_damage(amount: float, from_uid: int) -> void:
	if battle:
		battle.stats.add(uid, "taken", amount)
		battle.stats.add(from_uid, "dealt", amount)


## from_uid: roster uid of whoever did the healing (-1 for enemies), for BattleStats.
func heal(amount: float, from_uid: int) -> void:
	if not alive:
		return
	var before := hp
	hp = minf(hp + amount, max_hp)
	_update_bar()
	var healed := hp - before
	if battle:
		battle.stats.add(from_uid, "healed", healed)
	if healed >= 1.0:
		VFX.support_number(get_parent(), position + Vector3(randf_range(-0.3, 0.3), 2.0 * body_scale, 0), "+" + VFX.number(floorf(healed)), Color(0.45, 1.0, 0.55), 70)
		VFX.hit_burst(get_parent(), position + Vector3(0, 1.0, 0), Color(0.45, 1.0, 0.55), false, HitFX.Kind.HEAL)


func heal_full() -> void:
	hp = max_hp
	_update_bar()


## Real models only light up a little when hit, so the art stays visible.
const MODEL_FLASH := 0.16
const STAND_IN_FLASH := 0.3


func _flash() -> void:
	if not Options.on("flashes"):
		return
	if _flash_tween:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_method(_set_flash, STAND_IN_FLASH if _model.is_empty() else MODEL_FLASH, 0.0, 0.14)


func _set_flash(v: float) -> void:
	for m in _flash_meshes:
		if is_instance_valid(m):
			m.set_instance_shader_parameter("flash", v)


func _die() -> void:
	alive = false
	_busy = true
	if _action_tween:
		_action_tween.kill()
	Sfx.play("defeat", -4.0, 1.0 if is_enemy else 0.8)
	died.emit(self)
	var t := create_tween()
	if play_anim("death"):
		# The model has its own death animation: let it play, then sink away.
		t.tween_interval(_move_time)
		t.tween_property(self, "scale", Vector3.ONE * 0.01, 0.3)  # never 0: bouncy hair can't handle that
	else:
		if HitReaction.is_playing(self, HitReaction.LAUNCH):
			t.tween_interval(0.42)  # fly first, then fall apart on the ground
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


func _setup_anims() -> void:
	_anim = _model["anim"]
	if _anim == null:
		return
	if _has_shared_moves():
		_anim.animation_finished.connect(func(_n):
			if alive:
				play_anim("idle"))
		play_anim("idle")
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


## True for models that use the shared animations (HeroModel.MOVES).
func _has_shared_moves() -> bool:
	return not _model.get("moves", {}).is_empty()


## Plays one of the named animations if the model has it. Returns true if it played.
## lead: seconds until the damage lands. Shared animations are timed to it.
func play_anim(key: String, lead := 0.0) -> bool:
	if _anim == null:
		return false
	if _has_shared_moves():
		_move_time = HeroModel.play(_anim, _model["moves"], key, lead, _attack_count)
		return _move_time > 0.0
	var anim_name: String = _anim_names.get(key, "")
	if anim_name == "":
		return false
	_anim.play(anim_name, 0.1)
	_move_time = _anim.current_animation_length
	return true
