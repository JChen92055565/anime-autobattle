class_name StarRow
extends Control
## Small drawn stars, the earned ones in gold.

var earned := 0
var total := 3
var _r := 9.0


static func create(earned_stars: int, total_stars := 3, radius := 9.0) -> StarRow:
	var row := StarRow.new()
	row.earned = earned_stars
	row.total = total_stars
	row._r = radius
	row.custom_minimum_size = Vector2(radius * 2.4 * total_stars, radius * 2.2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row


func _draw() -> void:
	for i in total:
		var center := Vector2(_r * (1.2 + 2.4 * i), size.y * 0.5)
		var points := PackedVector2Array()
		for p in 10:
			var reach := _r if p % 2 == 0 else _r * 0.45
			points.append(center + Vector2.UP.rotated(TAU * p / 10.0) * reach)
		draw_colored_polygon(points, UIKit.GOLD if i < earned else Color(1, 1, 1, 0.18))
