class_name WorldData
extends Resource
## A world (chapter) of the wave ladder: which enemies appear, which boss guards
## every 10th wave, and how the sky and arena look. Lives in res://data/worlds/.
## A world runs from its start_wave until the next world's start_wave.

@export var id: String = ""
@export var display_name: String = "World"
@export_multiline var description: String = ""
@export var start_wave: int = 1
@export var enemies: Array[EnemyData] = []
@export var boss: EnemyData
## Best gear rarity that this world's fragments can craft.
@export_enum("Rare:0", "Epic:1", "Legendary:2", "Mythic:3") var craft_rarity: int = 1

@export_group("Look")
@export var sky_top: Color = Color(0.04, 0.03, 0.12)
@export var sky_horizon: Color = Color(0.75, 0.3, 0.4)
@export var ambient: Color = Color(0.45, 0.42, 0.7)
@export var fog: Color = Color(0.55, 0.4, 0.65)
@export var sun: Color = Color(1.0, 0.86, 0.72)
@export var rune: Color = Color(0.35, 0.75, 1.0)
@export var floor_color: Color = Color(0.3, 0.28, 0.4)
## Optional finished arena from Blender; replaces the placeholder arena.
@export var arena_model: PackedScene
## Optional background music for this world.
@export var music: AudioStream
