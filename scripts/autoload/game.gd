extends Node
## Global game state (autoloaded as "Game"): currencies, owned fighters, gear,
## team, waves, summoning, unlocks, settings and saving.
## Content (fighters, worlds, banners...) comes from the Content autoload.

signal currency_changed
signal roster_changed
signal team_changed
## The save was wiped: everything starts over.
signal save_wiped
signal inventory_changed
signal wave_changed(wave: int)
signal fighter_unlocked(entry: Dictionary, data: FighterData)
signal gear_dropped(item: Dictionary)
## Auto salvage took a drop.
signal gear_salvaged(item: Dictionary)
signal settings_changed

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 2
## A copy of the save, made at the start of each session and then this often. It is
## loaded if the save itself is damaged, for example by a power cut while saving.
const BACKUP_MINUTES := 5.0
const STARTER_ID := "kaito"
const START_GOLD := 300
const START_GEMS := 30

## A Legendary-or-better is guaranteed within this many summons (per banner).
const PITY_LIMIT := 50
const TEAM_SIZE := 4
const SLOT_NAMES := ["Front Left", "Front Right", "Back Left", "Back Right"]
## How many teams can be saved. Each one remembers its fighters and their gear.
const SAVED_TEAMS := 4
const GEAR_SLOTS := ["Weapon", "Armor", "Charm"]

## Mythic pity: every pull adds points; at MYTHIC_PITY_POINTS the pull is a
## guaranteed Mythic. Pulling any Mythic (or better) resets the points.
const MYTHIC_PITY_POINTS := 5000
const MYTHIC_POINTS_PER_PULL := 50
## Once a Mythic is at max stars, each extra copy becomes a Mythic Token.
## This many tokens craft any Mythic you choose.
const TOKENS_PER_CRAFT := 10
## Same for Secrets: extra copies of a maxed Secret become Secret Tokens, and
## this many craft any Secret you choose (unlock-only ones included).
const SECRET_TOKENS_PER_CRAFT := 2

## Battle speed options (the Speed button cycles through these).
const SPEEDS := [1, 2, 3]
## Gold for selling a fighter, by rarity (Rare..Secret), times its stars.
## Selling also refunds half the gold spent levelling it.
const SELL_BASE := [25, 80, 300, 1200, 5000]
## Star up: merge a duplicate to gain a star. Each star past 1 adds STAR_BONUS stats.
const MAX_STARS := 5
const STAR_BONUS := 0.2
## Awakening: from this rarity up, a hero of AWAKEN_LEVEL can take on a stronger form
## for good. Gems by rarity (Rare..Secret).
const AWAKEN_MIN_RARITY := Rarity.LEGENDARY
const AWAKEN_LEVEL := 25
const AWAKEN_GEMS := [0, 0, 150, 300, 600]
## The awakened form's extra ATK and HP (0.25 = +25%).
const AWAKEN_BONUS := 0.25

## Luck levels for summoning: pay `cost` times more per pull for better odds and
## `cost` times the Mythic pity points. `odds` multiplies Legendary, Mythic and Secret.
const LUCK := [
	{"name": "Normal", "cost": 1, "odds": [1.0, 1.0, 1.0]},
	{"name": "Gold", "cost": 5, "odds": [2.0, 3.0, 3.0]},
	{"name": "Diamond", "cost": 25, "odds": [3.5, 9.0, 9.0]},
]
## Index rewards: own this many different heroes, get these gems.
const INDEX_GOALS := [5, 10, 20, 30, 40]
const INDEX_GEMS := [20, 40, 80, 150, 300]

## Gear drop chance per normal wave. Bosses always drop Epic or better.
const WAVE_DROP_CHANCE := 0.15
## The best rarity new gear can have. Raise it to Rarity.SECRET to bring that tier back.
const GEAR_TOP_RARITY := Rarity.MYTHIC
## Extra chance for a boss to drop gear of the top rarity. After this many boss
## wins in a row without one, the next is guaranteed.
const TOP_DROP_CHANCE := 0.005
const TOP_DROP_PITY := 200
## Crafting: every won wave gives fragments of its world, and those pay for gear.
const FRAGMENTS_PER_WAVE := 1
const FRAGMENTS_PER_BOSS := 5
## Fragments to craft one piece, by rarity (Rare..Secret).
const CRAFT_COST := [15, 50, 150, 500, 1500]
## Gear upgrades, paid with Forge Cores from Boss Rush. Only for this rarity and up.
const UPGRADE_MIN_RARITY := Rarity.LEGENDARY
const UPGRADE_MAX := 10
## Forge Cores pay up to this level. Each level past it uses up a spare copy:
## the same piece at the same rarity.
const UPGRADE_CORES_MAX := 5
## Every piece of gear rolls how good its stats are, from ROLL_MIN to ROLL_MAX times
## the normal amount. Reforging pays ore to roll again, by rarity (Rare..Secret).
const ROLL_MIN := 0.8
const ROLL_MAX := 1.2
const REFORGE_ORE := [5, 10, 20, 40, 80]
## The grade a roll gets (0 = worst possible, 1 = best): the first one it reaches.
const GRADES := ["S", "A", "B", "C", "D"]
const GRADE_FROM := [0.9, 0.7, 0.45, 0.2, 0.0]
## Salvaging gives gold (see salvage_value), and ore and gems by rarity (Rare..Secret).
const SALVAGE_ORE := [1, 3, 10, 30, 100]
const SALVAGE_GEMS := [0, 0, 1, 5, 20]
## Each upgrade adds this share of the item's own stats (0.1 = +10%).
const UPGRADE_BONUS := 0.1
## Cores for the next upgrade: the level it reaches, times this (Rare..Secret).
const UPGRADE_COST := [1, 1, 1, 2, 3]
## Gems from bosses: BOSS_GEMS + wave / 5.
const BOSS_GEMS := 5

## Offline earnings: share of the normal gold rate, and the time cap.
const OFFLINE_RATE := 0.5
const OFFLINE_CAP_SECONDS := 8 * 3600
const SECONDS_PER_WAVE := 12.0

var gold: int = 0
var gems: int = 0
var wave: int = 1
var best_wave: int = 1
var total_summons: int = 0
## Summons since the last Legendary+, per banner id.
var pity: Dictionary = {}
## Owned fighters: {"uid": int, "id": String, "level": int, "stars": int, "gear": [uid, uid, uid],
## "xp": 0..1 of the next level, "spent": gold put into levels, "awakened": bool, "sigil": id or ""}
var roster: Array = []
## Team slots hold roster uids, -1 for empty.
var team: Array = [-1, -1, -1, -1]
## Which saved team is in use (0 = team 1).
var team_index: int = 0
## The teams not in use: null until first opened, else
## {"slots": [roster uids], "gear": {roster uid: [item uids]}}.
var saved_teams: Array = [null, null, null, null]
## Crafting fragments per world id.
var fragments: Dictionary = {}
## Owned gear: {"uid": int, "id": String, "rarity": int, "plus": upgrades (missing = 0),
## "roll": 0..1 (missing = 0.5), "offer": a reforged roll waiting for an answer}
var inventory: Array = []
## auto_sell: rarities that get sold the moment you pull them (never new fighters, never Secrets).
var settings: Dictionary = _default_settings()
var mythic_tokens: int = 0
var secret_tokens: int = 0
## Material for gear upgrades.
var forge_cores: int = 0
## How many INDEX_GOALS were claimed.
var index_claimed: int = 0
## Mythic pity points per banner id.
var mythic_points: Dictionary = {}
var next_uid: int = 1

