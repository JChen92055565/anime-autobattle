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
signal ultimate_hit(fighter: Fighter, spots: Array)
## An ultimate cutscene (UltimateScene) began or ended.
signal scene_started(scene: UltimateScene)
signal scene_ended
## A scene wants to light up the whole screen.
signal screen_flash(color: Color, strength: float, seconds: float)
signal hit_landed(big: bool, by_enemy: bool)
## The battle switched between waves, tower and daily boss.
signal mode_changed
signal tower_cleared(level: int, prize: String)
signal tower_failed(level: int)
## result: see Modes.daily_boss_finished()
## A Boss Rush boss fell (index 0 = first), paying this many Forge Cores.
signal rush_boss_beaten(index: int, cores: int)
signal rush_ended(beaten: int, cores: int)
signal daily_boss_ended(damage: int, result: Dictionary)
## A story stage ended. result: see Story.stage_won(), empty after a loss.
## goes_on: auto-repeat or auto-next starts another stage.
signal story_ended(won: bool, label: String, result: Dictionary, goes_on: bool)

## With "Sometimes", an ultimate fired by Auto only gets its cutscene this many seconds
## after the last one. Ultimates the player fires always do.
const SCENE_REST := 45.0

enum State { IDLE, FIGHTING, BETWEEN }
enum Mode { WAVES, TOWER, DAILY_BOSS, BOSS_RUSH, STORY }

const BOSS_EVERY := 10

var state := State.IDLE
var mode := Mode.WAVES
## Daily boss: seconds left in this attempt.
var time_left := 0.0
## Boss Rush: the boss being fought (0 = first), and cores earned in this run.
var rush_index := 0
var rush_cores := 0
## Story: the group being fought (0 = first), and the seconds, gold and fallen heroes so far.
var story_round := 0
var story_time := 0.0
var _story_gold := 0
var _story_fallen := 0
## Seconds until each gear ability is ready again, by item uid.
var gear_wait := {}
## Boss Rush: seconds until the boss gets angrier.
var enrage_in := 0.0
## Damage, healing and shielding per team member (shown by StatsPanel).
var stats := BattleStats.new()
var current_world: WorldData
## Team fighters by slot (null where the slot is empty).
var team_by_slot: Array = [null, null, null, null]
var team: Array[Fighter] = []
var enemies: Array[Fighter] = []
## The ultimate cutscene that is playing, or null. The fight waits for it.
var scene: UltimateScene
## Main turns this off while a menu covers the fight.
var scenes_visible := true
## Seconds of fighting until Auto may start another cutscene.
var _scene_rest := 0.0
var _units: Node3D
var _current_boss := false
var _wave_gold := 0
var _update_queued := false
## Goes up on every restart, so a finished fight's delayed next step can tell it is outdated.
var _run := 0
var _pet: PetFollower
## The roster uids and the pet that are out right now, to see what a change needs.
var _team_out: Array = []
var _pet_out: Array = []


func _ready() -> void:
	_units = Node3D.new()
	_units.name = "Units"
	add_child(_units)
	Game.team_changed.connect(_on_team_changed)
	Game.save_wiped.connect(restart, CONNECT_DEFERRED)
	Game.settings_changed.connect(_apply_view)



## Walks everyone to their spots after the player picks another Battle view.
func _apply_view() -> void:
	for f in team + enemies:
		if is_instance_valid(f) and f.alive:
			f.move_home(_spot(f))


## Where a fighter stands. Slot -1 is a boss.
func _spot(f: Fighter) -> Vector3:
	var view := StageView.current()
	if f.slot < 0:
		return view["boss"]
	return view["enemy" if f.is_enemy else "team"][f.slot]


