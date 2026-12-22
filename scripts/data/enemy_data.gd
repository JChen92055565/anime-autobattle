class_name EnemyData
extends FighterData
## An enemy type. Lives in res://data/enemies/ and is listed in a world's
## enemy pool (or as its boss). Uses FighterData's look/ability fields;
## its strength scales with the wave number times these multipliers.

@export_group("Enemy")
@export var hp_mult: float = 1.0
@export var atk_mult: float = 1.0
@export var gold_mult: float = 1.0
# Visual size: `size`, in the Look group (shared with fighters).
