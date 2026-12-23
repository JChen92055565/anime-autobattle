class_name MenuIcon
## Simple drawn icons for menu tiles and gear, until there is real icon art.
## Call MenuIcon.draw(...) from a Control's _draw().

const LINE := Color(0.05, 0.02, 0.1)


## c: centre, r: half the icon's size in pixels.
static func draw(on: CanvasItem, kind: String, c: Vector2, r: float, color := Color.WHITE) -> void:
	match kind:
		"play":  # crossed swords
			_sword(on, c, r, color, 1.0)
			_sword(on, c, r, color, -1.0)
		"weapon": _sword(on, c, r * 1.1, color, 1.0)
		"armor":
			_shape(on, c, r, color, [[-0.8, -0.7], [-0.3, -0.85], [0, -0.55], [0.3, -0.85], [0.8, -0.7], [0.6, 0.1], [0.55, 0.85], [-0.55, 0.85], [-0.6, 0.1]])
		"charm":
			on.draw_arc(c + Vector2(0, -r * 0.35), r * 0.5, PI, TAU, 16, color, r * 0.14)
			_ball(on, c + Vector2(0, r * 0.3), r * 0.5, color)
		"heroes":
			_person(on, c + Vector2(r * 0.4, -r * 0.1), r * 0.75, color.darkened(0.25))
			_person(on, c + Vector2(-r * 0.25, 0), r * 0.95, color)
		"bag":
			on.draw_arc(c + Vector2(0, -r * 0.4), r * 0.35, PI, TAU, 16, color, r * 0.16)
			_shape(on, c, r, color, [[-0.6, -0.4], [0.6, -0.4], [0.85, 0.85], [-0.85, 0.85]])
			on.draw_line(c + Vector2(-r * 0.7, r * 0.15), c + Vector2(r * 0.7, r * 0.15), LINE, r * 0.1)
		"pets":  # egg
			var egg: Array = []
			for i in 24:
				var a := TAU * i / 24.0
				egg.append([cos(a) * (0.62 + 0.1 * sin(a)), sin(a) * 0.85])
			_shape(on, c, r, color, egg)
			for p in [Vector2(-0.2, -0.2), Vector2(0.25, 0.1), Vector2(-0.15, 0.4)]:
				on.draw_circle(c + p * r, r * 0.12, color.darkened(0.45))
		"trips":  # flag on a hill
			_shape(on, c, r, color.darkened(0.3), [[-0.9, 0.85], [-0.1, 0.15], [0.9, 0.85]])
			on.draw_line(c + Vector2(-r * 0.1, r * 0.3), c + Vector2(-r * 0.1, -r * 0.9), color, r * 0.12)
			_shape(on, c, r, color, [[-0.1, -0.9], [0.75, -0.6], [-0.1, -0.25]])
		"index":  # open book
			_shape(on, c, r, color, [[0, -0.45], [-0.9, -0.65], [-0.9, 0.55], [0, 0.75]])
			_shape(on, c, r, color.darkened(0.15), [[0, -0.45], [0.9, -0.65], [0.9, 0.55], [0, 0.75]])
		"shop":  # price tag
			_shape(on, c, r, color, [[-0.85, -0.1], [-0.2, -0.75], [0.85, -0.75], [0.85, 0.3], [0.1, 0.95]])
			on.draw_circle(c + Vector2(0.5, -0.42) * r, r * 0.14, LINE)
		"scroll":
			_shape(on, c, r, color, [[-0.6, -0.65], [0.6, -0.65], [0.6, 0.65], [-0.6, 0.65]])
			for y in [-0.7, 0.7]:
				on.draw_line(c + Vector2(-0.8, y) * r, c + Vector2(0.8, y) * r, color.darkened(0.4), r * 0.3)
			for y in [-0.25, 0.05, 0.35]:
				on.draw_line(c + Vector2(-0.4, y) * r, c + Vector2(0.4, y) * r, color.darkened(0.5), r * 0.09)
		"ore":
			_shape(on, c, r, color, [[-0.8, 0.1], [-0.45, -0.7], [0.3, -0.8], [0.85, -0.1], [0.5, 0.75], [-0.4, 0.8]])
			_shape(on, c, r, color.lightened(0.4), [[-0.3, -0.35], [0.2, -0.45], [0.35, 0.1], [-0.1, 0.3]])
		"token":  # coin with a gem
			_ball(on, c, r * 0.85, color)
			on.draw_arc(c, r * 0.6, 0, TAU, 24, color.lightened(0.5), r * 0.08, true)
			_shape(on, c, r * 0.45, color.lightened(0.6), [[0, -0.9], [0.65, 0], [0, 0.9], [-0.65, 0]])
		"core":  # glowing cube corner
			_shape(on, c, r, color, [[0, -0.85], [0.75, -0.42], [0.75, 0.42], [0, 0.85], [-0.75, 0.42], [-0.75, -0.42]])
			_ball(on, c, r * 0.35, color.lightened(0.7))
		"food":  # steaming bowl
			_shape(on, c, r, color, [[-0.85, 0.0], [0.85, 0.0], [0.5, 0.75], [-0.5, 0.75]])
			for x in [-0.35, 0.0, 0.35]:
				on.draw_line(c + Vector2(x, -0.2) * r, c + Vector2(x + 0.1, -0.75) * r, Color(1, 1, 1, 0.6), r * 0.09, true)
		"pet":  # round face with ears
			for side in [-1.0, 1.0]:
				_shape(on, c, r, color.darkened(0.2), [[0.25 * side, -0.4], [0.75 * side, -0.95], [0.75 * side, -0.1]])
			_ball(on, c + Vector2(0, 0.1) * r, r * 0.75, color)
			for side in [-1.0, 1.0]:
				on.draw_circle(c + Vector2(0.27 * side, 0.1) * r, r * 0.12, LINE)
		"trinket":  # ribbon with a gem
			_shape(on, c, r, color.darkened(0.25), [[0, 0], [-0.85, -0.55], [-0.85, 0.55]])
			_shape(on, c, r, color.darkened(0.25), [[0, 0], [0.85, -0.55], [0.85, 0.55]])
			_ball(on, c, r * 0.38, color.lightened(0.2))
		"daily":  # present
			_shape(on, c, r, color, [[-0.75, -0.1], [0.75, -0.1], [0.75, 0.85], [-0.75, 0.85]])
			_shape(on, c, r, color.lightened(0.3), [[-0.9, -0.45], [0.9, -0.45], [0.9, -0.05], [-0.9, -0.05]])
			on.draw_line(c + Vector2(0, -r * 0.45), c + Vector2(0, r * 0.85), LINE, r * 0.14)
			on.draw_arc(c + Vector2(-r * 0.25, -r * 0.65), r * 0.22, 0, TAU, 14, color, r * 0.1)
			on.draw_arc(c + Vector2(r * 0.25, -r * 0.65), r * 0.22, 0, TAU, 14, color, r * 0.1)
		"goals":  # trophy
			on.draw_arc(c + Vector2(0, -r * 0.4), r * 0.75, 0, PI, 20, color, r * 0.12)
			_shape(on, c, r, color, [[-0.55, -0.85], [0.55, -0.85], [0.4, 0.0], [0.1, 0.25], [0.1, 0.55], [0.45, 0.85], [-0.45, 0.85], [-0.1, 0.55], [-0.1, 0.25], [-0.4, 0.0]])
		"settings":  # gear wheel
			for i in 8:
				var dir := Vector2.from_angle(TAU * i / 8.0)
				on.draw_line(c + dir * r * 0.5, c + dir * r * 0.9, color, r * 0.28)
			on.draw_circle(c, r * 0.65, color)
			on.draw_circle(c, r * 0.27, LINE)
		"summon":  # star in a ring
			on.draw_arc(c, r * 0.88, 0, TAU, 32, color, r * 0.12)
			var star: Array = []
			for i in 8:
				var p := Vector2.from_angle(TAU * i / 8.0 - PI / 2.0) * (0.7 if i % 2 == 0 else 0.22)
				star.append([p.x, p.y])
			_shape(on, c, r, color, star)


