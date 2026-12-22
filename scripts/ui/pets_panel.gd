class_name PetsPanel
extends Modal
## Hatch eggs and choose which pet follows the team.

var _egg_label: Label
var _hatch: Button
var _buy: Button
var _result: Label
var _cards: Array = []


func _build() -> void:
	title = "Pets"
	_title_label.text = title
	body.add_child(UIKit.label("One pet follows your team and helps every fighter. Hatching the same pet again raises its level (max %d).\nEggs come from the daily boss's last goal and every 10th tower floor." % Modes.PET_MAX_LEVEL, 20, Color(1, 1, 1, 0.75), 2))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	body.add_child(row)
	_egg_label = UIKit.label("", 28, UIKit.GOLD, 6)
	row.add_child(_egg_label)
	_hatch = UIKit.button("Hatch an egg", Color(0.95, 0.55, 0.2), 24)
	_hatch.pressed.connect(_on_hatch)
	row.add_child(_hatch)
	_buy = UIKit.button("Buy an egg (%d gems)" % Modes.EGG_GEM_COST, Color(0.3, 0.55, 0.75), 20)
	_buy.pressed.connect(func(): Modes.buy_egg())
	row.add_child(_buy)
	_result = UIKit.label("", 24, Color.WHITE, 4)
	body.add_child(_result)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)
	var pets := Content.pets.values()
	pets.sort_custom(func(a, b): return a.rarity < b.rarity)
	for pet in pets:
		_cards.append(_build_card(grid, pet))
	Modes.changed.connect(refresh)
	Game.currency_changed.connect(refresh)


func _build_card(parent: Control, pet: PetData) -> Dictionary:
	var color := Rarity.color_of(pet.rarity)
	var card := UIKit.panel(Color(0.1, 0.08, 0.17, 0.95), Color(color, 0.6), 14)
	card.custom_minimum_size = Vector2(290, 190)
	parent.add_child(card)
	var box := VBoxContainer.new()
	card.add_child(box)
	var name_label := UIKit.label("", 24, color.lightened(0.3), 4)
	box.add_child(name_label)
	var bonus := UIKit.label("", 18, Color.WHITE, 2)
	box.add_child(bonus)
	var lore := UIKit.label("", 16, Color(1, 1, 1, 0.6), 2)
	lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(lore)
	var use := UIKit.button("", UIKit.ACCENT, 18)
	use.pressed.connect(func(): Modes.set_active_pet("" if Modes.active_pet == pet.id else pet.id))
	box.add_child(use)
	return {"pet": pet, "card": card, "name": name_label, "bonus": bonus, "lore": lore, "use": use}


func open_panel() -> void:
	_result.text = ""
	super()


func refresh() -> void:
	if not visible:
		return
	_egg_label.text = "Eggs: %d" % Modes.eggs
	_hatch.disabled = Modes.eggs <= 0
	_buy.disabled = not Game.can_afford(1, Modes.EGG_GEM_COST)
	for c in _cards:
		_refresh_card(c)


func _refresh_card(c: Dictionary) -> void:
	var pet: PetData = c["pet"]
	var level := Modes.pet_level(pet.id)
	var owned := level > 0
	(c["name"] as Label).text = "%s  Lv%d" % [pet.display_name, level] if owned else "%s pet" % Rarity.name_of(pet.rarity)
	(c["bonus"] as Label).text = _bonus_text(pet, level)
	(c["lore"] as Label).text = pet.lore if owned else "Not found yet"
	var use: Button = c["use"]
	use.disabled = not owned
	use.text = "With the team" if Modes.active_pet == pet.id else "Bring along"
	(c["card"] as Control).modulate = Color.WHITE if owned else Color(1, 1, 1, 0.5)


func _bonus_text(pet: PetData, level: int) -> String:
	var names := {"atk": "ATK", "hp": "HP", "speed": "SPD", "crit": "CRIT"}
	var b := Modes.bonus_of(pet, level)
	var parts: Array[String] = []
	for k in names:
		if b[k] > 0.0:
			parts.append("%s +%s%%" % [names[k], String.num(b[k] * 100.0, 1)])
	return "  ".join(parts)


func _on_hatch() -> void:
	var r := Modes.hatch()
	if r.is_empty():
		return
	var pet: PetData = r["pet"]
	var text := "%s %s!" % [Rarity.name_of(pet.rarity), pet.display_name]
	if r["gems"] > 0:
		text += "  Already max level, so you got %d gems." % r["gems"]
	elif r["level"] > 1:
		text += "  Now level %d." % r["level"]
	_result.text = text
	_result.add_theme_color_override("font_color", Rarity.color_of(pet.rarity).lightened(0.3))
	Sfx.play("reveal_big" if pet.rarity >= Rarity.LEGENDARY else "reveal")
