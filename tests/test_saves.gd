extends TestCase
## Saving and loading, and saves from older versions of the game.
## tests/saves/ holds real saves from earlier versions. See docs/TESTING.md for when
## to add one.

const OLD_SAVES := "res://tests/saves"
## Autoloads whose progress is saved.
const SAVED := ["Game", "Rewards", "Modes", "Story", "Bag", "Sigils"]
## Variables that are meant to be forgotten when the game closes.
const NOT_SAVED := ["offline_gold_earned", "offline_seconds", "loaded_backup"]


func test_progress_survives_save_and_load() -> void:
	_play_a_bit()
	var before := _everything()
	Game.save_game()
	Game._new_game()
	Game.load_game()
	_compare(_everything(), before, "")


## Catches a new number that somebody forgot to put in save_game() or to_save().
func test_every_number_is_saved() -> void:
	for autoload in SAVED:
		var node := get_node("/root/" + autoload)
		for key in _variables(node):
			if typeof(node.get(key)) != TYPE_INT:
				continue
			Game._new_game()
			var value: int = node.get(key) + 1
			node.set(key, value)
			Game.save_game()
			Game._new_game()
			Game.load_game()
			equal(node.get(key), value, "%s.%s after save and load (forgot to save it?)" % [autoload, key])


## A bit of everything, so there is something to lose.
func _play_a_bit() -> void:
	make_rich()
	for banner in Content.banners:
		Game.summon(banner, 20)
	Game.equip_best_team()
	var e := starter()
	Game.level_up(e["uid"])
	Game.add_xp(e["uid"], 0.25)
	Game.toggle_fav(e["uid"])
	for slot in Game.GEAR_SLOTS.size():
		Game.equip(e["uid"], add_gear(Rarity.LEGENDARY, slot)["uid"])
	Game.forge_cores = 50
	Game.upgrade_gear(e["gear"][0])
	Bag.add_ore(500)
	Game.reforge(e["gear"][1])
	var legendary := add_hero(Rarity.LEGENDARY)
	legendary["level"] = Game.AWAKEN_LEVEL
	Game.awaken(legendary["uid"])
	Game.switch_team(2)
	Game.unequip(e["uid"], 0)
	for i in 30:
		Game.on_wave_cleared(100, Game.wave % Battle.BOSS_EVERY == 0)
	Sigils.tokens = 40
	Sigils.toggle_skip(Rarity.EPIC)
	for i in 30:
		Sigils.roll(e["uid"])
	Modes.eggs = 30
	for i in 25:
		Modes.hatch()
	Modes.open_capsules(5)
	Modes.wear_trinket(Modes.active_pet, Modes.trinkets.keys()[0])
	Modes.send(1, Content.expeditions[0].id, Modes.idle_fighters()[0]["uid"])
	Modes.tower_floor_cleared()
	Modes.check_boss_day()
	Modes.daily_boss_finished(12345)
	Modes.rush_boss_beaten(0)
	Story.stage_won(12.5, 0, 100)
	Story.cycle_auto()
	Bag.foods[Content.foods.keys()[0]] = 2
	Bag.eat(Content.foods.keys()[0])
	Bag.add_scroll("small")
	Rewards.claim_daily()
	Rewards.used_codes.append("SOMECODE")
	Game.set_setting("volume", 0.25)
	Game.toggle_auto_sell(Rarity.RARE)
	Game.toggle_salvage_box(Rarity.RARE, 0)


## Every saved autoload's variables: "Game.gold" -> value.
func _everything() -> Dictionary:
	var out := {}
	for autoload in SAVED:
		var node := get_node("/root/" + autoload)
		for key in _variables(node):
			var value = node.get(key)
			out["%s.%s" % [autoload, key]] = value.duplicate(true) if value is Array or value is Dictionary else value
	return out


## Names starting with _ are private helpers, not progress.
func _variables(node: Node) -> Array[String]:
	var out: Array[String] = []
	for p in node.get_script().get_script_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and not p["name"].begins_with("_") and not NOT_SAVED.has(p["name"]):
			out.append(p["name"])
	return out


