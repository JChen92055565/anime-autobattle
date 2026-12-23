class_name GearTab
extends VBoxContainer
## Gear tab of the Heroes menu: the bag, crafting from world fragments, and
## reforging (a placeholder for now).

const TILE_SIZE := Vector2(118, 112)
const PAGES := ["My gear", "Craft", "Reforge"]

var panel: HeroesPanel
var _page := 0
var _slot := -1          # bag filter, -1: everything
var _item := -1          # selected item uid
var _world: WorldData    # craft: chosen world
var _rarity := 0         # craft: chosen rarity
var _gear_id := ""       # craft: chosen piece
var _made := ""          # craft: last result

var _tabs: HBoxContainer
var _tools: HBoxContainer
var _grid: GridContainer
var _side: VBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_tabs = _row(self)
	_tools = _row(self)
	var cols := _row(self)
	cols.add_theme_constant_override("separation", 20)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(948, 600)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(scroll)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.columns = 7
	scroll.add_child(_grid)
	_side = VBoxContainer.new()
	_side.custom_minimum_size = Vector2(430, 0)
	_side.add_theme_constant_override("separation", 10)
	cols.add_child(_side)


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


func refresh() -> void:
	for part in [_tabs, _tools, _grid, _side]:
		panel.clear(part)
	for i in PAGES.size():
		_choice(_tabs, PAGES[i], i == _page, func(): _page = i)
	match _page:
		0: _build_bag()
		1: _build_craft()
		2: _build_reforge()


## A button that changes what is shown.
func _choice(parent: Control, text: String, chosen: bool, action: Callable) -> Button:
	var b := UIKit.button(text, UIKit.ACCENT if chosen else Color(0.32, 0.3, 0.45), 18)
	b.pressed.connect(func():
		action.call()
		refresh())
	parent.add_child(b)
	return b


func _note(text: String, color := Color(1, 1, 1, 0.75), font_size := 18) -> void:
	var l := UIKit.label(text, font_size, color, 3)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_side.add_child(l)


# --- My gear ------------------------------------------------------------------------

func _build_bag() -> void:
	_choice(_tools, "All", _slot == -1, func(): _slot = -1)
	for i in Game.GEAR_SLOTS.size():
		_choice(_tools, Game.GEAR_SLOTS[i], _slot == i, func(): _slot = i)
	var salvage := UIKit.button("Salvage unused Rare & Epic", Color(0.5, 0.4, 0.2), 18)
	salvage.tooltip_text = "Turns Rare and Epic gear into gold. Gear used by any saved team is safe."
	salvage.pressed.connect(func():
		if Game.salvage_below(Rarity.EPIC) > 0:
			Sfx.play("coin"))
	_tools.add_child(salvage)

	var items := Game.inventory.filter(func(it): return _slot == -1 or Content.gear[it["id"]].slot == _slot)
	items.sort_custom(func(a, b): return Game.item_power(a) > Game.item_power(b))
	for it in items:
		var tile := GearTile.create(it, TILE_SIZE, it["uid"] == _item)
		var holder := Game.equipped_by(it["uid"])
		if holder != -1:
			tile.add_wearer(Game.get_data(Game.entry(holder)["id"]))
		tile.pressed.connect(func():
			_item = it["uid"]
			refresh())
		_grid.add_child(tile)
	if items.is_empty():
		_grid.add_child(UIKit.label("No gear yet. Enemies drop it, and bosses always do.", 20, Color(1, 1, 1, 0.6), 2))
	_build_wearer_picker()
	_build_item_side()


## Who gets the gear: the four team heroes, plus whoever was selected.
func _build_wearer_picker() -> void:
	_note("Gear up:")
	var row := _row(_side)
	for uid in Game.team + ([] if Game.team.has(panel.selected) else [panel.selected]):
		if uid == -1:
			continue
		var card := HeroCard.create(Game.entry(uid), Vector2(80, 96), -1, uid == panel.selected)
		card.pressed.connect(panel.select.bind(uid))
		row.add_child(card)
	var e := Game.entry(panel.selected)
	if e.is_empty():
		return
	var worn := _row(_side)
	for slot in Game.GEAR_SLOTS.size():
		var item_uid := int(e["gear"][slot])
		var tile := GearTile.create(Game.item(item_uid), Vector2(112, 104), item_uid != -1 and item_uid == _item, slot)
		tile.pressed.connect(func():
			_slot = slot
			_item = item_uid
			refresh())
		worn.add_child(tile)


