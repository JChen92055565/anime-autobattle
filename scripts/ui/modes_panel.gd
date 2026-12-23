class_name ModesPanel
extends Modal
## Pick what to fight: story, challenge tower, daily boss or Boss Rush, next to the normal waves.
## Also lists the modes that are only planned.

## Placeholders: shown with a disabled button until they are built.
const PLANNED := [
	["World Boss", "One boss for all players together. Needs online play and player data to set its health."],
	["Steam Rankings", "Compare your records with friends and the world. Your records are already kept."],
]

var battle: Battle
var story_panel: StoryPanel
var _story_info: Label
var _story_btn: Button
var _tower_info: Label
var _tower_btn: Button
var _boss_info: Label
var _boss_btn: Button
var _rush_info: Label
var _rush_btn: Button
var _records: Label
var _drops: Label


func _build() -> void:
	title = "Modes"
	_title_label.text = title
	_build_story_strip()
	var top := _row()
	var tower := _card(top, "Challenge Tower", Color(0.55, 0.45, 1.0))
	_tower_info = tower["info"]
	_tower_btn = tower["button"]
	_tower_btn.pressed.connect(_start.bind(Battle.Mode.TOWER))
	var boss := _card(top, "Daily Boss", Color(1.0, 0.5, 0.25))
	_boss_info = boss["info"]
	_boss_btn = boss["button"]
	_boss_btn.pressed.connect(_start.bind(Battle.Mode.DAILY_BOSS))
	var rush := _card(top, "Boss Rush", Color(0.9, 0.2, 0.3))
	_rush_info = rush["info"]
	_rush_btn = rush["button"]
	_rush_btn.pressed.connect(_start.bind(Battle.Mode.BOSS_RUSH))

	var planned := _row()
	for p in PLANNED:
		var c := _card(planned, p[0], Color(0.4, 0.4, 0.5), 667)
		(c["info"] as Label).text = p[1]
		(c["button"] as Button).text = "Coming later"
		(c["button"] as Button).disabled = true

	_records = UIKit.label("", 20, UIKit.GOLD, 4)
	body.add_child(_records)
	_drops = UIKit.label("", 20, Color(0.6, 1.0, 0.9), 4)
	body.add_child(_drops)
	Modes.changed.connect(refresh)


## Wide strip on top: how far the story is, and a button to the story menu.
func _build_story_strip() -> void:
	var strip := UIKit.panel(Color(0.1, 0.08, 0.17, 0.95), Color(UIKit.GOLD, 0.6), 14)
	body.add_child(strip)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 24)
	strip.add_child(line)
	line.add_child(UIKit.label("Story", 28, UIKit.GOLD, 6))
	_story_info = UIKit.label("", 19, Color(1, 1, 1, 0.8), 2)
	_story_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_story_info)
	_story_btn = UIKit.button("Continue", Color(0.8, 0.6, 0.2), 24)
	_story_btn.pressed.connect(_open_story)
	line.add_child(_story_btn)


func _open_story() -> void:
	close_panel()
	story_panel.open_panel()


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	body.add_child(row)
	return row


func _card(parent: Control, heading: String, color: Color, width := 440) -> Dictionary:
	var card := UIKit.panel(Color(0.1, 0.08, 0.17, 0.95), Color(color, 0.6), 18)
	card.custom_minimum_size = Vector2(width, 0)
	parent.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	box.add_child(UIKit.label(heading, 28, color.lightened(0.3), 6))
	var info := UIKit.label("", 19, Color(1, 1, 1, 0.8), 2)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(info)
	var button := UIKit.button("", color, 24)
	box.add_child(button)
	return {"info": info, "button": button}


func refresh() -> void:
	if not visible:
		return
	Modes.check_boss_day()
	_refresh_story()
	_refresh_tower()
	_refresh_boss()
	_refresh_rush()
	_records.text = "Your records:   Wave %d    Tower floor %d    Daily boss %s damage    Boss Rush rank %d" % [Game.best_wave, Modes.tower_floor - 1, UIKit.fmt(Modes.boss_record), Modes.rush_rank - 1]
	_drops.text = "Bosses can drop %s gear. Guaranteed within %d more boss wins." % [Rarity.name_of(Game.GEAR_TOP_RARITY), Game.TOP_DROP_PITY - Modes.boss_wins_without_top]


func _refresh_story() -> void:
	_story_btn.disabled = Content.chapters.is_empty()
	if _story_btn.disabled:
		return
	var at := Story.next_to_beat()
	_story_info.text = "Chapters of stages with their own drops, in four difficulties. Next: %s  %s" % [Story.stage_label(at[0], at[1], at[2]), Story.stage_data(at[1], at[2]).display_name]


func _refresh_tower() -> void:
	var level := Modes.tower_floor
	var open := Modes.tower_unlocked()
	_tower_info.text = "Floors that keep getting harder, with better and better prizes. Each floor pays once. Losing costs nothing.\n\nFloor %d prize: %s\n%s" % [
		level, _gift_text(Modes.tower_gift(level)), _next_big_prize(level)]
	_tower_btn.disabled = not open
	_tower_btn.text = "Climb floor %d" % level if open else "Reach wave %d to unlock" % Modes.TOWER_UNLOCK_WAVE


func _next_big_prize(level: int) -> String:
	var next := (int(level / 10.0) + 1) * 10
	return "Floor %d prize: %s" % [next, _gift_text(Modes.tower_gift(next))]


func _refresh_boss() -> void:
	var lines: Array[String] = []
	for i in Modes.DAILY_BOSS_GOALS.size():
		var done := "   (done)" if i < Modes.boss_goals_paid else ""
		lines.append("%s damage: %s%s" % [UIKit.fmt(Modes.boss_goal(i)), _gift_text(Modes.boss_gift(i)), done])
	_boss_info.text = "%s. Do as much damage as you can in %d seconds. Try as often as you like; each goal pays once a day.\n\n%s\n\nBest today: %s" % [
		Modes.daily_boss_world().boss.display_name, int(Modes.DAILY_BOSS_SECONDS), "\n".join(lines), UIKit.fmt(Modes.boss_today)]
	var open := Modes.daily_boss_unlocked()
	_boss_btn.disabled = not open
	_boss_btn.text = "Fight" if open else "Reach wave %d to unlock" % Modes.DAILY_BOSS_UNLOCK_WAVE


func _refresh_rush() -> void:
	_rush_info.text = "The hardest fight in the game. %d bosses in a row, only a %d%% heal in between, and the fallen stay down. Bosses that live too long get angrier.\n\nPays Forge Cores for upgrading Legendary and better gear. You keep what you earn even if you lose.\n\nClearing rank %d: +%d cores and Legendary+ gear\nYou have: %d cores" % [
		Modes.RUSH_BOSSES, int(Modes.RUSH_HEAL * 100.0), Modes.rush_rank, Modes.rush_clear_cores(Modes.rush_rank), Game.forge_cores]
	var open := Modes.rush_unlocked()
	_rush_btn.disabled = not open
	_rush_btn.text = "Start rank %d" % Modes.rush_rank if open else "Reach wave %d to unlock" % Modes.RUSH_UNLOCK_WAVE


func _gift_text(gift: GiftData) -> String:
	return ", ".join(Rewards.gift_lines(gift))


func _start(mode: Battle.Mode) -> void:
	close_panel()
	battle.start_mode(mode)
