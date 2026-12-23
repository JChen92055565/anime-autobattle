class_name UltFX
## The look of ultimates: a charge-up around the hero, then an impact whose
## shape depends on the hero's style. Main runs the camera and timing; this
## file only spawns effects. Everything is coloured by the hero's accent.
##
## To give one hero a signature look later, add a case to style_of() or call
## your own effect from charge()/impact().

enum Style { BLADE, MAGIC, HEAVY, SUPPORT }

const STYLE_NAMES := ["Blade", "Magic", "Heavy", "Support"]


## Picks a style from the fighter's data: healers are Support (their ultimate
## lands on allies), tanks and Titans are Heavy, other melee fighters Blade,
## the rest Magic. Buffers and shielders hit enemies, so they use Blade or Magic.
static func style_of(data: FighterData) -> int:
	if data.role == 2:
		return Style.SUPPORT
	if data.ability_style == 5 or data.tags.has("Titan") or data.size >= 1.3:
		return Style.HEAVY
	if data.role == 0:
		return Style.BLADE
	return Style.MAGIC


static func _level() -> int:
	return Options.num("effects")   # 0 minimal, 1 reduced, 2 full


static func _mesh(parent: Node, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	m.position = pos
	return m


# --- Charge-up --------------------------------------------------------------------

## Energy gathering around the hero. Runs in real time, so it keeps moving
## while the rest of the fight is in slow motion.
static func charge(parent: Node, pos: Vector3, color: Color, style: int) -> void:
	if _level() == 0:
		return
	var bright := color.lightened(0.35)
	# Spinning rune circle on the ground.
	for i in 2:
		var mat := VFX.glow(bright if i == 0 else color, 4.0, 0.0)
		var ring := _mesh(parent, MeshKit.torus(0.9 - i * 0.12, 1.0 - i * 0.12, 64, 4), mat, pos + Vector3(0, 0.04 + i * 0.02, 0))
		ring.scale = Vector3(0.3, 0.05, 0.3)
		var t := ring.create_tween().set_ignore_time_scale(true).set_parallel(true)
		var size := 1.7 if i == 0 else 1.25
		t.tween_property(ring, "scale", Vector3(size, 0.05, size), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(ring, "rotation:y", TAU * (0.5 if i == 0 else -0.7), 0.9)
		t.tween_property(mat, "shader_parameter/alpha", 0.9, 0.15)
		t.chain().tween_property(mat, "shader_parameter/alpha", 0.0, 0.3)
		t.chain().tween_callback(ring.queue_free)
	# Motes rushing in to the chest.
	var chest := pos + Vector3(0, 1.3, 0)
	var motes := 8 if _level() == 1 else 16
	var mote_mat := VFX.shared_glow(bright, 2.5)
	for i in motes:
		var dir := Vector3(randf_range(-1, 1), randf_range(-0.4, 1), randf_range(-1, 1)).normalized()
		var m := _mesh(parent, MeshKit.sphere(0.06, 8, 4), mote_mat, chest + dir * randf_range(1.8, 2.6))
		var t := m.create_tween().set_ignore_time_scale(true)
		t.tween_interval(randf() * 0.15)
		t.tween_property(m, "position", chest, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(m.queue_free)
	# Sparks streaming up off the hero (the camera is close, so nothing that hides them).
	var spark_mat := VFX.shared_glow(color, 3.0)
	for i in (6 if _level() == 1 else 12):
		var a := randf() * TAU
		var start := pos + Vector3(cos(a), 0.1, sin(a)) * randf_range(0.5, 1.1)
		var s := _mesh(parent, MeshKit.box(Vector3(0.03, 0.35, 0.03)), spark_mat, start)
		var t := s.create_tween().set_ignore_time_scale(true)
		t.tween_interval(randf() * 0.3)
		t.tween_property(s, "position:y", start.y + randf_range(2.0, 3.2), 0.5).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(s, "scale", Vector3(0.2, 0.2, 0.2), 0.5)
		t.tween_callback(s.queue_free)
	_real_time_light(parent, chest, color, 0.0, 5.0, 0.55)


## A light that ramps up and then off, in real time.
static func _real_time_light(parent: Node, pos: Vector3, color: Color, from: float, to: float, duration: float) -> void:
	if not Options.on("flashes") or _level() < 2:
		return
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = from
	l.omni_range = 5.0
	parent.add_child(l)
	l.position = pos
	var t := l.create_tween().set_ignore_time_scale(true)
	t.tween_property(l, "light_energy", to, duration)
	t.tween_property(l, "light_energy", 0.0, 0.2)
	t.tween_callback(l.queue_free)


# --- Impact -----------------------------------------------------------------------

## The hit. targets are where the hits land (allies for Support).
static func impact(parent: Node, origin: Vector3, targets: Array, color: Color, style: int) -> void:
	if targets.is_empty():
		return
	var center := Vector3.ZERO
	for p in targets:
		center += p
	center /= targets.size()
	match style:
		Style.BLADE: _blade(parent, center, targets, color)
		Style.MAGIC: _magic(parent, targets, color)
		Style.HEAVY: _heavy(parent, center, targets, color)
		Style.SUPPORT: _support(parent, targets, color)
	VFX.flash_light(parent, center + Vector3(0, 1.5, 0), color, 5.0, 0.35)


## One huge crescent sweeping through the enemy line, and an X slash on each enemy.
static func _blade(parent: Node, center: Vector3, targets: Array, color: Color) -> void:
	for p in targets:
		VFX.hit_burst(parent, p + Vector3(0, 1.1, 0), color, true, HitFX.Kind.SLASH)
	if _level() == 0:
		return
	var white := Color(1, 1, 1).lerp(color, 0.25)
	for layer in 2:
		var mat := VFX.glow(white if layer == 0 else color, 4.0 if layer == 0 else 3.0)
		var arc := _mesh(parent, _crescent(), mat, center + Vector3(0, 1.2, 0))
		arc.rotation = Vector3(deg_to_rad(16 - layer * 10), -1.4, deg_to_rad(-14))
		arc.scale = Vector3.ONE * (0.7 - layer * 0.08)
		var t := arc.create_tween().set_parallel(true)
		t.tween_property(arc, "rotation:y", 0.5, 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		t.tween_property(arc, "scale", Vector3.ONE * (1.25 - layer * 0.1), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(mat, "shader_parameter/alpha", 0.0, 0.35).set_delay(0.08)
		t.chain().tween_callback(arc.queue_free)
	if _level() < 2:
		return
	for p in targets:
		for sgn in [-1.0, 1.0]:
			var mat := VFX.glow(white, 4.0)
			var bar := _mesh(parent, MeshKit.box(Vector3(2.6, 0.07, 0.07)), mat, p + Vector3(0, 1.2, 0.3))
			bar.rotation.z = deg_to_rad(42.0 * sgn)
			bar.scale = Vector3(0.0, 1, 1)
			var t := bar.create_tween()
			t.tween_interval(0.05 if sgn > 0 else 0.0)
			t.tween_property(bar, "scale", Vector3(1, 1, 1), 0.06).set_ease(Tween.EASE_OUT)
			t.tween_property(bar, "scale", Vector3(1.15, 0.2, 0.2), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			t.parallel().tween_property(mat, "shader_parameter/alpha", 0.0, 0.3)
			t.tween_callback(bar.queue_free)


## Pillars of light from the sky onto each enemy, with a magic circle under them.
static func _magic(parent: Node, targets: Array, color: Color) -> void:
	for p in targets:
		VFX.beam(parent, p, color)
		if _level() == 0:
			continue
		VFX.shockwave(parent, p + Vector3(0, 0.05, 0), color, 2.6)
		if _level() < 2:
			continue
		var mat := VFX.glow(color.lightened(0.3), 4.0)
		var circle := _mesh(parent, MeshKit.torus(0.95, 1.0, 64, 4), mat, p + Vector3(0, 0.06, 0))
		circle.scale = Vector3(1.4, 0.05, 1.4)
		var t := circle.create_tween().set_parallel(true)
		t.tween_property(circle, "rotation:y", PI, 0.6)
		t.tween_property(mat, "shader_parameter/alpha", 0.0, 0.6).set_delay(0.15)
		t.chain().tween_callback(circle.queue_free)


## A ground slam: rings rolling out, the floor cracking with light, dust.
static func _heavy(parent: Node, center: Vector3, targets: Array, color: Color) -> void:
	var ground := Vector3(center.x, 0.05, center.z)
	for p in targets:
		VFX.hit_burst(parent, p + Vector3(0, 1.0, 0), color, true)
	if _level() == 0:
		return
	var waves := [4.5, 7.0, 9.5] if _level() == 2 else [6.0]
	for i in waves.size():
		var size: float = waves[i]
		parent.get_tree().create_timer(i * 0.08, false).timeout.connect(func():
			if is_instance_valid(parent):
				VFX.shockwave(parent, ground, color, size))
	if _level() < 2:
		return
	for i in 9:
		var mat := VFX.glow(color.lightened(0.2), 3.0)
		var length := randf_range(1.8, 3.4)
		var crack := _mesh(parent, MeshKit.box(Vector3(length, 0.02, 0.09)), mat, ground)
		var angle := TAU * i / 9.0 + randf_range(-0.2, 0.2)
		crack.rotation.y = angle
		crack.position += Vector3(cos(angle), 0, -sin(angle)) * length * 0.5
		crack.scale = Vector3(0.1, 1, 1)
		var t := crack.create_tween()
		t.tween_property(crack, "scale", Vector3(1, 1, 1), 0.1).set_ease(Tween.EASE_OUT)
		t.tween_interval(0.25)
		t.tween_property(mat, "shader_parameter/alpha", 0.0, 0.5)
		t.tween_callback(crack.queue_free)


## Rising pillars of light and halos over each ally.
static func _support(parent: Node, targets: Array, color: Color) -> void:
	var soft := color.lightened(0.45)
	for p in targets:
		VFX.hit_burst(parent, p + Vector3(0, 1.2, 0), soft, false, HitFX.Kind.HEAL)
		if _level() == 0:
			continue
		var mat := VFX.glow(soft, 1.6, 0.3)
		var pillar := _mesh(parent, MeshKit.cylinder(0.6, 0.6, 6.0, 24), mat, p + Vector3(0, 3.0, 0))
		pillar.scale = Vector3(1, 0.05, 1)
		var t := pillar.create_tween().set_parallel(true)
		t.tween_property(pillar, "scale", Vector3(0.7, 1, 0.7), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(mat, "shader_parameter/alpha", 0.0, 0.6).set_delay(0.15)
		t.chain().tween_callback(pillar.queue_free)
		if _level() < 2:
			continue
		var halo_mat := VFX.glow(soft, 3.0)
		var halo := _mesh(parent, MeshKit.torus(0.7, 0.78, 48, 4), halo_mat, p + Vector3(0, 0.1, 0))
		halo.scale = Vector3(0.6, 0.06, 0.6)
		var ht := halo.create_tween().set_parallel(true)
		ht.tween_property(halo, "position:y", p.y + 2.8, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		ht.tween_property(halo, "scale", Vector3(1.3, 0.06, 1.3), 0.6)
		ht.tween_property(halo_mat, "shader_parameter/alpha", 0.0, 0.6).set_delay(0.2)
		ht.chain().tween_callback(halo.queue_free)


static var _crescent_mesh: ArrayMesh


## A flat crescent (a ring section that is thick in the middle and sharp at
## both ends), lying flat, centred on its circle's middle. Radius 3.
static func _crescent() -> ArrayMesh:
	if _crescent_mesh:
		return _crescent_mesh
	var verts := PackedVector3Array()
	var steps := 40
	var radius := 3.0
	for i in steps + 1:
		var t := float(i) / steps
		var a := deg_to_rad(lerpf(-80.0, 80.0, t))
		var width := sin(t * PI) * 0.45 + 0.01
		var dir := Vector3(sin(a), 0, -cos(a))
		verts.append(dir * radius)
		verts.append(dir * (radius - width))
	var idx := PackedInt32Array()
	for i in steps:
		var o := i * 2
		idx.append_array([o, o + 1, o + 2, o + 1, o + 3, o + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = idx
	_crescent_mesh = ArrayMesh.new()
	_crescent_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _crescent_mesh
