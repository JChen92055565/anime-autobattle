class_name HeroDetails
extends VBoxContainer
## Right side of the Team tab: the selected hero's picture, stats and actions
## (put in the team, level up, awaken, sell) and what they wear.

var panel: HeroesPanel
var _sell_armed := -1    # uid waiting for its "are you sure?" second click
var _name_dialog: ConfirmNameDialog


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_name_dialog = ConfirmNameDialog.new()
	panel.add_child(_name_dialog)


func refresh() -> void:
	panel.clear(self)
	var e := Game.entry(panel.selected)
	if e.is_empty():
		add_child(UIKit.label("Pick a hero.", 26, Color(1, 1, 1, 0.6), 4))
		return
	if _sell_armed != panel.selected:
		_sell_armed = -1
	var data := Game.get_data(e["id"])
	_add_header(e, data)
	_add_skills(data)
	_add_team_button(e)
	_add_level_button(e)
	_add_scrolls(e)
	_add_star_button(e)
	_add_more_row(e)
	_add_sell_button(e, data)
	_add_gear(e)


func _add_header(e: Dictionary, data: FighterData) -> void:
	var color := Rarity.color_of(data.rarity)
	var top := HBoxContainer.new()
	add_child(top)
	var name_l := UIKit.label(data.awakened_title() if e["awakened"] else data.display_name, 34, Color.WHITE, 8)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_l)
	var fav := Game.is_fav(e)
	var fav_btn := UIKit.button("♥" if fav else "♡", Color(0.85, 0.3, 0.5) if fav else Color(0.35, 0.3, 0.4), 20)
	fav_btn.tooltip_text = "Favorites can't be sold or used up by star ups."
	fav_btn.pressed.connect(func(): Game.toggle_fav(panel.selected))
	top.add_child(fav_btn)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	var frame := UIKit.panel(color.darkened(0.72), color, 4)
	row.add_child(frame)
	var picture := TextureRect.new()
	picture.texture = Portraits.of(data)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.custom_minimum_size = Vector2(170, 170)
	frame.add_child(picture)

	var s := Game.combat_stats(e, false)
	var info := VBoxContainer.new()
	row.add_child(info)
	info.add_child(UIKit.label("%s  %s" % [Rarity.name_of(data.rarity).to_upper(), "*".repeat(int(e.get("stars", 1)))], 18, color.lightened(0.2), 4))
	info.add_child(UIKit.label("Level %d%s   %s" % [int(e["level"]), " (%d%%)" % int(e["xp"] * 100) if e["xp"] > 0.0 else "", HeroTeamTab.ROLE_NAMES[data.role]], 20))
	info.add_child(UIKit.label("HP %s   ATK %s" % [UIKit.fmt(int(s["hp"])), UIKit.fmt(int(s["atk"]))], 20))
	var armor := "   Armor %d%%" % int(round(data.armor * 100.0)) if data.armor > 0.0 else ""
	info.add_child(UIKit.label("Speed %+d%%   Crit %d%%" % [int(round(s["speed"] * 100.0)), int(round(s["crit"] * 100.0))], 18, Color(1, 1, 1, 0.75), 2))
	info.add_child(UIKit.label("Power %s%s" % [UIKit.fmt(Game.power_of(e)), armor], 18, UIKit.GOLD, 4))
	info.add_child(UIKit.label(" ".join(data.tags), 16, Color(1, 1, 1, 0.6), 2))


func _add_skills(data: FighterData) -> void:
	if data.role != 2:
		var styles := ["Strike", "Cleave (all enemies)", "Barrage x%d" % data.ability_hits, "Execute", "Drain", "Taunt %ds, heals %d%%" % [int(data.taunt_seconds), int(data.taunt_heal * 100)],
			"Team +%d%% ATK, +%d%% speed for %ds" % [int(data.buff_atk * 100), int(data.buff_speed * 100), int(data.buff_seconds)],
			"Team shield %d%% HP" % int(data.shield_pct * 100),
			"Revive at %d%% HP, %dx per wave" % [int(data.revive_hp * 100), data.revives_per_wave]]
		var heavy := "  HEAVY" if data.ability_mult >= Fighter.HEAVY_MULT else ""
		_wrapped("Ability: %s  (%s, x%s)%s" % [data.ability_name, styles[data.ability_style], str(data.ability_mult), heavy], Color(1, 1, 1, 0.8))
	_wrapped("Ultimate: %s" % data.ultimate_name, data.accent_color.lightened(0.3))


func _wrapped(text: String, color: Color) -> void:
	var l := UIKit.label(text, 17, color, 3)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(l)


