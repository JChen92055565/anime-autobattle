class_name StandIn
extends RefCounted
## Builds the placeholder body for a fighter or enemy (used when the fighter has no
## model_scene). About 6 heads and 2 units tall, with anime eyes, a hair style, an outfit
## in the fighter's colours, and a weapon that matches its role, tags and ability.
## Everything is picked from the fighter's data, so every fighter looks different
## without any art. Forward is -Z; the weapon hand is +X.

const SKIN_TONES := [
	Color(1.0, 0.88, 0.8), Color(0.98, 0.8, 0.68), Color(0.88, 0.68, 0.52), Color(0.66, 0.47, 0.34),
]

## The head is built big, around HEAD_Y, then shrunk to HEAD_SCALE and put at HEAD_AT.
const HEAD_Y := 1.32
const HEAD_R := 0.42
const HEAD_AT := 1.8
const HEAD_SCALE := Vector3(0.37, 0.4, 0.38)
## The weapon arm at rest: 0 hangs down, 90 points forward. Fighter swings it.
const ARM_REST := 25.0
const HAND := Vector3(0, -0.58, 0)
## Less shine: the toon specular dot reads as a glossy bubble on big round shapes.
const MATTE := 0.08

var _root: Node3D
var _meshes: Array[GeometryInstance3D] = []
var _data: FighterData
var _enemy: bool
var _seed: int
## New parts go under this node: the whole body, or the head while it is being built.
var _into: Node3D


## Returns {"meshes": [...toon meshes for the hit flash], "eyes": [Node3D, Node3D],
##          "weapon_pivot": Node3D (rotate on X to swing), "wrist": Node3D (holds the weapon)}.
static func build(root: Node3D, data: FighterData, is_enemy: bool, heavy: bool) -> Dictionary:
	var c := StandIn.new()
	c._root = root
	c._into = root
	c._data = data
	c._enemy = is_enemy
	c._seed = abs(hash(data.id))
	return c._build(heavy)


## Only the weapon, for a real model that has none yet. Handle at 0,0,0, pointing up.
static func build_weapon(grip: Node3D, data: FighterData) -> void:
	var c := StandIn.new()
	c._into = grip
	c._data = data
	c._build_main_weapon(grip, data.role != 2 and data.ability_mult >= Fighter.HEAVY_MULT, data.accent_color, data.body_color)


func _build(heavy: bool) -> Dictionary:
	var d := _data
	var skin: Color = d.body_color.lightened(0.15) if _enemy else SKIN_TONES[_seed % SKIN_TONES.size()]
	var hair := d.accent_color.darkened(0.3)
	if _enemy:
		hair = d.body_color.darkened(0.35)
	var outfit := d.body_color
	var trim := d.accent_color
	var trim_emit := 1.2 if d.rarity >= Rarity.LEGENDARY else 0.35

	var skin_m := VFX.shared_toon(skin, 0.0, true, 0.011, MATTE)
	var outfit_m := VFX.shared_toon(outfit, 0.0, true, 0.011, MATTE)
	var dark_m := VFX.shared_toon(outfit.darkened(0.45), 0.0, true, 0.011, MATTE)
	var trim_m := VFX.shared_toon(trim, trim_emit)
	var hair_m := VFX.shared_toon(hair, 0.15, true, 0.022, MATTE)

	_build_body(outfit_m, dark_m, trim_m, skin_m)
	if d.tags.has("Guardian") or d.tags.has("Iron") or d.armor >= 0.2:
		var metal := VFX.shared_toon(Color(0.72, 0.74, 0.82), 0.1)
		for side in [-1.0, 1.0]:
			_part(_sphere(0.115), metal, Vector3(side * 0.25, 1.5, 0), Vector3.ZERO, Vector3(1.1, 0.75, 1.1))

	# Weapon arm on a shoulder pivot so it can swing.
	var pivot := Node3D.new()
	pivot.position = Vector3(0.22, 1.47, 0)
	pivot.rotation_degrees = Vector3(ARM_REST, 0, 0)
	_root.add_child(pivot)
	_build_arm(pivot, outfit_m, dark_m, trim_m, skin_m)

	# Cape for Legendary and up.
	if d.rarity >= Rarity.LEGENDARY and not _enemy:
		_part(_box(Vector3(0.44, 1.05, 0.03)), VFX.shared_toon(trim.darkened(0.35), 0.2), Vector3(0, 0.98, 0.25), Vector3(9, 0, 0))

	# --- Head ---
	_into = Node3D.new()
	_into.scale = HEAD_SCALE
	_into.position.y = HEAD_AT - HEAD_Y * HEAD_SCALE.y
	_root.add_child(_into)
	_part(_sphere(HEAD_R), skin_m, Vector3(0, HEAD_Y, 0))
	var eyes := _build_face()
	if _enemy:
		_build_horns(hair)
	else:
		_build_hair(hair_m)
	if d.tags.has("Beast"):
		_build_ears(hair_m, skin)

	# Halo for Mythic and Secret.
	if d.rarity >= Rarity.MYTHIC and not _enemy:
		var halo := _part(_torus(0.2, 0.25), VFX.shared_glow(trim, 5.0 if d.rarity == Rarity.SECRET else 3.5), Vector3(0, HEAD_Y + 0.62, 0.05), Vector3(-12, 0, 0))
		_meshes.erase(halo)
	_into = _root

	_build_weapon(pivot, heavy, trim, outfit)
	return {"meshes": _meshes, "eyes": eyes, "weapon_pivot": pivot, "wrist": pivot.get_node("Wrist")}


