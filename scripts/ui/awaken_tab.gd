class_name AwakenTab
extends VBoxContainer
## Awaken tab of the Heroes menu: every hero rare enough to awaken, and what is missing.

var panel: HeroesPanel
var _list: VBoxContainer
var _summary: Label
var _empty: Label
var _rows: TileList


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_summary = UIKit.label("", 20, Color(1, 1, 1, 0.8), 3)
	add_child(_summary)
	_empty = UIKit.label("No %s heroes yet. Summon some first." % Rarity.name_of(Game.AWAKEN_MIN_RARITY), 24, Color(1, 1, 1, 0.6), 3)
	add_child(_empty)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1410, 690)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	_rows = TileList.new(_list)


func refresh() -> void:
	var heroes := Game.roster.filter(func(e): return Game.can_ever_awaken(e))
	var order := {}   # worked out once per hero, not once per comparison
	for e in heroes:
		order[e["uid"]] = _order(e)
	heroes.sort_custom(func(a, b): return order[a["uid"]] > order[b["uid"]])
	var done := heroes.filter(func(e): return e["awakened"]).size()
	_summary.text = "%s and better heroes can awaken: reach level %d, then pay gems. An awakened hero has %d%% more ATK and HP for good.   Awakened: %d" % [
		Rarity.name_of(Game.AWAKEN_MIN_RARITY), Game.AWAKEN_LEVEL, int(Game.AWAKEN_BONUS * 100), done]
	_empty.visible = heroes.is_empty()
	_rows.fill(heroes, func(e): return e["uid"], _look_of, _row)


## Everything a row shows (see TileList). Add to it what you add to the row.
func _look_of(e: Dictionary) -> Array:
	return [e["id"], int(e["level"]), e["awakened"], Game.can_awaken(e)]


## Ready ones first, then the strongest that aren't awakened yet.
func _order(e: Dictionary) -> Array:
	return [Game.can_awaken(e), not e["awakened"], Game.get_data(e["id"]).rarity, int(e["level"]), int(e["uid"])]


func _row(e: Dictionary) -> Control:
	var data := Game.get_data(e["id"])
	var color := Rarity.color_of(data.rarity)
	var p := UIKit.panel(color.darkened(0.78), color, 10)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	p.add_child(row)
	var picture := TextureRect.new()
	picture.texture = Portraits.of(data)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.custom_minimum_size = Vector2(84, 84)
	row.add_child(picture)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(info)
	info.add_child(UIKit.label("%s   >   %s" % [data.display_name, data.awakened_title()], 24, Color.WHITE, 5))
	var level := int(e["level"])
	info.add_child(UIKit.label("%s    Level %d%s" % [Rarity.name_of(data.rarity), level, "" if level >= Game.AWAKEN_LEVEL else " / %d" % Game.AWAKEN_LEVEL], 18, color.lightened(0.3), 3))
	var b := UIKit.button("Awakened", Color(0.75, 0.4, 1.0), 22)
	b.custom_minimum_size = Vector2(270, 0)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not e["awakened"]:
		b.text = "Awaken  (%d gems)" % Game.AWAKEN_GEMS[data.rarity] if level >= Game.AWAKEN_LEVEL else "Needs level %d" % Game.AWAKEN_LEVEL
	b.disabled = not Game.can_awaken(e)
	b.pressed.connect(func():
		if Game.awaken(e["uid"]):
			Sfx.play("awaken"))
	row.add_child(b)
	return p