func _process(delta: float) -> void:
	if scene:
		return
	_scene_rest -= delta
	if state == State.FIGHTING:
		_update_gear_abilities(delta)
	if mode == Mode.DAILY_BOSS and state == State.FIGHTING:
		time_left -= delta
		if time_left <= 0.0:
			_end_daily_boss()
	elif mode == Mode.BOSS_RUSH and state == State.FIGHTING:
		enrage_in -= delta
		if enrage_in <= 0.0:
			_enrage()
	elif mode == Mode.STORY and state == State.FIGHTING:
		story_time += delta


## Boss Rush: the boss hits harder every few seconds, so slow teams lose.
func _enrage() -> void:
	enrage_in = Modes.RUSH_ENRAGE_EVERY
	for f in _alive(enemies):
		f.atk *= 1.0 + Modes.RUSH_ENRAGE_BONUS
		VFX.effect_word(_units, f.position + Vector3(0, 1.3 + 0.4 * f.body_scale, 0.6), "ENRAGED!", Color(1.0, 0.3, 0.2), 140)


# --- Gear abilities -----------------------------------------------------------------

## Seconds before a gear ability can be used in a fresh battle, and again after each use.
const GEAR_ABILITY_WAIT := 25.0


## The gear a slot's fighter wears that has an ability.
func ability_items(slot: int) -> Array:
	var f = team_by_slot[slot]
	if f == null or not is_instance_valid(f):
		return []
	return f.gear_items.filter(func(it): return Game.has_ability(it))


func gear_wait_left(it: Dictionary) -> float:
	return gear_wait.get(it["uid"], GEAR_ABILITY_WAIT)


func _update_gear_abilities(delta: float) -> void:
	var auto: bool = Game.settings.get("auto_ult", false)
	for slot in Game.TEAM_SIZE:
		for it in ability_items(slot):
			gear_wait[it["uid"]] = maxf(0.0, gear_wait_left(it) - delta)
			if auto:
				trigger_gear(slot, it)


## Fires a gear ability if it is ready. Returns true if it fired.
func trigger_gear(slot: int, it: Dictionary) -> bool:
	var f = team_by_slot[slot]
	if f == null or not is_instance_valid(f) or not f.alive or state != State.FIGHTING or gear_wait_left(it) > 0.0:
		return false
	gear_wait[it["uid"]] = GEAR_ABILITY_WAIT
	f.use_gear_ability(Content.gear[it["id"]])
	return true


## The enemy a team fighter would hit first.
func first_enemy(f: Fighter) -> Fighter:
	var best: Fighter = null
	for foe in enemies_of(f):
		if best == null or absf(foe.position.x) < absf(best.position.x):
			best = foe
	return best


func is_boss_wave() -> bool:
	return _current_boss


## Switches what is being fought. Waves carry on where they were.
func start_mode(new_mode: Mode) -> void:
	mode = new_mode
	mode_changed.emit()
	restart()


## Daily boss: damage the team has done in this attempt.
func daily_boss_damage() -> int:
	return int(stats.wave_total("dealt"))


func is_fighting() -> bool:
	return state == State.FIGHTING


## Clears the field and starts the current wave with a fresh team.
func restart() -> void:
	_drop_scene()
	_run += 1
	rush_index = 0
	rush_cores = 0
	story_round = 0
	story_time = 0.0
	_story_gold = 0
	_story_fallen = 0
	gear_wait.clear()
	for c in _units.get_children():
		c.queue_free()
	team.clear()
	enemies.clear()
	stats.set_team(Game.team)
	_spawn_team()
	_spawn_pet()
	_start_wave()


func _on_team_changed() -> void:
	# Batch several changes in one frame into a single update.
	if _update_queued:
		return
	_update_queued = true
	_update_team.call_deferred()


## Other heroes: start the wave again. Same heroes with better stats: the fight goes on.
func _update_team() -> void:
	_update_queued = false
	if Game.team != _team_out:
		restart()
		return
	var entries := Game.team_entries()
	for f in _alive(team):
		f.upgrade(entries[f.slot], Game.combat_stats(entries[f.slot]))
	if _pet_look() != _pet_out:
		if _pet:
			_pet.queue_free()
		_spawn_pet()


