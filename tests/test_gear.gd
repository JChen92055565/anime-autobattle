extends TestCase
## Gear: wearing, upgrading, reforging, salvaging, crafting and drops.


func test_worn_gear_makes_a_hero_stronger() -> void:
	var e := starter()
	var before := Game.combat_stats(e)
	Game.equip(e["uid"], add_gear()["uid"])
	check(Game.combat_stats(e) != before, "gear changes the stats")
	Game.unequip(e["uid"], 0)
	equal(Game.combat_stats(e), before, "stats after taking it off")


func test_an_item_is_worn_by_one_hero() -> void:
	var first := starter()
	var second := add_hero(Rarity.RARE, 1)
	var it := add_gear()
	Game.equip(first["uid"], it["uid"])
	Game.equip(second["uid"], it["uid"])
	equal(first["gear"][0], -1, "slot of the first hero")
	equal(Game.equipped_by(it["uid"]), second["uid"], "who wears it")


func test_gear_goes_into_its_own_slot() -> void:
	for slot in Game.GEAR_SLOTS.size():
		var it := add_gear(Rarity.RARE, slot)
		Game.equip(starter()["uid"], it["uid"])
		equal(starter()["gear"][slot], it["uid"], "%s slot" % Game.GEAR_SLOTS[slot])


func test_better_rolls_and_rarities_are_stronger() -> void:
	var it := add_gear()
	it["roll"] = 0.0
	var worst := Game.item_power(it)
	it["roll"] = 1.0
	var best := Game.item_power(it)
	check(best > worst, "a perfect roll beats the worst one")
	it["rarity"] = Rarity.EPIC
	check(Game.item_power(it) > best, "a higher rarity beats a lower one")


func test_upgrading_with_cores_then_copies() -> void:
	var it := add_gear(Game.UPGRADE_MIN_RARITY)
	check(not Game.upgrade_gear(it["uid"]), "no upgrade without Forge Cores")
	for level in range(1, Game.UPGRADE_CORES_MAX + 1):
		var power := Game.item_power(it)
		Game.forge_cores = Game.upgrade_cost(it)
		check(Game.upgrade_gear(it["uid"]), "upgrade to +%d with exactly enough cores" % level)
		equal(Game.forge_cores, 0, "cores left at +%d" % level)
		check(Game.item_power(it) > power, "+%d is stronger" % level)
	Game.forge_cores = 9999
	check(not Game.upgrade_gear(it["uid"]), "the next upgrade needs a copy, not cores")
	for level in range(Game.UPGRADE_CORES_MAX + 1, Game.UPGRADE_MAX + 1):
		var copy := add_gear(Game.UPGRADE_MIN_RARITY)
		check(Game.upgrade_gear(it["uid"]), "upgrade to +%d with a copy" % level)
		check(Game.item(copy["uid"]).is_empty(), "the copy is used up")
	add_gear(Game.UPGRADE_MIN_RARITY)
	check(not Game.upgrade_gear(it["uid"]), "no upgrade past +%d" % Game.UPGRADE_MAX)


func test_common_gear_cannot_be_upgraded() -> void:
	Game.forge_cores = 9999
	check(not Game.upgrade_gear(add_gear(Game.UPGRADE_MIN_RARITY - 1)["uid"]), "too common to upgrade")


## Upgrades must never eat gear that is in use.
func test_upgrades_only_use_up_spare_copies() -> void:
	var it := add_gear(Rarity.LEGENDARY)
	it["plus"] = Game.UPGRADE_CORES_MAX
	var worn := add_gear(Rarity.LEGENDARY)
	Game.equip(starter()["uid"], worn["uid"])
	add_gear(Rarity.LEGENDARY)["plus"] = 1
	add_gear(Rarity.MYTHIC)
	add_gear(Rarity.LEGENDARY, 1)
	check(Game.spare_gear_copies(it).is_empty(), "worn, upgraded and different gear isn't a spare copy")
	add_gear(Rarity.LEGENDARY)["roll"] = 0.9
	var worst := add_gear(Rarity.LEGENDARY)
	worst["roll"] = 0.1
	equal(Game.spare_gear_copies(it)[0]["uid"], worst["uid"], "the worst copy goes first")