## Set on load if the player earned gold while away (for the welcome popup).
var offline_gold_earned: int = 0
var offline_seconds: int = 0
## True if the save was damaged and the backup was loaded instead.
var loaded_backup := false

var _save_timer: Timer
## Running while save_soon() waits.
var _soon_timer: Timer
var _save_waiting := false
## Real save, or a throwaway one when the game is started with `-- --test`.
var _save_path := SAVE_PATH
## When the backup was last renewed, in milliseconds since the game started. -1 = not yet.
var _backup_made := -1


func _ready() -> void:
	randomize()
	if OS.get_cmdline_user_args().has("--test"):
		_save_path = "user://save_test.json"
		if not OS.get_cmdline_user_args().has("--keep"):  # --keep: reuse the existing test save
			_delete_save()
	_soon_timer = Timer.new()
	_soon_timer.one_shot = true
	_soon_timer.ignore_time_scale = true  # the fight may be paused
	_soon_timer.timeout.connect(save_game)
	add_child(_soon_timer)
	load_game()
	_save_timer = Timer.new()
	_save_timer.wait_time = 15.0
	_save_timer.autostart = true
	_save_timer.timeout.connect(save_game)
	add_child(_save_timer)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or (what == NOTIFICATION_EXIT_TREE and _save_waiting):
		save_game()


func _uid() -> int:
	next_uid += 1
	return next_uid - 1


# --- Lookups ----------------------------------------------------------------------

func get_data(id: String) -> FighterData:
	return Content.fighter(id)


func entry(uid: int) -> Dictionary:
	for e in roster:
		if e["uid"] == uid:
			return e
	return {}


func item(uid: int) -> Dictionary:
	for it in inventory:
		if it["uid"] == uid:
			return it
	return {}


## One Dictionary (or null) per team slot.
func team_entries() -> Array:
	var out: Array = []
	for uid in team:
		var e := entry(uid) if uid != -1 else {}
		out.append(e if not e.is_empty() else null)
	return out


func owns(id: String) -> bool:
	for e in roster:
		if e["id"] == id:
			return true
	return false


func unique_owned() -> int:
	var ids := {}
	for e in roster:
		ids[e["id"]] = true
	return ids.size()


func team_tag_count(tag: String) -> int:
	var n := 0
	for e in team_entries():
		if e != null and get_data(e["id"]).tags.has(tag):
			n += 1
	return n


# --- Stats ------------------------------------------------------------------------

## Level, stars and rarity. No gear or traits.
func base_stats(e: Dictionary) -> Dictionary:
	var data := get_data(e["id"])
	var growth := 1.0 + 0.15 * float(int(e["level"]) - 1)
	var star := 1.0 + STAR_BONUS * float(int(e.get("stars", 1)) - 1)
	var mult: float = Rarity.STAT_MULT[data.rarity]
	if e.get("awakened", false):
		mult *= 1.0 + AWAKEN_BONUS
	return {"hp": data.base_hp * growth * star * mult, "atk": data.base_atk * growth * star * mult}


func item_stats(it: Dictionary) -> Dictionary:
	var g: GearData = Content.gear.get(it["id"], null)
	if g == null:
		return {"atk": 0.0, "hp": 0.0, "speed": 0.0, "crit": 0.0}
	var m: float = Rarity.STAT_MULT[int(it["rarity"])] / 100.0
	var quality := lerpf(ROLL_MIN, ROLL_MAX, roll_of(it))
	var stats := {"atk": g.atk * m, "hp": g.hp * m, "speed": g.speed * m, "crit": g.crit * m}
	# Only the good stats grow, so a heavy armor doesn't get slower.
	for key in stats:
		if stats[key] > 0.0:
			stats[key] *= quality * (1.0 + UPGRADE_BONUS * plus_of(it))
	return stats


func gear_stats(e: Dictionary) -> Dictionary:
	var total := {"atk": 0.0, "hp": 0.0, "speed": 0.0, "crit": 0.0}
	for uid in e.get("gear", []):
		if uid == -1:
			continue
		var it := item(uid)
		if it.is_empty():
			continue
		var s := item_stats(it)
		for k in total:
			total[k] += s[k]
	return total


## Traits active for the current team: [{"trait": TraitData, "count": int, "tier": int}]
## tier is -1 when below the first threshold.
func active_traits() -> Array:
	var counts := {}
	for e in team_entries():
		if e == null:
			continue
		for tag in get_data(e["id"]).tags:
			counts[tag] = counts.get(tag, 0) + 1
	var out: Array = []
	for tag in counts:
		var t: TraitData = Content.traits.get(tag, null)
		if t == null:
			continue
		var tier := -1
		for i in t.thresholds.size():
			if counts[tag] >= t.thresholds[i]:
				tier = i
		out.append({"trait": t, "count": counts[tag], "tier": tier})
	out.sort_custom(func(a, b): return a["tier"] > b["tier"])
	return out


func trait_bonus() -> Dictionary:
	var b := {"atk": 0.0, "hp": 0.0, "speed": 0.0, "crit": 0.0}
	for a in active_traits():
		var tier: int = a["tier"]
		if tier < 0:
			continue
		var t: TraitData = a["trait"]
		b["atk"] += _at(t.atk_bonus, tier)
		b["hp"] += _at(t.hp_bonus, tier)
		b["speed"] += _at(t.speed_bonus, tier)
		b["crit"] += _at(t.crit_bonus, tier)
	return b


func _at(arr: Array, i: int) -> float:
	return float(arr[i]) if i < arr.size() else 0.0


## Final battle stats: gear and sigil always, and traits, pet and food (the team's
## bonuses) if with_traits is on.
func combat_stats(e: Dictionary, with_traits := true) -> Dictionary:
	var b := base_stats(e)
	var g := gear_stats(e)
	var t := {"atk": 0.0, "hp": 0.0, "speed": 0.0, "crit": 0.0}
	if with_traits:
		t = trait_bonus()
		var pet := Modes.pet_bonus()
		var food := Bag.food_bonus()
		for k in t:
			t[k] += pet[k] + food[k]
	var sigil := Sigils.bonus_of(e)
	for k in g:
		g[k] += sigil[k]
	return {
		"hp": b["hp"] * (1.0 + g["hp"] + t["hp"]),
		"atk": b["atk"] * (1.0 + g["atk"] + t["atk"]),
		"speed": maxf(-0.5, g["speed"] + t["speed"]),
		"crit": clampf(0.05 + g["crit"] + t["crit"], 0.0, 0.75),
	}


