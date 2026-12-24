extends TestCase
## Starts the whole game and opens every menu. Any Godot error fails the test.

## The names that HUD.open_panel() knows.
const PANELS := ["team", "gear", "sigils", "awaken", "summon", "index", "settings", "settings-text", "settings-effects",
	"settings-sound", "settings-game", "craft", "daily", "achievements", "modes", "story", "expeditions", "pets", "eggs",
	"trinkets", "bag", "kitchen", "shop"]

var main: Node


func test_menus_open_for_a_new_player() -> void:
	await _open_every_menu()


func test_menus_open_for_a_late_player() -> void:
	make_rich()
	Game.wave = 80
	Game.best_wave = 80
	for f in Content.fighters.values():
		Game._add_to_roster(f.id)
	Game.equip_best_team()
	for rarity in Rarity.NAMES.size():
		for slot in Game.GEAR_SLOTS.size():
			add_gear(mini(rarity, Game.GEAR_TOP_RARITY), slot)
	for slot in Game.GEAR_SLOTS.size():
		Game.equip(starter()["uid"], add_gear(Rarity.MYTHIC, slot)["uid"])
	Sigils.tokens = 20
	Sigils.roll(starter()["uid"])
	Modes.eggs = 40
	for i in 30:
		Modes.hatch()
	Modes.open_capsules(10)
	Modes.send(0, Content.expeditions[0].id, Modes.idle_fighters()[0]["uid"])
	for i in 50:
		Bag.on_wave_won(true)
	Modes.check_boss_day()
	Story.stage_won(1.0, 0, 0)
	await _open_every_menu()


func _open_every_menu() -> void:
	_start_game()
	await wait(0.2)
	for panel in PANELS:
		main.hud.open_panel(panel)
		await wait(0.05)
		check(main.hud.menu_open(), "the '%s' menu opens" % panel)
		for menu in main.hud._root.get_children():
			if menu is Modal and menu.visible:
				menu.close_panel()
		await wait(0.02)
		check(not main.hud.menu_open(), "the '%s' menu closes" % panel)


## Rebuilding every card on each change made these pages slow with many heroes.
func test_sigil_and_awaken_pages_keep_their_tiles() -> void:
	for rarity in [Rarity.LEGENDARY, Rarity.MYTHIC]:
		for i in 3:
			add_hero(rarity, i)
	Sigils.tokens = 10
	_start_game()
	await wait(0.2)
	var panel: HeroesPanel = main.hud.heroes_panel
	var hero: Dictionary = Game.roster[1]
	for tab_name in ["Sigils", "Awaken"]:
		panel.open_tab(tab_name)
		panel.select(starter()["uid"])
		var page: Control = panel._pages[tab_name]
		var grid: Container = page._grid if tab_name == "Sigils" else page._list
		await wait(0.05)
		var before := grid.get_children()
		check(before.size() >= 6, "%s: the heroes are listed" % tab_name)
		Game.add_gold(5)
		hero["level"] = int(hero["level"]) + 1
		Game.roster_changed.emit()
		await wait(0.05)
		var kept := grid.get_children().filter(func(tile): return before.has(tile))
		equal(kept.size(), before.size() - 1, "%s: tiles kept when one hero changes" % tab_name)
		equal(grid.get_child_count(), before.size(), "%s: tiles shown" % tab_name)


func test_sigil_page_shows_a_new_sigil_and_the_odds() -> void:
	Sigils.tokens = 1
	_start_game()
	await wait(0.2)
	var panel: HeroesPanel = main.hud.heroes_panel
	panel.open_tab("Sigils")
	var page: SigilTab = panel._pages["Sigils"]
	await wait(0.05)
	var card := page._grid.get_child(0)
	Sigils.roll(starter()["uid"])
	await wait(0.05)
	check(page._grid.get_child(0) != card, "the card is redrawn with its new sigil")
	page._show_odds = true
	page.refresh()
	await wait(0.05)
	equal(page._grid.get_child_count(), Content.sigils.size(), "sigils in the odds list")
	page._show_odds = false
	page.refresh()
	await wait(0.05)
	equal(page._grid.get_child_count(), Game.roster.size(), "heroes after hiding the odds")


