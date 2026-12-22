class_name FighterData
extends Resource
## One collectible fighter. Each fighter is a .tres file in res://data/fighters/
## and shows up in summons automatically. Edit them in the Inspector.

@export var id: String = ""
@export var display_name: String = "Fighter"
@export var title: String = ""
@export_enum("Rare", "Epic", "Legendary", "Mythic", "Secret") var rarity: int = 0
@export_enum("Melee", "Ranged") var role: int = 0

@export_group("Stats")
@export var base_hp: float = 100.0
@export var base_atk: float = 12.0
## Seconds between basic attacks.
@export var attack_interval: float = 1.2

@export_group("Ability")
@export var ability_name: String = "Special"
## The ability fires on every Nth attack.
@export var ability_every: int = 4
@export var ability_mult: float = 2.5

@export_group("Look")
@export var body_color: Color = Color(0.9, 0.9, 0.9)
@export var accent_color: Color = Color(1, 1, 1)
## Drop in a model exported from Blender (.glb in res://art/models/).
## Leave empty to use the placeholder body.
@export var model_scene: PackedScene
@export var model_scale: float = 1.0
## Height of the model's head, so the health bar sits above it.
@export var model_height: float = 2.0
