class_name QuestData
extends Resource
## A daily quest. Lives in res://data/quests/. Three are picked each day, never
## two with the same counter. Avoid goals a player stuck on a boss can't reach.

@export var id: String = ""
## Shown to the player. %s becomes the goal, e.g. "Clear %s waves".
@export var description: String = ""
@export_enum("summons", "waves_cleared", "enemies_defeated", "gear_found", "levels_gained", "ultimates_used") var counter: String = "waves_cleared"
@export var goal: int = 10
@export var gems: int = 5
