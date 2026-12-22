class_name SummonMenu
extends Modal
## Lists every active banner from res://data/banners/ with x1 / x10 buttons.

var hud
var _list: VBoxContainer


func _build() -> void:
	title = "Summon"
	_title_label.text = title
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 14)
	_list.custom_minimum_size = Vector2(900, 0)
	body.add_child(_list)
	Game.currency_changed.connect(refresh)


func refresh() -> void:
	if not visible:
		return
	clear(_list)
	for banner in Content.banners:
		_list.add_child(_banner_card(banner))


func _banner_card(b: BannerData) -> Control:
	var p := UIKit.panel(Color(0.1, 0.07, 0.18, 0.95), b.accent, 20)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	p.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	info.add_child(UIKit.label(b.display_name, 34, b.accent.lightened(0.3), 8))
	var desc := UIKit.label(b.description, 20, Color(1, 1, 1, 0.8), 4)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(480, 0)
	info.add_child(desc)
	if not b.featured.is_empty():
		var names: Array[String] = []
		for f in b.featured:
			if f:
				names.append(f.display_name)
		info.add_child(UIKit.label("Featured: " + ", ".join(names), 22, UIKit.GOLD, 4))
	var weights: Array = Rarity.WEIGHTS
	if b.rarity_weights.size() == Rarity.NAMES.size():
		weights = b.rarity_weights
	var odds: Array[String] = []
	for i in weights.size():
		odds.append("%s %s%%" % [Rarity.NAMES[i], str(weights[i])])
	info.add_child(UIKit.label("  ".join(odds), 16, Color(1, 1, 1, 0.55), 2))
	info.add_child(UIKit.label("Legendary+ guaranteed in %d" % Game.pity_left(b), 18, Color(1, 1, 1, 0.7), 2))

	var btns := VBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	row.add_child(btns)
	var cur := "gold" if b.currency == 0 else "gems"
	for count in [1, 10]:
		var cost := Game.summon_cost(b, count)
		var btn := UIKit.button("x%d   %s %s" % [count, UIKit.fmt(cost), cur], b.accent, 24)
		btn.custom_minimum_size = Vector2(250, 0)
		btn.disabled = not Game.can_afford(b.currency, cost)
		btn.pressed.connect(func():
			close_panel()
			hud.do_summon(b, count))
		btns.add_child(btn)
	return p
