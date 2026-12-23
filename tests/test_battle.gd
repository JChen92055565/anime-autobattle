extends TestCase
## Fighting: damage, shields, status effects, ultimates, and whole fights in every mode.


# --- One thing at a time (nobody acts) ---------------------------------------------------

func test_damage_and_armor() -> void:
	var battle := start_battle(true)
	var foe := battle.enemies[0]
	_plain(foe)
	foe.take_damage(30.0, false, Color.WHITE, false, false, battle.team[0].uid)
	near(foe.hp, 70.0, "HP after 30 damage")
	near(battle.stats.value(battle.team[0].uid, "dealt", true), 30.0, "damage counted for the attacker")
	foe.data.armor = 0.5
	foe.take_damage(30.0, false, Color.WHITE)
	near(foe.hp, 55.0, "HP after 30 damage with 50% armor")
	foe.take_damage(1000.0, false, Color.WHITE, false, false, battle.team[0].uid)
	check(not foe.alive, "dead at 0 HP")
	near(battle.stats.value(battle.team[0].uid, "dealt", true), 85.0, "damage past 0 HP isn't counted")


## 100 HP, no armor, and its own data so the real files stay as they are.
func _plain(f: Fighter) -> void:
	f.data = f.data.duplicate()
	f.data.armor = 0.0
	f.max_hp = 100.0
	f.hp = 100.0


func test_shield_takes_the_hit_first() -> void:
	var f := start_battle(true).team[0]
	_plain(f)
	f.receive_shield(20.0, Color.WHITE, f.uid)
	f.take_damage(15.0, false, Color.WHITE)
	near(f.hp, 100.0, "HP behind the shield")
	f.take_damage(15.0, false, Color.WHITE)
	near(f.hp, 90.0, "HP after the shield broke")
	near(f.shield_hp, 0.0, "shield left")


func test_healing_stops_at_full() -> void:
	var battle := start_battle(true)
	var f := battle.team[0]
	_plain(f)
	f.hp = 90.0
	f.heal(50.0, f.uid)
	near(f.hp, 100.0, "HP")
	near(battle.stats.value(f.uid, "healed", true), 10.0, "healing counted")


func test_status_effects() -> void:
	var battle := start_battle(true)
	var hero := battle.team[0]
	var f := battle.enemies[0]
	_plain(f)
	f.apply_status("break", 50.0, 3.0, hero)
	f.take_damage(10.0, false, Color.WHITE)
	near(f.hp, 85.0, "HP after 10 damage with 50% Armor Break")
	f.apply_status("break", 20.0, 1.0, hero)
	near(f.status_power("break"), 0.5, "a weaker one doesn't replace a stronger one")
	f.statuses.clear()
	f.apply_status("guard", 50.0, 3.0, hero)
	f.take_damage(10.0, false, Color.WHITE)
	near(f.hp, 80.0, "HP after 10 damage with 50% Guard")
	f.statuses.clear()
	hero.atk = 10.0
	f.apply_status("burn", 50.0, 2.5, hero)
	for i in 4:
		f._update_statuses(1.0)
	check(f.hp < 80.0, "Burn does damage")
	check(f.statuses.is_empty(), "it ends")
	f.apply_status("might", 50.0, 3.0, hero)
	near(f.attack_power(), f.atk * 1.5, "attack with 50% Might")
	var slow := f.attack_interval()
	f.apply_status("haste", 50.0, 3.0, hero)
	check(f.attack_interval() < slow, "Haste attacks faster")


