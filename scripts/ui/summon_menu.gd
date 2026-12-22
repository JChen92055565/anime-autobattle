class_name SummonMenu
extends Modal
## Lists every active banner from res://data/banners/ with x1 / x10 buttons.

var hud
var _list: VBoxContainer
var _options: HBoxContainer


func _build() -> void:
	title = "Summon"
	_title_label.text = title
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 14)
	_list.custom_minimum_size = Vector2(980, 0)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1010, 600)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(_list)
	body.add_child(scroll)
	_options = HBoxContainer.new()
	_options.add_theme_constant_override("separation", 10)
	body.add_child(_options)
	Game.currency_changed.connect(refresh)
	Game.settings_changed.connect(refresh)


func refresh() -> void:
	if not visible:
		return
	clear(_list)
	for banner in Content.banners:
		_list.add_child(_banner_card(banner))
	_build_options()


func _build_options() -> void:
	clear(_options)
	_options.add_child(UIKit.label("Auto-sell duplicates:", 20, Color(1, 1, 1, 0.75), 2))
	for r in [Rarity.RARE, Rarity.EPIC, Rarity.LEGENDARY, Rarity.MYTHIC]:
		var on := Game.auto_sells(r)
		var b := UIKit.button(("✓ " if on else "") + Rarity.name_of(r), Rarity.color_of(r) if on else Color(0.3, 0.3, 0.38), 18)
		b.tooltip_text = "Pulls of this rarity are sold on the spot, unless it's a fighter you don't own yet."
		b.pressed.connect(func(): Game.toggle_auto_sell(r))
		_options.add_child(b)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_options.add_child(spacer)
	var craft := UIKit.button("Crafting  (%d Mythic / %d Secret tokens)" % [Game.mythic_tokens, Game.secret_tokens], Color(0.75, 0.3, 0.7), 20)
	craft.pressed.connect(func():
		close_panel()
		hud.craft_panel.open_panel())
	_options.add_child(craft)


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
	if b.guarantee_in_ten >= 0:
		info.add_child(UIKit.label("%s or better guaranteed in every x10" % Rarity.name_of(b.guarantee_in_ten), 20, Rarity.color_of(b.guarantee_in_ten).lightened(0.2), 4))
	info.add_child(UIKit.label("Legendary+ guaranteed in %d      Mythic pity: %s / %s" % [Game.pity_left(b), UIKit.fmt(Game.mythic_points_of(b)), UIKit.fmt(Game.MYTHIC_PITY_POINTS)], 18, Color(1, 1, 1, 0.7), 2))

	var btns := VBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	row.add_child(btns)
	var cur := "gold" if b.currency == 0 else "gems"
	for count in ([10] if b.ten_only else [1, 10]):
		var cost := Game.summon_cost(b, count)
		var btn := UIKit.button("x%d   %s %s" % [count, UIKit.fmt(cost), cur], b.accent, 24)
		btn.custom_minimum_size = Vector2(250, 0)
		btn.disabled = not Game.can_afford(b.currency, cost)
		btn.pressed.connect(func():
			close_panel()
			hud.do_summon(b, count))
		btns.add_child(btn)
	var auto := UIKit.button("Auto Summon", Color(0.35, 0.55, 0.45), 22)
	auto.custom_minimum_size = Vector2(250, 0)
	auto.tooltip_text = "Keeps doing x10 summons until you press Stop, run out, or pull a Secret."
	auto.disabled = not Game.can_afford(b.currency, Game.summon_cost(b, 10))
	auto.pressed.connect(func():
		close_panel()
		hud.start_auto_summon(b))
	btns.add_child(auto)
	return p
