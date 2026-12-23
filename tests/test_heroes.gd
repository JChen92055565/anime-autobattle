extends TestCase
## Heroes: levels, XP, stars, awakening, selling and what protects them.


func test_level_up() -> void:
	var e := starter()
	var before := Game.combat_stats(e)
	var cost := Game.level_up_cost(e)
	Game.gold = cost
	check(Game.level_up(e["uid"]), "level up with exactly enough gold")
	equal(e["level"], 2, "level")
	equal(Game.gold, 0, "gold left")
	var after := Game.combat_stats(e)
	check(after["hp"] > before["hp"] and after["atk"] > before["atk"], "a level gives HP and ATK")
	check(Game.level_up_cost(e) > cost, "the next level costs more")
	check(not Game.level_up(e["uid"]), "no level up without gold")
	equal(e["level"], 2, "level after a failed level up")


func test_xp_fills_levels() -> void:
	var e := starter()
	var full := Game.level_up_cost(e)
	Game.add_xp(e["uid"], 0.5)
	equal(e["level"], 1, "level after half a level of XP")
	near(Game.level_up_cost(e), full * 0.5, "price with half the XP", 1.0)
	Game.add_xp(e["uid"], 0.5)
	equal(e["level"], 2, "level after two halves")
	near(e["xp"], 0.0, "XP left over")
	for i in 10:
		Game.add_xp(e["uid"], 0.1)
	equal(e["level"], 3, "level after ten times a tenth")
	Game.add_xp(e["uid"], 2.0)
	equal(e["level"], 5, "level after two levels at once")


func test_star_up_uses_the_lowest_copy() -> void:
	var e := add_hero()
	var high := add_copy(e)
	high["level"] = 9
	var low := add_copy(e)
	var hp: float = Game.base_stats(e)["hp"]
	check(Game.star_up(e["uid"]), "star up with copies")
	equal(e["stars"], 2, "stars")
	check(Game.entry(low["uid"]).is_empty(), "the lowest copy is used up")
	check(not Game.entry(high["uid"]).is_empty(), "the levelled copy stays")
	check(Game.base_stats(e)["hp"] > hp, "a star gives HP")


func test_star_up_stops_at_the_maximum() -> void:
	var e := add_hero()
	e["stars"] = Game.MAX_STARS
	var copy := add_copy(e)
	check(not Game.star_up(e["uid"]), "no star past the maximum")
	check(not Game.entry(copy["uid"]).is_empty(), "the copy isn't used up")


## Star ups must never eat a hero the player cares about.
func test_star_up_never_uses_protected_heroes() -> void:
	var e := add_hero(Rarity.RARE, 1)
	var copy := add_copy(e)
	copy["fav"] = true
	check(Game.star_fodder(e).is_empty(), "a favorite is safe")
	copy["fav"] = false
	copy["awakened"] = true
	check(Game.star_fodder(e).is_empty(), "an awakened hero is safe")
	copy["awakened"] = false
	copy["sigil"] = Content.sigils.keys()[0]
	check(Game.star_fodder(e).is_empty(), "a hero with a sigil is safe")
	copy["sigil"] = ""
	Modes.send(0, Content.expeditions[0].id, copy["uid"])
	check(Game.star_fodder(e).is_empty(), "a hero on an expedition is safe")
	Modes.call_back(0)
	Game.set_slot(1, copy["uid"])
	check(Game.star_fodder(e).is_empty(), "a team member is safe")
	Game.switch_team(1)
	Game.clear_slot(1)
	check(Game.star_fodder(e).is_empty(), "a member of another saved team is safe")
	Game.switch_team(0)
	Game.clear_slot(1)
	Game.switch_team(1)
	check(not Game.star_fodder(e).is_empty(), "an ordinary copy can be used")


