class_name HUD
extends CanvasLayer
## On-screen UI during battle: currencies, wave and world, team cards with
## ultimate charge, traits, menu buttons, banners and callouts.
## Owns the pop-up panels and the summon reveal screen.

var main
var battle: Battle
var summon_screen: SummonScreen
var team_panel: TeamPanel
var summon_menu: SummonMenu
var index_panel: IndexPanel
var settings_panel: SettingsPanel
var craft_panel: CraftPanel
var stats_panel: StatsPanel
var achievements_panel: AchievementsPanel
var daily_panel: DailyPanel
var modes_panel: ModesPanel
var expeditions_panel: ExpeditionsPanel
var pets_panel: PetsPanel

# Auto Summon
var _auto_banner: BannerData
var _auto_box: PanelContainer
var _auto_label: Label
var _auto_tally := {}

var _root: Control
var _gold_label: Label
var _gems_label: Label
var _wave_label: Label
var _world_label: Label
var _traits_box: HBoxContainer
var _banner: Label
var _ability_label: Label
var _ult_label: Label
var _toast_label: Label
var _flash_rect: ColorRect
var _team_strip: HBoxContainer
var _team_cards: Array = []
var _auto_btn: Button
var _speed_btn: Button
var _daily_btn: Button
var _achievements_btn: Button
var _expeditions_btn: Button
var _pets_btn: Button
var _mode_box: PanelContainer
var _mode_label: Label
var _badge_wait := 0.0
var _banner_tween: Tween
var _ability_tween: Tween
var _ult_tween: Tween
var _toast_tween: Tween
var _time := 0.0


