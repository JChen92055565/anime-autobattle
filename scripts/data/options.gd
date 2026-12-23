class_name Options
## Every player setting in one list. The Settings menu builds itself from it, and
## the values are saved in Game.settings.
##
## To add a setting: add a line to LIST, then read it where it matters with
## Options.on("key") for switches or Options.num("key") for choices.

## Settings tabs, in order.
const TABS := ["Graphics", "Battle text", "Effects", "Sound", "Game"]

## key, tab, name, default, and an optional hint (small text under the name).
## `choices` makes a row of buttons (the value is the index, from 0),
## `slider` a 0-100% slider, anything else is an on/off switch.
const LIST := [
	{"key": "quality", "tab": "Graphics", "name": "Graphics quality", "default": 2, "choices": ["Low", "Medium", "High", "Ultra"]},
	{"key": "render_scale", "tab": "Graphics", "name": "3D sharpness", "default": 2, "choices": ["50%", "75%", "100%"], "hint": "Lower runs faster. Low quality uses 75% at most."},
	{"key": "shadows", "tab": "Graphics", "name": "Shadows", "default": true, "hint": "Always off on Low quality."},
	{"key": "bloom", "tab": "Graphics", "name": "Glow", "default": true, "hint": "Always off on Low quality."},
	{"key": "fog", "tab": "Graphics", "name": "Fog and light shafts", "default": true, "hint": "High and Ultra quality only."},
	{"key": "fps_limit", "tab": "Graphics", "name": "Frame rate limit", "default": 3, "choices": ["30", "60", "120", "None"]},
	{"key": "vsync", "tab": "Graphics", "name": "VSync", "default": true, "hint": "Stops the picture from tearing."},
	{"key": "fullscreen", "tab": "Graphics", "name": "Fullscreen (F11)", "default": false},

	{"key": "damage_numbers", "tab": "Battle text", "name": "Damage numbers", "default": 2, "choices": ["Off", "Big hits", "All"], "hint": "Big hits: crits, abilities and ultimates."},
	{"key": "support_numbers", "tab": "Battle text", "name": "Healing and shield numbers", "default": true},
	{"key": "effect_words", "tab": "Battle text", "name": "Effect words", "default": true, "hint": "Pop-ups like Burn, Stun, TAUNT! and RALLY!"},
	{"key": "status_labels", "tab": "Battle text", "name": "Active effects above fighters", "default": true},
	{"key": "gold_popups", "tab": "Battle text", "name": "Gold pop-ups", "default": true},
	{"key": "text_size", "tab": "Battle text", "name": "Pop-up text size", "default": 1, "choices": ["Small", "Normal", "Large"]},
	{"key": "short_numbers", "tab": "Battle text", "name": "Shorten big numbers", "default": false, "hint": "Shows 12.3K instead of 12,300 in the fight."},
	{"key": "fighter_bars", "tab": "Battle text", "name": "Names and health bars", "default": 2, "choices": ["Off", "Bars only", "Both"]},
	{"key": "ability_names", "tab": "Battle text", "name": "Ability and ultimate names", "default": true},
	{"key": "wave_banners", "tab": "Battle text", "name": "Wave announcements", "default": true, "hint": "Bosses and defeats are always announced."},

	{"key": "effects", "tab": "Effects", "name": "Battle effects", "default": 2, "choices": ["Minimal", "Reduced", "Full"], "hint": "Sparks, shockwaves and auras."},
	{"key": "screen_shake", "tab": "Effects", "name": "Screen shake", "default": 2, "choices": ["Off", "Low", "Full"]},
	{"key": "flashes", "tab": "Effects", "name": "Flashes", "default": true, "hint": "Turn off if bright flashes bother you."},
	{"key": "camera_sway", "tab": "Effects", "name": "Camera sway", "default": true},

	{"key": "volume", "tab": "Sound", "name": "Main volume", "default": 0.8, "slider": true},
	{"key": "sfx_volume", "tab": "Sound", "name": "Sound effects", "default": 1.0, "slider": true},
	{"key": "music_volume", "tab": "Sound", "name": "Music", "default": 1.0, "slider": true},
	{"key": "mute_unfocused", "tab": "Sound", "name": "Mute in the background", "default": false, "hint": "Silent while you use another window."},

	{"key": "battle_view", "tab": "Game", "name": "Battle view", "default": 1, "choices": ["Classic", "Showcase", "Heroes first", "Low angle"], "hint": "Where everyone stands, and the camera angle."},
	{"key": "auto_ult", "tab": "Game", "name": "Auto abilities", "default": false, "hint": "Ultimates and gear abilities fire as soon as they are ready."},
	{"key": "ult_camera", "tab": "Game", "name": "Ultimate cutscenes", "default": true, "hint": "Off: ultimates play in the normal battle view, with no slow motion, zoom or big name banner."},
	{"key": "ult_scenes", "tab": "Game", "name": "Long cutscenes of Secret heroes", "default": 1, "choices": ["Never", "Sometimes", "Always"], "hint": "Sometimes: always when you fire it, now and then on Auto. Needs Ultimate cutscenes."},
	{"key": "show_stats", "tab": "Game", "name": "Battle Stats panel", "default": true},
	{"key": "quick_summons", "tab": "Game", "name": "Skip summon animations", "default": false},
	{"key": "hide_summons", "tab": "Game", "name": "Hide summon results", "default": false, "hint": "Only a short summary. Secrets are still shown."},
	{"key": "pause_in_menus", "tab": "Game", "name": "Pause while a menu is open", "default": false},
	{"key": "pause_unfocused", "tab": "Game", "name": "Pause in the background", "default": false, "hint": "Stops the fight while you use another window."},
	{"key": "save_power", "tab": "Game", "name": "Save power in the background", "default": false, "hint": "30 frames per second while you use another window."},
]


static func defaults() -> Dictionary:
	var out := {}
	for o in LIST:
		out[o["key"]] = o["default"]
	return out


## An on/off setting.
static func on(key: String) -> bool:
	return bool(Game.settings[key])


## Which choice is picked (0 = the first one).
static func num(key: String) -> int:
	return int(Game.settings[key])


## A slider, from 0 to 1.
static func amount(key: String) -> float:
	return clampf(float(Game.settings[key]), 0.0, 1.0)


## Puts every setting in LIST back to its default. Keeps battle speed and auto-sell.
static func reset() -> void:
	Game.settings.merge(defaults(), true)
	Game.settings_changed.emit()
	Game.save_soon()


## Replaces broken values from a hand-edited or newer save with the defaults.
static func repair(settings: Dictionary) -> void:
	for o in LIST:
		var value = settings.get(o["key"])
		var ok := typeof(value) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT]
		if ok and o.has("choices"):
			ok = int(value) >= 0 and int(value) < o["choices"].size()
		if not ok:
			settings[o["key"]] = o["default"]
