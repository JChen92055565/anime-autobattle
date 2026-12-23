class_name PoseSolver
extends RefCounted
## Turns simple pose descriptions into animations for human-shaped heroes. You say where
## the hands and feet go and where the weapon points; this works out the elbows, knees and
## every joint. Used by tools/build_secret_moves.gd.
##
## Space: metres on a body whose hips are 1 m up. +X = the hero's left, +Y = up, +Z = forward.
## A pose is a Dictionary; anything left out stays as it was in the pose before:
##   t: seconds.
##   hips: offset from standing straight.  turn: hips yaw, pitch, roll in degrees (yaw + = to the left).
##   chest: extra yaw, pitch, roll of the upper body (pitch + = lean forward).  head: the same for the head.
##   rh, lh: wrist positions (they move along with the hips).  rw, lw: where the weapon in that hand points.
##   grip: > 0 puts the left hand on the weapon, that far below the right hand (negative = above it).
##   rf, lf: ankle positions on the floor.  ry, ly: foot yaw.  rp, lp: foot pitch (+ = on the toes).
##   re, le: which way the elbow points.

const FPS := 30.0
## The middle of the fist, like HeroModel.PALM.
const PALM := Vector3(0, 0.075, 0.025)
const SPINE := ["Spine", "Chest", "UpperChest"]
const FINGERS := ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal", "IndexProximal", "IndexIntermediate", "IndexDistal",
	"MiddleProximal", "MiddleIntermediate", "MiddleDistal", "RingProximal", "RingIntermediate", "RingDistal",
	"LittleProximal", "LittleIntermediate", "LittleDistal"]
const FIRST := {
	"hips": Vector3.ZERO, "turn": Vector3.ZERO, "chest": Vector3.ZERO, "head": Vector3.ZERO,
	"rh": Vector3(-0.25, 0.95, 0.05), "lh": Vector3(0.25, 0.95, 0.05), "rw": Vector3(0, 0, 1), "lw": Vector3(0, 0, 1),
	"grip": 0.0, "rf": Vector3(-0.11, 0.09, 0), "lf": Vector3(0.11, 0.09, 0), "ry": -8.0, "ly": 8.0, "rp": 0.0, "lp": 0.0,
	"re": Vector3(-0.6, -0.6, -0.6), "le": Vector3(0.6, -0.6, -0.6),
}

var _skeleton: Skeleton3D
var _rest := {}     # bone name -> Transform3D in the T-pose
var _fingers: AnimationLibrary
var _global := {}   # bone name -> Transform3D in the pose being solved


func _init(skeleton: Skeleton3D, finger_poses: AnimationLibrary) -> void:
	_skeleton = skeleton
	_fingers = finger_poses
	for i in skeleton.get_bone_count():
		_rest[skeleton.get_bone_name(i)] = skeleton.get_bone_global_rest(i)


## keys: the poses in order of time. fists: which hands are closed ("rl", "r", "l", "").
func animate(keys: Array, loop := false, fists := "r") -> Animation:
	var full: Array = []
	var now: Dictionary = FIRST.duplicate()
	for k in keys:
		now = now.duplicate()
		now.merge(k, true)
		full.append(now)
	var anim := Animation.new()
	anim.length = full[-1]["t"]
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	anim.step = 1.0 / FPS
	var tracks := {}
	var frames := roundi(anim.length * FPS)
	for f in frames + 1:
		var t := minf(f / FPS, anim.length)
		_solve(_sample(full, t, loop))
		_write(anim, tracks, t)
	_write_fingers(anim, "Right", fists.contains("r"))
	_write_fingers(anim, "Left", fists.contains("l"))
	return anim


# --- Between the poses ----------------------------------------------------------------

## Smooth values between the poses, without swinging past them.
func _sample(keys: Array, t: float, loop: bool) -> Dictionary:
	var i := 0
	while i < keys.size() - 2 and t > keys[i + 1]["t"]:
		i += 1
	var a: Dictionary = keys[i]
	var b: Dictionary = keys[mini(i + 1, keys.size() - 1)]
	var span: float = maxf(b["t"] - a["t"], 0.0001)
	var s := clampf((t - a["t"]) / span, 0.0, 1.0)
	var out := {}
	for field in FIRST:
		var before = _slope(keys, i, field, loop)
		var after = _slope(keys, mini(i + 1, keys.size() - 1), field, loop)
		var h1 := 2 * s * s * s - 3 * s * s + 1
		var h2 := s * s * s - 2 * s * s + s
		var h3 := -2 * s * s * s + 3 * s * s
		var h4 := s * s * s - s * s
		out[field] = a[field] * h1 + before * span * h2 + b[field] * h3 + after * span * h4
	return out