func power_of(e: Dictionary) -> int:
	var data := get_data(e["id"])
	if data == null:
		return 0
	var s := combat_stats(e, false)
	var dps: float = s["atk"] * (1.0 + s["speed"]) * (1.0 + s["crit"]) / maxf(data.attack_interval, 0.1)
	return int(s["hp"] * 0.2 + dps * 4.0)


func item_power(it: Dictionary) -> int:
	var s := item_stats(it)
	return int((s["atk"] + s["hp"] * 0.5 + s["speed"] + s["crit"]) * 1000.0)


func level_up_cost(e: Dictionary) -> int:
	var data := get_data(e["id"])
	var mult: float = Rarity.COST_MULT[data.rarity] if data else 1.0
	var full := 50.0 * pow(1.35, int(e["level"]) - 1) * mult
	return maxi(1, int(full * (1.0 - float(e.get("xp", 0.0)))))  # XP already gained makes it cheaper


# --- Currency -----------------------------------------------------------------------

func add_gold(amount: int) -> void:
	gold += amount
	currency_changed.emit()


func add_gems(amount: int) -> void:
	gems += amount
	currency_changed.emit()


## currency: 0 gold, 1 gems
func can_afford(currency: int, amount: int) -> bool:
	return (gold if currency == 0 else gems) >= amount


func spend(currency: int, amount: int) -> bool:
	if not can_afford(currency, amount):
		return false
	if currency == 0:
		gold -= amount
	else:
		gems -= amount
	currency_changed.emit()
	return true


# --- Summoning ------------------------------------------------------------------------

## luck: index into LUCK.
func summon_cost(banner: BannerData, count: int, luck := 0) -> int:
	var normal := banner.cost_ten * int(count / 10.0) if count >= 10 else banner.cost_single * count
	return normal * int(LUCK[luck]["cost"])


## Chance in percent for each rarity on a banner. More luck takes from Rare and Epic.
func summon_odds(banner: BannerData, luck := 0) -> Array:
	var custom := banner.rarity_weights.size() == Rarity.NAMES.size()
	# A copy, because the numbers below change it.
	var odds: Array = banner.rarity_weights.duplicate() if custom else Rarity.WEIGHTS.duplicate()
	var good := 0.0
	for i in 3:
		odds[Rarity.LEGENDARY + i] *= LUCK[luck]["odds"][i]
		good += odds[Rarity.LEGENDARY + i]
	var share: float = maxf(0.0, 100.0 - good) / (odds[Rarity.RARE] + odds[Rarity.EPIC])
	odds[Rarity.RARE] *= share
	odds[Rarity.EPIC] *= share
	return odds


func pity_left(banner: BannerData) -> int:
	return PITY_LIMIT - int(pity.get(banner.id, 0))


func mythic_points_of(banner: BannerData) -> int:
	return int(mythic_points.get(banner.id, 0))


## True if you own a copy of this fighter at max stars.
func has_maxed(id: String) -> bool:
	for e in roster:
		if e["id"] == id and int(e.get("stars", 1)) >= MAX_STARS:
			return true
	return false


func auto_sells(rarity: int) -> bool:
	if rarity >= Rarity.SECRET:
		return false
	for r in settings.get("auto_sell", []):
		if int(r) == rarity:
			return true
	return false


func toggle_auto_sell(rarity: int) -> void:
	var list: Array = []
	for r in settings.get("auto_sell", []):
		if int(r) != rarity:
			list.append(int(r))
	if not auto_sells(rarity):
		list.append(rarity)
	set_setting("auto_sell", list)


## Summons `count` fighters on a banner if affordable. Returns one result per pull:
## {"data", "new", "entry"} normally, {"data", "new", "token": true} for a Mythic Token,
## or {"data", "new", "sold": gold} when auto-sold. Empty if not enough currency.
func summon(banner: BannerData, count: int, luck := 0) -> Array:
	if not spend(banner.currency, summon_cost(banner, count, luck)):
		return []
	var results: Array = []
	var sold_gold := 0
	var rarities: Array[int] = []
	for i in count:
		rarities.append(_roll_with_pity(banner, luck))
		# Banner guarantee: if none of the last ten reached it, the tenth is upgraded.
		if i % 10 == 9 and banner.guarantee_in_ten >= 0 and rarities.slice(-10).max() < banner.guarantee_in_ten:
			rarities[-1] = banner.guarantee_in_ten
			if banner.guarantee_in_ten >= Rarity.LEGENDARY:
				pity[banner.id] = 0
	for rarity in rarities:
		var data := _pick_fighter(banner, rarity)
		var is_new := not owns(data.id)
		if data.rarity == Rarity.MYTHIC and has_maxed(data.id):
			mythic_tokens += 1
			results.append({"data": data, "new": false, "token": true})
		elif data.rarity == Rarity.SECRET and has_maxed(data.id):
			secret_tokens += 1
			results.append({"data": data, "new": false, "token": true})
		elif not is_new and auto_sells(data.rarity):
			var value: int = SELL_BASE[data.rarity]
			sold_gold += value
			results.append({"data": data, "new": false, "sold": value})
		else:
			var e := _add_to_roster(data.id)
			results.append({"entry": e, "data": data, "new": is_new})
	if sold_gold > 0:
		add_gold(sold_gold)
	total_summons += count
	Rewards.queue_update()
	_auto_fill_team()
	roster_changed.emit()
	check_unlocks()
	save_soon()
	return results


func _roll_with_pity(banner: BannerData, luck: int) -> int:
	var count: int = int(pity.get(banner.id, 0)) + 1
	var rarity := Rarity.roll(summon_odds(banner, luck))
	if count >= PITY_LIMIT and rarity < Rarity.LEGENDARY:
		rarity = Rarity.LEGENDARY
	if rarity >= Rarity.LEGENDARY:
		count = 0
	pity[banner.id] = count
	var points := mythic_points_of(banner) + MYTHIC_POINTS_PER_PULL * int(LUCK[luck]["cost"])
	if points >= MYTHIC_PITY_POINTS and rarity < Rarity.MYTHIC:
		rarity = Rarity.MYTHIC
	if rarity >= Rarity.MYTHIC:
		points = 0
	mythic_points[banner.id] = points
	return rarity


## Spends TOKENS_PER_CRAFT Mythic Tokens on any Mythic you choose. Returns its roster entry.
func craft_mythic(id: String) -> Dictionary:
	var data := get_data(id)
	if data == null or data.rarity != Rarity.MYTHIC or mythic_tokens < TOKENS_PER_CRAFT:
		return {}
	mythic_tokens -= TOKENS_PER_CRAFT
	return _crafted(id)


