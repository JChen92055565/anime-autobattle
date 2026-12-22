class_name DailyPanel
extends Modal
## Daily rewards (a calendar of gifts, one claim a day) and daily quests.
## Everything is built once and only updated, so a click is never lost mid-battle.

var hud
var _days: Array = []
var _claim: Button
var _quest_rows: Array = []
var _bonus_row: GoalRow


func _build() -> void:
	title = "Daily"
	_title_label.text = title
	body.add_child(UIKit.label("Daily rewards", 28, UIKit.GOLD, 6))
	var calendar := HBoxContainer.new()
	calendar.add_theme_constant_override("separation", 10)
	body.add_child(calendar)
	for gift in Content.daily_rewards:
		_days.append(_build_day(calendar, gift))
	_claim = UIKit.button("", Color(0.95, 0.55, 0.2), 26)
	_claim.pressed.connect(_on_claim_daily)
	body.add_child(_claim)

	body.add_child(UIKit.label("Daily quests", 28, UIKit.GOLD, 6))
	for i in Rewards.QUESTS_PER_DAY:
		var row := GoalRow.new()
		row.claimed.connect(func(): _paid(Rewards.claim_quest(i)))
		body.add_child(row)
		_quest_rows.append(row)
	_bonus_row = GoalRow.new()
	_bonus_row.claimed.connect(func(): _paid(Rewards.claim_quest_bonus()))
	body.add_child(_bonus_row)
	Rewards.changed.connect(refresh)


func _build_day(parent: Control, gift: DailyRewardData) -> Dictionary:
	var card := UIKit.panel(Color(0.1, 0.08, 0.17, 0.95), UIKit.BORDER, 12)
	card.custom_minimum_size = Vector2(160, 150)
	var box := VBoxContainer.new()
	card.add_child(box)
	box.add_child(UIKit.label("Day %d" % gift.day, 22, Color.WHITE, 4))
	var items := UIKit.label("", 18, Color(0.75, 0.9, 1.0), 2)
	items.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(items)
	var status := UIKit.label("", 16, Color(1, 1, 1, 0.7), 2)
	box.add_child(status)
	parent.add_child(card)
	return {"card": card, "items": items, "status": status}


func refresh() -> void:
	if not visible:
		return
	_refresh_calendar()
	for i in _quest_rows.size():
		var row: GoalRow = _quest_rows[i]
		row.visible = i < Rewards.quests.size()
		if row.visible:
			var q := Rewards.quest_data(i)
			var done: bool = Rewards.quests[i]["claimed"]
			row.show_goal("", Rewards.quest_text(i), q.goal if done else Rewards.quest_progress(i), q.goal, q.gems, done)
	_bonus_row.show_goal("", "Bonus: claim all of today's quests", Rewards.quests_claimed(), Rewards.quests.size(), Rewards.QUEST_BONUS_GEMS, Rewards.quest_bonus_claimed)


func _refresh_calendar() -> void:
	var ready := Rewards.daily_ready()
	var next := Rewards.daily_index()
	# Right after the last day is claimed, show a full calendar until tomorrow.
	if not ready and next == 0 and Rewards.daily_claims > 0:
		next = _days.size()
	for i in _days.size():
		var d: Dictionary = _days[i]
		(d["items"] as Label).text = "\n".join(Rewards.gift_lines(Content.daily_rewards[i]))
		var is_next := i == next
		(d["status"] as Label).text = "Claimed" if i < next else (("Today" if ready else "Tomorrow") if is_next else "")
		var border := UIKit.GOLD if is_next and ready else UIKit.BORDER
		(d["card"] as PanelContainer).add_theme_stylebox_override("panel", UIKit.style(Color(0.1, 0.08, 0.17, 0.95), border, 12, 3, 12))
		(d["card"] as Control).modulate = Color(1, 1, 1, 0.45) if i < next else Color.WHITE
	_claim.disabled = not ready
	_claim.text = "Claim day %d" % (next + 1) if ready else "Come back tomorrow"


func _on_claim_daily() -> void:
	var text := Rewards.claim_daily()
	if text != "":
		Sfx.play("coin")
		hud.toast("Daily reward: %s" % text, UIKit.GOLD)


func _paid(gems: int) -> void:
	if gems > 0:
		Sfx.play("coin")
