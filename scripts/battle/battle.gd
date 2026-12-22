class_name Battle
extends Node3D
## Runs the auto-battle: spawns the team and enemy waves (from the current
## world's data), picks targets, triggers ultimates, and reports to Game.

signal wave_started(wave: int, boss: bool)
signal wave_cleared(wave: int, reward: int)
signal team_wiped(wave: int)
signal world_changed(world: WorldData)
signal ability_used(fighter: Fighter)
signal ultimate_started(fighter: Fighter)
signal hit_landed(big: bool, by_enemy: bool)

enum State { IDLE, FIGHTING, BETWEEN }

## Slot positions. Index matches Game.SLOT_NAMES: Front Left, Front Right, Back Left, Back Right.
## Facing +X, left is -Z.
const TEAM_SLOTS := [Vector3(-2.2, 0, -1.5), Vector3(-2.2, 0, 1.5), Vector3(-4.3, 0, -1.5), Vector3(-4.3, 0, 1.5)]
const ENEMY_SLOTS := [Vector3(2.2, 0, -1.5), Vector3(2.2, 0, 1.5), Vector3(4.3, 0, -1.5), Vector3(4.3, 0, 1.5)]
const BOSS_EVERY := 10

var state := State.IDLE
## Damage, healing and shielding per team member (shown by StatsPanel).
var stats := BattleStats.new()
var current_world: WorldData
## Team fighters by slot (null where the slot is empty).
var team_by_slot: Array = [null, null, null, null]
var team: Array[Fighter] = []
var enemies: Array[Fighter] = []
var _units: Node3D
var _current_boss := false
var _wave_gold := 0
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
	stats.set_team(Game.team)
	_spawn_team()
	_start_wave()


func _on_team_changed() -> void:
	# Batch several changes in one frame into a single restart.
	if _restart_queued:
		return
	_restart_queued = true
	restart.call_deferred()


# --- Spawning ---------------------------------------------------------------------

func _spawn_team() -> void:
	var entries := Game.team_entries()
	team.clear()
	team_by_slot = [null, null, null, null]
	for slot in Game.TEAM_SIZE:
		var e = entries[slot]
		if e == null:
			continue
		_spawn_member(slot, e)


func _spawn_member(slot: int, e: Dictionary) -> Fighter:
	var data := Game.get_data(e["id"])
	var s := Game.combat_stats(e)
	var f := Fighter.new()
	f.setup(data, int(e["level"]), false, s["hp"], s["atk"], self, data.size)
	f.speed = s["speed"]
	f.crit = s["crit"]
	f.stars = int(e.get("stars", 1))
	f.slot = slot
	f.uid = int(e["uid"])
	f.position = TEAM_SLOTS[slot]
	f.died.connect(_on_fighter_died)
	_units.add_child(f)
	team.append(f)
	team_by_slot[slot] = f
	return f


## Brings one fallen team member back mid-wave with hp_pct of their HP. Returns them, or null.
func revive_one(hp_pct: float) -> Fighter:
	if state != State.FIGHTING:
		return null
	var entries := Game.team_entries()
	for slot in Game.TEAM_SIZE:
		var old = team_by_slot[slot]
		if entries[slot] == null or (old != null and is_instance_valid(old) and old.alive):
			continue
		var kept: Array[Fighter] = []
		for t in team:
			if is_instance_valid(t) and t.slot != slot:
				kept.append(t)
		team = kept
		if old != null and is_instance_valid(old):
			old.queue_free()
		var f := _spawn_member(slot, entries[slot])
		f.hp = f.max_hp * clampf(hp_pct, 0.05, 1.0)
		f.on_wave_start()
		return f
	return null


func _revive_team() -> void:
	# Heal survivors (they keep their energy); respawn the fallen.
	var any_dead := false
	for f in team:
		if is_instance_valid(f) and f.alive:
			f.heal_full()
		else:
			any_dead = true
	if any_dead:
		var energies := {}
		for f in team:
			if is_instance_valid(f):
				energies[f.slot] = f.energy
				f.queue_free()
		_spawn_team()
		for f in team:
			f.energy = energies.get(f.slot, 0.0)


