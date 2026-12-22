class_name HUD
extends CanvasLayer
## On-screen UI during battle: gold, wave, team strip, summon buttons,
## wave banners, ability callouts. Owns the summon screen and team panel.

var main
var battle: Battle
var summon_screen: SummonScreen
var team_panel: TeamPanel

var _root: Control
var _gold_label: Label
var _wave_label: Label
var _pity_label: Label
var _banner: Label
var _ability_label: Label
var _toast_label: Label
var _flash_rect: ColorRect
var _team_strip: HBoxContainer
var _summon1: Button
var _summon10: Button
var _banner_tween: Tween
var _ability_tween: Tween
var _toast_tween: Tween


func setup(p_main, p_battle: Battle) -> void:
	main = p_main
	battle = p_battle
	battle.wave_started.connect(_on_wave_started)
	battle.wave_cleared.connect(_on_wave_cleared)
	battle.team_wiped.connect(_on_team_wiped)
	Game.gold_changed.connect(func(_g): _refresh_top())
	Game.wave_changed.connect(func(_w): _refresh_top())
	Game.team_changed.connect(_refresh_team_strip)
	Game.roster_changed.connect(_refresh_team_strip)
	_refresh_top()
	_refresh_team_strip()
	if Game.offline_gold_earned > 0:
		_show_offline_popup()


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Top-left: gold, wave, pity.
	var info := UIKit.panel()
	var info_box := VBoxContainer.new()
	info.add_child(info_box)
	_gold_label = UIKit.label("", 40, UIKit.GOLD, 8)
	_wave_label = UIKit.label("", 26)
	_pity_label = UIKit.label("", 18, Color(1, 1, 1, 0.6), 4)
	info_box.add_child(_gold_label)
	info_box.add_child(_wave_label)
	info_box.add_child(_pity_label)
	_root.add_child(info)
	UIKit.place(info, 0, 0, 24, 24)

	# Top-centre banner.
	_banner = UIKit.label("", 64, Color.WHITE, 12)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.modulate.a = 0.0
	_root.add_child(_banner)
	UIKit.place(_banner, 0.5, 0.0, 0, 120)

	# Ability callout, left-middle.
	_ability_label = UIKit.label("", 44, Color.WHITE, 10)
	_ability_label.modulate.a = 0.0
	_root.add_child(_ability_label)
	UIKit.place(_ability_label, 0.0, 0.42, 40, 0)

	# Bottom-left: team strip.
	_team_strip = HBoxContainer.new()
	_team_strip.add_theme_constant_override("separation", 12)
	_root.add_child(_team_strip)
	UIKit.place(_team_strip, 0, 1, 24, -24)

	# Bottom-right: buttons.
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	_summon1 = UIKit.button("Summon x1   (%d)" % Game.SUMMON_COST, Color(0.95, 0.55, 0.2), 28)
	_summon10 = UIKit.button("Summon x10  (%d)" % Game.SUMMON_10_COST, Color(1.0, 0.35, 0.45), 28)
	var team_btn := UIKit.button("Team & Upgrades", UIKit.ACCENT, 28)
	_summon1.pressed.connect(_on_summon.bind(1))
	_summon10.pressed.connect(_on_summon.bind(10))
	team_btn.pressed.connect(func(): team_panel.open(0))
	buttons.add_child(_summon1)
	buttons.add_child(_summon10)
	buttons.add_child(team_btn)
	_root.add_child(buttons)
	UIKit.place(buttons, 1, 1, -24, -24)

	# Toast, bottom-centre.
	_toast_label = UIKit.label("", 26, Color.WHITE, 6)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.modulate.a = 0.0
	_root.add_child(_toast_label)
	UIKit.place(_toast_label, 0.5, 1.0, 0, -200)

	team_panel = TeamPanel.new()
	_root.add_child(team_panel)
	team_panel.hide()

	summon_screen = SummonScreen.new()
	_root.add_child(summon_screen)
	summon_screen.hide()

	# Full-screen flash, drawn over everything.
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1, 1, 1, 0)
	_root.add_child(_flash_rect)


func _refresh_top() -> void:
	_gold_label.text = "%s gold" % UIKit.fmt(Game.gold)
	_wave_label.text = "Wave %d    Best %d" % [Game.wave, Game.best_wave]
	_pity_label.text = "Legendary guaranteed in %d summons" % (Game.PITY_LIMIT - Game.pity)
	_summon1.disabled = Game.gold < Game.SUMMON_COST
	_summon10.disabled = Game.gold < Game.SUMMON_10_COST


