extends Node
## Everything next to the normal waves (autoloaded as "Modes"): challenge tower,
## daily boss, Boss Rush, expeditions and pets. The fights themselves run in Battle.
## Game saves this inside the main save file through to_save() and load_save().

## Something here changed: panels and button badges should redraw.
signal changed

# --- Challenge tower knobs
## Best wave needed to open the tower.
const TOWER_UNLOCK_WAVE := 20
## Floor 1 is as strong as this wave, and every floor adds TOWER_WAVES_PER_FLOOR.
const TOWER_START_WAVE := 16
const TOWER_WAVES_PER_FLOOR := 2
const TOWER_BOSS_EVERY := 10

# --- Daily boss knobs
const DAILY_BOSS_UNLOCK_WAVE := 10
const DAILY_BOSS_SECONDS := 60.0
## Damage goals, as a share of a normal boss's HP at your best wave that day.
const DAILY_BOSS_GOALS := [0.1, 0.2, 0.35, 0.6, 1.0]
const DAILY_BOSS_GEMS := [2, 3, 4, 5, 6]
## Far more HP than anyone can remove, so the score has no ceiling.
const DAILY_BOSS_HP := 200.0

# --- Boss Rush knobs (late game: hard, and pays the material for gear upgrades)
const RUSH_UNLOCK_WAVE := 60
const RUSH_BOSSES := 8
## Rank 1's first boss is as strong as this wave. Every boss adds
## RUSH_WAVES_PER_BOSS, and every rank adds RUSH_WAVES_PER_RANK.
const RUSH_START_WAVE := 55
const RUSH_WAVES_PER_BOSS := 2
const RUSH_WAVES_PER_RANK := 4
## Survivors heal this share of their HP between bosses. The fallen stay down.
const RUSH_HEAL := 0.3
## A boss still standing after RUSH_ENRAGE_AFTER seconds hits RUSH_ENRAGE_BONUS
## harder, and again every RUSH_ENRAGE_EVERY seconds.
const RUSH_ENRAGE_AFTER := 45.0
const RUSH_ENRAGE_EVERY := 10.0
const RUSH_ENRAGE_BONUS := 0.25
## Forge Cores for each boss beaten, kept even if the run fails.
const RUSH_CORES := [1, 1, 1, 1, 2, 2, 3, 3]
## Extra cores for beating all of them. Each rank above 1 adds RUSH_CLEAR_CORES_PER_RANK.
const RUSH_CLEAR_CORES := 10
const RUSH_CLEAR_CORES_PER_RANK := 2

# --- Expedition knobs
const EXPEDITION_SLOTS := 3
## Extra gold per rarity step above Rare (0.25 = +25%).
const EXPEDITION_RARITY_BONUS := 0.25

# --- Pet knobs
const EGG_GEM_COST := 100
const PET_MAX_LEVEL := 5
## Each level past 1 adds this share of the pet's bonus.
const PET_LEVEL_BONUS := 0.25
## Chance that an egg holds a shiny pet: different colours, same stats.
const SHINY_CHANCE := 0.02
## Gems for selling a spare pet, by rarity (Rare..Secret). Shiny ones pay SHINY_SELL times more.
const PET_SELL_GEMS := [5, 10, 25, 80, 300]
const SHINY_SELL := 5
## Trinket capsules: gems each, and the chance in percent per rarity (Rare..Mythic).
const CAPSULE_GEMS := 50
const TRINKET_WEIGHTS := [50.0, 30.0, 15.0, 5.0]

## The next floor to beat.
var tower_floor := 1
## The Boss Rush rank being tried. Beating all bosses moves up one.
var rush_rank := 1
## Boss wins since the last gear drop of the top rarity (see Game.roll_boss_gear).
var boss_wins_without_top := 0
## Best daily boss damage ever.
var boss_record := 0
## Date of the numbers below.
var boss_date := ""
## Best damage today.
var boss_today := 0
## Strength of today's boss. Fixed for the day so the goals don't move.
var boss_level := 1
## Goals already paid today.
var boss_goals_paid := 0
## Trips under way: slot -> {"id": expedition id, "uid": roster uid, "ends": unix time}
var trips: Dictionary = {}
var eggs := 0
## Pet key -> level. The key is the pet's id, plus SHINY_MARK for a shiny one.
var pets: Dictionary = {}
## Pet key -> spare copies, to fuse or sell.
var pet_spares: Dictionary = {}
## Trinket id -> how many you own.
var trinkets: Dictionary = {}
## Pet key -> id of the trinket it wears.
var worn_trinkets: Dictionary = {}
## Key of the pet with the team, "" for none.
var active_pet := ""


