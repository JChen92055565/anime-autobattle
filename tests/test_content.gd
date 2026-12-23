extends TestCase
## The files in data/: catches typos and forgotten fields in new content.
## It never checks names or balance numbers, only things that would break the game.


## Every file loaded, and no two share an id (the second would replace the first).
func test_every_file_has_its_own_id() -> void:
	for pair in [[Content.FIGHTER_DIR, Content.fighters], [Content.ENEMY_DIR, Content.enemies], [Content.GEAR_DIR, Content.gear],
			[Content.TRAIT_DIR, Content.traits], [Content.QUEST_DIR, Content.quests], [Content.PET_DIR, Content.pets],
			[Content.SIGIL_DIR, Content.sigils], [Content.FOOD_DIR, Content.foods], [Content.TRINKET_DIR, Content.trinkets]]:
		equal(pair[1].size(), _file_count(pair[0]), "%s: files with their own id" % pair[0])
	for pair in [[Content.WORLD_DIR, Content.worlds], [Content.ACHIEVEMENT_DIR, Content.achievements], [Content.EXPEDITION_DIR, Content.expeditions],
			[Content.STORY_DIR, Content.chapters]]:
		var ids := {}
		for data in pair[1]:
			ids[data.id] = true
		equal(ids.size(), _file_count(pair[0]), "%s: files with their own id" % pair[0])


func _file_count(dir: String) -> int:
	var count := 0
	for file in DirAccess.get_files_at(dir):
		if file.trim_suffix(".remap").ends_with(".tres"):
			count += 1
	return count


func test_rarity_lists_have_one_number_per_rarity() -> void:
	var count := Rarity.NAMES.size()
	for list in [Rarity.COLORS, Rarity.WEIGHTS, Rarity.STAT_MULT, Rarity.COST_MULT, Game.SELL_BASE, Game.AWAKEN_GEMS,
			Game.CRAFT_COST, Game.REFORGE_ORE, Game.SALVAGE_ORE, Game.SALVAGE_GEMS, Game.UPGRADE_COST, Modes.PET_SELL_GEMS, Sigils.WEIGHTS]:
		equal(list.size(), count, "length of %s" % [list])
	near(_sum(Rarity.WEIGHTS), 100.0, "summon odds in rarity.gd added up")


func _sum(list: Array) -> float:
	var total := 0.0
	for number in list:
		total += number
	return total


func test_fighters_can_fight_and_be_obtained() -> void:
	for f in Content.fighters.values() + Content.enemies.values():
		check(f.base_hp > 0.0 and f.base_atk > 0.0, "%s needs base_hp and base_atk above 0" % f.id)
		check(f.attack_interval > 0.0, "%s needs an attack_interval above 0" % f.id)
		check(f.size > 0.0, "%s needs a size above 0" % f.id)
	for f in Content.fighters.values():
		check(f.summonable or f.unlock_type != 0, "%s can't be summoned and has no unlock condition" % f.id)
		if f.unlock_type == 2:
			check(Content.fighters.values().any(func(other): return other.tags.has(f.unlock_tag)), "%s unlocks with tag '%s', which no fighter has" % [f.id, f.unlock_tag])


func test_banners() -> void:
	check(not Content.banners.is_empty(), "there is at least one banner")
	var ids := {}
	for b in Content.banners:
		check(not ids.has(b.id), "banner id '%s' is used twice (they would share their pity)" % b.id)
		ids[b.id] = true
		check(b.cost_single > 0 and b.cost_ten > 0, "banner %s needs prices" % b.id)
		if not b.rarity_weights.is_empty():
			equal(b.rarity_weights.size(), Rarity.NAMES.size(), "banner %s: number of odds" % b.id)
			near(_sum(b.rarity_weights), 100.0, "banner %s: odds added up" % b.id, 0.01)
		for f in b.featured:
			check(f != null and f.summonable, "banner %s features a fighter that can't be summoned" % b.id)
		if b.last_day != "":
			check(Time.get_unix_time_from_datetime_string(b.last_day) > 0, "banner %s: last_day should look like 2027-01-31" % b.id)


func test_every_rarity_has_something_to_give() -> void:
	for rarity in Rarity.NAMES.size():
		check(not Content.summonable_of_rarity(rarity).is_empty(), "a summonable %s fighter exists" % Rarity.NAMES[rarity])
		check(not Sigils.of_rarity(rarity).is_empty(), "a %s sigil exists" % Rarity.NAMES[rarity])
	for rarity in Modes.TRINKET_WEIGHTS.size():
		check(Content.trinkets.values().any(func(t): return t.rarity == rarity), "a %s trinket exists" % Rarity.NAMES[rarity])
	for slot in Game.GEAR_SLOTS.size():
		check(not Content.gear_of_slot(slot).is_empty(), "gear for the %s slot exists" % Game.GEAR_SLOTS[slot])


