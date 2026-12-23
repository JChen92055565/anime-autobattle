class_name AutoSalvagePanel
extends Modal
## A box for every rarity and grade of gear. New drops in a box marked "Salvage"
## turn into gold, ore and gems on the spot.

var _grid: GridContainer


func _build() -> void:
	title = "Auto salvage"
	_title_label.text = title
	body.add_child(UIKit.label("Click a box to change it. New gear in a \"Salvage\" box is salvaged the moment it drops.\nThe grade is how good its stats rolled: S is the best. Crafted and Secret gear is always kept.", 20, Color(1, 1, 1, 0.8), 3))
	_grid = GridContainer.new()
	_grid.columns = Game.GRADES.size() + 1
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	body.add_child(_grid)
	var off := UIKit.button("Keep everything", Color(0.4, 0.4, 0.5), 22)
	off.pressed.connect(func(): Game.set_setting("auto_salvage", []))
	body.add_child(off)
	Game.settings_changed.connect(refresh)


func refresh() -> void:
	if not visible:
		return
	clear(_grid)
	_grid.add_child(UIKit.label("", 20))
	for g in Game.GRADES.size():
		var l := UIKit.label(Game.GRADES[g], 28, GearTab.GRADE_COLORS[g], 5)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_grid.add_child(l)
	for r in Game.GEAR_TOP_RARITY + 1:
		_grid.add_child(UIKit.label(Rarity.name_of(r), 24, Rarity.color_of(r).lightened(0.2), 5))
		for g in Game.GRADES.size():
			var on := Game.salvage_box_on(r, g)
			var b := UIKit.button("Salvage" if on else "Keep", Color(0.75, 0.25, 0.3) if on else Color(0.3, 0.65, 0.4), 20)
			b.custom_minimum_size = Vector2(140, 0)
			b.pressed.connect(func(): Game.toggle_salvage_box(r, g))
			_grid.add_child(b)
