class_name GearTab
extends VBoxContainer
## Gear tab of the Heroes menu: your gear, salvaging, crafting from world
## fragments, and reforging with ore.

const TILE_SIZE := Vector2(118, 112)
const PAGES := ["My gear", "Craft", "Reforge"]
## One per grade in Game.GRADES.
const GRADE_COLORS := [Color(1.0, 0.45, 0.9), Color(1.0, 0.85, 0.35), Color(0.5, 1.0, 0.55), Color(0.5, 0.8, 1.0), Color(0.75, 0.75, 0.8)]

var panel: HeroesPanel
var _page := 0
var _slot := -1          # bag filter, -1: everything
var _item := -1          # selected item uid
var _world: WorldData    # craft: chosen world
var _rarity := 0         # craft: chosen rarity
var _gear_id := ""       # craft: chosen piece
var _status := ""        # status effect being explained
var _made := ""          # craft: last result
var _salvaging := false  # My gear: clicking picks pieces to salvage
var _picked: Array = []  # item uids to salvage
var _sure := false       # the salvage button was clicked once
var _auto_panel: AutoSalvagePanel

var _tabs: HBoxContainer
var _tools: HBoxContainer
var _grid: GridContainer
var _tiles: TileList
var _side: VBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_auto_panel = AutoSalvagePanel.new()
	panel.add_child.call_deferred(_auto_panel)
	_tabs = _row(self)
	_tools = _row(self)
	var cols := _row(self)
	cols.add_theme_constant_override("separation", 20)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(948, 640)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(scroll)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.columns = 7
	scroll.add_child(_grid)
	_tiles = TileList.new(_grid)
	_side = VBoxContainer.new()
	_side.custom_minimum_size = Vector2(430, 0)
	_side.add_theme_constant_override("separation", 10)
	var side_scroll := ScrollContainer.new()
	side_scroll.custom_minimum_size = Vector2(446, 640)
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_scroll.add_child(_side)
	cols.add_child(side_scroll)


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


func refresh() -> void:
	for part in [_tabs, _tools, _side]:
		panel.clear(part)
	for i in PAGES.size():
		_choice(_tabs, PAGES[i], i == _page, func():
			_page = i
			_stop_salvaging())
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
	var salvage := UIKit.button("Cancel salvaging" if _salvaging else "Salvage items", Color(0.8, 0.45, 0.2), 18)
	salvage.pressed.connect(func():
		var start := not _salvaging
		_stop_salvaging()
		_salvaging = start
		refresh())
	_tools.add_child(salvage)
	var boxes: int = Game.settings["auto_salvage"].size()
	var auto := UIKit.button("Auto salvage: %s" % ("on" if boxes > 0 else "off"), Color(0.3, 0.65, 0.4) if boxes > 0 else Color(0.4, 0.4, 0.5), 18)
	auto.pressed.connect(_auto_panel.open_panel)
	_tools.add_child(auto)

	_show_items(func(it): return it["uid"] == _item or _picked.has(it["uid"]), _click_item)
	if _salvaging:
		_build_salvage_side()
		return
	_build_wearer_picker()
	_build_item_side()


func _click_item(it: Dictionary) -> void:
	if not _salvaging:
		_item = it["uid"]
	elif _picked.has(it["uid"]):
		_picked.erase(it["uid"])
	elif Game.can_salvage(it):
		_picked.append(it["uid"])
	_sure = false
	refresh()


## Fills the left side with gear. chosen: which tiles are marked. on_click: gets the item.
func _show_items(chosen: Callable, on_click: Callable) -> void:
	var items := Game.inventory.filter(func(it): return _slot == -1 or Content.gear[it["id"]].slot == _slot)
	var power := {}   # worked out once per item, not once per comparison
	for it in items:
		power[it["uid"]] = Game.item_power(it)
	items.sort_custom(func(a, b): return power[a["uid"]] > power[b["uid"]])
	var wearers := Game.wearers()
	# Everything a tile shows. Add to it what you add to the tile.
	var look := func(it): return [it["id"], int(it["rarity"]), Game.plus_of(it), Game.roll_of(it), chosen.call(it),
		wearers.get(it["uid"], ""), _salvaging and not Game.can_salvage(it)]
	_tiles.fill(items, func(it): return it["uid"], look, func(it): return _item_tile(it, look.call(it), on_click))
	if items.is_empty():
		_grid.add_child(UIKit.label("No gear yet. Enemies drop it, and bosses always do.", 20, Color(1, 1, 1, 0.6), 2))