# --- Challenge tower ------------------------------------------------------------------

func tower_unlocked() -> bool:
	return Game.best_wave >= TOWER_UNLOCK_WAVE


func tower_is_boss(level: int) -> bool:
	return level % TOWER_BOSS_EVERY == 0


## The wave a floor is as strong as.
func tower_wave(level: int) -> int:
	return TOWER_START_WAVE + (level - 1) * TOWER_WAVES_PER_FLOOR


## Each block of ten floors looks like the next world.
func tower_world(level: int) -> WorldData:
	return Content.worlds[int((level - 1) / float(TOWER_BOSS_EVERY)) % Content.worlds.size()]


## Prizes grow with the floor: gear every 5th, an egg every 10th, a Mythic Token every 25th.
func tower_gift(level: int) -> GiftData:
	var gift := GiftData.new()
	gift.gems = 5 + int(level / 2.0)
	gift.gold_waves = 3 + int(level / 5.0)
	if level % 5 == 0:
		gift.gear_rarity = Rarity.EPIC if level < 20 else (Rarity.LEGENDARY if level < 50 else Rarity.MYTHIC)
	if level % 10 == 0:
		gift.eggs = 1
	if level % 25 == 0:
		gift.mythic_tokens = 1
	return gift


## Pays the current floor and moves up. Returns the prize as text.
func tower_floor_cleared() -> String:
	var gift := tower_gift(tower_floor)
	if tower_is_boss(tower_floor):
		Rewards.count("bosses_beaten")
		Game.roll_boss_gear()
	tower_floor += 1
	changed.emit()
	return Rewards.give(gift)


# --- Daily boss ------------------------------------------------------------------------

func daily_boss_unlocked() -> bool:
	return Game.best_wave >= DAILY_BOSS_UNLOCK_WAVE


## Starts a new day if the date changed.
func check_boss_day() -> void:
	if boss_date == Rewards.today():
		return
	boss_date = Rewards.today()
	boss_today = 0
	boss_goals_paid = 0
	boss_level = maxi(1, Game.best_wave)


## The world whose boss is up today. They take turns.
func daily_boss_world() -> WorldData:
	var list := Content.worlds.filter(func(w): return w.boss != null)
	var day := int(Time.get_unix_time_from_datetime_string(Rewards.today()) / 86400.0)
	return list[day % list.size()]


## HP of a normal boss of today's kind and strength. Goals are shares of this.
func daily_boss_base_hp() -> float:
	return Battle.enemy_hp(boss_level) * daily_boss_world().boss.hp_mult


func boss_goal(i: int) -> int:
	return maxi(1, int(daily_boss_base_hp() * DAILY_BOSS_GOALS[i]))


func boss_gift(i: int) -> GiftData:
	var gift := GiftData.new()
	gift.gems = DAILY_BOSS_GEMS[i]
	if i == 3:
		gift.gear_rarity = Rarity.EPIC
	elif i == 4:
		gift.eggs = 1
	return gift


## Records a finished attempt and pays goals reached for the first time today.
## Returns {"record": bool, "prizes": Array of text}.
func daily_boss_finished(damage: int) -> Dictionary:
	var record := damage > boss_record
	boss_record = maxi(boss_record, damage)
	boss_today = maxi(boss_today, damage)
	var prizes: Array[String] = []
	while boss_goals_paid < DAILY_BOSS_GOALS.size() and boss_today >= boss_goal(boss_goals_paid):
		boss_goals_paid += 1
		prizes.append(Rewards.give(boss_gift(boss_goals_paid - 1)))
	changed.emit()
	Game.save_game()
	return {"record": record, "prizes": prizes}