## Spends SECRET_TOKENS_PER_CRAFT Secret Tokens on any Secret you choose.
func craft_secret(id: String) -> Dictionary:
	var data := get_data(id)
	if data == null or data.rarity != Rarity.SECRET or secret_tokens < SECRET_TOKENS_PER_CRAFT:
		return {}
	secret_tokens -= SECRET_TOKENS_PER_CRAFT
	return _crafted(id)


func _crafted(id: String) -> Dictionary:
	var e := _add_to_roster(id)
	_auto_fill_team()
	roster_changed.emit()
	currency_changed.emit()
	check_unlocks()
	save_soon()
	return e


## Featured fighters get their share of their rarity; otherwise any summonable
## fighter of the rarity, falling back to lower tiers if none exist.
func _pick_fighter(banner: BannerData, rarity: int) -> FighterData:
	var featured := banner.featured.filter(func(f): return f != null and f.rarity == rarity)
	if not featured.is_empty() and randf() < banner.featured_share:
		return featured.pick_random()
	for r in range(rarity, -1, -1):
		var pool := Content.summonable_of_rarity(r)
		if not pool.is_empty():
			return pool.pick_random()
	return Content.fighters.values()[0]


func _add_to_roster(id: String) -> Dictionary:
	var e := {"uid": _uid(), "id": id, "level": 1, "stars": 1, "gear": [-1, -1, -1], "fav": false,
		"xp": 0.0, "spent": 0, "awakened": false, "sigil": ""}
	roster.append(e)
	Rewards.queue_update()
	return e


## Puts fighters into empty team slots, best first.
func _auto_fill_team() -> void:
	var changed := false
	var candidates := roster.duplicate()
	candidates.sort_custom(func(a, b): return power_of(a) > power_of(b))
	for slot in TEAM_SIZE:
		if team[slot] != -1:
			continue
		for e in candidates:
			if not team.has(e["uid"]) and not _team_has_id(e["id"]) and not Modes.is_away(e["uid"]):
				team[slot] = e["uid"]
				changed = true
				break
	if changed:
		team_changed.emit()


func _team_has_id(id: String) -> bool:
	for e in team_entries():
		if e != null and e["id"] == id:
			return true
	return false


# --- Team & upgrades ------------------------------------------------------------------

func set_slot(slot: int, uid: int) -> void:
	if Modes.is_away(uid):
		return
	var existing := team.find(uid)
	if existing != -1 and uid != -1:
		team[existing] = team[slot]  # already in another slot: swap
	team[slot] = uid
	team_changed.emit()
	save_soon()


## Empties a slot. The last fighter has to stay, or nobody would fight.
func clear_slot(slot: int) -> void:
	if team.count(-1) >= TEAM_SIZE - 1:
		return
	team[slot] = -1
	team_changed.emit()
	save_soon()


## Fills the team with the strongest fighters, one of each.
func equip_best_team() -> void:
	team = [-1, -1, -1, -1]
	_auto_fill_team()
	save_soon()


func team_power() -> int:
	var total := 0
	for e in team_entries():
		if e != null:
			total += power_of(e)
	return total


# --- Saved teams ---

## Puts another saved team in use: all gear comes off, then the new team's gear goes
## back on. A team that was never used starts as a copy of the current one.
func switch_team(index: int) -> void:
	if index == team_index or index < 0 or index >= SAVED_TEAMS:
		return
	saved_teams[team_index] = _team_snapshot()
	team_index = index
	if saved_teams[index] != null:
		_apply_snapshot(saved_teams[index])
	inventory_changed.emit()
	roster_changed.emit()
	team_changed.emit()
	save_soon()


func _team_snapshot() -> Dictionary:
	var worn := {}
	for e in roster:
		if e["gear"].count(-1) < GEAR_SLOTS.size():
			worn[e["uid"]] = e["gear"].duplicate()
	return {"slots": team.duplicate(), "gear": worn}


## Skips fighters and items that were sold or used up in the meantime.
func _apply_snapshot(saved: Dictionary) -> void:
	for e in roster:
		e["gear"] = [-1, -1, -1]
	for uid in saved["gear"]:
		var e := entry(uid)
		if not e.is_empty():
			e["gear"] = saved["gear"][uid].map(func(i): return -1 if item(i).is_empty() else i)
	team = saved["slots"].map(func(uid): return -1 if entry(uid).is_empty() else uid)
	if team.count(-1) == TEAM_SIZE:
		_auto_fill_team()


## True if the fighter is on the current team or any saved one.
func on_any_team(uid: int) -> bool:
	if team.has(uid):
		return true
	for i in SAVED_TEAMS:
		if i != team_index and saved_teams[i] != null and saved_teams[i]["slots"].has(uid):
			return true
	return false


## Numbers of the other saved teams that use this item (1 = team 1).
func teams_using_item(item_uid: int) -> Array:
	var out: Array = []
	for i in SAVED_TEAMS:
		if i == team_index or saved_teams[i] == null:
			continue
		for worn in saved_teams[i]["gear"].values():
			if worn.has(item_uid):
				out.append(i + 1)
	return out


## JSON turns numbers into decimals and keys into text, so turn them back.
func _load_saved_teams(data) -> void:
	saved_teams = [null, null, null, null]
	if typeof(data) != TYPE_ARRAY:
		return
	for i in mini(data.size(), SAVED_TEAMS):
		if typeof(data[i]) != TYPE_DICTIONARY:
			continue
		var worn := {}
		var raw: Dictionary = data[i].get("gear", {})
		for uid in raw:
			worn[int(uid)] = _int_list(raw[uid], GEAR_SLOTS.size())
		saved_teams[i] = {"slots": _int_list(data[i].get("slots", []), TEAM_SIZE), "gear": worn}


func _int_list(from: Array, size: int) -> Array:
	var out: Array = []
	for i in size:
		out.append(int(from[i]) if i < from.size() else -1)
	return out


func level_up(uid: int) -> bool:
	var e := entry(uid)
	if e.is_empty():
		return false
	var cost := level_up_cost(e)
	if not spend(0, cost):
		return false
	e["spent"] = int(e.get("spent", 0)) + cost
	e["xp"] = 0.0
	_gain_levels(e, 1)
	return true


## amount: 1.0 fills one whole level. Used by XP scrolls.
func add_xp(uid: int, amount: float) -> void:
	var e := entry(uid)
	var total: float = float(e.get("xp", 0.0)) + amount + 0.0001  # so ten times 0.1 is a level
	e["xp"] = maxf(0.0, total - floorf(total) - 0.0001)
	_gain_levels(e, int(total))


func _gain_levels(e: Dictionary, levels: int) -> void:
	e["level"] = int(e["level"]) + levels
	if levels > 0:
		Rewards.count("levels_gained", levels)
	roster_changed.emit()
	if levels > 0 and team.has(e["uid"]):
		team_changed.emit()
	save_soon()


