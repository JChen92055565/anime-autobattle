class_name StoryPanel
extends Modal
## The story menu. Top to bottom: worlds and chapters, the chapter's place with the
## difficulties, its five stages, and the chosen stage with its drops and Fight button.

const WIDTH := 1360.0

var battle: Battle
## The stage being looked at. Fight copies it into Story.
var _difficulty := 0
var _chapter := 0
var _stage := 0
## Which gear's odds are shown, -1 for none.
var _shown_gear := -1

var _worlds: VBoxContainer
var _chapters: HBoxContainer
var _banner: PanelContainer
var _stages: HBoxContainer
var _details: HBoxContainer


func _build() -> void:
	title = "Story"
	_title_label.text = title
	body.custom_minimum_size = Vector2(WIDTH, 0)
	var top := _row(body)
	_worlds = VBoxContainer.new()
	_worlds.add_theme_constant_override("separation", 8)
	top.add_child(_worlds)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	top.add_child(scroll)
	_chapters = _row(scroll)
	_banner = PanelContainer.new()
	_banner.custom_minimum_size = Vector2(0, 190)
	body.add_child(_banner)
	_stages = _row(body)
	_details = _row(body)
	Story.changed.connect(refresh)


## Opens on the first stage that isn't beaten yet.
func open_panel() -> void:
	var at := Story.next_to_beat()
	_look_at(at[0], at[1], at[2])
	super.open_panel()


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	return row


func _look_at(d: int, c: int, s: int) -> void:
	_difficulty = d
	_chapter = c
	_stage = s
	_shown_gear = -1
	refresh()


func refresh() -> void:
	if not visible or Content.chapters.is_empty():
		return
	for part in [_worlds, _chapters, _banner, _stages, _details]:
		clear(part)
	_show_worlds()
	_show_chapters()
	_show_banner()
	for s in Story.chapter_data(_chapter).stages.size():
		_stages.add_child(_stage_tile(s))
	_details.add_child(_info_box())
	_details.add_child(_drops_box())
	_details.add_child(_fight_box())


# --- Worlds and chapters --------------------------------------------------------------

func _show_worlds() -> void:
	var current := Story.chapter_data(_chapter).story_world
	var last := 0
	for c in Content.chapters.size():
		var w := Story.chapter_data(c).story_world
		if w <= last:
			continue
		last = w
		var b := UIKit.button("World %d" % w, UIKit.GOLD if w == current else UIKit.ACCENT, 20)
		b.pressed.connect(_look_at.bind(_difficulty, c, 0))
		_worlds.add_child(b)
	# Placeholder until the next world has chapters.
	var later := UIKit.button("World %d" % (last + 1), Color.GRAY, 20)
	later.disabled = true
	later.tooltip_text = "Coming later"
	_worlds.add_child(later)


func _show_chapters() -> void:
	for c in Content.chapters.size():
		var data := Story.chapter_data(c)
		if data.story_world != Story.chapter_data(_chapter).story_world:
			continue
		var b := _tile(Vector2(292, 0), data.place.sky_horizon.darkened(0.35), c == _chapter)
		b.pressed.connect(_look_at.bind(_difficulty, c, 0))
		var box := _tile_box(b)
		box.add_child(UIKit.label("Chapter %d" % (c + 1), 17, Color(1, 1, 1, 0.8), 4))
		box.add_child(UIKit.label(data.display_name, 24, Color.WHITE, 6))
		var line := _row(box)
		line.add_child(StarRow.create(1, 1))
		line.add_child(UIKit.label("%d / %d" % [Story.chapter_stars(_difficulty, c), Story.chapter_max_stars(c)], 18, UIKit.GOLD, 4))
		_chapters.add_child(b)


## The chapter's place in its own sky colours, its enemies, and the difficulties.
func _show_banner() -> void:
	var data := Story.chapter_data(_chapter)
	_banner.add_theme_stylebox_override("panel", _sky(data.place))
	var line := _row(_banner)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	line.add_child(left)
	left.add_child(UIKit.label("Chapter %d: %s" % [_chapter + 1, data.display_name], 32, Color.WHITE, 10))
	var intro := UIKit.label(data.intro if data.intro != "" else "(The story of this chapter still has to be written.)", 19, Color(1, 1, 1, 0.9), 6)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(intro)
	var row := _row(left)
	for d in Story.DIFFICULTIES.size():
		row.add_child(_difficulty_button(d))

	var enemies := _row(line)
	enemies.add_theme_constant_override("separation", 6)
	enemies.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for e in data.place.enemies + [data.place.boss]:
		if e:
			enemies.add_child(_enemy_picture(e, e == data.place.boss))