func _build_item_side() -> void:
	var it := Game.item(_item)
	if it.is_empty():
		_note("Pick a piece of gear to see it.")
		return
	var color := Rarity.color_of(it["rarity"]).lightened(0.2)
	_note(Game.item_name(it), color, 24)
	_note(stat_text(Game.item_stats(it)), Color.WHITE, 20)
	var teams := Game.teams_using_item(_item)
	if not teams.is_empty():
		_note("Also used by team %s" % ", ".join(teams.map(func(n): return str(n))), Color(0.6, 1.0, 0.7))

	var holder := Game.equipped_by(_item)
	if holder == panel.selected:
		var off := UIKit.button("Take off", Color(0.55, 0.3, 0.5), 20)
		off.pressed.connect(func(): Game.unequip(holder, Content.gear[it["id"]].slot))
		_side.add_child(off)
	elif panel.selected != -1:
		var on := UIKit.button("Equip on %s" % Game.get_data(Game.entry(panel.selected)["id"]).display_name, Color(0.25, 0.5, 0.8), 20)
		on.pressed.connect(func(): Game.equip(panel.selected, _item))
		_side.add_child(on)
	_side.add_child(_upgrade_button(it))
	_note("You have %d Forge Cores (from Boss Rush)." % Game.forge_cores)


func _upgrade_button(it: Dictionary) -> Button:
	var b := UIKit.button("", Color(0.9, 0.45, 0.2), 20)
	if int(it["rarity"]) < Game.UPGRADE_MIN_RARITY:
		b.text = "Upgrades need Legendary or better"
		b.disabled = true
	elif not Game.can_be_upgraded(it):
		b.text = "Fully upgraded"
		b.disabled = true
	else:
		b.text = "Upgrade to +%d  (%d cores)" % [Game.plus_of(it) + 1, Game.upgrade_cost(it)]
		b.disabled = Game.forge_cores < Game.upgrade_cost(it)
	b.pressed.connect(func():
		if Game.upgrade_gear(it["uid"]):
			Sfx.play("level_up"))
	return b


static func stat_text(s: Dictionary) -> String:
	var parts: Array[String] = []
	for stat in [["atk", "ATK"], ["hp", "HP"], ["speed", "Speed"], ["crit", "Crit"]]:
		var percent := int(round(float(s[stat[0]]) * 100.0))
		if percent != 0:
			parts.append("%s %+d%%" % [stat[1], percent])
	return "   ".join(parts)


# --- Craft --------------------------------------------------------------------------

func _build_craft() -> void:
	if _world == null:
		_world = Content.world_for_wave(Game.best_wave)
		_rarity = _world.craft_rarity
	for w in Content.worlds:
		var open: bool = Game.best_wave >= w.start_wave
		var b := _choice(_tools, "%s  %d" % [w.display_name, Game.fragments_of(w)] if open else "Reach wave %d" % w.start_wave, w == _world, func():
			_world = w
			_rarity = mini(_rarity, w.craft_rarity))
		b.disabled = not open
	for g in Content.gear.values():
		var tile := GearTile.preview(g, _rarity, TILE_SIZE, g.id == _gear_id)
		tile.pressed.connect(func():
			_gear_id = g.id
			refresh())
		_grid.add_child(tile)

	_note("%s Fragments: %d" % [_world.display_name, Game.fragments_of(_world)], UIKit.GOLD, 24)
	_note("Every wave you win in this world gives %d, and every boss %d. If a drop won't come, craft it. Later worlds can make better gear." % [Game.FRAGMENTS_PER_WAVE, Game.FRAGMENTS_PER_BOSS])
	var row := _row(_side)
	for r in _world.craft_rarity + 1:
		_choice(row, Rarity.name_of(r), r == _rarity, func(): _rarity = r).add_theme_font_size_override("font_size", 15)
	_build_craft_button()
	if _made != "":
		_note("Made: %s" % _made, Color(0.6, 1.0, 0.7), 20)


func _build_craft_button() -> void:
	if _gear_id == "":
		_note("Pick a piece to craft.")
		return
	var sample := {"id": _gear_id, "rarity": _rarity}
	_note(Game.item_name(sample), Rarity.color_of(_rarity).lightened(0.2), 24)
	_note(stat_text(Game.item_stats(sample)), Color.WHITE, 20)
	var cost: int = Game.CRAFT_COST[_rarity]
	var b := UIKit.button("Craft  (%d / %d fragments)" % [Game.fragments_of(_world), cost], Color(0.3, 0.7, 0.4), 22)
	b.disabled = not Game.can_craft(_world, _rarity)
	b.pressed.connect(func():
		var it := Game.craft_gear(_world, _gear_id, _rarity)
		if not it.is_empty():
			_made = Game.item_name(it)
			_item = it["uid"]
			Sfx.play("level_up"))
	_side.add_child(b)


# --- Reforge (placeholder) ----------------------------------------------------------

func _build_reforge() -> void:
	_grid.add_child(UIKit.label("Reforging is coming later.", 24, Color(1, 1, 1, 0.6), 4))
	_note("Reforge", UIKit.GOLD, 24)
	_note("The plan: every piece of gear gets a grade from C to S. A better grade means bigger stats. Ores, farmed from fights, roll the grade again, and you choose the old or the new roll.")
	var b := UIKit.button("Coming later", Color(0.4, 0.4, 0.5), 22)
	b.disabled = true
	_side.add_child(b)
