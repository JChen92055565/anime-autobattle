class_name BagPanel
extends Modal
## The bag: everything countable you own, what it does and where to find it, and
## the kitchen. Gear has its own tab in the Heroes menu.

const TABS := ["All", "Eggs", "Consumables", "Materials", "Kitchen"]
const TILE_SIZE := Vector2(140, 128)
const INGREDIENT_SOURCE := "Normal waves now and then, and every boss."

var hud
var _tab := "All"
var _picked := ""        # id of the selected item
var _dish: FoodData      # selected dish in the kitchen
var _tab_row: HBoxContainer
var _grid: GridContainer
var _side: VBoxContainer
var _food_label: Label
var _queued := false


func _build() -> void:
	title = "Bag"
	_title_label.text = title
	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 8)
	body.add_child(_tab_row)
	_food_label = UIKit.label("", 20, Color(0.6, 1.0, 0.7), 3)
	body.add_child(_food_label)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 20)
	body.add_child(cols)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(900, 620)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(scroll)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)
	_side = VBoxContainer.new()
	_side.custom_minimum_size = Vector2(430, 0)
	_side.add_theme_constant_override("separation", 12)
	cols.add_child(_side)
	for s in [Bag.changed, Sigils.changed, Modes.changed, Game.currency_changed]:
		s.connect(_queue_refresh)


## Several changes often come at once, so redraw once per frame.
func _queue_refresh() -> void:
	if not _queued and visible:
		_queued = true
		_run_queued.call_deferred()


func _run_queued() -> void:
	_queued = false
	refresh()


func _process(_delta: float) -> void:
	if not visible:
		return
	var f: FoodData = Content.foods.get(Bag.active_food, null)
	_food_label.text = "No food active" if f == null else "%s: %s for %d more min" % [f.display_name, food_text(f), ceili(Bag.food_left / 60.0)]


func open_tab(tab: String) -> void:
	_tab = tab
	open_panel()


func refresh() -> void:
	if not visible:
		return
	for part in [_tab_row, _grid, _side]:
		clear(part)
	for t in TABS:
		var b := UIKit.button(t, UIKit.GOLD if t == _tab else Color(0.35, 0.33, 0.5), 20)
		b.pressed.connect(func():
			_tab = t
			refresh())
		_tab_row.add_child(b)
	var gear := UIKit.button("Gear", Color(0.8, 0.45, 0.25), 20)
	gear.pressed.connect(func():
		close_panel()
		hud.heroes_panel.open_gear())
	_tab_row.add_child(gear)
	if _tab == "Kitchen":
		_build_kitchen()
	else:
		_build_items()


# --- Items ---------------------------------------------------------------------------

## Everything the bag can show. "open" is what the button does ("" for none).
func _items() -> Array:
	var list: Array = [
		{"id": "sigil_token", "name": "Sigil Token", "kind": "token", "tint": Color(0.75, 0.55, 1.0), "rarity": Rarity.EPIC, "count": Sigils.tokens, "tab": "Consumables",
			"text": "Rolls a sigil for a hero.", "from": "A small chance from every enemy in normal waves, and %d from every boss." % Bag.SIGIL_TOKENS_PER_BOSS, "open": "Sigils"},
		{"id": "egg", "name": "Pet Egg", "kind": "pets", "tint": Color(1.0, 0.9, 0.75), "rarity": Rarity.LEGENDARY, "count": Modes.eggs, "tab": "Eggs",
			"text": "Hatches a pet.", "from": "Normal waves (%s%% each), the daily boss's last goal and every 10th tower floor." % str(Bag.EGG_CHANCE * 100.0), "open": "Pets"},
		{"id": "ore", "name": "Ore", "kind": "ore", "tint": Color(0.7, 0.75, 0.9), "rarity": Rarity.RARE, "count": Bag.ore, "tab": "Materials",
			"text": "Reforges gear.", "from": "Every normal wave, and salvaged gear.", "open": "Gear"},
		{"id": "core", "name": "Forge Core", "kind": "core", "tint": Color(1.0, 0.55, 0.25), "rarity": Rarity.LEGENDARY, "count": Game.forge_cores, "tab": "Materials",
			"text": "Upgrades Legendary and better gear.", "from": "Boss Rush.", "open": "Gear"},
		{"id": "mythic_token", "name": "Mythic Token", "kind": "token", "tint": Color(1.0, 0.35, 0.4), "rarity": Rarity.MYTHIC, "count": Game.mythic_tokens, "tab": "Consumables",
			"text": "%d of them craft any Mythic hero." % Game.TOKENS_PER_CRAFT, "from": "Extra copies of a Mythic you already have at max stars, and every 25th tower floor.", "open": "Crafting"},
		{"id": "secret_token", "name": "Secret Token", "kind": "token", "tint": Color(0.3, 1.0, 0.85), "rarity": Rarity.SECRET, "count": Game.secret_tokens, "tab": "Consumables",
			"text": "%d of them craft any Secret hero." % Game.SECRET_TOKENS_PER_CRAFT, "from": "Extra copies of a Secret you already have at max stars.", "open": "Crafting"},
	]
	for size in Bag.SCROLLS:
		var s: Dictionary = Bag.SCROLLS[size]
		list.append({"id": "scroll_" + size, "name": s["name"], "kind": "scroll", "tint": Rarity.color_of(s["rarity"]).lightened(0.3), "rarity": s["rarity"], "count": Bag.scroll_count(size), "tab": "Consumables",
			"text": "Fills %d%% of a hero's current level." % int(s["xp"] * 100), "from": "Bosses in normal waves." if size == "large" else "Normal waves.", "open": "Team"})
	for w in Content.worlds:
		list.append({"id": "frag_" + w.id, "name": "%s Fragment" % w.display_name, "kind": "ore", "tint": w.rune.lightened(0.3), "rarity": Rarity.RARE, "count": Game.fragments_of(w), "tab": "Materials",
			"text": "Crafts gear.", "from": "Waves in %s." % w.display_name, "open": "Gear"})
	return list


