class_name BattleStats
extends RefCounted
## Adds up what each team member did in battle, for the Battle Stats panel.
## Keyed by roster uid, so the totals survive a fighter falling and being revived.
##
## dealt:    HP and shield actually removed from enemies (overkill doesn't count)
## taken:    damage received after armor, including what a shield soaked up
## healed:   HP actually restored to anyone (overhealing doesn't count, revives do)
## shielded: damage soaked up by shields this fighter gave out

const KINDS := ["dealt", "taken", "healed", "shielded"]

## uid -> {"dealt": float, ...} for the current wave.
var wave: Dictionary = {}
## Same, since the team last changed.
var total: Dictionary = {}
var _team_uids: Array = []


func start_wave() -> void:
	wave.clear()


## Clears the totals if different fighters are on the team now.
## Levelling up, changing gear or swapping slots keeps them.
func set_team(uids: Array) -> void:
	var sorted_uids := uids.filter(func(u): return u != -1)
	sorted_uids.sort()
	if sorted_uids == _team_uids:
		return
	_team_uids = sorted_uids
	total.clear()


## Enemies have uid -1 and are ignored.
func add(uid: int, kind: String, amount: float) -> void:
	if uid == -1 or amount <= 0.0:
		return
	for book in [wave, total]:
		if not book.has(uid):
			book[uid] = {"dealt": 0.0, "taken": 0.0, "healed": 0.0, "shielded": 0.0}
		book[uid][kind] += amount


func value(uid: int, kind: String, this_wave: bool) -> float:
	var book := wave if this_wave else total
	return float(book[uid][kind]) if book.has(uid) else 0.0


## Everyone's sum for the current wave.
func wave_total(kind: String) -> float:
	var sum := 0.0
	for row in wave.values():
		sum += row[kind]
	return sum