func _difficulty_button(d: int) -> Button:
	var b := UIKit.button(Story.DIFFICULTIES[d], Story.DIFFICULTY_COLORS[d], 20)
	b.disabled = not Story.is_open(d, 0, 0)
	b.modulate = Color.WHITE if d == _difficulty else Color(0.65, 0.65, 0.7)
	if b.disabled:
		b.tooltip_text = "Beat the whole story on %s first" % Story.DIFFICULTIES[d - 1]
	b.pressed.connect(_look_at.bind(d, _chapter, 0))
	return b


func _enemy_picture(e: EnemyData, boss: bool) -> Control:
	var box := VBoxContainer.new()
	var frame := UIKit.panel(Color(0, 0, 0, 0.45), Color(1.0, 0.35, 0.3) if boss else UIKit.BORDER, 4)
	var picture := TextureRect.new()
	picture.texture = Portraits.of(e)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.custom_minimum_size = Vector2(84, 84)
	frame.tooltip_text = e.display_name
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(picture)
	box.add_child(frame)
	var tag := UIKit.label("BOSS" if boss else "", 15, Color(1.0, 0.45, 0.4), 4)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tag)
	return box


func _sky(place: WorldData) -> StyleBoxTexture:
	var gradient := Gradient.new()
	gradient.set_color(0, place.sky_top.lightened(0.05))
	gradient.set_color(1, place.sky_horizon.darkened(0.35))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2(0.25, 1)
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.set_content_margin_all(18)
	return style


# --- Stages ---------------------------------------------------------------------------

func _tile(tile_size: Vector2, color: Color, selected: bool) -> Button:
	var b := UIKit.button("", color, 20)
	b.custom_minimum_size = tile_size
	if selected:
		for state in ["normal", "hover", "pressed"]:
			var s := b.get_theme_stylebox(state) as StyleBoxFlat
			s.border_color = UIKit.GOLD
			s.set_border_width_all(4)
	return b


## A column inside a tile. The tile grows to fit it.
func _tile_box(tile: Button) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 3)
	tile.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	box.minimum_size_changed.connect(func(): tile.custom_minimum_size.y = box.get_combined_minimum_size().y + 24.0)
	return box


func _stage_tile(s: int) -> Button:
	var data := Story.stage_data(_chapter, s)
	var open := Story.is_open(_difficulty, _chapter, s)
	var color := Color(0.6, 0.2, 0.28) if data.kind == StoryStageData.BOSS else UIKit.ACCENT.darkened(0.15)
	var b := _tile(Vector2(0, 0), color, s == _stage)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.modulate = Color.WHITE if open else Color(0.5, 0.5, 0.55)
	b.pressed.connect(_look_at.bind(_difficulty, _chapter, s))
	var box := _tile_box(b)
	var line := _row(box)
	var number := UIKit.label(Story.stage_number(_chapter, s), 26, Color.WHITE, 6)
	number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(number)
	line.add_child(UIKit.label(_tag(data.kind, open), 16, UIKit.GOLD, 4))
	box.add_child(UIKit.label(data.display_name, 19, Color(1, 1, 1, 0.9), 4))
	box.add_child(StarRow.create(Story.stars_of(_difficulty, _chapter, s), Story.MAX_STARS, 11))
	return b


func _tag(kind: int, open: bool) -> String:
	var tag: String = ["", "ELITE", "BOSS"][kind]
	return tag if open else (tag + " LOCKED").strip_edges()


# --- The chosen stage -----------------------------------------------------------------

