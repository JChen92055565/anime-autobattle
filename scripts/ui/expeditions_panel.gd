class_name ExpeditionsPanel
extends Modal
## Send fighters who aren't on the team on trips of a few hours.
## Each slot is built once and only updated, so a click is never lost.

var hud
var _slots: Array = []
## Slot -> uid of the fighter picked to go.
var _picked := {}
var _wait := 0.0


func _build() -> void:
	title = "Expeditions"
	_title_label.text = title
	body.add_child(UIKit.label("Send fighters who aren't on any of your saved teams. They keep going while the game is closed.\nRarer fighters bring back more gold.", 20, Color(1, 1, 1, 0.75), 2))
	for slot in Modes.EXPEDITION_SLOTS:
		_slots.append(_build_slot(slot))
	Modes.changed.connect(refresh)
	Game.roster_changed.connect(refresh)


func _process(delta: float) -> void:
	_wait -= delta
	if visible and _wait <= 0.0:
		_wait = 0.5
		refresh()


func _build_slot(slot: int) -> Dictionary:
	var card := UIKit.panel(Color(0.1, 0.08, 0.17, 0.95), UIKit.BORDER, 16)
	card.custom_minimum_size = Vector2(1120, 0)
	body.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	box.add_child(head)
	var fighter := UIKit.label("", 24, Color.WHITE, 4)
	fighter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(fighter)
	var prev := UIKit.button("<", Color(0.4, 0.4, 0.5), 20)
	var next := UIKit.button(">", Color(0.4, 0.4, 0.5), 20)
	prev.pressed.connect(_pick_next.bind(slot, -1))
	next.pressed.connect(_pick_next.bind(slot, 1))
	head.add_child(prev)
	head.add_child(next)

	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", 10)
	box.add_child(choices)
	var choice_buttons: Array = []
	for x in Content.expeditions:
		var b := UIKit.button("", Color(0.25, 0.55, 0.45), 18)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): Modes.send(slot, x.id, _picked.get(slot, -1)))
		choices.add_child(b)
		choice_buttons.append(b)

	var away := HBoxContainer.new()
	away.add_theme_constant_override("separation", 12)
	box.add_child(away)
	var status := UIKit.label("", 20, Color(0.75, 0.9, 1.0), 2)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	away.add_child(status)
	var collect := UIKit.button("Collect", Color(0.95, 0.65, 0.2), 22)
	collect.pressed.connect(_on_collect.bind(slot))
	away.add_child(collect)
	var recall := UIKit.button("Call back (no prize)", Color(0.55, 0.3, 0.3), 18)
	recall.pressed.connect(func(): Modes.call_back(slot))
	away.add_child(recall)
	return {"fighter": fighter, "prev": prev, "next": next, "choices": choices, "buttons": choice_buttons, "away": away, "status": status, "collect": collect, "recall": recall}


func refresh() -> void:
	if not visible:
		return
	_fix_picks()
	for slot in _slots.size():
		var ui: Dictionary = _slots[slot]
		var busy: bool = Modes.trips.has(slot)
		(ui["choices"] as Control).visible = not busy
		(ui["prev"] as Control).visible = not busy
		(ui["next"] as Control).visible = not busy
		(ui["away"] as Control).visible = busy
		if busy:
			_refresh_trip(ui, slot)
		else:
			_refresh_choices(ui, _picked.get(slot, -1))


func _refresh_trip(ui: Dictionary, slot: int) -> void:
	var trip: Dictionary = Modes.trips[slot]
	var x := Modes.expedition(trip["id"])
	var left := Modes.seconds_left(slot)
	_show_fighter(ui["fighter"], trip["uid"])
	var prize := ", ".join(Rewards.gift_lines(Modes.expedition_gift(x, trip["uid"])))
	(ui["status"] as Label).text = "%s: %s\n%s" % [x.display_name, "back!" if left == 0 else "%s left" % _time_text(left), prize]
	(ui["collect"] as Control).visible = left == 0
	(ui["recall"] as Control).visible = left > 0


func _refresh_choices(ui: Dictionary, uid: int) -> void:
	_show_fighter(ui["fighter"], uid)
	for i in Content.expeditions.size():
		var x: ExpeditionData = Content.expeditions[i]
		var b: Button = ui["buttons"][i]
		b.text = "%s  (%dh)\n%s" % [x.display_name, int(x.hours), "\n".join(Rewards.gift_lines(Modes.expedition_gift(x, uid)))]
		b.disabled = uid == -1


func _show_fighter(label: Label, uid: int) -> void:
	var e := Game.entry(uid)
	if e.is_empty():
		label.text = "No spare fighter. Summon more to send one."
		label.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
		return
	var data := Game.get_data(e["id"])
	label.text = "%s %s  Lv%d" % [Rarity.name_of(data.rarity), data.display_name, int(e["level"])]
	label.add_theme_color_override("font_color", Rarity.color_of(data.rarity).lightened(0.3))


func _time_text(seconds: int) -> String:
	if seconds < 60:
		return "%ds" % seconds
	return "%dh %dm" % [int(seconds / 3600.0), int((seconds % 3600) / 60.0)]


## Gives every free slot a different fighter who can go.
func _fix_picks() -> void:
	var free: Array = Modes.idle_fighters().map(func(e): return e["uid"])
	var used := []
	for slot in _slots.size():
		if Modes.trips.has(slot):
			_picked.erase(slot)
			continue
		var uid: int = _picked.get(slot, -1)
		if not free.has(uid) or used.has(uid):
			uid = -1
			for other in free:
				if not used.has(other) and not _picked.values().has(other):
					uid = other
					break
		_picked[slot] = uid
		used.append(uid)


func _pick_next(slot: int, step: int) -> void:
	var free: Array = Modes.idle_fighters().map(func(e): return e["uid"])
	var current: int = _picked.get(slot, -1)
	free = free.filter(func(uid): return uid == current or not _picked.values().has(uid))
	if free.is_empty():
		return
	_picked[slot] = free[posmod(free.find(current) + step, free.size())]
	refresh()


func _on_collect(slot: int) -> void:
	var text := Modes.collect(slot)
	if text != "":
		Sfx.play("coin")
		hud.toast("Expedition: %s" % text, UIKit.GOLD)
