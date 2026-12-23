class_name ShopPanel
extends Modal
## The shop. Everything in it is a placeholder: the team hasn't decided yet if and
## how the game sells anything (see "Monetization" in docs/CREATIVE_BRIEF.md).

const PAGES := {
	"Steam": "Offers that open the game's Steam page will go here.",
	"Skins": "New looks for your heroes will go here. Skins only change how a hero looks, never how strong they are.",
}

var _tabs: HBoxContainer
var _text: Label
var _page := "Steam"


func _build() -> void:
	title = "Shop"
	_title_label.text = title
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 10)
	body.add_child(_tabs)
	var frame := UIKit.panel(Color(0.1, 0.07, 0.18, 0.95), Color(1, 1, 1, 0.2), 40)
	frame.custom_minimum_size = Vector2(1000, 420)
	body.add_child(frame)
	_text = UIKit.label("", 28, Color(1, 1, 1, 0.8), 4)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	frame.add_child(_text)


func show_page(page: String) -> void:
	_page = page
	refresh()


func refresh() -> void:
	clear(_tabs)
	for page in PAGES:
		var b := UIKit.button(page, UIKit.GOLD if page == _page else Color(0.35, 0.33, 0.5), 24)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(show_page.bind(page))
		_tabs.add_child(b)
	_text.text = "Coming later\n\n%s" % PAGES[_page]