## look: see _show_items()
func _item_tile(it: Dictionary, look: Array, on_click: Callable) -> GearTile:
	var tile := GearTile.create(it, TILE_SIZE, look[4])
	if look[5] != "":
		tile.add_wearer(Game.get_data(look[5]))
	if look[6]:
		tile.modulate.a = 0.35
	tile.pressed.connect(on_click.bind(it))
	return tile


# --- Salvage ---

func _stop_salvaging() -> void:
	_salvaging = false
	_picked.clear()
	_sure = false


func _build_salvage_side() -> void:
	_picked = _picked.filter(func(uid): return not Game.item(uid).is_empty())
	var items := _picked.map(func(uid): return Game.item(uid))
	var worth := Game.salvage_worth(items)
	_note("Salvage", UIKit.GOLD, 26)
	_note("Click every piece you want to turn into gold, ore and gems. Gear that a hero wears or a saved team uses is safe.")
	_note("%d picked" % _picked.size(), Color.WHITE, 26)
	_note("+%s gold   +%d ore   +%d gems" % [UIKit.fmt(worth["gold"]), worth["ore"], worth["gems"]], Color(0.6, 1.0, 0.7), 20)
	_note("Pick all of a rarity (skips upgraded gear):")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_side.add_child(grid)
	for r in Rarity.NAMES.size():
		var uids := Game.inventory.filter(func(it): return int(it["rarity"]) == r and Game.plus_of(it) == 0 and Game.can_salvage(it)).map(func(it): return it["uid"])
		if uids.is_empty():
			continue
		_choice(grid, "%s (%d)" % [Rarity.name_of(r), uids.size()], uids.all(func(uid): return _picked.has(uid)), func():
			_sure = false
			for uid in uids:
				if not _picked.has(uid):
					_picked.append(uid)).custom_minimum_size = Vector2(200, 0)
	var go := UIKit.button("Sure? Salvage %d" % _picked.size() if _sure else "Salvage %d" % _picked.size(), Color(0.8, 0.25, 0.25) if _sure else Color(0.3, 0.7, 0.4), 22)
	go.disabled = _picked.is_empty()
	go.pressed.connect(func():
		if not _sure:
			_sure = true
			refresh()
			return
		var uids := _picked.duplicate()
		_stop_salvaging()
		Game.salvage(uids)
		Sfx.play("coin"))
	_side.add_child(go)
	_choice(_side, "Clear", false, func():
		_picked.clear()
		_sure = false)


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
	_note(grade_text(Game.roll_of(it)), GRADE_COLORS[Game.grade_index(Game.roll_of(it))])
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
	_effects(Content.gear[it["id"]], int(it["rarity"]))


## Passive and ability, and a button per status effect that explains it.
func _effects(g: GearData, rarity: int) -> void:
	var grey := Color(1, 1, 1, 0.45)
	if g.passive:
		if rarity >= GearData.PASSIVE_RARITY:
			_note("Passive: %s\n%s" % [g.passive.display_name, g.passive_text()], Color(1.0, 0.8, 0.45), 17)
		else:
			_note("Passive from %s up" % Rarity.name_of(GearData.PASSIVE_RARITY), grey, 17)
	if g.ability:
		if rarity >= GearData.ABILITY_RARITY:
			_note("Ability: %s\n%s. Ready every %ds." % [g.ability.display_name, g.ability.describe(), int(Battle.GEAR_ABILITY_WAIT)], Color(1.0, 0.55, 0.6), 17)
		else:
			_note("Ability from %s up" % Rarity.name_of(GearData.ABILITY_RARITY), grey, 17)
	var shown: Array[String] = []
	for part in [g.passive if rarity >= GearData.PASSIVE_RARITY else null, g.ability if rarity >= GearData.ABILITY_RARITY else null]:
		if part and part.status != "none" and not shown.has(part.status):
			shown.append(part.status)
	if shown.is_empty():
		return
	var row := _row(_side)
	for id in shown:
		var b := UIKit.button("What is %s?" % Status.NAMES[id], Status.COLORS[id].darkened(0.3), 15)
		b.pressed.connect(func():
			_status = "" if _status == id else id
			refresh())
		row.add_child(b)
	if shown.has(_status):
		_note(Status.explain(_status), Status.COLORS[_status].lightened(0.3), 17)