# --- Boss Rush ---------------------------------------------------------------------------

func rush_unlocked() -> bool:
	return Game.best_wave >= RUSH_UNLOCK_WAVE


## The wave a rush boss is as strong as. index: 0 = first boss.
func rush_wave(rank: int, index: int) -> int:
	return RUSH_START_WAVE + (rank - 1) * RUSH_WAVES_PER_RANK + index * RUSH_WAVES_PER_BOSS


## The worlds' bosses take turns.
func rush_world(index: int) -> WorldData:
	var list := Content.worlds.filter(func(w): return w.boss != null)
	return list[index % list.size()]


func rush_clear_cores(rank: int) -> int:
	return RUSH_CLEAR_CORES + (rank - 1) * RUSH_CLEAR_CORES_PER_RANK


## Pays one beaten boss: Forge Cores and boss gear. The last one also pays the
## clear bonus and raises the rank. Returns the cores given.
func rush_boss_beaten(index: int) -> int:
	var cores: int = RUSH_CORES[index]
	Rewards.count("bosses_beaten")
	Game.roll_boss_gear()
	if index == RUSH_BOSSES - 1:
		cores += rush_clear_cores(rush_rank)
		Game.roll_gear(Rarity.LEGENDARY)
		rush_rank += 1
	Game.add_forge_cores(cores)
	changed.emit()
	Game.save_game()
	return cores


# --- Expeditions --------------------------------------------------------------------------
# Uses the PC clock, like the daily rewards. Fine while the game is single-player.

func expedition(id: String) -> ExpeditionData:
	for x in Content.expeditions:
		if x.id == id:
			return x
	return null


func is_away(uid: int) -> bool:
	for t in trips.values():
		if t["uid"] == uid:
			return true
	return false


func away_count() -> int:
	return trips.size()


## Fighters free to go: not on any saved team and not already away. Rarest first.
func idle_fighters() -> Array:
	var out := Game.roster.filter(func(e): return not Game.on_any_team(e["uid"]) and not is_away(e["uid"]))
	out.sort_custom(func(a, b): return Game.get_data(a["id"]).rarity > Game.get_data(b["id"]).rarity)
	return out


## What this fighter would bring back.
func expedition_gift(x: ExpeditionData, uid: int) -> GiftData:
	var gift := x.duplicate() as ExpeditionData
	var e := Game.entry(uid)
	if not e.is_empty():
		gift.gold_waves = int(x.gold_waves * (1.0 + EXPEDITION_RARITY_BONUS * Game.get_data(e["id"]).rarity))
	return gift


func send(slot: int, id: String, uid: int) -> bool:
	var x := expedition(id)
	if x == null or trips.has(slot) or is_away(uid) or Game.on_any_team(uid) or Game.entry(uid).is_empty():
		return false
	trips[slot] = {"id": id, "uid": uid, "ends": Time.get_unix_time_from_system() + x.hours * 3600.0}
	_trips_changed()
	return true


func seconds_left(slot: int) -> int:
	return maxi(0, ceili(float(trips[slot]["ends"]) - Time.get_unix_time_from_system()))


## Collects a finished trip. Returns the prize as text ("" if it isn't back yet).
func collect(slot: int) -> String:
	if not trips.has(slot) or seconds_left(slot) > 0:
		return ""
	var trip: Dictionary = trips[slot]
	var gift := expedition_gift(expedition(trip["id"]), trip["uid"])
	trips.erase(slot)
	var text := Rewards.give(gift)
	_trips_changed()
	return text


## Brings a fighter home early, with nothing.
func call_back(slot: int) -> void:
	trips.erase(slot)
	_trips_changed()


func trips_ready() -> int:
	return trips.keys().filter(func(slot): return seconds_left(slot) == 0).size()


func _trips_changed() -> void:
	changed.emit()
	Game.roster_changed.emit()
	Game.save_game()


# --- Pets ------------------------------------------------------------------------------------

func add_eggs(amount: int) -> void:
	if amount > 0:
		eggs += amount
		changed.emit()


func buy_egg() -> bool:
	if not Game.spend(1, EGG_GEM_COST):
		return false
	add_eggs(1)
	Game.save_game()
	return true