## Legs, boots, a coat with a skirt, belt, scarf and the off-hand arm.
func _build_body(outfit: Material, dark: Material, trim: Material, skin: Material) -> void:
	for side in [-1.0, 1.0]:
		var x: float = side * 0.095
		_part(_tube(0.09, 0.064, 0.46), dark, Vector3(x, 0.74, 0))
		_part(_tube(0.066, 0.05, 0.42), dark, Vector3(x, 0.32, 0))
		_part(_tube(0.085, 0.062, 0.32), dark, Vector3(x, 0.23, 0))   # boot
		_part(_torus(0.066, 0.092), trim, Vector3(x, 0.39, 0), Vector3.ZERO, Vector3(1, 0.7, 1))
		_part(_sphere(0.075), dark, Vector3(x, 0.045, -0.045), Vector3.ZERO, Vector3(0.9, 0.6, 1.7))
	_part(_tube(0.145, 0.25, 0.44), outfit, Vector3(0, 0.83, 0), Vector3.ZERO, Vector3(1, 1, 0.8))   # skirt of the coat
	_part(_torus(0.225, 0.262), trim, Vector3(0, 0.62, 0), Vector3.ZERO, Vector3(1, 0.7, 0.8))
	_part(_tube(0.2, 0.142, 0.42), outfit, Vector3(0, 1.26, 0), Vector3.ZERO, Vector3(1, 1, 0.68))   # chest
	_part(_capsule(0.085, 0.46), outfit, Vector3(0, 1.46, 0), Vector3(0, 0, 90), Vector3(1, 1, 0.95))   # shoulders
	_part(_torus(0.12, 0.165), dark, Vector3(0, 1.06, 0), Vector3.ZERO, Vector3(1, 1.2, 0.78))   # belt
	_part(_tube(0.05, 0.06, 0.16), skin, Vector3(0, 1.6, 0.01))   # neck
	_part(_torus(0.055, 0.135), trim, Vector3(0, 1.55, 0.005))   # scarf

	var off_arm := Node3D.new()
	off_arm.position = Vector3(-0.22, 1.47, 0)
	off_arm.rotation_degrees = Vector3(8, 0, -14)
	_root.add_child(off_arm)
	_build_arm(off_arm, outfit, dark, trim, skin)


## An arm hanging down from its shoulder, with the hand at HAND.
func _build_arm(shoulder: Node3D, outfit: Material, dark: Material, trim: Material, skin: Material) -> void:
	_part(_capsule(0.062, 0.32), outfit, Vector3(0, -0.13, 0), Vector3.ZERO, Vector3.ONE, shoulder)
	_part(_tube(0.055, 0.082, 0.18), outfit, Vector3(0, -0.31, 0), Vector3.ZERO, Vector3.ONE, shoulder)   # sleeve
	_part(_torus(0.055, 0.09), trim, Vector3(0, -0.4, 0), Vector3.ZERO, Vector3(1, 0.7, 1), shoulder)
	_part(_tube(0.045, 0.038, 0.16), dark, Vector3(0, -0.47, 0), Vector3.ZERO, Vector3.ONE, shoulder)
	_part(_sphere(0.052), skin, HAND, Vector3.ZERO, Vector3(0.9, 1.15, 1), shoulder)


