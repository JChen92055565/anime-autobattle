class_name AchievementsPanel
extends Modal
## Lifetime goals that pay gems, one row per achievement showing its current tier.
## Rows are built once and only updated, so a click is never lost mid-battle.

var _summary: Label
var _rows: Array = []


func _build() -> void:
	title = "Achievements"
	_title_label.text = title
	_summary = UIKit.label("", 22, UIKit.GOLD, 4)
	body.add_child(_summary)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1080, 640)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	for a in Content.achievements:
		var row := GoalRow.new()
		row.claimed.connect(func():
			if Rewards.claim_achievement(a) > 0:
				Sfx.play("coin"))
		list.add_child(row)
		_rows.append(row)
	Rewards.changed.connect(refresh)


func refresh() -> void:
	if not visible:
		return
	var claimed := 0
	var total := 0
	for i in _rows.size():
		var a: AchievementData = Content.achievements[i]
		claimed += Rewards.tier_of(a)
		total += a.goals.size()
		_refresh_row(_rows[i], a)
	_summary.text = "Claimed %d / %d" % [claimed, total]


func _refresh_row(row: GoalRow, a: AchievementData) -> void:
	var done := Rewards.achievement_done(a)
	var tier := mini(Rewards.tier_of(a), a.goals.size() - 1)  # finished ones keep showing the last tier
	var goal: int = a.goals[tier]
	var heading := "%s  %d/%d" % [a.display_name, tier + 1, a.goals.size()]
	row.show_goal(heading, a.description.replace("%s", UIKit.fmt(goal)), Rewards.value(a.counter), goal, a.gems[tier], done)
