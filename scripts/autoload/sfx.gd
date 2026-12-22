extends Node
## Sound effects (autoloaded as "Sfx"). Call Sfx.play("hit").
## Looks for res://art/audio/sfx/<name>.wav (or .ogg / .mp3). Missing sounds are
## silently skipped, so code can call sounds before they exist.

const SFX_DIR := "res://art/audio/sfx"
const VOICES := 12

var _cache: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _headless := DisplayServer.get_name() == "headless"


func _ready() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)


func play(sound: String, volume_db := 0.0, pitch := 1.0, pitch_jitter := 0.06) -> void:
	if _headless:
		return  # no audio output in headless runs (tests, checks)
	var stream := _stream_for(sound)
	if stream == null:
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch * randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	p.play()


func _stream_for(sound: String) -> AudioStream:
	if _cache.has(sound):
		return _cache[sound]
	var stream: AudioStream = null
	for ext in ["wav", "ogg", "mp3"]:
		var path := "%s/%s.%s" % [SFX_DIR, sound, ext]
		if ResourceLoader.exists(path):
			stream = load(path)
			break
	_cache[sound] = stream
	return stream


## Stop everything on quit so no playback is left holding a sound.
func _exit_tree() -> void:
	for p in _players:
		p.stop()
		p.stream = null
	_cache.clear()