## Awakened heroes and heroes with a sigil are never used up or sold in bulk.
func is_special(e: Dictionary) -> bool:
	return e.get("awakened", false) or e.get("sigil", "") != ""


# --- Awakening ---

func can_ever_awaken(e: Dictionary) -> bool:
	return get_data(e["id"]).rarity >= AWAKEN_MIN_RARITY


func can_awaken(e: Dictionary) -> bool:
	return can_ever_awaken(e) and not e.get("awakened", false) and int(e["level"]) >= AWAKEN_LEVEL \
		and gems >= AWAKEN_GEMS[get_data(e["id"]).rarity]


func awaken(uid: int) -> bool:
	var e := entry(uid)
	if e.is_empty() or not can_awaken(e):
		return false
	spend(1, AWAKEN_GEMS[get_data(e["id"]).rarity])
	e["awakened"] = true
	roster_changed.emit()
	if team.has(uid):
		team_changed.emit()
	save_soon()
	return true


## A duplicate of this fighter that can be merged in (not on the team, lowest level).
func star_fodder(e: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for other in roster:
		if other["uid"] == e["uid"] or other["id"] != e["id"] or on_any_team(other["uid"]) or is_fav(other) or is_special(other) or Modes.is_away(other["uid"]):
			continue
		if best.is_empty() or int(other["level"]) < int(best["level"]):
			best = other
	return best


# --- Selling --------------------------------------------------------------------------

func sell_value(e: Dictionary) -> int:
	var data := get_data(e["id"])
	var r: int = data.rarity if data else 0
	return SELL_BASE[mini(r, SELL_BASE.size() - 1)] * int(e.get("stars", 1)) + int(e.get("spent", 0)) / 2


## Gold it takes to reach a level the normal way. Only for heroes from older saves,
## which didn't remember what was paid.
func _gold_to_level(id: String, level: int) -> int:
	var total := 0
	for lv in range(1, level):
		total += level_up_cost({"id": id, "level": lv})
	return total


## At this rarity and above, selling also makes you type the fighter's name.
const SELL_TYPE_NAME_RARITY := Rarity.MYTHIC


## Selling these asks "are you sure?" first: levelled, awakened, or Legendary and up.
func sell_needs_confirm(e: Dictionary) -> bool:
	var data := get_data(e["id"])
	return int(e["level"]) > 1 or int(e.get("stars", 1)) > 1 or is_special(e) or (data != null and data.rarity >= Rarity.LEGENDARY)


## Favorites can never be sold or used up by star ups.
func is_fav(e: Dictionary) -> bool:
	return bool(e.get("fav", false))


func toggle_fav(uid: int) -> void:
	var e := entry(uid)
	if e.is_empty():
		return
	e["fav"] = not is_fav(e)
	roster_changed.emit()
	save_soon()


func can_sell(uid: int) -> bool:
	var e := entry(uid)
	return roster.size() - Modes.away_count() > 1 and not e.is_empty() and not is_fav(e) and not Modes.is_away(uid)


## Sells a fighter for gold. Its gear goes back to the inventory. Returns the gold.
func sell(uid: int) -> int:
	if not can_sell(uid):
		return 0
	var e := entry(uid)
	var value := sell_value(e)
	var slot := team.find(uid)
	if slot != -1:
		team[slot] = -1
	roster.erase(e)
	if team.count(-1) == TEAM_SIZE:
		_auto_fill_team()
	add_gold(value)
	roster_changed.emit()
	team_changed.emit()
	inventory_changed.emit()
	save_soon()
	return value


## Spare copies: Rare/Epic, level 1, 1 star, not on the team, and not your last copy.
func spare_copies() -> Array:
	var keep := {}
	for uid in team:
		if uid != -1:
			keep[entry(uid)["id"]] = true
	var out: Array = []
	for e in roster:
		var data := get_data(e["id"])
		if data == null or data.rarity > Rarity.EPIC or on_any_team(e["uid"]) or int(e["level"]) > 1 or int(e.get("stars", 1)) > 1 or is_fav(e) or is_special(e) or Modes.is_away(e["uid"]):
			continue
		if not keep.has(e["id"]):
			keep[e["id"]] = true  # keep one copy of each fighter
			continue
		out.append(e)
	return out


func sell_spares() -> int:
	var total := 0
	for e in spare_copies():
		total += sell_value(e)
		roster.erase(e)
	if total > 0:
		add_gold(total)
		roster_changed.emit()
		save_soon()
	return total


func star_up(uid: int) -> bool:
	var e := entry(uid)
	if e.is_empty() or int(e.get("stars", 1)) >= MAX_STARS:
		return false
	var fodder := star_fodder(e)
	if fodder.is_empty():
		return false
	roster.erase(fodder)  # its gear simply becomes unequipped
	e["stars"] = int(e.get("stars", 1)) + 1
	Rewards.count("fighters_awakened")
	roster_changed.emit()
	if team.has(uid):
		team_changed.emit()
	save_soon()
	return true


# --- Gear -----------------------------------------------------------------------------

func roll_gear(min_rarity := 0) -> Dictionary:
	if Content.gear.is_empty():
		return {}
	return drop_gear(Content.gear.values().pick_random(), maxi(min_rarity, Rarity.roll()))


## Gives one piece of this gear, or its salvage if auto salvage takes it.
func drop_gear(g: GearData, rarity: int) -> Dictionary:
	var it := {"uid": _uid(), "id": g.id, "rarity": mini(GEAR_TOP_RARITY, rarity), "roll": randf()}
	Rewards.count("gear_found")
	if auto_salvages(it):
		_salvage_now([it])
		gear_salvaged.emit(it)
		return it
	inventory.append(it)
	inventory_changed.emit()
	gear_dropped.emit(it)
	return it


## Every boss win calls this: Epic or better, with a small extra chance of the top
## rarity, which is guaranteed after TOP_DROP_PITY wins without one.
func roll_boss_gear() -> Dictionary:
	var lucky := randf() < TOP_DROP_CHANCE or Modes.boss_wins_without_top + 1 >= TOP_DROP_PITY
	var it := roll_gear(GEAR_TOP_RARITY if lucky else Rarity.EPIC)
	if not it.is_empty():
		Modes.boss_wins_without_top = 0 if int(it["rarity"]) >= GEAR_TOP_RARITY else Modes.boss_wins_without_top + 1
	return it


## Roster uid of the fighter wearing this item, or -1.
func equipped_by(item_uid: int) -> int:
	for e in roster:
		if e.get("gear", []).has(item_uid):
			return e["uid"]
	return -1


## Who wears what: item uid -> fighter id. Quicker than equipped_by() for a whole list.
func wearers() -> Dictionary:
	var out := {}
	for e in roster:
		for uid in e.get("gear", []):
			if uid != -1:
				out[uid] = e["id"]
	return out


## The items a fighter wears.
func worn_items(e: Dictionary) -> Array:
	return e["gear"].map(func(uid): return item(uid)).filter(func(it): return not it.is_empty())


func has_ability(it: Dictionary) -> bool:
	return Content.gear[it["id"]].ability != null and int(it["rarity"]) >= GearData.ABILITY_RARITY


func equip(entry_uid: int, item_uid: int) -> void:
	var e := entry(entry_uid)
	var it := item(item_uid)
	if e.is_empty() or it.is_empty():
		return
	var g: GearData = Content.gear[it["id"]]
	var holder := equipped_by(item_uid)
	if holder != -1:
		var o := entry(holder)
		o["gear"][o["gear"].find(item_uid)] = -1
	e["gear"][g.slot] = item_uid
	_gear_changed(entry_uid)


func unequip(entry_uid: int, slot: int) -> void:
	var e := entry(entry_uid)
	if e.is_empty():
		return
	e["gear"][slot] = -1
	_gear_changed(entry_uid)


func _gear_changed(entry_uid: int) -> void:
	inventory_changed.emit()
	roster_changed.emit()
	if team.has(entry_uid):
		team_changed.emit()
	save_soon()


# --- Gear upgrades (Forge Cores) ---

func add_forge_cores(amount: int) -> void:
	forge_cores += amount
	currency_changed.emit()


## How many times an item was upgraded.
func plus_of(it: Dictionary) -> int:
	return int(it.get("plus", 0))


## "Mythic Ember Fang +3"
func item_name(it: Dictionary) -> String:
	var text := "%s %s" % [Rarity.name_of(it["rarity"]), Content.gear[it["id"]].display_name]
	return text + (" +%d" % plus_of(it) if plus_of(it) > 0 else "")


func can_be_upgraded(it: Dictionary) -> bool:
	return int(it["rarity"]) >= UPGRADE_MIN_RARITY and plus_of(it) < UPGRADE_MAX


func upgrade_cost(it: Dictionary) -> int:
	return (plus_of(it) + 1) * int(UPGRADE_COST[int(it["rarity"])])


func upgrade_needs_copy(it: Dictionary) -> bool:
	return plus_of(it) >= UPGRADE_CORES_MAX


## Copies that an upgrade may use up: never upgraded, worn, or part of a saved team.
## The worst roll comes first.
func spare_gear_copies(it: Dictionary) -> Array:
	var out := inventory.filter(func(o): return o["uid"] != it["uid"] and o["id"] == it["id"] \
		and int(o["rarity"]) == int(it["rarity"]) and plus_of(o) == 0 \
		and can_salvage(o))
	out.sort_custom(func(a, b): return roll_of(a) < roll_of(b))
	return out


func can_pay_upgrade(it: Dictionary) -> bool:
	if upgrade_needs_copy(it):
		return not spare_gear_copies(it).is_empty()
	return forge_cores >= upgrade_cost(it)


func upgrade_gear(item_uid: int) -> bool:
	var it := item(item_uid)
	if it.is_empty() or not can_be_upgraded(it) or not can_pay_upgrade(it):
		return false
	if upgrade_needs_copy(it):
		inventory.erase(spare_gear_copies(it)[0])
	else:
		add_forge_cores(-upgrade_cost(it))
	it["plus"] = plus_of(it) + 1
	_gear_changed(equipped_by(item_uid))
	return true


# --- Gear grades and reforging (ore) ---

## How well an item rolled: 0 = worst, 1 = best. Gear from older saves is average.
func roll_of(it: Dictionary) -> float:
	return float(it.get("roll", 0.5))


func grade_index(roll: float) -> int:
	for i in GRADES.size():
		if roll >= GRADE_FROM[i]:
			return i
	return GRADES.size() - 1


func grade_of(it: Dictionary) -> String:
	return GRADES[grade_index(roll_of(it))]


func can_reforge(it: Dictionary) -> bool:
	return Bag.ore >= REFORGE_ORE[int(it["rarity"])] and not it.has("offer")


## Pays ore for a new roll. It waits in the item's "offer" until you choose.
func reforge(item_uid: int) -> bool:
	var it := item(item_uid)
	if it.is_empty() or not can_reforge(it):
		return false
	Bag.add_ore(-REFORGE_ORE[int(it["rarity"])])
	it["offer"] = randf()
	inventory_changed.emit()
	save_soon()
	return true


func answer_reforge(item_uid: int, use_new: bool) -> void:
	var it := item(item_uid)
	if not it.has("offer"):
		return
	if use_new:
		it["roll"] = it["offer"]
	it.erase("offer")
	if use_new:
		_gear_changed(equipped_by(item_uid))
	else:
		inventory_changed.emit()
		save_soon()


# --- Gear crafting (world fragments) ---

func fragments_of(world: WorldData) -> int:
	return int(fragments.get(world.id, 0))


func add_fragments(world: WorldData, amount: int) -> void:
	fragments[world.id] = fragments_of(world) + amount


## Fragments a won wave gives.
func wave_fragments(boss: bool) -> int:
	return FRAGMENTS_PER_BOSS if boss else FRAGMENTS_PER_WAVE


func can_craft(world: WorldData, rarity: int) -> bool:
	return rarity <= mini(world.craft_rarity, GEAR_TOP_RARITY) and fragments_of(world) >= CRAFT_COST[rarity]


## Pays with the world's fragments. Returns the new item, or {} if it can't be made.
func craft_gear(world: WorldData, gear_id: String, rarity: int) -> Dictionary:
	if not Content.gear.has(gear_id) or not can_craft(world, rarity):
		return {}
	add_fragments(world, -CRAFT_COST[rarity])
	var it := {"uid": _uid(), "id": gear_id, "rarity": rarity, "roll": randf()}
	inventory.append(it)
	inventory_changed.emit()
	save_soon()
	return it


func salvage_value(it: Dictionary) -> int:
	return 20 * (int(it["rarity"]) + 1) * (int(it["rarity"]) + 1)


## Worn gear and gear that any saved team uses can't be salvaged.
func can_salvage(it: Dictionary) -> bool:
	return equipped_by(it["uid"]) == -1 and teams_using_item(it["uid"]).is_empty()


## What salvaging these items gives: {"gold", "ore", "gems"}.
func salvage_worth(items: Array) -> Dictionary:
	var out := {"gold": 0, "ore": 0, "gems": 0}
	for it in items:
		out["gold"] += salvage_value(it)
		out["ore"] += SALVAGE_ORE[int(it["rarity"])]
		out["gems"] += SALVAGE_GEMS[int(it["rarity"])]
	return out


## Turns items into gold, ore and gems. Skips anything in use. Returns what it gave.
func salvage(item_uids: Array) -> Dictionary:
	var items: Array = item_uids.map(func(uid): return item(uid)).filter(func(it): return not it.is_empty() and can_salvage(it))
	for it in items:
		inventory.erase(it)
	var worth := _salvage_now(items)
	inventory_changed.emit()
	save_soon()
	return worth


func _salvage_now(items: Array) -> Dictionary:
	var worth := salvage_worth(items)
	add_gold(worth["gold"])
	add_gems(worth["gems"])
	Bag.add_ore(worth["ore"])
	return worth


## Auto salvage keeps a list of "rarity:grade" boxes in the settings. New drops in
## one of them are salvaged on the spot. Crafted and Secret gear never is.
func auto_salvages(it: Dictionary) -> bool:
	return int(it["rarity"]) < Rarity.SECRET and salvage_box_on(int(it["rarity"]), grade_index(roll_of(it)))


func salvage_box_on(rarity: int, grade: int) -> bool:
	return settings["auto_salvage"].has("%d:%d" % [rarity, grade])


func toggle_salvage_box(rarity: int, grade: int) -> void:
	var boxes: Array = settings["auto_salvage"].duplicate()
	var key := "%d:%d" % [rarity, grade]
	if boxes.has(key):
		boxes.erase(key)
	else:
		boxes.append(key)
	set_setting("auto_salvage", boxes)


# --- Index rewards ---

func index_reward_ready() -> bool:
	return index_claimed < INDEX_GOALS.size() and unique_owned() >= INDEX_GOALS[index_claimed]


## Claims the next reward. Returns the gems.
func claim_index_reward() -> int:
	if not index_reward_ready():
		return 0
	var amount: int = INDEX_GEMS[index_claimed]
	index_claimed += 1
	add_gems(amount)
	save_soon()
	return amount


# --- Waves ------------------------------------------------------------------------------

func wave_gold(w: int, enemy_count: int, boss: bool) -> int:
	return (8 + 3 * w) * enemy_count * (8 if boss else 1)


func on_wave_cleared(reward: int, boss: bool) -> void:
	add_fragments(Content.world_for_wave(wave), wave_fragments(boss))
	add_gold(reward)
	if boss:
		Rewards.count("bosses_beaten")
		add_gems(BOSS_GEMS + int(wave / 5.0))
		roll_boss_gear()
	elif randf() < WAVE_DROP_CHANCE:
		roll_gear()
	Bag.on_wave_won(boss)
	wave += 1
	best_wave = maxi(best_wave, wave)
	Rewards.count("waves_cleared")
	wave_changed.emit(wave)
	check_unlocks(boss)


## The endless waves start over from wave 1. best_wave stays, so unlocks, records
## and offline gold are never lost.
func on_team_wiped() -> void:
	wave = 1
	wave_changed.emit(wave)


# --- Secret unlocks ---------------------------------------------------------------------

## Grants any fighter whose unlock condition is now met.
func check_unlocks(boss_cleared := false) -> void:
	for f in Content.fighters.values():
		if f.unlock_type == 0 or owns(f.id):
			continue
		var ok := false
		match f.unlock_type:
			1: ok = best_wave >= f.unlock_value
			2: ok = boss_cleared and team_tag_count(f.unlock_tag) >= f.unlock_value
			3: ok = unique_owned() >= f.unlock_value
			4: ok = total_summons >= f.unlock_value
		if ok:
			var e := _add_to_roster(f.id)
			roster_changed.emit()
			fighter_unlocked.emit(e, f)
			save_soon()


func unlock_text(f: FighterData) -> String:
	match f.unlock_type:
		1: return "Reach wave %d" % f.unlock_value
		2: return "Beat a boss with %d+ %s fighters" % [f.unlock_value, f.unlock_tag]
		3: return "Own %d different fighters" % f.unlock_value
		4: return "Summon %d times" % f.unlock_value
	return ""


# --- Settings ---------------------------------------------------------------------------

## Everything in the Settings menu (see Options), plus battle speed and auto-sell.
func _default_settings() -> Dictionary:
	var out := Options.defaults()
	out.merge({"speed": 1, "auto_sell": [], "auto_salvage": []})
	return out


func set_setting(key: String, value) -> void:
	settings[key] = value
	settings_changed.emit()
	save_soon()


# --- Save / load ------------------------------------------------------------------------

## Saves within a second. Upgrading quickly then writes the file once, not on every click.
func save_soon() -> void:
	if not _save_waiting:
		_save_waiting = true
		_soon_timer.start()


func save_game() -> void:
	_save_waiting = false
	_soon_timer.stop()
	var data := {
		"version": SAVE_VERSION,
		"gold": gold, "gems": gems, "wave": wave, "best_wave": best_wave,
		"total_summons": total_summons, "pity": pity, "next_uid": next_uid,
		"mythic_tokens": mythic_tokens, "secret_tokens": secret_tokens, "forge_cores": forge_cores, "mythic_points": mythic_points,
		"roster": roster, "team": team, "team_index": team_index, "saved_teams": saved_teams, "fragments": fragments, "inventory": inventory, "settings": settings,
		"rewards": Rewards.to_save(),
		"modes": Modes.to_save(),
		"story": Story.to_save(),
		"bag": Bag.to_save(),
		"sigils": Sigils.to_save(),
		"index_claimed": index_claimed,
		"last_seen": Time.get_unix_time_from_system(),
	}
	_write_save(JSON.stringify(data, "\t"))


## Writes a new file first and then swaps it in, so the old save stays whole until
## the new one is complete.
func _write_save(text: String) -> void:
	var new_path := _save_path + ".new"
	var f := FileAccess.open(new_path, FileAccess.WRITE)
	var ok := f != null and f.store_string(text)
	if ok:
		f.flush()
		ok = f.get_error() == OK
		f.close()
	if not ok:  # the disk is full, for example
		push_warning("Couldn't save the game. The last save is still there.")
		return
	var backup_due := _backup_made < 0 or Time.get_ticks_msec() - _backup_made > BACKUP_MINUTES * 60000.0
	if backup_due and FileAccess.file_exists(_save_path):
		DirAccess.rename_absolute(_save_path, _backup_path())
		_backup_made = Time.get_ticks_msec()
	DirAccess.rename_absolute(new_path, _save_path)


func _backup_path() -> String:
	return _save_path + ".backup"


## The save as a Dictionary, or the backup if the save is damaged or missing.
## Returns {} if there is neither.
func _read_save() -> Dictionary:
	loaded_backup = false
	var data := _read_file(_save_path)
	if not data.is_empty():
		return data
	if FileAccess.file_exists(_save_path):
		push_warning("Save file unreadable, trying the backup.")
		# Kept for a rescue by hand, and out of the way so it never becomes the backup.
		DirAccess.rename_absolute(_save_path, _save_path + ".damaged")
	data = _read_file(_backup_path())
	if not data.is_empty():
		loaded_backup = true
		_backup_made = Time.get_ticks_msec()  # don't replace it right away
	return data


## Returns {} if the file is missing, damaged, or has no heroes in it.
func _read_file(path: String) -> Dictionary:
	var json := JSON.new()
	if not FileAccess.file_exists(path) or json.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	var data = json.data
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("roster")) != TYPE_ARRAY or data["roster"].is_empty():
		return {}
	return data


