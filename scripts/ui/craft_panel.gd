class_name CraftPanel
extends Modal
## Crafting: spend tokens on any fighter of that rarity you choose.
## Mythic Tokens come from extra copies of a Mythic you already have at max stars;
## Secret Tokens the same way from maxed Secrets.

var hud
var _sections: VBoxContainer


func _build() -> void:
	title = "Crafting"
	_title_label.text = title
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1080, 620)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_sections = VBoxContainer.new()
	_sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sections.add_theme_constant_override("separation", 12)
	scroll.add_child(_sections)
	Game.currency_changed.connect(refresh)
	Game.roster_changed.connect(refresh)


func refresh() -> void:
	if not visible:
		return
	clear(_sections)
	_section(Rarity.SECRET, Game.secret_tokens, Game.SECRET_TOKENS_PER_CRAFT)
	_section(Rarity.MYTHIC, Game.mythic_tokens, Game.TOKENS_PER_CRAFT)


func _section(rarity: int, tokens: int, cost: int) -> void:
	var rname := Rarity.name_of(rarity)
	var color := Rarity.color_of(rarity)
	_sections.add_child(UIKit.label("%s Tokens: %d" % [rname, tokens], 28, color.lightened(0.2), 6))
	_sections.add_child(UIKit.label("Once a %s is at max stars (%d), every extra copy you pull becomes a %s Token. %d tokens craft any %s you choose." % [rname, Game.MAX_STARS, rname, cost, rname], 18, Color(1, 1, 1, 0.7), 2))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	_sections.add_child(grid)
	var list: Array = Content.fighters.values().filter(func(f): return f.rarity == rarity)
	list.sort_custom(func(a, b): return a.display_name < b.display_name)
	for f in list:
		grid.add_child(_card(f, tokens >= cost, cost, rname))


func _card(f: FighterData, affordable: bool, cost: int, rname: String) -> Control:
	var color := Rarity.color_of(f.rarity)
	var p := UIKit.panel(Color(0.1, 0.06, 0.12, 0.95), color, 16)
	p.custom_minimum_size = Vector2(340, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	p.add_child(box)
	box.add_child(UIKit.label(f.display_name, 28, Color.WHITE, 6))
	box.add_child(UIKit.label(f.title, 18, Color(1, 1, 1, 0.65), 2))
	var copies := Game.roster.filter(func(e): return e["id"] == f.id).size()
	box.add_child(UIKit.label("You own %d%s" % [copies, "  (maxed)" if Game.has_maxed(f.id) else ""], 18, color.lightened(0.3), 2))
	var btn := UIKit.button("Craft  (%d %s tokens)" % [cost, rname], color, 22)
	btn.disabled = not affordable
	btn.pressed.connect(func():
		var e := Game.craft_secret(f.id) if f.rarity == Rarity.SECRET else Game.craft_mythic(f.id)
		if not e.is_empty():
			close_panel()
			hud.summon_screen.play([{"entry": e, "data": f, "new": copies == 0}], hud, "%s CRAFTED" % rname.to_upper()))
	box.add_child(btn)
	return p