func setup(p_main, p_battle: Battle) -> void:
	main = p_main
	battle = p_battle
	stats_panel.battle = battle
	battle.wave_started.connect(_on_wave_started)
	battle.wave_cleared.connect(_on_wave_cleared)
	battle.team_wiped.connect(_on_team_wiped)
	battle.world_changed.connect(func(_w): _refresh_top())
	battle.mode_changed.connect(_on_mode_changed)
	battle.tower_cleared.connect(_on_tower_cleared)
	battle.tower_failed.connect(_on_tower_failed)
	battle.rush_boss_beaten.connect(_on_rush_boss_beaten)
	battle.rush_ended.connect(_on_rush_ended)
	battle.daily_boss_ended.connect(_on_daily_boss_ended)
	modes_panel.battle = battle
	Game.currency_changed.connect(_refresh_top)
	Game.wave_changed.connect(func(_w): _refresh_top())
	Game.team_changed.connect(_refresh_team)
	Game.roster_changed.connect(_refresh_team)
	Game.settings_changed.connect(_refresh_auto)
	Game.gear_dropped.connect(_on_gear_dropped)
	Game.fighter_unlocked.connect(_on_fighter_unlocked)
	Rewards.changed.connect(_refresh_badges)
	Modes.changed.connect(_refresh_badges)
	Rewards.goal_reached.connect(func(text): toast(text, UIKit.GOLD))
	_refresh_badges()
	_refresh_top()
	_refresh_team()
	_refresh_auto()
	if Game.offline_gold_earned > 0:
		_show_offline_popup()


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Top-left: currencies, wave, world, traits.
	var info := UIKit.panel()
	var info_box := VBoxContainer.new()
	info.add_child(info_box)
	var cur_row := HBoxContainer.new()
	cur_row.add_theme_constant_override("separation", 24)
	_gold_label = UIKit.label("", 36, UIKit.GOLD, 8)
	_gems_label = UIKit.label("", 36, Color(0.55, 0.85, 1.0), 8)
	cur_row.add_child(_gold_label)
	cur_row.add_child(_gems_label)
	info_box.add_child(cur_row)
	_wave_label = UIKit.label("", 26)
	_world_label = UIKit.label("", 20, Color(1, 1, 1, 0.65), 4)
	info_box.add_child(_wave_label)
	info_box.add_child(_world_label)
	_root.add_child(info)
	UIKit.place(info, 0, 0, 24, 24)

	_traits_box = HBoxContainer.new()
	_traits_box.add_theme_constant_override("separation", 8)
	_root.add_child(_traits_box)
	UIKit.place(_traits_box, 0, 0, 24, 200)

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

	# Ultimate title, centre.
	_ult_label = UIKit.label("", 88, Color.WHITE, 16)
	_ult_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ult_label.modulate.a = 0.0
	_root.add_child(_ult_label)
	UIKit.place(_ult_label, 0.5, 0.3)

	# Bottom-left: team cards (click a charged card to fire its ultimate).
	_team_strip = HBoxContainer.new()
	_team_strip.add_theme_constant_override("separation", 12)
	_root.add_child(_team_strip)
	UIKit.place(_team_strip, 0, 1, 24, -24)

	# Bottom-right: menu buttons.
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	var summon_btn := UIKit.button("Summon", Color(0.95, 0.55, 0.2), 30)
	var team_btn := UIKit.button("Team & Gear", UIKit.ACCENT, 26)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var index_btn := UIKit.button("Index", Color(0.3, 0.55, 0.75), 22)
	var settings_btn := UIKit.button("Settings", Color(0.4, 0.4, 0.5), 22)
	row.add_child(index_btn)
	row.add_child(settings_btn)
	_auto_btn = UIKit.button("", Color(0.3, 0.5, 0.4), 20)
	summon_btn.pressed.connect(func(): summon_menu.open_panel())
	team_btn.pressed.connect(func(): team_panel.open(0))
	index_btn.pressed.connect(func(): index_panel.open_panel())
	settings_btn.pressed.connect(func(): settings_panel.open_panel())
	_auto_btn.pressed.connect(func(): Game.set_setting("auto_ult", not Game.settings.get("auto_ult", false)))
	_speed_btn = UIKit.button("", Color(0.55, 0.35, 0.7), 20)
	_speed_btn.pressed.connect(_cycle_speed)
	var toggles := HBoxContainer.new()
	toggles.add_theme_constant_override("separation", 10)
	var goals := HBoxContainer.new()
	goals.add_theme_constant_override("separation", 10)
	_daily_btn = UIKit.button("", Color(0.75, 0.55, 0.2), 20)
	_achievements_btn = UIKit.button("", Color(0.75, 0.55, 0.2), 20)
	_daily_btn.pressed.connect(func(): daily_panel.open_panel())
	_achievements_btn.pressed.connect(func(): achievements_panel.open_panel())
	goals.add_child(_daily_btn)
	goals.add_child(_achievements_btn)
	var modes_btn := UIKit.button("Modes", Color(0.75, 0.25, 0.4), 26)
	modes_btn.pressed.connect(func(): modes_panel.open_panel())
	var extras := HBoxContainer.new()
	extras.add_theme_constant_override("separation", 10)
	_expeditions_btn = UIKit.button("", Color(0.25, 0.6, 0.5), 20)
	_pets_btn = UIKit.button("", Color(0.25, 0.6, 0.5), 20)
	_expeditions_btn.pressed.connect(func(): expeditions_panel.open_panel())
	_pets_btn.pressed.connect(func(): pets_panel.open_panel())
	extras.add_child(_expeditions_btn)
	extras.add_child(_pets_btn)
	buttons.add_child(extras)
	buttons.add_child(goals)
	buttons.add_child(modes_btn)
	buttons.add_child(summon_btn)
	buttons.add_child(team_btn)
	buttons.add_child(row)
	toggles.add_child(_speed_btn)
	toggles.add_child(_auto_btn)
	buttons.add_child(toggles)
	_root.add_child(buttons)
	UIKit.place(buttons, 1, 1, -24, -24)

	# Toast, bottom-centre.
	_toast_label = UIKit.label("", 26, Color.WHITE, 6)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.modulate.a = 0.0
	_root.add_child(_toast_label)
	UIKit.place(_toast_label, 0.5, 1.0, 0, -200)

	_build_mode_box()

	# Top-right: battle stats.
	stats_panel = StatsPanel.new()
	_root.add_child(stats_panel)
	UIKit.place(stats_panel, 1, 0, -24, 24)

	team_panel = TeamPanel.new()
	_root.add_child(team_panel)
	summon_menu = SummonMenu.new()
	summon_menu.hud = self
	_root.add_child(summon_menu)
	index_panel = IndexPanel.new()
	_root.add_child(index_panel)
	settings_panel = SettingsPanel.new()
	_root.add_child(settings_panel)
	craft_panel = CraftPanel.new()
	craft_panel.hud = self
	_root.add_child(craft_panel)
	achievements_panel = AchievementsPanel.new()
	_root.add_child(achievements_panel)
	daily_panel = DailyPanel.new()
	daily_panel.hud = self
	_root.add_child(daily_panel)
	modes_panel = ModesPanel.new()
	_root.add_child(modes_panel)
	expeditions_panel = ExpeditionsPanel.new()
	expeditions_panel.hud = self
	_root.add_child(expeditions_panel)
	pets_panel = PetsPanel.new()
	_root.add_child(pets_panel)
	_build_auto_box()

	summon_screen = SummonScreen.new()
	_root.add_child(summon_screen)
	summon_screen.hide()

	# Full-screen flash, drawn over everything.
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1, 1, 1, 0)
	_root.add_child(_flash_rect)


