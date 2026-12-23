class_name Modal
extends Control
## Base for pop-up panels: dims the screen, shows a centred panel with a title
## and a Close button. Subclasses fill `body` in _build() and redraw in refresh().

var title := "Panel"
var body: VBoxContainer
var _title_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := UIKit.panel(Color(UIKit.BG, 0.97), Color(1, 1, 1, 0.18), 24)
	add_child(panel)
	UIKit.place(panel, 0.5, 0.5)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 14)
	panel.add_child(outer)

	var header := HBoxContainer.new()
	_title_label = UIKit.label(title, 40, Color.WHITE, 8)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title_label)
	var close := UIKit.button("Close", Color(0.4, 0.4, 0.5), 24)
	close.pressed.connect(close_panel)
	header.add_child(close)
	outer.add_child(header)

	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	outer.add_child(body)
	_build()
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_panel()
		get_viewport().set_input_as_handled()


## Override: build the static parts of the panel into `body`.
func _build() -> void:
	pass


## Override: redraw the dynamic parts.
func refresh() -> void:
	pass


func open_panel() -> void:
	show()
	refresh()
	Sfx.play("ui_open")


func close_panel() -> void:
	hide()


func clear(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()
