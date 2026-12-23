class_name HUD
extends CanvasLayer
## On-screen UI during battle. Top middle: wave, pause, speed, auto. Top right:
## currencies and battle stats. Left: menus. Bottom: team cards and Summon.
## Also banners and callouts.
## Owns the pop-up panels and the summon reveal screen.

var main
var battle: Battle
var summon_screen: SummonScreen
var heroes_panel: HeroesPanel
var summon_menu: SummonMenu
var index_panel: IndexPanel
var settings_panel: SettingsPanel
var craft_panel: CraftPanel
var stats_panel: StatsPanel
var achievements_panel: AchievementsPanel
var daily_panel: DailyPanel
var modes_panel: ModesPanel
var story_panel: StoryPanel
var expeditions_panel: ExpeditionsPanel
var pets_panel: PetsPanel
var bag_panel: BagPanel
var shop_panel: ShopPanel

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
var _traits_box: VBoxContainer
var _banner: Label
var _ability_label: Label
var _cutin: UltCutIn
## Above the rest of the HUD: the ultimate cut-in and the full-screen flash, which stay while the HUD hides.
var _fx_layer: CanvasLayer
var _toast_label: Label
var _flash_rect: ColorRect
var _team_strip: HBoxContainer
var _team_cards: Array = []
var _auto_btn: Button
var _speed_btn: Button
var _pause_btn: Button
var _daily_tile: MenuTile
var _goals_tile: MenuTile
var _trips_tile: MenuTile
var _pets_tile: MenuTile
var _mode_box: PanelContainer
var _mode_label: Label
var _story_auto_btn: Button
## A single story stage just ended: show the story menu once the waves are back.
var _reopen_story := false
var _badge_wait := 0.0
var _banner_tween: Tween
var _team_look: Array = []   # see _card_look()
var _refresh_queued := false
var _team_queued := false
var _ability_tween: Tween
var _toast_tween: Tween
var _hud_tween: Tween
var _flash_tween: Tween
var _scene_overlay: SceneOverlay
var _offline_popup: Control
var _time := 0.0


## Where ability names slide in, right of the left menu.
const ABILITY_X := 150.0


