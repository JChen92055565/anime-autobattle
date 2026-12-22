class_name TeamPanel
extends Modal
## Team, upgrades and gear: pick a slot, pick a fighter, then put them in the
## slot, level them up, awaken them with a duplicate, or change their gear.

var _slot := 0
var _selected := -1      # roster uid
var _gear_slot := -1     # >= 0 while picking gear for that slot
var _sell_armed := -1    # uid waiting for its "are you sure?" second click
var _spares_armed := false
var _name_dialog: ConfirmNameDialog

var _slot_box: VBoxContainer
var _list: VBoxContainer
var _details: VBoxContainer
var _traits: Label


func _build() -> void:
	title = "Team & Gear"
	_title_label.text = title
	_traits = UIKit.label("", 20, Color(1, 1, 1, 0.75), 4)
	body.add_child(_traits)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	body.add_child(cols)

	_slot_box = VBoxContainer.new()
	_slot_box.add_theme_constant_override("separation", 10)
	_slot_box.custom_minimum_size = Vector2(250, 0)
	cols.add_child(_slot_box)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(580, 620)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)

	_details = VBoxContainer.new()
	_details.add_theme_constant_override("separation", 10)
	_details.custom_minimum_size = Vector2(400, 0)
	cols.add_child(_details)

	_name_dialog = ConfirmNameDialog.new()
	add_child(_name_dialog)

	for s in [Game.roster_changed, Game.team_changed, Game.currency_changed, Game.inventory_changed]:
		s.connect(refresh)


func open(slot: int) -> void:
	_slot = slot
	_selected = Game.team[slot]
	_gear_slot = -1
	_spares_armed = false
	_sell_armed = -1
	_name_dialog.hide()
	open_panel()


func refresh() -> void:
	if not visible:
		return
	if _sell_armed != _selected:
		_sell_armed = -1
	if _selected != -1 and Game.entry(_selected).is_empty():
		_selected = -1
	_build_traits()
	_build_slots()
	if _gear_slot >= 0 and _selected != -1:
		_build_gear_picker()
	else:
		_build_roster_list()
	_build_details()


func _build_traits() -> void:
	var parts: Array[String] = []
	for a in Game.active_traits():
		var t: TraitData = a["trait"]
		var next := ""
		var tier: int = a["tier"]
		if tier + 1 < t.thresholds.size():
			next = "/%d" % t.thresholds[tier + 1]
		parts.append("%s %d%s%s" % [t.display_name, a["count"], next, " (on)" if tier >= 0 else ""])
	_traits.text = "Team traits:  " + ("   ".join(parts) if not parts.is_empty() else "none yet (field fighters who share a tag)")


func _build_slots() -> void:
	clear(_slot_box)
	_slot_box.add_child(UIKit.label("Slots", 24, Color(1, 1, 1, 0.7), 4))
	var entries := Game.team_entries()
	for slot in Game.TEAM_SIZE:
		var e = entries[slot]
		var text := "%s\n(empty)" % Game.SLOT_NAMES[slot]
		var color := Color(0.35, 0.35, 0.45)
		if e != null:
			var data := Game.get_data(e["id"])
			text = "%s\n%s  Lv%d" % [Game.SLOT_NAMES[slot], data.display_name, int(e["level"])]
			color = Rarity.color_of(data.rarity)
		var b := UIKit.button(text, color, 20)
		b.custom_minimum_size = Vector2(250, 76)
		if slot == _slot:
			var sel := b.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
			sel.border_color = Color.WHITE
			sel.set_border_width_all(4)
			b.add_theme_stylebox_override("normal", sel)
		b.pressed.connect(func():
			_slot = slot
			_selected = Game.team[slot]
			_gear_slot = -1
			refresh())
		_slot_box.add_child(b)
	var remove := UIKit.button("Empty this slot", Color(0.6, 0.25, 0.3), 20)
	remove.disabled = Game.team[_slot] == -1
	remove.pressed.connect(func(): Game.clear_slot(_slot))
	_slot_box.add_child(remove)


