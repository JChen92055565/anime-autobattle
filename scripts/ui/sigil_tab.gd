class_name SigilTab
extends HBoxContainer
## Sigils tab of the Heroes menu: pick a hero on the left, roll on the right.
## "Show odds" swaps the hero list for every sigil and its chance.

const CARD_SIZE := Vector2(126, 142)
const FILTERS := ["All", "In team", "No sigil"]
## Seconds between two Auto rolls.
const AUTO_WAIT := 0.12

var panel: HeroesPanel
var _filter := 0
var _show_odds := false
var _auto := false
var _message := ""
var _tools: HBoxContainer
var _grid: GridContainer
var _cards: TileList
var _side: VBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 20)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	add_child(left)
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation", 8)
	left.add_child(_tools)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(948, 690)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)
	_cards = TileList.new(_grid)
	_side = VBoxContainer.new()
	_side.custom_minimum_size = Vector2(440, 0)
	_side.add_theme_constant_override("separation", 10)
	add_child(_side)
	Sigils.changed.connect(panel._queue_refresh)


func refresh() -> void:
	for part in [_tools, _side]:
		panel.clear(part)
	for i in FILTERS.size():
		var b := UIKit.button(FILTERS[i], UIKit.ACCENT if i == _filter and not _show_odds else Color(0.32, 0.3, 0.45), 18)
		b.pressed.connect(func():
			_filter = i
			_show_odds = false
			refresh())
		_tools.add_child(b)
	var odds := UIKit.button("Hide odds" if _show_odds else "Show odds", Color(0.25, 0.5, 0.8), 18)
	odds.pressed.connect(func():
		_show_odds = not _show_odds
		refresh())
	_tools.add_child(odds)
	if _show_odds:
		_build_odds()
	else:
		_build_heroes()
	_build_side()


func _build_heroes() -> void:
	_grid.columns = 7
	var list := Game.roster.filter(func(e):
		return _filter == 0 or (_filter == 1 and Game.team.has(e["uid"])) or (_filter == 2 and Sigils.of(e) == null))
	var order := {}   # worked out once per hero, not once per comparison
	for e in list:
		order[e["uid"]] = [Game.get_data(e["id"]).rarity, Game.power_of(e), int(e["uid"])]
	list.sort_custom(func(a, b): return order[a["uid"]] > order[b["uid"]])
	_cards.fill(list, func(e): return e["uid"], func(e): return HeroCard.look_of(e, e["uid"] == panel.selected), _hero_card)


func _hero_card(e: Dictionary) -> HeroCard:
	var card := HeroCard.create(e, CARD_SIZE, -1, e["uid"] == panel.selected)
	card.pressed.connect(func():
		_auto = false
		_message = ""
		panel.select(e["uid"]))
	return card


func _build_odds() -> void:
	panel.clear(_grid)
	_grid.columns = 4
	var list := Content.sigils.values()
	list.sort_custom(func(a, b): return [a.rarity, a.display_name] > [b.rarity, b.display_name])
	for s in list:
		var color := Rarity.color_of(s.rarity)
		var card := UIKit.panel(Color(0.1, 0.08, 0.17), Color(color, 0.6), 10)
		card.custom_minimum_size = Vector2(226, 170)
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(box)
		box.add_child(SigilIcon.create(s, 60))
		for line in [[s.display_name, 20, Color.WHITE], ["%s  %s%%" % [Rarity.name_of(s.rarity), str(snappedf(Sigils.chance_of(s), 0.0001))], 16, color.lightened(0.2)], [GearTab.stat_text(_fractions(s)), 15, Color(0.6, 1.0, 0.7)]]:
			var l := UIKit.label(line[0], line[1], line[2], 3)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(l)
		_grid.add_child(card)


static func _fractions(s: SigilData) -> Dictionary:
	return {"atk": s.atk / 100.0, "hp": s.hp / 100.0, "speed": s.speed / 100.0, "crit": s.crit / 100.0}


func _note(text: String, color := Color(1, 1, 1, 0.75), font_size := 18) -> void:
	var l := UIKit.label(text, font_size, color, 3)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_side.add_child(l)


