extends TestCase
## The bag (ore, XP scrolls, kitchen, drops from waves) and hero sigils.


func test_waves_give_their_drops() -> void:
	Bag.on_wave_won(false)
	equal(Bag.ore, Bag.ORE_PER_WAVE, "ore from a wave")
	Bag.on_wave_won(true)
	equal(Bag.ore, Bag.ORE_PER_WAVE + Bag.ORE_PER_BOSS, "ore after a boss")
	equal(Sigils.tokens, Bag.SIGIL_TOKENS_PER_BOSS, "Sigil Tokens from a boss")


func test_everything_can_drop() -> void:
	for i in 5000:
		Bag.on_wave_won(true)
	for size in Bag.SCROLLS:
		check(Bag.scroll_count(size) > 0, "a %s scroll drops" % size)
	for f in Content.foods.values():
		check(Bag.can_cook(f) > 0, "all ingredients of %s drop" % f.id)


func test_xp_scrolls() -> void:
	var e := starter()
	for size in Bag.SCROLLS:
		check(not Bag.use_scroll(e["uid"], size), "no %s scroll to use" % size)
		Bag.add_scroll(size)
		var before: float = e["level"] + e["xp"]
		check(Bag.use_scroll(e["uid"], size), "use a %s scroll" % size)
		near(e["level"] + e["xp"] - before, Bag.SCROLLS[size]["xp"], "levels from a %s scroll" % size)
		equal(Bag.scroll_count(size), 0, "%s scrolls left" % size)


func test_cooking_uses_the_ingredients() -> void:
	for f in Content.foods.values():
		check(not Bag.cook(f), "%s can't be cooked from nothing" % f.id)
		for i in f.ingredients.size():
			Bag.ingredients[f.ingredients[i]] = f.amounts[i] * 2
		equal(Bag.can_cook(f), 2, "%s: how many can be cooked" % f.id)
		check(not Bag.cook(f, 3), "%s: not more than that" % f.id)
		check(Bag.cook(f, 2), "cook %s twice" % f.id)
		equal(Bag.food_count(f.id), 2, "%s cooked" % f.id)
		equal(Bag.can_cook(f), 0, "%s: ingredients left" % f.id)


func test_eating_helps_the_team_for_a_while() -> void:
	var id: String = Content.foods.keys()[0]
	check(not Bag.eat(id), "nothing to eat")
	Bag.foods[id] = 99
	check(Bag.eat(id), "eat a dish")
	check(Bag.food_bonus().values().max() > 0.0, "it gives a bonus")
	for i in 20:
		Bag.eat(id)
	check(Bag.food_left <= Bag.FOOD_MAX_SECONDS, "more dishes don't last longer than the limit")
	check(Bag.food_count(id) > 0, "dishes past the limit aren't wasted")
	Bag._process(Bag.FOOD_MAX_SECONDS + 1.0)
	equal(Bag.active_food, "", "dish after its time is up")
	equal(Bag.food_bonus().values().max(), 0.0, "bonus after its time is up")


func test_first_sigil_goes_straight_on() -> void:
	var e := starter()
	check(Sigils.roll(e["uid"]).is_empty(), "no roll without tokens")
	Sigils.tokens = Sigils.TOKENS_PER_ROLL
	var before := Game.combat_stats(e)
	var result := Sigils.roll(e["uid"])
	equal(e["sigil"], result["sigil"].id, "the hero's sigil")
	equal(Sigils.tokens, 0, "tokens left")
	check(Game.combat_stats(e) != before, "it changes the hero's stats")


func test_a_new_sigil_waits_for_an_answer() -> void:
	var e := starter()
	var old := _wait_for_offer(e)
	check(not Sigils.can_roll(), "no new roll before answering")
	Sigils.answer(false)
	equal(e["sigil"], old, "sigil after keeping the old one")
	_wait_for_offer(e)
	var offered: String = Sigils.offer["id"]
	Sigils.answer(true)
	equal(e["sigil"], offered, "sigil after taking the new one")
	check(Sigils.offer.is_empty(), "the offer is gone")


## Rolls until a different sigil is offered. Returns the one the hero has.
func _wait_for_offer(e: Dictionary) -> String:
	Sigils.tokens = 1000
	while Sigils.offer.is_empty() and Sigils.can_roll():
		Sigils.roll(e["uid"])
	return e["sigil"]


func test_skipped_rarities_never_ask() -> void:
	var e := starter()
	for rarity in Rarity.NAMES.size():
		Sigils.toggle_skip(rarity)
	Sigils.tokens = 50
	Sigils.roll(e["uid"])
	var first: String = e["sigil"]
	while Sigils.can_roll():
		Sigils.roll(e["uid"])
	equal(Sigils.tokens, 0, "tokens left")
	equal(e["sigil"], first, "sigil after skipping everything")


func test_secret_sigil_guarantee() -> void:
	Sigils.tokens = 1
	Sigils.rolls = Sigils.SECRET_PITY - 1
	equal(Sigils.roll(starter()["uid"])["sigil"].rarity, Rarity.SECRET, "rarity of the guaranteed roll")
	equal(Sigils.rolls, 0, "the counter starts over")


func test_sigil_chances_add_up_to_100() -> void:
	var total := 0.0
	for s in Content.sigils.values():
		total += Sigils.chance_of(s)
	near(total, 100.0, "chances shown, added up", 0.01)