# --- Spawning ---------------------------------------------------------------------

func _spawn_team() -> void:
	var entries := Game.team_entries()
	_team_out = Game.team.duplicate()
	team.clear()
	team_by_slot = [null, null, null, null]
	for slot in Game.TEAM_SIZE:
		var e = entries[slot]
		if e == null:
			continue
		_spawn_member(slot, e)


func _spawn_pet() -> void:
	_pet = null
	_pet_out = _pet_look()
	if Modes.pet_of(Modes.active_pet) != null:
		_pet = PetFollower.new()
		_pet.key = Modes.active_pet
		_units.add_child(_pet)


func _pet_look() -> Array:
	return [Modes.active_pet, Modes.worn_trinkets.get(Modes.active_pet, "")]


func _spawn_member(slot: int, e: Dictionary) -> Fighter:
	var data := Game.get_data(e["id"])
	var s := Game.combat_stats(e)
	var f := Fighter.new()
	f.setup(data, int(e["level"]), false, s["hp"], s["atk"], self, data.size)
	f.take_entry(e, s)
	f.slot = slot
	f.uid = int(e["uid"])
	f.position = _spot(f)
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
	var w := _strength()
	var world := _world()
	if world != current_world:
		current_world = world
		world_changed.emit(world)
	_current_boss = _is_boss_fight()
	_wave_gold = 0
	time_left = Modes.DAILY_BOSS_SECONDS
	enrage_in = Modes.RUSH_ENRAGE_AFTER
	stats.start_wave()
	enemies.clear()
	if _current_boss and world and world.boss:
		_spawn_enemy(world.boss, -1, w)
	else:
		for i in enemy_count(w):
			_spawn_enemy(_pick_enemy(world), i, w, i == 0 and _is_elite_round())
	state = State.FIGHTING
	for f in _alive(team) + _alive(enemies):
		f.on_wave_start()
	wave_started.emit(w, _current_boss)
	if _current_boss:
		Sfx.play("boss")


## How strong the enemies are, as a wave number.
func _strength() -> int:
	match mode:
		Mode.TOWER: return Modes.tower_wave(Modes.tower_floor)
		Mode.DAILY_BOSS: return Modes.boss_level
		Mode.BOSS_RUSH: return Modes.rush_wave(Modes.rush_rank, rush_index)
		Mode.STORY: return Story.stage_wave(Story.difficulty, Story.chapter, Story.stage)
	return Game.wave


func _world() -> WorldData:
	match mode:
		Mode.TOWER: return Modes.tower_world(Modes.tower_floor)
		Mode.DAILY_BOSS: return Modes.daily_boss_world()
		Mode.BOSS_RUSH: return Modes.rush_world(rush_index)
		Mode.STORY: return Story.chapter_data(Story.chapter).place
	return Content.world_for_wave(Game.wave)


func _is_boss_fight() -> bool:
	match mode:
		Mode.TOWER: return Modes.tower_is_boss(Modes.tower_floor)
		Mode.DAILY_BOSS, Mode.BOSS_RUSH: return true
		Mode.STORY: return _last_story_round() and _story_kind() == StoryStageData.BOSS
	return Game.wave % BOSS_EVERY == 0


func _story_kind() -> int:
	return Story.stage_data(Story.chapter, Story.stage).kind


func _last_story_round() -> bool:
	return story_round >= Story.ROUNDS - 1


func _is_elite_round() -> bool:
	return mode == Mode.STORY and _last_story_round() and _story_kind() == StoryStageData.ELITE


func _pick_enemy(world: WorldData) -> EnemyData:
	if world and not world.enemies.is_empty():
		return world.enemies.pick_random()
	return Content.enemies.values().pick_random()


## Base enemy strength for a wave; EnemyData multipliers go on top.
static func enemy_hp(w: int) -> float:
	return 45.0 * pow(1.13, w - 1)


