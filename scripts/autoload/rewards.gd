extends Node
## Achievements, daily rewards, daily quests and codes (autoloaded as "Rewards").
## Keeps lifetime counters and what was already claimed. Game saves it inside the
## main save file through to_save() and load_save().
##
## Count something new: call Rewards.count("my_counter"), then add its name to the
## counter list in achievement_data.gd (and quest_data.gd).

## Counters or claims changed: panels and button badges should redraw.
signal changed
## A goal was just reached, or a new day started. `text` is ready to show.
signal goal_reached(text: String)

const QUESTS_PER_DAY := 3
## Gems for claiming all of the day's quests.
const QUEST_BONUS_GEMS := 5
## Seconds between checks for a new day while the game is open.
const DAY_CHECK_SECONDS := 5.0

## Lifetime counters, name -> int.
var counters: Dictionary = {}
## Achievement id -> number of tiers already claimed.
var achievement_tiers: Dictionary = {}
## Daily rewards claimed so far, ever. Missing a day pauses the calendar.
var daily_claims: int = 0
## Date ("2026-12-31") of the last daily reward claim.
var daily_date := ""
## Date today's quests were picked.
var quest_date := ""
## Today's quests: [{"id": String, "start": int, "claimed": bool}]. start = counter when picked.
var quests: Array = []
var quest_bonus_claimed := false
## Codes already used, uppercase.
var used_codes: Array = []

## Goals already announced, so each one shows a message only once.
var _announced: Dictionary = {}
var _update_queued := false


func _ready() -> void:
	var timer := Timer.new()
	timer.wait_time = DAY_CHECK_SECONDS
	timer.autostart = true
	timer.ignore_time_scale = true
	timer.timeout.connect(_check_new_day)
	add_child(timer)


## The player's local date. Changing the PC clock can cheat this; fine while single-player.
func today() -> String:
	return Time.get_date_string_from_system()


# --- Counters -----------------------------------------------------------------------

func count(counter: String, amount := 1) -> void:
	counters[counter] = int(counters.get(counter, 0)) + amount
	queue_update()


## Current value of any counter. The first three are kept by Game.
func value(counter: String) -> int:
	match counter:
		"best_wave": return Game.best_wave
		"summons": return Game.total_summons
		"unique_fighters": return Game.unique_owned()
	return int(counters.get(counter, 0))


## Groups all changes in one frame into a single redraw.
func queue_update() -> void:
	if _update_queued:
		return
	_update_queued = true
	_update.call_deferred()


func _update() -> void:
	_update_queued = false
	_announce_new_goals()
	changed.emit()


func _announce_new_goals() -> void:
	var ready := _ready_goals()
	for key in ready:
		if not _announced.has(key):
			_announced[key] = true
			goal_reached.emit(ready[key])


## Everything finished but not claimed: unique key -> message.
func _ready_goals() -> Dictionary:
	var out := {}
	for a in Content.achievements:
		if achievement_ready(a):
			out["%s/%d" % [a.id, tier_of(a)]] = "Achievement complete: %s" % a.display_name
	for i in quests.size():
		if quest_ready(i):
			out["%s/%s" % [quest_date, quests[i]["id"]]] = "Daily quest complete: %s" % quest_text(i)
	return out


# --- Achievements ---------------------------------------------------------------------

## The tier being worked on (0 = first). Equals goals.size() when all are claimed.
func tier_of(a: AchievementData) -> int:
	return mini(int(achievement_tiers.get(a.id, 0)), a.goals.size())


func achievement_done(a: AchievementData) -> bool:
	return tier_of(a) >= a.goals.size()


func achievement_ready(a: AchievementData) -> bool:
	return not achievement_done(a) and value(a.counter) >= a.goals[tier_of(a)]


