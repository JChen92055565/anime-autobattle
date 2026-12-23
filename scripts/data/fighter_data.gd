class_name FighterData
extends Resource
## One collectible fighter. Each fighter is a .tres file in res://data/fighters/
## and is picked up automatically. Edit them in the Inspector.

@export var id: String = ""
@export var display_name: String = "Fighter"
@export var title: String = ""
@export_multiline var lore: String = ""
@export_enum("Rare", "Epic", "Legendary", "Mythic", "Secret") var rarity: int = 0
## Melee dashes in, Ranged shoots, Healer heals the most hurt ally.
@export_enum("Melee", "Ranged", "Healer") var role: int = 0
## Trait tags (e.g. "Blade", "Flame"). Fielding several fighters with the same
## tag activates that trait's bonus (see res://data/traits/).
@export var tags: Array[String] = []

@export_group("Stats")
@export var base_hp: float = 100.0
@export var base_atk: float = 12.0
## Seconds between basic attacks.
@export var attack_interval: float = 1.2
## Damage reduction: 0.3 = takes 30% less damage. Max 0.9.
@export_range(0.0, 0.9, 0.05) var armor: float = 0.0

@export_group("Ability")
## Fires automatically on every Nth attack.
@export var ability_name: String = "Special"
@export var ability_every: int = 4
@export var ability_mult: float = 2.5
## How the ability lands (Healers ignore this):
## Strike: one big hit. Cleave: hits every enemy. Barrage: `ability_hits` quick
## hits on random enemies (mult is per hit). Execute: up to 3x damage the lower
## the target's health. Drain: heals itself for the damage dealt.
## Taunt: forces every enemy to attack this fighter for `taunt_seconds` and
## restores `taunt_heal` of its max HP (its ultimate taunts too).
## Buff: whole team gets +`buff_atk` attack and +`buff_speed` speed for `buff_seconds`.
## Shield: whole team gets a shield worth `shield_pct` of their max HP
##   (also at the start of every wave).
## Revive: brings a fallen teammate back with `revive_hp` of their HP,
##   up to `revives_per_wave` times per wave. With no one to revive it just hits.
## Support ultimates do a stronger version (Revive's brings back everyone).
## Any ability with mult >= 8 is a HEAVY hit: giant numbers, shockwave, big shake.
@export_enum("Strike", "Cleave", "Barrage", "Execute", "Drain", "Taunt", "Buff", "Shield", "Revive") var ability_style: int = 0
@export var ability_hits: int = 5
@export var taunt_seconds: float = 4.0
## Fraction of max HP restored when taunting (0.6 = 60%).
@export var taunt_heal: float = 0.5
@export var buff_atk: float = 0.25
@export var buff_speed: float = 0.15
@export var buff_seconds: float = 5.0
@export var shield_pct: float = 0.2
@export var revive_hp: float = 0.5
@export var revives_per_wave: int = 1
## Passive: heals for this fraction of all damage dealt (0.1 = 10%).
@export var lifesteal: float = 0.0

@export_group("Ultimate")
## Charges up in battle; the player clicks the fighter's card to unleash it
## (or Auto Ult fires it). Hits every enemy; a Healer's heals every ally.
@export var ultimate_name: String = "Ultimate"
@export_multiline var ultimate_description: String = ""
@export var ultimate_mult: float = 5.0
## A cutscene for the ultimate (scripts/battle/ultimates/). None = the short version.
@export_enum("None", "Total Eclipse", "Foxfire Dominion", "Final Supper", "Last Light") var ultimate_scene: int = 0

@export_group("Awakened form")
## Name after awakening (Legendary and up). Empty: "Awakened <name>".
@export var awakened_name: String = ""

@export_group("Obtaining")
## False = can't be summoned; only obtainable through the unlock condition.
@export var summonable: bool = true
@export_enum("None", "Reach wave", "Beat a boss with 3+ of a tag", "Own N different fighters", "Summon N times") var unlock_type: int = 0
@export var unlock_value: int = 0
@export var unlock_tag: String = ""
## Shown in the Index before it's unlocked. Keep it mysterious.
@export var unlock_hint: String = ""

@export_group("Look")
@export var body_color: Color = Color(0.9, 0.9, 0.9)
@export var accent_color: Color = Color(1, 1, 1)
## Drop in a model exported from Blender (.glb in res://art/models/).
## Leave empty to use art/models/<id>.vrm or .glb, or the placeholder body if there is none.
@export var model_scene: PackedScene
## 1 = as exported. VRoid heroes (.vrm) are already sized for the game: 175 cm = 2 units.
@export var model_scale: float = 1.0
## Swap the model's Blender materials for the game's anime cel shading + outline.
## Turn off to show the model exactly as exported.
@export var toon_shading: bool = true
## Height of the model's head, so the health bar sits above it.
## VRoid heroes measure this by themselves.
@export var model_height: float = 2.0
## Fighting style, for human-shaped models without animations of their own (all VRoid
## heroes). Auto picks from the role and tags: Melee = Sword (Beast = Fists), others = Magic.
@export_enum("Auto", "Sword", "Fists", "Magic", "Gun", "Blade", "Crusher", "Guard", "Fan") var moves: int = 0
## The weapon as its own model, held in the right hand. Its handle is at 0,0,0 and it
## points up (Blender's Z).
@export var weapon_scene: PackedScene
## A shield or second weapon for the left hand. The grip is at 0,0,0, the top points up
## (Blender's Z) and the front looks toward Blender's Front view (-Y).
@export var offhand_scene: PackedScene
## VRoid heroes without a weapon_scene hold a simple placeholder weapon. Off = empty hands.
@export var stand_in_weapon: bool = true
## Visual size on the battlefield. Titans ~1.3, bosses 1.6 to 2.0.
@export var size: float = 1.0
## Portrait for UI cards (optional).
@export var portrait: Texture2D


func awakened_title() -> String:
	return awakened_name if awakened_name != "" else "Awakened %s" % display_name
