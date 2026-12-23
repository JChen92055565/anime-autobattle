extends Node
## Sigils (autoloaded as "Sigils"): modifiers you roll onto heroes with Sigil
## Tokens. "Sigil" is a placeholder name. The sigils are files in data/sigils/.
## A hero's sigil is saved on the hero (roster entry "sigil"); Game saves the rest.

signal changed

## Chance in percent for each rarity (Rare..Secret).
const WEIGHTS := [80.0, 17.0, 2.7, 0.29, 0.01]
## A Secret is guaranteed within this many rolls.
const SECRET_PITY := 10000
const TOKENS_PER_ROLL := 1

var tokens := 0
## Rolls since the last Secret.
var rolls := 0
## A new sigil waiting for "keep old" or "use new": {"uid", "id"}, or {}.
var offer: Dictionary = {}
## Rarities that are thrown away without asking.
var skip: Array[int] = []


func add_tokens(amount: int) -> void:
	tokens += amount
	changed.emit()


## The sigil a hero has, or null.
func of(e: Dictionary) -> SigilData:
	return Content.sigils.get(e.get("sigil", ""), null)


func bonus_of(e: Dictionary) -> Dictionary:
	var s := of(e)
	if s == null:
		return {"atk": 0.0, "hp": 0.0, "speed": 0.0, "crit": 0.0}
	return {"atk": s.atk / 100.0, "hp": s.hp / 100.0, "speed": s.speed / 100.0, "crit": s.crit / 100.0}


func of_rarity(rarity: int) -> Array:
	return Content.sigils.values().filter(func(s): return s.rarity == rarity)


## Chance in percent to roll exactly this sigil.
func chance_of(s: SigilData) -> float:
	return WEIGHTS[s.rarity] / of_rarity(s.rarity).size()


func can_roll() -> bool:
	return tokens >= TOKENS_PER_ROLL and offer.is_empty()


## Rolls once for a hero. The first sigil goes straight on. After that the new one
## waits in `offer`, unless its rarity is skipped or the hero already has it.
## Returns {"sigil": SigilData, "kept": true if the old one stayed}, or {}.
func roll(uid: int) -> Dictionary:
	var e := Game.entry(uid)
	if e.is_empty() or not can_roll():
		return {}
	tokens -= TOKENS_PER_ROLL
	rolls += 1
	var rarity := Rarity.SECRET if rolls >= SECRET_PITY else Rarity.roll(WEIGHTS)
	if rarity == Rarity.SECRET:
		rolls = 0
	var s: SigilData = of_rarity(rarity).pick_random()
	var kept := false
	if of(e) == null:
		_put_on(e, s.id)
	elif s.id == e["sigil"] or skip.has(rarity):
		kept = true
	else:
		offer = {"uid": uid, "id": s.id}
	changed.emit()
	Game.save_game()
	return {"sigil": s, "kept": kept}


## Answers a waiting offer.
func answer(use_new: bool) -> void:
	var e := Game.entry(int(offer.get("uid", -1)))
	if use_new and not e.is_empty():
		_put_on(e, offer["id"])
	offer = {}
	changed.emit()
	Game.save_game()


func toggle_skip(rarity: int) -> void:
	if skip.has(rarity):
		skip.erase(rarity)
	else:
		skip.append(rarity)
	changed.emit()
	Game.save_game()


func _put_on(e: Dictionary, id: String) -> void:
	e["sigil"] = id
	Game.roster_changed.emit()
	if Game.team.has(e["uid"]):
		Game.team_changed.emit()


# --- Save / load (called by Game) ------------------------------------------------------------

func to_save() -> Dictionary:
	return {"tokens": tokens, "rolls": rolls, "offer": offer, "skip": skip}


## Call after the roster is loaded.
func load_save(saved) -> void:
	var data: Dictionary = saved if typeof(saved) == TYPE_DICTIONARY else {}
	tokens = int(data.get("tokens", 0))
	rolls = int(data.get("rolls", 0))
	skip.clear()
	for r in data.get("skip", []):
		skip.append(int(r))
	offer = {}
	var o: Dictionary = data.get("offer", {})
	if Content.sigils.has(str(o.get("id", ""))) and not Game.entry(int(o.get("uid", -1))).is_empty():
		offer = {"uid": int(o["uid"]), "id": str(o["id"])}
	changed.emit()