## Pays the current tier. Returns the gems given (0 if it isn't finished).
func claim_achievement(a: AchievementData) -> int:
	if not achievement_ready(a):
		return 0
	var tier := tier_of(a)
	var gems: int = a.gems[tier] if tier < a.gems.size() else 0
	achievement_tiers[a.id] = tier + 1
	_pay_gems(gems)
	return gems


func achievements_ready() -> int:
	return Content.achievements.filter(achievement_ready).size()


# --- Daily rewards ----------------------------------------------------------------------

func daily_ready() -> bool:
	return daily_date != today() and not Content.daily_rewards.is_empty()


## Index in the calendar of the next reward to claim (0 = first day).
func daily_index() -> int:
	return daily_claims % maxi(Content.daily_rewards.size(), 1)


## Gives today's reward. Returns what it was as text ("" if already claimed).
func claim_daily() -> String:
	if not daily_ready():
		return ""
	var gift: DailyRewardData = Content.daily_rewards[daily_index()]
	daily_claims += 1
	daily_date = today()
	return give(gift)


# --- Daily quests -----------------------------------------------------------------------

func _check_new_day() -> void:
	if quest_date == today():
		return
	_pick_quests()
	goal_reached.emit("A new day! Daily reward and quests are ready.")
	queue_update()
	Game.save_game()


## Picks today's quests at random, each with a different counter.
func _pick_quests() -> void:
	quest_date = today()
	quest_bonus_claimed = false
	quests = []
	var pool: Array = Content.quests.values()
	pool.shuffle()
	var used := {}
	for q in pool:
		if used.has(q.counter):
			continue
		used[q.counter] = true
		quests.append({"id": q.id, "start": value(q.counter), "claimed": false})
		if quests.size() == QUESTS_PER_DAY:
			break


func quest_data(i: int) -> QuestData:
	return Content.quests[quests[i]["id"]]


func quest_text(i: int) -> String:
	var q := quest_data(i)
	return q.description.replace("%s", str(q.goal))


func quest_progress(i: int) -> int:
	var q := quest_data(i)
	return clampi(value(q.counter) - int(quests[i]["start"]), 0, q.goal)


func quest_ready(i: int) -> bool:
	return not quests[i]["claimed"] and quest_progress(i) >= quest_data(i).goal


## Pays one quest. Returns the gems given (0 if it isn't finished).
func claim_quest(i: int) -> int:
	if i >= quests.size() or not quest_ready(i):
		return 0
	quests[i]["claimed"] = true
	count("quests_done")
	var gems := quest_data(i).gems
	_pay_gems(gems)
	return gems


func quests_claimed() -> int:
	return quests.filter(func(q): return q["claimed"]).size()


func quest_bonus_ready() -> bool:
	return not quest_bonus_claimed and not quests.is_empty() and quests_claimed() == quests.size()


func claim_quest_bonus() -> int:
	if not quest_bonus_ready():
		return 0
	quest_bonus_claimed = true
	_pay_gems(QUEST_BONUS_GEMS)
	return QUEST_BONUS_GEMS


## How many things the Daily panel has waiting (for the button badge).
func dailies_ready() -> int:
	var n := (1 if daily_ready() else 0) + (1 if quest_bonus_ready() else 0)
	for i in quests.size():
		if quest_ready(i):
			n += 1
	return n


# --- Codes ---------------------------------------------------------------------------------

## Tries a code. Returns {"ok": bool, "text": message for the player}.
func redeem(typed: String) -> Dictionary:
	var code := typed.strip_edges().to_upper()
	if code == "":
		return {"ok": false, "text": "Type a code first"}
	if used_codes.has(code):
		return {"ok": false, "text": "You already used this code"}
	for c in Content.codes:
		if c.active and c.code.strip_edges().to_upper() == code:
			used_codes.append(code)
			return {"ok": true, "text": "You got %s" % give(c)}
	return {"ok": false, "text": "That code doesn't work"}


# --- Giving things ----------------------------------------------------------------------------