func test_reforging_waits_for_an_answer() -> void:
	var it := add_gear()
	check(not Game.reforge(it["uid"]), "no reforging without ore")
	Bag.ore = Game.REFORGE_ORE[Rarity.RARE] * 2
	check(Game.reforge(it["uid"]), "reforge with enough ore")
	check(not Game.reforge(it["uid"]), "not again before answering")
	equal(Bag.ore, Game.REFORGE_ORE[Rarity.RARE], "ore left")
	Game.answer_reforge(it["uid"], false)
	equal(it["roll"], 0.5, "roll after keeping the old one")
	Game.reforge(it["uid"])
	var offer: float = it["offer"]
	Game.answer_reforge(it["uid"], true)
	equal(it["roll"], offer, "roll after taking the new one")
	check(not it.has("offer"), "the offer is gone")


func test_grades_follow_the_roll() -> void:
	equal(Game.GRADES.size(), Game.GRADE_FROM.size(), "one limit per grade")
	equal(Game.grade_index(1.0), 0, "grade of a perfect roll")
	equal(Game.grade_index(0.0), Game.GRADES.size() - 1, "grade of the worst roll")


func test_salvaging_pays_what_it_shows() -> void:
	Game.gold = 0
	Game.gems = 0
	var items := [add_gear(), add_gear(Rarity.EPIC), add_gear(Rarity.MYTHIC)]
	var worth := Game.salvage_worth(items)
	equal(Game.salvage(items.map(func(it): return it["uid"])), worth, "what salvaging gave")
	equal({"gold": Game.gold, "ore": Bag.ore, "gems": Game.gems}, worth, "what the player has now")
	check(Game.inventory.is_empty(), "the gear is gone")


func test_worn_gear_is_not_salvaged() -> void:
	var it := add_gear()
	Game.equip(starter()["uid"], it["uid"])
	equal(Game.salvage([it["uid"]])["gold"], 0, "gold from worn gear")
	check(not Game.item(it["uid"]).is_empty(), "worn gear stays")


func test_auto_salvage_takes_only_chosen_boxes() -> void:
	for grade in Game.GRADES.size():
		Game.toggle_salvage_box(Rarity.RARE, grade)
	var base: GearData = Content.gear.values()[0]
	Game.drop_gear(base, Rarity.RARE)
	check(Game.inventory.is_empty(), "a chosen drop is salvaged")
	equal(Bag.ore, Game.SALVAGE_ORE[Rarity.RARE], "and gives its ore")
	Game.drop_gear(base, Rarity.EPIC)
	equal(Game.inventory.size(), 1, "other drops are kept")


func test_crafting() -> void:
	var gear_id: String = Content.gear.keys()[0]
	for world in Content.worlds:
		for rarity in Rarity.NAMES.size():
			Game.fragments[world.id] = Game.CRAFT_COST[rarity] - 1
			check(Game.craft_gear(world, gear_id, rarity).is_empty(), "one fragment short: no gear")
			Game.fragments[world.id] += 1
			var it := Game.craft_gear(world, gear_id, rarity)
			equal(not it.is_empty(), rarity <= mini(world.craft_rarity, Game.GEAR_TOP_RARITY), "%s can craft %s" % [world.id, Rarity.NAMES[rarity]])
			if not it.is_empty():
				equal(it["rarity"], rarity, "rarity of the crafted gear")
				equal(Game.fragments_of(world), 0, "fragments left")


func test_boss_drops() -> void:
	for i in 300:
		var rarity: int = Game.roll_boss_gear()["rarity"]
		check(rarity >= Rarity.EPIC and rarity <= Game.GEAR_TOP_RARITY, "a boss dropped %s gear" % Rarity.name_of(rarity))
	Modes.boss_wins_without_top = Game.TOP_DROP_PITY - 1
	equal(Game.roll_boss_gear()["rarity"], Game.GEAR_TOP_RARITY, "guaranteed drop after enough boss wins")
	equal(Modes.boss_wins_without_top, 0, "the counter starts over")


func test_abilities_need_the_rarity() -> void:
	for g in Content.gear.values():
		if g.ability == null:
			continue
		check(Game.has_ability({"id": g.id, "rarity": GearData.ABILITY_RARITY}), "%s has its ability" % g.id)
		check(not Game.has_ability({"id": g.id, "rarity": GearData.ABILITY_RARITY - 1}), "%s is too common for its ability" % g.id)
