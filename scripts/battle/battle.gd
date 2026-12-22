class_name Battle
extends Node3D
## Runs the auto-battle: spawns the team and enemy waves, picks targets,
## and reports wave clears and wipes to Game.

signal wave_started(wave: int, boss: bool)
signal wave_cleared(wave: int, reward: int)
signal team_wiped(wave: int)
signal ability_used(fighter: Fighter)
signal hit_landed(big: bool, by_enemy: bool)
signal enemy_killed(fighter: Fighter, gold: int)

enum State { IDLE, FIGHTING, BETWEEN }

## Slot positions. Index matches Game.SLOT_NAMES: Front Left, Front Right, Back Left, Back Right.
## Facing +X, left is -Z.
const TEAM_SLOTS := [Vector3(-2.2, 0, -1.5), Vector3(-2.2, 0, 1.5), Vector3(-4.3, 0, -1.5), Vector3(-4.3, 0, 1.5)]
const ENEMY_SLOTS := [Vector3(2.2, 0, -1.5), Vector3(2.2, 0, 1.5), Vector3(4.3, 0, -1.5), Vector3(4.3, 0, 1.5)]
const BOSS_EVERY := 10

const ENEMY_NAMES := ["Shade", "Hollow", "Wisp", "Grunt", "Wraith", "Husk"]

var state := State.IDLE
var team: Array[Fighter] = []
var enemies: Array[Fighter] = []
var _units: Node3D
var _current_boss := false
var _current_enemy_count := 0
var _restart_queued := false


func _ready() -> void:
	_units = Node3D.new()
	_units.name = "Units"
	add_child(_units)
	Game.team_changed.connect(_on_team_changed)


func is_fighting() -> bool:
	return state == State.FIGHTING


## Clears the field and starts the current wave with a fresh team.
func restart() -> void:
	_restart_queued = false
	for c in _units.get_children():
		c.queue_free()
	team.clear()
	enemies.clear()
	_spawn_team()
	_start_wave()


func _on_team_changed() -> void:
	# Batch several changes in one frame into a single restart.
	if _restart_queued:
		return
	_restart_queued = true
	restart.call_deferred()


# --- Spawning -------------------------------------------------------------------

func _spawn_team() -> void:
	var entries := Game.team_entries()
	team.clear()
	for slot in Game.TEAM_SIZE:
		var entry = entries[slot]
		if entry == null:
			continue
		var data := Game.get_data(entry["id"])
		if data == null:
			continue
		var stats := Game.stats_for(data, int(entry["level"]))
		var f := Fighter.new()
		f.setup(data, int(entry["level"]), false, stats["hp"], stats["atk"], self)
		f.position = TEAM_SLOTS[slot]
		f.died.connect(_on_fighter_died)
		_units.add_child(f)
		team.append(f)


func _revive_team() -> void:
	# Heal survivors; respawn the fallen.
	var any_dead := false
	for f in team:
		if is_instance_valid(f) and f.alive:
			f.heal_full()
		else:
			any_dead = true
	if any_dead:
		for f in team:
			if is_instance_valid(f):
				f.queue_free()
		_spawn_team()


func _start_wave() -> void:
	var w := Game.wave
	_current_boss = w % BOSS_EVERY == 0
	enemies.clear()
	if _current_boss:
		_current_enemy_count = 1
		var boss := _make_enemy_data(w, true)
		_spawn_enemy(boss, Vector3(3.3, 0, 0), _enemy_hp(w) * 7.0, _enemy_atk(w) * 1.8, 1.7)
	else:
		_current_enemy_count = clampi(1 + int(w / 3.0), 1, 4)
		for i in _current_enemy_count:
			_spawn_enemy(_make_enemy_data(w, false), ENEMY_SLOTS[i], _enemy_hp(w), _enemy_atk(w), 1.0)
	state = State.FIGHTING
	wave_started.emit(w, _current_boss)


func _enemy_hp(w: int) -> float:
	return 45.0 * pow(1.13, w - 1)


func _enemy_atk(w: int) -> float:
	return 6.0 * pow(1.11, w - 1)


func _make_enemy_data(w: int, boss: bool) -> FighterData:
	var d := FighterData.new()
	d.id = "enemy"
	d.rarity = Rarity.RARE
	if boss:
		d.display_name = "Warden of Wave %d" % w
		d.role = 0
		d.attack_interval = 1.6
		d.body_color = Color(0.16, 0.08, 0.12)
		d.accent_color = Color(1.0, 0.45, 0.1)
		d.ability_name = "Cataclysm"
		d.ability_every = 3
		d.ability_mult = 2.2
	else:
		d.display_name = ENEMY_NAMES.pick_random()
		d.role = 1 if randf() < 0.3 else 0
		d.attack_interval = randf_range(1.3, 1.6)
		d.body_color = Color(0.12, 0.1, 0.16).lerp(Color(0.25, 0.08, 0.1), randf())
		d.accent_color = Color(0.9, 0.2, 0.35).lerp(Color(0.6, 0.2, 1.0), randf())
		d.ability_name = "Frenzy"
		d.ability_every = 5
		d.ability_mult = 2.0
	return d


func _spawn_enemy(data: FighterData, pos: Vector3, hp: float, atk: float, body_scale: float) -> void:
	var f := Fighter.new()
	f.setup(data, Game.wave, true, hp, atk, self, body_scale)
	f.position = pos
	f.died.connect(_on_fighter_died)
	_units.add_child(f)
	enemies.append(f)


# --- Combat queries (called by Fighter) -----------------------------------------

## Front row first, then the closest lane.
func pick_target(attacker: Fighter) -> Fighter:
	var pool: Array[Fighter] = team if attacker.is_enemy else enemies
	var best: Fighter = null
	var best_score := INF
	for f in pool:
		if not is_instance_valid(f) or not f.alive:
			continue
		var score := absf(f.position.x) * 10.0 + absf(f.position.z - attacker.position.z)
		if score < best_score:
			best_score = score
			best = f
	return best


func announce_ability(f: Fighter) -> void:
	ability_used.emit(f)


func on_hit(big: bool, by_enemy: bool) -> void:
	hit_landed.emit(big, by_enemy)


# --- Wave flow ------------------------------------------------------------------

func _on_fighter_died(f: Fighter) -> void:
	if state != State.FIGHTING:
		return
	if f.is_enemy:
		var per_enemy := Game.wave_gold(Game.wave, _current_enemy_count, _current_boss) / maxi(_current_enemy_count, 1)
		enemy_killed.emit(f, per_enemy)
		VFX.float_text(_units, f.position + Vector3(0, 2.6 * f.body_scale, 0), "+%d gold" % per_enemy, Color(1.0, 0.85, 0.3), 64)
		if _all_dead(enemies):
			_wave_won()
	elif _all_dead(team):
		_wave_lost()


func _all_dead(list: Array[Fighter]) -> bool:
	for f in list:
		if is_instance_valid(f) and f.alive:
			return false
	return true


func _wave_won() -> void:
	state = State.BETWEEN
	var w := Game.wave
	var reward := Game.wave_gold(w, _current_enemy_count, _current_boss)
	wave_cleared.emit(w, reward)
	Game.on_wave_cleared(reward)
	await get_tree().create_timer(1.1).timeout
	if state != State.BETWEEN:
		return
	_revive_team()
	_start_wave()


func _wave_lost() -> void:
	state = State.BETWEEN
	team_wiped.emit(Game.wave)
	Game.on_team_wiped()
	await get_tree().create_timer(1.8).timeout
	if state != State.BETWEEN:
		return
	restart()