func _pay_gems(gems: int) -> void:
	Game.add_gems(gems)
	queue_update()
	Game.save_game()


func gift_gold(gift: GiftData) -> int:
	return gift.gold + gift.gold_waves * Game.farm_wave_gold()


## What a gift contains, one line per item.
func gift_lines(gift: GiftData) -> PackedStringArray:
	var out := PackedStringArray()
	if gift.gems > 0:
		out.append("%s gem%s" % [UIKit.fmt(gift.gems), "" if gift.gems == 1 else "s"])
	if gift_gold(gift) > 0:
		out.append("%s gold" % UIKit.fmt(gift_gold(gift)))
	if gift.gear_rarity >= 0:
		out.append("%s+ gear" % Rarity.name_of(gift.gear_rarity))
	if gift.eggs > 0:
		out.append("%d pet egg%s" % [gift.eggs, "" if gift.eggs == 1 else "s"])
	if gift.mythic_tokens > 0:
		out.append("%d Mythic Token%s" % [gift.mythic_tokens, "" if gift.mythic_tokens == 1 else "s"])
	return out


## Hands over a gift, saves, and returns what it was as text.
func give(gift: GiftData) -> String:
	var text := ", ".join(gift_lines(gift))
	if gift_gold(gift) > 0:
		Game.add_gold(gift_gold(gift))
	if gift.gear_rarity >= 0:
		Game.roll_gear(gift.gear_rarity)
	Modes.add_eggs(gift.eggs)
	Game.mythic_tokens += gift.mythic_tokens
	_pay_gems(gift.gems)
	return text


# --- Save / load (called by Game) ------------------------------------------------------------------

func to_save() -> Dictionary:
	return {
		"counters": counters, "achievement_tiers": achievement_tiers,
		"daily_claims": daily_claims, "daily_date": daily_date,
		"quest_date": quest_date, "quests": quests, "quest_bonus_claimed": quest_bonus_claimed,
		"used_codes": used_codes,
	}


## Call after the rest of Game is loaded. Anything but a Dictionary means a save
## from before this feature (or a new game).
func load_save(saved) -> void:
	var data: Dictionary = saved if typeof(saved) == TYPE_DICTIONARY else {}
	counters = _int_values(data.get("counters", null))
	achievement_tiers = _int_values(data.get("achievement_tiers", null))
	daily_claims = int(data.get("daily_claims", 0))
	daily_date = str(data.get("daily_date", ""))
	quest_date = str(data.get("quest_date", ""))
	quest_bonus_claimed = bool(data.get("quest_bonus_claimed", false))
	used_codes = Array(data.get("used_codes", []))
	quests = []
	for q in data.get("quests", []):
		if Content.quests.has(str(q["id"])):  # skip quests whose file was removed
			quests.append({"id": str(q["id"]), "start": int(q["start"]), "claimed": bool(q["claimed"])})
	if data.is_empty():
		_estimate_counters()
	if quest_date != today() or quests.is_empty():
		_pick_quests()
	# Goals that were already waiting show on the button badge, not as messages.
	_announced = _ready_goals()
	queue_update()


## Gives older saves credit for what can still be worked out from them.
func _estimate_counters() -> void:
	counters["waves_cleared"] = Game.best_wave - 1
	counters["bosses_beaten"] = int((Game.best_wave - 1) / float(Battle.BOSS_EVERY))
	counters["gear_found"] = Game.inventory.size()
	for e in Game.roster:
		counters["levels_gained"] = int(counters.get("levels_gained", 0)) + int(e["level"]) - 1
		counters["fighters_awakened"] = int(counters.get("fighters_awakened", 0)) + int(e["stars"]) - 1


## JSON turns whole numbers into floats: turn them back.
func _int_values(saved) -> Dictionary:
	var out := {}
	if typeof(saved) == TYPE_DICTIONARY:
		for k in saved:
			out[str(k)] = int(saved[k])
	return out
