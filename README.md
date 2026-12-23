# Anime Legends (working title)

An original anime auto-battler made in **Godot 4**. Summon fighters, put four of them on your team, and watch them clear waves of enemies on their own. Spend the gold on more summons and level-ups, and push to higher waves. Every 10th wave is a boss.

All characters are our own. Never add characters, names or art from existing anime.

## First-time setup (do this once)

1. **Install Git:** https://git-scm.com/download/win (keep all the default options). It includes Git LFS.
2. **Install Godot 4.8** (standard version, not .NET). Easiest: open PowerShell and run `winget install GodotEngine.GodotEngine`. **We both need the same version**, or Godot rewrites files and we get conflicts.
3. **Install a Git app.** Pick one:
   - **Anchorpoint** (recommended for artists): https://www.anchorpoint.app, handles LFS and file locking for you
   - **GitHub Desktop**: https://desktop.github.com
4. **Get the project:** in your Git app, clone the repo (the owner will send you an invite link).
5. **Open it:** start Godot, click **Import**, choose the `project.godot` file in the cloned folder, then **Run** (F5).

## Everyday workflow

No branches: everyone works on `main` and pushes straight to it.

1. **Pull** before you start working (get your partner's changes).
2. Work.
3. **Check it still runs:** close Godot, then in PowerShell, in the project folder:
   `powershell -ExecutionPolicy Bypass -File tools\check.ps1`
   It also runs the automatic tests (`docs/TESTING.md`). Green means good. Red means something's broken: fix it (or ask AI) before pushing.
4. **Commit** with a short message saying what you did ("Add Akane model", "Faster summon animation").
5. **Pull again, then push** so your partner gets it.

**The one rule:** don't both edit the same art file (`.blend`, `.png`, `.glb`) at the same time. Git can't merge those, so one person's work would be lost. Tell each other what you're working on, or lock the file in Anchorpoint. Scripts and scenes are text, so Git can usually merge those.

## Start here (creative director)

1. Read `docs/CREATIVE_BRIEF.md` and fill it in. Easiest: tell your Claude "interview me to fill in the creative brief".
2. `docs/PLAYBOOK.md` explains how to add fighters, enemies, worlds, banners, gear, traits, sounds and models. Mostly it's duplicating a file and editing it.
3. `docs/ROADMAP.md` is the menu of what to build next.

Everything in the game right now is placeholder content made to show the systems working. Rename or replace all of it.

## Controls

| Key | Action |
|---|---|
| Mouse | Everything (summon, team, gear, index, settings) |
| 1 to 4 | Fire that slot's ultimate when charged (or click its card) |
| Speed button | Battle speed 1x / 2x / 3x (summons always play at 1x) |
| F11 | Toggle fullscreen |
| F9 | Wipe the save and start over (testing) |

## Where things live

| Folder | What's in it |
|---|---|
| `data/` | All game content as `.tres` files, edited in Godot's Inspector: `fighters/`, `enemies/`, `worlds/`, `banners/`, `gear/`, `traits/`, `achievements/`, `daily_rewards/`, `quests/`, `codes/`. |
| `docs/` | Creative brief, playbook (how to add things), roadmap, testing. |
| `tests/` | Automatic tests, run by the health check. |
| `scripts/` | Game code (GDScript). |
| `shaders/` | The anime look: `toon` (cel shading), `outline`, `glow` (bloom effects). |
| `art/source/` | Blender working files (`.blend`). Godot ignores this folder. |
| `art/models/` | Exported models (`.glb`) that the game uses. |
| `art/textures/`, `art/audio/` | Textures, music and sound effects. |

## Adding a new fighter

1. In Godot's FileSystem panel, right-click a file in `data/fighters/` → **Duplicate**.
2. Name it `<rarity number>_<name>.tres` (0 Rare, 1 Epic, 2 Legendary, 3 Mythic, 4 Secret).
3. Click it and change the fields in the Inspector. Give it a unique `id`.
4. It shows up in summons automatically.

## Putting a VRoid hero in the game

Export from VRoid Studio as `.vrm`, save it as `art/models/<id>.vrm` (the fighter's `id`, e.g. `kaito.vrm`) and open the project in Godot. Details: **`docs/VROID.md`**.

## Putting a Blender model in the game

1. Save your `.blend` in `art/source/`.
2. In Blender: **File → Export → glTF 2.0**, format **glTF Binary (.glb)**, save into `art/models/`.
   - Model faces the camera in Blender's **Front view** (numpad 1), feet at the origin, about 2 units tall.
3. In Godot, click the fighter's `.tres`, drag the `.glb` into **Model Scene**, and set **Model Height** to the top of the head.
4. That's it. The game gives it the anime cel shading and outline, and plays its animations (`idle`, `attack`, `ability`, `ultimate`, `hit`, `death`) automatically.

To replace the placeholder arena: export the arena as `.glb` and drag it into a world's **Arena Model** (in `data/worlds/`).

The full checklist (material name tricks like `_glow`, animation names, fixing common problems) is in **`docs/BLENDER_EXPORT.md`**.

## Tuning

- **Summon odds, rarity colours, stat multipliers:** `scripts/data/rarity.gd`
- **Costs, pity, offline earnings, starting gold:** top of `scripts/autoload/game.gd`
- **Enemy strength per wave, boss frequency:** `scripts/battle/battle.gd`
- **Bloom, fog, lighting, camera:** `scripts/main.gd`
