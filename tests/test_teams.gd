extends TestCase
## The team, the four saved teams and trait bonuses.


func test_moving_a_hero_swaps_slots() -> void:
	var first := starter()
	var second := add_hero(Rarity.RARE, 1)
	Game.set_slot(1, second["uid"])
	Game.set_slot(0, second["uid"])
	equal(Game.team, [second["uid"], first["uid"], -1, -1], "team after the swap")


func test_the_last_hero_stays() -> void:
	Game.clear_slot(0)
	check(Game.team[0] != -1, "the team is never empty")


func test_best_team_has_no_copies() -> void:
	for i in 6:
		add_hero(Rarity.MYTHIC, 0)
	for i in 3:
		add_hero(Rarity.RARE, i)
	Game.equip_best_team()
	var ids := {}
	for e in Game.team_entries():
		check(e != null, "every slot is filled")
		if e != null:
			ids[e["id"]] = true
	equal(ids.size(), Game.TEAM_SIZE, "different heroes on the team")
	equal(Game.entry(Game.team[0])["id"], any_fighter(Rarity.MYTHIC).id, "the strongest comes first")


func test_saved_teams_remember_heroes_and_gear() -> void:
	var first := starter()
	var second := add_hero(Rarity.RARE, 1)
	var it := add_gear()
	Game.equip(first["uid"], it["uid"])
	Game.switch_team(1)
	equal(first["gear"][0], it["uid"], "a new team starts as a copy, gear included")
	Game.set_slot(0, second["uid"])
	Game.equip(second["uid"], it["uid"])
	Game.switch_team(0)
	equal(Game.team[0], first["uid"], "team 1 has its hero back")
	equal(first["gear"][0], it["uid"], "team 1 has its gear back")
	equal(second["gear"][0], -1, "the item isn't worn twice")
	Game.switch_team(1)
	equal(Game.team[0], second["uid"], "team 2 has its hero back")
	equal(second["gear"][0], it["uid"], "team 2 has its gear back")


func test_a_sold_hero_leaves_every_saved_team() -> void:
	var sold := add_hero(Rarity.RARE, 1)
	Game.set_slot(1, sold["uid"])
	Game.switch_team(1)
	Game.clear_slot(1)
	Game.sell(sold["uid"])
	Game.switch_team(0)
	equal(Game.team[1], -1, "slot of the sold hero")
	check(Game.team[0] != -1, "the other hero is still there")


func test_gear_of_another_team_is_not_salvaged() -> void:
	var it := add_gear()
	Game.equip(starter()["uid"], it["uid"])
	Game.switch_team(1)
	Game.unequip(starter()["uid"], 0)
	check(not Game.can_salvage(it), "gear that team 1 uses is safe")
	Game.salvage([it["uid"]])
	check(not Game.item(it["uid"]).is_empty(), "and salvaging skips it")


func test_traits_need_enough_heroes() -> void:
	for t in Content.traits.values():
		var need: int = t.thresholds[0]
		var members := Content.fighters.values().filter(func(f): return f.tags.has(t.tag))
		if members.size() < need or need > Game.TEAM_SIZE:
			continue
		Game.team = [-1, -1, -1, -1]
		for i in need:
			equal(_tier_of(t), -1, "%s with %d heroes" % [t.tag, i])
			Game.set_slot(i, Game._add_to_roster(members[i].id)["uid"])
		check(_tier_of(t) >= 0, "%s works with %d heroes" % [t.tag, need])


func _tier_of(t: TraitData) -> int:
	for active in Game.active_traits():
		if active["trait"] == t:
			return active["tier"]
	return -1