func _build_side() -> void:
	_note("Sigil Tokens: %s" % UIKit.fmt(Sigils.tokens), UIKit.GOLD, 24)
	if not Sigils.offer.is_empty():
		_build_offer()
		return
	var e := Game.entry(panel.selected)
	if e.is_empty():
		_note("Pick a hero.")
		return
	_note(Game.get_data(e["id"]).display_name, Color.WHITE, 30)
	_describe(Sigils.of(e), "")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_side.add_child(row)
	var roll := UIKit.button("Roll a sigil  (1)" if Sigils.of(e) == null else "Roll again  (1)", Color(0.95, 0.65, 0.2), 22)
	roll.disabled = not Sigils.can_roll() or _auto
	roll.pressed.connect(func(): _roll_once(e["uid"]))
	row.add_child(roll)
	var auto := UIKit.button("Stop" if _auto else "Auto", Color(0.7, 0.3, 0.3) if _auto else UIKit.ACCENT, 22)
	auto.tooltip_text = "Keeps rolling until you find a sigil you don't skip, or run out of tokens."
	auto.disabled = not _auto and not Sigils.can_roll()
	auto.pressed.connect(_toggle_auto.bind(e["uid"]))
	row.add_child(auto)
	_note(_message, Color(0.75, 0.85, 1.0))
	_build_skips()
	_note("Secret guaranteed: %s / %s rolls" % [UIKit.fmt(Sigils.rolls), UIKit.fmt(Sigils.SECRET_PITY)], Rarity.color_of(Rarity.SECRET))
	_note("Enemies in normal waves drop tokens now and then, and every boss gives %d." % Bag.SIGIL_TOKENS_PER_BOSS, Color(1, 1, 1, 0.6), 16)


## Icon, name and bonuses of a sigil, or "no sigil yet".
func _describe(s: SigilData, heading: String) -> void:
	if heading != "":
		_note(heading, Color(1, 1, 1, 0.6))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_side.add_child(row)
	row.add_child(SigilIcon.create(s, 96))
	var box := VBoxContainer.new()
	row.add_child(box)
	if s == null:
		box.add_child(UIKit.label("No sigil yet", 22, Color(1, 1, 1, 0.6), 4))
		return
	box.add_child(UIKit.label(s.display_name, 24, s.color.lightened(0.3), 5))
	box.add_child(UIKit.label(Rarity.name_of(s.rarity), 18, Rarity.color_of(s.rarity).lightened(0.2), 3))
	box.add_child(UIKit.label(GearTab.stat_text(_fractions(s)).replace("   ", "\n"), 18, Color(0.6, 1.0, 0.7), 3))


func _build_offer() -> void:
	var e := Game.entry(Sigils.offer["uid"])
	if e.is_empty():  # the hero was sold in the meantime
		Sigils.answer.call_deferred(false)
		return
	_note("Change %s's sigil?" % Game.get_data(e["id"]).display_name, Color.WHITE, 26)
	_describe(Sigils.of(e), "Now")
	_describe(Content.sigils[Sigils.offer["id"]], "New")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_side.add_child(row)
	var keep := UIKit.button("Keep old", Color(0.4, 0.4, 0.5), 22)
	keep.pressed.connect(func(): Sigils.answer(false))
	row.add_child(keep)
	var use := UIKit.button("Use new", Color(0.3, 0.7, 0.4), 22)
	use.pressed.connect(func():
		Sigils.answer(true)
		Sfx.play("level_up"))
	row.add_child(use)


func _build_skips() -> void:
	_note("Skip these and keep the old sigil:", Color(1, 1, 1, 0.75))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_side.add_child(grid)
	for r in [Rarity.RARE, Rarity.EPIC, Rarity.LEGENDARY, Rarity.MYTHIC]:
		var on := Sigils.skip.has(r)
		var b := UIKit.button(("✓ " if on else "") + Rarity.name_of(r), Rarity.color_of(r) if on else Color(0.3, 0.3, 0.38), 18)
		b.custom_minimum_size = Vector2(190, 0)
		b.pressed.connect(func(): Sigils.toggle_skip(r))
		grid.add_child(b)


func _roll_once(uid: int) -> void:
	var r := Sigils.roll(uid)
	if r.is_empty():
		return
	var s: SigilData = r["sigil"]
	_message = "Rolled %s (%s)%s" % [s.display_name, Rarity.name_of(s.rarity), ", kept the old one" if r["kept"] else ""]
	Sfx.play("reveal_big" if s.rarity >= Rarity.LEGENDARY else "coin", -6.0)


func _toggle_auto(uid: int) -> void:
	_auto = not _auto
	refresh()
	while _auto and is_visible_in_tree() and Sigils.can_roll():
		_roll_once(uid)
		await get_tree().create_timer(AUTO_WAIT, true, false, true).timeout
	_auto = false
	refresh()
