class_name SummonMenu
extends Modal
## The summon screen: one tab per banner from res://data/banners/, with a big
## picture, pull buttons, luck levels and options. The Index is the last tab.

const COUNTS := [1, 10, 50]
const STAGE_SIZE := Vector2(1240, 470)
## Where the heroes stand on the banner: 0 is the left edge, 1 the right. The text sits left of them.
const CAST_CENTER := 0.6

var hud
var _banner: BannerData
var _luck := 0
var _show_odds := false
var _tabs: HBoxContainer
var _stage: PanelContainer
var _luck_row: HBoxContainer
var _pulls: HBoxContainer
var _options: HBoxContainer
var _selling: HBoxContainer


func _build() -> void:
	title = "Summon"
	_title_label.text = title
	_tabs = _row()
	_stage = PanelContainer.new()
	_stage.custom_minimum_size = STAGE_SIZE
	_stage.clip_contents = true
	body.add_child(_stage)
	_luck_row = _row()
	_pulls = _row()
	_options = _row()
	_selling = _row()
	Game.currency_changed.connect(refresh)
	Game.settings_changed.connect(refresh)


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	return row


func refresh() -> void:
	if not visible:
		return
	for part in [_tabs, _stage, _luck_row, _pulls, _options, _selling]:
		clear(part)
	var banners := Content.banners.filter(func(b): return not b.is_over())
	if not banners.has(_banner):
		_banner = banners[0]
	if _banner.ten_only:
		_luck = 0
	for b in banners:
		_tab(b.display_name, b.accent if b == _banner else Color(0.3, 0.28, 0.42), func():
			_banner = b
			refresh())
	_tab("Index  (reward!)" if Game.index_reward_ready() else "Index", Color(0.3, 0.55, 0.8), func():
		close_panel()
		hud.index_panel.open_panel())
	_build_stage()
	_build_luck()
	_build_pulls()
	_build_options()
	_build_selling()


func _tab(text: String, color: Color, action: Callable) -> void:
	var b := UIKit.button(text, color, 20)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(action)
	_tabs.add_child(b)


# --- The big picture -------------------------------------------------------------------

func _build_stage() -> void:
	var look := UIKit.style(_banner.accent.darkened(0.78), _banner.accent, 14, 3, 0)
	_stage.add_theme_stylebox_override("panel", look)
	var stage := Control.new()
	stage.clip_contents = true
	_stage.add_child(stage)
	stage.draw.connect(_draw_backdrop.bind(stage))
	var stars := _stars()
	for i in stars.size():
		_add_star(stage, stars[i], i, stars.size())

	var text := VBoxContainer.new()
	text.position = Vector2(26, 18)
	stage.add_child(text)
	text.add_child(UIKit.label(_banner.display_name, 46, _banner.accent.lightened(0.4), 10))
	if _banner.limited:
		text.add_child(UIKit.label("LIMITED%s" % _time_left(), 22, UIKit.GOLD, 5))
	var desc := UIKit.label(_banner.description, 19, Color(1, 1, 1, 0.85), 5)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(300, 0)
	text.add_child(desc)
	_build_pity(stage)
	if _show_odds:
		_build_odds(stage)


## The heroes on the picture: the featured ones, or the rarest in the pool.
func _stars() -> Array:
	var list: Array = _banner.featured.filter(func(f): return f != null)
	if list.is_empty():
		for r in [Rarity.SECRET, Rarity.MYTHIC]:
			list.append_array(Content.summonable_of_rarity(r))
	return list.slice(0, 3)


func _add_star(stage: Control, f: FighterData, i: int, total: int) -> void:
	var big := 380.0 if total == 1 else (330.0 if total == 2 else 290.0)
	var x := STAGE_SIZE.x * (CAST_CENTER + (i - (total - 1) / 2.0) * 0.24)
	var picture := TextureRect.new()
	picture.texture = Portraits.of(f)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = Vector2(big, big)
	picture.position = Vector2(x - big / 2.0, STAGE_SIZE.y - big - 44.0)
	stage.add_child(picture)
	var l := UIKit.label("%s\n%s" % [f.display_name, Rarity.name_of(f.rarity)], 22, Rarity.color_of(f.rarity).lightened(0.35), 7)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(300, 60)
	l.position = Vector2(x - 150.0, STAGE_SIZE.y - 76.0)
	stage.add_child(l)


## Light rays behind the heroes. Placeholder for real banner art.
func _draw_backdrop(stage: Control) -> void:
	var c := Vector2(stage.size.x * CAST_CENTER, stage.size.y * 0.62)
	for i in 14:
		var a := TAU * i / 14.0
		stage.draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - 0.1) * 900.0, c + Vector2.from_angle(a + 0.1) * 900.0]), Color(_banner.accent, 0.1))
	stage.draw_circle(c, 210.0, Color(_banner.accent, 0.22))


func _time_left() -> String:
	var hours := _banner.hours_left()
	if hours < 0:
		return ""
	return "   ends in %dd %dh" % [hours / 24, hours % 24]


func _build_pity(stage: Control) -> void:
	var points := Game.mythic_points_of(_banner)
	var box := VBoxContainer.new()
	stage.add_child(box)
	UIKit.place(box, 1, 0, -22, 18)
	var lines := ["Guaranteed Mythic   %s / %s" % [UIKit.fmt(points), UIKit.fmt(Game.MYTHIC_PITY_POINTS)]]
	var bar := UIKit.bar(Rarity.color_of(Rarity.MYTHIC), 14)
	bar.custom_minimum_size.x = 330
	bar.max_value = Game.MYTHIC_PITY_POINTS
	bar.value = points
	lines.append("Legendary or better within %d" % Game.pity_left(_banner))
	if _banner.guarantee_in_ten >= 0:
		lines.append("%s or better in every x10" % Rarity.name_of(_banner.guarantee_in_ten))
	for line in lines:
		var l := UIKit.label(line, 18, Color.WHITE, 5)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		box.add_child(l)
	box.add_child(bar)
	box.move_child(bar, 1)