## Looks inside lists and dictionaries, so the message names the exact value.
func _compare(got, wanted, path: String) -> void:
	if wanted is Dictionary and got is Dictionary:
		for key in wanted:
			check(got.has(key), "%s/%s is gone after loading" % [path, key])
			if got.has(key):
				_compare(got[key], wanted[key], "%s/%s" % [path, key])
	elif wanted is Array and got is Array:
		equal(got.size(), wanted.size(), path + " length")
		for i in mini(got.size(), wanted.size()):
			_compare(got[i], wanted[i], "%s/%d" % [path, i])
	elif wanted is float and (got is float or got is int):
		near(got, wanted, path)
	elif path.contains("Game.settings/") and wanted is int:
		equal(int(got), wanted, path)  # Options.num() accepts decimals
	elif path.ends_with("Game.next_uid"):
		check(got >= wanted, path + ": uids that were used would be given out again")
	else:
		check(typeof(got) == typeof(wanted) and got == wanted, "%s: expected %s, got %s" % [path, var_to_str(wanted), var_to_str(got)])


# --- Older saves ----------------------------------------------------------------------

func test_old_saves_keep_their_progress() -> void:
	for file in DirAccess.get_files_at(OLD_SAVES):
		if not file.ends_with(".json"):
			continue
		var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OLD_SAVES + "/" + file))
		_load_save(old)
		equal(Game.gold, int(old["gold"]), file + ": gold")
		equal(Game.wave, int(old["wave"]), file + ": wave")
		equal(Game.best_wave, int(old["best_wave"]), file + ": best wave")
		_check_heroes(old, file)
		_check_inventory(old, file)
		_check_still_playable(file)


func _load_save(data: Dictionary) -> void:
	data = data.duplicate(true)
	data["last_seen"] = 0.0  # no gold for being away
	_write_save(JSON.stringify(data))
	Game.load_game()


