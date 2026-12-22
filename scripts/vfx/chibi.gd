class_name Chibi
extends RefCounted
## Builds the stylized chibi placeholder body for a fighter or enemy (used when
## the fighter has no model_scene). Big head, anime eyes, a hair style, an outfit
## in the fighter's colours, and a weapon that matches its role, tags and ability.
## Everything is picked from the fighter's data, so every fighter looks different
## without any art. Forward is -Z; the weapon hand is +X.

const SKIN_TONES := [
	Color(1.0, 0.88, 0.8), Color(0.98, 0.8, 0.68), Color(0.88, 0.68, 0.52), Color(0.66, 0.47, 0.34),
]

const HEAD_Y := 1.32
const HEAD_R := 0.42

var _root: Node3D
var _meshes: Array[GeometryInstance3D] = []
var _data: FighterData
var _enemy: bool
var _seed: int


## Returns {"meshes": [...toon meshes for the hit flash], "eyes": [Node3D, Node3D],
##          "weapon_pivot": Node3D (rotate on X to swing)}.
static func build(root: Node3D, data: FighterData, is_enemy: bool, heavy: bool) -> Dictionary:
	var c := Chibi.new()
	c._root = root
	c._data = data
	c._enemy = is_enemy
	c._seed = abs(hash(data.id))
	return c._build(heavy)


func _build(heavy: bool) -> Dictionary:
	var d := _data
	var skin: Color = d.body_color.lightened(0.15) if _enemy else SKIN_TONES[_seed % SKIN_TONES.size()]
	var hair := d.accent_color.darkened(0.3)
	if _enemy:
		hair = d.body_color.darkened(0.35)
	var outfit := d.body_color
	var trim := d.accent_color
	var trim_emit := 1.2 if d.rarity >= Rarity.LEGENDARY else 0.35

	var skin_m := _matte(VFX.toon(skin))
	var outfit_m := VFX.toon(outfit)
	var dark_m := VFX.toon(outfit.darkened(0.45))
	var trim_m := VFX.toon(trim, trim_emit, true, 0.015)
	var hair_m := _matte(VFX.toon(hair, 0.15))

	# --- Body ---
	for side in [-1.0, 1.0]:
		_part(_capsule(0.1, 0.36), dark_m, Vector3(side * 0.12, 0.18, 0))
		_part(_sphere(0.11), dark_m, Vector3(side * 0.12, 0.05, -0.04), Vector3.ZERO, Vector3(1, 0.6, 1.35))
	_part(_capsule(0.26, 0.64), outfit_m, Vector3(0, 0.6, 0), Vector3.ZERO, Vector3(1.08, 1, 0.92))
	_part(_torus(0.22, 0.3), trim_m, Vector3(0, 0.42, 0), Vector3.ZERO, Vector3(1.05, 0.55, 0.95))
	_part(_torus(0.12, 0.22), trim_m, Vector3(0, 0.88, 0))
	if d.tags.has("Guardian") or d.tags.has("Iron") or d.armor >= 0.2:
		var metal := VFX.toon(Color(0.72, 0.74, 0.82), 0.1)
		for side in [-1.0, 1.0]:
			_part(_sphere(0.15), metal, Vector3(side * 0.33, 0.84, 0), Vector3.ZERO, Vector3(1.1, 0.7, 1.1))

	# Off-hand arm, resting at the side.
	_part(_capsule(0.075, 0.4), outfit_m, Vector3(-0.32, 0.62, 0), Vector3(0, 0, -14))
	_part(_sphere(0.075), skin_m, Vector3(-0.36, 0.42, -0.02))

	# Weapon arm on a shoulder pivot so it can swing.
	var pivot := Node3D.new()
	pivot.position = Vector3(0.31, 0.82, 0)
	pivot.rotation_degrees = Vector3(-30, 0, 0)
	_root.add_child(pivot)
	_part(_capsule(0.075, 0.4), outfit_m, Vector3(0, -0.18, 0), Vector3.ZERO, Vector3.ONE, pivot)
	_part(_sphere(0.075), skin_m, Vector3(0, -0.38, 0), Vector3.ZERO, Vector3.ONE, pivot)

	# Cape for Legendary and up.
	if d.rarity >= Rarity.LEGENDARY and not _enemy:
		_part(_box(Vector3(0.52, 0.78, 0.035)), VFX.toon(trim.darkened(0.35), 0.2, true, 0.012), Vector3(0, 0.5, 0.27), Vector3(10, 0, 0))

	# --- Head ---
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
		var halo := _part(_torus(0.2, 0.25), VFX.glow(trim, 5.0 if d.rarity == Rarity.SECRET else 3.5), Vector3(0, HEAD_Y + 0.62, 0.05), Vector3(-12, 0, 0))
		_meshes.erase(halo)

	_build_weapon(pivot, heavy, trim, outfit)
	return {"meshes": _meshes, "eyes": eyes, "weapon_pivot": pivot}


