# Playbook: how to add things

Recipes for the most common changes. Almost everything is **data**: a `.tres` file in `res://data/<kind>/`, editable in Godot's Inspector. A new file in the right folder is picked up automatically at startup (see `scripts/autoload/content.gd`). No code changes needed unless a recipe says so.

**Easiest way to make a new one: duplicate an existing file** (FileSystem panel, right-click, Duplicate), give it a new unique `id`, then edit it in the Inspector.

After any change: run `tools\check.ps1` (it includes the automatic tests, see [TESTING.md](TESTING.md)), then commit and push.

---

## Fighter (`data/fighters/`)
File name: `<rarity number>_<id>.tres` (0 Rare, 1 Epic, 2 Legendary, 3 Mythic, 4 Secret).
- **Identity:** `id` (unique, lowercase), `display_name`, `title`, `lore`
- **rarity**, **role** (Melee dashes in, Ranged shoots, Healer heals the most hurt ally)
- **tags:** trait families, e.g. `["Blade", "Flame"]`. Must match a trait's `tag` to do anything.
- **Stats:** `base_hp`, `base_atk`, `attack_interval` (seconds), `armor` (0.3 = takes 30% less damage). Rarity multiplies these (see `rarity.gd`).
- **Ability:** fires automatically every `ability_every` attacks, `ability_mult` × damage. `ability_style`:
  - **Strike**: one big hit. **Cleave**: hits every enemy. **Barrage**: `ability_hits` quick hits on random enemies (mult is per hit). **Execute**: up to 3× damage the lower the target's health. **Drain**: heals itself for the damage dealt. **Taunt**: every enemy must attack this fighter for `taunt_seconds`, and it restores `taunt_heal` of its max HP (its ultimate taunts too). **Buff**: whole team gets +`buff_atk` attack and +`buff_speed` speed for `buff_seconds`. **Shield**: whole team gets a shield worth `shield_pct` of their max HP, also at every wave start. **Revive**: brings a fallen teammate back at `revive_hp`, up to `revives_per_wave` times a wave (otherwise it just hits). Support ultimates do a stronger version; Revive's brings back everyone.
  - Any `ability_mult` of **8 or more is a HEAVY hit**: leap-and-slam, giant red numbers, shockwave, big screen shake. Give heavies a slow `attack_interval` (2.5 to 3.5 s) so they stay fair.
  - `lifesteal`: passive, heals for that fraction of all damage dealt (0.1 = 10%).
- **Ultimate:** player-triggered. `ultimate_mult` × attack to every enemy (Healer: heals all).
  - **Cinematic:** `Main._on_ultimate` runs it: cut-in banner and cinema bars (`UltCutIn`, shows `portrait` if set), hard cut to a low front shot of the hero in slow motion, burst of speed into the strike, hit-stop + flash, cut to the targets with a zoom kick, then ease back. Teammates blocking the shot are hidden meanwhile.
  - Heroes with an `ultimate_scene` play their own cutscene instead (see "Ultimate cutscene" below). They use the cinematic when the player's settings skip the cutscene.
  - While the player is in a menu or summoning (`HUD.player_busy()`), or has turned "Ultimate cutscenes" off, there is no cinematic, cutscene or cut-in: the ultimate just happens in the normal battle view. Flashes from the fight go through `HUD.fight_flash()`, so they never cover a menu.
  - **Look per style** (`UltFX.style_of`): Blade (melee) = crescent sweep + X slashes, Magic (ranged) = sky pillars + magic circles, Heavy (Titan / tank / size 1.3+) = ground slam with rings and cracks, Support (healer) = rising pillars and halos on allies. All coloured by `accent_color`. A hero's own signature effect goes in `UltFX.impact`.
  - Test shots: `--ult-slot=N --ult-at=SECONDS` (0.4 = wind-up, ~1.0 = impact).
- **Obtaining:** `summonable` false = only via `unlock_type`:
  - Reach wave (`unlock_value` = wave)
  - Beat a boss with 3+ of a tag (`unlock_value` = count, `unlock_tag` = tag)
  - Own N different fighters
  - Summon N times
  - `unlock_hint` shows in the Index while it's still locked.
- **Look:** `size` (1.0 normal, ~1.3 to 1.5 for titans), `body_color`, `accent_color` (placeholder body), or `model_scene` (.glb) + `model_scale` + `model_height`. Without a model, the fighter gets a stand-in (about 6 heads tall) built from its data: colours from `body_color` / `accent_color`, hair style from its id, weapon from role, tags and ability style (Titan/heavy = hammer, Blade = sword, Archer = bow, Beast = ears and claws, Guardian/Iron = shoulder pads, Taunt = tower shield, Buff = banner, Revive = lantern), cape for Legendary+, halo for Mythic+. Code: `scripts/vfx/stand_in.gd`. `portrait` for UI later.