func _delete_save() -> void:
	for path in [_save_path, _backup_path()]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	_backup_made = -1


func load_game() -> void:
	var parsed := _read_save()
	if parsed.is_empty():
		_new_game()
		return
	var version := int(parsed.get("version", 1))
	gold = int(parsed.get("gold", START_GOLD))
	gems = int(parsed.get("gems", START_GEMS))
	wave = int(parsed.get("wave", 1))
	best_wave = int(parsed.get("best_wave", wave))
	total_summons = int(parsed.get("total_summons", 0))
	next_uid = int(parsed.get("next_uid", 1))
	mythic_tokens = int(parsed.get("mythic_tokens", 0))
	secret_tokens = int(parsed.get("secret_tokens", 0))
	forge_cores = int(parsed.get("forge_cores", 0))
	index_claimed = int(parsed.get("index_claimed", 0))
	mythic_points = {}
	var saved_points = parsed.get("mythic_points", {})
	if typeof(saved_points) == TYPE_DICTIONARY:
		for k in saved_points:
			mythic_points[str(k)] = int(saved_points[k])
	var saved_settings = parsed.get("settings", {})
	if typeof(saved_settings) == TYPE_DICTIONARY:
		settings.merge(saved_settings, true)
		Options.repair(settings)
	pity = {}
	var saved_pity = parsed.get("pity", {})
	if typeof(saved_pity) == TYPE_DICTIONARY:
		for k in saved_pity:
			pity[str(k)] = int(saved_pity[k])
	elif typeof(saved_pity) in [TYPE_INT, TYPE_FLOAT]:
		pity["standard"] = int(saved_pity)  # v1 had one pity counter for the only banner

	roster = []
	var index_to_uid := {}  # version 1 saves stored team as roster indices
	var raw_roster: Array = parsed.get("roster", [])
	for i in raw_roster.size():
		var r = raw_roster[i]
		if typeof(r) != TYPE_DICTIONARY or get_data(str(r.get("id", ""))) == null:
			continue
		var uid := int(r.get("uid", -1))
		if uid <= 0:
			uid = _uid()
		next_uid = maxi(next_uid, uid + 1)
		var gear_uids: Array = [-1, -1, -1]
		var raw_gear = r.get("gear", [])
		if typeof(raw_gear) == TYPE_ARRAY:
			for s in mini(raw_gear.size(), 3):
				gear_uids[s] = int(raw_gear[s])
		roster.append({"uid": uid, "id": str(r["id"]), "level": int(r.get("level", 1)), "stars": int(r.get("stars", 1)), "gear": gear_uids, "fav": bool(r.get("fav", false)),
			"xp": clampf(float(r.get("xp", 0.0)), 0.0, 0.999), "spent": int(r.get("spent", _gold_to_level(str(r["id"]), int(r.get("level", 1))))),
			"awakened": bool(r.get("awakened", false)), "sigil": str(r.get("sigil", ""))})
		index_to_uid[i] = uid

	inventory = []
	for it in parsed.get("inventory", []):
		if typeof(it) == TYPE_DICTIONARY and Content.gear.has(str(it.get("id", ""))):
			var uid := int(it.get("uid", _uid()))
			next_uid = maxi(next_uid, uid + 1)
			var loaded := {"uid": uid, "id": str(it["id"]), "rarity": int(it.get("rarity", 0)), "plus": plus_of(it), "roll": roll_of(it)}
			if it.has("offer"):
				loaded["offer"] = float(it["offer"])
			inventory.append(loaded)

	team = [-1, -1, -1, -1]
	var saved_team: Array = parsed.get("team", [])
	for i in mini(saved_team.size(), TEAM_SIZE):
		var v := int(saved_team[i])
		if version < 2:
			team[i] = index_to_uid.get(v, -1)
		else:
			team[i] = v if not entry(v).is_empty() else -1
	team_index = clampi(int(parsed.get("team_index", 0)), 0, SAVED_TEAMS - 1)
	_load_saved_teams(parsed.get("saved_teams", null))
	fragments = {}
	var saved_fragments = parsed.get("fragments", {})
	if typeof(saved_fragments) == TYPE_DICTIONARY:
		for k in saved_fragments:
			fragments[str(k)] = int(saved_fragments[k])
	if roster.is_empty():
		_new_game()
		return
	Modes.load_save(parsed.get("modes", null))
	Story.load_save(parsed.get("story", null))
	Bag.load_save(parsed.get("bag", null))
	Sigils.load_save(parsed.get("sigils", null))
	Rewards.load_save(parsed.get("rewards", null))
	_apply_offline_earnings(float(parsed.get("last_seen", 0.0)))


