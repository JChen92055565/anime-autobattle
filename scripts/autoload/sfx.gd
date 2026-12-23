extends Node
## Sound effects (autoloaded as "Sfx"). Call Sfx.play("coin").
## Looks for res://art/audio/sfx/<name>.wav (or .ogg / .mp3). Missing sounds are
## silently skipped, so code can call sounds before they exist.
## Variants: if there is a <name>_1, <name>_2, ... one of them is picked at random and
## never the same one twice in a row, so a sound heard all the time doesn't get boring.

const SFX_DIR := "res://art/audio/sfx"
## How many sounds can play at once.
const VOICES := 24
## The same sound again within this many milliseconds is skipped: a blow that hits
## everybody at once would only be louder, not better.
const MIN_GAP_MS := 45
const CLICK_VOLUME := -4.0

var _cache: Dictionary = {}       # sound -> its variants (Array of AudioStream)
var _last_played: Dictionary = {} # sound -> when it last played, in milliseconds
var _last_variant: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _headless := DisplayServer.get_name() == "headless"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_add_bus("Sfx")
	_add_bus("Music")
	# Many hits at once would crackle: the limiter turns them down smoothly.
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Sfx"), AudioEffectHardLimiter.new())
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"
		add_child(p)
		_players.append(p)
	if not _headless:
		get_tree().node_added.connect(_give_button_a_click)


## Sound effects and music each get a channel, so they have their own volume.
func _add_bus(bus_name: String) -> void:
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)


func play(sound: String, volume_db := 0.0, pitch := 1.0, pitch_jitter := 0.06) -> void:
	if _headless:
		return  # no audio output in headless runs (tests, checks)
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(sound, -MIN_GAP_MS)) < MIN_GAP_MS:
		return
	var stream := _pick(sound)
	if stream == null:
		return
	_last_played[sound] = now
	var p := _free_player()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch * randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	p.play()


## A player with nothing to do. If all are busy, the one that is furthest along stops.
func _free_player() -> AudioStreamPlayer:
	var oldest := _players[0]
	for p in _players:
		if not p.playing:
			return p
		if p.get_playback_position() > oldest.get_playback_position():
			oldest = p
	return oldest


func _pick(sound: String) -> AudioStream:
	var all := variants(sound)
	if all.is_empty():
		return null
	var i := randi() % all.size()
	if all.size() > 1 and i == int(_last_variant.get(sound, -1)):
		i = (i + 1) % all.size()
	_last_variant[sound] = i
	return all[i]


## Every recording of a sound: <name> itself, or <name>_1, <name>_2, ...
func variants(sound: String) -> Array:
	if not _cache.has(sound):
		var all := []
		var single := _load(sound)
		if single:
			all.append(single)
		var n := 1
		while true:
			var next := _load("%s_%d" % [sound, n])
			if next == null:
				break
			all.append(next)
			n += 1
		_cache[sound] = all
	return _cache[sound]


func _load(file: String) -> AudioStream:
	for ext in ["wav", "ogg", "mp3"]:
		var path := "%s/%s.%s" % [SFX_DIR, file, ext]
		if ResourceLoader.exists(path):
			return load(path)
	return null


func _give_button_a_click(node: Node) -> void:
	if node is BaseButton and not node.pressed.is_connected(_click):
		node.pressed.connect(_click)


func _click() -> void:
	play("ui_click", CLICK_VOLUME)


## Stop everything on quit so no playback is left holding a sound.
func _exit_tree() -> void:
	for p in _players:
		p.stop()
		p.stream = null
	_cache.clear()