func setup(p_main, p_battle: Battle) -> void:
	main = p_main
	battle = p_battle
	stats_panel.battle = battle
	battle.screen_flash.connect(fight_flash)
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
	battle.story_ended.connect(_on_story_ended)
	modes_panel.battle = battle
	modes_panel.story_panel = story_panel
	story_panel.battle = battle
	Story.changed.connect(_refresh_story_auto)
	_refresh_story_auto()
	Game.currency_changed.connect(_queue_refresh)
	Game.wave_changed.connect(func(_w): _queue_refresh())
	Game.team_changed.connect(_queue_refresh.bind(true))
	Game.roster_changed.connect(_queue_refresh.bind(true))
	Game.settings_changed.connect(_refresh_auto)
	Game.gear_dropped.connect(_on_gear_dropped)
	Game.gear_salvaged.connect(func(it): _add_toast("Salvaged: %s (%s)" % [Game.item_name(it), Game.grade_of(it)], Color(1, 1, 1, 0.7)))
	Bag.found.connect(_add_toast)
	Game.fighter_unlocked.connect(_on_fighter_unlocked)
	Rewards.changed.connect(_refresh_badges)
	Modes.changed.connect(_refresh_badges)
	Rewards.goal_reached.connect(func(text): toast(text, UIKit.GOLD))
	_refresh_badges()
	_refresh_top()
	_refresh_team()
	_refresh_auto()
	if Game.loaded_backup:
		toast("Your save was damaged, so your last backup was loaded. You may have lost a few minutes.", UIKit.GOLD)
	if Game.offline_gold_earned > 0:
		_show_offline_popup()


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_build_top_middle()
	_build_top_right()
	_build_left_menu()

	# Top-centre banner.
	_banner = UIKit.label("", 64, Color.WHITE, 12)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.modulate.a = 0.0
	_root.add_child(_banner)
	UIKit.place(_banner, 0.5, 0.0, 0, 284)

	# Ability callout, left-middle.
	_ability_label = UIKit.label("", 44, Color.WHITE, 10)
	_ability_label.modulate.a = 0.0
	_root.add_child(_ability_label)
	UIKit.place(_ability_label, 0.0, 0.42, ABILITY_X, 0)

	# Ultimate title, centre.
	_fx_layer = CanvasLayer.new()
	_fx_layer.layer = layer + 1
	add_child(_fx_layer)
	_cutin = UltCutIn.new()
	_fx_layer.add_child(_cutin)

	# Bottom-middle: team cards (click a charged card to fire its ultimate).
	_team_strip = HBoxContainer.new()
	_team_strip.add_theme_constant_override("separation", 12)
	_root.add_child(_team_strip)
	UIKit.place(_team_strip, 0.5, 1, 0, -20)

	var summon := MenuTile.create("summon", "Summon", Color(0.95, 0.6, 0.15), Vector2(190, 150))
	summon.pressed.connect(func(): summon_menu.open_panel())
	_root.add_child(summon)
	UIKit.place(summon, 1, 1, -24, -20)

	# Toast, bottom-centre.
	_toast_label = UIKit.label("", 26, Color.WHITE, 6)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.modulate.a = 0.0
	_root.add_child(_toast_label)
	UIKit.place(_toast_label, 0.5, 1.0, 0, -200)

	_build_mode_box()

	stats_panel = StatsPanel.new()
	_root.add_child(stats_panel)
	UIKit.place(stats_panel, 1, 0, -24, 116)

	_root.add_child(Portraits.new())
	heroes_panel = HeroesPanel.new()
	_root.add_child(heroes_panel)
	summon_menu = SummonMenu.new()
	summon_menu.hud = self
	_root.add_child(summon_menu)
	index_panel = IndexPanel.new()
	index_panel.hud = self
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
	story_panel = StoryPanel.new()
	_root.add_child(story_panel)
	expeditions_panel = ExpeditionsPanel.new()
	expeditions_panel.hud = self
	_root.add_child(expeditions_panel)
	pets_panel = PetsPanel.new()
	_root.add_child(pets_panel)
	bag_panel = BagPanel.new()
	bag_panel.hud = self
	_root.add_child(bag_panel)
	shop_panel = ShopPanel.new()
	_root.add_child(shop_panel)
	_build_auto_box()

	summon_screen = SummonScreen.new()
	_root.add_child(summon_screen)
	summon_screen.hide()

	# Full-screen flash, drawn over everything.
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1, 1, 1, 0)
	_fx_layer.add_child(_flash_rect)
	_root.move_child(_toast_label, -1)  # readable over open menus too


## Top middle: the wave box with Goals and Daily beside it, then pause, speed and auto.
func _build_top_middle() -> void:
	var top := VBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(top)
	UIKit.place(top, 0.5, 0, 0, 16)

	var first := HBoxContainer.new()
	first.add_theme_constant_override("separation", 10)
	top.add_child(first)
	_goals_tile = _tile(first, "goals", "Goals", Color(0.75, 0.55, 0.2), func(): achievements_panel.open_panel())
	var info := UIKit.panel(UIKit.BG, UIKit.GOLD, 8)
	info.custom_minimum_size = Vector2(430, 0)
	first.add_child(info)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_child(box)
	_wave_label = UIKit.label("", 34, UIKit.GOLD, 8)
	_world_label = UIKit.label("", 18, Color(1, 1, 1, 0.75), 4)
	for l in [_wave_label, _world_label]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
	_daily_tile = _tile(first, "daily", "Daily", Color(0.75, 0.55, 0.2), func(): daily_panel.open_panel())

	var second := HBoxContainer.new()
	second.alignment = BoxContainer.ALIGNMENT_CENTER
	second.add_theme_constant_override("separation", 10)
	top.add_child(second)
	_pause_btn = UIKit.button("Pause", Color(0.5, 0.35, 0.8), 20)
	_pause_btn.tooltip_text = "Pause the fight (P)"
	_pause_btn.pressed.connect(toggle_pause)
	_speed_btn = UIKit.button("", Color(0.25, 0.5, 0.8), 20)
	_speed_btn.pressed.connect(_cycle_speed)
	_auto_btn = UIKit.button("", Color(0.3, 0.65, 0.4), 20)
	_auto_btn.tooltip_text = "Auto: ultimates and gear abilities fire by themselves.\nManual: click a charged hero below for the ultimate, and the squares above them for gear abilities."
	_auto_btn.pressed.connect(func(): Game.set_setting("auto_ult", not Game.settings.get("auto_ult", false)))
	for b in [_pause_btn, _speed_btn, _auto_btn]:
		b.custom_minimum_size = Vector2(150, 0)
		second.add_child(b)