func _build_roster_list() -> void:
	clear(_list)
	var head := HBoxContainer.new()
	var title_l := UIKit.label("Your fighters (%d)" % Game.roster.size(), 24, Color(1, 1, 1, 0.7), 4)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_l)
	var spares := Game.spare_copies()
	var spare_gold := 0
	for e in spares:
		spare_gold += Game.sell_value(e)
	var bulk_text := "Sell spare copies (%d)" % spares.size()
	if _spares_armed:
		bulk_text = "Sure? Sell %d for %s gold" % [spares.size(), UIKit.fmt(spare_gold)]
	var bulk := UIKit.button(bulk_text, Color(0.75, 0.3, 0.3) if _spares_armed else Color(0.5, 0.4, 0.2), 18)
	bulk.tooltip_text = "Sells extra copies of Rare and Epic fighters that are level 1, not awakened\nand not on your team or favorited. Always keeps one of each."
	bulk.disabled = spares.is_empty()
	bulk.pressed.connect(func():
		if not _spares_armed:
			_spares_armed = true
			refresh()
			return
		_spares_armed = false
		if Game.sell_spares() > 0:
			Sfx.play("coin"))
	head.add_child(bulk)
	_list.add_child(head)
	var sorted := Game.roster.duplicate()
	sorted.sort_custom(func(a, b):
		var ra: int = Game.get_data(a["id"]).rarity
		var rb: int = Game.get_data(b["id"]).rarity
		if ra != rb:
			return ra > rb
		return Game.power_of(a) > Game.power_of(b))
	for e in sorted:
		var data := Game.get_data(e["id"])
		var uid: int = e["uid"]
		var stars := int(e.get("stars", 1))
		var text := "%s%s   %s  Lv%d%s    Power %s%s" % [
			"♥ " if Game.is_fav(e) else "", Rarity.name_of(data.rarity), data.display_name, int(e["level"]),
			("  " + "*".repeat(stars)) if stars > 1 else "",
			UIKit.fmt(Game.power_of(e)), "    [team]" if Game.team.has(uid) else ("    [away]" if Modes.is_away(uid) else "")]
		var b := UIKit.button(text, Rarity.color_of(data.rarity).darkened(0.1 if uid == _selected else 0.45), 20)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			_selected = uid
			refresh())
		_list.add_child(b)


func _build_gear_picker() -> void:
	clear(_list)
	var slot_name: String = Game.GEAR_SLOTS[_gear_slot]
	var head := HBoxContainer.new()
	var l := UIKit.label("Pick a %s" % slot_name.to_lower(), 24, Color(1, 1, 1, 0.8), 4)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(l)
	var back := UIKit.button("Back", Color(0.4, 0.4, 0.5), 20)
	back.pressed.connect(func():
		_gear_slot = -1
		refresh())
	head.add_child(back)
	_list.add_child(head)

	var e := Game.entry(_selected)
	if int(e["gear"][_gear_slot]) != -1:
		var un := UIKit.button("Unequip", Color(0.55, 0.3, 0.3), 20)
		un.pressed.connect(func(): Game.unequip(_selected, _gear_slot))
		_list.add_child(un)

	var items := Game.inventory.filter(func(it): return Content.gear.has(it["id"]) and Content.gear[it["id"]].slot == _gear_slot)
	items.sort_custom(func(a, b): return Game.item_power(a) > Game.item_power(b))
	if items.is_empty():
		_list.add_child(UIKit.label("No %s gear yet.\nEnemies drop gear; bosses always do." % slot_name.to_lower(), 20, Color(1, 1, 1, 0.55), 2))
	for it in items:
		var holder := Game.equipped_by(it["uid"])
		var worn := ""
		if holder != -1:
			worn = "   [on %s]" % Game.get_data(Game.entry(holder)["id"]).display_name
		var b := UIKit.button("%s    %s%s" % [Game.item_name(it), _stat_text(Game.item_stats(it)), worn], Rarity.color_of(it["rarity"]).darkened(0.4), 18)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var item_uid: int = it["uid"]
		b.pressed.connect(func(): Game.equip(_selected, item_uid))
		_list.add_child(b)

	var salvage := UIKit.button("Salvage unequipped Rare & Epic gear", Color(0.5, 0.4, 0.2), 18)
	salvage.pressed.connect(func():
		var got := Game.salvage_below(Rarity.EPIC)
		if got > 0:
			Sfx.play("coin"))
	_list.add_child(salvage)