func test_targets() -> void:
	Game.wave = 9  # more than one enemy
	for i in range(1, Game.TEAM_SIZE):
		Game.set_slot(i, add_hero(Rarity.RARE, i)["uid"])
	var battle := start_battle(true)
	var foe := battle.enemies[0]
	battle.team[3].taunt_left = 1.0
	equal(battle.pick_target(foe), battle.team[3], "a taunting hero is attacked")
	battle.team[3].taunt_left = 0.0
	var first := battle.pick_target(foe)
	first.take_damage(1e12, false, Color.WHITE)
	check(battle.pick_target(foe) != first, "nobody attacks the fallen")
	var healer := battle.team[1] if battle.team[1] != first else battle.team[2]
	healer.data = healer.data.duplicate()
	healer.data.role = 2
	battle.team[3].hp = 1.0
	equal(battle.pick_target(healer), battle.team[3], "healers pick the most hurt hero")


func test_revive() -> void:
	var fallen := add_hero(Rarity.RARE, 1)
	Game.set_slot(1, fallen["uid"])
	var battle := start_battle(true)
	battle.team[1].take_damage(1e12, false, Color.WHITE)
	battle.state = Battle.State.FIGHTING
	var back := battle.revive_one(0.5)
	check(back != null and back.uid == fallen["uid"], "the fallen hero comes back")
	near(back.hp / back.max_hp, 0.5, "with half their HP")
	equal(battle.revive_one(0.5), null, "nobody else to bring back")


func test_ultimate_needs_full_energy() -> void:
	var battle := start_battle()
	make_unbeatable(battle)
	var hero := battle.team[0]
	hero.energy = Fighter.ENERGY_MAX - 1.0
	check(not battle.trigger_slot(0), "not ready yet")
	hero.energy = Fighter.ENERGY_MAX
	check(battle.trigger_slot(0), "ready")
	near(hero.energy, 0.0, "energy after using it")


# --- Whole fights ----------------------------------------------------------------------

func test_winning_a_wave() -> void:
	var battle := start_battle()
	make_unbeatable(battle)
	var gold := Game.gold
	check(await wait_until(func(): return Game.wave == 2), "the wave is won")
	check(Game.gold > gold, "it pays gold")
	equal(Game.best_wave, 2, "best wave")
	equal(Rewards.value("waves_cleared"), 1, "waves counted for goals")
	check(await wait_until(func(): return battle.is_fighting(), 5.0), "the next wave starts")


func test_losing_a_wave() -> void:
	Game.wave = 45
	Game.best_wave = 45
	var gold := Game.gold
	var battle := start_battle()
	check(await wait_until(func(): return Game.wave == 1), "one new hero loses wave 45 and starts over from wave 1")
	equal(Game.best_wave, 45, "best wave stays")
	equal(Game.gold, gold, "gold")
	check(await wait_until(func(): return battle.is_fighting() and not battle.team.is_empty() and battle.team[0].alive, 5.0), "the team tries again")
	equal(battle._strength(), 1, "against wave 1 enemies")


func test_boss_wave_has_a_boss_and_pays_gear() -> void:
	Game.wave = Battle.BOSS_EVERY
	var battle := start_battle()
	check(battle.is_boss_wave(), "it is a boss wave")
	equal(battle.enemies.size(), 1, "enemies")
	make_unbeatable(battle)
	var gems := Game.gems
	check(await wait_until(func(): return Game.wave == Battle.BOSS_EVERY + 1), "the boss is beaten")
	check(Game.gems > gems, "it pays gems")
	equal(Game.inventory.size(), 1, "gear from the boss")


## Upgrading in the middle of a fight must not start the wave again.
func test_levelling_up_does_not_restart_the_fight() -> void:
	make_rich()
	var battle := start_battle(true)
	var hero := battle.team[0]
	hero.hp = hero.max_hp * 0.5
	var old_max := hero.max_hp
	Game.level_up(hero.uid)
	await wait(0.1)
	check(is_instance_valid(hero) and battle.team[0] == hero, "the same hero is still fighting")
	check(hero.max_hp > old_max, "with more HP")
	near(hero.hp / hero.max_hp, 0.5, "and the same share of it left")


