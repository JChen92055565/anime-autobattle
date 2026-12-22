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
