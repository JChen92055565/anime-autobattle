class_name GoalRow
extends PanelContainer
## One goal with a progress bar and a Claim button.
## Used for achievements and daily quests.

signal claimed

var _heading: Label
var _detail: Label
var _progress: Label
var _bar: ProgressBar
var _button: Button


func _init() -> void:
	add_theme_stylebox_override("panel", UIKit.style(Color(0.1, 0.08, 0.17, 0.95), UIKit.BORDER, 12, 2, 14))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 20)
	add_child(line)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 4)
	line.add_child(left)
	_heading = UIKit.label("", 24, Color.WHITE, 4)
	left.add_child(_heading)
	var detail_line := HBoxContainer.new()
	left.add_child(detail_line)
	_detail = UIKit.label("", 18, Color(1, 1, 1, 0.7), 2)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_line.add_child(_detail)
	_progress = UIKit.label("", 18, Color(1, 1, 1, 0.85), 2)
	detail_line.add_child(_progress)
	_bar = UIKit.bar(UIKit.ACCENT.lightened(0.2), 10)
	left.add_child(_bar)

	_button = UIKit.button("", Color(0.2, 0.6, 0.4), 22)
	_button.custom_minimum_size = Vector2(190, 0)
	_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_button.pressed.connect(func(): claimed.emit())
	line.add_child(_button)


## An empty heading hides that line.
func show_goal(heading: String, detail: String, progress: int, goal: int, gems: int, done: bool) -> void:
	_heading.visible = heading != ""
	_heading.text = heading
	_detail.text = detail
	_progress.text = "%s / %s" % [UIKit.fmt(mini(progress, goal)), UIKit.fmt(goal)]
	_bar.max_value = goal
	_bar.value = mini(progress, goal)
	_button.text = "Claimed" if done else "%d gems" % gems
	_button.disabled = done or progress < goal
	modulate = Color(1, 1, 1, 0.55) if done else Color.WHITE
