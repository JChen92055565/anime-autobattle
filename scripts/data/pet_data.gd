class_name PetData
extends Resource
## A pet. Lives in res://data/pets/. One pet follows the team at a time and its
## bonuses apply to every fighter. Hatching a pet you own raises its level.

@export var id: String = ""
@export var display_name: String = "Pet"
@export_multiline var lore: String = ""
@export_enum("Rare", "Epic", "Legendary", "Mythic", "Secret") var rarity: int = 0

@export_group("Team bonus at level 1")
## Percent attack for the whole team (5 = +5%).
@export var atk: float = 0.0
## Percent max HP.
@export var hp: float = 0.0
## Percent attack speed.
@export var speed: float = 0.0
## Percent crit chance.
@export var crit: float = 0.0

@export_group("Look")
@export var body_color: Color = Color(0.9, 0.8, 0.7)
@export var accent_color: Color = Color(0.4, 0.8, 1.0)
## Optional model from Blender. Without one, a round placeholder is drawn.
@export var model_scene: PackedScene
@export var model_scale: float = 1.0
