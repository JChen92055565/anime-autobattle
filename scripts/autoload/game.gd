extends Node
## Global game state (autoloaded as "Game"): gold, owned fighters, team,
## wave progress, summoning and saving. UI and battle code talk to this.

signal gold_changed(gold: int)
signal roster_changed
signal team_changed
signal wave_changed(wave: int)

const SAVE_PATH := "user://save.json"
const FIGHTER_DIR := "res://data/fighters"
const STARTER_ID := "kaito"
const START_GOLD := 300

const SUMMON_COST := 100
const SUMMON_10_COST := 900
## A Legendary-or-better is guaranteed within this many summons.
const PITY_LIMIT := 50
const TEAM_SIZE := 4
const SLOT_NAMES := ["Front Left", "Front Right", "Back Left", "Back Right"]

## Offline earnings: share of the normal gold rate, and the time cap.
const OFFLINE_RATE := 0.5
const OFFLINE_CAP_SECONDS := 8 * 3600
## Rough seconds a wave takes, used for the offline estimate.
const SECONDS_PER_WAVE := 12.0

var gold: int = 0
var wave: int = 1
var best_wave: int = 1
var pity: int = 0
## Owned fighters. Each entry: {"id": String, "level": int}
var roster: Array = []
## Team slots hold roster indices, -1 for empty.
var team: Array = [-1, -1, -1, -1]
## Every FighterData by id, loaded from FIGHTER_DIR.
var fighter_db: Dictionary = {}
## Set on load if the player earned gold while away (for the welcome popup).
var offline_gold_earned: int = 0
var offline_seconds: int = 0

var _save_timer: Timer
## Real save, or a throwaway one when the game is started with `-- --test`.
var _save_path := SAVE_PATH


func _ready() -> void:
	randomize()
	if OS.get_cmdline_user_args().has("--test"):
		_save_path = "user://save_test.json"
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path))
	_load_fighter_db()
	load_game()
	_save_timer = Timer.new()
	_save_timer.wait_time = 15.0
	_save_timer.autostart = true
	_save_timer.timeout.connect(save_game)
	add_child(_save_timer)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


# --- Fighter database ---------------------------------------------------------

func _load_fighter_db() -> void:
	fighter_db.clear()
	for file in DirAccess.get_files_at(FIGHTER_DIR):
		# Exported builds rename resources to *.tres.remap.
		var fname: String = file.trim_suffix(".remap")
		if not fname.ends_with(".tres"):
			continue
		var res := load(FIGHTER_DIR + "/" + fname)
		if res is FighterData:
			var data: FighterData = res
			if data.id == "":
				data.id = fname.get_basename()
			fighter_db[data.id] = data
	if fighter_db.is_empty():
		push_error("No fighters found in %s" % FIGHTER_DIR)


func get_data(id: String) -> FighterData:
	return fighter_db.get(id, null)


func fighters_of_rarity(rarity: int) -> Array:
	var out: Array = []
	for data in fighter_db.values():
		if data.rarity == rarity:
			out.append(data)
	return out


# --- Stats ----------------------------------------------------------------------

func stats_for(data: FighterData, level: int) -> Dictionary:
	var growth := 1.0 + 0.15 * float(level - 1)
	var mult: float = Rarity.STAT_MULT[data.rarity]
	return {
		"hp": data.base_hp * growth * mult,
		"atk": data.base_atk * growth * mult,
	}


func power_of(entry: Dictionary) -> int:
	var data := get_data(entry["id"])
	if data == null:
		return 0
	var s := stats_for(data, int(entry["level"]))
	var dps: float = s["atk"] / maxf(data.attack_interval, 0.1)
	return int(s["hp"] * 0.2 + dps * 4.0)


func level_up_cost(entry: Dictionary) -> int:
	var data := get_data(entry["id"])
	var level := int(entry["level"])
	var mult: float = Rarity.COST_MULT[data.rarity] if data else 1.0
	return int(50.0 * pow(1.35, level - 1) * mult)


# --- Gold -----------------------------------------------------------------------

func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)


func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	gold_changed.emit(gold)
	return true


# --- Summoning ------------------------------------------------------------------

## Summons `count` fighters if the player can afford it.
## Returns the new roster entries (empty if not enough gold).
func summon(count: int) -> Array:
	var cost := SUMMON_10_COST if count >= 10 else SUMMON_COST * count
	if not spend_gold(cost):
		return []
	var results: Array = []
	for i in count:
		var rarity := _roll_with_pity()
		var data := _pick_fighter(rarity)
		var is_new := not owns(data.id)
		var entry := {"id": data.id, "level": 1}
		roster.append(entry)
		results.append({"entry": entry, "data": data, "new": is_new})
	_auto_fill_team()
	roster_changed.emit()
	save_game()
	return results


func _roll_with_pity() -> int:
	pity += 1
	var rarity := Rarity.roll()
	if pity >= PITY_LIMIT and rarity < Rarity.LEGENDARY:
		rarity = Rarity.LEGENDARY
	if rarity >= Rarity.LEGENDARY:
		pity = 0
	return rarity


