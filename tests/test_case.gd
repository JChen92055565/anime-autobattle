class_name TestCase
extends Node
## Base of every test file: the checks, and quick ways to set up a situation.
## Each test starts in a brand new game. See docs/TESTING.md.

## What went wrong so far. Empty = the test passes.
var problems: Array[String] = []
var checks := 0
var errors_allowed := false


## Call this first in a test that causes Godot errors on purpose.
func expect_errors() -> void:
	errors_allowed = true
	Engine.print_error_messages = false


# --- Checks -----------------------------------------------------------------------

## Fails the test if `ok` is false. `what` says what should have been true.
func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		problems.append(what)


func equal(got, wanted, what: String) -> void:
	check(got == wanted, "%s: expected %s, got %s" % [what, wanted, got])


## For numbers with decimals, which are rarely exactly the same.
func near(got: float, wanted: float, what: String, allowed := 0.001) -> void:
	check(absf(got - wanted) <= allowed, "%s: expected about %s, got %s" % [what, wanted, got])


# --- Setting things up ----------------------------------------------------------------

## A fighter from the game's data that can be summoned. nth picks different ones.
func any_fighter(rarity: int, nth := 0) -> FighterData:
	var pool := Content.summonable_of_rarity(rarity)
	return pool[nth % pool.size()]


## Adds a hero to the collection and returns the roster entry.
func add_hero(rarity := Rarity.RARE, nth := 0) -> Dictionary:
	return Game._add_to_roster(any_fighter(rarity, nth).id)


## Adds another copy of a hero.
func add_copy(e: Dictionary) -> Dictionary:
	return Game._add_to_roster(e["id"])


## The hero a new game starts with. It is on the team in slot 0.
func starter() -> Dictionary:
	return Game.entry(Game.team[0])


## Adds a piece of gear to the inventory. slot: see Game.GEAR_SLOTS.
func add_gear(rarity := Rarity.RARE, slot := 0) -> Dictionary:
	var it := {"uid": Game._uid(), "id": Content.gear_of_slot(slot)[0].id, "rarity": rarity, "roll": 0.5}
	Game.inventory.append(it)
	return it


func make_rich() -> void:
	Game.gold = 1_000_000_000
	Game.gems = 1_000_000


## A banner that (all but) always gives this rarity.
func banner_of(rarity: int) -> BannerData:
	var banner := BannerData.new()
	banner.id = "test_banner"
	banner.rarity_weights = [0.0, 0.0, 0.0, 0.0, 0.0]
	banner.rarity_weights[Rarity.EPIC if rarity == Rarity.RARE else Rarity.RARE] = 0.00001
	banner.rarity_weights[rarity] = 99.99999
	return banner


# --- Battles --------------------------------------------------------------------------

## Starts a battle with the current team. frozen: nobody acts, for testing one thing.
func start_battle(frozen := false) -> Battle:
	var battle := Battle.new()
	add_child(battle)
	battle.restart()
	if frozen:
		battle.state = Battle.State.IDLE
	return battle


## Makes the team on the field win everything.
func make_unbeatable(battle: Battle) -> void:
	for f in battle.team:
		f.max_hp = 1e12
		f.hp = 1e12
		f.atk = 1e12


## Lets the game run until `done` returns true. Returns false if that takes longer
## than `seconds` of game time.
func wait_until(done: Callable, seconds := 60.0) -> bool:
	var left := seconds
	while left > 0.0:
		if done.call():
			return true
		await get_tree().process_frame
		left -= get_process_delta_time()
	return done.call()


func wait(seconds: float) -> void:
	await wait_until(func(): return false, seconds)