func _start_wave() -> void:
	var w := Game.wave
	var world := Content.world_for_wave(w)
	if world != current_world:
		current_world = world
		world_changed.emit(world)
	_current_boss = w % BOSS_EVERY == 0
	_wave_gold = 0
	stats.start_wave()
	enemies.clear()
	if _current_boss and world and world.boss:
		_spawn_enemy(world.boss, Vector3(3.3, 0, 0), w)
	else:
		var count := clampi(1 + int(w / 3.0), 1, 4)
		for i in count:
			_spawn_enemy(_pick_enemy(world), ENEMY_SLOTS[i], w)
	state = State.FIGHTING
	for f in _alive(team) + _alive(enemies):
		f.on_wave_start()
	wave_started.emit(w, _current_boss)
	if _current_boss:
		Sfx.play("boss")


func _pick_enemy(world: WorldData) -> EnemyData:
	if world and not world.enemies.is_empty():
		return world.enemies.pick_random()
	return Content.enemies.values().pick_random()


## Base enemy strength for a wave; EnemyData multipliers go on top.
func enemy_hp(w: int) -> float:
	return 45.0 * pow(1.13, w - 1)


func enemy_atk(w: int) -> float:
	return 6.0 * pow(1.11, w - 1)


func _spawn_enemy(data: EnemyData, pos: Vector3, w: int) -> void:
	var f := Fighter.new()
	f.setup(data, w, true, enemy_hp(w) * data.hp_mult, enemy_atk(w) * data.atk_mult, self, data.size)
	f.gold_value = int((8 + 3 * w) * data.gold_mult)
	f.position = pos
	f.died.connect(_on_fighter_died)
	_units.add_child(f)
	enemies.append(f)


# --- Combat queries (called by Fighter) -------------------------------------------

func allies_of(f: Fighter) -> Array[Fighter]:
	return _alive(enemies if f.is_enemy else team)


func enemies_of(f: Fighter) -> Array[Fighter]:
	return _alive(team if f.is_enemy else enemies)


func _alive(list: Array[Fighter]) -> Array[Fighter]:
	var out: Array[Fighter] = []
	for f in list:
		if is_instance_valid(f) and f.alive:
			out.append(f)
	return out


## Healers pick the most hurt ally. Everyone else: front row first, then closest lane.
func pick_target(attacker: Fighter) -> Fighter:
	if attacker.data.role == 2:
		var hurt: Fighter = null
		for f in allies_of(attacker):
			if hurt == null or f.hp / f.max_hp < hurt.hp / hurt.max_hp:
				hurt = f
		return hurt
	# A taunting fighter must be attacked.
	for f in enemies_of(attacker):
		if f.taunt_left > 0.0:
			return f
	var best: Fighter = null
	var best_score := INF
	for f in enemies_of(attacker):
		var score := absf(f.position.x) * 10.0 + absf(f.position.z - attacker.position.z)
		if score < best_score:
			best_score = score
			best = f
	return best


func announce_ability(f: Fighter) -> void:
	ability_used.emit(f)


func on_hit(big: bool, by_enemy: bool) -> void:
	hit_landed.emit(big, by_enemy)


## Fires a team fighter's ultimate if it is charged. Returns true if it fired.
func trigger_ultimate(f: Fighter) -> bool:
	if f == null or not is_instance_valid(f) or not f.alive or not f.ult_ready() or state != State.FIGHTING:
		return false
	ultimate_started.emit(f)
	f.ultimate()
	Rewards.count("ultimates_used")
	return true


func trigger_slot(slot: int) -> bool:
	return trigger_ultimate(team_by_slot[slot])


# --- Wave flow --------------------------------------------------------------------

func _on_fighter_died(f: Fighter) -> void:
	if state != State.FIGHTING:
		return
	if f.is_enemy:
		_wave_gold += f.gold_value
		Rewards.count("enemies_defeated")
		VFX.float_text(_units, f.position + Vector3(0, 2.6 * f.body_scale, 0), "+%d gold" % f.gold_value, Color(1.0, 0.85, 0.3), 64)
		Sfx.play("coin", -6.0)
		if _alive(enemies).is_empty():
			_wave_won()
	elif _alive(team).is_empty():
		_wave_lost()


func _wave_won() -> void:
	state = State.BETWEEN
	var w := Game.wave
	var reward := _wave_gold
	wave_cleared.emit(w, reward)
	Game.on_wave_cleared(reward, _current_boss)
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