static func _shape(on: CanvasItem, c: Vector2, r: float, color: Color, points: Array) -> void:
	var out := PackedVector2Array()
	for p in points:
		out.append(c + Vector2(p[0], p[1]) * r)
	on.draw_colored_polygon(out, color)
	out.append(out[0])
	on.draw_polyline(out, LINE, maxf(1.5, r * 0.08), true)


static func _ball(on: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	on.draw_circle(c, r, color)
	on.draw_circle(c + Vector2(-r, -r) * 0.3, r * 0.25, color.lightened(0.6))
	on.draw_arc(c, r, 0, TAU, 24, LINE, maxf(1.5, r * 0.12), true)


static func _person(on: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	_shape(on, c, r, color, [[-0.7, 0.9], [-0.55, 0.25], [-0.2, 0.05], [0.2, 0.05], [0.55, 0.25], [0.7, 0.9]])
	_ball(on, c + Vector2(0, -r * 0.4), r * 0.45, color)


## side 1: point at the top right, -1: point at the top left.
static func _sword(on: CanvasItem, c: Vector2, r: float, color: Color, side: float) -> void:
	var points: Array = []
	for p in [[0.8, -0.85], [0.85, -0.55], [-0.25, 0.45], [-0.45, 0.25]]:
		points.append([p[0] * side, p[1]])
	_shape(on, c, r, color, points)
	var gold := Color(1.0, 0.78, 0.3)
	on.draw_line(c + Vector2(-0.65 * side, 0.1) * r, c + Vector2(-0.1 * side, 0.65) * r, gold, r * 0.16)
	on.draw_line(c + Vector2(-0.4 * side, 0.4) * r, c + Vector2(-0.8 * side, 0.8) * r, gold.darkened(0.3), r * 0.18)
