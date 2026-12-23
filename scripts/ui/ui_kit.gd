class_name UIKit
## Small helpers for building styled UI from code.

const BG := Color(0.07, 0.05, 0.13, 0.9)
const BORDER := Color(1, 1, 1, 0.12)
const ACCENT := Color(0.5, 0.38, 1.0)
const GOLD := Color(1.0, 0.82, 0.3)


static func style(bg := BG, border := BORDER, radius := 14, border_w := 2, pad := 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	return s


static func panel(bg := BG, border := BORDER, pad := 16) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style(bg, border, 14, 2, pad))
	return p


static func label(text: String, size := 24, color := Color.WHITE, outline := 6) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0.03, 0.01, 0.06))
	return l


static func button(text: String, color := ACCENT, size := 26) -> Button:
	var b := Button.new()
	b.text = text
	style_button(b, color, size)
	return b


## Gives any button this game's look.
static func style_button(b: Button, color: Color, size := 26) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.4))
	var normal := style(color.darkened(0.35), color.lightened(0.2), 12, 2, 12)
	normal.content_margin_left = 22
	normal.content_margin_right = 22
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = color.darkened(0.1)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = color.darkened(0.55)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.2, 0.2, 0.25, 0.8)
	disabled.border_color = Color(1, 1, 1, 0.1)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)


## A thin rounded progress bar without a number on it.
static func bar(color: Color, height := 10.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	b.add_theme_stylebox_override("background", style(Color(0, 0, 0, 0.6), Color.TRANSPARENT, 4, 0, 0))
	b.add_theme_stylebox_override("fill", style(color, Color.TRANSPARENT, 4, 0, 0))
	return b


## Pins a control to an anchor point (0..1 on each axis) with a pixel offset.
## It grows away from the screen edge it is pinned to.
static func place(c: Control, ax: float, ay: float, ox := 0.0, oy := 0.0) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = ox
	c.offset_right = ox
	c.offset_top = oy
	c.offset_bottom = oy
	c.grow_horizontal = _grow(ax)
	c.grow_vertical = _grow(ay)


static func _grow(a: float) -> Control.GrowDirection:
	if a >= 1.0:
		return Control.GROW_DIRECTION_BEGIN
	if a <= 0.0:
		return Control.GROW_DIRECTION_END
	return Control.GROW_DIRECTION_BOTH


## 12345 -> "12.3K", 1234567 -> "1.23M"
static func short(n: int) -> String:
	var units := ["", "K", "M", "B", "T", "Qa", "Qi"]
	var value := float(absi(n))
	var unit := 0
	while value >= 1000.0 and unit < units.size() - 1:
		value /= 1000.0
		unit += 1
	if unit == 0:
		return str(n)
	# Cut, not rounded, so 999,999 shows as 999K and never as 1000K.
	var decimals := 2 if value < 10.0 else (1 if value < 100.0 else 0)
	var step := pow(10.0, decimals)
	return ("-" if n < 0 else "") + String.num(floorf(value * step) / step, decimals) + units[unit]


## 1234567 -> "1,234,567"
static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
