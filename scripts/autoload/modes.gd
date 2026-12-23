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
## Gems for hatching a pet that is already at max level.
const PET_SPARE_GEMS := 20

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
## Pet id -> level.
var pets: Dictionary = {}
## Id of the pet with the team, "" for none.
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


## Opens one egg. Returns {"pet": PetData, "level": int, "gems": int}, or {} without eggs.
## gems is only above 0 when the pet was already at max level.
func hatch() -> Dictionary:
	if eggs <= 0 or Content.pets.is_empty():
		return {}
	eggs -= 1
	var pet := _roll_pet()
	var level := pet_level(pet.id)
	var gems := 0
	if level >= PET_MAX_LEVEL:
		gems = PET_SPARE_GEMS
		Game.add_gems(gems)
	else:
		level += 1
		pets[pet.id] = level
	if active_pet == "":
		active_pet = pet.id
	_pets_changed()
	return {"pet": pet, "level": level, "gems": gems}


func _roll_pet() -> PetData:
	for r in range(Rarity.roll(), -1, -1):
		var pool := Content.pets.values().filter(func(p): return p.rarity == r)
		if not pool.is_empty():
			return pool.pick_random()
	return Content.pets.values()[0]


## 0 = not owned.
func pet_level(id: String) -> int:
	return int(pets.get(id, 0))


func set_active_pet(id: String) -> void:
	active_pet = id if pets.has(id) else ""
	_pets_changed()


## A pet's team bonus as fractions (0.05 = +5%) at a level.
func bonus_of(pet: PetData, level: int) -> Dictionary:
	var m := (1.0 + PET_LEVEL_BONUS * (maxi(level, 1) - 1)) / 100.0
	return {"atk": pet.atk * m, "hp": pet.hp * m, "speed": pet.speed * m, "crit": pet.crit * m}


## The active pet's bonus for the whole team.
func pet_bonus() -> Dictionary:
	if not Content.pets.has(active_pet):
		return {"atk": 0.0, "hp": 0.0, "speed": 0.0, "crit": 0.0}
	return bonus_of(Content.pets[active_pet], pet_level(active_pet))


func _pets_changed() -> void:
	changed.emit()
	Game.team_changed.emit()  # the fighters' stats changed
	Game.save_game()


# --- Save / load (called by Game) ------------------------------------------------------------

func to_save() -> Dictionary:
	return {
		"tower_floor": tower_floor, "rush_rank": rush_rank, "boss_wins_without_top": boss_wins_without_top,
		"boss_record": boss_record, "boss_date": boss_date, "boss_today": boss_today,
		"boss_level": boss_level, "boss_goals_paid": boss_goals_paid,
		"trips": trips, "eggs": eggs, "pets": pets, "active_pet": active_pet,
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
	pets = {}
	var saved_pets: Dictionary = data.get("pets", {})
	for id in saved_pets:
		if Content.pets.has(str(id)):
			pets[str(id)] = int(saved_pets[id])
	active_pet = str(data.get("active_pet", ""))
	if not pets.has(active_pet):
		active_pet = ""
	changed.emit()
