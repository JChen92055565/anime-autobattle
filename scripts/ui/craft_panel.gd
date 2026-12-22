class_name CraftPanel
extends Modal
## Mythic crafting: spend Mythic Tokens on any Mythic you choose.
## Tokens come from pulling extra copies of a Mythic you already have at max stars.

var hud
var _tokens: Label
var _grid: GridContainer


func _build() -> void:
	title = "Mythic Crafting"
	_title_label.text = title
	_tokens = UIKit.label("", 28, Color(1.0, 0.5, 0.9), 6)
	body.add_child(_tokens)
	var how := UIKit.label("Once a Mythic is at max stars (%d), every extra copy you pull becomes a Mythic Token.\n%d tokens craft any Mythic you choose." % [Game.MAX_STARS, Game.TOKENS_PER_CRAFT], 20, Color(1, 1, 1, 0.7), 2)
	body.add_child(how)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	body.add_child(_grid)
	Game.currency_changed.connect(refresh)
	Game.roster_changed.connect(refresh)


func refresh() -> void:
	if not visible:
		return
	_tokens.text = "Mythic Tokens: %d" % Game.mythic_tokens
	clear(_grid)
	var mythics: Array = Content.fighters.values().filter(func(f): return f.rarity == Rarity.MYTHIC)
	mythics.sort_custom(func(a, b): return a.display_name < b.display_name)
	for f in mythics:
		_grid.add_child(_card(f))


func _card(f: FighterData) -> Control:
	var color := Rarity.color_of(Rarity.MYTHIC)
	var p := UIKit.panel(Color(0.1, 0.06, 0.12, 0.95), color, 16)
	p.custom_minimum_size = Vector2(330, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	p.add_child(box)
	box.add_child(UIKit.label(f.display_name, 28, Color.WHITE, 6))
	box.add_child(UIKit.label(f.title, 18, Color(1, 1, 1, 0.65), 2))
	var copies := Game.roster.filter(func(e): return e["id"] == f.id).size()
	box.add_child(UIKit.label("You own %d%s" % [copies, "  (maxed)" if Game.has_maxed(f.id) else ""], 18, color.lightened(0.3), 2))
	var btn := UIKit.button("Craft  (%d tokens)" % Game.TOKENS_PER_CRAFT, color, 22)
	btn.disabled = Game.mythic_tokens < Game.TOKENS_PER_CRAFT
	btn.pressed.connect(func():
		var e := Game.craft_mythic(f.id)
		if not e.is_empty():
			close_panel()
			hud.summon_screen.play([{"entry": e, "data": f, "new": copies == 0}], hud, "MYTHIC CRAFTED"))
	box.add_child(btn)
	return p
