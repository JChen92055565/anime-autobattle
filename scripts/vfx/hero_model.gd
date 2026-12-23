class_name HeroModel
extends RefCounted
## Puts a fighter's own 3D model (model_scene) into the scene, ready to use:
## right size, facing forward, anime shading, animations and a weapon in the hand.
## Used in fights (Fighter) and for the menu pictures (Portraits).
##
## Every human-shaped model with Godot's humanoid bone names can use the shared
## animations in art/animations/hero_moves.tres. Models from VRoid Studio (.vrm)
## get those names on import, so they never need animations of their own.

## The shared animations: Quaternius' Universal Animation Library (CC0, free for any use).
const SHARED_MOVES := preload("res://art/animations/hero_moves.tres")
## Fighting moves made for this game (tools/build_secret_moves.gd). In MOVES they start with "secret/".
const SECRET_MOVES := preload("res://art/animations/secret_moves.tres")

## VRoid heroes are life-sized in metres. This makes one of 175 cm 2 units tall,
## like the rest of the game. Shorter and taller heroes keep their difference.
const VRM_SCALE := 2.0 / 1.75

## Three cuts that flow into each other.
const BLADE_COMBO := [
	{"clip": "secret/Blade_Cut_1", "from": 0.0, "hit": 0.2, "to": 0.85},
	{"clip": "secret/Blade_Cut_2", "from": 0.0, "hit": 0.2, "to": 0.85},
	{"clip": "secret/Blade_Cut_3", "from": 0.0, "hit": 0.21, "to": 0.9},
]

## Which shared animation plays when, per fighting style (see FighterData.moves).
## clip: name in hero_moves.tres. from / to: the part that is used, in seconds.
## hit: the moment the blow lands. The game speeds the clip up so that this
## moment matches the damage number.
## An attack can be a list: the hero then goes through it like a combo.
const MOVES := {
	"sword": {
		"idle": {"clip": "Sword_Idle"},
		"attack": BLADE_COMBO,
		"ability": {"clip": "secret/Blade_Spin", "from": 0.0, "hit": 0.46, "to": 1.15},
		"ultimate": {"clip": "Sword_Attack", "from": 0.0, "hit": 0.5, "to": 1.3},
	},
	"fists": {
		"idle": {"clip": "Idle"},
		"attack": {"clip": "Punch_Jab", "from": 0.08, "hit": 0.22, "to": 0.7},
		"ability": {"clip": "Punch_Cross", "from": 0.0, "hit": 0.35, "to": 0.9},
		"ultimate": {"clip": "Punch_Cross", "from": 0.0, "hit": 0.35, "to": 0.9},
	},
	"magic": {
		"idle": {"clip": "Idle"},
		"attack": {"clip": "Spell_Simple_Shoot", "from": 0.0, "hit": 0.06, "to": 0.5},
		"ability": {"clip": "Spell_Simple_Shoot", "from": 0.0, "hit": 0.06, "to": 0.5},
		"ultimate": {"clip": "Spell_Simple_Idle", "from": 0.0, "hit": 0.5, "to": 0.9},
	},
	"gun": {
		"idle": {"clip": "Pistol_Idle"},
		"attack": {"clip": "Pistol_Shoot", "from": 0.0, "hit": 0.06, "to": 0.5},
		"ability": {"clip": "Pistol_Shoot", "from": 0.0, "hit": 0.06, "to": 0.5},
		"ultimate": {"clip": "Pistol_Shoot", "from": 0.0, "hit": 0.3, "to": 0.62},
	},
	# A quick swordfighter.
	"blade": {
		"idle": {"clip": "secret/Blade_Idle"},
		"attack": BLADE_COMBO,
		"ability": {"clip": "secret/Blade_Spin", "from": 0.0, "hit": 0.46, "to": 1.15},
		"ultimate": {"clip": "secret/Blade_Cut_3", "from": 0.0, "hit": 0.21, "to": 0.9},
	},
	# Slow and huge.
	"crusher": {
		"idle": {"clip": "secret/Crush_Idle"},
		"attack": [
			{"clip": "secret/Crush_Sweep", "from": 0.0, "hit": 0.29, "to": 1.25},
			{"clip": "secret/Crush_Chop", "from": 0.0, "hit": 0.32, "to": 1.4},
		],
		"ability": {"clip": "secret/Crush_Slam", "from": 0.0, "hit": 0.58, "to": 1.7},
		"ultimate": {"clip": "secret/Crush_Chop", "from": 0.0, "hit": 0.32, "to": 1.4},
	},
	# Sword and shield.
	"guard": {
		"idle": {"clip": "secret/Guard_Idle"},
		"attack": [
			{"clip": "secret/Guard_Cut", "from": 0.0, "hit": 0.21, "to": 0.95},
			{"clip": "secret/Guard_Bash", "from": 0.0, "hit": 0.2, "to": 0.85},
			{"clip": "secret/Guard_Thrust", "from": 0.0, "hit": 0.2, "to": 0.9},
		],
		"ability": {"clip": "secret/Guard_Vow", "from": 0.0, "hit": 0.32, "to": 1.4},
		"ultimate": {"clip": "secret/Guard_Judgement", "from": 0.0, "hit": 0.33, "to": 1.7},
	},
	# Dances her spells.
	"fan": {
		"idle": {"clip": "secret/Fan_Idle"},
		"attack": [
			{"clip": "secret/Fan_Sweep_1", "from": 0.02, "hit": 0.12, "to": 0.8},
			{"clip": "secret/Fan_Sweep_2", "from": 0.02, "hit": 0.12, "to": 0.8},
		],
		"ability": {"clip": "secret/Fan_Twirl", "from": 0.22, "hit": 0.42, "to": 1.05},
		"ultimate": {"clip": "secret/Fan_Command", "from": 0.0, "hit": 0.3, "to": 1.8},
	},
}
## The same for every style.
const ALL_STYLES := {
	"hit": {"clip": "Hit_Chest"},
	"portrait": {"clip": "Idle"},
	"death": {"clip": "Death01", "from": 0.3, "hit": 1.0, "to": 1.8},
}

