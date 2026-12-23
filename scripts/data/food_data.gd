class_name FoodData
extends Resource
## A dish for the kitchen. Lives in res://data/foods/. Its ingredients drop from
## normal waves. No two dishes may share an ingredient, so cooking one thing never
## costs you another.

@export var id: String = ""
@export var display_name: String = "Dish"
## Better dishes have ingredients that drop less often (Bag.INGREDIENT_WEIGHTS).
@export_enum("Rare", "Epic", "Legendary", "Mythic") var rarity: int = 0
@export var color: Color = Color(1.0, 0.8, 0.5)
## Ingredient names, and how many of each one dish takes (same length).
@export var ingredients: Array[String] = []
@export var amounts: Array[int] = []

@export_group("While it lasts, for the whole team")
## Percent attack (5 = +5%).
@export var atk: float = 0.0
## Percent max HP.
@export var hp: float = 0.0
## Percent attack speed.
@export var speed: float = 0.0
## Percent crit chance.
@export var crit: float = 0.0
## Percent extra gold from normal waves.
@export var gold: float = 0.0
