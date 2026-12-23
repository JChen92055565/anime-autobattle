class_name GearTile
extends Button
## A square for one piece of gear: icon, rarity colour, name and upgrade level.

var _kind := ""
var _tint := Color.WHITE
var _icon: Texture2D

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
	if Game.plus_of(it) > 0:
		t._text("+%d" % Game.plus_of(it), Control.PRESET_TOP_RIGHT, 18)
	t.tooltip_text = Game.item_name(it)
	return t


## A piece that can be crafted.
static func preview(g: GearData, rarity: int, tile_size: Vector2, selected: bool) -> GearTile:
	var t := GearTile.new()
	t.custom_minimum_size = tile_size
	t._show_gear(g, rarity, selected)
	return t


func _show_gear(g: GearData, rarity: int, selected: bool) -> void:
	var color := Rarity.color_of(rarity)
	UIKit.style_button(self, color, 16)
	for state in ["normal", "hover", "pressed"]:
		var s := get_theme_stylebox(state) as StyleBoxFlat
		s.bg_color = color.darkened(0.72 if state == "normal" else 0.6)
		s.border_color = Color.WHITE if selected else color
		s.set_border_width_all(4 if selected else 2)
	_kind = KINDS[g.slot]
	_tint = g.color
	_icon = g.icon
	_text(g.display_name, Control.PRESET_BOTTOM_WIDE)


## Small picture in the top left: who wears it.
func add_wearer(data: FighterData) -> void:
	var p := TextureRect.new()
	p.texture = Portraits.of(data)
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size = Vector2(40, 40)
	p.position = Vector2(4, 4)
	add_child(p)


func _text(value: String, where: Control.LayoutPreset, font_size := 14) -> void:
	var l := UIKit.label(value, font_size, Color.WHITE, 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	l.set_anchors_and_offsets_preset(where, Control.PRESET_MODE_MINSIZE, 5)


func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.5 - 8.0)
	var r := size.y * 0.27
	if _icon:
		draw_texture_rect(_icon, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false)
	else:
		MenuIcon.draw(self, _kind, c, r, _tint)