## Puts the hero in the first free slot (or swaps out the weakest), or takes them out.
func _add_team_button(e: Dictionary) -> void:
	var uid: int = e["uid"]
	var slot := Game.team.find(uid)
	var b := UIKit.button("Add to team", Color(0.3, 0.7, 0.4), 22)
	if Modes.is_away(uid):
		b.text = "Away on an expedition"
		b.disabled = true
	elif slot != -1:
		UIKit.style_button(b, Color(0.75, 0.25, 0.35), 22)
		b.text = "Remove from team"
		b.disabled = Game.team.count(-1) >= Game.TEAM_SIZE - 1
		b.pressed.connect(func(): Game.clear_slot(slot))
	else:
		var free := Game.team.find(-1)
		if free == -1:
			free = _weakest_slot()
			b.text = "Swap in for %s" % Game.get_data(Game.entry(Game.team[free])["id"]).display_name
		b.pressed.connect(func(): Game.set_slot(free, uid))
	add_child(b)


func _weakest_slot() -> int:
	var best := 0
	for i in Game.TEAM_SIZE:
		if Game.power_of(Game.entry(Game.team[i])) < Game.power_of(Game.entry(Game.team[best])):
			best = i
	return best


func _add_level_button(e: Dictionary) -> void:
	var cost := Game.level_up_cost(e)
	var b := UIKit.button("Level up  (%s gold)" % UIKit.fmt(cost), Color(0.95, 0.65, 0.2), 22)
	b.disabled = not Game.can_afford(0, cost)
	b.pressed.connect(func():
		if Game.level_up(panel.selected):
			Sfx.play("level_up"))
	add_child(b)


## XP scrolls, one button per size you own.
func _add_scrolls(e: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for size in Bag.SCROLLS:
		var s: Dictionary = Bag.SCROLLS[size]
		if Bag.scroll_count(size) <= 0:
			continue
		var b := UIKit.button("%s +%d%% (%d)" % [size.capitalize(), int(s["xp"] * 100), Bag.scroll_count(size)], Rarity.color_of(s["rarity"]).darkened(0.2), 15)
		b.tooltip_text = "%s: fills %d%% of the current level." % [s["name"], int(s["xp"] * 100)]
		b.pressed.connect(func():
			if Bag.use_scroll(e["uid"], size):
				Sfx.play("level_up"))
		row.add_child(b)
	if row.get_child_count() > 0:
		add_child(row)
	else:
		row.free()


## Shortcuts to this hero's sigil and awakening.
func _add_more_row(e: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	var sigil := Sigils.of(e)
	var links := [["Sigil: %s" % (sigil.display_name if sigil else "none"), "Sigils", Color(0.45, 0.4, 0.8)]]
	if Game.can_ever_awaken(e):
		links.append(["Awakened" if e["awakened"] else "Awaken", "Awaken", Color(0.75, 0.4, 1.0)])
	for l in links:
		var b := UIKit.button(l[0], l[2], 17)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(panel.show_tab.bind(l[1]))
		row.add_child(b)


func _add_star_button(e: Dictionary) -> void:
	var maxed := int(e.get("stars", 1)) >= Game.MAX_STARS
	var has_copy: bool = not Game.star_fodder(e).is_empty()
	var b := UIKit.button("Star up  (merge a duplicate)" if has_copy else "Star up  (needs a duplicate)", Color(0.75, 0.4, 1.0), 20)
	if maxed:
		b.text = "Max stars"
	b.disabled = maxed or not has_copy
	b.pressed.connect(func():
		if Game.star_up(panel.selected):
			Sfx.play("awaken"))
	add_child(b)


func _add_sell_button(e: Dictionary, data: FighterData) -> void:
	var uid: int = e["uid"]
	var gold := UIKit.fmt(Game.sell_value(e))
	var armed := _sell_armed == uid
	var b := UIKit.button("Sure? Sell for %s gold" % gold if armed else "Sell  (+%s gold)" % gold, Color(0.8, 0.25, 0.25) if armed else Color(0.55, 0.3, 0.3), 18)
	b.disabled = not Game.can_sell(uid)
	if Game.is_fav(e):
		b.text = "Favorited: can't be sold"
	elif Modes.is_away(uid):
		b.text = "Away: can't be sold"
	b.pressed.connect(func():
		if Game.sell_needs_confirm(e) and not armed:
			_sell_armed = uid
			refresh()
		elif data.rarity >= Game.SELL_TYPE_NAME_RARITY:
			_ask_name(uid, data, gold)
		else:
			_do_sell(uid))
	add_child(b)


## Rarest heroes: also type the name.
func _ask_name(uid: int, data: FighterData, gold: String) -> void:
	_name_dialog.ask(data.display_name,
		"Sell %s %s for %s gold?" % [Rarity.name_of(data.rarity), data.display_name, gold],
		func(): _do_sell(uid),
		func():
			_sell_armed = -1
			refresh())


func _do_sell(uid: int) -> void:
	_sell_armed = -1
	if Game.sell(uid) > 0:
		Sfx.play("coin")


func _add_gear(e: Dictionary) -> void:
	add_child(UIKit.label("Gear (click to change)", 18, Color(1, 1, 1, 0.7), 4))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	for slot in Game.GEAR_SLOTS.size():
		var tile := GearTile.create(Game.item(int(e["gear"][slot])), Vector2(112, 104), false, slot)
		tile.pressed.connect(panel.show_tab.bind("Gear"))
		row.add_child(tile)