func _build_face() -> Array:
	var d := _data
	var eyes: Array = []
	var iris_color := d.accent_color.darkened(0.15)
	for side in [-1.0, 1.0]:
		var eye := Node3D.new()
		eye.position = Vector3(side * 0.15, HEAD_Y - 0.01, -0.378)
		_into.add_child(eye)
		eyes.append(eye)
		if _enemy:
			var glow := _part(_sphere(0.075), VFX.shared_glow(d.accent_color, 4.0), Vector3.ZERO, Vector3(0, 0, side * -15), Vector3(1.2, 0.7, 0.4), eye)
			_meshes.erase(glow)
			continue
		_part(_sphere(0.095), VFX.shared_toon(Color(0.08, 0.06, 0.12), 0.0, false), Vector3(0, 0, 0), Vector3.ZERO, Vector3(0.82, 1.25, 0.35), eye)
		_part(_sphere(0.07), VFX.shared_toon(iris_color, 0.6, false), Vector3(0, -0.02, -0.012), Vector3.ZERO, Vector3(0.8, 1.15, 0.35), eye)
		var shine := _part(_sphere(0.026), VFX.shared_glow(Color.WHITE, 1.4), Vector3(side * 0.02, 0.045, -0.03), Vector3.ZERO, Vector3.ONE, eye)
		_meshes.erase(shine)
	if not _enemy:
		var blush := VFX.shared_toon(Color(1.0, 0.55, 0.6), 0.2, false)
		for side in [-1.0, 1.0]:
			_part(_sphere(0.055), blush, Vector3(side * 0.25, HEAD_Y - 0.11, -0.315), Vector3(0, side * 35, 0), Vector3(1.3, 0.55, 0.3))
		_part(_capsule(0.012, 0.07), VFX.shared_toon(Color(0.35, 0.12, 0.15), 0.0, false), Vector3(0, HEAD_Y - 0.15, -0.392), Vector3(0, 0, 90))
	return eyes


func _build_hair(m: Material) -> void:
	# Cap sits up and back so the face shows; bangs cover the forehead.
	_part(_sphere(0.455), m, Vector3(0, HEAD_Y + 0.1, 0.08))
	for x in [-0.3, -0.17, -0.04, 0.1, 0.23, 0.33]:
		_part(_cone(0.12, 0.36), m, Vector3(x, HEAD_Y + 0.23, -0.36 + absf(x) * 0.35), Vector3(-166, 0, x * -50))
	# Locks in front of the ears and down the neck, so nobody looks bald from the side.
	for side in [-1.0, 1.0]:
		_part(_cone(0.13, 0.62), m, Vector3(side * 0.4, HEAD_Y - 0.12, -0.16), Vector3(176, 0, side * 6))
		_part(_cone(0.17, 0.72), m, Vector3(side * 0.37, HEAD_Y - 0.16, 0.12), Vector3(184, 0, side * 8))
	for x in [-0.26, 0.0, 0.26]:
		_part(_cone(0.2, 0.7), m, Vector3(x, HEAD_Y - 0.22, 0.32), Vector3(192, 0, x * 20))
	match _seed / 7 % 5:
		0:  # Spiky
			var spikes := [
				[Vector3(0, 0.5, 0.05), Vector3(-15, 0, 0)],
				[Vector3(0.22, 0.42, 0.05), Vector3(-5, 0, -45)],
				[Vector3(-0.22, 0.42, 0.05), Vector3(-5, 0, 45)],
				[Vector3(0.12, 0.38, 0.3), Vector3(40, 0, -25)],
				[Vector3(-0.12, 0.38, 0.3), Vector3(40, 0, 25)],
				[Vector3(0, 0.25, 0.42), Vector3(75, 0, 0)],
			]
			for s in spikes:
				_part(_cone(0.15, 0.42), m, Vector3(0, HEAD_Y, 0) + s[0], s[1])
		1:  # Long, down the back
			_part(_capsule(0.3, 2.0), m, Vector3(0, HEAD_Y - 0.8, 0.3), Vector3(-6, 0, 0), Vector3(1.3, 1, 0.7))
		2:  # Ponytail
			_part(_sphere(0.13), m, Vector3(0, HEAD_Y + 0.2, 0.45))
			_part(_capsule(0.14, 1.5), m, Vector3(0, HEAD_Y - 0.5, 0.62), Vector3(-10, 0, 0))
		3:  # Twin buns
			for side in [-1.0, 1.0]:
				_part(_sphere(0.15), m, Vector3(side * 0.3, HEAD_Y + 0.36, 0.08))
		4:  # Fluffy
			for p in [Vector3(0.3, 0.2, 0.1), Vector3(-0.3, 0.2, 0.1), Vector3(0.18, 0.38, 0.22), Vector3(-0.18, 0.38, 0.22), Vector3(0, 0.12, 0.38)]:
				_part(_sphere(0.2), m, Vector3(0, HEAD_Y, 0) + p)