const SHINY_MARK := "+shiny"


## Opens one egg. A pet you already own becomes a spare copy.
## Returns {"key": pet key, "new": bool}, or {} without eggs.
func hatch() -> Dictionary:
	if eggs <= 0 or Content.pets.is_empty():
		return {}
	eggs -= 1
	var key := _roll_pet().id + (SHINY_MARK if randf() < SHINY_CHANCE else "")
	var is_new := not pets.has(key)
	if is_new:
		pets[key] = 1
	else:
		pet_spares[key] = spares_of(key) + 1
	if active_pet == "":
		active_pet = key
	_pets_changed(is_new and active_pet == key)
	return {"key": key, "new": is_new}


func _roll_pet() -> PetData:
	for r in range(Rarity.roll(), -1, -1):
		var pool := Content.pets.values().filter(func(p): return p.rarity == r)
		if not pool.is_empty():
			return pool.pick_random()
	return Content.pets.values()[0]


func is_shiny(key: String) -> bool:
	return key.ends_with(SHINY_MARK)


## The pet behind a key, or null.
func pet_of(key: String) -> PetData:
	return Content.pets.get(key.trim_suffix(SHINY_MARK), null)


func pet_name(key: String) -> String:
	return ("Shiny " if is_shiny(key) else "") + pet_of(key).display_name


## 0 = not owned.
func pet_level(key: String) -> int:
	return int(pets.get(key, 0))


func spares_of(key: String) -> int:
	return int(pet_spares.get(key, 0))


func can_fuse(key: String) -> bool:
	return spares_of(key) > 0 and pet_level(key) < PET_MAX_LEVEL


## Uses up one spare copy to raise the pet's level.
func fuse(key: String) -> bool:
	if not can_fuse(key):
		return false
	pet_spares[key] -= 1
	pets[key] = pet_level(key) + 1
	_pets_changed(key == active_pet)
	return true


func spare_gems(key: String) -> int:
	return PET_SELL_GEMS[pet_of(key).rarity] * (SHINY_SELL if is_shiny(key) else 1)


func sell_spare(key: String) -> int:
	if spares_of(key) <= 0:
		return 0
	pet_spares[key] -= 1
	Game.add_gems(spare_gems(key))
	_pets_changed(false)
	return spare_gems(key)


## Copies that can't be fused any more, because the pet will be at max level without them.
func extra_spares(key: String) -> int:
	return maxi(0, spares_of(key) - (PET_MAX_LEVEL - pet_level(key)))


## Gems for selling every extra copy. With `sell` on, it sells them.
func extras_worth(sell := false) -> int:
	var total := 0
	for key in pets:
		var extra := extra_spares(key)
		total += extra * spare_gems(key)
		if sell and extra > 0:
			pet_spares[key] -= extra
	if sell and total > 0:
		Game.add_gems(total)
		_pets_changed(false)
	return total


func set_active_pet(key: String) -> void:
	active_pet = key if pets.has(key) else ""
	_pets_changed()


## A pet's team bonus as fractions (0.05 = +5%) at a level.
func bonus_of(pet: PetData, level: int) -> Dictionary:
	var m := (1.0 + PET_LEVEL_BONUS * (maxi(level, 1) - 1)) / 100.0
	return {"atk": pet.atk * m, "hp": pet.hp * m, "speed": pet.speed * m, "crit": pet.crit * m}


## The active pet's bonus for the whole team, with its trinket.
func pet_bonus() -> Dictionary:
	if pet_of(active_pet) == null:
		return {"atk": 0.0, "hp": 0.0, "speed": 0.0, "crit": 0.0}
	var out := bonus_of(pet_of(active_pet), pet_level(active_pet))
	var t := trinket_of(active_pet)
	if t:
		out["atk"] += t.power / 100.0
		out["hp"] += t.power / 100.0
	return out


# --- Trinkets (worn by pets) ---

## The trinket a pet wears, or null.
func trinket_of(key: String) -> TrinketData:
	return Content.trinkets.get(worn_trinkets.get(key, ""), null)


