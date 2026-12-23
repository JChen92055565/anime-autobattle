class_name UltCutIn
extends Control
## The anime cut-in for ultimates: a slanted band in the hero's colour slams
## across the screen with their name and the move's name, speed lines racing
## through it. Also the black cinema bars shown while the ultimate camera plays.
## If the hero has a portrait (FighterData.portrait) it appears on the band.

const BAR_HEIGHT := 92.0
const BAND_HEIGHT := 150.0

var _top: ColorRect
var _bottom: ColorRect
var _band: Control
var _bg: ColorRect
var _stripe: ColorRect
var _stripe2: ColorRect
var _lines: Array[ColorRect] = []
var _portrait: TextureRect
var _text: VBoxContainer
var _name: Label
var _move: Label
var _tween: Tween
var _bars_tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top = _bar(Control.PRESET_TOP_WIDE)
	_bottom = _bar(Control.PRESET_BOTTOM_WIDE)

	_band = Control.new()
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.rotation = deg_to_rad(-5.0)
	_band.visible = false
	add_child(_band)
	_bg = _rect(_band, Color(0, 0, 0, 0.9))
	_stripe = _rect(_band, Color.WHITE)
	_stripe2 = _rect(_band, Color.WHITE)
	for i in 14:
		var l := _rect(_band, Color(1, 1, 1, randf_range(0.18, 0.45)))
		_lines.append(l)
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.add_child(_portrait)
	_text = VBoxContainer.new()
	_text.add_theme_constant_override("separation", -14)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.add_child(_text)
	_name = UIKit.label("", 34, Color(1, 1, 1, 0.9), 8)
	_move = UIKit.label("", 84, Color.WHITE, 16)
	_text.add_child(_name)
	_text.add_child(_move)


func _bar(preset: int) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	r.set_anchors_and_offsets_preset(preset)
	if preset == Control.PRESET_TOP_WIDE:
		r.offset_bottom = 0.0
	else:
		r.offset_top = 0.0
	return r


func _rect(parent: Control, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


## Slides the black bars in (true) or out (false).
func bars(on: bool) -> void:
	if _bars_tween:
		_bars_tween.kill()
	var h := BAR_HEIGHT if on else 0.0
	_bars_tween = create_tween().set_ignore_time_scale(true).set_parallel(true)
	_bars_tween.tween_property(_top, "offset_bottom", h, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_bars_tween.tween_property(_bottom, "offset_top", -h, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Plays the cut-in for this fighter.
func play(f: Fighter) -> void:
	var data := f.data
	var w := size.x
	var color := data.accent_color
	# Lay the band out for the current screen size.
	var band_w := w + 600.0
	_band.size = Vector2(band_w, BAND_HEIGHT)
	_band.pivot_offset = _band.size * 0.5
	_bg.color = Color(color.darkened(0.55), 0.92)
	_bg.size = _band.size
	_stripe.color = color.lightened(0.45)
	_stripe.size = Vector2(band_w, 7)
	_stripe.position = Vector2(0, -10)
	_stripe2.color = color.lightened(0.2)
	_stripe2.size = Vector2(band_w, 3)
	_stripe2.position = Vector2(0, BAND_HEIGHT + 6)
	for l in _lines:
		l.size = Vector2(randf_range(120, 420), randf_range(2, 4))
		l.position = Vector2(randf_range(0, band_w), randf_range(8, BAND_HEIGHT - 8))
	var left := 300.0 + w * 0.1
	_portrait.texture = data.portrait
	_portrait.visible = data.portrait != null
	_portrait.size = Vector2(260, BAND_HEIGHT + 90)
	_portrait.position = Vector2(left, -90)
	if _portrait.visible:
		left += 290.0
	_name.text = (data.awakened_title() if f.awakened else data.display_name).to_upper()
	_move.text = data.ultimate_name.to_upper()
	_move.add_theme_color_override("font_color", color.lightened(0.55))
	_text.position = Vector2(left, -8)
	var y := size.y * 0.7 - BAND_HEIGHT * 0.5
	var rest_x := -300.0
	_band.position = Vector2(-band_w, y)
	_band.modulate.a = 1.0
	_band.visible = true
	_text.modulate.a = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween().set_ignore_time_scale(true)
	_tween.tween_property(_band, "position:x", rest_x, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_text, "modulate:a", 1.0, 0.12).set_delay(0.06)
	_tween.parallel().tween_property(_text, "position:x", left, 0.3).from(left + 220.0).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_text, "position:x", left - 30.0, 0.6)   # slow drift while it holds
	_tween.tween_property(_band, "position:x", w + 100.0, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(_band, "modulate:a", 0.0, 0.18)
	_tween.tween_callback(func(): _band.visible = false)


## Takes the band away at once, for when an ultimate cutscene starts.
func stop() -> void:
	if _tween:
		_tween.kill()
	_band.visible = false


func _process(delta: float) -> void:
	if not _band.visible:
		return
	# Speed lines race left in real time, even during slow motion.
	var real := delta / maxf(Engine.time_scale, 0.01)
	for l in _lines:
		l.position.x -= real * 2600.0
		if l.position.x + l.size.x < 0.0:
			l.position.x = _band.size.x + randf_range(0, 300)
			l.position.y = randf_range(8, BAND_HEIGHT - 8)
