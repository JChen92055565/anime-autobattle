extends TestCase
## Ultimate cutscenes: the fight waits, the damage stays the same, and everything is put
## back afterwards. Also the attack combos and how bodies react to blows.


## A fight with one hero who has a cutscene, against enemies that survive it.
func _start(id: String, nobody_dies := true) -> Battle:
	Game.wave = 9
	Game.settings["ult_scenes"] = 2
	Game.set_slot(0, Game._add_to_roster(id)["uid"])
	var battle := start_battle()
	for foe in battle.enemies:
		foe.data = foe.data.duplicate()
		foe.data.armor = 0.0
		if nobody_dies:
			foe.max_hp = 1e9
			foe.hp = 1e9
	battle.team[0].energy = Fighter.ENERGY_MAX
	return battle


func _heroes_with_scenes() -> Array:
	return Content.fighters.values().filter(func(f): return f.ultimate_scene > 0)


func test_every_scene_deals_the_full_damage() -> void:
	check(not _heroes_with_scenes().is_empty(), "some heroes have a cutscene")
	for data in _heroes_with_scenes():
		var battle := _start(data.id)
		var hero := battle.team[0]
		check(battle.trigger_slot(0), "%s fires" % data.id)
		check(battle.scene != null, "%s has a cutscene" % data.id)
		var expected: float = hero.attack_power() * data.ultimate_mult
		check(await wait_until(func(): return battle.scene == null, 10.0), "%s: the cutscene ends" % data.id)
		check(hero.visible and hero.position.distance_to(hero.home_position) < 0.01, "%s is back in place" % data.id)
		for foe in battle.enemies:
			var taken := foe.max_hp - foe.hp
			check(taken > expected * 0.94 and taken < expected * 1.06, "%s: each enemy takes about %d, got %d" % [data.id, expected, taken])
			check(foe.position.distance_to(foe.home_position) < 0.01, "%s: the enemies are back in place" % data.id)
		battle.queue_free()


func test_enemies_can_die_in_every_scene() -> void:
	for data in _heroes_with_scenes():
		var battle := _start(data.id, false)
		for foe in battle.enemies:
			foe.hp = 1.0
		battle.trigger_slot(0)
		await wait(0.5)
		check(battle.is_fighting(), "%s: nobody falls before the last blow" % data.id)
		check(await wait_until(func(): return Game.wave == 10, 12.0), "%s: the wave is won" % data.id)
		check(await wait_until(func(): return battle.is_fighting() and battle.scene == null, 6.0), "%s: the next wave starts" % data.id)
		Game.wave = 9
		battle.queue_free()


func test_skipping_deals_the_rest() -> void:
	var data: FighterData = _heroes_with_scenes()[0]
	var battle := _start(data.id)
	battle.trigger_slot(0)
	await wait(0.2)
	var expected: float = battle.team[0].attack_power() * data.ultimate_mult
	battle.scene.skip()
	equal(battle.scene, null, "the scene after skipping")
	check(battle.enemies[0].max_hp - battle.enemies[0].hp > expected * 0.94, "the damage is dealt at once")


func test_the_fight_waits() -> void:
	var battle := _start(_heroes_with_scenes()[0].id)
	battle.start_mode(Battle.Mode.DAILY_BOSS)
	battle.team[0].energy = Fighter.ENERGY_MAX
	battle.team[0].taunt_left = 3.0
	await wait(0.1)
	battle.team[0].energy = Fighter.ENERGY_MAX
	battle.trigger_slot(0)
	var time := battle.time_left
	var taunt := battle.team[0].taunt_left
	await wait(1.0)
	check(battle.scene != null, "still playing")
	near(battle.time_left, time, "seconds left against the daily boss")
	near(battle.team[0].taunt_left, taunt, "seconds of taunt left")


func test_restarting_ends_the_scene() -> void:
	var battle := _start(_heroes_with_scenes()[0].id)
	battle.trigger_slot(0)
	await wait(0.3)
	battle.restart()
	equal(battle.scene, null, "the scene after a restart")
	await wait(0.3)
	check(battle.is_fighting() and battle.team[0].visible, "the new fight runs")


func test_when_scenes_play() -> void:
	var battle := _start(_heroes_with_scenes()[0].id)
	var hero := battle.team[0]
	Game.settings["ult_scenes"] = 1
	check(battle._wants_scene(hero, false), "Sometimes: when the player fires it")
	check(battle._wants_scene(hero, true), "Sometimes: the first one on Auto")
	battle._scene_rest = 1.0
	check(not battle._wants_scene(hero, true), "Sometimes: not again right away on Auto")
	Game.settings["ult_scenes"] = 0
	check(not battle._wants_scene(hero, false), "Never")
	Game.settings["ult_scenes"] = 2
	check(battle._wants_scene(hero, true), "Always")
	Game.settings["ult_camera"] = false
	check(not battle._wants_scene(hero, false), "not without slow motion and zoom")
	Game.settings["ult_camera"] = true
	battle.scenes_visible = false
	check(not battle._wants_scene(hero, false), "not behind a menu")


# --- Moves ------------------------------------------------------------------------------

func test_every_move_exists() -> void:
	for style in HeroModel.MOVES:
		var table: Dictionary = HeroModel.MOVES[style]
		for key in table:
			for move in (table[key] if table[key] is Array else [table[key]]):
				var clip: String = move["clip"]
				var library: AnimationLibrary = HeroModel.SECRET_MOVES if clip.begins_with("secret/") else HeroModel.SHARED_MOVES
				check(library.has_animation(clip.trim_prefix("secret/")), "%s of style %s: clip %s" % [key, style, clip])
				if move.has("to") and library.has_animation(clip.trim_prefix("secret/")):
					check(move["to"] <= library.get_animation(clip.trim_prefix("secret/")).length + 0.01, "%s is long enough" % clip)
	equal(HeroModel.STYLES.size(), HeroModel.MOVES.size() + 1, "fighting styles in FighterData.moves")


func test_bodies_stand_up_again() -> void:
	var f := start_battle(true).enemies[0]
	for kind in [HitReaction.FLINCH, HitReaction.STAGGER, HitReaction.LAUNCH, HitReaction.KNEEL]:
		HitReaction.play(f, kind, f.position - Vector3(1, 0, 0))
		await wait(0.1)
		check(f._visual.position != Vector3.ZERO, "reaction %d moves the body" % kind)
		check(await wait_until(func(): return not HitReaction.is_playing(f), 3.0), "reaction %d ends" % kind)
		check(f._visual.position.length() < 0.001 and f._visual.rotation.length() < 0.001, "reaction %d: standing straight again" % kind)
