class_name GearEffect
extends Resource
## Something a piece of gear does in battle: its passive or its ability.
## Fill in what it should do and leave the rest at 0.

@export var display_name: String = ""
@export_enum("One enemy", "All enemies", "Wearer", "Whole team") var target: int = 0
## Damage in percent of the wearer's attack (250 = 2.5x).
@export var damage: float = 0.0
## Healing in percent of each target's max HP.
@export var heal: float = 0.0
## Shield in percent of each target's max HP.
@export var shield: float = 0.0
@export_enum("none", "burn", "stun", "break", "regen", "guard", "might", "haste") var status: String = "none"
## Strength of the status in percent (see Status.EFFECTS).
@export var power: float = 0.0
## How long the status lasts.
@export var seconds: float = 0.0

const TARGET_TEXT := ["one enemy", "all enemies", "the wearer", "the whole team"]


## "250% ATK damage and Burn 30% for 5s on all enemies"
func describe() -> String:
	var parts: Array[String] = []
	if damage > 0.0:
		parts.append("%d%% ATK damage" % int(damage))
	if heal > 0.0:
		parts.append("%d%% HP healing" % int(heal))
	if shield > 0.0:
		parts.append("a shield of %d%% HP" % int(shield))
	if status != "none":
		parts.append("%s%s for %ss" % [Status.NAMES[status], " %d%%" % int(power) if power > 0.0 else "", ("%.1f" % seconds).trim_suffix(".0")])
	return "%s on %s" % [" and ".join(parts), TARGET_TEXT[target]]
