# Roadmap

What exists, and a menu of next steps. The creative director picks the order; Claude: suggest from here when asked "what next?", and move items to Done when finished.

## Done (systems, all with placeholder content)
- Auto-battle: 4 slots, waves, boss every 10, team wipe starts over from wave 1 (best wave is kept)
- Roles: Melee, Ranged, Healer. Auto abilities, crits, attack speed
- Charged ultimates with slow-mo camera (click card or press 1-4; Auto Ult option)
- 4 worlds with their own enemies, bosses, sky and arena colours
- Summon banners (gold / gems), rate-ups, custom odds, per-banner pity, tier-up reveal, free skip
- Rarity tiers: Rare, Epic, Legendary, Mythic, Secret
- Secret / unlock-only fighters with conditions
- Gear (weapon / armor / charm) with rarity, drops, equip, salvage
- Trait synergies from fighter tags; star-ups from duplicates
- Index (collection book), Settings (quality, volume, fullscreen), autosave, offline gold
- Sound effects layered from free recordings, with variants per kind of attack
- Drawn hit effects per kind of attack (cut, burst, magic ring, healing sparkle)
- 32 fighters; ability styles (Strike, Cleave, Barrage, Execute, Drain), HEAVY hits, lifesteal, fighter size
- Titanfall banner; Titan, Shadow, Beast and Iron traits
- Battle speed 1x / 2x / 3x; selling fighters (confirm for levelled, awakened or Legendary+) and bulk "sell spare copies"; favorites (can't be sold or used for awakening); Mythic+ sales require typing the fighter's name
- Taunt tanks (Brakka, Vael): force enemies to attack them and heal; armor stat
- Supports: Buff (Kiri, Solenne), Shield (Tamo, Aegira), Revive (Fen, Lirien)
- Secret Tokens: extra copies of a maxed Secret become tokens; 2 craft any Secret, unlock-only ones included (so they can be awakened)
- Premium Summon: 500 gems for x10, 20% Legendary / 1% Mythic odds, a Legendary guaranteed in every x10 (banner options `ten_only`, `guarantee_in_ten`)
- Gear stats are percentages, so gear stays useful at any level
- Stand-in fighters: bodies about 6 heads tall with anime eyes, 5 hair styles, role/tag weapons, capes and halos by rarity, blinking and weapon swings; three-quarter view toward the camera
- Blender pipeline: imported .glb models get anime shading automatically (material name tricks), and play idle/attack/ability/ultimate/hit/death animations by name
- VRoid pipeline: a `.vrm` named after a fighter gets the game's shading, blinking, bouncy hair, a placeholder weapon and shared animations by itself
- Original-style summoning: Mythic pity points (5,000), Mythic Tokens from maxed Mythics, Mythic Crafting (10 tokens = any Mythic), Auto Summon, Auto-sell duplicates by rarity
- Battle Stats panel: damage dealt, taken, healed and shielded per team member, for this wave or since the team changed
- Achievements: 10 goals in tiers (36 claims, 950 gems in total); older saves get credit where it can be worked out
- Daily rewards: 7-day calendar (70 gems a week); missing a day pauses it
- Daily quests: 3 a day from a pool of 11, plus a bonus (20 gems a day)
- Modes menu, with World Boss and Steam Rankings as "coming later" placeholders
- Challenge tower: opens at wave 20, prizes grow every floor (gear every 5th, pet egg every 10th, Mythic Token every 25th)
- Daily boss score: most damage in 60 seconds, five goals a day, unlimited tries, personal record. Opens at wave 10
- Guaranteed rare drop: bosses have an extra 0.5% chance of Mythic gear, guaranteed after 200 boss wins without one
- Boss Rush: opens at wave 60. 8 bosses in a row with little healing, and slow fights make bosses angrier. Clearing it unlocks a harder rank. Pays Forge Cores (placeholder name)
- Gear upgrades for Legendary and better, +10% stats each: Forge Cores up to +5, then a spare copy per level up to +10
- New main screen: wave, pause, speed and auto top middle; gold, gems and settings top right; menus on the left; Summon bottom right. Icons are placeholders drawn in code
- Heroes menu: portraits taken from the 3D fighters, drag and drop, 4 saved teams that remember their heroes and gear
- Bag, and gear crafting: each world's waves give its fragments, and those craft gear. Later worlds make better gear
- Gear passives (Epic and up) and abilities (Mythic). Tap the square above a hero in Manual, or let Auto use them. All 9 pieces have placeholder effects and names
- Status effects: Burn, Stun, Armor Break, Regen, Guard, Might, Haste. Enemies don't use them yet
- Expeditions: 3 slots, trips of 2, 6 or 12 hours for fighters who aren't on the team
- Pets: a separate system from Boss Rush. 7 placeholder pets, eggs, levels 1 to 5, a bonus for the whole team
- Settings in tabs (Graphics, Battle text, Effects, Sound, Game): damage numbers, effect words, health bars, effects, shake, flashes, slow motion, frame rate, separate volumes, pausing and more. The music volume has nothing to play until worlds have music
- Salvage: pick pieces, or all of a rarity, for gold, ore and gems, with a confirmation. Auto salvage by rarity and grade
- Gear grades S to D, and reforging with ore: keep the old roll or the new one
- Sigils (placeholder name for the "crest" idea): rolled bonuses for heroes, with odds shown and a Secret guaranteed within 10,000 rolls. Tokens drop from enemies and bosses
- Awakening for Legendary and better heroes: level 25 plus gems for 25% more ATK and HP. Merging duplicates is now called "Star up"
- Bag with labelled tabs, XP scrolls, and a kitchen: 6 dishes with their own ingredients, each a small bonus for the team
- Pets: shiny versions, fusing and selling spares, sorting, and trinkets (a small gacha pets wear). Eggs can drop from normal waves
- Summon page: big banner, x1 / x10 / x50, Gold and Diamond luck (dearer, better odds), hide summons, limited banners. The Index lives here and pays gems for collecting heroes
- Shop with Steam and Skins pages, both "coming later" placeholders
- Story mode (template): World 1 with 4 chapters of 5 stages (2 regular, 2 elite, 1 boss), in Normal, Hard, Nightmare and Abyss. 3 stars per stage, recommended power, fastest win, own gear per stage, auto-repeat and auto-next. Placeholders: all story text, chapter and stage names, rewards and balance
- Battle view: four sets of fighter positions and camera angles (Classic, Showcase, Heroes first, Low angle), switched in Settings
- Softer anime shading with coloured outlines
- Own looks, weapons and ultimate cutscenes for four Secret heroes (Kuroha, Shirabi, Gravemaw, Vael), as a trial of the art style
- Attack combos, weapon trails, and enemies that flinch, stagger, fly and kneel
- Ultimates stay in the background while a menu or a summon is open, a paused fight stays paused while summoning, and ultimate cutscenes can be turned off (Settings, Game)
- Save backup: a second copy, renewed every 5 minutes, loads by itself if the save is damaged
- Automatic tests for the main systems, run by the health check (`docs/TESTING.md`)
- Codes: typed in Settings, once per save. Placeholders: `WELCOME`, `FIRSTSUMMONS`

## Next: identity (creative director)
- [ ] Fill in `docs/CREATIVE_BRIEF.md`
- [ ] Rename the game, rarities, worlds and fighters to fit the brief
- [ ] Final Kaito, designed by Zinus1234. A stand-in is in the game now (`art/models/kaito.vrm`, see `docs/VROID.md`)
- [ ] Own looks and weapons for the other heroes (`weapon_scene`; now simple shapes), a bow animation, and off-hand items (shield, banner, lantern)
- [ ] UI style pass (fonts, colours, panel shapes) to match the brief

## Next: feel and graphics
- [ ] Ultimate cutscenes for the other heroes (four Secrets have one; the rest use the ultimate camera with an effect per style)
- [ ] Summon reveal in 3D: the pulled fighter appears on a pedestal with lights
- [ ] Character portraits on cards and in the Index
- [ ] Music per world
- [ ] Better enemy variety (shapes, sizes, attack styles)
- [ ] Damage types, and status effects for fighters and enemies (gear has them already)

## Next: modes (picked by the creative director, 2026-12-22)
- [ ] World boss: one boss for all players, with health based on player data. Needs online play first. To collect: how many players are active, and how much damage they do in a try (the daily boss already measures this per player)
- [ ] Steam rankings: think it through first. Open points:
  - Which boards: best wave, tower floor, daily boss damage (the game already keeps all three in the save)
  - Daily boss damage isn't comparable between players, because the boss scales with each player's best wave. A ranked version needs one fixed strength
  - Saves are plain text on the player's PC, so scores can be faked. Decide how much that matters
  - Needs a Steam app ID and a Godot Steam plugin
- [ ] Real art for pets, plus a hatching animation

## Next: summon, shop and awakening (from the creative director's recordings, 2026-12-23)
- [ ] Summon animations, with the skip option that already exists
- [ ] Skins: looks only, no stats. Needs skin art first
- [ ] Shop: decide what it links to on Steam. Not pay to win
- [ ] End dates and a schedule for limited banners (`last_day` on the banner)
- [ ] Awakened looks: own model or outfit per hero (now a glowing ring and sparks), and own awakened names (`awakened_name`)
- [ ] Final names and icons for sigils, trinkets and dishes

## Next: story mode
- [ ] Write the story: chapter intros and a line per stage (`data/story/`), after the setting in the creative brief
- [ ] World 2 and later (the menu shows a locked World 2 button)
- [ ] Own places, enemies and bosses per chapter (they borrow the four wave worlds now)
- [ ] Gear that only drops in the story (stages drop the nine normal pieces now)
- [ ] Dialogue scenes before and after bosses

## Next: depth
- [ ] Enemy capture: defeated enemies have a small chance to join you
- [ ] Unlock-only fighters (Kuroha, Gravemaw, Vael) can now be crafted with Secret Tokens, but those need a maxed summonable Secret first: maybe boss-dropped shards too
- [ ] Levels scale linearly while costs and enemies scale exponentially: consider % growth, milestones or prestige
- [ ] Gear sets with set bonuses
- [ ] Boss mechanics (shields, enrage timers, "dodge" prompts)

## Later: online (big)
- [ ] Accounts and cloud saves
- [ ] Trading (needs a server that owns inventories, to stop duplication)
- [ ] Co-op raids
- [ ] Steam page, demo, wishlists