## Top right: gold, gems and settings. Battle stats go below.
func _build_top_right() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_root.add_child(row)
	UIKit.place(row, 1, 0, -24, 16)
	var money := UIKit.panel(UIKit.BG, UIKit.BORDER, 14)
	row.add_child(money)
	var labels := HBoxContainer.new()
	labels.add_theme_constant_override("separation", 24)
	money.add_child(labels)
	_gold_label = UIKit.label("", 28, UIKit.GOLD, 8)
	_gems_label = UIKit.label("", 28, Color(0.55, 0.85, 1.0), 8)
	labels.add_child(_gold_label)
	labels.add_child(_gems_label)
	_tile(row, "settings", "", Color(0.4, 0.4, 0.5), func(): settings_panel.open_panel()).custom_minimum_size = Vector2(72, 72)


## Left: the menus, with the team's traits below them.
func _build_left_menu() -> void:
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 8)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(menu)
	UIKit.place(menu, 0, 0, 20, 16)
	_tile(menu, "play", "Play", Color(0.85, 0.25, 0.35), func(): modes_panel.open_panel())
	_tile(menu, "heroes", "Heroes", UIKit.ACCENT, func(): heroes_panel.open())
	_tile(menu, "bag", "Bag", Color(0.8, 0.6, 0.2), func(): bag_panel.open_panel())
	_pets_tile = _tile(menu, "pets", "Pets", Color(0.9, 0.45, 0.25), func(): pets_panel.open_panel())
	_trips_tile = _tile(menu, "trips", "Trips", Color(0.25, 0.65, 0.5), func(): expeditions_panel.open_panel())
	_tile(menu, "shop", "Shop", Color(0.85, 0.3, 0.6), func(): shop_panel.open_panel())
	for tile in menu.get_children():
		tile.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	_traits_box = VBoxContainer.new()
	_traits_box.add_theme_constant_override("separation", 6)
	_traits_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_traits_box)
	UIKit.place(_traits_box, 0, 1, 20, -20)


func _tile(parent: Control, kind: String, text: String, color: Color, action: Callable) -> MenuTile:
	var t := MenuTile.create(kind, text, color)
	t.pressed.connect(action)
	parent.add_child(t)
	return t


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
		"team": heroes_panel.open()
		"gear": heroes_panel.open_gear()
		"summon": summon_menu.open_panel()
		"index": index_panel.open_panel()
		"settings": settings_panel.open_panel()
		"settings-text": _open_settings_tab("Battle text")
		"settings-effects": _open_settings_tab("Effects")
		"settings-sound": _open_settings_tab("Sound")
		"settings-game": _open_settings_tab("Game")
		"craft": craft_panel.open_panel()
		"daily": daily_panel.open_panel()
		"achievements": achievements_panel.open_panel()
		"modes": modes_panel.open_panel()
		"story": story_panel.open_panel()
		"expeditions": expeditions_panel.open_panel()
		"pets": pets_panel.open_panel()
		"eggs", "trinkets":
			pets_panel._tab = panel_name.capitalize()
			pets_panel.open_panel()
		"bag": bag_panel.open_panel()
		"kitchen": bag_panel.open_tab("Kitchen")
		"shop": shop_panel.open_panel()
		"sigils": heroes_panel.open_tab("Sigils")
		"awaken": heroes_panel.open_tab("Awaken")


func _open_settings_tab(tab: String) -> void:
	settings_panel.open_panel()
	settings_panel.show_tab(tab)


# --- Top info ---------------------------------------------------------------------

## Several changes often come at once, so redraw once per frame.
func _queue_refresh(with_team := false) -> void:
	_team_queued = _team_queued or with_team
	if not _refresh_queued:
		_refresh_queued = true
		_run_queued.call_deferred()


func _run_queued() -> void:
	if _team_queued:
		_refresh_team()
	else:
		_refresh_top()
	_refresh_queued = false
	_team_queued = false


func _refresh_top() -> void:
	_gold_label.text = "%s gold" % UIKit.fmt(Game.gold)
	_gems_label.text = "%s gems" % UIKit.fmt(Game.gems)
	var boss_in := Battle.BOSS_EVERY - (Game.wave % Battle.BOSS_EVERY)
	_wave_label.text = "WAVE %d" % Game.wave
	var world_name := battle.current_world.display_name if battle and battle.current_world else ""
	_world_label.text = "%s    Best %d    %s\nTeam power %s" % [
		world_name, Game.best_wave, "BOSS WAVE" if boss_in == Battle.BOSS_EVERY else "Boss in %d" % boss_in, UIKit.fmt(Game.team_power())]