## Picks a random fighter of the rarity, falling back to lower tiers if none exist.
func _pick_fighter(rarity: int) -> FighterData:
	for r in range(rarity, -1, -1):
		var pool := fighters_of_rarity(r)
		if not pool.is_empty():
			return pool.pick_random()
	return fighter_db.values()[0]


func owns(id: String) -> bool:
	for e in roster:
		if e["id"] == id:
			return true
	return false


## Puts new fighters into empty team slots.
func _auto_fill_team() -> void:
	var changed := false
	for slot in TEAM_SIZE:
		if team[slot] != -1:
			continue
		for i in roster.size():
			if not team.has(i):
				team[slot] = i
				changed = true
				break
	if changed:
		team_changed.emit()


# --- Team -----------------------------------------------------------------------

func set_slot(slot: int, roster_index: int) -> void:
	var existing := team.find(roster_index)
	if existing != -1 and roster_index != -1:
		# Already in another slot: swap.
		team[existing] = team[slot]
	team[slot] = roster_index
	team_changed.emit()
	save_game()


func clear_slot(slot: int) -> void:
	team[slot] = -1
	team_changed.emit()
	save_game()


func team_entries() -> Array:
	var out: Array = []
	for idx in team:
		out.append(roster[idx] if idx >= 0 and idx < roster.size() else null)
	return out


func level_up(roster_index: int) -> bool:
	var entry: Dictionary = roster[roster_index]
	if not spend_gold(level_up_cost(entry)):
		return false
	entry["level"] = int(entry["level"]) + 1
	roster_changed.emit()
	if team.has(roster_index):
		team_changed.emit()
	save_game()
	return true


# --- Waves ----------------------------------------------------------------------

func wave_gold(w: int, enemy_count: int, boss: bool) -> int:
	var per_enemy := 8 + 3 * w
	return per_enemy * enemy_count * (8 if boss else 1)


func on_wave_cleared(reward: int) -> void:
	add_gold(reward)
	wave += 1
	best_wave = maxi(best_wave, wave)
	wave_changed.emit(wave)


func on_team_wiped() -> void:
	wave = maxi(1, wave - 1)
	wave_changed.emit(wave)


# --- Save / load ----------------------------------------------------------------

func save_game() -> void:
	var data := {
		"version": 1,
		"gold": gold,
		"wave": wave,
		"best_wave": best_wave,
		"pity": pity,
		"roster": roster,
		"team": team,
		"last_seen": Time.get_unix_time_from_system(),
	}
	var f := FileAccess.open(_save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


func load_game() -> void:
	if not FileAccess.file_exists(_save_path):
		_new_game()
		return
	var text := FileAccess.get_file_as_string(_save_path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Save file unreadable, starting fresh.")
		_new_game()
		return
	gold = int(parsed.get("gold", START_GOLD))
	wave = int(parsed.get("wave", 1))
	best_wave = int(parsed.get("best_wave", wave))
	pity = int(parsed.get("pity", 0))
	roster = []
	for e in parsed.get("roster", []):
		if typeof(e) == TYPE_DICTIONARY and fighter_db.has(str(e.get("id", ""))):
			roster.append({"id": str(e["id"]), "level": int(e.get("level", 1))})
	team = [-1, -1, -1, -1]
	var saved_team: Array = parsed.get("team", [])
	for i in mini(saved_team.size(), TEAM_SIZE):
		var idx := int(saved_team[i])
		team[i] = idx if idx >= 0 and idx < roster.size() else -1
	if roster.is_empty():
		_new_game()
		return
	_apply_offline_earnings(float(parsed.get("last_seen", 0.0)))


func _new_game() -> void:
	gold = START_GOLD
	wave = 1
	best_wave = 1
	pity = 0
	roster = []
	team = [-1, -1, -1, -1]
	var starter_id := STARTER_ID if fighter_db.has(STARTER_ID) else str(fighter_db.keys()[0])
	roster.append({"id": starter_id, "level": 1})
	team[0] = 0
	save_game()


func _apply_offline_earnings(last_seen: float) -> void:
	if last_seen <= 0.0:
		return
	var away := Time.get_unix_time_from_system() - last_seen
	if away < 60.0:
		return
	offline_seconds = int(minf(away, OFFLINE_CAP_SECONDS))
	var farm_wave := maxi(1, best_wave - 1)
	var enemies := clampi(1 + int(farm_wave / 3.0), 1, 4)
	var per_second := float(wave_gold(farm_wave, enemies, false)) / SECONDS_PER_WAVE
	offline_gold_earned = int(per_second * offline_seconds * OFFLINE_RATE)
	gold += offline_gold_earned


## Wipes the save (F9 in game). Dev helper.
func reset_save() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path))
	offline_gold_earned = 0
	_new_game()
	gold_changed.emit(gold)
	roster_changed.emit()
	team_changed.emit()
	wave_changed.emit(wave)