## Enemy (`data/enemies/`)
Same look and ability fields as a fighter, plus `hp_mult`, `atk_mult`, `gold_mult`, `size`. Strength scales with the wave automatically (`battle.gd: enemy_hp / enemy_atk`). Bosses: big `hp_mult` (7+), `size` 1.6 to 2.0, `gold_mult` 8. An enemy only appears once a world lists it.

## World (`data/worlds/`)
File name: `<start wave>_<id>.tres`. A world lasts from `start_wave` until the next world. Bosses come every 10th wave, so never start a world on a multiple of 10 or it opens with a boss. The current worlds start at 1, 25, 45, 65: five normal waves in each new area before its first boss.
- `enemies` (pool for normal waves), `boss` (every 10th wave)
- Look: `sky_top`, `sky_horizon`, `ambient`, `fog`, `sun`, `rune`, `floor_color`. These blend in over 2.5 s when the world changes.
- `arena_model` (.glb from Blender) replaces the placeholder arena. `music` plays while in the world.

## Banner (`data/banners/`)
- `currency` (Gold or Gems), `cost_single`, `cost_ten`, `order` in the menu, `active` to hide it.
- `featured`: rate-up fighters; `featured_share` = chance a pull of their rarity is them.
- `rarity_weights`: optional custom odds, exactly 5 numbers in percent `[Rare, Epic, Legendary, Mythic, Secret]`.
- Pity (Legendary+ within 50) is tracked per banner.
- `limited` shows the LIMITED tag. `last_day` (like `2027-01-31`) adds a countdown and hides the banner afterwards; empty means no end.
- Luck levels (price and odds of Gold and Diamond): `LUCK` in `scripts/autoload/game.gd`.

## Gear (`data/gear/`)
`slot` (Weapon / Armor / Charm), `atk` (%), `hp` (%), `speed` (%), `crit` (%), `color`, `icon`. All gear stats are percentages (8 = +8%), so gear stays useful at any level. Drops roll a rarity which multiplies them (Rare x1 up to Secret x5.5). Drop rates: `Game.WAVE_DROP_CHANCE`; bosses always drop Epic+.

## Trait (`data/traits/`)
`tag` (matches fighter tags), `thresholds` e.g. `[2, 4]`, and per-threshold bonus arrays the same length: `atk_bonus`, `hp_bonus`, `speed_bonus`, `crit_bonus` (0.15 = +15%).

## Achievement (`data/achievements/`)
`display_name`, `description` (`%s` becomes the goal), `counter` (what is counted), `goals` and `gems` (one number per tier, same length), `order` in the list. Add tiers at the end; don't change `id` or remove tiers once players have claimed them.

