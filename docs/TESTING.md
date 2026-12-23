# Automatic tests

Small checks that play with the game's systems and say what broke. They catch the case where a change to one thing quietly breaks another. They run with no window and never touch your save.

## Running them
Close Godot, then in PowerShell, in the project folder:

`powershell -ExecutionPolicy Bypass -File tools\check.ps1`

This is the same health check as before, and it now runs the tests at the end. Green means good to push. After a failure, `tools\check.ps1 -Only gear` runs just `tests/test_gear.gd`, so you can check a fix quickly. Run the full check once more before pushing.

You can also open `tests/run_tests.tscn` in Godot and press F6. The results are in the Output panel. This is slower, because the fights play at normal speed.

## When a test fails
The message names the file, the test, and what it expected:

`test_gear.gd > test_crafting: fragments left: expected 0, got 15`

- **You didn't mean to change that:** the test found a bug. Fix the game, not the test.
- **You changed the rule on purpose:** update the test to the new rule, in the same commit.
- Never delete or weaken a test just to get green.

## What is tested
| File | What |
|---|---|
| `test_content.gd` | The files in `data/`: ids, odds, missing fields. Names and balance are not checked |
| `test_summoning.gd` | Prices, odds, pity, tokens, auto-sell, unlock conditions |
| `test_heroes.gd` | Levels, XP, stars, awakening, selling, protected heroes |
| `test_teams.gd` | Slots, saved teams, traits |
| `test_gear.gd` | Wearing, upgrades, reforging, salvage, crafting, boss drops |
| `test_bag_and_sigils.gd` | Wave drops, XP scrolls, kitchen, sigils |
| `test_modes.gd` | Tower, daily boss, Boss Rush, expeditions, pets, trinkets |
| `test_story.gd` | Stage order, stars, first-clear prizes, auto-next |
| `test_rewards.gd` | Achievements, daily rewards, quests, codes, gifts |
| `test_saves.gd` | Save and load, saves from older versions, broken saves, offline gold |
| `test_battle.gd` | Damage, shields, statuses, a fight in every mode, every hero and enemy in a fight |
| `test_ultimate_scenes.gd` | Cutscenes: full damage, skipping, when they play, everything put back; attack moves and hit reactions |
| `test_sounds_and_hits.gd` | Every sound the code plays has a file, every fighter has a hit sound, hit effects clean up |
| `test_menus.gd` | Every menu opens without errors, for a new and a late player; ultimates stay behind menus and summons, pausing holds while summoning |

Not tested: how things look and sound, balance, and anything that needs real clicks.

## Adding a test
Add a function that starts with `test_` to the file that fits, or make a new `tests/test_<topic>.gd` that starts with `extends TestCase`. It is found by itself.

```gdscript
func test_level_up_costs_gold() -> void:
	var e := starter()                       # the hero a new game begins with
	Game.gold = Game.level_up_cost(e)
	check(Game.level_up(e["uid"]), "level up with enough gold")
	equal(Game.gold, 0, "gold left")
```

- Every test starts in a brand new game, so tests don't affect each other.
- Checks: `check(true_or_false, "what should be true")`, `equal(got, wanted, "what")`, `near(got, wanted, "what")` for decimals.
- Setting things up: `add_hero(rarity)`, `add_copy(hero)`, `add_gear(rarity, slot)`, `make_rich()`, `start_battle()`, `make_unbeatable(battle)`, `await wait_until(condition)`. All are in `tests/test_case.gd`.
- Any red Godot error during a test fails it.
- "Random" numbers are the same on every run, so a test can't fail by bad luck.
- **Don't write balance numbers or names into a test.** Use the constant (`Game.PITY_LIMIT`, not 50) and `add_hero(Rarity.EPIC)` instead of a hero's name, so tuning the game doesn't break the tests.

## When you add something to the game
- **A hero, enemy, gear or other data file:** nothing to do, `test_content.gd` and `test_battle.gd` pick it up.
- **A new system:** add tests for its rules: what it costs, what it gives, what it must never do.
- **A new menu:** add its name to `PANELS` in `test_menus.gd`.
- **A new number that must be saved:** `test_every_number_is_saved` checks numbers in the save autoloads by itself. If one is meant to be forgotten, add it to `NOT_SAVED` in `test_saves.gd`.
- **A new autoload with progress:** add it to `SAVED` in `test_saves.gd`.
- **A big change to how saves work:** first copy a save made by the old version into `tests/saves/` with the next number. From then on, the tests make sure it still loads.