## How fast a value moves at pose i. Zero where it turns around.
func _slope(keys: Array, i: int, field: String, loop: bool):
	var last := keys.size() - 1
	var zero = keys[i][field] * 0.0
	var before: int = i - 1
	var after: int = i + 1
	if i == 0 or i == last:
		if not loop:
			return zero
		before = last - 1
		after = 1
	var d0: float = keys[i]["t"] - keys[before]["t"] if i > 0 else keys[last]["t"] - keys[last - 1]["t"]
	var d1: float = keys[after]["t"] - keys[i]["t"] if i < last else keys[1]["t"] - keys[0]["t"]
	var v0 = (keys[i][field] - keys[before][field]) / maxf(d0, 0.0001)
	var v1 = (keys[after][field] - keys[i][field]) / maxf(d1, 0.0001)
	if field == "grip" or v0 is float:
		return _tame(v0, v1)
	return Vector3(_tame(v0.x, v1.x), _tame(v0.y, v1.y), _tame(v0.z, v1.z))


static func _tame(a: float, b: float) -> float:
	return 0.0 if a * b <= 0.0 else 2.0 * a * b / (a + b)


# --- One pose ---------------------------------------------------------------------------

func _solve(p: Dictionary) -> void:
	_global.clear()
	var scale: float = _rest["Hips"].origin.y
	var hips: Vector3 = _rest["Hips"].origin + p["hips"] * scale
	var turned := _euler(p["turn"])
	_put("Hips", hips, turned)
	var body := turned
	var third := _euler(p["chest"] / 3.0)
	for bone in SPINE:
		body = body * third
		_child(bone, body)
	_child("Neck", body * _euler(p["head"] * 0.4))
	_child("Head", body * _euler(p["head"]))
	_child("LeftShoulder", body)
	_child("RightShoulder", body)
	var carry: Vector3 = Vector3(0, _rest["Hips"].origin.y - scale, 0) + p["hips"] * scale
	_arm("Right", p["rh"] * scale + carry, p["rw"], p["re"], -1.0)
	var left: Vector3 = p["lh"] * scale + carry
	var left_way: Vector3 = p["lw"]
	var hold := clampf(absf(p["grip"]) * 12.0, 0.0, 1.0)
	if hold > 0.0:  # onto the handle of the weapon in the right hand
		var hand: Transform3D = _global["RightHand"]
		var way: Vector3 = (p["rw"] as Vector3).normalized()
		var spot := hand * PALM - way * float(p["grip"])
		var from: Vector3 = _global["LeftShoulder"].origin
		spot -= (spot - from).normalized() * PALM.y
		left = left.lerp(spot, hold)
		left_way = left_way.lerp(way, hold)
	_arm("Left", left, left_way, p["le"], 1.0)
	_leg("Right", p["rf"] * scale, p["ry"], p["rp"])
	_leg("Left", p["lf"] * scale, p["ly"], p["lp"])


func _euler(d: Vector3) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(d.y), deg_to_rad(d.x), deg_to_rad(d.z)), EULER_ORDER_YXZ)


func _put(bone: String, at: Vector3, turned: Basis) -> void:
	_global[bone] = Transform3D(turned * _rest[bone].basis, at)


## Puts a bone at the end of its parent, turned by `turned` from the T-pose.
func _child(bone: String, turned: Basis) -> void:
	var parent := _parent(bone)
	var local: Transform3D = (_rest[parent] as Transform3D).affine_inverse() * _rest[bone]
	_put(bone, (_global[parent] as Transform3D) * local.origin, turned)


func _parent(bone: String) -> String:
	return _skeleton.get_bone_name(_skeleton.get_bone_parent(_skeleton.find_bone(bone)))


## The turn that takes direction a0 with hinge h0 to direction a with hinge h.
static func _between(a0: Vector3, h0: Vector3, a: Vector3, h: Vector3) -> Basis:
	return Basis(a, h, a.cross(h)) * Basis(a0, h0, a0.cross(h0)).inverse()


## Two bones that reach for a point, bending toward `pole`. Returns both directions and the hinge.
func _reach(from: Vector3, to: Vector3, l1: float, l2: float, pole: Vector3) -> Array:
	var line := to - from
	var d := clampf(line.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.998)
	line = line.normalized()
	var side := (pole - line * pole.dot(line)).normalized()
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var joint := from + line * along + side * sqrt(maxf(l1 * l1 - along * along, 0.0))
	var first := (joint - from).normalized()
	var second := (from + line * d - joint).normalized()
	return [first, second, first.cross(second).normalized()]