## Daily reward (`data/daily_rewards/`)
One file per day: `day`, `gems`, `gold`, `gold_waves` (gold worth that many waves at the player's best wave), `gear_rarity`. The calendar is as long as the number of files, then starts over.

## Daily quest (`data/quests/`)
`description` (`%s` becomes the goal), `counter`, `goal`, `gems`. Three are picked each day, never two with the same counter. Avoid goals a player stuck on a boss can't finish. The bonus for claiming all three is `Rewards.QUEST_BONUS_GEMS`.

## Code (`data/codes/`)
`code` (what players type in Settings, capitals don't matter), the same gift fields as a daily reward, and `active` to switch it off. Each works once per save. Codes ship inside the game, so players can find them in its files. New counters: `Rewards.count("name")` in code, then add the name to the lists in `achievement_data.gd` and `quest_data.gd`.

## Pet (`data/pets/`)
File name: `<rarity number>_<id>.tres`. `atk`, `hp`, `speed`, `crit` are percent bonuses for the whole team at level 1; each level adds a quarter more. `rarity` sets how often it hatches (same odds as `rarity.gd`). Look: `body_color` and `accent_color` for the round placeholder, or `model_scene` (.glb) + `model_scale`. Don't change `id` once players own it.

## Expedition (`data/expeditions/`)
`display_name`, `hours`, `order`, plus the same gift fields as a daily reward (also `eggs` and `mythic_tokens`). Rarer fighters bring more gold.

## Story chapter (`data/story/`)
Duplicate a chapter file and give it a new `id`, a higher `order` and a name. It joins the end of the story by itself. `story_world` picks the World button it is under, `place` is a world from `data/worlds/` (look, enemies, boss), and `start_wave` is how strong stage 1 is on Normal; each stage after it is 3 waves stronger, so start the next chapter 15 waves later.
- `intro` is the chapter's story text. Each entry in `stages` has a name, its own `story` line, a kind (Regular, Elite, Boss) and the `gear` that only drops there. Leave `gear` empty on a boss to drop any of the chapter's gear.
- Don't change `id` or the order of stages once players have stars there.
- Difficulties, stars, gems and drop chances: top of `scripts/autoload/story.gd`.

## Tower, daily boss, Boss Rush, eggs and boss drops
All the numbers are at the top of `scripts/autoload/modes.gd` (unlock waves, floor strength, damage goals, egg price). Tower prizes: `Modes.tower_gift()`. Top gear rarity, its boss chance and its guarantee: `GEAR_TOP_RARITY`, `TOP_DROP_CHANCE` and `TOP_DROP_PITY` in `scripts/autoload/game.gd`.

Boss Rush difficulty and pay: the `RUSH_...` numbers in `modes.gd`. `RUSH_START_WAVE` matters most: 3 waves up or down changes how far a team gets a lot. Gear upgrades: the `UPGRADE_...` numbers in `game.gd`.

## Gear passives and abilities
In a gear `.tres`, open **Passive** or **Ability** and add a `GearEffect`: damage, heal, shield and one status effect, on one enemy, all enemies, the wearer or the whole team. Passives work from Epic up and abilities on Mythic (`PASSIVE_RARITY` and `ABILITY_RARITY` in `scripts/data/gear_data.gd`). Wait between uses: `GEAR_ABILITY_WAIT` in `scripts/battle/battle.gd`. Status effects are listed in `scripts/data/status.gd` and applied in `fighter.gd`.

## Sigil (`data/sigils/`)
`rarity`, `color`, and percent bonuses for the hero wearing it. Odds, the Secret guarantee and the price per roll: top of `scripts/autoload/sigils.gd`. Don't change `id` once players own it.

## Food (`data/foods/`)
`ingredients` and `amounts` (same length), plus percent bonuses for the whole team. Give every dish its own ingredients. Drop rates of ingredients, scrolls, ore, tokens and eggs, and how long food lasts: top of `scripts/autoload/bag.gd`.

## Trinket (`data/trinkets/`)
Worn by a pet: `power` is the percent ATK and HP for the whole team. Prices are at the top of `scripts/autoload/modes.gd`.

## Salvage, grades, reforging, awakening
All numbers are at the top of `scripts/autoload/game.gd`. A hero's own awakened name: `awakened_name` in the fighter's `.tres`.

## Crafting
Fragments per wave and craft prices: `FRAGMENTS_PER_WAVE`, `FRAGMENTS_PER_BOSS` and `CRAFT_COST` in `scripts/autoload/game.gd`. The best rarity a world can craft: `craft_rarity` in the world's `.tres`.

## Menu pictures and icons
Fighter pictures are photos of the 3D fighter, so a new model shows up by itself (camera: top of `scripts/ui/portraits.gd`). Menu icons are drawn in `scripts/ui/menu_icon.gd`. Gear uses its own picture if you set `icon` in its `.tres`.

## Sound (`art/audio/sfx/`)
Drop in a `.wav` / `.ogg` with the right name and it replaces the sound. The name is what the code asks for: `Sfx.play("coin")`. Several files `coin_1`, `coin_2`, ... are variants, and one is picked at random each time.

- **Fights:** `hit_slash` (blades), `hit_blunt` (tanks and Titans), `hit_magic` (shots), `hit_heavy` (HEAVY abilities), `crit` (on top of a hit), `block` (a shield took it), `swing`, `swing_heavy`, `shoot`, `heal`, `buff`, `shield`, `taunt`, `revive`, `defeat`, `boss`, `ult_charge`, `ult_impact`. The cutscenes have their own (`blade_*`, `fox_*`, `light_*`, `maw_*`).
- **Menus:** `ui_click` (every button, by itself), `ui_open`, `coin`, `drop`, `level_up`, `awaken`, `summon_start`, `tier_up`, `reveal`, `reveal_big`.

The current sounds are layered from free recordings. To change one (louder, deeper, another recording), edit its line in `tools/build_sounds.py` and run `python3 tools/build_sounds.py <name>`. Who made the recordings and which licences are allowed: **[SOUND_CREDITS.md](SOUND_CREDITS.md)**.

## Hit effects
What shows where a blow lands is in `scripts/vfx/hit_fx.gd`: sizes and times at the top, one shape per kind of attack (cut, burst, ring, sparkle), drawn by `shaders/impact.gdshader`. A fighter's kind follows from its role and tags (`HitFX.kind_of`).

## Hero from VRoid Studio
Save the export as `art/models/<id>.vrm` (e.g. `kaito.vrm`) and open the project in Godot once. Size, shading, animations and a placeholder weapon come by themselves. Settings and export options: **[VROID.md](VROID.md)**.

## Ultimate cutscene
Set `ultimate_scene` on the fighter. The fight waits, the hero gets a few seconds alone in the dark, and the damage is the same as without it. Players choose how often scenes play under Settings (Never, Sometimes, Always) and can tap to skip.

A new one: copy a file in `scripts/battle/ultimates/`, add it to the end of `UltimateScene.LIST` and to the `ultimate_scene` list in `fighter_data.gd`. `_script()` lists what happens at which second. The helpers (camera, light, effects, `strike()`, `final_blow()`) are in `ultimate_scene.gd` and follow the player's settings. A new shader also goes in `warm_up()` there, or its first use stutters. `tests/test_ultimate_scenes.gd` checks every scene by itself.

How a body reacts to a blow (flinch, stagger, launch, kneel): `scripts/battle/hit_reaction.gd`.

## 3D model from Blender
1. Save the `.blend` in `art/source/` (Godot ignores this folder).
2. File → Export → glTF 2.0, format **glTF Binary (.glb)**, into `art/models/`. Model faces Blender's Front view (numpad 1), feet at the origin, about 2 units tall.
3. Drag the `.glb` into the fighter's / enemy's `model_scene` (or a world's `arena_model`).
4. That's it: the game gives it the anime cel shading + outline and plays its animations automatically. Full checklist: **[BLENDER_EXPORT.md](BLENDER_EXPORT.md)**.

---

## Code-level changes (ask Claude)
- **Rename rarity tiers / change odds / add a tier:** `scripts/data/rarity.gd` (NAMES, COLORS, WEIGHTS, STAT_MULT, COST_MULT must stay the same length), plus the `@export_enum` lists in `fighter_data.gd`. Adding a tier: also add a value to every banner's custom `rarity_weights`.
- **Balance knobs:** top of `scripts/autoload/game.gd` (costs, pity, Mythic pity points, Mythic Tokens per craft, Secret Tokens per craft, drops, gems, stars, offline, speeds, sell prices) and `scripts/battle/battle.gd` (enemy scaling, boss frequency, slots).
- **Where fighters stand and the battle camera:** `scripts/battle/stage_view.gd`. Each entry is a choice under Settings > Game > Battle view.
- **Look of the whole scene:** `scripts/main.gd` (lighting, bloom, fog, camera), `shaders/`.
- **New unlock condition type:** add to the `unlock_type` enum in `fighter_data.gd`, then `Game.check_unlocks()` and `Game.unlock_text()`.

## Testing tricks
- `F9` wipes the save. `1`-`4` fire ultimates. `F11` fullscreen.
- Screenshot without touching your save: `godot --path . -- --test --shot=C:/tmp/x.png --shot-delay=4` plus any of `--fill-team`, `--wave=25`, `--ult`, `--summon`, `--team=garrock,taro,sable,aira` (put those fighter ids in the slots), `--shot-on-heavy` / `--shot-on-taunt` (screenshot right after one), `--log-heavy` (print heavy hits), `--panel=team|gear|summon|index|settings|craft|daily|achievements|modes|expeditions|pets|trinkets|bag|kitchen|sigils|awaken|shop|story`, `--mode=tower|daily|rush|story` (start that fight), `--set=damage_numbers:0,effects:1` (change settings; keys are in `scripts/data/options.gd`), `--panel=settings-text|settings-effects|settings-sound|settings-game` (a Settings tab), `--film=kuroha,vael` (play those ultimates one after another; add `--write-movie x.avi --fixed-fps 30` before the `--` to record), `--keep` (reuse the existing test save instead of wiping it).

## Keeping the game smooth
- Stat changes go through `Game.team_changed`. `Battle` only restarts the wave when different heroes are on the team; otherwise the heroes take over their new stats where they stand (`Fighter.upgrade()`).
- Shapes and unchanging materials that are built often come from `MeshKit`, `VFX.shared_toon()` and `VFX.shared_glow()`. Never change what they return. If something fades or changes colour, use `VFX.toon()` or `VFX.glow()`.
- Long lists of tiles use `TileList`, which only rebuilds tiles that changed. When a tile shows something new, add it to its `look` list too, or it won't update.
- Save with `Game.save_soon()`, not `Game.save_game()`.
