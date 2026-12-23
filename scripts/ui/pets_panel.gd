class_name PetsPanel
extends Modal
## Pets: the ones you own, eggs to hatch, and trinkets for pets to wear.

const TABS := ["Pets", "Eggs", "Trinkets"]
const SORTS := ["Rarest first", "Highest level", "Most copies"]
const SHOWN := ["All", "Shiny only", "No shiny"]
const TILE_SIZE := Vector2(140, 128)

var _tab := "Pets"
var _picked := ""        # pet key
var _sort := 0
var _shown := 0
var _extras_armed := false
var _message := ""
var _tab_row: HBoxContainer
var _tools: HBoxContainer
var _grid: GridContainer
var _side: VBoxContainer


func _build() -> void:
	title = "Pets"
	_title_label.text = title
	_tab_row = _row(body)
	_tools = _row(body)
	var cols := _row(body)
	cols.add_theme_constant_override("separation", 20)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(900, 580)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)
	_side = VBoxContainer.new()
	_side.custom_minimum_size = Vector2(430, 0)
	_side.add_theme_constant_override("separation", 10)
	cols.add_child(_side)
	Modes.changed.connect(refresh)
	Game.currency_changed.connect(refresh)


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


func open_panel() -> void:
	_message = ""
	_extras_armed = false
	_picked = Modes.active_pet
	super()


func refresh() -> void:
	if not visible:
		return
	for part in [_tab_row, _tools, _grid, _side]:
		clear(part)
	for t in TABS:
		var text: String = t if t != "Eggs" else "Eggs (%d)" % Modes.eggs
		_button(_tab_row, text, UIKit.GOLD if t == _tab else Color(0.35, 0.33, 0.5), func():
			_tab = t
			_message = "").add_theme_font_size_override("font_size", 22)
	_grid.columns = 4 if _tab == "Trinkets" else 6
	match _tab:
		"Pets": _build_pets()
		"Eggs": _build_eggs()
		"Trinkets": _build_trinkets()


## A button that does something and then redraws.
func _button(parent: Control, text: String, color: Color, action: Callable) -> Button:
	var b := UIKit.button(text, color, 18)
	b.pressed.connect(func():
		action.call()
		refresh())
	parent.add_child(b)
	return b


func _note(text: String, color := Color(1, 1, 1, 0.75), font_size := 18) -> void:
	var l := UIKit.label(text, font_size, color, 3)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_side.add_child(l)


# --- Pets ----------------------------------------------------------------------------

func _build_pets() -> void:
	var blue := Color(0.25, 0.5, 0.8)
	_button(_tools, "Sort: %s" % SORTS[_sort], blue, func(): _sort = (_sort + 1) % SORTS.size())
	_button(_tools, "Show: %s" % SHOWN[_shown], UIKit.ACCENT, func(): _shown = (_shown + 1) % SHOWN.size())
	var worth := Modes.extras_worth()
	var extras := _button(_tools, "Sure? +%d gems" % worth if _extras_armed else "Sell extras", Color(0.75, 0.3, 0.3) if _extras_armed else Color(0.5, 0.4, 0.2), _sell_extras)
	extras.disabled = worth == 0
	extras.tooltip_text = "Sells copies you can't fuse any more, because their pet reaches max level without them."

	var keys := Modes.pets.keys().filter(func(k): return _shown == 0 or Modes.is_shiny(k) == (_shown == 1))
	keys.sort_custom(func(a, b): return _order(a) > _order(b))
	if keys.is_empty():
		_note("No pets here yet. Hatch an egg.")
		return
	if not keys.has(_picked):
		_picked = keys[0]
	for key in keys:
		var tile := _pet_tile(key, "Lv%d" % Modes.pet_level(key), key == _picked)
		tile.pressed.connect(func():
			_picked = key
			refresh())
		_grid.add_child(tile)
	_build_pet_side(_picked)


func _pet_tile(key: String, corner: String, selected: bool) -> GearTile:
	var pet := Modes.pet_of(key)
	var color := PetFollower.shiny_color(pet.body_color) if Modes.is_shiny(key) else pet.body_color
	return GearTile.simple("pet", color, Modes.pet_name(key), pet.rarity, corner, TILE_SIZE, selected)


func _order(key: String) -> Array:
	var rarity := Modes.pet_of(key).rarity
	match _sort:
		1: return [Modes.pet_level(key), rarity, key]
		2: return [Modes.spares_of(key), rarity, key]
	return [rarity, Modes.is_shiny(key), key]


func _sell_extras() -> void:
	if _extras_armed and Modes.extras_worth(true) > 0:
		Sfx.play("coin")
	_extras_armed = not _extras_armed


func _build_pet_side(key: String) -> void:
	var pet := Modes.pet_of(key)
	var level := Modes.pet_level(key)
	_note(Modes.pet_name(key), Rarity.color_of(pet.rarity).lightened(0.3), 28)
	_note("%s    Level %d / %d    Spare copies: %d" % [Rarity.name_of(pet.rarity), level, Modes.PET_MAX_LEVEL, Modes.spares_of(key)], Color.WHITE)
	_note(pet.lore, Color(1, 1, 1, 0.6))
	_note("Passive, for the whole team:\n%s" % bonus_text(pet, level), Color(0.6, 1.0, 0.7), 20)
	if level < Modes.PET_MAX_LEVEL:
		_note("Next level: %s" % bonus_text(pet, level + 1), Color(1, 1, 1, 0.55), 17)
	var active := Modes.active_pet == key
	_button(_side, "Send home" if active else "Bring along", Color(0.55, 0.3, 0.5) if active else Color(0.3, 0.7, 0.4), func(): Modes.set_active_pet("" if active else key))
	var fuse := _button(_side, "Max level" if level >= Modes.PET_MAX_LEVEL else "Fuse a copy  (level %d)" % (level + 1), Color(0.95, 0.6, 0.2), func():
		if Modes.fuse(key):
			Sfx.play("level_up"))
	fuse.disabled = not Modes.can_fuse(key)
	var sell := _button(_side, "Sell a copy  (+%d gems)" % Modes.spare_gems(key), Color(0.55, 0.3, 0.3), func():
		if Modes.sell_spare(key) > 0:
			Sfx.play("coin"))
	sell.disabled = Modes.spares_of(key) <= 0
	var worn := Modes.trinket_of(key)
	_button(_side, "Trinket: %s" % (worn.display_name if worn else "none"), Color(0.3, 0.55, 0.75), func(): _tab = "Trinkets")


