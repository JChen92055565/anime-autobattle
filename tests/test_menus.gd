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


func test_summoning_from_the_menu() -> void:
	make_rich()
	_start_game()
	await wait(0.2)
	var owned := Game.roster.size()
	main.hud.do_summon(Content.banners[0], 10)
	await wait(1.0)
	equal(Game.roster.size(), owned + 10, "heroes after a x10 summon")


func _start_game() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
