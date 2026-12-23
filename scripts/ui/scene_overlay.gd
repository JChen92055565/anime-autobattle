class_name SceneOverlay
extends Control
## What covers the screen during an ultimate cutscene: cinema bars, the hero's name and the
## name of the ultimate, and a tap anywhere to skip.

const BAR := 0.105          # height of a bar, as a share of the screen
const NAME_AT := 0.75      # seconds until the names slide in
const NAME_FOR := 1.35     # how long they stay
## Taps this early don't skip, so a double click on the hero's card does no harm.
const NO_SKIP := 0.6

var _scene: UltimateScene
var _top: ColorRect
var _bottom: ColorRect
var _names: Control
var _age := 0.0


## Covers the screen for as long as the scene plays.
static func open(parent: Node, scene: UltimateScene) -> SceneOverlay:
	var overlay := SceneOverlay.new()
	overlay._scene = scene
	parent.add_child(overlay)
	return overlay


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_top = _bar(0.0, 0.0)
	_bottom = _bar(1.0, 1.0)
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_top, "anchor_bottom", BAR, 0.35)
	t.tween_property(_bottom, "anchor_top", 1.0 - BAR, 0.35)
	var hint := UIKit.label("Tap to skip", 22, Color(1, 1, 1, 0.45), 4)
	add_child(hint)
	UIKit.place(hint, 1.0, 1.0, -36, -30)
	if Options.on("ability_names"):
		_show_names(_scene.hero.data)


func _bar(top: float, bottom: float) -> ColorRect:
	var bar := ColorRect.new()
	bar.color = Color.BLACK
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.anchor_right = 1.0
	bar.anchor_top = top
	bar.anchor_bottom = bottom
	add_child(bar)
	return bar


## The hero's name, a line, and the ultimate's name slide in from the left.
func _show_names(data: FighterData) -> void:
	_names = Control.new()
	_names.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_names)
	_names.anchor_top = 0.62
	_names.anchor_bottom = 0.62
	var small := UIKit.label("%s, %s" % [data.display_name, data.title], 34, data.accent_color.lightened(0.45), 10)
	_names.add_child(small)
	small.position = Vector2(90, 0)
	var big := UIKit.label(data.ultimate_name.to_upper(), 104, Color.WHITE, 22)
	big.add_theme_color_override("font_outline_color", data.accent_color.darkened(0.75))
	_names.add_child(big)
	big.position = Vector2(84, 34)
	var line := ColorRect.new()
	line.color = data.accent_color
	line.mouse_filter = MOUSE_FILTER_IGNORE
	_names.add_child(line)
	line.position = Vector2(0, 176)
	line.size = Vector2(0, 6)
	_names.modulate.a = 0.0
	_names.position.x = -160.0
	var t := create_tween()
	t.tween_interval(NAME_AT)
	t.tween_property(_names, "modulate:a", 1.0, 0.12)
	t.parallel().tween_property(_names, "position:x", 0.0, 0.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(line, "size:x", 860.0, 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_interval(NAME_FOR - 0.7)
	t.tween_property(_names, "modulate:a", 0.0, 0.25)
	t.parallel().tween_property(_names, "position:x", 90.0, 0.25).set_ease(Tween.EASE_IN)


func _process(delta: float) -> void:
	_age += delta


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed:
		_skip()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		_skip()


func _skip() -> void:
	if _age >= NO_SKIP and is_instance_valid(_scene):
		_scene.skip()


## The bars slide away, then this is gone.
func close() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_scene = null
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_property(_top, "anchor_bottom", 0.0, 0.25)
	t.tween_property(_bottom, "anchor_top", 1.0, 0.25)
	if _names:
		t.tween_property(_names, "modulate:a", 0.0, 0.15)
	t.chain().tween_callback(queue_free)
