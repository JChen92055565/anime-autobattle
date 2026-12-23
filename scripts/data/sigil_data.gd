class_name SigilData
extends Resource
## A sigil: a modifier rolled onto a hero (see the Sigils autoload). Lives in
## res://data/sigils/. "Sigil" is a placeholder name.

@export var id: String = ""
@export var display_name: String = "Sigil"
## Decides how rare it is: Sigils.WEIGHTS, shared by all sigils of that rarity.
@export_enum("Rare", "Epic", "Legendary", "Mythic", "Secret") var rarity: int = 0
@export var color: Color = Color(0.5, 0.8, 1.0)

@export_group("Bonus for the hero")
## Percent attack (10 = +10%).
@export var atk: float = 0.0
## Percent max HP.
@export var hp: float = 0.0
## Percent attack speed.
@export var speed: float = 0.0
## Percent crit chance.
@export var crit: float = 0.0
