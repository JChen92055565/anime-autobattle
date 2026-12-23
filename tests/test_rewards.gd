extends TestCase
## Achievements, daily rewards, daily quests, codes and gifts.


func test_achievement_tiers_pay_once() -> void:
	for a in Content.achievements:
		if a.counter in ["best_wave", "summons", "unique_fighters"]:
			continue  # Game keeps those numbers
		Rewards.counters[a.counter] = a.goals[0] - 1
		equal(Rewards.claim_achievement(a), 0, "%s: gems before the goal" % a.id)
		Rewards.count(a.counter)
		var before := Game.gems
		equal(Rewards.claim_achievement(a), a.gems[0], "%s: gems for the first goal" % a.id)
		equal(Rewards.claim_achievement(a), 0, "%s: gems for claiming again" % a.id)
		equal(Game.gems - before, a.gems[0], "%s: gems gained" % a.id)
		Rewards.counters[a.counter] = a.goals[-1]
		for i in a.goals.size():
			Rewards.claim_achievement(a)
		check(Rewards.achievement_done(a), "%s can be finished" % a.id)
		equal(Rewards.claim_achievement(a), 0, "%s: gems when finished" % a.id)


func test_daily_reward_once_a_day() -> void:
	for day in Content.daily_rewards.size() + 1:
		equal(Rewards.daily_index(), day % Content.daily_rewards.size(), "place in the calendar on day %d" % (day + 1))
		check(Rewards.claim_daily() != "", "day %d gives something" % (day + 1))
		equal(Rewards.claim_daily(), "", "day %d again" % (day + 1))
		Rewards.daily_date = "2020-01-01"  # the next day


func test_daily_quests() -> void:
	equal(Rewards.quests.size(), Rewards.QUESTS_PER_DAY, "quests today")
	var counters := {}
	for i in Rewards.quests.size():
		var q := Rewards.quest_data(i)
		counters[q.counter] = true
		equal(Rewards.quest_progress(i), 0, "%s: progress at the start" % q.id)
		equal(Rewards.claim_quest(i), 0, "%s: gems before it is done" % q.id)
		equal(Rewards.claim_quest_bonus(), 0, "bonus before all are done")
		if q.counter == "summons":
			Game.total_summons += q.goal
		else:
			Rewards.count(q.counter, q.goal)
		equal(Rewards.claim_quest(i), q.gems, "%s: gems when done" % q.id)
		equal(Rewards.claim_quest(i), 0, "%s: gems for claiming again" % q.id)
	equal(counters.size(), Rewards.QUESTS_PER_DAY, "different kinds of quests")
	equal(Rewards.claim_quest_bonus(), Rewards.QUEST_BONUS_GEMS, "bonus for all quests")
	equal(Rewards.claim_quest_bonus(), 0, "bonus the second time")


func test_codes_work_once() -> void:
	var code := CodeData.new()
	code.code = "TestCode"
	code.gems = 7
	Content.codes.append(code)
	var before := Game.gems
	check(Rewards.redeem("  testcode ")["ok"], "capitals and spaces don't matter")
	check(not Rewards.redeem("TESTCODE")["ok"], "it works only once")
	equal(Game.gems - before, 7, "gems from the code")
	code.code = "OFF"
	code.active = false
	check(not Rewards.redeem("OFF")["ok"], "a code that is switched off doesn't work")
	check(not Rewards.redeem("no such code")["ok"], "a made-up code doesn't work")
	check(not Rewards.redeem("")["ok"], "an empty code doesn't work")
	Content.codes.erase(code)


func test_gifts_arrive() -> void:
	var gift := GiftData.new()
	gift.gems = 3
	gift.gold = 11
	gift.gold_waves = 2
	gift.gear_rarity = Rarity.LEGENDARY
	gift.eggs = 1
	gift.mythic_tokens = 2
	var gems := Game.gems
	var gold := Game.gold
	var eggs := Modes.eggs
	equal(Rewards.gift_lines(gift).size(), 5, "lines of text for the gift")
	Rewards.give(gift)
	equal(Game.gems - gems, 3, "gems")
	equal(Game.gold - gold, 11 + 2 * Game.farm_wave_gold(), "gold")
	equal(Modes.eggs - eggs, 1, "eggs")
	equal(Game.mythic_tokens, 2, "Mythic Tokens")
	check(Game.inventory.size() == 1 and Game.inventory[0]["rarity"] >= Rarity.LEGENDARY, "gear of the promised rarity")
