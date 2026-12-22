# Roadmap

What exists, and a menu of next steps. The creative director picks the order; Claude: suggest from here when asked "what next?", and move items to Done when finished.

## Done (systems, all with placeholder content)
- Auto-battle: 4 slots, waves, boss every 10, team wipe drops back a wave
- Roles: Melee, Ranged, Healer. Auto abilities, crits, attack speed
- Charged ultimates with slow-mo camera (click card or press 1-4; Auto Ult option)
- 4 worlds with their own enemies, bosses, sky and arena colours
- Summon banners (gold / gems), rate-ups, custom odds, per-banner pity, tier-up reveal, free skip
- Rarity tiers: Rare, Epic, Legendary, Mythic, Secret
- Secret / unlock-only fighters with conditions
- Gear (weapon / armor / charm) with rarity, drops, equip, salvage
- Trait synergies from fighter tags; awakening (stars) from duplicates
- Index (collection book), Settings (quality, volume, fullscreen), autosave, offline gold
- Placeholder synthesized sound effects
- 32 fighters; ability styles (Strike, Cleave, Barrage, Execute, Drain), HEAVY hits, lifesteal, fighter size
- Titanfall banner; Titan, Shadow, Beast and Iron traits
- Battle speed 1x / 2x / 3x; selling fighters (confirm for levelled, awakened or Legendary+) and bulk "sell spare copies"; favorites (can't be sold or used for awakening); Mythic+ sales require typing the fighter's name
- Taunt tanks (Brakka, Vael): force enemies to attack them and heal; armor stat
- Supports: Buff (Kiri, Solenne), Shield (Tamo, Aegira), Revive (Fen, Lirien)
- Secret Tokens: extra copies of a maxed Secret become tokens; 2 craft any Secret, unlock-only ones included (so they can be awakened)
- Premium Summon: 500 gems for x10, 20% Legendary / 1% Mythic odds, a Legendary guaranteed in every x10 (banner options `ten_only`, `guarantee_in_ten`)
- Gear stats are percentages, so gear stays useful at any level
- Chibi placeholder fighters: big-headed bodies with anime eyes, 5 hair styles, role/tag weapons, capes and halos by rarity, blinking and weapon swings; three-quarter view toward the camera
- Blender pipeline: imported .glb models get anime shading automatically (material name tricks), and play idle/attack/ability/ultimate/hit/death animations by name
- Original-style summoning: Mythic pity points (5,000), Mythic Tokens from maxed Mythics, Mythic Crafting (10 tokens = any Mythic), Auto Summon, Auto-sell duplicates by rarity
- Battle Stats panel: damage dealt, taken, healed and shielded per team member, for this wave or since the team changed
- Achievements: 10 goals in tiers (36 claims, 950 gems in total); older saves get credit where it can be worked out
- Daily rewards: 7-day calendar (70 gems a week); missing a day pauses it
- Daily quests: 3 a day from a pool of 11, plus a bonus (20 gems a day)
- Codes: typed in Settings, once per save. Placeholders: `WELCOME`, `FIRSTSUMMONS`

## Next: identity (creative director)
- [ ] Fill in `docs/CREATIVE_BRIEF.md`
- [ ] Rename the game, rarities, worlds and fighters to fit the brief
- [ ] First real character model in Blender → into the game
- [ ] UI style pass (fonts, colours, panel shapes) to match the brief

## Next: feel and graphics
- [ ] Per-fighter ultimate VFX (unique colours/shapes instead of the shared beam)
- [ ] Summon reveal in 3D: the pulled fighter appears on a pedestal with lights
- [ ] Character portraits on cards and in the Index
- [ ] Music per world
- [ ] Better enemy variety (shapes, sizes, attack styles)
- [ ] Damage types and elemental effects (burn, freeze, shock)

## Next: depth
- [ ] Enemy capture: defeated enemies have a small chance to join you
- [ ] Unlock-only fighters (Kuroha, Gravemaw, Vael) can now be crafted with Secret Tokens, but those need a maxed summonable Secret first: maybe boss-dropped shards too
- [ ] Levels scale linearly while costs and enemies scale exponentially: consider % growth, milestones or prestige
- [ ] Gear upgrading / reforging; gear sets with set bonuses
- [ ] Story mode (handcrafted stages with goals) next to infinite waves
- [ ] Boss mechanics (shields, enrage timers, "dodge" prompts)

## Later: online (big)
- [ ] Accounts and cloud saves
- [ ] Leaderboards (highest wave)
- [ ] Trading (needs a server that owns inventories, to stop duplication)
- [ ] Co-op raids
- [ ] Steam page, demo, wishlists