func _arm(side: String, wrist: Vector3, weapon: Vector3, pole: Vector3, sign_x: float) -> void:
	var up := side + "UpperArm"
	var low := side + "LowerArm"
	var hand := side + "Hand"
	var rest_dir: Vector3 = (_rest[hand].origin - _rest[up].origin).normalized()
	var rest_hinge := rest_dir.cross(Vector3.BACK).normalized()  # BACK is +Z: forward here
	var l1: float = _rest[low].origin.distance_to(_rest[up].origin)
	var l2: float = _rest[hand].origin.distance_to(_rest[low].origin)
	var shoulder := side + "Shoulder"
	var from: Vector3 = (_global[shoulder] as Transform3D) * ((_rest[shoulder] as Transform3D).affine_inverse() * _rest[up]).origin
	var r := _reach(from, wrist, l1, l2, pole)
	_child(up, _between(rest_dir, rest_hinge, r[0], r[2]))
	var forearm := _between(rest_dir, rest_hinge, r[1], r[2])
	# The hand: its thumb side points along the weapon, the fingers follow the forearm.
	var thumb := weapon.normalized() * -sign_x
	var fingers: Vector3 = r[1] - thumb * thumb.dot(r[1])
	if fingers.length() < 0.15:
		fingers = forearm * rest_hinge - thumb * thumb.dot(forearm * rest_hinge)
	fingers = fingers.normalized()
	var grip := Basis(thumb, fingers, thumb.cross(fingers))
	# Half of the wrist's twist happens in the forearm, like in a real arm.
	var held: Basis = grip * _rest[hand].basis.inverse()
	var twist := (forearm.inverse() * held).get_rotation_quaternion()
	var amount := 2.0 * atan2(Vector3(twist.x, twist.y, twist.z).dot(rest_dir), twist.w)
	_child(low, forearm * Basis(rest_dir, wrapf(amount, -PI, PI) * 0.5))
	_child(hand, held)


func _leg(side: String, ankle: Vector3, yaw: float, pitch: float) -> void:
	var up := side + "UpperLeg"
	var low := side + "LowerLeg"
	var foot := side + "Foot"
	var toes := side + "Toes"
	var l1: float = _rest[low].origin.distance_to(_rest[up].origin)
	var l2: float = _rest[foot].origin.distance_to(_rest[low].origin)
	var hips: Transform3D = _global["Hips"]
	var from: Vector3 = hips * ((_rest["Hips"] as Transform3D).affine_inverse() * _rest[up]).origin
	var way := Basis(Vector3.UP, deg_to_rad(yaw))
	var r := _reach(from, ankle, l1, l2, way * Vector3(0, 0.15, 1))
	_child(up, _between(Vector3.DOWN, Vector3.RIGHT, r[0], r[2]))
	_child(low, _between(Vector3.DOWN, Vector3.RIGHT, r[1], r[2]))
	_child(foot, way * Basis(Vector3.RIGHT, deg_to_rad(pitch)))
	_child(toes, way * Basis(Vector3.RIGHT, deg_to_rad(pitch * 0.3)))


# --- Saving -------------------------------------------------------------------------------

func _write(anim: Animation, tracks: Dictionary, t: float) -> void:
	for bone in _global:
		if not tracks.has(bone):
			tracks[bone] = anim.add_track(Animation.TYPE_ROTATION_3D)
			anim.track_set_path(tracks[bone], "%%GeneralSkeleton:%s" % bone)
			if bone == "Hips":
				tracks["move"] = anim.add_track(Animation.TYPE_POSITION_3D)
				anim.track_set_path(tracks["move"], "%GeneralSkeleton:Hips")
		var parent := Transform3D.IDENTITY
		if bone != "Hips":
			parent = _global[_parent(bone)]
		var local: Transform3D = parent.affine_inverse() * _global[bone]
		var q := local.basis.get_rotation_quaternion()
		var count := anim.track_get_key_count(tracks[bone])
		if count > 0 and q.dot(anim.track_get_key_value(tracks[bone], count - 1)) < 0.0:
			q = -q
		anim.rotation_track_insert_key(tracks[bone], t, _rounded(q))
	anim.position_track_insert_key(tracks["move"], t, (_global["Hips"].origin / _skeleton.motion_scale).snapped(Vector3.ONE * 0.0001))


static func _rounded(q: Quaternion) -> Quaternion:
	return Quaternion(snappedf(q.x, 0.0001), snappedf(q.y, 0.0001), snappedf(q.z, 0.0001), snappedf(q.w, 0.0001)).normalized()


## The free library has good hands: closed around a sword, or relaxed.
func _write_fingers(anim: Animation, side: String, fist: bool) -> void:
	var source := _fingers.get_animation("Sword_Idle")
	for finger in FINGERS:
		var from := ("Right" if fist else "Left") + str(finger)
		var track := source.find_track("%%GeneralSkeleton:%s" % from, Animation.TYPE_ROTATION_3D)
		var q: Quaternion = source.track_get_key_value(track, 0)
		if (side == "Right") != fist:  # taken from the other hand: mirror it
			q = Quaternion(q.x, -q.y, -q.z, q.w)
		var to := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(to, "%%GeneralSkeleton:%s%s" % [side, finger])
		anim.rotation_track_insert_key(to, 0.0, _rounded(q))
