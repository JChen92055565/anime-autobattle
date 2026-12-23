class_name IndexPanel
extends Modal
## Collection book: every fighter, with rewards for owning more of them.
## Ones you don't have yet are black shapes with a hint.

const SHOWN := ["All", "Owned", "Missing"]
const ROLES := ["All", "Melee", "Ranged", "Healer"]
const SORTS := ["Rarest first", "Common first", "By name"]
const CARD_SIZE := Vector2(196, 230)

var hud
var _shown := 0
var _role := 0
var _sort := 0
var _tools: HBoxContainer
var _goals: HBoxContainer
var _grid: GridContainer


func _build() -> void:
	title = "Index"
	_title_label.text = title
	_goals = HBoxContainer.new()
	_goals.add_theme_constant_override("separation", 10)
	body.add_child(_goals)
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation", 10)
	body.add_child(_tools)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1240, 610)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)
	Game.roster_changed.connect(refresh)


func refresh() -> void:
	if not visible:
		return
	for part in [_goals, _tools, _grid]:
		clear(part)
	_build_goals()
	_tool("Show: %s" % SHOWN[_shown], func(): _shown = (_shown + 1) % SHOWN.size())
	_tool("Role: %s" % ROLES[_role], func(): _role = (_role + 1) % ROLES.size())
	_tool("Sort: %s" % SORTS[_sort], func(): _sort = (_sort + 1) % SORTS.size())
	_tools.add_child(UIKit.label("Collected %d / %d" % [Game.unique_owned(), Content.fighters.size()], 24, UIKit.GOLD, 4))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tools.add_child(spacer)
	var summon := UIKit.button("Summon", Color(0.95, 0.6, 0.15), 20)
	summon.pressed.connect(func():
		close_panel()
		hud.summon_menu.open_panel())
	_tools.add_child(summon)

	var list := Content.fighters.values().filter(func(f):
		return (_shown == 0 or Game.owns(f.id) == (_shown == 1)) and (_role == 0 or f.role == _role - 1))
	list.sort_custom(func(a, b): return _before(a, b))
	for f in list:
		_grid.add_child(_card(f))


func _before(a: FighterData, b: FighterData) -> bool:
	if a.rarity == b.rarity or _sort == 2:
		return a.display_name < b.display_name
	return a.rarity > b.rarity if _sort == 0 else a.rarity < b.rarity


func _tool(text: String, action: Callable) -> void:
	var b := UIKit.button(text, Color(0.25, 0.5, 0.8), 18)
	b.pressed.connect(func():
		action.call()
		refresh())
	_tools.add_child(b)


## "Own 10: 40 gems", one button per reward.
func _build_goals() -> void:
	for i in Game.INDEX_GOALS.size():
		var done: bool = i < Game.index_claimed
		var ready_now: bool = i == Game.index_claimed and Game.index_reward_ready()
		var b := UIKit.button("Own %d\n%s" % [Game.INDEX_GOALS[i], "Claimed" if done else "%d gems" % Game.INDEX_GEMS[i]], UIKit.GOLD if ready_now else Color(0.3, 0.3, 0.42), 20)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = not ready_now
		b.pressed.connect(func():
			if Game.claim_index_reward() > 0:
				Sfx.play("coin")
				refresh())
		_goals.add_child(b)


func _card(f: FighterData) -> Control:
	var owned := Game.owns(f.id)
	var color := Rarity.color_of(f.rarity)
	var p := UIKit.panel(color.darkened(0.75) if owned else Color(0.04, 0.03, 0.07, 0.95), color if owned else Color(color, 0.3), 8)
	p.custom_minimum_size = CARD_SIZE
	var box := VBoxContainer.new()
	p.add_child(box)
	var picture := TextureRect.new()
	picture.texture = Portraits.of(f)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(0, 130)
	picture.self_modulate = Color.WHITE if owned else Color(0, 0, 0, 0.9)
	box.add_child(picture)
	if owned:
		_line(box, f.display_name, 20, Color.WHITE)
		_line(box, " ".join(f.tags), 15, color.lightened(0.3))
		p.tooltip_text = "%s\n%s" % [f.title, f.lore]
		return p
	_line(box, "???", 20, Color(1, 1, 1, 0.45))
	var hint := f.unlock_hint if f.unlock_type != 0 and f.unlock_hint != "" else ("Summon to discover" if f.summonable else "Hidden")
	_line(box, hint, 14, Color(1, 1, 1, 0.55))
	return p


func _line(parent: Control, text: String, font_size: int, color: Color) -> void:
	var l := UIKit.label(text, font_size, color, 3)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