## Middle of the closed fist, seen from the hand bone (fingers point along Y).
const PALM := Vector3(0, 0.075, 0.025)

## Turns a shield so its front looks away from the back of the hand.
const OFFHAND_TURN := Vector3(0, 180, -90)
const OFFHAND_SPOT := Vector3(0, 0.03, -0.03)

## The names in FighterData.moves, in the same order.
const STYLES := ["auto", "sword", "fists", "magic", "gun", "blade", "crusher", "guard", "fan"]


## Adds the model under `root`. Returns {"model": Node, "meshes": [...for the hit flash],
## "anim": AnimationPlayer or null, "moves": {...} (empty = the model has its own animations),
## "weapon": Node3D or null, "weapon_top": its tip,
## "face": MeshInstance3D or null, "blink": blend shape name, "height": top of the head}.
static func build(root: Node3D, data: FighterData) -> Dictionary:
	var model := data.model_scene.instantiate()
	root.add_child(model)
	var out := {"model": model, "meshes": [], "anim": null, "moves": {}, "weapon": null, "weapon_top": 1.0, "face": null, "blink": "", "height": data.model_height}
	if model is Node3D:
		var size := data.model_scale * (VRM_SCALE if is_vrm(model) else 1.0)
		(model as Node3D).scale = Vector3.ONE * size
		# glTF models face +Z (Blender's front view, -Y). Turn to this body's -Z forward.
		(model as Node3D).rotation.y = PI
	if data.toon_shading:
		out["meshes"] = ModelKit.toonify(model)
	if is_vrm(model):
		out["height"] = _top_of(model) * (model as Node3D).scale.y
		_find_blink(model, out)
	var skeleton := human_skeleton(model)
	out["anim"] = ModelKit.find_anim_player(model)
	if skeleton and not _has_own_moves(out["anim"]):
		out["anim"] = _add_shared_moves(skeleton)
		out["moves"] = moves_of(data)
	if skeleton:
		_give_weapon(skeleton, data, data.stand_in_weapon and is_vrm(model), out)
		_give_offhand(skeleton, data)
	return out


## Made in VRoid Studio (or another program that exports .vrm)?
static func is_vrm(model: Node) -> bool:
	return "vrm_meta" in model


## The model's skeleton if it has Godot's humanoid bone names, else null.
static func human_skeleton(model: Node) -> Skeleton3D:
	for node in model.find_children("*", "Skeleton3D", true, false):
		var s := node as Skeleton3D
		if s.find_bone("Hips") >= 0 and s.find_bone("RightHand") >= 0 and s.find_bone("LeftFoot") >= 0:
			return s
	return null


## The animation table for this fighter's style.
static func moves_of(data: FighterData) -> Dictionary:
	var table: Dictionary = MOVES[style_of(data)].duplicate()
	table.merge(ALL_STYLES)
	return table


static func style_of(data: FighterData) -> String:
	if data.moves > 0:
		return STYLES[data.moves]
	if data.role != 0:
		return "magic"
	return "fists" if data.tags.has("Beast") and not data.tags.has("Blade") else "sword"