func _refresh_traits() -> void:
	for c in _traits_box.get_children():
		c.queue_free()
	for a in Game.active_traits():
		var t: TraitData = a["trait"]
		var on: bool = a["tier"] >= 0
		var chip := UIKit.panel(Color(t.color.darkened(0.7), 0.9) if on else Color(0.05, 0.04, 0.08, 0.7), t.color if on else Color(t.color, 0.3), 8)
		chip.add_child(UIKit.label("%s %d" % [t.display_name, a["count"]], 18, t.color.lightened(0.3) if on else Color(1, 1, 1, 0.45), 4))
		chip.tooltip_text = t.description
		chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_traits_box.add_child(chip)


func _refresh_auto() -> void:
	var on: bool = Game.settings.get("auto_ult", false)
	_auto_btn.text = "Auto" if on else "Manual"
	_auto_btn.modulate = Color.WHITE if on else Color(0.75, 0.75, 0.8)
	_speed_btn.text = "Speed %dx" % int(Game.settings.get("speed", 1))


## Red dots on the menus where something is waiting.
func _refresh_badges() -> void:
	_daily_tile.waiting = Rewards.dailies_ready()
	_goals_tile.waiting = Rewards.achievements_ready()
	_trips_tile.waiting = Modes.trips_ready()
	_pets_tile.waiting = Modes.eggs


## True while a pop-up menu or the summon screen covers the fight.
func menu_open() -> bool:
	if summon_screen.visible:
		return true
	for c in _root.get_children():
		if c is Modal and c.visible:
			return true
	return false


## True while the player is doing something other than watching the fight: in a menu,
## summoning (also Auto Summon), or reading the welcome-back pop-up. Ultimates then stay
## in the background.
func player_busy() -> bool:
	return menu_open() or _auto_banner != null or is_instance_valid(_offline_popup)


func toggle_pause() -> void:
	main.paused = not main.paused
	_pause_btn.text = "Resume" if main.paused else "Pause"


func _cycle_speed() -> void:
	var i := Game.SPEEDS.find(int(Game.settings.get("speed", 1)))
	Game.set_setting("speed", Game.SPEEDS[(i + 1) % Game.SPEEDS.size()])


# --- Team cards -------------------------------------------------------------------

const TEAM_CARD_SIZE := Vector2(270, 104)

func _refresh_team() -> void:
	var entries := Game.team_entries()
	var look := entries.map(_card_look)
	if look != _team_look:
		_team_look = look
		for c in _team_strip.get_children():
			c.queue_free()
		_team_cards.clear()
		for slot in Game.TEAM_SIZE:
			_team_cards.append(_build_team_card(slot, entries[slot]))
		_refresh_traits()
	for slot in Game.TEAM_SIZE:
		if entries[slot] != null:
			_team_cards[slot]["text"] = _card_text(entries[slot])
	_refresh_top()


## What a team card is built from. The cards are only rebuilt when this changes.
func _card_look(e) -> Array:
	if e == null:
		return []
	var abilities := Game.worn_items(e).filter(func(it): return Game.has_ability(it))
	return [e["uid"], e["id"], abilities.map(func(it): return it["uid"])]


## Shown on the card by _update_team_cards().
func _card_text(e: Dictionary) -> String:
	return "%s  Lv%d" % [Game.get_data(e["id"]).display_name, int(e["level"])]