func _process(delta: float) -> void:
	_time += delta
	_update_team_cards()
	_update_mode_box()
	# Trips finish on their own, so look now and then.
	_badge_wait -= delta
	if _badge_wait <= 0.0:
		_badge_wait = 2.0
		_refresh_badges()


## Opens a panel by name (used by dev flags).
func open_panel(panel_name: String) -> void:
	match panel_name:
		"team": team_panel.open(0)
		"summon": summon_menu.open_panel()
		"index": index_panel.open_panel()
		"settings": settings_panel.open_panel()
		"craft": craft_panel.open_panel()
		"daily": daily_panel.open_panel()
		"achievements": achievements_panel.open_panel()
		"modes": modes_panel.open_panel()
		"expeditions": expeditions_panel.open_panel()
		"pets": pets_panel.open_panel()


# --- Top info ---------------------------------------------------------------------

func _refresh_top() -> void:
	_gold_label.text = "%s gold" % UIKit.fmt(Game.gold)
	_gems_label.text = "%s gems" % UIKit.fmt(Game.gems)
	var boss_in := Battle.BOSS_EVERY - (Game.wave % Battle.BOSS_EVERY)
	_wave_label.text = "Wave %d    Best %d" % [Game.wave, Game.best_wave]
	var world_name := battle.current_world.display_name if battle and battle.current_world else ""
	_world_label.text = "%s    %s" % [world_name, "BOSS WAVE" if boss_in == Battle.BOSS_EVERY else "Boss in %d" % boss_in]
	_refresh_traits()


func _refresh_traits() -> void:
	for c in _traits_box.get_children():
		c.queue_free()
	for a in Game.active_traits():
		var t: TraitData = a["trait"]
		var on: bool = a["tier"] >= 0
		var chip := UIKit.panel(Color(t.color.darkened(0.7), 0.9) if on else Color(0.05, 0.04, 0.08, 0.7), t.color if on else Color(t.color, 0.3), 8)
		chip.add_child(UIKit.label("%s %d" % [t.display_name, a["count"]], 18, t.color.lightened(0.3) if on else Color(1, 1, 1, 0.45), 4))
		chip.tooltip_text = t.description
		_traits_box.add_child(chip)


func _refresh_auto() -> void:
	var on: bool = Game.settings.get("auto_ult", false)
	_auto_btn.text = "Auto Ult: %s" % ("ON" if on else "OFF")
	_speed_btn.text = "Speed %dx" % int(Game.settings.get("speed", 1))


## Shows how many rewards are waiting, and dims the buttons when there are none.
func _refresh_badges() -> void:
	_set_badge(_daily_btn, "Daily", Rewards.dailies_ready())
	_set_badge(_achievements_btn, "Achievements", Rewards.achievements_ready())
	_set_badge(_expeditions_btn, "Expeditions", Modes.trips_ready())
	_set_badge(_pets_btn, "Pets", Modes.eggs)


func _set_badge(b: Button, text: String, waiting: int) -> void:
	b.text = "%s (%d)" % [text, waiting] if waiting > 0 else text
	b.modulate = Color.WHITE if waiting > 0 else Color(0.75, 0.75, 0.8)