static func enemy_atk(w: int) -> float:
	return 6.0 * pow(1.11, w - 1)


## Enemies in a normal group.
static func enemy_count(w: int) -> int:
	return clampi(1 + int(w / 3.0), 1, 4)


## slot: 0 to 3, or -1 for a boss. elite: a bigger, tougher version of the enemy.
func _spawn_enemy(data: EnemyData, slot: int, w: int, elite := false) -> void:
	var f := Fighter.new()
	var hp := enemy_hp(w) * data.hp_mult
	if mode == Mode.DAILY_BOSS:
		hp *= Modes.DAILY_BOSS_HP
	var strength := enemy_atk(w) * data.atk_mult
	if elite:
		hp *= Story.ELITE_HP
		strength *= Story.ELITE_ATK
	f.setup(data, w, true, hp, strength, self, data.size * (Story.ELITE_SIZE if elite else 1.0))
	# The tower and daily boss pay prizes instead of gold per enemy.
	f.gold_value = int((8 + 3 * w) * data.gold_mult) if mode == Mode.WAVES or mode == Mode.STORY else 0
	f.slot = slot
	f.position = _spot(f)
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
		var score := absf(f.home_position.x) * 10.0 + absf(f.home_position.z - attacker.position.z)
		if score < best_score:
			best_score = score
			best = f
	return best


func announce_ability(f: Fighter) -> void:
	ability_used.emit(f)


func on_hit(big: bool, by_enemy: bool) -> void:
	hit_landed.emit(big, by_enemy)


## A fighter's ultimate just landed on these spots (Main cuts the camera to them).
func on_ultimate_hit(f: Fighter, spots: Array) -> void:
	ultimate_hit.emit(f, spots)


## Fires a team fighter's ultimate if it is charged. auto: not fired by the player.
## Returns true if it fired.
func trigger_ultimate(f: Fighter, auto := false) -> bool:
	if f == null or not is_instance_valid(f) or not f.alive or not f.ult_ready() or state != State.FIGHTING or scene:
		return false
	if _wants_scene(f, auto):
		_play_scene(f)
	else:
		ultimate_started.emit(f)
		f.ultimate()
	Rewards.count("ultimates_used")
	return true


# --- Ultimate cutscenes -------------------------------------------------------------

func _wants_scene(f: Fighter, auto: bool) -> bool:
	if f.data.ultimate_scene == 0 or not scenes_visible or not Options.on("ult_camera"):
		return false
	match Options.num("ult_scenes"):
		0: return false
		1: return not auto or _scene_rest <= 0.0
	return true


func _play_scene(f: Fighter) -> void:
	scene = UltimateScene.create(f)
	_units.add_child(scene)
	_scene_rest = SCENE_REST
	scene_started.emit(scene)


func show_pet(on: bool) -> void:
	if is_instance_valid(_pet):
		_pet.visible = on


## Called by the scene when it is over.
func end_scene(which: UltimateScene) -> void:
	if which == scene:
		_drop_scene()


func _drop_scene() -> void:
	if scene == null:
		return
	scene = null
	scene_ended.emit()


## Waits, and then also for a cutscene that is still playing. Returns false if the
## fight was restarted in the meantime.
func _pause(seconds: float) -> bool:
	var run := _run
	await get_tree().create_timer(seconds).timeout
	while scene and run == _run:
		await scene_ended
	return run == _run


func trigger_slot(slot: int) -> bool:
	return trigger_ultimate(team_by_slot[slot])


# --- Wave flow --------------------------------------------------------------------

