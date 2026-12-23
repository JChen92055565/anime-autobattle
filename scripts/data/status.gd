class_name Status
## Status effects a fighter can have in battle. Gear gives them (GearEffect).
## Fighter.apply_status() starts one, and Fighter does what each one says.

const NAMES := {
	"burn": "Burn", "stun": "Stun", "break": "Armor Break",
	"regen": "Regen", "guard": "Guard", "might": "Might", "haste": "Haste",
}

const COLORS := {
	"burn": Color(1.0, 0.45, 0.15), "stun": Color(1.0, 0.9, 0.3), "break": Color(0.85, 0.5, 1.0),
	"regen": Color(0.4, 1.0, 0.5), "guard": Color(0.4, 0.7, 1.0), "might": Color(1.0, 0.35, 0.4),
	"haste": Color(0.4, 1.0, 0.95),
}

## What each one does. The strength is a percentage set in the gear's GearEffect.
const EFFECTS := {
	"burn": "takes damage every second, a percentage of the attacker's ATK",
	"stun": "can't act",
	"break": "takes more damage",
	"regen": "heals a percentage of max HP every second",
	"guard": "takes less damage",
	"might": "deals more damage",
	"haste": "attacks faster",
}

## Bosses shake off a stun this much sooner.
const BOSS_STUN_SHARE := 0.5


## General explanation, for the gear menu.
static func explain(id: String) -> String:
	var note := " Bosses recover twice as fast." if id == "stun" else ""
	return "%s: %s.%s" % [NAMES[id], EFFECTS[id], note]
