class_name GearData
extends Resource
## A gear base (e.g. "Ember Fang"). Lives in res://data/gear/. Drops roll a
## rarity on top, which multiplies these stats (Rarity.STAT_MULT).

@export var id: String = ""
@export var display_name: String = "Gear"
@export_enum("Weapon", "Armor", "Charm") var slot: int = 0
## Percent attack (8 = +8% attack). Percentages keep gear useful at every level.
@export var atk: float = 0.0
## Percent max HP (10 = +10% HP).
@export var hp: float = 0.0
## Percent attack speed (10 = attacks 10% faster).
@export var speed: float = 0.0
## Percent crit chance. Crits deal double damage.
@export var crit: float = 0.0
@export var color: Color = Color(0.8, 0.8, 0.9)
@export var icon: Texture2D

@export_group("Passive")
## Works on gear of PASSIVE_RARITY and better. Leave empty for none.
@export var passive: GearEffect
@export_enum("When hitting an enemy", "When a wave starts") var passive_when: int = 0
## Chance in percent each time.
@export var passive_chance: float = 100.0

@export_group("Ability")
## Works on gear of ABILITY_RARITY and better. Fired by a tap, or by itself on Auto.
@export var ability: GearEffect

const PASSIVE_RARITY := Rarity.EPIC
const ABILITY_RARITY := Rarity.MYTHIC


func passive_text() -> String:
	var start := "When a wave starts" if passive_when == 1 else "%d%% chance on hit" % int(passive_chance)
	return "%s: %s" % [start, passive.describe()]
