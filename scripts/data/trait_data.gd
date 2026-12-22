class_name TraitData
extends Resource
## A team synergy. Lives in res://data/traits/. When the team has at least
## thresholds[i] fighters with this tag, bonus tier i applies to the whole team.
## Bonuses are fractions: 0.15 = +15%.

@export var tag: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var color: Color = Color(1, 1, 1)
@export var thresholds: Array[int] = [2, 4]
@export var atk_bonus: Array[float] = [0.1, 0.25]
@export var hp_bonus: Array[float] = [0.0, 0.0]
@export var speed_bonus: Array[float] = [0.0, 0.0]
@export var crit_bonus: Array[float] = [0.0, 0.0]