func _write_save(text: String) -> void:
	var f := FileAccess.open(Game._save_path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## Heroes whose file was removed or renamed since then are left out.
func _check_heroes(old: Dictionary, file: String) -> void:
	var known: Array = old["roster"].filter(func(r): return Content.fighters.has(r["id"]))
	if known.is_empty():
		return
	equal(Game.roster.size(), known.size(), file + ": heroes")
	for i in mini(known.size(), Game.roster.size()):
		var e: Dictionary = Game.roster[i]
		equal([e["id"], e["level"], e["stars"]], [known[i]["id"], int(known[i]["level"]), int(known[i].get("stars", 1))], "%s: hero %d" % [file, i])
	if known.size() < old["roster"].size():
		return
	# Version 1 stored places in the roster instead of uids.
	for slot in Game.TEAM_SIZE:
		var place := int(old["team"][slot])
		var wanted: int = Game.roster[place]["uid"] if int(old["version"]) == 1 and place != -1 else place
		equal(Game.team[slot], wanted, "%s: team slot %d" % [file, slot])


func _check_inventory(old: Dictionary, file: String) -> void:
	var known: Array = old.get("inventory", []).filter(func(it): return Content.gear.has(it["id"]))
	equal(Game.inventory.size(), known.size(), file + ": pieces of gear")


## The new systems work with what an old save had.
func _check_still_playable(file: String) -> void:
	var uids := {}
	for thing in Game.roster + Game.inventory:
		check(not uids.has(thing["uid"]), "%s: uid %d is used twice" % [file, thing["uid"]])
		uids[thing["uid"]] = true
		check(thing["uid"] < Game.next_uid, "%s: uid %d will be given out again" % [file, thing["uid"]])
	for e in Game.roster:
		check(Game.combat_stats(e)["hp"] > 0.0, "%s: %s has HP" % [file, e["id"]])
	check(Game.team.count(-1) < Game.TEAM_SIZE, file + ": someone is on the team")
	for i in Game.SAVED_TEAMS:
		Game.switch_team(i)
	Game.switch_team(0)
	var before := _everything()
	Game.save_game()
	Game.load_game()
	_compare(_everything(), before, file)


## A power cut while saving can leave half a file, or nothing at all.
func test_damaged_save_loads_the_backup() -> void:
	expect_errors()
	Game.gold = 111
	Game.save_game()
	Game.gold = 222
	Game.save_game()  # the first save is the backup now
	var good := FileAccess.get_file_as_string(Game._save_path)
	for text in ["", good.left(good.length() / 2), "not a save", "{}"]:
		_write_save(text)
		Game.load_game()
		equal(Game.gold, 111, "gold from the backup")
		check(Game.loaded_backup, "the game knows it loaded the backup")
	Game.load_game()
	equal(Game.gold, 111, "gold when the save is gone (the damaged one was moved away)")
	Game.gold = 333
	Game.save_game()
	Game.load_game()
	equal(Game.gold, 333, "gold after saving again")
	check(not Game.loaded_backup, "the save is whole again")
	_write_save("damaged again")
	Game.load_game()
	equal(Game.gold, 111, "the damaged file never became the backup")


func test_backup_is_not_renewed_on_every_save() -> void:
	for gold in [1, 2, 3, 4]:
		Game.gold = gold
		Game.save_game()
	equal(Game._read_file(Game._backup_path())["gold"], 1.0, "gold in the backup")
	equal(Game._read_file(Game._save_path)["gold"], 4.0, "gold in the save")


func test_wiping_the_save_wipes_the_backup() -> void:
	Game.gold = 5000
	Game.save_game()
	Game.save_game()
	Game.reset_save()
	Game.load_game()
	equal(Game.gold, Game.START_GOLD, "gold after wiping")


func test_broken_save_starts_a_new_game() -> void:
	expect_errors()  # Godot complains about the broken file
	for text in ["", "this is not a save {", "[1, 2, 3]", "{}"]:
		Game._delete_save()
		_write_save(text)
		Game.load_game()
		equal(Game.gold, Game.START_GOLD, "gold after loading '%s'" % text)
		check(starter().get("id", "") != "", "a hero is on the team after loading '%s'" % text)


func test_removed_content_is_skipped() -> void:
	var uid: int = starter()["uid"]
	Game.save_game()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Game._save_path))
	data["roster"].append({"uid": 500, "id": "no_such_hero", "level": 3})
	data["inventory"].append({"uid": 501, "id": "no_such_gear", "rarity": 1})
	data["team"] = [uid, 500, -1, -1]
	data["modes"]["pets"] = {"no_such_pet": 2}
	data["modes"]["active_pet"] = "no_such_pet"
	data["modes"]["trips"] = {"0": {"id": "no_such_trip", "uid": uid, "ends": 0}}
	data["bag"]["active_food"] = "no_such_food"
	_load_save(data)
	equal(Game.roster.size(), 1, "heroes")
	equal(Game.inventory.size(), 0, "gear")
	equal(Game.team, [uid, -1, -1, -1], "team")
	equal([Modes.pets.size(), Modes.active_pet, Modes.trips.size(), Bag.active_food], [0, "", 0, ""], "pets, active pet, trips, dish")


func test_broken_settings_are_repaired() -> void:
	Game.save_game()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Game._save_path))
	data["settings"]["quality"] = 99
	data["settings"]["effects"] = "lots"
	_load_save(data)
	var defaults := Options.defaults()
	equal(Options.num("quality"), defaults["quality"], "quality")
	equal(Options.num("effects"), defaults["effects"], "effects")


# --- Offline gold -----------------------------------------------------------------------

func test_offline_gold_has_a_limit() -> void:
	Game.best_wave = 20
	equal(_offline_gold(30.0), 0, "gold after half a minute")
	var hour := _offline_gold(3600.0)
	check(hour > 0, "an hour away gives gold")
	near(_offline_gold(7200.0), hour * 2, "gold for two hours", hour * 0.01 + 2)
	equal(_offline_gold(Game.OFFLINE_CAP_SECONDS * 10.0), _offline_gold(Game.OFFLINE_CAP_SECONDS), "gold past the limit")
	equal(_offline_gold(-5000.0), 0, "gold when the clock was turned back")


func _offline_gold(seconds_away: float) -> int:
	Game.gold = 0
	Game.offline_gold_earned = 0
	Game._apply_offline_earnings(Time.get_unix_time_from_system() - seconds_away)
	equal(Game.gold, Game.offline_gold_earned, "the gold shown is the gold given")
	return Game.gold