func test_summoning_from_the_menu() -> void:
	make_rich()
	_start_game()
	await wait(0.2)
	var owned := Game.roster.size()
	main.hud.do_summon(Content.banners[0], 10)
	await wait(1.0)
	equal(Game.roster.size(), owned + 10, "heroes after a x10 summon")


# --- Ultimates and pausing while the player does something else ---------------------------

## Starts the game with this hero alone against enemies that survive everything.
func _start_with(id: String) -> void:
	Game.set_slot(0, Game._add_to_roster(id)["uid"])
	_start_game()
	await wait(0.2)
	for foe in main.battle.enemies:
		foe.max_hp = 1e12
		foe.hp = 1e12


func _fire() -> void:
	await wait(0.05)  # the game looks once a frame whether a menu is open
	var hero: Fighter = main.battle.team[0]
	await wait_until(func(): return not hero._ulting, 5.0)  # the one before is over
	hero.energy = Fighter.ENERGY_MAX
	check(main.battle.trigger_slot(0), "the ultimate fires")


func _check_background(what: String) -> void:
	equal(main.battle.scene, null, "%s: cutscene" % what)
	check(not main._cinematic_busy, "%s: the camera stays" % what)
	check(not main.hud._cutin._band.visible, "%s: no name banner" % what)
	equal(main.hud._flash_rect.color.a, 0.0, "%s: flash" % what)


func _hero(with_scene: bool) -> FighterData:
	return Content.fighters.values().filter(func(f): return (f.ultimate_scene > 0) == with_scene)[0]


func test_ultimates_stay_behind_menus_and_summons() -> void:
	make_rich()
	Game.settings["ult_scenes"] = 2
	for with_scene in [true, false]:
		await _start_with(_hero(with_scene).id)
		main.hud.summon_menu.open_panel()
		await _fire()
		_check_background("in a menu")
		await wait(0.1)
		_check_background("in a menu, later")
		main.hud.summon_menu.close_panel()
		main.hud.summon_screen.show()
		await _fire()
		_check_background("while summoning")
		main.hud.summon_screen.hide()
		main.hud._auto_banner = Content.banners[0]
		await _fire()
		_check_background("during Auto Summon")
		main.hud._auto_banner = null
		main.queue_free()
		await wait(0.1)


func test_opening_a_menu_ends_the_show() -> void:
	Game.settings["ult_scenes"] = 2
	for with_scene in [true, false]:
		await _start_with(_hero(with_scene).id)
		await _fire()
		await wait(0.05)
		check(main.battle.scene != null or main._cinematic_busy, "the ultimate is shown")
		main.hud.settings_panel.open_panel()
		await get_tree().process_frame
		await get_tree().process_frame
		_check_background("a menu opened")
		near(main.hud._root.modulate.a, 1.0, "the menu is fully visible")
		near(main.sun.light_energy, main.SUN_ENERGY, "the lights are back on")
		main.queue_free()
		await wait(0.1)


func test_cutscenes_can_be_turned_off() -> void:
	Game.settings["ult_scenes"] = 2
	Game.settings["ult_camera"] = false
	for with_scene in [true, false]:
		await _start_with(_hero(with_scene).id)
		await _fire()
		_check_background("turned off")
		main.queue_free()
		await wait(0.1)


func test_pause_holds_while_summoning() -> void:
	make_rich()
	_start_game()
	await wait(0.2)
	main.hud.toggle_pause()
	main.hud.do_summon(Content.banners[0], 1)
	var end := Time.get_ticks_msec() + 15000
	while not main.hud.summon_screen._continue_btn.visible and Time.get_ticks_msec() < end:
		await get_tree().process_frame
		equal(Engine.time_scale, 0.0, "fight speed while summoning")
	check(main.hud.summon_screen._continue_btn.visible, "the summon plays to the end")
	main.hud.summon_screen._close()
	await get_tree().process_frame
	equal(Engine.time_scale, 0.0, "fight speed afterwards")
	main.hud.toggle_pause()
	await get_tree().process_frame
	check(Engine.time_scale > 0.0, "Resume starts the fight again")


func _start_game() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
