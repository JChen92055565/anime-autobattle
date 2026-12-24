class_name HeroesPanel
extends Modal
## The Heroes menu. Tabs: Team (HeroTeamTab), Gear (GearTab),
## Sigils (SigilTab) and Awaken (AwakenTab). They all work on the same selected fighter.

## Roster uid of the selected fighter, -1 for none.
var selected := -1

var _tabs := {}         # tab name -> Button
var _pages := {}        # tab name -> the page
var _current := "Team"
var _refresh_queued := false


func _build() -> void:
	title = "Heroes"
	_title_label.text = title
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	_pages = {"Team": HeroTeamTab.new(), "Gear": GearTab.new(), "Sigils": SigilTab.new(), "Awaken": AwakenTab.new()}
	for tab_name in _pages:
		var b := UIKit.button(tab_name, UIKit.GOLD, 24)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(show_tab.bind(tab_name))
		row.add_child(b)
		_tabs[tab_name] = b
		var page: Control = _pages[tab_name]
		page.panel = self
		body.add_child(page)
	for s in [Game.roster_changed, Game.team_changed, Game.inventory_changed, Bag.changed]:
		s.connect(_queue_refresh)
	Game.currency_changed.connect(_on_currency_changed)


## Opens the Team tab with the fighter of a team slot selected.
func open(slot := 0) -> void:
	selected = Game.team[slot]
	show_tab("Team")
	open_panel()


## Opens the Gear tab.
func open_gear() -> void:
	show_tab("Gear")
	open_panel()


## Opens any tab by name.
func open_tab(tab_name: String) -> void:
	show_tab(tab_name)
	open_panel()


func show_tab(tab_name: String) -> void:
	_current = tab_name
	for t in _pages:
		(_pages[t] as Control).visible = t == tab_name
		(_tabs[t] as Button).modulate = Color.WHITE if t == tab_name else Color(0.6, 0.6, 0.7)
	refresh()


func select(uid: int) -> void:
	selected = uid
	refresh()


func refresh() -> void:
	if not visible:
		return
	if selected == -1 or Game.entry(selected).is_empty():
		var on_team := Game.team.filter(func(uid): return uid != -1)
		selected = on_team[0] if not on_team.is_empty() else -1
	_pages[_current].refresh()


## Every kill gives gold, and the Sigils tab shows no gold or gems.
func _on_currency_changed() -> void:
	if _current != "Sigils":
		_queue_refresh()


## Several changes often come at once, so redraw once per frame. Never redraw
## while a card is being dragged, or it would disappear from under the mouse.
func _queue_refresh() -> void:
	if _refresh_queued or not visible:
		return
	_refresh_queued = true
	if not get_viewport().gui_is_dragging():
		_run_queued.call_deferred()


func _run_queued() -> void:
	_refresh_queued = false
	refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _refresh_queued:
		_run_queued.call_deferred()
