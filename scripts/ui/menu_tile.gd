class_name MenuTile
extends Button
## A square menu button: icon on top, name below, and a red dot with a number
## when something is waiting.

var icon_kind := ""
var waiting := 0:
	set(value):
		waiting = value
		queue_redraw()

var _name: Label


static func create(kind: String, text_below: String, color: Color, tile_size := Vector2(104, 88)) -> MenuTile:
	var t := MenuTile.new()
	t.icon_kind = kind
	t.custom_minimum_size = tile_size
	UIKit.style_button(t, color, 18)
	t._name = UIKit.label(text_below, 18, Color.WHITE, 6)
	t._name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t._name.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 4)
	t.add_child(t._name)
	return t


func _draw() -> void:
	var space := size.y - (28.0 if _name.text != "" else 0.0)
	MenuIcon.draw(self, icon_kind, Vector2(size.x * 0.5, space * 0.5 + 3.0), space * 0.34)
	if waiting <= 0:
		return
	var at := Vector2(size.x - 8.0, 8.0)
	draw_circle(at, 14.0, Color(0.95, 0.2, 0.3))
	draw_arc(at, 14.0, 0, TAU, 20, Color.WHITE, 2.0, true)
	var font := get_theme_default_font()
	draw_string(font, at + Vector2(-14, 6), str(waiting) if waiting < 100 else "99", HORIZONTAL_ALIGNMENT_CENTER, 28, 16)
