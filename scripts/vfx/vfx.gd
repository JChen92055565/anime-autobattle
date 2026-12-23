class_name VFX
## Shared materials and one-shot effects. All functions are static:
## call them like VFX.hit_burst(parent, position, color).

const TOON_SHADER := preload("res://shaders/toon.gdshader")
const OUTLINE_SHADER := preload("res://shaders/outline.gdshader")
const GLOW_SHADER := preload("res://shaders/glow.gdshader")


## Cel-shaded material with an outline pass.
static func toon(color: Color, emission := 0.0, outline := true, outline_thickness := 0.011) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TOON_SHADER
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("emission_strength", emission)
	if outline:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE_SHADER
		o.set_shader_parameter("thickness", outline_thickness)
		o.set_shader_parameter("outline_color", line_color(color))
		m.next_pass = o
	return m


## The outline is a dark, rich version of the part's own colour, softer than black ink.
static func line_color(c: Color) -> Color:
	return Color.from_hsv(c.h, clampf(c.s * 1.25, 0.25, 0.85), c.v * 0.3)


static var _shared := {}   # what a shared material or mesh looks like -> the resource


## Like toon(), but everyone asking for the same look gets the same material.
## Use it for things that are built often, and never change the material afterwards.
## specular: strength of the shiny dot, -1 for the shader's own.
static func shared_toon(color: Color, emission := 0.0, outline := true, outline_thickness := 0.011, specular := -1.0) -> ShaderMaterial:
	var key := ["toon", color, emission, outline, outline_thickness, specular]
	if not _shared.has(key):
		var m := toon(color, emission, outline, outline_thickness)
		if specular >= 0.0:
			m.set_shader_parameter("specular_strength", specular)
		_shared[key] = m
	return _shared[key]


## Like glow(), but shared. Never change the material afterwards (so no fading out).
static func shared_glow(color: Color, energy := 3.0, alpha := 1.0) -> ShaderMaterial:
	var key := ["glow", color, energy, alpha]
	if not _shared.has(key):
		_shared[key] = glow(color, energy, alpha)
	return _shared[key]


## Additive glowing material. energy above 1 blooms.
static func glow(color: Color, energy := 3.0, alpha := 1.0, vertex_color := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLOW_SHADER
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("energy", energy)
	m.set_shader_parameter("alpha", alpha)
	m.set_shader_parameter("use_vertex_color", vertex_color)
	return m


## The material of every weapon ribbon (WeaponTrail). The colour comes from the ribbon.
static func shared_trail() -> ShaderMaterial:
	if not _shared.has("trail"):
		_shared["trail"] = glow(Color.WHITE, 2.2, 0.5, true)
	return _shared["trail"]


## Flat unlit material for UI-in-world bits (health bars). Drawn on top of everything.
static func flat(color: Color, priority := 0) -> StandardMaterial3D:
	# Godot throws a built-in material's shader away with the last one using it and
	# then has to compile it again (a stutter), so one is always kept.
	if not _shared.has("flat"):
		_shared["flat"] = _new_flat(Color.WHITE, 0)
		_shared["flat"].get_rid()  # Godot only makes the shader when somebody asks for it
	return _new_flat(color, priority)


static func _new_flat(color: Color, priority: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	m.render_priority = priority
	return m


static func _fade_curve() -> CurveTexture:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 1.0))
	c.add_point(Vector2(1.0, 0.0))
	var t := CurveTexture.new()
	t.curve = c
	return t


## Burst of glowing sparks. Bigger and brighter when `big` is true.
static func hit_burst(parent: Node, pos: Vector3, color: Color, big := false) -> void:
	if Options.num("effects") == 0:
		return
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 48 if big else 20
	if Options.num("effects") == 1:
		p.amount /= 2
	p.lifetime = 0.6 if big else 0.4
	p.process_material = _burst_motion(big)
	p.draw_pass_1 = _spark(0.045, color, 5.0 if big else 3.5)
	parent.add_child(p)
	p.position = pos
	p.emitting = true
	_free_later(p, p.lifetime + 0.5)
	if big:
		flash_light(parent, pos, color, 6.0, 0.35)
		shockwave(parent, Vector3(pos.x, 0.05, pos.z), color)


## How burst sparks fly. Shared: a new one per hit would compile its shader every time.
static func _burst_motion(big: bool) -> ParticleProcessMaterial:
	var key := ["burst", big]
	if _shared.has(key):
		return _shared[key]
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.15
	m.direction = Vector3(0, 1, 0)
	m.spread = 180.0
	m.initial_velocity_min = 3.0 if big else 2.0
	m.initial_velocity_max = 7.0 if big else 4.5
	m.gravity = Vector3(0, -7, 0)
	m.damping_min = 2.0
	m.damping_max = 4.0
	m.scale_min = 0.6
	m.scale_max = 1.4
	m.scale_curve = _fade_curve()
	_shared[key] = m
	return m


## The little glowing ball used as a particle.
static func _spark(radius: float, color: Color, energy: float) -> SphereMesh:
	var key := ["spark", radius, color, energy]
	if not _shared.has(key):
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0
		mesh.radial_segments = 6
		mesh.rings = 3
		mesh.material = glow(color, energy)
		_shared[key] = mesh
	return _shared[key]


## Short-lived point light, for big impacts.
static func flash_light(parent: Node, pos: Vector3, color: Color, energy := 4.0, duration := 0.3) -> void:
	if Options.num("effects") < 2 or not Options.on("flashes"):
		return
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = 4.0
	parent.add_child(l)
	l.position = pos
	var t := l.create_tween()
	t.tween_property(l, "light_energy", 0.0, duration)
	t.tween_callback(l.queue_free)


