class_name SigilIcon
extends Control
## Drawn badge for a sigil, until there is real art. Rarer ones have more points.

var _sigil: SigilData


static func create(s: SigilData, icon_size: float) -> SigilIcon:
	var icon := SigilIcon.new()
	icon._sigil = s
	icon.custom_minimum_size = Vector2(icon_size, icon_size)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func _draw() -> void:
	draw_badge(self, size * 0.5, minf(size.x, size.y) * 0.48, _sigil)


static func draw_badge(on: CanvasItem, c: Vector2, r: float, s: SigilData) -> void:
	if s == null:
		on.draw_arc(c, r * 0.8, 0, TAU, 6, Color(1, 1, 1, 0.25), r * 0.08, true)
		return
	var points := PackedVector2Array()
	var spikes := 5 + s.rarity * 2
	for i in spikes * 2:
		points.append(c + Vector2.from_angle(TAU * i / (spikes * 2.0) - PI / 2.0) * r * (1.0 if i % 2 == 0 else 0.76))
	on.draw_colored_polygon(points, Rarity.color_of(s.rarity).darkened(0.1))
	on.draw_circle(c, r * 0.64, Color(0.08, 0.05, 0.14))
	var gem := PackedVector2Array([c + Vector2(0, -0.45) * r, c + Vector2(0.34, 0) * r, c + Vector2(0, 0.45) * r, c + Vector2(-0.34, 0) * r])
	on.draw_colored_polygon(gem, s.color)
	on.draw_line(gem[0], gem[2], s.color.lightened(0.5), r * 0.06, true)
