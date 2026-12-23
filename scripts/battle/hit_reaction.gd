class_name HitReaction
## How a body reacts to a blow: it flinches, staggers, flies through the air or falls to
## its knees. It works for real models and placeholder bodies, because it only moves the
## body as a whole (Fighter._visual). Bosses are heavy, so they move less.
##   HitReaction.play(fighter, HitReaction.LAUNCH, attacker.position)

enum { FLINCH, STAGGER, LAUNCH, KNEEL }

## How much a boss moves compared to everyone else.
const BOSS_SHARE := 0.4


## from: where the blow came from. The body is pushed away from there.
static func play(f: Fighter, kind: int, from: Vector3) -> void:
	var body := f._visual
	if body == null or not f.is_inside_tree():
		return
	stop(f)
	var share := BOSS_SHARE if f.is_enemy and f.slot < 0 else 1.0
	var away := f.global_position - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.RIGHT
	# From the battlefield to the body's own directions.
	away = f._body.global_transform.basis.orthonormalized().inverse() * away
	var t := f.create_tween()
	f.react_tween = t
	f.react_kind = kind
	match kind:
		FLINCH: _flinch(t, body, away, share)
		STAGGER: _stagger(t, body, away, share)
		LAUNCH: _launch(t, body, away, share)
		KNEEL: _kneel(t, body, share)


## Is this fighter still reacting? kind: only count this one.
static func is_playing(f: Fighter, kind := -1) -> bool:
	return f.react_tween != null and f.react_tween.is_running() and (kind < 0 or f.react_kind == kind)


## Ends a reaction early without a visible jump, because the fighter is about to act.
static func settle(f: Fighter) -> void:
	if not is_playing(f):
		return
	f.react_tween.kill()
	f.react_tween = f.create_tween()
	f.react_kind = FLINCH
	_return(f.react_tween, f._visual, 0.06)


## Puts the body back where it belongs.
static func stop(f: Fighter) -> void:
	if f.react_tween:
		f.react_tween.kill()
		f.react_tween = null
	if f._visual:
		f._visual.position = Vector3.ZERO
		f._visual.rotation = Vector3.ZERO


## The tilt that makes a body lean toward `away`, in degrees.
static func _lean(away: Vector3, degrees: float) -> Vector3:
	return Vector3(away.z, 0, -away.x) * deg_to_rad(degrees)


static func _flinch(t: Tween, body: Node3D, away: Vector3, share: float) -> void:
	t.tween_property(body, "rotation", _lean(away, 14.0 * share), 0.05).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(body, "position", away * 0.14 * share, 0.05).set_ease(Tween.EASE_OUT)
	_return(t, body, 0.2)


static func _stagger(t: Tween, body: Node3D, away: Vector3, share: float) -> void:
	t.tween_property(body, "rotation", _lean(away, 30.0 * share), 0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(body, "position", away * 0.6 * share, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(body, "rotation", _lean(away, -9.0 * share), 0.2).set_trans(Tween.TRANS_SINE)
	t.tween_interval(0.08)
	_return(t, body, 0.3)


## Up in a spin, down on the back, one bounce, and back on the feet.
static func _launch(t: Tween, body: Node3D, away: Vector3, share: float) -> void:
	var lying := _lean(away, 88.0 if share == 1.0 else 24.0)
	var height := 1.9 * share
	var far := away * 1.1 * share
	t.tween_property(body, "position", far * 0.6 + Vector3.UP * height, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(body, "rotation", lying * 0.7, 0.24).set_ease(Tween.EASE_OUT)
	t.tween_property(body, "position", far + Vector3.UP * 0.15 * share, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(body, "rotation", lying, 0.24)
	t.tween_property(body, "position:y", 0.42 * share, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(body, "position:y", 0.15 * share, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_interval(0.35)
	_return(t, body, 0.35)


## Pressed down by something huge. Everybody faces -Z, so forward is known.
static func _kneel(t: Tween, body: Node3D, share: float) -> void:
	t.tween_property(body, "rotation", Vector3(deg_to_rad(-34.0 * share), 0, 0), 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(body, "position", Vector3(0, -0.4 * share, 0), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.7)
	_return(t, body, 0.4)


static func _return(t: Tween, body: Node3D, seconds: float) -> void:
	t.tween_property(body, "rotation", Vector3.ZERO, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(body, "position", Vector3.ZERO, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
