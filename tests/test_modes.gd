extends TestCase
## Challenge tower, daily boss, Boss Rush, expeditions, pets and trinkets.
## The fights themselves are in test_battle.gd.


func test_modes_open_at_their_wave() -> void:
	for pair in [[Modes.tower_unlocked, Modes.TOWER_UNLOCK_WAVE], [Modes.daily_boss_unlocked, Modes.DAILY_BOSS_UNLOCK_WAVE], [Modes.rush_unlocked, Modes.RUSH_UNLOCK_WAVE]]:
		Game.best_wave = pair[1] - 1
		check(not pair[0].call(), "%s one wave too early" % pair[0].get_method())
		Game.best_wave = pair[1]
		check(pair[0].call(), "%s at its wave" % pair[0].get_method())


func test_tower_floor_pays_and_moves_up() -> void:
	var before := Game.gems
	var gift := Modes.tower_gift(1)
	Modes.tower_floor_cleared()
	equal(Modes.tower_floor, 2, "next floor")
	equal(Game.gems - before, gift.gems, "gems from the floor")
	for level in range(1, 101):
		check(not Rewards.gift_lines(Modes.tower_gift(level)).is_empty(), "floor %d gives something" % level)
		check(Modes.tower_wave(level + 1) > Modes.tower_wave(level), "floor %d is harder than the one below" % (level + 1))


func test_daily_boss_goals_pay_once() -> void:
	Game.best_wave = 30
	Modes.check_boss_day()
	equal(Modes.daily_boss_finished(0)["prizes"].size(), 0, "prizes for no damage")
	equal(Modes.daily_boss_finished(Modes.boss_goal(0))["prizes"].size(), 1, "prizes for the first goal")
	equal(Modes.daily_boss_finished(Modes.boss_goal(0))["prizes"].size(), 0, "prizes for the same goal again")
	var last := Modes.DAILY_BOSS_GOALS.size() - 1
	var result := Modes.daily_boss_finished(Modes.boss_goal(last))
	equal(result["prizes"].size(), last, "prizes for all the other goals")
	check(result["record"], "a new record")
	Modes.check_boss_day()
	equal(Modes.boss_goals_paid, last + 1, "goals paid, later the same day")
	Modes.boss_date = "2020-01-01"
	Modes.check_boss_day()
	equal(Modes.boss_goals_paid, 0, "goals paid on a new day")
	check(Modes.boss_record > 0, "the record stays")


func test_boss_rush_pays_cores_and_raises_the_rank() -> void:
	equal(Modes.RUSH_CORES.size(), Modes.RUSH_BOSSES, "one Forge Core prize per boss")
	var wanted := Modes.rush_clear_cores(1)
	for i in Modes.RUSH_BOSSES:
		wanted += Modes.RUSH_CORES[i]
		equal(Modes.rush_rank, 1, "rank before boss %d" % (i + 1))
		Modes.rush_boss_beaten(i)
	equal(Game.forge_cores, wanted, "Forge Cores")
	equal(Modes.rush_rank, 2, "rank after all bosses")
	equal(Game.inventory.size(), Modes.RUSH_BOSSES + 1, "gear from the bosses and the clear")


func test_expedition_there_and_back() -> void:
	var x: ExpeditionData = Content.expeditions[0]
	var e := add_hero(Rarity.RARE, 1)
	check(not Modes.send(0, x.id, starter()["uid"]), "team members can't go")
	check(Modes.send(0, x.id, e["uid"]), "send a hero")
	check(not Modes.send(1, x.id, e["uid"]), "a hero can't be in two places")
	Game.set_slot(1, e["uid"])
	equal(Game.team[1], -1, "a hero who is away can't join the team")
	equal(Modes.collect(0), "", "prize before the time is up")
	check(Modes.is_away(e["uid"]), "still away")
	Modes.trips[0]["ends"] = 0.0
	equal(Modes.trips_ready(), 1, "finished trips")
	var before := Game.gold + Game.gems
	check(Modes.collect(0) != "", "prize after the time is up")
	check(Game.gold + Game.gems > before or not Game.inventory.is_empty(), "the prize arrived")
	check(not Modes.is_away(e["uid"]), "the hero is home")
	equal(Modes.collect(0), "", "prize the second time")


func test_hatching() -> void:
	Modes.eggs = 200
	for i in 200:
		var pet := Modes.hatch()
		equal(Modes.pet_level(pet["key"]) > 0, true, "a hatched pet is yours")
	equal(Modes.eggs, 0, "eggs left")
	check(Modes.hatch().is_empty(), "nothing hatches without eggs")
	var total := Modes.pets.size()
	for key in Modes.pet_spares:
		total += Modes.spares_of(key)
	equal(total, 200, "pets and spare copies together")
	check(Modes.active_pet != "", "the first pet follows the team")


func test_fusing_and_selling_pets() -> void:
	var key: String = Content.pets.keys()[0]
	Modes.pets[key] = 1
	check(not Modes.fuse(key), "no fusing without a copy")
	Modes.pet_spares[key] = Modes.PET_MAX_LEVEL + 1  # two more than it needs
	equal(Modes.extra_spares(key), 2, "copies that aren't needed")
	var before := Game.gems
	equal(Modes.extras_worth(true), 2 * Modes.spare_gems(key), "gems for the extra copies")
	equal(Game.gems - before, 2 * Modes.spare_gems(key), "gems gained")
	var bonus := Modes.bonus_of(Modes.pet_of(key), 1)
	while Modes.fuse(key):
		pass
	equal(Modes.pet_level(key), Modes.PET_MAX_LEVEL, "level after fusing everything")
	equal(Modes.spares_of(key), 0, "copies left")
	check(Modes.bonus_of(Modes.pet_of(key), Modes.PET_MAX_LEVEL) != bonus, "levels raise the bonus")


func test_shiny_pets_are_their_own_pet() -> void:
	var id: String = Content.pets.keys()[0]
	var shiny := id + Modes.SHINY_MARK
	Modes.pets[shiny] = 1
	equal(Modes.pet_of(shiny), Content.pets[id], "the pet behind a shiny one")
	equal(Modes.pet_level(id), 0, "level of the normal one")
	check(Modes.spare_gems(shiny) > Modes.spare_gems(id), "shiny copies sell for more")


func test_trinkets() -> void:
	Game.gems = Modes.CAPSULE_GEMS * 10 - 1
	check(Modes.open_capsules(10).is_empty(), "one gem short: no capsules")
	Game.gems += 1
	equal(Modes.open_capsules(10).size(), 10, "trinkets from ten capsules")
	equal(Game.gems, 0, "gems left")
	var first: String = Content.pets.keys()[0]
	var second: String = Content.pets.keys()[1]
	Modes.pets = {first: 1, second: 1}
	Modes.active_pet = first
	var id: String = Content.trinkets.keys()[0]
	Modes.trinkets = {id: 1}
	var before: float = Modes.pet_bonus()["atk"]
	Modes.wear_trinket(first, id)
	check(Modes.pet_bonus()["atk"] > before, "a trinket raises the bonus")
	Modes.wear_trinket(second, id)
	equal(Modes.trinket_of(second), null, "one trinket can't be worn by two pets")
	Modes.wear_trinket(first, "")
	equal(Modes.free_trinkets(id), 1, "free trinkets after taking it off")
