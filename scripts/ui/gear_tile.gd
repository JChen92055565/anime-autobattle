class_name GearTile
extends Button
## A square for one piece of gear: icon, rarity colour, name and upgrade level.

var _kind := ""
var _tint := Color.WHITE
var _icon: Texture2D
var _centered := false
var _wait_label: Label

const KINDS := ["weapon", "armor", "charm"]


## it: an inventory item, or {} for an empty slot of type `empty_slot`.
static func create(it: Dictionary, tile_size: Vector2, selected := false, empty_slot := 0) -> GearTile:
	var t := GearTile.new()
	t.custom_minimum_size = tile_size
	if it.is_empty():
		UIKit.style_button(t, Color(0.3, 0.28, 0.42), 16)
		t._kind = KINDS[empty_slot]
		t._tint = Color(1, 1, 1, 0.25)
		t._text(Game.GEAR_SLOTS[empty_slot], Control.PRESET_BOTTOM_WIDE)
		return t
	t._show_gear(Content.gear[it["id"]], int(it["rarity"]), selected)
	var grade := Game.grade_index(Game.roll_of(it))
	var plus := "+%d " % Game.plus_of(it) if Game.plus_of(it) > 0 else ""
	t._text(plus + Game.GRADES[grade], Control.PRESET_TOP_RIGHT, 18).add_theme_color_override("font_color", GearTab.GRADE_COLORS[grade])
	t.tooltip_text = Game.item_name(it)
	return t


## A piece that can be crafted.
static func preview(g: GearData, rarity: int, tile_size: Vector2, selected: bool) -> GearTile:
	var t := GearTile.new()
	t.custom_minimum_size = tile_size
	t._show_gear(g, rarity, selected)
	return t


## Any other item: bag things, pets, trinkets, food. `corner` goes in the top right.
static func simple(kind: String, tint: Color, item_name: String, rarity: int, corner: String, tile_size: Vector2, selected: bool) -> GearTile:
	var t := GearTile.new()
	t.custom_minimum_size = tile_size
	t._style(rarity, selected)
	t._kind = kind
	t._tint = tint
	t._text(item_name, Control.PRESET_BOTTOM_WIDE)
	t._text(corner, Control.PRESET_TOP_RIGHT, 18)
	return t


func _show_gear(g: GearData, rarity: int, selected: bool, with_name := true) -> void:
	_style(rarity, selected)
	_kind = KINDS[g.slot]
	_tint = g.color
	_icon = g.icon
	_centered = not with_name
	if with_name:
		_text(g.display_name, Control.PRESET_BOTTOM_WIDE)


func _style(rarity: int, selected: bool) -> void:
	var color := Rarity.color_of(rarity)
	UIKit.style_button(self, color, 16)
	for state in ["normal", "hover", "pressed"]:
		var s := get_theme_stylebox(state) as StyleBoxFlat
		s.bg_color = color.darkened(0.72 if state == "normal" else 0.6)
		s.border_color = Color.WHITE if selected else color
		s.set_border_width_all(4 if selected else 2)


## The small square above a team card that fires a gear ability.
static func ability_button(it: Dictionary) -> GearTile:
	var t := GearTile.new()
	t.custom_minimum_size = Vector2(60, 60)
	t._show_gear(Content.gear[it["id"]], int(it["rarity"]), false, false)
	var g: GearData = Content.gear[it["id"]]
	t.tooltip_text = "%s\n%s" % [g.ability.display_name, g.ability.describe()]
	t._wait_label = UIKit.label("", 24, Color.WHITE, 8)
	t._wait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t._wait_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t._wait_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_child(t._wait_label)
	t._wait_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return t


## Dark with the seconds left, or bright with "TAP" when ready.
func show_wait(seconds: float, alive: bool) -> void:
	var is_ready := seconds <= 0.0 and alive
	self_modulate = Color.WHITE if is_ready else Color(0.35, 0.35, 0.4)
	_wait_label.text = "TAP" if is_ready else str(ceili(seconds))
	_wait_label.add_theme_color_override("font_color", UIKit.GOLD if is_ready else Color.WHITE)


## Small picture in the top left: who wears it.
func add_wearer(data: FighterData) -> void:
	var p := TextureRect.new()
	p.texture = Portraits.of(data)
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size = Vector2(40, 40)
	p.position = Vector2(4, 4)
	add_child(p)


func _text(value: String, where: Control.LayoutPreset, font_size := 14) -> Label:
	var l := UIKit.label(value, font_size, Color.WHITE, 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	l.set_anchors_and_offsets_preset(where, Control.PRESET_MODE_MINSIZE, 5)
	if where == Control.PRESET_TOP_RIGHT:
		l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	return l


func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.5 - (0.0 if _centered else 8.0))
	var r := size.y * (0.36 if _centered else 0.27)
	if _icon:
		draw_texture_rect(_icon, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false)
	else:
		MenuIcon.draw(self, _kind, c, r, _tint)
