extends TestCase
## Summoning: prices, odds, both pity counters, tokens and auto-sell.


func test_summon_costs_the_price_shown() -> void:
	for banner in Content.banners:
		for luck in Game.LUCK.size():
			make_rich()
			var before := Game.gold if banner.currency == 0 else Game.gems
			var price := Game.summon_cost(banner, 10, luck)
			equal(Game.summon(banner, 10, luck).size(), 10, "%s x10: pulls" % banner.id)
			equal(before - (Game.gold if banner.currency == 0 else Game.gems), price, "%s x10 with luck %d: paid" % [banner.id, luck])


func test_summon_needs_enough_money() -> void:
	var banner: BannerData = Content.banners[0]
	Game.gold = Game.summon_cost(banner, 10) - 1
	Game.gems = Game.gold
	var owned := Game.roster.size()
	check(Game.summon(banner, 10).is_empty(), "nothing is summoned without enough money")
	equal(Game.roster.size(), owned, "heroes owned after a failed summon")
	equal(Game.gold, Game.summon_cost(banner, 10) - 1, "gold after a failed summon")


func test_odds_add_up_to_100() -> void:
	for banner in Content.banners:
		for luck in Game.LUCK.size():
			var total := 0.0
			for chance in Game.summon_odds(banner, luck):
				check(chance >= 0.0, "%s with luck %d has a chance below 0" % [banner.id, luck])
				total += chance
			near(total, 100.0, "%s with luck %d: odds added up" % [banner.id, luck], 0.01)


func test_more_luck_means_better_odds() -> void:
	for banner in Content.banners:
		for luck in range(1, Game.LUCK.size()):
			var worse := Game.summon_odds(banner, luck - 1)
			var better := Game.summon_odds(banner, luck)
			for rarity in [Rarity.LEGENDARY, Rarity.MYTHIC, Rarity.SECRET]:
				check(better[rarity] >= worse[rarity], "%s: luck %d lowers the %s chance" % [banner.id, luck, Rarity.NAMES[rarity]])


## Looking at the odds must not change them.
func test_asking_for_odds_changes_nothing() -> void:
	for banner in Content.banners:
		var first := Game.summon_odds(banner)
		Game.summon_odds(banner, Game.LUCK.size() - 1)
		equal(Game.summon_odds(banner), first, "%s: odds asked twice" % banner.id)


## Rolls many times and compares with the odds shown to the player.
func test_rolls_match_the_odds() -> void:
	const ROLLS := 50000
	for banner in Content.banners:
		var odds := Game.summon_odds(banner)
		var counts := [0, 0, 0, 0, 0]
		for i in ROLLS:
			counts[Rarity.roll(odds)] += 1
		for rarity in counts.size():
			var chance: float = odds[rarity] / 100.0
			# Five times the normal spread: only a real mistake lands outside it.
			var allowed := 5.0 * sqrt(chance * (1.0 - chance) / ROLLS) + 0.0001
			near(counts[rarity] / float(ROLLS), chance, "%s: share of %s" % [banner.id, Rarity.NAMES[rarity]], allowed)


func test_legendary_pity() -> void:
	var banner := banner_of(Rarity.RARE)
	var since := 0
	var longest := 0
	for i in Game.PITY_LIMIT * 4:
		since += 1
		if Game._roll_with_pity(banner, 0) >= Rarity.LEGENDARY:
			longest = maxi(longest, since)
			since = 0
	equal(longest, Game.PITY_LIMIT, "pulls until the guaranteed Legendary")


func test_mythic_pity() -> void:
	var banner := banner_of(Rarity.RARE)
	var pulls := 0
	while pulls < 10000:
		pulls += 1
		if Game._roll_with_pity(banner, 0) >= Rarity.MYTHIC:
			break
	equal(pulls, ceili(Game.MYTHIC_PITY_POINTS / float(Game.MYTHIC_POINTS_PER_PULL)), "pulls until the guaranteed Mythic")
	equal(Game.mythic_points_of(banner), 0, "Mythic points after getting one")


func test_pity_is_kept_per_banner() -> void:
	var first := banner_of(Rarity.RARE)
	var second := banner_of(Rarity.RARE)
	second.id = "another_banner"
	make_rich()
	Game.summon(first, 10)
	equal(Game.pity_left(first), Game.PITY_LIMIT - 10, "pity on the banner that was used")
	equal(Game.pity_left(second), Game.PITY_LIMIT, "pity on another banner")


func test_guarantee_in_every_ten() -> void:
	var banner := banner_of(Rarity.RARE)
	for wanted in [Rarity.EPIC, Rarity.LEGENDARY]:
		banner.guarantee_in_ten = wanted
		make_rich()
		var results := Game.summon(banner, 50)
		for start in range(0, 50, 10):
			var best: int = results.slice(start, start + 10).map(func(r): return r["data"].rarity).max()
			check(best >= wanted, "pulls %d to %d have no %s" % [start + 1, start + 10, Rarity.NAMES[wanted]])