## Plays one of the shared moves. lead: seconds until the damage lands (0 = normal speed).
## nth: which part of a combo. Returns how long it takes, or 0 if this fighter has no such move.
static func play(player: AnimationPlayer, moves: Dictionary, key: String, lead := 0.0, nth := 0) -> float:
	if player == null or not moves.has(key):
		return 0.0
	var move: Dictionary = moves[key][nth % moves[key].size()] if moves[key] is Array else moves[key]
	var clip: String = move["clip"]
	var from: float = move.get("from", 0.0)
	var to: float = move.get("to", player.get_animation(clip).length)
	var speed := 1.0
	if lead > 0.0 and move.has("hit"):
		speed = clampf((float(move["hit"]) - from) / lead, 0.5, 3.0)
	if key == "idle":
		player.play(clip, 0.15)
	else:
		player.stop(true)  # so the same move can start again right away
		player.play_section(clip, from, to, 0.08, speed)
	return (to - from) / speed


## Models that bring an idle or attack animation keep using their own.
static func _has_own_moves(player: AnimationPlayer) -> bool:
	return ModelKit.find_anim(player, ["idle", "attack", "slash"]) != ""


static func _add_shared_moves(skeleton: Skeleton3D) -> AnimationPlayer:
	var player := AnimationPlayer.new()
	player.name = "SharedMoves"
	skeleton.get_parent().add_child(player)
	# The clips look for "%GeneralSkeleton", the name every humanoid skeleton gets on import.
	player.root_node = player.get_path_to(skeleton.owner if skeleton.owner else skeleton.get_parent())
	player.add_animation_library("", SHARED_MOVES)
	player.add_animation_library("secret", SECRET_MOVES)
	return player


static func _top_of(model: Node) -> float:
	var top := 0.0
	for node in model.find_children("*", "MeshInstance3D", true, false):
		top = maxf(top, (node as MeshInstance3D).get_aabb().end.y)
	return top


## VRM models have a "blink" expression. Finds the mesh and blend shape behind it.
static func _find_blink(model: Node, out: Dictionary) -> void:
	var faces := ModelKit.find_anim_player(model)
	if faces == null or not faces.has_animation("blink"):
		return
	var blink := faces.get_animation("blink")
	for t in blink.get_track_count():
		if blink.track_get_type(t) == Animation.TYPE_BLEND_SHAPE:
			var path := blink.track_get_path(t)
			out["face"] = faces.get_node(faces.root_node).get_node_or_null(NodePath(path.get_concatenated_names()))
			out["blink"] = "blend_shapes/" + path.get_concatenated_subnames()
			return


# --- Weapon ---------------------------------------------------------------------------

## Puts weapon_scene in the right hand, or a stand-in made of simple shapes.
static func _give_weapon(skeleton: Skeleton3D, data: FighterData, stand_in: bool, out: Dictionary) -> void:
	if data.weapon_scene == null and not stand_in:
		return
	var hand := BoneAttachment3D.new()
	hand.name = "Weapon"
	skeleton.add_child(hand)
	hand.bone_name = "RightHand"
	var grip := Node3D.new()
	hand.add_child(grip)
	grip.position = PALM
	# A sword points out of the fist on the thumb's side; a staff stands along the arm.
	grip.rotation_degrees = Vector3(180, 0, 0) if data.role == 2 else Vector3(0, 0, -90)
	if data.weapon_scene:
		_add_weapon(grip, data.weapon_scene)
	else:
		grip.scale = Vector3.ONE * 0.8  # made for the bigger hands of the placeholder bodies
		StandIn.build_weapon(grip, data)
	out["weapon"] = grip
	if data.weapon_scene:
		out["weapon_top"] = _top_of(grip)


static func _add_weapon(grip: Node3D, scene: PackedScene) -> void:
	var weapon := scene.instantiate()
	grip.add_child(weapon)
	for mesh in ModelKit.toonify(weapon):
		for i in (mesh as MeshInstance3D).mesh.get_surface_count():
			var m := (mesh as MeshInstance3D).get_surface_override_material(i) as ShaderMaterial
			if m.shader == VFX.TOON_SHADER:  # the same soft shadows as the hero's clothes
				m.set_shader_parameter("shadow_color", ModelKit.CLOTH_SHADOW)
				m.set_shader_parameter("emission_strength", 0.16)


## Puts offhand_scene (a shield, a second weapon) on the left forearm.
static func _give_offhand(skeleton: Skeleton3D, data: FighterData) -> void:
	if data.offhand_scene == null:
		return
	var arm := BoneAttachment3D.new()
	arm.name = "Offhand"
	skeleton.add_child(arm)
	arm.bone_name = "LeftHand"
	var grip := Node3D.new()
	arm.add_child(grip)
	grip.position = OFFHAND_SPOT
	# The back of the hand looks at the enemy, and the top of the shield is on the thumb's side.
	grip.rotation_degrees = OFFHAND_TURN
	_add_weapon(grip, data.offhand_scene)