func _build_face() -> Array:
	var d := _data
	var eyes: Array = []
	var iris_color := d.accent_color.darkened(0.15)
	for side in [-1.0, 1.0]:
		var eye := Node3D.new()
		eye.position = Vector3(side * 0.15, HEAD_Y - 0.01, -0.378)
		_root.add_child(eye)
		eyes.append(eye)
		if _enemy:
			var glow := _part(_sphere(0.075), VFX.glow(d.accent_color, 4.0), Vector3.ZERO, Vector3(0, 0, side * -15), Vector3(1.2, 0.7, 0.4), eye)
			_meshes.erase(glow)
			continue
		_part(_sphere(0.095), VFX.toon(Color(0.08, 0.06, 0.12), 0.0, false), Vector3(0, 0, 0), Vector3.ZERO, Vector3(0.82, 1.25, 0.35), eye)
		_part(_sphere(0.07), VFX.toon(iris_color, 0.6, false), Vector3(0, -0.02, -0.012), Vector3.ZERO, Vector3(0.8, 1.15, 0.35), eye)
		var shine := _part(_sphere(0.026), VFX.glow(Color.WHITE, 1.4), Vector3(side * 0.02, 0.045, -0.03), Vector3.ZERO, Vector3.ONE, eye)
		_meshes.erase(shine)
	if not _enemy:
		var blush := VFX.toon(Color(1.0, 0.55, 0.6), 0.2, false)
		for side in [-1.0, 1.0]:
			_part(_sphere(0.055), blush, Vector3(side * 0.25, HEAD_Y - 0.11, -0.315), Vector3(0, side * 35, 0), Vector3(1.3, 0.55, 0.3))
		_part(_capsule(0.012, 0.07), VFX.toon(Color(0.35, 0.12, 0.15), 0.0, false), Vector3(0, HEAD_Y - 0.15, -0.392), Vector3(0, 0, 90))
	return eyes


func _build_hair(m: Material) -> void:
	# Cap sits up and back so the face shows; bangs cover the forehead.
	_part(_sphere(0.455), m, Vector3(0, HEAD_Y + 0.1, 0.08))
	for x in [-0.22, -0.08, 0.07, 0.21]:
		_part(_cone(0.1, 0.26), m, Vector3(x, HEAD_Y + 0.25, -0.33), Vector3(-160, 0, x * -60))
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
			_part(_capsule(0.3, 1.05), m, Vector3(0, HEAD_Y - 0.32, 0.2), Vector3(-6, 0, 0), Vector3(1.3, 1, 0.7))
		2:  # Ponytail
			_part(_sphere(0.13), m, Vector3(0, HEAD_Y + 0.2, 0.45))
			_part(_capsule(0.12, 0.62), m, Vector3(0, HEAD_Y - 0.12, 0.55), Vector3(18, 0, 0))
		3:  # Twin buns
			for side in [-1.0, 1.0]:
				_part(_sphere(0.15), m, Vector3(side * 0.3, HEAD_Y + 0.36, 0.08))
		4:  # Fluffy
			for p in [Vector3(0.3, 0.2, 0.1), Vector3(-0.3, 0.2, 0.1), Vector3(0.18, 0.38, 0.22), Vector3(-0.18, 0.38, 0.22), Vector3(0, 0.12, 0.38)]:
				_part(_sphere(0.2), m, Vector3(0, HEAD_Y, 0) + p)


func _build_ears(m: Material, inner: Color) -> void:
	var inner_m := VFX.toon(inner.lerp(Color(1, 0.6, 0.7), 0.5), 0.0, false)
	for side in [-1.0, 1.0]:
		_part(_cone(0.12, 0.3), m, Vector3(side * 0.25, HEAD_Y + 0.46, 0.04), Vector3(0, 0, side * -22))
		_part(_cone(0.07, 0.2), inner_m, Vector3(side * 0.245, HEAD_Y + 0.44, -0.03), Vector3(0, 0, side * -22))


func _build_horns(hair: Color) -> void:
	# Enemies: a dark hood instead of hair, and horns.
	_part(_sphere(0.46), VFX.toon(hair), Vector3(0, HEAD_Y + 0.08, 0.1))
	var horn := VFX.toon(Color(0.12, 0.1, 0.14), 0.0, true, 0.012)
	for side in [-1.0, 1.0]:
		_part(_cone(0.09, 0.38), horn, Vector3(side * 0.24, HEAD_Y + 0.42, 0), Vector3(-10, 0, side * -30))