func test_featured_fighters_come_more_often() -> void:
	const PULLS := 4000
	for banner in Content.banners:
		for f in banner.featured:
			var hits := 0
			for i in PULLS:
				if banner.featured.has(Game._pick_fighter(banner, f.rarity)):
					hits += 1
			check(hits / float(PULLS) > banner.featured_share - 0.05, "%s: featured share for %s is too low" % [banner.id, f.id])


func test_only_summonable_fighters_come_out() -> void:
	for banner in Content.banners:
		for rarity in Rarity.NAMES.size():
			for i in 50:
				var f := Game._pick_fighter(banner, rarity)
				check(f.summonable and f.rarity == rarity, "%s gave %s for a %s pull" % [banner.id, f.id, Rarity.NAMES[rarity]])


func test_auto_sell_only_takes_duplicates() -> void:
	make_rich()
	Game.toggle_auto_sell(Rarity.RARE)
	var banner := banner_of(Rarity.RARE)
	var seen := {}
	for e in Game.roster:
		seen[e["id"]] = true
	var before := Game.gold
	var earned := 0
	for result in Game.summon(banner, 100):
		var id: String = result["data"].id
		if result["data"].rarity != Rarity.RARE:
			continue
		equal(result.has("sold"), seen.has(id), "%s: sold only if already owned" % id)
		seen[id] = true
		earned += result.get("sold", 0)
	check(earned > 0, "some duplicates were sold")
	equal(Game.gold, before - Game.summon_cost(banner, 100) + earned, "gold after selling")


func test_secrets_are_never_auto_sold() -> void:
	Game.toggle_auto_sell(Rarity.SECRET)
	check(not Game.auto_sells(Rarity.SECRET), "auto-sell can't be used on Secrets")


func test_extra_copies_of_maxed_heroes_become_tokens() -> void:
	make_rich()
	for rarity in [Rarity.MYTHIC, Rarity.SECRET]:
		for f in Content.summonable_of_rarity(rarity):
			Game._add_to_roster(f.id)["stars"] = Game.MAX_STARS
	var owned := Game.roster.size()
	check(Game.summon(banner_of(Rarity.MYTHIC), 1)[0].has("token"), "a maxed Mythic turns into a token")
	check(Game.summon(banner_of(Rarity.SECRET), 1)[0].has("token"), "a maxed Secret turns into a token")
	equal([Game.mythic_tokens, Game.secret_tokens], [1, 1], "Mythic and Secret Tokens")
	equal(Game.roster.size(), owned, "heroes owned")


func test_tokens_craft_the_hero_you_choose() -> void:
	var mythic := any_fighter(Rarity.MYTHIC).id
	var secret := any_fighter(Rarity.SECRET).id
	Game.mythic_tokens = Game.TOKENS_PER_CRAFT - 1
	check(Game.craft_mythic(mythic).is_empty(), "one Mythic Token short: no hero")
	Game.mythic_tokens += 1
	check(Game.craft_mythic(any_fighter(Rarity.RARE).id).is_empty(), "Mythic Tokens don't make a Rare")
	equal(Game.craft_mythic(mythic).get("id", ""), mythic, "crafted Mythic")
	equal(Game.mythic_tokens, 0, "Mythic Tokens left")
	Game.secret_tokens = Game.SECRET_TOKENS_PER_CRAFT
	equal(Game.craft_secret(secret).get("id", ""), secret, "crafted Secret")
	equal(Game.secret_tokens, 0, "Secret Tokens left")


func test_unlock_conditions_give_the_hero() -> void:
	for f in Content.fighters.values():
		if f.unlock_type == 0:
			continue
		Game._new_game()
		match f.unlock_type:
			1: Game.best_wave = f.unlock_value
			2: _team_with_tag(f.unlock_tag, f.unlock_value)
			3: _own_different(f.unlock_value)
			4: Game.total_summons = f.unlock_value
		if Game.owns(f.id):
			continue  # it was one of the heroes used to meet the condition
		Game.check_unlocks(true)
		check(Game.owns(f.id), "%s: '%s' was met, but the hero didn't come" % [f.id, Game.unlock_text(f)])


func _team_with_tag(tag: String, count: int) -> void:
	var slot := 0
	for f in Content.fighters.values():
		if f.tags.has(tag) and f.unlock_type == 0 and slot < count:
			Game.set_slot(slot, Game._add_to_roster(f.id)["uid"])
			slot += 1


func _own_different(count: int) -> void:
	for f in Content.fighters.values():
		if f.unlock_type == 0 and not Game.owns(f.id) and Game.unique_owned() < count:
			Game._add_to_roster(f.id)