func _upgrade_button(it: Dictionary) -> Button:
	var b := UIKit.button("", Color(0.9, 0.45, 0.2), 20)
	if int(it["rarity"]) < Game.UPGRADE_MIN_RARITY:
		b.text = "Upgrades need Legendary or better"
		b.disabled = true
	elif not Game.can_be_upgraded(it):
		b.text = "Fully upgraded"
		b.disabled = true
	else:
		var price := "%d cores" % Game.upgrade_cost(it)
		if Game.upgrade_needs_copy(it):
			price = "1 copy, you have %d" % Game.spare_gear_copies(it).size()
		b.text = "Upgrade to +%d  (%s)" % [Game.plus_of(it) + 1, price]
		b.disabled = not Game.can_pay_upgrade(it)
		b.tooltip_text = "Up to +%d with Forge Cores. After that, each level uses up a spare copy\nof the same piece and rarity. Worn, upgraded and saved-team gear is never used." % Game.UPGRADE_CORES_MAX
	b.pressed.connect(func():
		if Game.upgrade_gear(it["uid"]):
			Sfx.play("level_up"))
	return b


## "Grade A (78%)"
static func grade_text(roll: float) -> String:
	return "Grade %s (%d%%)" % [Game.GRADES[Game.grade_index(roll)], int(roll * 100.0)]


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
	panel.clear(_grid)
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
	_effects(Content.gear[_gear_id], _rarity)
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


# --- Reforge ------------------------------------------------------------------------

func _build_reforge() -> void:
	_show_items(func(it): return it["uid"] == _item, _click_item)
	_note("Ore: %s" % UIKit.fmt(Bag.ore), UIKit.GOLD, 26)
	_note("Every piece of gear has a grade from %s (best) to %s. Reforging rolls the grade again, and you keep whichever you like. Ore comes from normal waves and salvaging." % [Game.GRADES[0], Game.GRADES[-1]])
	var it := Game.item(_item)
	if it.is_empty():
		_note("Pick a piece to reforge.")
		return
	_note(Game.item_name(it), Rarity.color_of(it["rarity"]).lightened(0.2), 24)
	if not it.has("offer"):
		_roll_note("", it, Game.roll_of(it))
		var cost: int = Game.REFORGE_ORE[int(it["rarity"])]
		var b := UIKit.button("Reforge  (%d ore)" % cost, Color(0.9, 0.5, 0.2), 22)
		b.disabled = not Game.can_reforge(it)
		b.pressed.connect(func():
			if Game.reforge(it["uid"]):
				Sfx.play("coin"))
		_side.add_child(b)
		return
	_roll_note("Old: ", it, Game.roll_of(it))
	_roll_note("New: ", it, float(it["offer"]))
	var row := _row(_side)
	for choice in [["Keep old", false, Color(0.4, 0.4, 0.5)], ["Use new", true, Color(0.3, 0.7, 0.4)]]:
		var b := UIKit.button(choice[0], choice[2], 22)
		b.pressed.connect(func(): Game.answer_reforge(it["uid"], choice[1]))
		row.add_child(b)


## The grade and stats this item has with a roll.
func _roll_note(before: String, it: Dictionary, roll: float) -> void:
	var sample := it.duplicate()
	sample["roll"] = roll
	_note("%s%s\n%s" % [before, grade_text(roll), stat_text(Game.item_stats(sample))], GRADE_COLORS[Game.grade_index(roll)], 20)