func _build_weapon(pivot: Node3D, heavy: bool, trim: Color, outfit: Color) -> void:
	var d := _data
	var hand := Vector3(0, -0.4, 0)
	var glow_blade := VFX.toon(trim, 2.0, true, 0.01)
	var wood := VFX.toon(Color(0.42, 0.28, 0.18))
	var metal := VFX.toon(Color(0.75, 0.77, 0.85), 0.1, true, 0.012)
	# Support styles carry their tool in the off hand / beside them.
	match d.ability_style:
		5:  # Taunt: big tower shield on the off arm
			_part(_cylinder(0.32, 0.06), metal, Vector3(-0.45, 0.6, -0.1), Vector3(0, 0, 90), Vector3(1, 1, 1.25))
			_part(_sphere(0.09), glow_blade, Vector3(-0.49, 0.62, -0.1))
		7:  # Shield: a floating crystal shield
			var s := _part(_cylinder(0.24, 0.04), VFX.glow(trim, 2.2, 0.7), Vector3(-0.55, 0.85, -0.2), Vector3(0, 0, 90))
			_meshes.erase(s)
		6:  # Buff: a war banner
			_part(_cylinder(0.025, 1.6), wood, Vector3(-0.42, 0.9, 0.05))
			_part(_box(Vector3(0.03, 0.42, 0.55)), VFX.toon(trim, 0.6, true, 0.01), Vector3(-0.42, 1.45, 0.32))
		8:  # Revive: a lantern
			_part(_box(Vector3(0.16, 0.2, 0.16)), metal, Vector3(-0.42, 0.36, -0.05))
			var lamp := _part(_sphere(0.07), VFX.glow(trim, 4.0), Vector3(-0.42, 0.36, -0.05))
			_meshes.erase(lamp)

	if d.role == 2:  # Healer staff with a glowing ring
		_part(_cylinder(0.025, 1.5), wood, hand + Vector3(0, 0.2, 0), Vector3.ZERO, Vector3.ONE, pivot)
		var ring := _part(_torus(0.1, 0.14), VFX.glow(trim, 3.0), hand + Vector3(0, 1.0, 0), Vector3(90, 0, 0), Vector3.ONE, pivot)
		_meshes.erase(ring)
		return
	if d.role == 1:
		if d.tags.has("Archer"):
			var bow := _part(_torus(0.36, 0.4), wood, hand + Vector3(0, 0, -0.05), Vector3(0, 90, 0), Vector3(1, 1, 0.55), pivot)
			bow.scale = Vector3(1, 1.3, 0.55)
		else:
			var orb := _part(_sphere(0.13), VFX.glow(trim, 3.0), hand + Vector3(0, -0.12, -0.1), Vector3.ZERO, Vector3.ONE, pivot)
			_meshes.erase(orb)
		return
	# Melee
	if heavy or d.tags.has("Titan"):
		_part(_cylinder(0.035, 1.1), wood, hand + Vector3(0, 0.2, 0), Vector3.ZERO, Vector3.ONE, pivot)
		_part(_box(Vector3(0.38, 0.26, 0.26)), metal, hand + Vector3(0, 0.75, 0), Vector3.ZERO, Vector3.ONE, pivot)
		_part(_box(Vector3(0.4, 0.06, 0.28)), glow_blade, hand + Vector3(0, 0.75, 0), Vector3.ZERO, Vector3.ONE, pivot)
	elif d.tags.has("Beast") and not d.tags.has("Blade"):
		for i in 3:
			_part(_cone(0.03, 0.22), glow_blade, hand + Vector3((i - 1) * 0.05, -0.08, -0.1), Vector3(-110, 0, 0), Vector3.ONE, pivot)
	elif d.tags.has("Shadow") and not d.tags.has("Blade"):
		_part(_box(Vector3(0.05, 0.45, 0.02)), glow_blade, hand + Vector3(0, 0.22, -0.05), Vector3.ZERO, Vector3.ONE, pivot)
	else:
		# Sword / katana, pointing up from the hand.
		_part(_box(Vector3(0.06, 1.0, 0.025)), glow_blade, hand + Vector3(0, 0.6, 0), Vector3.ZERO, Vector3.ONE, pivot)
		_part(_box(Vector3(0.2, 0.04, 0.08)), metal, hand + Vector3(0, 0.08, 0), Vector3.ZERO, Vector3.ONE, pivot)
		_part(_cylinder(0.022, 0.16), VFX.toon(outfit.darkened(0.4)), hand, Vector3.ZERO, Vector3.ONE, pivot)


## Less shine: the toon specular dot reads as a glossy bubble on big round shapes.
func _matte(m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter("specular_strength", 0.08)
	return m


# --- Mesh helpers ---------------------------------------------------------------

func _part(mesh: Mesh, mat: Material, pos: Vector3, rot_deg := Vector3.ZERO, scl := Vector3.ONE, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	(parent if parent else _root).add_child(mi)
	_meshes.append(mi)
	return mi


func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 24
	m.rings = 12
	return m


func _capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = maxf(h, r * 2.0)
	return m


func _cone(r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 10
	return m


func _cylinder(r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 16
	return m


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _torus(inner: float, outer: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	return m
