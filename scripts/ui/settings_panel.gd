class_name SettingsPanel
extends Modal
## Graphics quality, volume, fullscreen, auto-ultimate, codes, wipe save.

const QUALITY_NAMES := ["Low", "Medium", "High", "Ultra"]

var _quality_row: HBoxContainer
var _volume: HSlider
var _fullscreen: CheckButton
var _auto_ult: CheckButton
var _code: LineEdit
var _code_result: Label
var _wipe: Button
var _wipe_armed := false


func _build() -> void:
	title = "Settings"
	_title_label.text = title
	body.custom_minimum_size = Vector2(640, 0)

	body.add_child(UIKit.label("Graphics quality", 24, Color(1, 1, 1, 0.8), 4))
	_quality_row = HBoxContainer.new()
	_quality_row.add_theme_constant_override("separation", 10)
	body.add_child(_quality_row)

	body.add_child(UIKit.label("Volume", 24, Color(1, 1, 1, 0.8), 4))
	_volume = HSlider.new()
	_volume.min_value = 0.0
	_volume.max_value = 1.0
	_volume.step = 0.05
	_volume.custom_minimum_size = Vector2(560, 32)
	_volume.value_changed.connect(func(v): Game.set_setting("volume", v))
	body.add_child(_volume)

	_fullscreen = CheckButton.new()
	_fullscreen.text = "Fullscreen (F11)"
	_fullscreen.add_theme_font_size_override("font_size", 24)
	_fullscreen.toggled.connect(func(on): Game.set_setting("fullscreen", on))
	body.add_child(_fullscreen)

	_auto_ult = CheckButton.new()
	_auto_ult.text = "Auto ultimates (fire as soon as charged)"
	_auto_ult.add_theme_font_size_override("font_size", 24)
	_auto_ult.toggled.connect(func(on): Game.set_setting("auto_ult", on))
	body.add_child(_auto_ult)

	_build_codes()

	_wipe = UIKit.button("Wipe save", Color(0.6, 0.2, 0.25), 22)
	_wipe.pressed.connect(_on_wipe)
	body.add_child(_wipe)


func _build_codes() -> void:
	body.add_child(UIKit.label("Codes", 24, Color(1, 1, 1, 0.8), 4))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	_code = LineEdit.new()
	_code.placeholder_text = "Type a code"
	_code.max_length = 40
	_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code.add_theme_font_size_override("font_size", 24)
	_code.text_submitted.connect(func(_text): _on_redeem())
	row.add_child(_code)
	var redeem := UIKit.button("Redeem", Color(0.2, 0.6, 0.4), 22)
	redeem.pressed.connect(_on_redeem)
	row.add_child(redeem)
	_code_result = UIKit.label("", 20, Color.WHITE, 4)
	body.add_child(_code_result)


func _on_redeem() -> void:
	var result := Rewards.redeem(_code.text)
	_code_result.text = result["text"]
	_code_result.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6) if result["ok"] else Color(1.0, 0.6, 0.55))
	if result["ok"]:
		_code.clear()
		Sfx.play("coin")


func refresh() -> void:
	_code_result.text = ""
	clear(_quality_row)
	var q := int(Game.settings.get("quality", 2))
	for i in QUALITY_NAMES.size():
		var b := UIKit.button(QUALITY_NAMES[i], UIKit.ACCENT if i == q else Color(0.35, 0.35, 0.45), 22)
		b.pressed.connect(func():
			Game.set_setting("quality", i)
			refresh())
		_quality_row.add_child(b)
	_volume.set_value_no_signal(float(Game.settings.get("volume", 0.8)))
	_fullscreen.set_pressed_no_signal(bool(Game.settings.get("fullscreen", false)))
	_auto_ult.set_pressed_no_signal(bool(Game.settings.get("auto_ult", false)))
	_wipe_armed = false
	_wipe.text = "Wipe save"


func _on_wipe() -> void:
	if not _wipe_armed:
		_wipe_armed = true
		_wipe.text = "Click again to wipe everything"
		return
	Game.reset_save()
	close_panel()
