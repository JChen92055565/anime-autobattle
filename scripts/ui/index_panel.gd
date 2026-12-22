class_name IndexPanel
extends Modal
## Collection book: every fighter grouped by rarity. Undiscovered ones show "???"
## and, for unlock-only fighters, a hint.

var _summary: Label
var _scroll_box: VBoxContainer


func _build() -> void:
	title = "Index"
	_title_label.text = title
	_summary = UIKit.label("", 24, UIKit.GOLD, 4)
	body.add_child(_summary)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1200, 640)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_scroll_box = VBoxContainer.new()
	_scroll_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_scroll_box)
	Game.roster_changed.connect(refresh)


func refresh() -> void:
	if not visible:
		return
	clear(_scroll_box)
	var total := Content.fighters.size()
	_summary.text = "Collected %d / %d" % [Game.unique_owned(), total]
	for r in range(Rarity.NAMES.size() - 1, -1, -1):
		var list: Array = Content.fighters.values().filter(func(f): return f.rarity == r)
		if list.is_empty():
			continue
		list.sort_custom(func(a, b): return a.display_name < b.display_name)
		_scroll_box.add_child(UIKit.label(Rarity.name_of(r).to_upper(), 26, Rarity.color_of(r), 6))
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		_scroll_box.add_child(grid)
		for f in list:
			grid.add_child(_card(f))


func _card(f: FighterData) -> Control:
	var owned := Game.owns(f.id)
	var color := Rarity.color_of(f.rarity)
	var p := UIKit.panel(Color(0.08, 0.05, 0.14, 0.95) if owned else Color(0.04, 0.03, 0.07, 0.95), color if owned else Color(color, 0.3), 14)
	p.custom_minimum_size = Vector2(225, 120)
	var box := VBoxContainer.new()
	p.add_child(box)
	if owned:
		box.add_child(UIKit.label(f.display_name, 24, Color.WHITE, 6))
		box.add_child(UIKit.label(f.title, 16, Color(1, 1, 1, 0.65), 2))
		box.add_child(UIKit.label(" ".join(f.tags), 15, color.lightened(0.3), 2))
		p.tooltip_text = f.lore
	else:
		box.add_child(UIKit.label("???", 28, Color(1, 1, 1, 0.35), 4))
		var hint := f.unlock_hint if f.unlock_type != 0 and f.unlock_hint != "" else ("Summon to discover" if f.summonable else "Hidden")
		var h := UIKit.label(hint, 15, Color(1, 1, 1, 0.5), 2)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.custom_minimum_size = Vector2(195, 0)
		box.add_child(h)
	return p