## Picture on the left; name, HP and ultimate charge on the right.
func _build_team_card(slot: int, e) -> Dictionary:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.alignment = BoxContainer.ALIGNMENT_END
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_team_strip.add_child(column)
	var gear_row := HBoxContainer.new()
	gear_row.add_theme_constant_override("separation", 6)
	gear_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gear_row)
	var b := Button.new()
	b.custom_minimum_size = TEAM_CARD_SIZE
	b.pressed.connect(_on_card_pressed.bind(slot))
	column.add_child(b)
	if e == null:
		UIKit.style_button(b, Color(0.3, 0.28, 0.42), 20)
		b.text = "%s\n(empty)" % Game.SLOT_NAMES[slot]
		return {}
	var data := Game.get_data(e["id"])
	UIKit.style_button(b, Rarity.color_of(data.rarity).darkened(0.35), 20)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	var picture := TextureRect.new()
	picture.texture = Portraits.of(data)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.custom_minimum_size = Vector2(88, 88)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picture)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(box)
	var text := _card_text(e)
	var name_label := UIKit.label(text, 19, Color.WHITE, 5)
	name_label.clip_text = true
	var hp := UIKit.bar(Color(0.35, 0.85, 0.45), 14)
	var energy := UIKit.bar(Color(0.4, 0.8, 1.0), 10)
	energy.max_value = Fighter.ENERGY_MAX
	for part in [name_label, hp, energy]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(part)
	var abilities: Array = []
	for it in Game.worn_items(e).filter(func(i): return Game.has_ability(i)):
		var tile := GearTile.ability_button(it)
		tile.pressed.connect(func(): battle.trigger_gear(slot, it))
		gear_row.add_child(tile)
		abilities.append({"tile": tile, "item": it})
	return {"name": name_label, "hp": hp, "energy": energy, "picture": picture, "text": text, "abilities": abilities}


