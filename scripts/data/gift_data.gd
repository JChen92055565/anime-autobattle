class_name GiftData
extends Resource
## A bundle of things to give the player. Base for daily rewards and codes.

@export var gems: int = 0
@export var gold: int = 0
## Extra gold worth this many waves at the player's best wave, so it stays useful later on.
@export var gold_waves: int = 0
## Also gives one random piece of gear of at least this rarity.
@export_enum("None:-1", "Rare:0", "Epic:1", "Legendary:2", "Mythic:3", "Secret:4") var gear_rarity: int = -1