func _build_ears(m: Material, inner: Color) -> void:
	var inner_m := VFX.shared_toon(inner.lerp(Color(1, 0.6, 0.7), 0.5), 0.0, false)
	for side in [-1.0, 1.0]:
		_part(_cone(0.12, 0.3), m, Vector3(side * 0.25, HEAD_Y + 0.46, 0.04), Vector3(0, 0, side * -22))
		_part(_cone(0.07, 0.2), inner_m, Vector3(side * 0.245, HEAD_Y + 0.44, -0.03), Vector3(0, 0, side * -22))


func _build_horns(hair: Color) -> void:
	# Enemies: a dark hood instead of hair, and horns.
	_part(_sphere(0.46), VFX.shared_toon(hair), Vector3(0, HEAD_Y + 0.08, 0.1))
	var horn := VFX.shared_toon(Color(0.12, 0.1, 0.14), 0.0, true, 0.022)
	for side in [-1.0, 1.0]:
		_part(_cone(0.09, 0.38), horn, Vector3(side * 0.24, HEAD_Y + 0.42, 0), Vector3(-10, 0, side * -30))


func _build_weapon(pivot: Node3D, heavy: bool, trim: Color, outfit: Color) -> void:
	var d := _data
	# The wrist tilts the weapon: upright for staffs and bows, forward for the rest.
	var wrist := Node3D.new()
	wrist.name = "Wrist"
	wrist.position = HAND
	wrist.rotation_degrees.x = -ARM_REST if d.role != 0 else -ARM_REST - 35.0
	pivot.add_child(wrist)
	_build_main_weapon(wrist, heavy, trim, outfit)
	var glow_blade := VFX.shared_toon(trim, 2.0, true, 0.006)
	var wood := VFX.shared_toon(Color(0.42, 0.28, 0.18))
	var metal := VFX.shared_toon(Color(0.75, 0.77, 0.85), 0.1)
	# Support styles carry their tool in the off hand / beside them.
	match d.ability_style:
		5:  # Taunt: big tower shield on the off arm
			_part(_cylinder(0.32, 0.06), metal, Vector3(-0.46, 1.0, -0.1), Vector3(0, 0, 90), Vector3(1, 1, 1.25))
			_part(_sphere(0.09), glow_blade, Vector3(-0.5, 1.0, -0.1))
		7:  # Shield: a floating crystal shield
			var s := _part(_cylinder(0.24, 0.04), VFX.shared_glow(trim, 2.2, 0.7), Vector3(-0.52, 1.15, -0.2), Vector3(0, 0, 90))
			_meshes.erase(s)
		6:  # Buff: a war banner
			_part(_cylinder(0.025, 2.2), wood, Vector3(-0.37, 1.15, -0.03))
			_part(_box(Vector3(0.03, 0.42, 0.55)), VFX.shared_toon(trim, 0.6), Vector3(-0.37, 1.98, 0.26))
		8:  # Revive: a lantern
			_part(_box(Vector3(0.16, 0.2, 0.16)), metal, Vector3(-0.37, 0.78, -0.08))
			var lamp := _part(_sphere(0.07), VFX.shared_glow(trim, 4.0), Vector3(-0.37, 0.78, -0.08))
			_meshes.erase(lamp)


