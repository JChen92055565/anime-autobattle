class_name ConfirmNameDialog
extends Control
## "Type the name to confirm" popup, for actions that can't be undone.
## Usage: dialog.ask("Vesper", "Sell Vesper for 5,000 gold?", on_confirm, on_cancel)
## Submit only works once the typed text matches the name (case doesn't matter).

var _message: Label
var _hint: Label
var _name_input: LineEdit
var _submit: Button
var _expected := ""
var _on_confirm: Callable
var _on_cancel: Callable


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := UIKit.panel(UIKit.BG, Color(1.0, 0.35, 0.35), 28)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	box.custom_minimum_size = Vector2(620, 0)
	panel.add_child(box)

	_message = UIKit.label("", 32, Color.WHITE, 8)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_message)
	_hint = UIKit.label("", 22, Color(1, 1, 1, 0.75), 4)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_hint)

	_name_input = LineEdit.new()
	_name_input.add_theme_font_size_override("font_size", 28)
	_name_input.custom_minimum_size = Vector2(0, 56)
	_name_input.text_changed.connect(func(_t): _update_submit())
	_name_input.text_submitted.connect(func(_t): _try_submit())
	box.add_child(_name_input)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_END
	var cancel := UIKit.button("Cancel", Color(0.4, 0.4, 0.5), 24)
	cancel.pressed.connect(_cancel)
	_submit = UIKit.button("Submit", Color(0.8, 0.25, 0.25), 24)
	_submit.pressed.connect(_try_submit)
	row.add_child(cancel)
	row.add_child(_submit)
	box.add_child(row)

	UIKit.place(panel, 0.5, 0.45)
	hide()


func ask(expected: String, message: String, on_confirm: Callable, on_cancel: Callable) -> void:
	_expected = expected
	_on_confirm = on_confirm
	_on_cancel = on_cancel
	_message.text = message
	_hint.text = "This can't be undone. Type  %s  to confirm." % expected
	_name_input.text = ""
	_name_input.placeholder_text = expected
	_update_submit()
	show()
	_name_input.grab_focus()


func _matches() -> bool:
	return _name_input.text.strip_edges().to_lower() == _expected.to_lower()


func _update_submit() -> void:
	_submit.disabled = not _matches()


func _try_submit() -> void:
	if not visible or not _matches():
		return
	hide()
	if _on_confirm.is_valid():
		_on_confirm.call()


func _cancel() -> void:
	hide()
	if _on_cancel.is_valid():
		_on_cancel.call()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		_cancel()
		get_viewport().set_input_as_handled()