func test_worlds() -> void:
	equal(Content.worlds[0].start_wave, 1, "start wave of the first world")
	var starts := {}
	for w in Content.worlds:
		check(not starts.has(w.start_wave), "two worlds start at wave %d" % w.start_wave)
		starts[w.start_wave] = true
		check(w.start_wave % Battle.BOSS_EVERY != 0, "%s starts on a boss wave" % w.id)
		check(not w.enemies.is_empty() and not w.enemies.has(null), "%s needs enemies" % w.id)
		check(w.boss != null, "%s needs a boss" % w.id)


func test_traits_have_a_bonus_for_each_threshold() -> void:
	for t in Content.traits.values():
		for list in [t.atk_bonus, t.hp_bonus, t.speed_bonus, t.crit_bonus]:
			equal(list.size(), t.thresholds.size(), "trait %s: length of a bonus list" % t.tag)
		for i in range(1, t.thresholds.size()):
			check(t.thresholds[i] > t.thresholds[i - 1], "trait %s: thresholds should go up" % t.tag)


func test_foods_have_their_own_ingredients() -> void:
	var used := {}
	for f in Content.foods.values():
		check(not f.ingredients.is_empty(), "%s needs ingredients" % f.id)
		equal(f.amounts.size(), f.ingredients.size(), "%s: number of amounts" % f.id)
		check(f.amounts.min() > 0, "%s: amounts should be above 0" % f.id)
		for item in f.ingredients:
			check(not used.has(item), "%s is in two dishes" % item)
			used[item] = true


func test_goals() -> void:
	# The names that the Inspector offers are the ones the game counts.
	var known := _choices(AchievementData.new(), "counter")
	for a in Content.achievements:
		check(known.has(a.counter), "achievement %s counts '%s', which doesn't exist" % [a.id, a.counter])
		check(not a.goals.is_empty(), "achievement %s needs goals" % a.id)
		equal(a.gems.size(), a.goals.size(), "achievement %s: number of gem prizes" % a.id)
		for i in range(1, a.goals.size()):
			check(a.goals[i] > a.goals[i - 1], "achievement %s: goals should go up" % a.id)
	known = _choices(QuestData.new(), "counter")
	var counters := {}
	for q in Content.quests.values():
		check(known.has(q.counter), "quest %s counts '%s', which doesn't exist" % [q.id, q.counter])
		check(q.goal > 0, "quest %s needs a goal" % q.id)
		counters[q.counter] = true
	check(counters.size() >= Rewards.QUESTS_PER_DAY, "enough different quests for one day")


func _choices(data: Resource, property: String) -> PackedStringArray:
	for p in data.get_property_list():
		if p["name"] == property:
			return p["hint_string"].split(",")
	return []


func test_daily_rewards_and_codes_give_something() -> void:
	for i in Content.daily_rewards.size():
		equal(Content.daily_rewards[i].day, i + 1, "daily reward days without gaps")
	var typed := {}
	for c in Content.codes:
		var code: String = c.code.strip_edges().to_upper()
		check(code != "" and not typed.has(code), "code '%s' is empty or used twice" % code)
		typed[code] = true
	for gift in Content.daily_rewards + Content.codes + Content.expeditions:
		check(not Rewards.gift_lines(gift).is_empty(), "%s gives nothing" % gift.resource_path)


func test_story_chapters() -> void:
	check(not Content.chapters.is_empty(), "there is a story chapter")
	for c in Content.chapters.size():
		var chapter := Story.chapter_data(c)
		for s in chapter.stages.size():
			check(chapter.stages[s] != null, "chapter %s has an empty stage" % chapter.id)
			check(not Story.stage_gear(c, s).is_empty(), "stage %s has no gear to drop" % Story.stage_number(c, s))


func test_every_setting_has_a_valid_default() -> void:
	var keys := {}
	for o in Options.LIST:
		check(not keys.has(o["key"]), "setting '%s' is listed twice" % o["key"])
		keys[o["key"]] = true
		check(Options.TABS.has(o["tab"]), "setting '%s' is on a tab that doesn't exist" % o["key"])
		if o.has("choices"):
			check(o["default"] >= 0 and o["default"] < o["choices"].size(), "setting '%s': default is one of the choices" % o["key"])