func _new_game() -> void:
	gold = START_GOLD
	gems = START_GEMS
	wave = 1
	best_wave = 1
	total_summons = 0
	pity = {}
	mythic_tokens = 0
	secret_tokens = 0
	forge_cores = 0
	index_claimed = 0
	mythic_points = {}
	roster = []
	inventory = []
	next_uid = 1
	team = [-1, -1, -1, -1]
	team_index = 0
	saved_teams = [null, null, null, null]
	fragments = {}
	var starter_id := STARTER_ID if Content.fighters.has(STARTER_ID) else str(Content.fighters.keys()[0])
	Modes.load_save(null)
	Story.load_save(null)
	Bag.load_save(null)
	Sigils.load_save(null)
	team[0] = _add_to_roster(starter_id)["uid"]
	Rewards.load_save(null)
	save_soon()


## Gold from one normal wave at the player's best wave. Used for offline gold and gifts.
func farm_wave_gold() -> int:
	var farm_wave := maxi(1, best_wave - 1)
	var enemies := clampi(1 + int(farm_wave / 3.0), 1, 4)
	return wave_gold(farm_wave, enemies, false)


func _apply_offline_earnings(last_seen: float) -> void:
	if last_seen <= 0.0:
		return
	var away := Time.get_unix_time_from_system() - last_seen
	if away < 60.0:
		return
	offline_seconds = int(minf(away, OFFLINE_CAP_SECONDS))
	var per_second := float(farm_wave_gold()) / SECONDS_PER_WAVE
	offline_gold_earned = int(per_second * offline_seconds * OFFLINE_RATE)
	gold += offline_gold_earned


## Wipes the save (F9 in game). Dev helper.
func reset_save() -> void:
	_delete_save()
	offline_gold_earned = 0
	_new_game()
	currency_changed.emit()
	roster_changed.emit()
	inventory_changed.emit()
	team_changed.emit()
	wave_changed.emit(wave)
	save_wiped.emit()
