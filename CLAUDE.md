# Project notes for Claude

Original anime auto-battler (genre: Roblox anime idle/summon games), Godot 4, GDScript, Forward+ renderer. Two devs: one technical (code), one learning (art in Blender, uses AI). Priorities: great stylized graphics first, then gameplay. Keep version control painless.

## Team workflow (no branches, everyone pushes to main)
Collaborators: JChen92055565 (owner, technical) and Zinus1234 (art, learning). Repo: github.com/JChen92055565/anime-autobattle.
- **Start of every session:** `git pull` (rebase is configured), then look at what came in: `git log --stat ORIG_HEAD..HEAD` (or the last few commits). Flag anything risky to the user before building on it: deleted or renamed files others depend on, big binaries committed outside LFS (`git lfs ls-files` vs `git diff --stat`), edits to `project.godot` / autoloads / shared scripts, secrets, generated junk (`.godot/`, builds).
- **Before every push:** run `powershell -ExecutionPolicy Bypass -File tools\check.ps1` (headless load + 10 s run + the automatic tests in `tests/`, uses a throwaway save). Don't push red. `-Only gear` runs one test file while fixing. Never weaken a test to get green.
- Pull right before pushing. If a binary art file conflicts, never auto-resolve: ask which version to keep.
- Everyone uses **Godot 4.8**. A different version rewrites scene/resource files and causes noise and conflicts.
- Dev screenshots (throwaway save): `godot --path . -- --test --shot=<png> [--shot-delay=N] [--fill-team] [--team=id,id,..] [--wave=N] [--ult] [--shot-on-heavy] [--shot-on-taunt] [--log-heavy] [--keep] [--film=id,id] [--summon] [--panel=team|gear|summon|index|settings|craft|daily|achievements|modes|expeditions|pets|trinkets|bag|kitchen|sigils|awaken|shop|story] [--mode=tower|daily|rush|story]`. Godot exe: `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*\Godot_v4.8-stable_win64_console.exe`.

