extends UltimateScene
## Gravemaw. He roars, the ground under the enemies turns into a giant mouth, and they
## slide toward its throat. Then he bites, and so does the ground.

const MAW := preload("res://shaders/maw.gdshader")
const TEETH := 16

var _throat: MeshInstance3D
var _teeth: Array[Node3D] = []
var _size := 3.0   # radius of the mouth
var _inside := 0.0 # how far the enemies have slid in, 0 to 1
var _sinking := false


func _script() -> void:
	length = 4.5
	var c := foe_center()
	for foe in foes():
		_size = maxf(_size, foe.home_position.distance_to(c) + 1.3)
	at(0.0, _crouch)
	at(0.68, _roar)
	at(1.0, _ring)
	at(1.3, _ring)
	at(1.6, _open_mouth.bind(c))
	at(2.62, _bite)
	at(2.86, _snap_shut.bind(c))
	at(3.2, _spit_out.bind(c))
	at(4.0, func(): dim(0.0, 0.4))


func _process(delta: float) -> void:
	if _sinking:
		_pull_in(delta)
	super(delta)


func _crouch() -> void:
	look_at_hero()
	Sfx.play("ult_charge", 0.0, 0.7)
	dim(0.85, 0.5)
	hero.scene_move("Crush_Roar", 0.0, 2.4)
	var s := hero.body_scale
	cut(MARK + Vector3(5.0, 0.4, 3.6), MARK + Vector3(0, 1.12 * s, 0), 42.0)
	glide(MARK + Vector3(4.5, 0.3, 3.3), MARK + Vector3(0, 1.12 * s, 0), 42.0, 0.7)
	light(MARK + Vector3(1.6, 0.3, 0.6), accent, 2.2, 6.0)
	light(MARK + Vector3(-1.6, 3.0, -1.4), accent, 3.0, 6.0)


func _roar() -> void:
	Sfx.play("maw_roar", 3.0)
	var s := hero.body_scale
	var face := MARK + Vector3(0.1, 1.5 * s, 0)
	cut(face + Vector3(3.1, 1.3, 2.2), face, 42.0)
	glide(face + Vector3(2.6, 1.15, 1.85), face, 38.0, 0.9)
	_ring()


## Rings of sound around the mouth.
func _ring() -> void:
	shake()
	var pos := MARK + Vector3(0.3, 1.6 * hero.body_scale, 0.2)
	var ring := show_mesh(MeshKit.torus(0.42, 0.46, 48, 8), VFX.glow(accent, 3.0, 0.8), pos)
	ring.look_at_from_position(pos, cam_position, Vector3.UP)
	ring.rotate_object_local(Vector3.RIGHT, PI / 2.0)
	ring.scale = Vector3.ONE * 0.5
	ring.create_tween().tween_property(ring, "scale", Vector3.ONE * 9.0, 0.5).set_ease(Tween.EASE_OUT)
	fade(ring, "alpha", 0.0, 0.5, true)