func _cycle_speed() -> void:
	var i := Game.SPEEDS.find(int(Game.settings.get("speed", 1)))
	Game.set_setting("speed", Game.SPEEDS[(i + 1) % Game.SPEEDS.size()])


# --- Team cards -------------------------------------------------------------------

func _refresh_team() -> void:
	for c in _team_strip.get_children():
		c.queue_free()
	_team_cards.clear()
	var entries := Game.team_entries()
	for slot in Game.TEAM_SIZE:
		var e = entries[slot]
		var color := Color(1, 1, 1, 0.25)
		var text := "%s\n(empty)" % Game.SLOT_NAMES[slot]
		if e != null:
			var data := Game.get_data(e["id"])
			color = Rarity.color_of(data.rarity)
			text = "[%d]  %s  Lv%d" % [slot + 1, data.display_name, int(e["level"])]
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 4)
		var b := UIKit.button(text, color, 20)
		b.custom_minimum_size = Vector2(210, 62)
		b.pressed.connect(_on_card_pressed.bind(slot))
		card.add_child(b)
		var bar := ProgressBar.new()
		bar.max_value = Fighter.ENERGY_MAX
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(210, 10)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0, 0, 0, 0.6)
		bg.set_corner_radius_all(4)
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.4, 0.8, 1.0)
		fill.set_corner_radius_all(4)
		bar.add_theme_stylebox_override("background", bg)
		bar.add_theme_stylebox_override("fill", fill)
		bar.visible = e != null
		card.add_child(bar)
		_team_strip.add_child(card)
		_team_cards.append({"button": b, "bar": bar, "fill": fill, "base_text": text})


func _update_team_cards() -> void:
	if battle == null:
		return
	for slot in _team_cards.size():
		var c: Dictionary = _team_cards[slot]
		var f = battle.team_by_slot[slot] if slot < battle.team_by_slot.size() else null
		var bar: ProgressBar = c["bar"]
		var b: Button = c["button"]
		if f == null or not is_instance_valid(f):
			continue
		bar.value = f.energy
		var charged: bool = f.alive and f.ult_ready()
		var fill: StyleBoxFlat = c["fill"]
		if charged:
			var pulse := 0.5 + 0.5 * sin(_time * 8.0)
			fill.bg_color = Color(1.0, 0.85, 0.3).lerp(Color.WHITE, pulse * 0.5)
			b.text = "ULT READY! click / %d\n%s" % [slot + 1, f.data.ultimate_name]
		else:
			fill.bg_color = Color(0.4, 0.8, 1.0)
			b.text = c["base_text"] if f.alive else "%s\n(down)" % f.data.display_name


func _on_card_pressed(slot: int) -> void:
	if battle and battle.trigger_slot(slot):
		return
	team_panel.open(slot)


# --- Effects ----------------------------------------------------------------------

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


func show_ultimate(f: Fighter) -> void:
	_ult_label.text = f.data.ultimate_name.to_upper()
	_ult_label.add_theme_color_override("font_color", f.data.accent_color.lightened(0.4))
	_ult_label.pivot_offset = _ult_label.size * 0.5
	if _ult_tween:
		_ult_tween.kill()
	_ult_label.modulate.a = 0.0
	_ult_label.scale = Vector2.ONE * 2.0
	_ult_tween = create_tween().set_ignore_time_scale(true)
	_ult_tween.set_parallel(true)
	_ult_tween.tween_property(_ult_label, "modulate:a", 1.0, 0.1)
	_ult_tween.tween_property(_ult_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_ult_tween.chain().tween_interval(0.9)
	_ult_tween.chain().tween_property(_ult_label, "modulate:a", 0.0, 0.3)
	flash(f.data.accent_color, 0.35, 0.4)


func toast(text: String, color := Color.WHITE) -> void:
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", color)
	if _toast_tween:
		_toast_tween.kill()
	_toast_label.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.8)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.5)


func shake(amount: float) -> void:
	if main:
		main.shake(amount)


# --- Events -----------------------------------------------------------------------