func trinket_count(id: String) -> int:
	return int(trinkets.get(id, 0))


## Copies that no pet wears.
func free_trinkets(id: String) -> int:
	return trinket_count(id) - worn_trinkets.values().count(id)


## Buys and opens capsules. Returns the trinkets inside, or [] without the gems.
func open_capsules(count: int) -> Array:
	if not Game.spend(1, CAPSULE_GEMS * count):
		return []
	var out: Array = []
	for i in count:
		var rarity := Rarity.roll(TRINKET_WEIGHTS)
		var t: TrinketData = Content.trinkets.values().filter(func(x): return x.rarity == rarity).pick_random()
		trinkets[t.id] = trinket_count(t.id) + 1
		out.append(t)
	_pets_changed(false)
	return out


## Puts a trinket on a pet. "" takes it off.
func wear_trinket(key: String, id: String) -> void:
	if id == "":
		worn_trinkets.erase(key)
	elif free_trinkets(id) > 0:
		worn_trinkets[key] = id
	_pets_changed(key == active_pet)


## new_stats: the active pet's bonus changed, so the team has to come out again.
func _pets_changed(new_stats := true) -> void:
	changed.emit()
	if new_stats:
		Game.team_changed.emit()
	Game.save_game()


# --- Save / load (called by Game) ------------------------------------------------------------

func to_save() -> Dictionary:
	return {
		"tower_floor": tower_floor, "rush_rank": rush_rank, "boss_wins_without_top": boss_wins_without_top,
		"boss_record": boss_record, "boss_date": boss_date, "boss_today": boss_today,
		"boss_level": boss_level, "boss_goals_paid": boss_goals_paid,
		"trips": trips, "eggs": eggs, "pets": pets, "active_pet": active_pet,
		"pet_spares": pet_spares, "trinkets": trinkets, "worn_trinkets": worn_trinkets,
	}


## Call after the roster is loaded. Anything but a Dictionary means a new game or an
## older save: those start with one free egg.
func load_save(saved) -> void:
	var data: Dictionary = saved if typeof(saved) == TYPE_DICTIONARY else {}
	tower_floor = maxi(1, int(data.get("tower_floor", 1)))
	rush_rank = maxi(1, int(data.get("rush_rank", 1)))
	boss_wins_without_top = int(data.get("boss_wins_without_top", data.get("boss_wins_without_secret", 0)))
	boss_record = int(data.get("boss_record", 0))
	boss_date = str(data.get("boss_date", ""))
	boss_today = int(data.get("boss_today", 0))
	boss_level = maxi(1, int(data.get("boss_level", 1)))
	boss_goals_paid = int(data.get("boss_goals_paid", 0))
	eggs = int(data.get("eggs", 1))
	trips = {}
	var saved_trips: Dictionary = data.get("trips", {})
	for key in saved_trips:
		var t: Dictionary = saved_trips[key]
		# Skip trips whose fighter or expedition file is gone.
		if expedition(str(t["id"])) != null and not Game.entry(int(t["uid"])).is_empty():
			trips[int(key)] = {"id": str(t["id"]), "uid": int(t["uid"]), "ends": float(t["ends"])}
	pets = _pet_counts(data.get("pets", {}))
	pet_spares = _pet_counts(data.get("pet_spares", {}))
	trinkets = {}
	var saved_trinkets: Dictionary = data.get("trinkets", {})
	for id in saved_trinkets:
		if Content.trinkets.has(str(id)):
			trinkets[str(id)] = int(saved_trinkets[id])
	worn_trinkets = {}
	var saved_worn: Dictionary = data.get("worn_trinkets", {})
	for key in saved_worn:
		if pets.has(key) and Content.trinkets.has(str(saved_worn[key])):
			worn_trinkets[str(key)] = str(saved_worn[key])
	active_pet = str(data.get("active_pet", ""))
	if not pets.has(active_pet):
		active_pet = ""
	changed.emit()


## Numbers per pet key, without pets whose file is gone.
func _pet_counts(from: Dictionary) -> Dictionary:
	var out := {}
	for key in from:
		if pet_of(str(key)) != null:
			out[str(key)] = int(from[key])
	return out
