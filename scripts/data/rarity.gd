class_name Rarity
## Rarity tiers and their tuning numbers. Change odds and multipliers here.

const RARE := 0
const EPIC := 1
const LEGENDARY := 2
const MYTHIC := 3
const SECRET := 4

const NAMES := ["Rare", "Epic", "Legendary", "Mythic", "Secret"]

const COLORS := [
	Color(0.3, 0.62, 1.0),   # Rare: blue
	Color(0.72, 0.38, 1.0),  # Epic: purple
	Color(1.0, 0.76, 0.2),   # Legendary: gold
	Color(1.0, 0.22, 0.32),  # Mythic: crimson
	Color(0.15, 1.0, 0.8),   # Secret: cyan (cycles through a rainbow in the UI)
]

## Summon odds in percent. Must add up to 100.
const WEIGHTS := [70.0, 23.0, 5.5, 1.4, 0.1]

## Stat multiplier applied on top of a fighter's base stats.
const STAT_MULT := [1.0, 1.5, 2.3, 3.6, 5.5]

## Level-up cost multiplier.
const COST_MULT := [1.0, 1.4, 2.0, 3.0, 4.5]


static func name_of(rarity: int) -> String:
	return NAMES[clampi(rarity, 0, NAMES.size() - 1)]


static func color_of(rarity: int) -> Color:
	return COLORS[clampi(rarity, 0, COLORS.size() - 1)]


## Rolls a rarity using WEIGHTS (or custom weights, e.g. from a banner).
static func roll(weights: Array = WEIGHTS) -> int:
	var total := 0.0
	for w in weights:
		total += float(w)
	var r := randf() * total
	for i in weights.size():
		r -= float(weights[i])
		if r <= 0.0:
			return i
	return RARE