func _box(width: float) -> Array:
	var panel := UIKit.panel(Color(0.1, 0.08, 0.17, 0.95), UIKit.BORDER, 16)
	panel.custom_minimum_size = Vector2(width, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	return [panel, box]


func _info_box() -> Control:
	var made := _box(0)
	made[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: VBoxContainer = made[1]
	var data := Story.stage_data(_chapter, _stage)
	box.add_child(UIKit.label("%s  %s" % [Story.stage_label(_difficulty, _chapter, _stage), data.display_name], 26, UIKit.GOLD, 6))
	var story := UIKit.label(data.story if data.story != "" else "(Story text goes here.)", 18, Color(1, 1, 1, 0.65), 2)
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(story)
	var need := Story.recommended_power(_difficulty, _chapter, _stage)
	var enough := Game.team_power() >= need
	box.add_child(UIKit.label("Recommended power %s    Yours %s" % [UIKit.fmt(need), UIKit.fmt(Game.team_power())], 19, Color(0.5, 1.0, 0.6) if enough else Color(1.0, 0.5, 0.45), 4))
	var goals := ["Win", "Nobody falls", "%d seconds or less" % int(Story.STAR_SECONDS[data.kind])]
	var line := _row(box)
	for goal in goals:
		line.add_child(StarRow.create(1, 1))
		line.add_child(UIKit.label(goal, 18, Color(1, 1, 1, 0.85), 2))
	var best := Story.best_time(_difficulty, _chapter, _stage)
	box.add_child(UIKit.label("Fastest win: %s" % ("%.1f seconds" % best if best > 0.0 else "none yet"), 18, Color(1, 1, 1, 0.85), 2))
	return made[0]


func _drops_box() -> Control:
	var made := _box(454)
	var box: VBoxContainer = made[1]
	var kind := Story.stage_data(_chapter, _stage).kind
	box.add_child(UIKit.label("Drops", 22, Color.WHITE, 4))
	var gear := Story.stage_gear(_chapter, _stage)
	var row := _row(box)
	row.add_theme_constant_override("separation", 6)
	for i in gear.size():
		var t := GearTile.preview(gear[i], Game.GEAR_TOP_RARITY, Vector2(100, 94), i == _shown_gear)
		t.tooltip_text = "Click for the odds"
		t.pressed.connect(_show_gear.bind(i))
		row.add_child(t)
	var text := "%s: %d%% chance per win, up to %s" % ["One of these" if gear.size() > 1 else "Gear", roundi(Story.GEAR_CHANCE[kind] * 100.0), Rarity.name_of(Game.GEAR_TOP_RARITY)]
	if _shown_gear >= 0 and _shown_gear < gear.size():
		text = "%s\n%s" % [gear[_shown_gear].display_name, _odds_text()]
	var gear_line := UIKit.label(text, 17, Color(1, 1, 1, 0.85), 2)
	gear_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(gear_line)
	box.add_child(UIKit.label("%s: %d%% chance" % [Bag.SCROLLS[Story.SCROLL_SIZE[kind]]["name"], roundi(Story.SCROLL_CHANCE[kind] * 100.0)], 17, Color(1, 1, 1, 0.85), 2))
	return made[0]


func _show_gear(i: int) -> void:
	_shown_gear = -1 if _shown_gear == i else i
	refresh()


func _odds_text() -> String:
	var parts: Array[String] = []
	for r in Story.GEAR_ODDS[_difficulty].size():
		parts.append("%s %s%%" % [Rarity.name_of(r), String.num(Story.GEAR_ODDS[_difficulty][r], 1)])
	return "  ".join(parts)


func _fight_box() -> Control:
	var made := _box(400)
	var box: VBoxContainer = made[1]
	var kind := Story.stage_data(_chapter, _stage).kind
	var beaten := Story.stars_of(_difficulty, _chapter, _stage) > 0
	var open := Story.is_open(_difficulty, _chapter, _stage)
	var prize := "Each win: %d gem%s, gold, fragments" % [Story.replay_gems(_difficulty, kind), "" if Story.replay_gems(_difficulty, kind) == 1 else "s"]
	if not beaten:
		prize = "First win: %s\n%s" % [", ".join(Rewards.gift_lines(Story.first_clear_gift(_difficulty, kind))), prize]
	box.add_child(UIKit.label(prize, 18, Color(0.55, 0.85, 1.0), 4))
	var fight := UIKit.button("Fight!" if not beaten else "Replay", Color(0.85, 0.25, 0.35), 30)
	fight.disabled = not open
	if not open:
		fight.text = "Beat the stage before"
	fight.pressed.connect(_fight)
	box.add_child(fight)
	var auto := UIKit.button("Auto: %s" % Story.AUTO_NAMES[Story.auto], Color(0.25, 0.55, 0.7), 20)
	auto.tooltip_text = "Off: one fight.\nRepeat: this stage again and again.\nNext: on to the next stage after each win.\nBoth stop when your team loses."
	auto.pressed.connect(Story.cycle_auto)
	box.add_child(auto)
	var stars := Story.chapter_stars(_difficulty, _chapter)
	var most := Story.chapter_max_stars(_chapter)
	var bar := UIKit.bar(UIKit.GOLD, 10)
	bar.max_value = most
	bar.value = stars
	box.add_child(bar)
	box.add_child(UIKit.label("Pet egg claimed" if stars >= most else "%d / %d stars for a pet egg" % [stars, most], 17, UIKit.GOLD, 4))
	return made[0]


func _fight() -> void:
	Story.choose(_difficulty, _chapter, _stage)
	close_panel()
	battle.start_mode(Battle.Mode.STORY)