## Rules
- **Original IP only.** No characters, names, designs or art from existing anime or games.
- Prefer text formats: `.tscn` / `.tres`, never `.scn` / `.res`. Binary art goes through Git LFS (`.gitattributes`).
- `.blend` files live in `art/source/` (has `.gdignore`, so Godot doesn't try to import them). Exported `.glb` go in `art/models/`.
- New or changed game rules come with tests in `tests/` (how: `docs/TESTING.md`). Use constants, never balance numbers or placeholder names.
- Keep code friendly to a beginner reading it: short functions, `##` doc comments on anything tunable.

## Creative direction
**Zinus1234 is the creative director.** Before creative decisions (names, characters, worlds, look, tone, monetization), read `docs/CREATIVE_BRIEF.md` and follow it; if it's blank on the topic, ask instead of guessing. Current content is placeholder. `docs/PLAYBOOK.md` has recipes for adding fighters, enemies, worlds, banners, gear, traits, sounds and models. `docs/ROADMAP.md` is the idea menu; update it when something ships. `docs/BLENDER_EXPORT.md` is the Blender pipeline (imported models are auto-toonified by `ModelKit`, animations played by name in `Fighter.play_anim`).

`docs/VROID.md` is the VRoid Studio pipeline (`.vrm` heroes with shared animations). `addons/` is third-party code: don't edit it. Never commit Mixamo files (the repo is public and their license forbids handing out the files).

## Layout
- Content is data: `.tres` files in `data/fighters|enemies|worlds|banners|gear|traits|achievements|daily_rewards|quests|codes|pets|expeditions|sigils|foods|trinkets|story/`, auto-loaded by the `Content` autoload (`scripts/autoload/content.gd`). Data classes in `scripts/data/`. Gear passives and abilities are `GearEffect` sub-resources; status effects are listed in `status.gd` (`Status`) and run by `Fighter.apply_status()`.
- `scripts/autoload/game.gd` (`Game`): gold, gems, roster `[{uid,id,level,stars,gear[3]}]`, team (4 roster uids, -1 empty), 4 saved teams (`switch_team`, each keeps its own gear), crafting fragments, inventory `[{uid,id,rarity,plus}]`, Forge Cores (gear upgrades), waves, banners + pity, awakening, gear, traits, unlocks, settings, save v2 (`user://save.json`, migrates v1; `save.json.backup` is loaded if it is damaged).
- `scripts/autoload/rewards.gd` (`Rewards`): lifetime counters (`Rewards.count("name")`), achievements, daily rewards, daily quests, codes. Saved by `Game` under `"rewards"`. Loads before `Game`, so its data arrives through `load_save()`.
- `scripts/autoload/modes.gd` (`Modes`): challenge tower, daily boss, Boss Rush, expeditions, pets, rare gear guarantee counter. Saved by `Game` under `"modes"`. The fights run in `Battle` (`start_mode()`).
- `scripts/autoload/story.gd` (`Story`): story chapters, stages, difficulties, stars, drops, auto-repeat / auto-next. Saved by `Game` under `"story"`. Fights run in `Battle` (`Mode.STORY`).
- `scripts/autoload/sigils.gd` (`Sigils`): rolled hero bonuses, tokens, Secret guarantee. `scripts/autoload/bag.gd` (`Bag`): ore, XP scrolls, ingredients, cooking, drops from waves. Both saved by `Game`. "Star up" (`Game.star_up`) merges duplicates; "Awaken" (`Game.awaken`) is the separate Legendary+ upgrade.
- `scripts/autoload/sfx.gd` (`Sfx`): `Sfx.play("name")` plays `art/audio/sfx/name.wav|ogg` or a random `name_1`, `name_2`, ..., silent if missing. Built by `tools/build_sounds.py`; recordings must be CC0 (`docs/SOUND_CREDITS.md`).
- `scripts/data/options.gd` (`Options`): list of every player setting; `SettingsPanel` builds itself from it. Read with `Options.on("key")` / `Options.num("key")`. Fight pop-ups must go through `VFX.effect_word()`, `support_number()` or `damage_number()` so players can turn them off.
- `scripts/battle/battle.gd` (`Battle`): spawns team + world enemies, targeting, ultimates (`trigger_ultimate`), boss every 10, a wipe in the endless waves restarts at wave 1 (`best_wave` stays).
- `scripts/battle/battle_stats.gd` (`BattleStats`, at `battle.stats`): per-uid dealt / taken / healed / shielded. New damage or healing must pass the source's `uid` to `take_damage()` / `heal()` so it is counted.
- `scripts/battle/fighter.gd` (`Fighter`): placeholder body or `model_scene`, roles, crits, energy, ultimate, heal, HP/energy bars.
- Performance: read "Keeping the game smooth" in `docs/PLAYBOOK.md` before adding effects, tile lists, saves or team stat changes (`MeshKit`, `VFX.shared_*`, `TileList`, `Game.save_soon()`, `Fighter.upgrade()`).
- `scripts/battle/stage_view.gd` (`StageView`): fighter positions, facing and camera per Battle view setting. `scripts/vfx/stand_in.gd` (`StandIn`): the placeholder body. `scripts/vfx/hero_model.gd` (`HeroModel`): sets up a real model (size, shading, shared animations, weapon).
- `scripts/battle/ultimates/` (`UltimateScene` and one file per hero): ultimate cutscenes. The fight waits (`battle.scene`), `Main` follows the scene's camera, `SceneOverlay` draws the bars and the name. `scripts/battle/hit_reaction.gd` (`HitReaction`): flinch, stagger, launch, kneel. `scripts/vfx/weapon_trail.gd` (`WeaponTrail`): ribbon behind a swing.
- `tools/hero_builder/` (Python): builds heroes and weapons on a CC0 VRoid body. `tools/build_secret_moves.gd`: the game's own attack and ultimate animations. See `docs/VROID.md`.
- `scripts/battle/arena.gd`: placeholder arena, `set_colors()` per world. `scripts/main.gd`: environment, world blending, ultimate slow-mo camera, settings, dev flags.
- `scripts/vfx/hit_fx.gd` (`HitFX`): the flash and streaks where a blow lands, one shape per kind of attack.
- `scripts/vfx/vfx.gd`: `toon()`, `glow()`, `hit_burst()`, `shockwave()`, `beam()`, `damage_number()`, `float_text()`, `aura()`.
- `scripts/ui/`: `HUD`, `Modal` base, `SummonMenu`, `SummonScreen`, `HeroesPanel` (tabs `HeroTeamTab` + `HeroDetails`, `GearTab`, `SigilTab`, `AwakenTab`), `HeroCard`, `GearTile`, `MenuTile`, `MenuIcon`, `Portraits` (photos of the 3D fighters), `IndexPanel`, `SettingsPanel` (also codes), `StatsPanel`, `AchievementsPanel`, `DailyPanel`, `ModesPanel`, `StoryPanel`, `ExpeditionsPanel`, `PetsPanel`, `BagPanel`, `ShopPanel`, `AutoSalvagePanel`, `GoalRow`, `UIKit`.
- Prefer `set_anchors_and_offsets_preset` (plain `set_anchors_preset` on a node already in the tree keeps a zero size). Avoid `:=` on Variant values (dictionary reads, ternaries mixing types): give an explicit type.
