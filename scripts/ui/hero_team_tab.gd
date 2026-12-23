class_name HeroTeamTab
extends HBoxContainer
## Team tab of the Heroes menu: saved teams 1 to 4, four big slots to drag heroes
## into, the whole collection below, and the selected hero on the right.

const SLOT_SIZE := Vector2(226, 210)
const CARD_SIZE := Vector2(126, 142)
const COLUMNS := 7
const ROLE_NAMES := ["Melee", "Ranged", "Healer"]
const SORT_NAMES := ["Rarest first", "Strongest first", "Highest level"]

var panel: HeroesPanel
var _team_row: HBoxContainer
var _slot_row: HBoxContainer
var _traits: Label
var _tools: HBoxContainer
var _grid: GridContainer
var _cards: TileList
var _details: HeroDetails
var _role := -1          # -1: all roles
var _sort := 0
var _spares_armed := false


func _ready() -> void:
	add_theme_constant_override("separation", 20)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	add_child(left)
	_team_row = _row(left)
	_slot_row = _row(left)
	_traits = UIKit.label("", 18, Color(1, 1, 1, 0.75), 4)
	left.add_child(_traits)
	_tools = _row(left)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(COLUMNS * (CARD_SIZE.x + 8) + 10, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)
	_cards = TileList.new(_grid)

	_details = HeroDetails.new()
	_details.panel = panel
	_details.custom_minimum_size = Vector2(430, 0)
	add_child(_details)


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


func refresh() -> void:
	_build_team_row()
	_build_slots()
	_build_traits()
	_build_tools()
	_build_collection()
	_details.refresh()


func _build_team_row() -> void:
	panel.clear(_team_row)
	_team_row.add_child(UIKit.label("Team", 24, Color(1, 1, 1, 0.8), 4))
	for i in Game.SAVED_TEAMS:
		var active := i == Game.team_index
		var b := UIKit.button(str(i + 1), UIKit.GOLD if active else Color(0.35, 0.33, 0.5), 24)
		b.tooltip_text = "Team %d. Each team remembers its heroes and the gear they wear." % (i + 1)
		b.pressed.connect(func():
			panel.selected = -1
			Game.switch_team(i))
		_team_row.add_child(b)
	var power := UIKit.label("Team power  %s" % UIKit.fmt(Game.team_power()), 26, UIKit.GOLD, 6)
	power.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	power.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_team_row.add_child(power)


func _build_slots() -> void:
	panel.clear(_slot_row)
	var entries := Game.team_entries()
	for slot in Game.TEAM_SIZE:
		var e = entries[slot]
		var card := HeroCard.create(e, SLOT_SIZE, slot, e != null and e["uid"] == panel.selected)
		card.card_dropped.connect(func(from): Game.set_slot(slot, from["uid"]))
		if e != null:
			card.pressed.connect(panel.select.bind(e["uid"]))
		_slot_row.add_child(card)


func _build_traits() -> void:
	var parts: Array[String] = []
	for a in Game.active_traits():
		var t: TraitData = a["trait"]
		var tier: int = a["tier"]
		var next := "/%d" % t.thresholds[tier + 1] if tier + 1 < t.thresholds.size() else ""
		parts.append("%s %d%s%s" % [t.display_name, a["count"], next, " (on)" if tier >= 0 else ""])
	_traits.text = "Traits:  " + ("   ".join(parts) if not parts.is_empty() else "none yet (field heroes who share a tag)")


func _build_tools() -> void:
	panel.clear(_tools)
	var blue := Color(0.25, 0.5, 0.8)
	_tool("Role: %s" % ("All" if _role == -1 else ROLE_NAMES[_role]), blue, func():
		_role = _role + 1 if _role < ROLE_NAMES.size() - 1 else -1)
	_tool("Sort: %s" % SORT_NAMES[_sort], blue, func(): _sort = (_sort + 1) % SORT_NAMES.size())
	_tool("Use best 4", Color(0.3, 0.7, 0.4), func(): Game.equip_best_team())
	var spares := Game.spare_copies()
	var text := "Sell spare copies (%d)" % spares.size()
	if _spares_armed:
		var gold := 0
		for e in spares:
			gold += Game.sell_value(e)
		text = "Sure? +%s gold" % UIKit.fmt(gold)
	var sell := _tool(text, Color(0.75, 0.3, 0.3) if _spares_armed else Color(0.5, 0.4, 0.2), _sell_spares)
	sell.disabled = spares.is_empty()
	sell.tooltip_text = "Sells extra copies of Rare and Epic heroes that are level 1, without stars or a sigil,\nnot favorited and not on any saved team. Always keeps one of each."


func _tool(text: String, color: Color, action: Callable) -> Button:
	var b := UIKit.button(text, color, 17)
	b.pressed.connect(func():
		action.call()
		refresh())
	_tools.add_child(b)
	return b


## Asks once before selling.
func _sell_spares() -> void:
	_spares_armed = not _spares_armed
	if not _spares_armed and Game.sell_spares() > 0:
		Sfx.play("coin")


func _build_collection() -> void:
	var list := Game.roster.filter(func(e): return _role == -1 or Game.get_data(e["id"]).role == _role)
	var order := {}   # worked out once per hero, not once per comparison
	for e in list:
		order[e["uid"]] = _sort_values(e)
	list.sort_custom(func(a, b): return order[a["uid"]] > order[b["uid"]])
	_cards.fill(list, func(e): return e["uid"], func(e): return HeroCard.look_of(e, e["uid"] == panel.selected), _collection_card)


func _collection_card(e: Dictionary) -> HeroCard:
	var card := HeroCard.create(e, CARD_SIZE, -1, e["uid"] == panel.selected)
	card.pressed.connect(panel.select.bind(e["uid"]))
	card.card_dropped.connect(func(from): Game.clear_slot(from["slot"]))
	return card


## Arrays compare item by item, so the first value matters most.
func _sort_values(e: Dictionary) -> Array:
	var power := Game.power_of(e)
	match _sort:
		1: return [power, int(e["uid"])]
		2: return [int(e["level"]), power, int(e["uid"])]
	return [Game.get_data(e["id"]).rarity, power, int(e["uid"])]