func _update_team_cards() -> void:
	if battle == null:
		return
	for slot in _team_cards.size():
		var c: Dictionary = _team_cards[slot]
		var f = battle.team_by_slot[slot] if slot < battle.team_by_slot.size() else null
		if c.is_empty() or f == null or not is_instance_valid(f):
			continue
		var hp: ProgressBar = c["hp"]
		hp.max_value = f.max_hp
		hp.value = f.hp if f.alive else 0.0
		(c["picture"] as TextureRect).modulate = Color.WHITE if f.alive else Color(0.35, 0.35, 0.4)
		var energy: ProgressBar = c["energy"]
		energy.value = f.energy
		var charged: bool = f.alive and f.ult_ready()
		var pulse := 0.5 + 0.5 * sin(_time * 8.0)
		(energy.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Color(1.0, 0.85, 0.3).lerp(Color.WHITE, pulse * 0.5) if charged else Color(0.4, 0.8, 1.0)
		for a in c["abilities"]:
			(a["tile"] as GearTile).show_wait(battle.gear_wait_left(a["item"]), f.alive)
		(c["name"] as Label).text = "ULT READY!  [%d]" % (slot + 1) if charged else c["text"]


func _on_card_pressed(slot: int) -> void:
	if battle and battle.trigger_slot(slot):
		return
	heroes_panel.open(slot)


# --- Effects ----------------------------------------------------------------------

func flash(color: Color, strength := 0.8, duration := 0.35) -> void:
	if not Options.on("flashes"):
		return
	_flash_rect.color = Color(color.r, color.g, color.b, strength)
	if _flash_tween:
		_flash_tween.kill()
	_flash_tween = create_tween().set_ignore_time_scale(true)  # also fades while the fight is paused
	_flash_tween.tween_property(_flash_rect, "color:a", 0.0, duration)


## A flash that comes from the fight. Not shown over whatever the player is busy with.
func fight_flash(color: Color, strength := 0.8, duration := 0.35) -> void:
	if not player_busy():
		flash(color, strength, duration)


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
	_call_out(f, f.data.ability_name)


## The hero's name and their move slide in at the left.
func _call_out(f: Fighter, move: String) -> void:
	if not Options.on("ability_names"):
		return
	_ability_label.text = "%s\n%s!" % [f.data.display_name, move]
	_ability_label.add_theme_color_override("font_color", f.data.accent_color.lightened(0.3))
	if _ability_tween:
		_ability_tween.kill()
	_ability_label.modulate.a = 0.0
	_ability_label.position.x = ABILITY_X - 100.0
	_ability_tween = create_tween()
	_ability_tween.set_parallel(true)
	_ability_tween.tween_property(_ability_label, "modulate:a", 1.0, 0.12)
	_ability_tween.tween_property(_ability_label, "position:x", ABILITY_X, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_ability_tween.chain().tween_interval(0.9)
	_ability_tween.chain().tween_property(_ability_label, "modulate:a", 0.0, 0.3)


func show_ultimate(f: Fighter) -> void:
	if player_busy():
		return
	if not Options.on("ult_camera"):
		_call_out(f, f.data.ultimate_name)
		return
	flash(f.data.accent_color, 0.35, 0.4)
	if Options.on("ability_names"):
		_cutin.play(f)


## Takes everything an ultimate put on the screen away at once.
func stop_ultimate() -> void:
	_cutin.stop()
	if _flash_tween:
		_flash_tween.kill()
	_flash_rect.color.a = 0.0
	_fade_hud(1.0, 0.0)


## Black cinema bars for the ultimate camera.
## The rest of the HUD fades away meanwhile.
func cinema_bars(on: bool) -> void:
	_cutin.bars(on)
	_fade_hud(0.0 if on else 1.0, 0.15)


## An ultimate cutscene takes the whole screen: everything else fades away until it ends.
func start_scene(scene: UltimateScene) -> void:
	if _scene_overlay:
		_scene_overlay.queue_free()
	_cutin.stop()
	_scene_overlay = SceneOverlay.open(_fx_layer, scene)
	_fade_hud(0.0, 0.15)


func end_scene() -> void:
	if _scene_overlay:
		_scene_overlay.close()
		_scene_overlay = null
	_fade_hud(1.0, 0.3)


func _fade_hud(alpha: float, seconds: float) -> void:
	if _hud_tween:
		_hud_tween.kill()
	_hud_tween = create_tween().set_ignore_time_scale(true)
	_hud_tween.tween_property(_root, "modulate:a", alpha, seconds)


func toast(text: String, color := Color.WHITE) -> void:
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", color)
	if _toast_tween:
		_toast_tween.kill()
	_toast_label.modulate.a = 1.0
	# Ignores the time scale, so it also fades while the fight is paused.
	_toast_tween = create_tween().set_ignore_time_scale(true)
	_toast_tween.tween_interval(1.8)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.5)


## Adds a line to the toast that is still on screen, or shows a new one.
func _add_toast(text: String, color: Color) -> void:
	if _toast_label.modulate.a < 0.9 or _toast_label.text.count("\n") >= 3:
		toast(text, color)
	else:
		toast(_toast_label.text + "\n" + text, color)


func shake(amount: float) -> void:
	if main:
		main.shake(amount)


# --- Events -----------------------------------------------------------------------

func do_summon(banner_data: BannerData, count: int, luck := 0) -> void:
	var results := Game.summon(banner_data, count, luck)
	if results.is_empty():
		toast("Not enough %s" % ("gold" if banner_data.currency == 0 else "gems"))
		return
	if not Options.on("hide_summons"):
		summon_screen.play(results, self)
		return
	var secrets := results.filter(func(r): return r["data"].rarity >= Rarity.SECRET)
	if not secrets.is_empty():
		summon_screen.play(secrets, self, "SECRET PULLED!")
	var parts: Array[String] = []
	for r in Rarity.NAMES.size():
		var n := results.filter(func(x): return x["data"].rarity == r).size()
		if n > 0:
			parts.append("%s %d" % [Rarity.name_of(r), n])
	toast("Summoned:  %s" % "   ".join(parts), UIKit.GOLD)


func _on_wave_started(w: int, boss: bool) -> void:
	_refresh_top()
	if battle.mode == Battle.Mode.DAILY_BOSS:
		banner("DAILY BOSS", Color(1.0, 0.45, 0.2), 1.4)
		shake(0.5)
	elif battle.mode == Battle.Mode.BOSS_RUSH:
		banner("BOSS %d / %d" % [battle.rush_index + 1, Modes.RUSH_BOSSES], Color(1.0, 0.35, 0.3), 1.4)
		shake(0.5)
	elif battle.mode == Battle.Mode.STORY:
		if boss:
			banner("BOSS", Color(1.0, 0.35, 0.3), 1.4)
			shake(0.5)
		elif battle.story_round == 0:
			banner("%s\n%s" % [_story_label(), Story.stage_data(Story.chapter, Story.stage).display_name], Color.WHITE, 1.2)
	elif battle.mode == Battle.Mode.TOWER and (boss or Options.on("wave_banners")):
		banner("Floor %d%s" % [Modes.tower_floor, "  BOSS" if boss else ""], Color(0.75, 0.7, 1.0), 1.0)
	elif boss and battle.mode == Battle.Mode.WAVES:
		banner("BOSS WAVE %d" % w, Color(1.0, 0.45, 0.2), 1.4)
		shake(0.5)
	elif battle.mode == Battle.Mode.WAVES and Options.on("wave_banners"):
		banner("Wave %d" % w, Color.WHITE, 0.6)


func _on_wave_cleared(w: int, reward: int) -> void:
	toast("Wave cleared  +%s gold  +%d %s Fragments" % [UIKit.fmt(reward), Game.wave_fragments(w % Battle.BOSS_EVERY == 0), Content.world_for_wave(w).display_name])


func _on_team_wiped(w: int) -> void:
	banner("Defeated", Color(1.0, 0.3, 0.35), 1.0)
	toast("You reached wave %d. Starting over from wave 1. Summon, level up or gear up to get further." % w)


# --- Tower and daily boss -----------------------------------------------------------

## Top-centre box shown outside the normal waves, with a way back.
func _build_mode_box() -> void:
	_mode_box = UIKit.panel(UIKit.BG, UIKit.GOLD, 12)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_mode_box.add_child(row)
	_mode_label = UIKit.label("", 26, Color.WHITE, 6)
	row.add_child(_mode_label)
	_story_auto_btn = UIKit.button("", Color(0.25, 0.55, 0.7), 20)
	_story_auto_btn.pressed.connect(Story.cycle_auto)
	row.add_child(_story_auto_btn)
	var leave := UIKit.button("Leave", Color(0.6, 0.3, 0.35), 20)
	leave.pressed.connect(func(): battle.start_mode(Battle.Mode.WAVES))
	row.add_child(leave)
	_root.add_child(_mode_box)
	UIKit.place(_mode_box, 0.5, 0.0, 0, 206)
	_mode_box.hide()


func _on_mode_changed() -> void:
	_mode_box.visible = battle.mode != Battle.Mode.WAVES
	_story_auto_btn.visible = battle.mode == Battle.Mode.STORY
	if _reopen_story and battle.mode == Battle.Mode.WAVES and not menu_open():
		story_panel.open_panel()
	_reopen_story = false


func _update_mode_box() -> void:
	if not _mode_box.visible:
		return
	if battle.mode == Battle.Mode.TOWER:
		_mode_label.text = "Challenge Tower   Floor %d" % Modes.tower_floor
	elif battle.mode == Battle.Mode.BOSS_RUSH:
		var shown := mini(battle.rush_index + 1, Modes.RUSH_BOSSES)
		_mode_label.text = "Boss Rush   Boss %d/%d   Angrier in %ds   +%d cores" % [shown, Modes.RUSH_BOSSES, maxi(0, ceili(battle.enrage_in)), battle.rush_cores]
	elif battle.mode == Battle.Mode.STORY:
		_mode_label.text = "Story %s   Group %d/%d   %ds" % [_story_label(), battle.story_round + 1, Story.ROUNDS, int(battle.story_time)]
	else:
		_mode_label.text = "Daily Boss   %ds left   %s damage" % [maxi(0, ceili(battle.time_left)), UIKit.fmt(battle.daily_boss_damage())]


func _story_label() -> String:
	return Story.stage_label(Story.difficulty, Story.chapter, Story.stage)


func _refresh_story_auto() -> void:
	_story_auto_btn.text = "Auto: %s" % Story.AUTO_NAMES[Story.auto]


func _on_story_ended(won: bool, label: String, result: Dictionary, goes_on: bool) -> void:
	_reopen_story = not goes_on and Story.auto == Story.Auto.OFF
	if not won:
		banner("Defeated", Color(1.0, 0.3, 0.35), 1.0)
		_add_toast("Stage %s stands. Level up or gear up and try again." % label, Color.WHITE)
		return
	banner("STAGE %s CLEARED\n%d of %d stars" % [label.to_upper(), result["stars"], Story.MAX_STARS], UIKit.GOLD, 1.2)
	var prizes: Array = result["prizes"]
	_add_toast(", ".join(prizes), UIKit.GOLD)
	Sfx.play("coin")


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
	toast("You earned %d Forge Cores. Spend them in Heroes, under Gear." % cores, UIKit.GOLD)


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
	_offline_popup = dim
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
	UIKit.place(_auto_box, 0.5, 0.0, 0, 260)
	_auto_box.hide()


## Keeps doing x10 summons on `b` until stopped, out of currency, or a Secret shows up.
func start_auto_summon(b: BannerData, luck := 0) -> void:
	if _auto_banner != null:
		return
	_auto_banner = b
	_auto_tally = {"pulls": 0, "tokens": 0, "sold": 0, "rarity": [0, 0, 0, 0, 0]}
	_auto_box.show()
	var secret: Dictionary = {}
	while _auto_banner == b:
		var results := Game.summon(b, 10, luck)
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