func do_summon(banner_data: BannerData, count: int) -> void:
	var results := Game.summon(banner_data, count)
	if results.is_empty():
		toast("Not enough %s" % ("gold" if banner_data.currency == 0 else "gems"))
		return
	summon_screen.play(results, self)


func _on_wave_started(w: int, boss: bool) -> void:
	_refresh_top()
	if battle.mode == Battle.Mode.DAILY_BOSS:
		banner("DAILY BOSS", Color(1.0, 0.45, 0.2), 1.4)
		shake(0.5)
	elif battle.mode == Battle.Mode.BOSS_RUSH:
		banner("BOSS %d / %d" % [battle.rush_index + 1, Modes.RUSH_BOSSES], Color(1.0, 0.35, 0.3), 1.4)
		shake(0.5)
	elif battle.mode == Battle.Mode.TOWER:
		banner("Floor %d%s" % [Modes.tower_floor, "  BOSS" if boss else ""], Color(0.75, 0.7, 1.0), 1.0)
	elif boss:
		banner("BOSS WAVE %d" % w, Color(1.0, 0.45, 0.2), 1.4)
		shake(0.5)
	else:
		banner("Wave %d" % w, Color.WHITE, 0.6)


func _on_wave_cleared(_w: int, reward: int) -> void:
	toast("Wave cleared  +%s gold" % UIKit.fmt(reward))


func _on_team_wiped(w: int) -> void:
	banner("Defeated", Color(1.0, 0.3, 0.35), 1.0)
	toast("Retreating to wave %d. Summon, level up or gear up to push further." % maxi(1, w - 1))


# --- Tower and daily boss -----------------------------------------------------------

## Top-centre box shown outside the normal waves, with a way back.
func _build_mode_box() -> void:
	_mode_box = UIKit.panel(UIKit.BG, UIKit.GOLD, 12)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_mode_box.add_child(row)
	_mode_label = UIKit.label("", 26, Color.WHITE, 6)
	row.add_child(_mode_label)
	var leave := UIKit.button("Leave", Color(0.6, 0.3, 0.35), 20)
	leave.pressed.connect(func(): battle.start_mode(Battle.Mode.WAVES))
	row.add_child(leave)
	_root.add_child(_mode_box)
	UIKit.place(_mode_box, 0.5, 0.0, 0, 24)
	_mode_box.hide()


func _on_mode_changed() -> void:
	_mode_box.visible = battle.mode != Battle.Mode.WAVES


func _update_mode_box() -> void:
	if not _mode_box.visible:
		return
	if battle.mode == Battle.Mode.TOWER:
		_mode_label.text = "Challenge Tower   Floor %d" % Modes.tower_floor
	elif battle.mode == Battle.Mode.BOSS_RUSH:
		var shown := mini(battle.rush_index + 1, Modes.RUSH_BOSSES)
		_mode_label.text = "Boss Rush   Boss %d/%d   Angrier in %ds   +%d cores" % [shown, Modes.RUSH_BOSSES, maxi(0, ceili(battle.enrage_in)), battle.rush_cores]
	else:
		_mode_label.text = "Daily Boss   %ds left   %s damage" % [maxi(0, ceili(battle.time_left)), UIKit.fmt(battle.daily_boss_damage())]


func _on_tower_cleared(level: int, prize: String) -> void:
	toast("Floor %d cleared: %s" % [level, prize], UIKit.GOLD)
	Sfx.play("coin")


func _on_tower_failed(level: int) -> void:
	banner("Defeated", Color(1.0, 0.3, 0.35), 1.0)
	toast("Floor %d stands. Get stronger and try it again any time." % level)


func _on_rush_boss_beaten(index: int, cores: int) -> void:
	toast("Boss %d beaten: +%d Forge Cores" % [index + 1, cores], UIKit.GOLD)
	Sfx.play("coin")


func _on_rush_ended(beaten: int, cores: int) -> void:
	var won := beaten >= Modes.RUSH_BOSSES
	banner("BOSS RUSH CLEARED!\nRank %d unlocked" % Modes.rush_rank if won else "Beaten at boss %d" % (beaten + 1), UIKit.GOLD if won else Color(1.0, 0.3, 0.35), 2.0)
	toast("You earned %d Forge Cores. Spend them on gear in Team & Gear." % cores, UIKit.GOLD)