## The chances for every luck level, over the picture.
func _build_odds(stage: Control) -> void:
	var p := UIKit.panel(Color(0.05, 0.03, 0.1, 0.94), Color(1, 1, 1, 0.3), 18)
	stage.add_child(p)
	UIKit.place(p, 0.5, 1, 0, -14)
	var grid := GridContainer.new()
	grid.columns = Rarity.NAMES.size() + 1
	grid.add_theme_constant_override("h_separation", 34)
	grid.add_theme_constant_override("v_separation", 6)
	p.add_child(grid)
	grid.add_child(UIKit.label("Chance per pull", 18, Color(1, 1, 1, 0.7), 3))
	for r in Rarity.NAMES.size():
		grid.add_child(UIKit.label(Rarity.name_of(r), 20, Rarity.color_of(r).lightened(0.2), 4))
	for luck in (1 if _banner.ten_only else Game.LUCK.size()):
		grid.add_child(UIKit.label("%s luck" % Game.LUCK[luck]["name"], 20, UIKit.GOLD if luck == _luck else Color.WHITE, 4))
		for chance in Game.summon_odds(_banner, luck):
			grid.add_child(UIKit.label("%s%%" % str(snappedf(chance, 0.1 if chance >= 1.0 else 0.01)), 20, Color.WHITE, 4))


# --- Buttons -----------------------------------------------------------------------------

func _build_luck() -> void:
	if _banner.ten_only:
		_luck_row.add_child(UIKit.label("This banner always has its best luck.", 18, Color(1, 1, 1, 0.7), 3))
	else:
		_luck_row.add_child(UIKit.label("Luck:", 20, Color(1, 1, 1, 0.8), 3))
		for i in Game.LUCK.size():
			var luck: Dictionary = Game.LUCK[i]
			var b := _option("%s%s" % [luck["name"], "  (x%d price)" % luck["cost"] if i > 0 else ""], i == _luck, func(): _luck = i, _luck_row)
			b.tooltip_text = "Pay %d times more per pull for better odds and %d times the Mythic pity.\nFewer clicks, not a discount." % [luck["cost"], luck["cost"]] if i > 0 else "The normal price and odds."
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_luck_row.add_child(spacer)
	_option("Hide odds" if _show_odds else "Show odds", _show_odds, func(): _show_odds = not _show_odds, _luck_row)


func _build_pulls() -> void:
	var currency := "gold" if _banner.currency == 0 else "gems"
	for count in COUNTS:
		if count == 1 and _banner.ten_only:
			continue
		var cost := Game.summon_cost(_banner, count, _luck)
		var b := UIKit.button("x%d\n%s %s" % [count, UIKit.fmt(cost), currency], _banner.accent, 24)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = not Game.can_afford(_banner.currency, cost)
		b.pressed.connect(func():
			if not Options.on("hide_summons"):
				close_panel()
			hud.do_summon(_banner, count, _luck))
		_pulls.add_child(b)
	var auto := UIKit.button("Auto\nx10 until you stop", Color(0.35, 0.55, 0.45), 24)
	auto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto.tooltip_text = "Keeps doing x10 summons until you press Stop, run out, or pull a Secret."
	auto.disabled = not Game.can_afford(_banner.currency, Game.summon_cost(_banner, 10, _luck))
	auto.pressed.connect(func():
		close_panel()
		hud.start_auto_summon(_banner, _luck))
	_pulls.add_child(auto)


func _build_options() -> void:
	for o in [["quick_summons", "Skip animation"], ["hide_summons", "Hide summons"]]:
		var on := Options.on(o[0])
		_option("%s: %s" % [o[1], "on" if on else "off"], on, func(): Game.set_setting(o[0], not on), _options)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_options.add_child(spacer)
	var craft := UIKit.button("Crafting  (%d Mythic / %d Secret tokens)" % [Game.mythic_tokens, Game.secret_tokens], Color(0.75, 0.3, 0.7), 18)
	craft.pressed.connect(func():
		close_panel()
		hud.craft_panel.open_panel())
	_options.add_child(craft)


func _build_selling() -> void:
	_selling.add_child(UIKit.label("Auto-sell duplicates:", 18, Color(1, 1, 1, 0.75), 2))
	for r in [Rarity.RARE, Rarity.EPIC, Rarity.LEGENDARY, Rarity.MYTHIC]:
		var on := Game.auto_sells(r)
		var b := UIKit.button(("✓ " if on else "") + Rarity.name_of(r), Rarity.color_of(r) if on else Color(0.3, 0.3, 0.38), 17)
		b.tooltip_text = "Pulls of this rarity are sold on the spot, unless it's a fighter you don't own yet."
		b.pressed.connect(func(): Game.toggle_auto_sell(r))
		_selling.add_child(b)


func _option(text: String, on: bool, action: Callable, parent: Control) -> Button:
	var b := UIKit.button(text, Color(0.3, 0.65, 0.4) if on else Color(0.35, 0.33, 0.5), 18)
	b.pressed.connect(func():
		action.call()
		refresh())
	parent.add_child(b)
	return b
