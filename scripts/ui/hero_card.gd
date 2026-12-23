class_name HeroCard
extends Button
## A fighter's picture card. Can be dragged onto another card.
## Used for the team slots (slot 0 to 3) and the collection (slot -1).

## Something was dropped on this card: a card dictionary {"uid", "slot"}.
signal card_dropped(from: Dictionary)

var uid := -1
var slot := -1


## e: the roster entry, or null for an empty slot.
static func create(e, card_size: Vector2, team_slot := -1, selected := false) -> HeroCard:
	var c := HeroCard.new()
	c.slot = team_slot
	c.custom_minimum_size = card_size
	c.clip_contents = true
	if e == null:
		UIKit.style_button(c, Color(0.3, 0.28, 0.42), 18)
		c.text = "%s\n\nDrag a hero here" % Game.SLOT_NAMES[team_slot]
		return c
	c.uid = e["uid"]
	c._fill(e, card_size, selected)
	return c


## Everything a collection card shows (see TileList). Add to it what you add to the card.
static func look_of(e: Dictionary, selected: bool) -> Array:
	var id: int = e["uid"]
	return [e["id"], int(e["level"]), int(e.get("stars", 1)), e.get("awakened", false), e.get("sigil", ""),
		Game.is_fav(e), Game.team.has(id), Modes.is_away(id), selected]


func _fill(e: Dictionary, card_size: Vector2, selected: bool) -> void:
	var data := Game.get_data(e["id"])
	var color := Rarity.color_of(data.rarity)
	UIKit.style_button(self, color, 18)
	for state in ["normal", "hover", "pressed"]:
		var s := get_theme_stylebox(state) as StyleBoxFlat
		s.bg_color = color.darkened(0.72 if state == "normal" else 0.6)
		s.border_color = Color.WHITE if selected else color
		s.set_border_width_all(4 if selected else 2)
	var big := card_size.x >= 180.0

	var picture := TextureRect.new()
	picture.texture = Portraits.of(data)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	picture.offset_bottom = -38 if big else -26
	add_child(picture)

	var stars := int(e.get("stars", 1))
	var name_l := _text(data.awakened_title() if e.get("awakened", false) else data.display_name, 22 if big else 16, Control.PRESET_BOTTOM_WIDE, HORIZONTAL_ALIGNMENT_CENTER)
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_text("Lv%d%s" % [int(e["level"]), "\n" + "*".repeat(stars) if stars > 1 else ""], 20 if big else 16, Control.PRESET_TOP_RIGHT, HORIZONTAL_ALIGNMENT_RIGHT)
	if slot >= 0:
		_text(Game.SLOT_NAMES[slot], 16, Control.PRESET_TOP_LEFT, HORIZONTAL_ALIGNMENT_LEFT).modulate.a = 0.75
		return
	var sigil := Sigils.of(e)
	if sigil:
		var badge := SigilIcon.create(sigil, 34)
		add_child(badge)
		badge.position = Vector2(6, card_size.y - 62)
	var note := "TEAM" if Game.team.has(uid) else ("AWAY" if Modes.is_away(uid) else "")
	if Game.is_fav(e):
		note = "♥ " + note
	_text(note, 14, Control.PRESET_TOP_LEFT, HORIZONTAL_ALIGNMENT_LEFT).add_theme_color_override("font_color", Color(0.6, 1.0, 0.7))


func _text(value: String, font_size: int, where: Control.LayoutPreset, align: HorizontalAlignment) -> Label:
	var l := UIKit.label(value, font_size, Color.WHITE, 6)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	l.set_anchors_and_offsets_preset(where, Control.PRESET_MODE_MINSIZE, 6)
	if where == Control.PRESET_TOP_RIGHT:
		l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	return l


# --- Drag and drop ------------------------------------------------------------------

func _get_drag_data(_at: Vector2) -> Variant:
	if uid == -1 or Modes.is_away(uid):
		return null
	var ghost := TextureRect.new()
	ghost.texture = Portraits.of(Game.get_data(Game.entry(uid)["id"]))
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.size = Vector2(150, 150)
	ghost.position = -ghost.size * 0.5
	ghost.modulate.a = 0.85
	var holder := Control.new()
	holder.add_child(ghost)
	set_drag_preview(holder)
	return {"uid": uid, "slot": slot}


## Slots take any hero. The collection takes heroes back from a slot.
func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return typeof(data) == TYPE_DICTIONARY and data.has("uid") and (slot >= 0 or data["slot"] >= 0)


func _drop_data(_at: Vector2, data: Variant) -> void:
	card_dropped.emit(data)