func _build_items() -> void:
	_grid.columns = 6
	var list := _items().filter(func(i): return i["count"] > 0 and (_tab == "All" or i["tab"] == _tab))
	list.sort_custom(func(a, b): return [a["rarity"], a["name"]] > [b["rarity"], b["name"]])
	if list.is_empty():
		_grid.columns = 1
		_grid.add_child(UIKit.label("Nothing here yet.", 24, Color(1, 1, 1, 0.6), 3))
		return
	var picked: Dictionary = list[0]
	for i in list:
		if i["id"] == _picked:
			picked = i
	for i in list:
		var tile := GearTile.simple(i["kind"], i["tint"], String(i["name"]).replace(" Fragment", ""), i["rarity"], "x%s" % UIKit.short(i["count"]), TILE_SIZE, i == picked)
		tile.pressed.connect(func():
			_picked = i["id"]
			refresh())
		_grid.add_child(tile)
	_note(picked["name"], Rarity.color_of(picked["rarity"]).lightened(0.2), 28)
	_note("You have %s" % UIKit.fmt(picked["count"]), Color.WHITE, 22)
	_note(picked["text"])
	_note("Found in: %s" % picked["from"], Color(1.0, 0.85, 0.5))
	var open := UIKit.button("Open %s" % picked["open"], Color(0.25, 0.5, 0.8), 22)
	open.pressed.connect(_open.bind(picked["open"]))
	_side.add_child(open)


func _open(where: String) -> void:
	close_panel()
	match where:
		"Pets": hud.pets_panel.open_panel()
		"Crafting": hud.craft_panel.open_panel()
		_: hud.heroes_panel.open_tab(where)


func _note(text: String, color := Color(1, 1, 1, 0.75), font_size := 20) -> void:
	var l := UIKit.label(text, font_size, color, 3)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_side.add_child(l)


# --- Kitchen -------------------------------------------------------------------------

static func food_text(f: FoodData) -> String:
	var text := GearTab.stat_text({"atk": f.atk / 100.0, "hp": f.hp / 100.0, "speed": f.speed / 100.0, "crit": f.crit / 100.0})
	return text + ("%sGold %+d%%" % ["   " if text != "" else "", int(f.gold)] if f.gold > 0.0 else "")


func _build_kitchen() -> void:
	_grid.columns = 3
	var dishes := Content.foods.values()
	dishes.sort_custom(func(a, b): return a.rarity < b.rarity)
	if _dish == null and not dishes.is_empty():
		_dish = dishes[0]
	for f in dishes:
		var tile := GearTile.simple("food", f.color, "%s\n%s" % [f.display_name, food_text(f)], f.rarity, "x%d" % Bag.food_count(f.id), Vector2(288, 170), f == _dish)
		tile.pressed.connect(func():
			_dish = f
			refresh())
		_grid.add_child(tile)
	if _dish:
		_build_dish()


func _build_dish() -> void:
	_note(_dish.display_name, Rarity.color_of(_dish.rarity).lightened(0.2), 28)
	_note(food_text(_dish), Color(0.6, 1.0, 0.7), 22)
	_note("Lasts 1 hour of play for the whole team. More of the same adds time, up to 5 hours. One dish at a time.", Color(1, 1, 1, 0.65), 18)
	for i in _dish.ingredients.size():
		var have := Bag.ingredient_count(_dish.ingredients[i])
		var enough: bool = have >= _dish.amounts[i]
		_note("%s   %d / %d" % [_dish.ingredients[i], have, _dish.amounts[i]], Color(0.6, 1.0, 0.7) if enough else Color(1.0, 0.6, 0.55), 22)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_side.add_child(row)
	var most := Bag.can_cook(_dish)
	for times in [1, maxi(most, 1)]:
		var b := UIKit.button("Cook 1" if row.get_child_count() == 0 else "Cook all (%d)" % most, Color(0.95, 0.6, 0.2), 22)
		b.disabled = most < 1
		b.pressed.connect(func():
			if Bag.cook(_dish, times):
				Sfx.play("coin"))
		row.add_child(b)
	var other: FoodData = Content.foods.get(Bag.active_food, null)
	var eat := UIKit.button("Eat", Color(0.3, 0.7, 0.4), 22)
	if other and other != _dish:
		eat.text = "Eat (replaces %s)" % other.display_name
	eat.disabled = Bag.food_count(_dish.id) < 1
	eat.pressed.connect(func():
		if Bag.eat(_dish.id):
			Sfx.play("level_up"))
	_side.add_child(eat)
	_note("Ingredients: %s No two dishes share one, so cook whatever you like." % INGREDIENT_SOURCE, Color(1, 1, 1, 0.6), 17)