func _on_daily_boss_ended(damage: int, result: Dictionary) -> void:
	banner("%s damage%s" % [UIKit.fmt(damage), "\nNEW RECORD!" if result["record"] else ""], UIKit.GOLD, 2.0)
	var prizes: Array = result["prizes"]
	toast("Goals reached: %s" % ", ".join(prizes) if not prizes.is_empty() else "No new goal this time", UIKit.GOLD)


func _on_gear_dropped(it: Dictionary) -> void:
	var g: GearData = Content.gear.get(it["id"], null)
	if g:
		toast("Gear drop: %s" % Game.item_name(it), Rarity.color_of(it["rarity"]).lightened(0.3))
		Sfx.play("drop")


func _on_fighter_unlocked(e: Dictionary, data: FighterData) -> void:
	# Secret unlocks get the full summon reveal.
	summon_screen.play([{"entry": e, "data": data, "new": true}], self, "SECRET UNLOCKED")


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
		Sfx.play("coin")
		flash(UIKit.GOLD, 0.4))


# --- Auto Summon ------------------------------------------------------------------

func _build_auto_box() -> void:
	_auto_box = UIKit.panel(UIKit.BG, Color(0.45, 0.9, 0.6), 18)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_auto_box.add_child(box)
	_auto_label = UIKit.label("", 22, Color.WHITE, 4)
	box.add_child(_auto_label)
	var stop := UIKit.button("Stop", Color(0.7, 0.3, 0.3), 22)
	stop.pressed.connect(stop_auto_summon)
	box.add_child(stop)
	_root.add_child(_auto_box)
	UIKit.place(_auto_box, 0.5, 0.0, 0, 200)
	_auto_box.hide()


## Keeps doing x10 summons on `b` until stopped, out of currency, or a Secret shows up.
func start_auto_summon(b: BannerData) -> void:
	if _auto_banner != null:
		return
	_auto_banner = b
	_auto_tally = {"pulls": 0, "tokens": 0, "sold": 0, "rarity": [0, 0, 0, 0, 0]}
	_auto_box.show()
	var secret: Dictionary = {}
	while _auto_banner == b:
		var results := Game.summon(b, 10)
		if results.is_empty():
			toast("Auto Summon stopped: out of %s" % ("gold" if b.currency == 0 else "gems"))
			break
		for r in results:
			_auto_tally["pulls"] += 1
			_auto_tally["rarity"][r["data"].rarity] += 1
			if r.get("token", false):
				_auto_tally["tokens"] += 1
			_auto_tally["sold"] += int(r.get("sold", 0))
			if r["data"].rarity >= Rarity.SECRET and secret.is_empty():
				secret = r
		_update_auto_label()
		Sfx.play("coin", -10.0)
		if not secret.is_empty():
			break
		await get_tree().create_timer(0.2, true, false, true).timeout
	_auto_banner = null
	_auto_box.hide()
	_show_auto_summary()
	if not secret.is_empty():
		summon_screen.play([secret], self, "SECRET PULLED!")


func stop_auto_summon() -> void:
	_auto_banner = null


func _update_auto_label() -> void:
	var r: Array = _auto_tally["rarity"]
	_auto_label.text = "Auto Summon: %s pulls\nLegendary %d   Mythic %d   Secret %d\nMythic Tokens +%d   Auto-sold +%s gold" % [
		UIKit.fmt(_auto_tally["pulls"]), r[2], r[3], r[4], _auto_tally["tokens"], UIKit.fmt(_auto_tally["sold"])]


func _show_auto_summary() -> void:
	if _auto_tally.is_empty() or _auto_tally["pulls"] == 0:
		return
	var r: Array = _auto_tally["rarity"]
	toast("Auto Summon: %s pulls  |  Rare %d  Epic %d  Legendary %d  Mythic %d  Secret %d" % [UIKit.fmt(_auto_tally["pulls"]), r[0], r[1], r[2], r[3], r[4]], UIKit.GOLD)