## The weapon in the right hand, pointing up from `wrist`.
func _build_main_weapon(wrist: Node3D, heavy: bool, trim: Color, outfit: Color) -> void:
	var d := _data
	var hand := Vector3.ZERO
	var glow_blade := VFX.shared_toon(trim, 2.0, true, 0.006)
	var wood := VFX.shared_toon(Color(0.42, 0.28, 0.18))
	var metal := VFX.shared_toon(Color(0.75, 0.77, 0.85), 0.1)
	if d.role == 2:  # Healer staff with a glowing ring
		_part(_cylinder(0.022, 1.7), wood, hand + Vector3(0, 0.08, 0), Vector3.ZERO, Vector3.ONE, wrist)
		var ring := _part(_torus(0.1, 0.14), VFX.shared_glow(trim, 3.0), hand + Vector3(0, 1.0, 0), Vector3(90, 0, 0), Vector3.ONE, wrist)
		_meshes.erase(ring)
		return
	if d.role == 1:
		if d.tags.has("Archer"):
			var bow := _part(_torus(0.36, 0.4), wood, hand + Vector3(0, 0, -0.05), Vector3(0, 90, 0), Vector3(1, 1, 0.55), wrist)
			bow.scale = Vector3(1, 1.3, 0.55)
		else:
			var orb := _part(_sphere(0.13), VFX.shared_glow(trim, 3.0), hand + Vector3(0, -0.12, -0.1), Vector3.ZERO, Vector3.ONE, wrist)
			_meshes.erase(orb)
		return
	# Melee
	if heavy or d.tags.has("Titan"):
		_part(_cylinder(0.035, 1.1), wood, hand + Vector3(0, 0.2, 0), Vector3.ZERO, Vector3.ONE, wrist)
		_part(_box(Vector3(0.38, 0.26, 0.26)), metal, hand + Vector3(0, 0.75, 0), Vector3.ZERO, Vector3.ONE, wrist)
		_part(_box(Vector3(0.4, 0.06, 0.28)), glow_blade, hand + Vector3(0, 0.75, 0), Vector3.ZERO, Vector3.ONE, wrist)
	elif d.tags.has("Beast") and not d.tags.has("Blade"):
		for i in 3:
			_part(_cone(0.03, 0.22), glow_blade, hand + Vector3((i - 1) * 0.05, -0.08, -0.1), Vector3(-110, 0, 0), Vector3.ONE, wrist)
	elif d.tags.has("Shadow") and not d.tags.has("Blade"):
		_part(_box(Vector3(0.05, 0.45, 0.02)), glow_blade, hand + Vector3(0, 0.22, -0.05), Vector3.ZERO, Vector3.ONE, wrist)
	else:
		# Sword / katana, pointing up from the hand.
		_part(_box(Vector3(0.06, 1.0, 0.025)), glow_blade, hand + Vector3(0, 0.6, 0), Vector3.ZERO, Vector3.ONE, wrist)
		_part(_box(Vector3(0.2, 0.04, 0.08)), metal, hand + Vector3(0, 0.08, 0), Vector3.ZERO, Vector3.ONE, wrist)
		_part(_cylinder(0.022, 0.16), VFX.shared_toon(outfit.darkened(0.4)), hand, Vector3.ZERO, Vector3.ONE, wrist)


# --- Mesh helpers ---------------------------------------------------------------

func _part(mesh: Mesh, mat: Material, pos: Vector3, rot_deg := Vector3.ZERO, scl := Vector3.ONE, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	(parent if parent else _into).add_child(mi)
	_meshes.append(mi)
	return mi


func _sphere(r: float) -> SphereMesh:
	return MeshKit.sphere(r)


func _capsule(r: float, h: float) -> CapsuleMesh:
	return MeshKit.capsule(r, h)


func _cone(r: float, h: float) -> CylinderMesh:
	return MeshKit.cylinder(0.0, r, h, 10)


## A round part that gets wider or narrower: top radius, bottom radius, height.
func _tube(top: float, bottom: float, h: float) -> CylinderMesh:
	return MeshKit.cylinder(top, bottom, h, 20)


func _cylinder(r: float, h: float) -> CylinderMesh:
	return MeshKit.cylinder(r, r, h, 16)


func _box(size: Vector3) -> BoxMesh:
	return MeshKit.box(size)


func _torus(inner: float, outer: float) -> TorusMesh:
	return MeshKit.torus(inner, outer)
