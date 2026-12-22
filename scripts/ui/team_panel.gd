class_name TeamPanel
extends Control
## Team and upgrades screen: pick a slot, pick a fighter from your collection,
## put them in the slot or level them up with gold.

var _slot := 0
var _selected := -1  # roster index

var _slot_box: VBoxContainer
var _list: VBoxContainer
var _details: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := UIKit.panel(UIKit.BG, Color(1, 1, 1, 0.18), 24)
	add_child(panel)
	UIKit.place(panel, 0.5, 0.5)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 14)
	panel.add_child(outer)

	var header := HBoxContainer.new()
	var title := UIKit.label("Team & Upgrades", 40, Color.WHITE, 8)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := UIKit.button("Close", Color(0.4, 0.4, 0.5), 24)
	close.pressed.connect(hide)
	header.add_child(close)
	outer.add_child(header)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	outer.add_child(cols)

	_slot_box = VBoxContainer.new()
	_slot_box.add_theme_constant_override("separation", 10)
	_slot_box.custom_minimum_size = Vector2(250, 0)
	cols.add_child(_slot_box)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560, 620)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)

	_details = VBoxContainer.new()
	_details.add_theme_constant_override("separation", 12)
	_details.custom_minimum_size = Vector2(380, 0)
	cols.add_child(_details)

	Game.roster_changed.connect(_refresh)
	Game.team_changed.connect(_refresh)
	Game.gold_changed.connect(func(_g): _refresh())


func open(slot: int) -> void:
	_slot = slot
	_selected = Game.team[slot]
	show()
	_refresh()


func _refresh() -> void:
	if not visible:
		return
	_build_slots()
	_build_list()
	_build_details()


func _clear(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()


func _build_slots() -> void:
	_clear(_slot_box)
	_slot_box.add_child(UIKit.label("Slots", 24, Color(1, 1, 1, 0.7), 4))
	var entries := Game.team_entries()
	for slot in Game.TEAM_SIZE:
		var entry = entries[slot]
		var text := "%s\n(empty)" % Game.SLOT_NAMES[slot]
		var color := Color(0.35, 0.35, 0.45)
		if entry != null:
			var data := Game.get_data(entry["id"])
			text = "%s\n%s  Lv%d" % [Game.SLOT_NAMES[slot], data.display_name, int(entry["level"])]
			color = Rarity.color_of(data.rarity)
		var b := UIKit.button(text, color, 20)
		b.custom_minimum_size = Vector2(250, 76)
		if slot == _slot:
			var sel := b.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
			sel.border_color = Color.WHITE
			sel.set_border_width_all(4)
			b.add_theme_stylebox_override("normal", sel)
		b.pressed.connect(func():
			_slot = slot
			_selected = Game.team[slot]
			_refresh())
		_slot_box.add_child(b)
	var remove := UIKit.button("Empty this slot", Color(0.6, 0.25, 0.3), 20)
	remove.disabled = Game.team[_slot] == -1
	remove.pressed.connect(func(): Game.clear_slot(_slot))
	_slot_box.add_child(remove)


func _sorted_roster() -> Array:
	var idx: Array = range(Game.roster.size())
	idx.sort_custom(func(a, b):
		var ea: Dictionary = Game.roster[a]
		var eb: Dictionary = Game.roster[b]
		var ra: int = Game.get_data(ea["id"]).rarity
		var rb: int = Game.get_data(eb["id"]).rarity
		if ra != rb:
			return ra > rb
		return Game.power_of(ea) > Game.power_of(eb))
	return idx


func _build_list() -> void:
	_clear(_list)
	_list.add_child(UIKit.label("Your fighters (%d)" % Game.roster.size(), 24, Color(1, 1, 1, 0.7), 4))
	for i in _sorted_roster():
		var entry: Dictionary = Game.roster[i]
		var data := Game.get_data(entry["id"])
		var in_team := Game.team.has(i)
		var text := "%s   %s  Lv%d    Power %s%s" % [
			Rarity.name_of(data.rarity), data.display_name, int(entry["level"]),
			UIKit.fmt(Game.power_of(entry)), "    [in team]" if in_team else ""]
		var b := UIKit.button(text, Rarity.color_of(data.rarity).darkened(0.1 if i == _selected else 0.45), 20)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			_selected = i
			_refresh())
		_list.add_child(b)


func _build_details() -> void:
	_clear(_details)
	if _selected < 0 or _selected >= Game.roster.size():
		_details.add_child(UIKit.label("Pick a fighter\nfrom the list.", 26, Color(1, 1, 1, 0.6), 4))
		return
	var entry: Dictionary = Game.roster[_selected]
	var data := Game.get_data(entry["id"])
	var level := int(entry["level"])
	var s := Game.stats_for(data, level)
	var next := Game.stats_for(data, level + 1)
	var color := Rarity.color_of(data.rarity)

	_details.add_child(UIKit.label(Rarity.name_of(data.rarity).to_upper(), 22, color, 4))
	_details.add_child(UIKit.label(data.display_name, 40, Color.WHITE, 8))
	_details.add_child(UIKit.label(data.title, 22, Color(1, 1, 1, 0.65), 4))
	_details.add_child(UIKit.label("Level %d    %s" % [level, "Melee" if data.role == 0 else "Ranged"], 24))
	_details.add_child(UIKit.label("HP   %d  ->  %d" % [int(s["hp"]), int(next["hp"])], 24))
	_details.add_child(UIKit.label("ATK  %d  ->  %d" % [int(s["atk"]), int(next["atk"])], 24))
	_details.add_child(UIKit.label("Attacks every %.1fs" % data.attack_interval, 22, Color(1, 1, 1, 0.75), 4))
	_details.add_child(UIKit.label("Ability: %s\n(every %d attacks, x%.1f damage)" % [data.ability_name, data.ability_every, data.ability_mult], 22, data.accent_color.lightened(0.3), 4))

	var cost := Game.level_up_cost(entry)
	var lvl := UIKit.button("Level up  (%s gold)" % UIKit.fmt(cost), Color(0.95, 0.65, 0.2), 24)
	lvl.disabled = Game.gold < cost
	lvl.pressed.connect(func(): Game.level_up(_selected))
	_details.add_child(lvl)

	var in_slot: bool = Game.team[_slot] == _selected
	var put := UIKit.button("In %s" % Game.SLOT_NAMES[_slot] if in_slot else "Put in %s" % Game.SLOT_NAMES[_slot], UIKit.ACCENT, 24)
	put.disabled = in_slot
	put.pressed.connect(func(): Game.set_slot(_slot, _selected))
	_details.add_child(put)
