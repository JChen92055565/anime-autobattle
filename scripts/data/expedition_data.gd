class_name ExpeditionData
extends GiftData
## A trip for a fighter who isn't on the team. Lives in res://data/expeditions/.
## The gift fields are what the fighter brings back. Rarer fighters bring more
## gold (Modes.EXPEDITION_RARITY_BONUS).

@export var id: String = ""
@export var display_name: String = "Expedition"
@export var hours: float = 2.0
## Position in the list (low = first).
@export var order: int = 0