func _do_sell(uid: int) -> void:
	_sell_armed = -1
	if Game.sell(uid) > 0:
		Sfx.play("coin")
		_selected = Game.team[_slot]
	refresh()


func _stat_text(s: Dictionary) -> String:
	var parts: Array[String] = []
	if s["atk"] != 0.0:
		parts.append("ATK %+d%%" % int(round(s["atk"] * 100.0)))
	if s["hp"] != 0.0:
		parts.append("HP %+d%%" % int(round(s["hp"] * 100.0)))
	if s["speed"] != 0.0:
		parts.append("SPD %+d%%" % int(round(s["speed"] * 100.0)))
	if s["crit"] != 0.0:
		parts.append("CRIT +%d%%" % int(round(s["crit"] * 100.0)))
	return "  ".join(parts)


func _build_details() -> void:
	clear(_details)
	var e := Game.entry(_selected) if _selected != -1 else {}
	if e.is_empty():
		_details.add_child(UIKit.label("Pick a fighter\nfrom the list.", 26, Color(1, 1, 1, 0.6), 4))
		return
	var data := Game.get_data(e["id"])
	var level := int(e["level"])
	var stars := int(e.get("stars", 1))
	var s := Game.combat_stats(e, false)
	var color := Rarity.color_of(data.rarity)
	var roles := ["Melee", "Ranged", "Healer"]

	_details.add_child(UIKit.label("%s   %s" % [Rarity.name_of(data.rarity).to_upper(), "*".repeat(stars)], 22, color, 4))
	var name_row := HBoxContainer.new()
	var name_l := UIKit.label(data.display_name, 38, Color.WHITE, 8)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(name_l)
	var fav := Game.is_fav(e)
	var fav_btn := UIKit.button("♥ Favorite" if fav else "♡ Favorite", Color(0.85, 0.3, 0.5) if fav else Color(0.35, 0.3, 0.4), 18)
	fav_btn.tooltip_text = "Favorites can't be sold or used up by awakening."
	fav_btn.pressed.connect(func(): Game.toggle_fav(_selected))
	name_row.add_child(fav_btn)
	_details.add_child(name_row)
	_details.add_child(UIKit.label("%s   (%s)" % [data.title, " ".join(data.tags)], 18, Color(1, 1, 1, 0.65), 2))
	_details.add_child(UIKit.label("Level %d   %s   HP %d   ATK %d" % [level, roles[data.role], int(s["hp"]), int(s["atk"])], 22))
	var armor_text := "   Armor %d%%" % int(round(data.armor * 100.0)) if data.armor > 0.0 else ""
	_details.add_child(UIKit.label("Speed %+d%%   Crit %d%%%s" % [int(round(s["speed"] * 100.0)), int(round(s["crit"] * 100.0)), armor_text], 20, Color(1, 1, 1, 0.75), 2))
	if data.role != 2:
		var styles := ["Strike", "Cleave (all enemies)", "Barrage x%d" % data.ability_hits, "Execute", "Drain", "Taunt %ds, heals %d%%" % [int(data.taunt_seconds), int(data.taunt_heal * 100)],
			"Team +%d%% ATK, +%d%% speed for %ds" % [int(data.buff_atk * 100), int(data.buff_speed * 100), int(data.buff_seconds)],
			"Team shield %d%% HP" % int(data.shield_pct * 100),
			"Revive at %d%% HP, %dx per wave" % [int(data.revive_hp * 100), data.revives_per_wave]]
		var heavy := "  HEAVY" if data.ability_mult >= Fighter.HEAVY_MULT else ""
		_details.add_child(UIKit.label("Ability: %s  (%s, x%s)%s" % [data.ability_name, styles[data.ability_style], str(data.ability_mult), heavy], 18, Color(1, 1, 1, 0.75), 2))
	_details.add_child(UIKit.label("Ultimate: %s" % data.ultimate_name, 20, data.accent_color.lightened(0.3), 4))

	var cost := Game.level_up_cost(e)
	var lvl := UIKit.button("Level up  (%s gold)" % UIKit.fmt(cost), Color(0.95, 0.65, 0.2), 22)
	lvl.disabled = not Game.can_afford(0, cost)
	lvl.pressed.connect(func():
		if Game.level_up(_selected):
			Sfx.play("level_up"))
	_details.add_child(lvl)

	var fodder := Game.awaken_fodder(e)
	var aw_text := "Max stars" if stars >= Game.MAX_STARS else ("Awaken  (merge a duplicate)" if not fodder.is_empty() else "Awaken  (needs a duplicate)")
	var aw := UIKit.button(aw_text, Color(0.75, 0.4, 1.0), 22)
	aw.disabled = stars >= Game.MAX_STARS or fodder.is_empty()
	aw.pressed.connect(func():
		if Game.awaken(_selected):
			Sfx.play("awaken"))
	_details.add_child(aw)

	var away := Modes.is_away(_selected)
	var value := Game.sell_value(e)
	var armed := _sell_armed == _selected
	var sell_text := "Sell  (+%s gold)" % UIKit.fmt(value)
	if armed:
		sell_text = "Sure? Sell %s for %s gold" % [data.display_name, UIKit.fmt(value)]
	var sell := UIKit.button(sell_text, Color(0.8, 0.25, 0.25) if armed else Color(0.55, 0.3, 0.3), 20)
	sell.disabled = not Game.can_sell(_selected)
	if fav:
		sell.text = "Favorited: can't be sold"
	elif away:
		sell.text = "Away: can't be sold"
	elif sell.disabled:
		sell.tooltip_text = "You can't sell your last fighter."
	sell.pressed.connect(func():
		if Game.sell_needs_confirm(e) and not armed:
			_sell_armed = _selected
			refresh()
			return
		if data.rarity >= Game.SELL_TYPE_NAME_RARITY:
			# Rarest fighters: also type the name.
			var uid := _selected
			_name_dialog.ask(data.display_name,
				"Sell %s %s for %s gold?" % [Rarity.name_of(data.rarity), data.display_name, UIKit.fmt(value)],
				func(): _do_sell(uid),
				func():
					_sell_armed = -1
					refresh())
			return
		_do_sell(_selected))

	var in_slot: bool = Game.team[_slot] == _selected
	var put := UIKit.button("In %s" % Game.SLOT_NAMES[_slot] if in_slot else "Put in %s" % Game.SLOT_NAMES[_slot], UIKit.ACCENT, 22)
	put.disabled = in_slot or away
	if away:
		put.text = "Away on an expedition"
	put.pressed.connect(func(): Game.set_slot(_slot, _selected))
	_details.add_child(put)
	_details.add_child(sell)

	_details.add_child(UIKit.label("Gear      %d Forge Cores" % Game.forge_cores if Game.forge_cores > 0 else "Gear", 22, Color(1, 1, 1, 0.7), 4))
	for gs in Game.GEAR_SLOTS.size():
		var item_uid := int(e["gear"][gs])
		var it := Game.item(item_uid) if item_uid != -1 else {}
		var label: String = Game.GEAR_SLOTS[gs] + ":  "
		var gcolor := Color(0.3, 0.3, 0.4)
		if not it.is_empty():
			label += Game.item_name(it)
			gcolor = Rarity.color_of(it["rarity"]).darkened(0.3)
		else:
			label += "(empty)"
		var gb := UIKit.button(label, gcolor, 18)
		gb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		gb.pressed.connect(func():
			_gear_slot = gs
			refresh())
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(gb)
		if not it.is_empty() and Game.can_be_upgraded(it):
			row.add_child(_upgrade_button(it))
		_details.add_child(row)


func _upgrade_button(it: Dictionary) -> Button:
	var cost := Game.upgrade_cost(it)
	var b := UIKit.button("+%d (%d)" % [Game.plus_of(it) + 1, cost], Color(0.9, 0.45, 0.2), 18)
	b.tooltip_text = "Upgrade for %d Forge Cores: +%d%% of this item's stats.\nForge Cores come from Boss Rush." % [cost, int(Game.UPGRADE_BONUS * 100.0)]
	b.disabled = Game.forge_cores < cost
	b.pressed.connect(func():
		if Game.upgrade_gear(it["uid"]):
			Sfx.play("level_up"))
	return b