func _open_mouth(c: Vector3) -> void:
	look_at_foes()
	Sfx.play("maw_open", 2.0)
	cut(Vector3(c.x - 1.6, 3.9, 7.4), Vector3(c.x, 0.7, 0), 44.0)
	glide(Vector3(c.x - 0.6, 3.3, 6.6), Vector3(c.x, 0.6, 0), 42.0, 1.0)
	_throat = show_mesh(MeshKit.quad(2.0), picture(MAW, accent, 2.6), c + Vector3(0, 0.05, 0), Vector3(-90, 0, 0))
	_throat.scale = Vector3.ONE * 0.1
	_throat.create_tween().tween_property(_throat, "scale", Vector3.ONE * _size, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	light(c + Vector3(0, 0.6, 0), accent, 6.0, _size * 2.0)
	_grow_teeth(c)
	shake()
	_sinking = true
	for f in foes():
		_moved.append(f)
		HitReaction.play(f, HitReaction.STAGGER, hero.position)
	for i in 5:
		shards(c + Vector3(0, 0.2, 0), accent, 12, _size * 1.7, 0.5 + 0.14 * i, true)


## Teeth of bone all around, leaning outward while the mouth is open.
func _grow_teeth(c: Vector3) -> void:
	var bone := VFX.shared_toon(Color(0.93, 0.87, 0.78), 0.25, true, 0.02)
	for i in TEETH:
		var holder := Node3D.new()
		add_child(holder)
		var angle := TAU * i / TEETH
		holder.position = c + Vector3(cos(angle), 0, sin(angle)) * _size * 0.98 + Vector3(0, -0.1, 0)
		holder.rotation.y = -angle  # the holder's X points away from the throat
		var tall := 1.35 if i % 2 == 0 else 0.85
		var tooth := show_mesh(MeshKit.cylinder(0.0, 0.27, tall, 10), bone, Vector3(0, tall * 0.5, 0), Vector3.ZERO, holder)
		tooth.scale = Vector3(0.7, 1.0, 1.0)
		holder.scale = Vector3(1, 0.01, 1)
		holder.rotation.z = deg_to_rad(-22.0)
		_teeth.append(holder)
		var t := holder.create_tween()
		t.tween_interval(0.12 + 0.012 * i)
		t.tween_property(holder, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The enemies slide round and round toward the middle, and down.
func _pull_in(delta: float) -> void:
	_inside = minf(_inside + delta / 1.25, 1.0)
	var c := _throat.position
	for f in foes():
		if not f in _moved:
			continue
		var out := f.home_position - Vector3(c.x, 0, c.z)
		var pull := _inside * _inside * (0.45 if f.slot < 0 else 0.85)
		out = out.rotated(Vector3.UP, pull * 2.2) * (1.0 - pull)
		f.position = Vector3(c.x, -1.15 * pull * f.body_scale, c.z) + out


func _bite() -> void:
	look_at_hero()
	hero.scene_move("Crush_Bite", 0.0, 1.6)
	var s := hero.body_scale
	var face := MARK + Vector3(0.1, 1.25 * s, 0)
	cut(face + Vector3(3.8, -0.2, 1.4), face, 40.0)


func _snap_shut(c: Vector3) -> void:
	look_at_foes()
	Sfx.play("maw_bite", 3.0)
	cut(Vector3(c.x - 0.4, 2.0, 7.4), Vector3(c.x, 1.0, 0), 44.0)
	for holder in _teeth:
		var t := holder.create_tween()
		t.tween_property(holder, "rotation:z", deg_to_rad(62.0), 0.07).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(holder, "scale", Vector3(1.3, _size * 0.85, 1.3), 0.07)
	flash(Color.BLACK, 0.95, 0.3)
	shake()
	for foe in foes():
		strike(foe, 0.35)


func _spit_out(c: Vector3) -> void:
	_sinking = false
	Sfx.play("ult_impact", 2.0, 0.8)
	flash(accent, 0.7, 0.35)
	burst(c + Vector3(0, 0.6, 0), accent, _size * 2.0, 0.4)
	VFX.shockwave(self, c + Vector3(0, 0.08, 0), accent, _size * 4.0)
	shards(c + Vector3(0, 0.5, 0), accent.lightened(0.3), 40, 5.0, 0.8)
	for holder in _teeth:
		var t := holder.create_tween().set_parallel(true)
		t.tween_property(holder, "position", holder.position + (holder.position - c) * 1.2 + Vector3(0, randf_range(1.5, 3.5), 0), 0.5).set_ease(Tween.EASE_OUT)
		t.tween_property(holder, "rotation:z", randf_range(-6, 6), 0.5)
		t.tween_property(holder, "scale", Vector3.ONE * 0.01, 0.5).set_ease(Tween.EASE_IN)
	fade(_throat, "amount", 0.0, 0.5)
	for f in _moved:
		if is_instance_valid(f) and f.alive:
			f.create_tween().tween_property(f, "position", f.home_position, 0.3).set_ease(Tween.EASE_OUT)
	final_blow(HitReaction.LAUNCH, c)
