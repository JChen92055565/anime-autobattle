class_name Arena
extends Node3D
## Placeholder arena: floating stone platform, glowing rune ring, crystal pillars,
## drifting light motes. Replace by setting `arena_model` on the Main node.

var _rune_mat: ShaderMaterial
var _floor_mat: ShaderMaterial
var _crystals: Array[Node3D] = []
var _time := 0.0


func _ready() -> void:
	_build_ground()
	_build_runes()
	_build_pillars()
	_build_floating_rocks()
	_build_motes()


func _process(delta: float) -> void:
	_time += delta
	if _rune_mat:
		_rune_mat.set_shader_parameter("energy", 2.2 + sin(_time * 1.7) * 0.8)
	for i in _crystals.size():
		var c := _crystals[i]
		c.rotation.y += delta * 0.8
		c.position.y = float(c.get_meta("base_y")) + sin(_time * 1.3 + i) * 0.15


## Recolours the arena for a world (called by Main on world change).
func set_colors(rune: Color, floor_color: Color, duration := 2.0) -> void:
	var t := create_tween().set_parallel(true)
	t.tween_property(_rune_mat, "shader_parameter/color", rune, duration)
	t.tween_property(_floor_mat, "shader_parameter/albedo", floor_color, duration)


func _mesh(mesh: Mesh, mat: Material, pos: Vector3, rot_deg := Vector3.ZERO, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	(parent if parent else self).add_child(mi)
	return mi


func _build_ground() -> void:
	var base := CylinderMesh.new()
	base.top_radius = 9.0
	base.bottom_radius = 7.5
	base.height = 1.2
	base.radial_segments = 64
	_mesh(base, VFX.toon(Color(0.14, 0.12, 0.22), 0.0, false), Vector3(0, -0.62, 0))

	var top := CylinderMesh.new()
	top.top_radius = 7.0
	top.bottom_radius = 7.0
	top.height = 0.1
	top.radial_segments = 64
	_floor_mat = VFX.toon(Color(0.3, 0.28, 0.4), 0.0, false)
	_mesh(top, _floor_mat, Vector3(0, -0.04, 0))

	# Centre line dividing the two sides.
	var line := BoxMesh.new()
	line.size = Vector3(0.06, 0.02, 9.0)
	_mesh(line, VFX.glow(Color(0.6, 0.8, 1.0), 0.6, 0.25), Vector3(0, 0.02, 0))


func _build_runes() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 6.6
	ring.outer_radius = 6.8
	ring.rings = 96
	ring.ring_segments = 6
	_rune_mat = VFX.glow(Color(0.35, 0.75, 1.0), 2.2)
	var mi := _mesh(ring, _rune_mat, Vector3(0, 0.0, 0))
	mi.scale = Vector3(1, 0.15, 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_pillars() -> void:
	var count := 10
	var pillar_mat := VFX.toon(Color(0.2, 0.17, 0.3))
	var palette := [Color(0.4, 0.8, 1.0), Color(1.0, 0.5, 0.8), Color(0.7, 0.5, 1.0)]
	for i in count:
		var ang := TAU * float(i) / float(count) + 0.3
		var pos := Vector3(cos(ang) * 8.2, 0, sin(ang) * 8.2)
		# Skip the pillars right in front of the camera so they don't block the view.
		if pos.z > 5.0:
			continue
		var h := randf_range(2.6, 4.0)
		var col := BoxMesh.new()
		col.size = Vector3(0.7, h, 0.7)
		_mesh(col, pillar_mat, pos + Vector3(0, h * 0.5, 0), Vector3(0, rad_to_deg(-ang), 0))
		var cap := BoxMesh.new()
		cap.size = Vector3(1.0, 0.25, 1.0)
		_mesh(cap, pillar_mat, pos + Vector3(0, h + 0.1, 0), Vector3(0, rad_to_deg(-ang), 0))

		var crystal_color: Color = palette[i % palette.size()]
		var holder := Node3D.new()
		holder.position = pos + Vector3(0, h + 0.9, 0)
		add_child(holder)
		var gem := CylinderMesh.new()
		gem.top_radius = 0.0
		gem.bottom_radius = 0.28
		gem.height = 0.7
		gem.radial_segments = 4
		_mesh(gem, VFX.glow(crystal_color, 2.5), Vector3(0, 0.35, 0), Vector3.ZERO, holder)
		_mesh(gem, VFX.glow(crystal_color, 2.5), Vector3(0, -0.35, 0), Vector3(180, 0, 0), holder)
		var light := OmniLight3D.new()
		light.light_color = crystal_color
		light.light_energy = 1.6
		light.omni_range = 5.0
		holder.add_child(light)
		_crystals.append(holder)
		holder.set_meta("base_y", holder.position.y)


func _build_floating_rocks() -> void:
	var rock_mat := VFX.toon(Color(0.13, 0.11, 0.2), 0.0, true, 0.05)
	for i in 14:
		# Only behind the arena and off to the far sides: the camera sits at +Z,
		# so anything with z > -6 could float between it and the fight.
		var ang := randf_range(PI + 0.15, TAU - 0.15)
		var dist := randf_range(22.0, 36.0)
		var pos := Vector3(cos(ang) * dist, randf_range(-4.0, 6.0), sin(ang) * dist - 6.0)
		var box := BoxMesh.new()
		var s := randf_range(0.8, 2.6)
		box.size = Vector3(s, s * randf_range(0.5, 1.0), s * randf_range(0.6, 1.2))
		_mesh(box, rock_mat, pos, Vector3(randf() * 40.0, randf() * 360.0, randf() * 40.0))


func _build_motes() -> void:
	var p := GPUParticles3D.new()
	p.amount = 260
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.visibility_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 20, 40))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(14, 3, 9)
	m.direction = Vector3(0, 1, 0)
	m.spread = 25.0
	m.initial_velocity_min = 0.15
	m.initial_velocity_max = 0.5
	m.gravity = Vector3.ZERO
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.0))
	c.add_point(Vector2(0.2, 1.0))
	c.add_point(Vector2(0.8, 1.0))
	c.add_point(Vector2(1.0, 0.0))
	var ct := CurveTexture.new()
	ct.curve = c
	m.scale_curve = ct
	p.process_material = m
	var mesh := SphereMesh.new()
	mesh.radius = 0.03
	mesh.height = 0.06
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = VFX.glow(Color(0.7, 0.85, 1.0), 2.5)
	p.draw_pass_1 = mesh
	p.position = Vector3(0, 2.5, -1.0)
	add_child(p)