func _on_fighter_died(f: Fighter) -> void:
	if state != State.FIGHTING:
		return
	if f.is_enemy:
		_wave_gold += f.gold_value
		Rewards.count("enemies_defeated")
		if mode == Mode.WAVES:
			Bag.on_enemy_defeated()
		if f.gold_value > 0 and Options.on("gold_popups"):
			VFX.float_text(_units, f.position + Vector3(0, 2.6 * f.body_scale, 0), "+%s gold" % VFX.number(f.gold_value), Color(1.0, 0.85, 0.3), 64)
		Sfx.play("coin", -11.0)
		if _alive(enemies).is_empty():
			_wave_won()
	else:
		_story_fallen += 1
		if _alive(team).is_empty():
			_wave_lost()


func _wave_won() -> void:
	if mode == Mode.DAILY_BOSS:
		_end_daily_boss()
		return
	if mode == Mode.BOSS_RUSH:
		_rush_boss_won()
		return
	if mode == Mode.STORY:
		_story_round_won()
		return
	state = State.BETWEEN
	if mode == Mode.TOWER:
		var level := Modes.tower_floor
		tower_cleared.emit(level, Modes.tower_floor_cleared())
	else:
		_wave_gold = int(_wave_gold * (1.0 + Bag.food_bonus()["gold"]))
		wave_cleared.emit(Game.wave, _wave_gold)
		Game.on_wave_cleared(_wave_gold, _current_boss)
	if not await _pause(1.1):
		return
	_revive_team()
	_start_wave()


func _wave_lost() -> void:
	if mode == Mode.DAILY_BOSS:
		_end_daily_boss()
		return
	state = State.BETWEEN
	if mode == Mode.BOSS_RUSH:
		rush_ended.emit(rush_index, rush_cores)
		_back_to_waves(3.0)
		return
	if mode == Mode.STORY:
		story_ended.emit(false, _story_label(), {}, false)
		_back_to_waves(1.8)
		return
	if mode == Mode.TOWER:
		tower_failed.emit(Modes.tower_floor)
		_back_to_waves(1.8)
		return
	team_wiped.emit(Game.wave)
	Game.on_team_wiped()
	if await _pause(1.8):
		restart()


## Time ran out or the team fell: the damage done counts either way.
func _end_daily_boss() -> void:
	state = State.BETWEEN
	var damage := daily_boss_damage()
	daily_boss_ended.emit(damage, Modes.daily_boss_finished(damage))
	_back_to_waves(3.0)


## Pays the boss, then brings on the next one. The team only gets a small heal.
func _rush_boss_won() -> void:
	state = State.BETWEEN
	var cores := Modes.rush_boss_beaten(rush_index)
	rush_cores += cores
	rush_boss_beaten.emit(rush_index, cores)
	rush_index += 1
	if rush_index >= Modes.RUSH_BOSSES:
		rush_ended.emit(rush_index, rush_cores)
		_back_to_waves(3.0)
		return
	_next_group(1.6, Modes.RUSH_HEAL)


## The next enemies against the same team: survivors heal a bit, the fallen stay down.
func _next_group(delay: float, heal_share: float) -> void:
	if not await _pause(delay):
		return
	team = _alive(team)
	for f in team:
		f.heal(f.max_hp * heal_share, -1)
	_start_wave()


# --- Story -------------------------------------------------------------------------

func _story_label() -> String:
	return Story.stage_label(Story.difficulty, Story.chapter, Story.stage)


## Brings on the next group, or pays the stage after the last one.
func _story_round_won() -> void:
	state = State.BETWEEN
	_story_gold += _wave_gold
	if not _last_story_round():
		story_round += 1
		_next_group(0.9, Story.ROUND_HEAL)
		return
	var label := _story_label()
	var gold := int(_story_gold * (1.0 + Bag.food_bonus()["gold"]))
	var result := Story.stage_won(story_time, _story_fallen, gold)
	var goes_on := Story.auto_continue()
	story_ended.emit(true, label, result, goes_on)
	if not goes_on:
		_back_to_waves(2.2)
		return
	if await _pause(1.8):
		restart()


func _back_to_waves(delay: float) -> void:
	if await _pause(delay):
		start_mode(Mode.WAVES)