func _refresh_team_strip() -> void:
	for c in _team_strip.get_children():
		c.queue_free()
	var entries := Game.team_entries()
	for slot in Game.TEAM_SIZE:
		var entry = entries[slot]
		var color := Color(1, 1, 1, 0.25)
		var text := "%s\n(empty)" % Game.SLOT_NAMES[slot]
		if entry != null:
			var data := Game.get_data(entry["id"])
			color = Rarity.color_of(data.rarity)
			text = "%s\n%s  Lv%d" % [Game.SLOT_NAMES[slot], data.display_name, int(entry["level"])]
		var b := UIKit.button(text, color, 20)
		b.custom_minimum_size = Vector2(200, 78)
		b.pressed.connect(func(): team_panel.open(slot))
		_team_strip.add_child(b)


# --- Effects --------------------------------------------------------------------

func flash(color: Color, strength := 0.8, duration := 0.35) -> void:
	_flash_rect.color = Color(color.r, color.g, color.b, strength)
	var t := create_tween()
	t.tween_property(_flash_rect, "color:a", 0.0, duration)


func banner(text: String, color := Color.WHITE, hold := 1.2) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner.pivot_offset = _banner.size * 0.5
	if _banner_tween:
		_banner_tween.kill()
	_banner.modulate.a = 0.0
	_banner.scale = Vector2.ONE * 1.4
	_banner_tween = create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.15)
	_banner_tween.tween_property(_banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.chain().tween_interval(hold)
	_banner_tween.chain().tween_property(_banner, "modulate:a", 0.0, 0.4)


func show_ability(f: Fighter) -> void:
	_ability_label.text = "%s\n%s!" % [f.data.display_name, f.data.ability_name]
	_ability_label.add_theme_color_override("font_color", f.data.accent_color.lightened(0.3))
	if _ability_tween:
		_ability_tween.kill()
	_ability_label.modulate.a = 0.0
	_ability_label.position.x = -60.0
	_ability_tween = create_tween()
	_ability_tween.set_parallel(true)
	_ability_tween.tween_property(_ability_label, "modulate:a", 1.0, 0.12)
	_ability_tween.tween_property(_ability_label, "position:x", 40.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_ability_tween.chain().tween_interval(0.9)
	_ability_tween.chain().tween_property(_ability_label, "modulate:a", 0.0, 0.3)


func toast(text: String) -> void:
	_toast_label.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast_label.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.8)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.5)


func shake(amount: float) -> void:
	if main:
		main.shake(amount)


# --- Events ---------------------------------------------------------------------

func _on_summon(count: int) -> void:
	var results := Game.summon(count)
	if results.is_empty():
		toast("Not enough gold")
		return
	summon_screen.play(results, self)


func _on_wave_started(w: int, boss: bool) -> void:
	if boss:
		banner("BOSS WAVE %d" % w, Color(1.0, 0.45, 0.2), 1.4)
		shake(0.5)
	else:
		banner("Wave %d" % w, Color.WHITE, 0.6)


func _on_wave_cleared(_w: int, reward: int) -> void:
	toast("Wave cleared  +%s gold" % UIKit.fmt(reward))


func _on_team_wiped(w: int) -> void:
	banner("Defeated", Color(1.0, 0.3, 0.35), 1.0)
	toast("Retreating to wave %d. Summon or level up to push further." % maxi(1, w - 1))


func _show_offline_popup() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var p := UIKit.panel(UIKit.BG, UIKit.GOLD, 32)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	p.add_child(box)
	var hours := Game.offline_seconds / 3600
	var minutes := (Game.offline_seconds % 3600) / 60
	box.add_child(UIKit.label("Welcome back!", 44, UIKit.GOLD, 8))
	box.add_child(UIKit.label("You were away %dh %dm.\nYour team earned %s gold." % [hours, minutes, UIKit.fmt(Game.offline_gold_earned)], 28))
	var ok := UIKit.button("Collect", Color(0.95, 0.65, 0.2), 30)
	box.add_child(ok)
	dim.add_child(p)
	UIKit.place(p, 0.5, 0.5)
	ok.pressed.connect(func():
		dim.queue_free()
		Game.offline_gold_earned = 0
		flash(UIKit.GOLD, 0.4))