func test_tower() -> void:
	var battle := start_battle()
	battle.start_mode(Battle.Mode.TOWER)
	make_unbeatable(battle)
	check(await wait_until(func(): return Modes.tower_floor == 2), "the floor is beaten")
	equal(Game.wave, 1, "the normal wave doesn't move")


func test_daily_boss() -> void:
	Modes.check_boss_day()
	var battle := start_battle()
	battle.start_mode(Battle.Mode.DAILY_BOSS)
	check(await wait_until(func(): return battle.daily_boss_damage() > 0), "the team does damage")
	battle.time_left = 0.05
	check(await wait_until(func(): return Modes.boss_record > 0, 5.0), "the score is kept when time runs out")
	check(await wait_until(func(): return battle.mode == Battle.Mode.WAVES, 10.0), "then the waves go on")


func test_boss_rush() -> void:
	var battle := start_battle()
	battle.start_mode(Battle.Mode.BOSS_RUSH)
	make_unbeatable(battle)
	check(await wait_until(func(): return Modes.rush_rank == 2, 120.0), "all bosses are beaten")
	check(Game.forge_cores > 0, "it pays Forge Cores")
	check(await wait_until(func(): return battle.mode == Battle.Mode.WAVES, 10.0), "then the waves go on")


func test_story_stage() -> void:
	var battle := start_battle()
	battle.start_mode(Battle.Mode.STORY)
	make_unbeatable(battle)
	check(await wait_until(func(): return Story.stars_of(0, 0, 0) > 0), "the stage is won")
	check(await wait_until(func(): return battle.mode == Battle.Mode.WAVES, 10.0), "then the waves go on")


## Puts every hero in the game into a fight with everything they can do. This finds
## mistakes in a new hero, ability or model, because any Godot error fails the test.
func test_every_hero_can_fight() -> void:
	Game.wave = 9
	Game.settings["auto_ult"] = true
	var ids := Content.fighters.keys()
	for start in range(0, ids.size(), Game.TEAM_SIZE):
		Game.roster.clear()
		Game.team = [-1, -1, -1, -1]
		for i in mini(Game.TEAM_SIZE, ids.size() - start):
			var e := Game._add_to_roster(ids[start + i])
			Game.team[i] = e["uid"]
			for slot in Game.GEAR_SLOTS.size():
				e["gear"][slot] = _nth_gear(slot, start / Game.TEAM_SIZE)["uid"]
		var battle := start_battle()
		for f in battle.team + battle.enemies:
			f.max_hp = 1e9
			f.hp = 5e8
		for f in battle.team:
			f.energy = Fighter.ENERGY_MAX
			f._attack_count = f.data.ability_every - 1  # the next attack is the ability
			for it in f.gear_items:
				battle.gear_wait[it["uid"]] = 0.0
		await wait(1.0)
		# An ultimate cutscene stops the fight, so everyone's 5 seconds start after it.
		await wait_until(func(): return battle.scene == null, 10.0)
		await wait(4.0)
		for f in battle.team:
			check(f.alive and f._attack_count >= f.data.ability_every, "%s attacks" % f.data.id)
		battle.queue_free()


## Mythic gear, so passives and abilities work too. Every team gets different pieces.
func _nth_gear(slot: int, nth: int) -> Dictionary:
	var it := add_gear(Rarity.MYTHIC, slot)
	var pool := Content.gear_of_slot(slot)
	it["id"] = pool[nth % pool.size()].id
	return it


func test_every_enemy_can_fight() -> void:
	for world in Content.worlds:
		for foe in world.enemies + [world.boss]:
			var battle := start_battle()
			make_unbeatable(battle)
			for old in battle.enemies:
				old.queue_free()
			battle.enemies.clear()
			battle._spawn_enemy(foe, 0, 1)
			battle.team[0].atk = 0.0
			var f := battle.enemies[0]
			check(await wait_until(func(): return f._attack_count >= 1, 10.0), "%s attacks" % foe.id)
			battle.queue_free()
