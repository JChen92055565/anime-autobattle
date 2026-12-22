class_name StatsPanel
extends VBoxContainer
## Battle Stats, top right: a bar per team member for damage dealt, taken,
## healed or shielded. Stays open beside the fight; the button folds it away.

const KIND_NAMES := {"dealt": "Dealt", "taken": "Taken", "healed": "Healed", "shielded": "Shielded"}
const KIND_COLORS := {
	"dealt": Color(1.0, 0.5, 0.3), "taken": Color(0.85, 0.35, 0.5),
	"healed": Color(0.35, 0.85, 0.5), "shielded": Color(0.4, 0.7, 1.0),
}
## Seconds between redraws.
const REFRESH_EVERY := 0.25
const WIDTH := 400.0

var battle: Battle
var _kind := "dealt"
var _this_wave := false
var _panel: PanelContainer
var _toggle: Button
var _scope: Button
var _tabs := {}
var _rows: Array = []
var _wait := 0.0


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toggle = UIKit.button("", Color(0.3, 0.45, 0.6), 20)
	_toggle.size_flags_horizontal = Control.SIZE_SHRINK_END
	_toggle.pressed.connect(func(): Game.set_setting("show_stats", not _is_open()))
	add_child(_toggle)

	_panel = UIKit.panel(Color(0.07, 0.05, 0.13, 0.82), UIKit.BORDER, 14)
	_panel.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	box.add_child(tab_row)
	for kind in BattleStats.KINDS:
		var b := _small_button(KIND_NAMES[kind], KIND_COLORS[kind])
		b.pressed.connect(func():
			_kind = kind
			refresh())
		tab_row.add_child(b)
		_tabs[kind] = b
	for slot in Game.TEAM_SIZE:
		_rows.append(_build_row(box))
	_scope = _small_button("", Color(0.4, 0.4, 0.5))
	_scope.pressed.connect(func():
		_this_wave = not _this_wave
		refresh())
	box.add_child(_scope)

	Game.settings_changed.connect(refresh)
	refresh()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and _is_open():
		_wait = REFRESH_EVERY
		refresh()


func _is_open() -> bool:
	return bool(Game.settings.get("show_stats", true))


func _small_button(text: String, color: Color) -> Button:
	var b := UIKit.button(text, color, 16)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state in ["normal", "hover", "pressed"]:
		var s := b.get_theme_stylebox(state) as StyleBoxFlat
		s.set_content_margin_all(6)
	return b


func _build_row(box: VBoxContainer) -> Dictionary:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	var line := HBoxContainer.new()
	var name_label := UIKit.label("", 18, Color.WHITE, 4)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var value_label := UIKit.label("", 18, Color.WHITE, 4)
	line.add_child(name_label)
	line.add_child(value_label)
	row.add_child(line)
	var bar := UIKit.bar(Color.WHITE, 8)
	row.add_child(bar)
	box.add_child(row)
	return {"row": row, "name": name_label, "value": value_label, "bar": bar}


func refresh() -> void:
	_panel.visible = _is_open()
	_toggle.text = "Hide Stats" if _is_open() else "Battle Stats"
	if battle == null or not _is_open():
		return
	_scope.text = "Showing: this wave" if _this_wave else "Showing: since the team changed"
	for kind in _tabs:
		(_tabs[kind] as Button).modulate = Color.WHITE if kind == _kind else Color(1, 1, 1, 0.5)

	var entries := Game.team_entries()
	var values: Array = []
	var sum := 0.0
	var best := 0.0
	for e in entries:
		var v: float = battle.stats.value(e["uid"], _kind, _this_wave) if e != null else 0.0
		values.append(v)
		sum += v
		best = maxf(best, v)
	for slot in _rows.size():
		var r: Dictionary = _rows[slot]
		var e = entries[slot]
		(r["row"] as Control).visible = e != null
		if e == null:
			continue
		var data := Game.get_data(e["id"])
		var v: float = values[slot]
		(r["name"] as Label).text = data.display_name
		(r["name"] as Label).add_theme_color_override("font_color", Rarity.color_of(data.rarity).lightened(0.3))
		(r["value"] as Label).text = "%s   %d%%" % [UIKit.fmt(int(v)), roundi(100.0 * v / sum) if sum > 0.0 else 0]
		var bar: ProgressBar = r["bar"]
		bar.max_value = maxf(best, 1.0)
		bar.value = v
		(bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = KIND_COLORS[_kind]