## Expanding glowing ring on the ground.
static func shockwave(parent: Node, pos: Vector3, color: Color, size := 3.0) -> void:
	if Options.num("effects") == 0:
		return
	var ring := MeshInstance3D.new()
	ring.mesh = MeshKit.torus(0.42, 0.5, 48, 8)
	var mat := glow(color, 4.0)
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	ring.position = pos
	ring.scale = Vector3(0.3, 0.3, 0.3)
	var t := ring.create_tween().set_parallel(true)
	t.tween_property(ring, "scale", Vector3(size, 0.6, size), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(mat, "shader_parameter/alpha", 0.0, 0.45)
	t.chain().tween_callback(ring.queue_free)


## Pillar of light slamming down from the sky (ultimates).
static func beam(parent: Node, pos: Vector3, color: Color) -> void:
	var b := MeshInstance3D.new()
	b.mesh = MeshKit.cylinder(0.45, 0.45, 14.0, 24)
	var mat := glow(color.lightened(0.3), 6.0)
	b.material_override = mat
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(b)
	b.position = Vector3(pos.x, 7.0, pos.z)
	b.scale = Vector3(0.1, 1, 0.1)
	var t := b.create_tween()
	t.tween_property(b, "scale", Vector3(1.6, 1, 1.6), 0.08).set_ease(Tween.EASE_OUT)
	t.tween_property(b, "scale", Vector3(0.05, 1, 0.05), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(mat, "shader_parameter/alpha", 0.0, 0.35)
	t.tween_callback(b.queue_free)
	hit_burst(parent, pos + Vector3(0, 1.0, 0), color, true)


## A number as shown in the fight: shortened if the player wants that.
static func number(amount: float) -> String:
	var n := roundi(amount)
	return UIKit.short(n) if Options.on("short_numbers") else str(n)


## Pop-up words (Burn, TAUNT!, ...). Players can turn these off.
static func effect_word(parent: Node, pos: Vector3, text: String, color: Color, size := 76) -> void:
	if Options.on("effect_words"):
		float_text(parent, pos, text, color, size)


## Healing and shield numbers. Players can turn these off.
static func support_number(parent: Node, pos: Vector3, text: String, color: Color, size := 76) -> void:
	if Options.on("support_numbers"):
		float_text(parent, pos, text, color, size)


## Floating number above a unit.
static func damage_number(parent: Node, pos: Vector3, amount: float, big := false) -> void:
	float_text(parent, pos, number(amount), Color(1.0, 0.86, 0.25) if big else Color(1, 1, 1), 120 if big else 76)


static func float_text(parent: Node, pos: Vector3, text: String, color: Color, size := 76) -> void:
	var l := _pop_up(text, color, size)
	parent.add_child(l)
	l.position = pos
	l.scale = Vector3.ONE * 1.6
	var t := l.create_tween().set_parallel(true)
	t.tween_property(l, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "position", pos + Vector3(0, 0.9, 0), 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.45)
	t.tween_property(l, "outline_modulate:a", 0.0, 0.35).set_delay(0.45)
	t.chain().tween_callback(l.queue_free)


static func _pop_up(text: String, color: Color, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = int(size * [0.7, 1.0, 1.35][Options.num("text_size")])
	l.outline_size = 22
	l.pixel_size = 0.004
	l.modulate = color
	l.outline_modulate = Color(0.05, 0.02, 0.08, 1.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 20
	l.outline_render_priority = 19
	return l


## Rising glowing motes around a fighter's feet (used for Legendary and up).
static func aura(color: Color, radius := 0.6) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 40
	p.lifetime = 1.4
	p.process_material = _aura_motion(radius)
	p.draw_pass_1 = _spark(0.035, color, 3.0)
	return p


static func _aura_motion(radius: float) -> ParticleProcessMaterial:
	var key := ["aura", radius]
	if _shared.has(key):
		return _shared[key]
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3(0, 1, 0)
	m.emission_ring_radius = radius
	m.emission_ring_inner_radius = radius * 0.7
	m.emission_ring_height = 0.05
	m.direction = Vector3(0, 1, 0)
	m.spread = 10.0
	m.initial_velocity_min = 0.6
	m.initial_velocity_max = 1.4
	m.gravity = Vector3.ZERO
	m.scale_curve = _fade_curve()
	_shared[key] = m
	return m


## Shows every effect once, below the arena floor where nobody sees it. The graphics
## card prepares an effect the first time it is drawn, and that is better done
## while the game starts than in the middle of a fight.
static func warm_up(parent: Node) -> void:
	var pos := Vector3(0, -3.0, 0)
	hit_burst(parent, pos, Color.WHITE, true)
	hit_burst(parent, pos, Color.WHITE)
	UltimateScene.warm_up(parent, pos)
	var motes := aura(Color.WHITE)
	parent.add_child(motes)
	motes.position = pos
	_free_later(motes, 1.0)
	# The letters of each size are made the first time too. Pop-ups show over
	# everything, even the floor, so these are fully see-through.
	for size in [70, 76, 120, 130, 230]:
		var l := _pop_up("0123456789+.!KM", Color.TRANSPARENT, size)
		l.outline_modulate = Color.TRANSPARENT
		parent.add_child(l)
		l.position = pos
		_free_later(l, 1.0)


static func _free_later(node: Node, seconds: float) -> void:
	node.get_tree().create_timer(seconds).timeout.connect(node.queue_free)
