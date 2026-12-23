class_name SummonScreen
extends Control
## Summon reveal: a glowing orb that "upgrades" through the rarity colours up to
## the best result, then bursts into the result card (or a grid for x10).
## Skipping is always free. Runs in real time, so it also plays while the fight is paused.

var _hud
var _skip := false
var _playing := false
var _rainbow_styles: Array[StyleBoxFlat] = []
var _time := 0.0

var _bg: ColorRect
var _orb: Panel
var _orb_style: StyleBoxFlat
var _status: Label
var _card_holder: CenterContainer
var _grid: GridContainer
var _skip_btn: Button
var _continue_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_bg = ColorRect.new()
	_bg.color = Color(0.02, 0.01, 0.05, 0.9)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	_orb = Panel.new()
	_orb.custom_minimum_size = Vector2(220, 220)
	_orb.pivot_offset = Vector2(110, 110)
	_orb_style = StyleBoxFlat.new()
	_orb_style.set_corner_radius_all(110)
	_orb_style.shadow_size = 90
	_orb.add_theme_stylebox_override("panel", _orb_style)
	add_child(_orb)
	UIKit.place(_orb, 0.5, 0.45)

	_status = UIKit.label("", 34, Color(1, 1, 1, 0.85), 8)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_status)
	UIKit.place(_status, 0.5, 0.72)

	_card_holder = CenterContainer.new()
	_card_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card_holder)

	_skip_btn = UIKit.button("Skip", Color(0.4, 0.4, 0.5), 24)
	_skip_btn.pressed.connect(func(): _skip = true)
	add_child(_skip_btn)
	UIKit.place(_skip_btn, 1, 0, -30, 30)

	_continue_btn = UIKit.button("Continue", Color(0.95, 0.6, 0.2), 30)
	_continue_btn.pressed.connect(_close)
	add_child(_continue_btn)
	UIKit.place(_continue_btn, 0.5, 1, 0, -60)


func _process(_delta: float) -> void:
	_time = Time.get_ticks_msec() / 1000.0
	if not visible:
		return
	# Gentle pulse on the orb, rainbow borders for Secret results.
	if _orb.visible:
		var pulse := 1.0 + sin(_time * 6.0) * 0.04
		_orb.scale = Vector2(pulse, pulse) * _orb.get_meta("base_scale", 1.0)
	var rainbow := Color.from_hsv(fmod(_time * 0.5, 1.0), 0.7, 1.0)
	for s in _rainbow_styles:
		s.border_color = rainbow
		s.shadow_color = Color(rainbow, 0.6)


