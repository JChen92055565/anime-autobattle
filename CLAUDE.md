# Project notes for Claude

Original anime auto-battler (genre: Roblox anime idle/summon games), Godot 4, GDScript, Forward+ renderer. Two devs: one technical (code), one learning (art in Blender, uses AI). Priorities: great stylized graphics first, then gameplay. Keep version control painless.

## Rules
- **Original IP only.** No characters, names, designs or art from existing anime or games.
- Prefer text formats: `.tscn` / `.tres`, never `.scn` / `.res`. Binary art goes through Git LFS (`.gitattributes`).
- `.blend` files live in `art/source/` (has `.gdignore`, so Godot doesn't try to import them). Exported `.glb` go in `art/models/`.
- Keep code friendly to a beginner reading it: short functions, `##` doc comments on anything tunable.
- No Godot is installed on the main dev machine's PATH by default; if validating, use a headless run (`godot --headless --path . --quit`).

## Layout
- `scripts/autoload/game.gd`: autoload `Game`. Gold, roster (`[{id, level}]`), team (4 roster indices, -1 empty), waves, summons + pity, save/load (`user://save.json`), offline gold.
- `scripts/data/fighter_data.gd`: `FighterData` resource. All fighters are `.tres` in `data/fighters/`, auto-loaded.
- `scripts/data/rarity.gd`: tiers Rare/Epic/Legendary/Mythic/Secret, odds, colours, multipliers.
- `scripts/battle/battle.gd`: `Battle`. Spawns team + waves, targeting (front row first), boss every 10 waves, wipe drops back a wave.
- `scripts/battle/fighter.gd`: `Fighter`. Placeholder body or `model_scene`, auto-attack, ability every N attacks, HP bar, flash, death.
- `scripts/battle/arena.gd`: placeholder arena. `scripts/main.gd`: environment (bloom, fog, SSAO/SSIL), lights, camera + shake.
- `scripts/vfx/vfx.gd`: static helpers: `toon()`, `glow()`, `hit_burst()`, `shockwave()`, `damage_number()`, `aura()`.
- `scripts/ui/`: `HUD` (CanvasLayer), `SummonScreen` (orb tier-up reveal, free skip), `TeamPanel`, `UIKit` styling helpers.
- Most of the scene is built in code from `scenes/main.tscn` (one node). Drop-in points for art: `FighterData.model_scene`, `Main.arena_model`.