static func bonus_text(pet: PetData, level: int) -> String:
	var names := {"atk": "ATK", "hp": "HP", "speed": "Speed", "crit": "Crit"}
	var b := Modes.bonus_of(pet, level)
	var parts: Array[String] = []
	for k in names:
		if b[k] > 0.0:
			parts.append("%s +%s%%" % [names[k], String.num(b[k] * 100.0, 1)])
	return "   ".join(parts)


# --- Eggs ----------------------------------------------------------------------------

func _build_eggs() -> void:
	for count in [1, 10]:
		var b := _button(_tools, "Hatch %d" % count, Color(0.95, 0.55, 0.2), _hatch.bind(count))
		b.disabled = Modes.eggs < count
	var buy := _button(_tools, "Buy an egg (%d gems)" % Modes.EGG_GEM_COST, Color(0.3, 0.55, 0.75), func(): Modes.buy_egg())
	buy.disabled = not Game.can_afford(1, Modes.EGG_GEM_COST)
	var pets := Content.pets.values()
	pets.sort_custom(func(a, b): return a.rarity < b.rarity)
	for pet in pets:
		var known: bool = Modes.pets.has(pet.id) or Modes.pets.has(pet.id + Modes.SHINY_MARK)
		var tile := _pet_tile(pet.id, "%s%%" % str(_egg_chance(pet)), false) if known else GearTile.simple("pet", Color(0.05, 0.04, 0.08), "???", pet.rarity, "%s%%" % str(_egg_chance(pet)), TILE_SIZE, false)
		_grid.add_child(tile)
	_note("You have %d egg%s" % [Modes.eggs, "" if Modes.eggs == 1 else "s"], UIKit.GOLD, 28)
	if _message != "":
		_note(_message, Color(0.75, 0.9, 1.0), 20)
	_note("Every hatch has a %s%% chance to be shiny: other colours, same strength." % str(Modes.SHINY_CHANCE * 100.0))
	_note("Where eggs come from: a %s%% chance from every normal wave, the daily boss's last goal, and every 10th tower floor." % str(Bag.EGG_CHANCE * 100.0))


## Chance in percent to hatch this pet.
func _egg_chance(pet: PetData) -> float:
	var same := Content.pets.values().filter(func(p): return p.rarity == pet.rarity).size()
	return snappedf(Rarity.WEIGHTS[pet.rarity] / same, 0.01)


func _hatch(count: int) -> void:
	var names: Array[String] = []
	var best := 0
	for i in count:
		var r := Modes.hatch()
		if r.is_empty():
			break
		best = maxi(best, Modes.pet_of(r["key"]).rarity)
		names.append(Modes.pet_name(r["key"]) + (" (NEW!)" if r["new"] else ""))
	_message = "Hatched: %s" % ", ".join(names)
	Sfx.play("reveal_big" if best >= Rarity.LEGENDARY else "reveal")


# --- Trinkets ------------------------------------------------------------------------

func _build_trinkets() -> void:
	for count in [1, 10]:
		var b := _button(_tools, "Open %d  (%d gems)" % [count, count * Modes.CAPSULE_GEMS], Color(0.3, 0.55, 0.75), _open_capsules.bind(count))
		b.disabled = not Game.can_afford(1, count * Modes.CAPSULE_GEMS)
	var wearer := Modes.pet_of(_picked) if Modes.pets.has(_picked) else null
	var list := Content.trinkets.values()
	list.sort_custom(func(a, b): return a.rarity < b.rarity)
	for t in list:
		var worn: bool = wearer != null and Modes.trinket_of(_picked) == t
		var tile := GearTile.simple("trinket", t.color, "%s\n+%s%% ATK and HP" % [t.display_name, str(t.power)], t.rarity, "x%d" % Modes.trinket_count(t.id), Vector2(212, 150), worn)
		tile.disabled = wearer == null or (not worn and Modes.free_trinkets(t.id) <= 0)
		tile.pressed.connect(func(): Modes.wear_trinket(_picked, "" if worn else t.id))
		_grid.add_child(tile)
	_note("Trinkets" if wearer == null else "Trinket for %s" % Modes.pet_name(_picked), UIKit.GOLD, 26)
	_note("Pick a pet in the Pets tab first." if wearer == null else "Click one you own to put it on, and click it again to take it off. It works while the pet is with your team.")
	if _message != "":
		_note(_message, Color(0.75, 0.9, 1.0), 20)
	var odds: Array[String] = []
	for r in Modes.TRINKET_WEIGHTS.size():
		odds.append("%s %d%%" % [Rarity.name_of(r), int(Modes.TRINKET_WEIGHTS[r])])
	_note("Chances: %s" % "   ".join(odds), Color(1, 1, 1, 0.6), 17)


func _open_capsules(count: int) -> void:
	var got := Modes.open_capsules(count)
	if got.is_empty():
		return
	_message = "You got: %s" % ", ".join(got.map(func(t): return t.display_name))
	Sfx.play("reveal")
