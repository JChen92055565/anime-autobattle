class_name TrinketData
extends Resource
## Something a pet wears. Comes out of trinket capsules, which cost gems. Lives in
## res://data/trinkets/. "Trinket" is a placeholder name ("Charm" is a gear slot).

@export var id: String = ""
@export var display_name: String = "Trinket"
@export_enum("Rare", "Epic", "Legendary", "Mythic") var rarity: int = 0
@export var color: Color = Color(1.0, 0.6, 0.8)
## Percent attack and max HP for the whole team while the pet is with it.
@export var power: float = 1.0
