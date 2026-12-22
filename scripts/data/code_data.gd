class_name CodeData
extends GiftData
## A code players type in Settings for a gift, once per save. Lives in res://data/codes/.
## Codes ship inside the game, so a curious player can find them in its files.

## What the player types. Capital letters and spaces around it don't matter.
@export var code: String = ""
## Turn off to stop a code from working.
@export var active: bool = true
