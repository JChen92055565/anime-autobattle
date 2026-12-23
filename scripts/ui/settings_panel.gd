class_name SettingsPanel
extends Modal
## Settings in tabs. The rows come from Options.LIST; this file only draws them.
## The Game tab also has codes, reset settings and wipe save.

const OFF_COLOR := Color(0.35, 0.35, 0.45)
const PAGE_SIZE := Vector2(900, 676)

var _tab_buttons := {}
var _pages := {}
## Setting key -> function that shows its saved value.
var _sync := {}
var _code: LineEdit
var _code_result: Label
var _reset: Button
var _reset_armed := false
var _wipe: Button
var _wipe_armed := false


func _build() -> void:
	title = "Settings"
	_title_label.text = title
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	body.add_child(tab_row)
	for tab in Options.TABS:
		var b := UIKit.button(tab, OFF_COLOR, 22)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(show_tab.bind(tab))
		tab_row.add_child(b)
		_tab_buttons[tab] = b
		_build_page(tab)
	for option in Options.LIST:
		_build_row(option)
	_build_codes()
	_build_resets()
	show_tab(Options.TABS[0])
	Game.settings_changed.connect(_show_values)


func show_tab(tab: String) -> void:
	for t in Options.TABS:
		(_pages[t].get_meta("scroll") as Control).visible = t == tab
		(_tab_buttons[t] as Button).modulate = Color.WHITE if t == tab else Color(1, 1, 1, 0.55)
	_disarm()


func _build_page(tab: String) -> void:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = PAGE_SIZE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 16)
	scroll.add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	page.set_meta("scroll", scroll)
	margin.add_child(page)
	_pages[tab] = page


# --- Rows ---------------------------------------------------------------------------

## Name and hint on the left, the control on the right.
func _build_row(option: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 54)
	row.add_theme_constant_override("separation", 20)
	_pages[option["tab"]].add_child(row)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	words.add_child(UIKit.label(option["name"], 24, Color.WHITE, 4))
	if option.has("hint"):
		words.add_child(UIKit.label(option["hint"], 17, Color(1, 1, 1, 0.6), 0))
	if option.has("choices"):
		_add_choices(row, option)
	elif option.has("slider"):
		_add_slider(row, option)
	else:
		_add_switch(row, option)


func _add_choices(row: HBoxContainer, option: Dictionary) -> void:
	var key: String = option["key"]
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(box)
	for i in option["choices"].size():
		var b := UIKit.button(option["choices"][i], OFF_COLOR, 20)
		b.pressed.connect(func(): Game.set_setting(key, i))
		box.add_child(b)
	_sync[key] = func():
		for i in box.get_child_count():
			UIKit.style_button(box.get_child(i), UIKit.ACCENT if i == Options.num(key) else OFF_COLOR, 20)


func _add_slider(row: HBoxContainer, option: Dictionary) -> void:
	var key: String = option["key"]
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(380, 32)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(v): Game.set_setting(key, v))
	row.add_child(slider)
	var percent := UIKit.label("", 22, Color.WHITE, 4)
	percent.custom_minimum_size = Vector2(70, 0)
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(percent)
	_sync[key] = func():
		slider.set_value_no_signal(Options.amount(key))
		percent.text = "%d%%" % roundi(Options.amount(key) * 100.0)


func _add_switch(row: HBoxContainer, option: Dictionary) -> void:
	var key: String = option["key"]
	var b := UIKit.button("", OFF_COLOR, 20)
	b.custom_minimum_size = Vector2(96, 0)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func(): Game.set_setting(key, not Options.on(key)))
	row.add_child(b)
	_sync[key] = func():
		b.text = "On" if Options.on(key) else "Off"
		UIKit.style_button(b, UIKit.ACCENT if Options.on(key) else OFF_COLOR, 20)


# --- Codes and resets ---------------------------------------------------------------

func _build_codes() -> void:
	var page: VBoxContainer = _pages["Game"]
	page.add_child(UIKit.label("Codes", 24, Color.WHITE, 4))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)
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
	page.add_child(_code_result)


func _on_redeem() -> void:
	var result := Rewards.redeem(_code.text)
	_code_result.text = result["text"]
	_code_result.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6) if result["ok"] else Color(1.0, 0.6, 0.55))
	if result["ok"]:
		_code.clear()
		Sfx.play("coin")


func _build_resets() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_pages["Game"].add_child(row)
	_reset = UIKit.button("", Color(0.4, 0.4, 0.5), 20)
	_reset.pressed.connect(_on_reset)
	_wipe = UIKit.button("", Color(0.6, 0.2, 0.25), 20)
	_wipe.pressed.connect(_on_wipe)
	for b in [_reset, _wipe]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)


## Both buttons need a second click; this takes back the first one.
func _disarm() -> void:
	_reset_armed = false
	_reset.text = "Reset settings"
	_wipe_armed = false
	_wipe.text = "Wipe save"


func _on_reset() -> void:
	if not _reset_armed:
		_disarm()
		_reset_armed = true
		_reset.text = "Click again to reset settings"
		return
	Options.reset()
	_disarm()


func _on_wipe() -> void:
	if not _wipe_armed:
		_disarm()
		_wipe_armed = true
		_wipe.text = "Click again to wipe everything"
		return
	Game.reset_save()
	close_panel()


func refresh() -> void:
	_code_result.text = ""
	_disarm()
	_show_values()


func _show_values() -> void:
	if not visible:
		return
	for key in _sync:
		_sync[key].call()