## headline: optional title instead of "Summoning..." (e.g. "SECRET UNLOCKED").
func play(results: Array, hud, headline := "") -> void:
	if _playing:
		return
	_hud = hud
	_playing = true
	_skip = Options.on("quick_summons")
	_rainbow_styles.clear()
	for c in _card_holder.get_children():
		c.queue_free()
	show()
	_continue_btn.hide()
	_skip_btn.show()
	_orb.show()

	var best := 0
	for r in results:
		best = maxi(best, r["data"].rarity)

	# 1. Orb forms in the lowest colour.
	_status.text = headline if headline != "" else "Summoning..."
	_status.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	Sfx.play("summon_start")
	_set_orb(Rarity.color_of(Rarity.RARE))
	_orb.set_meta("base_scale", 0.0)
	var t := create_tween().set_ignore_time_scale(true)
	t.tween_method(func(v): _orb.set_meta("base_scale", v), 0.0, 1.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _wait(0.8)

	# 2. Upgrade through each tier up to the best pull. Higher tiers build longer.
	for tier in range(1, best + 1):
		if _skip:
			break
		await _wait(0.35 + 0.15 * tier)
		_set_orb(Rarity.color_of(tier))
		_orb.set_meta("base_scale", 1.0 + 0.15 * tier)
		_status.text = Rarity.name_of(tier).to_upper() + "!"
		Sfx.play("tier_up", 0.0, 1.0 + 0.12 * tier, 0.0)
		_status.add_theme_color_override("font_color", Rarity.color_of(tier))
		if _hud:
			_hud.flash(Rarity.color_of(tier), 0.35 + 0.1 * tier, 0.3)
			_hud.shake(0.2 + 0.15 * tier)
	await _wait(0.5 if best >= Rarity.LEGENDARY else 0.25)

	# 3. Burst into the results.
	_orb.hide()
	_status.text = headline
	Sfx.play("reveal_big" if best >= Rarity.LEGENDARY else "reveal")
	if _hud:
		_hud.flash(Rarity.color_of(best).lightened(0.5), 0.9, 0.5)
	if results.size() == 1:
		_card_holder.add_child(_big_card(results[0]))
	else:
		_grid = GridContainer.new()
		var many := results.size() > 10
		_grid.columns = 10 if many else 5
		_grid.add_theme_constant_override("h_separation", 8 if many else 16)
		_grid.add_theme_constant_override("v_separation", 8 if many else 16)
		_card_holder.add_child(_grid)
		for r in results:
			var card := _mini_card(r, many)
			card.modulate.a = 0.0
			_grid.add_child(card)
		for card in _grid.get_children():
			var ct := create_tween().set_ignore_time_scale(true)
			ct.tween_property(card, "modulate:a", 1.0, 0.15)
			if not _skip:
				await _wait(0.03 if many else 0.08)
	_skip_btn.hide()
	_continue_btn.show()


func _close() -> void:
	_playing = false
	hide()


func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end and not _skip:
		await get_tree().process_frame


func _set_orb(color: Color) -> void:
	_orb_style.bg_color = color.lightened(0.35)
	_orb_style.shadow_color = Color(color, 0.85)


func _card_style(rarity: int) -> StyleBoxFlat:
	var color := Rarity.color_of(rarity)
	var s := UIKit.style(Color(0.08, 0.05, 0.14, 0.97), color, 18, 4, 28)
	s.shadow_color = Color(color, 0.55)
	s.shadow_size = 30 if rarity >= Rarity.LEGENDARY else 12
	if rarity == Rarity.SECRET:
		_rainbow_styles.append(s)
	return s


func _big_card(r: Dictionary) -> Control:
	var data: FighterData = r["data"]
	var color := Rarity.color_of(data.rarity)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _card_style(data.rarity))
	p.custom_minimum_size = Vector2(560, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	p.add_child(box)
	var rarity_label := UIKit.label(Rarity.name_of(data.rarity).to_upper(), 30, color, 8)
	box.add_child(rarity_label)
	box.add_child(UIKit.label(data.display_name, 56, Color.WHITE, 10))
	box.add_child(UIKit.label(data.title, 26, Color(1, 1, 1, 0.7), 4))
	if r.has("entry"):
		var s := Game.combat_stats(r["entry"], false)
		var role: String = ["Melee", "Ranged", "Healer"][data.role]
		box.add_child(UIKit.label("%s    HP %d    ATK %d" % [role, int(s["hp"]), int(s["atk"])], 26))
		box.add_child(UIKit.label("Ability: %s" % data.ability_name, 24, data.accent_color.lightened(0.3), 4))
	box.add_child(_extra_label(r, 28))
	if r["new"]:
		box.add_child(UIKit.label("NEW!", 30, UIKit.GOLD, 8))
	return p


## small: for x50.
func _mini_card(r: Dictionary, small: bool) -> Control:
	var data: FighterData = r["data"]
	var color := Rarity.color_of(data.rarity)
	var p := PanelContainer.new()
	var st := _card_style(data.rarity)
	st.set_content_margin_all(8 if small else 14)
	p.add_theme_stylebox_override("panel", st)
	p.custom_minimum_size = Vector2(172, 104) if small else Vector2(230, 130)
	var box := VBoxContainer.new()
	p.add_child(box)
	box.add_child(UIKit.label(Rarity.name_of(data.rarity), 14 if small else 20, color, 4))
	box.add_child(UIKit.label(data.display_name, 18 if small else 28, Color.WHITE, 6))
	box.add_child(_extra_label(r, 11 if small else 18))
	if r["new"]:
		box.add_child(UIKit.label("NEW!", 14 if small else 20, UIKit.GOLD, 4))
	return p


## "+1 Mythic Token" / "Auto-sold" note for pulls that didn't join the roster.
func _extra_label(r: Dictionary, size: int) -> Label:
	if r.get("token", false):
		var secret: bool = r["data"].rarity == Rarity.SECRET
		return UIKit.label("Maxed: +1 %s Token" % ("Secret" if secret else "Mythic"), size, Rarity.color_of(r["data"].rarity).lightened(0.2), 4)
	if r.has("sold"):
		return UIKit.label("Auto-sold +%s gold" % UIKit.fmt(int(r["sold"])), size, Color(1, 1, 1, 0.55), 4)
	var l := Label.new()
	l.visible = false
	return l