func test_awakening() -> void:
	var e := add_hero(Rarity.LEGENDARY)
	var price: int = Game.AWAKEN_GEMS[Rarity.LEGENDARY]
	Game.gems = price
	e["level"] = Game.AWAKEN_LEVEL - 1
	check(not Game.awaken(e["uid"]), "no awakening below the level")
	e["level"] = Game.AWAKEN_LEVEL
	var atk: float = Game.base_stats(e)["atk"]
	check(Game.awaken(e["uid"]), "awakening at the level with enough gems")
	equal(Game.gems, 0, "gems left")
	near(Game.base_stats(e)["atk"] / atk, 1.0 + Game.AWAKEN_BONUS, "ATK gained")
	Game.gems = price
	check(not Game.awaken(e["uid"]), "a hero awakens only once")
	equal(Game.gems, price, "gems after trying again")


func test_awakening_needs_the_rarity() -> void:
	make_rich()
	var e := add_hero(Game.AWAKEN_MIN_RARITY - 1)
	e["level"] = Game.AWAKEN_LEVEL
	check(not Game.awaken(e["uid"]), "too common to awaken")


func test_selling() -> void:
	var e := add_hero()
	var it := add_gear()
	Game.equip(e["uid"], it["uid"])
	Game.gold = Game.level_up_cost(e)
	var paid := Game.gold
	Game.level_up(e["uid"])
	var value := Game.sell_value(e)
	equal(value, Game.SELL_BASE[Rarity.RARE] + paid / 2, "value: base price plus half of what was paid")
	equal(Game.sell(e["uid"]), value, "gold from selling")
	equal(Game.gold, value, "gold")
	check(Game.entry(e["uid"]).is_empty(), "the hero is gone")
	check(not Game.item(it["uid"]).is_empty() and Game.equipped_by(it["uid"]) == -1, "its gear is back in the bag")


func test_what_cannot_be_sold() -> void:
	equal(Game.sell(starter()["uid"]), 0, "gold for the last hero")
	equal(Game.roster.size(), 1, "heroes left")
	var e := add_hero()
	Game.toggle_fav(e["uid"])
	equal(Game.sell(e["uid"]), 0, "gold for a favorite")
	Game.toggle_fav(e["uid"])
	Modes.send(0, Content.expeditions[0].id, e["uid"])
	equal(Game.sell(e["uid"]), 0, "gold for a hero on an expedition")
	equal(Game.sell(starter()["uid"]), 0, "gold for the last hero at home")


func test_selling_the_team_brings_in_someone_else() -> void:
	var other := add_hero(Rarity.RARE, 1)
	Game.sell(starter()["uid"])
	check(Game.team.has(other["uid"]), "the team is never empty")


func test_selling_spares_keeps_one_of_each() -> void:
	var e := add_hero(Rarity.RARE, 1)
	add_copy(e)
	add_copy(e)
	add_copy(starter())
	var levelled := add_copy(e)
	levelled["level"] = 5
	var legendary := add_hero(Rarity.LEGENDARY)
	var legendary_copy := add_copy(legendary)
	check(Game.sell_spares() > 0, "spares give gold")
	check(Game.owns(e["id"]) and Game.owns(starter()["id"]), "one of each hero is left")
	for kept in [levelled, legendary, legendary_copy]:
		check(not Game.entry(kept["uid"]).is_empty(), "%s (level %d) is kept" % [kept["id"], kept["level"]])
	equal(Game.sell_spares(), 0, "gold the second time")


func test_index_reward_is_paid_once() -> void:
	check(Game.claim_index_reward() == 0, "nothing to claim yet")
	for f in Content.fighters.values():
		if Game.unique_owned() < Game.INDEX_GOALS[0] and not Game.owns(f.id):
			Game._add_to_roster(f.id)
	var before := Game.gems
	equal(Game.claim_index_reward(), Game.INDEX_GEMS[0], "first reward")
	equal(Game.claim_index_reward(), 0, "same reward again")
	equal(Game.gems - before, Game.INDEX_GEMS[0], "gems gained")
