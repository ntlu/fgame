extends PanelContainer

signal card_clicked(card_id: String)

@onready var texture_rect: TextureRect = $MarginContainer/TextureRect
@onready var fallback_box: VBoxContainer = $MarginContainer/FallbackBox
@onready var rank_label: Label = $MarginContainer/FallbackBox/RankLabel
@onready var suit_label: Label = $MarginContainer/FallbackBox/SuitLabel

var card_id: String = ""
var is_interactive: bool = false

const SUIT_SYMBOLS := {
	"H": "♥",
	"D": "♦",
	"C": "♣",
	"S": "♠"
}

func setup(card_data: Variant, face_down: bool = false, selected: bool = false, capturable: bool = false, interactive: bool = false) -> void:
	is_interactive = interactive
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if interactive else Control.CURSOR_ARROW

	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(8)
	style.set_border_width_all(3 if (selected or capturable) else 1)

	if selected:
		style.bg_color = Color(0.99, 0.96, 0.85)
		style.border_color = Color(0.98, 0.75, 0.14) # Vàng nổi bật
	elif capturable:
		style.bg_color = Color(0.90, 0.99, 0.93)
		style.border_color = Color(0.13, 0.77, 0.37) # Xanh lá báo có thể ăn
	elif face_down:
		style.bg_color = Color(0.12, 0.23, 0.44)
		style.border_color = Color(0.38, 0.55, 0.82)
	else:
		style.bg_color = Color(0.97, 0.98, 0.99)
		style.border_color = Color(0.75, 0.80, 0.86)

	add_theme_stylebox_override("panel", style)

	if face_down or typeof(card_data) != TYPE_DICTIONARY or not card_data.has("rank"):
		card_id = ""
		texture_rect.visible = false
		fallback_box.visible = true
		rank_label.text = "🂠"
		suit_label.text = ""
		rank_label.add_theme_color_override("font_color", Color(0.85, 0.91, 1.0))
		return

	card_id = str(card_data.get("id", ""))
	var rank: String = str(card_data.get("rank", ""))
	var suit: String = str(card_data.get("suit", ""))
	var img_path := "res://assets/cards/%s-%s.png" % [rank, suit]

	if ResourceLoader.exists(img_path):
		texture_rect.texture = load(img_path)
		texture_rect.visible = true
		fallback_box.visible = false
	else:
		texture_rect.visible = false
		fallback_box.visible = true
		rank_label.text = rank
		suit_label.text = SUIT_SYMBOLS.get(suit, suit)
		var is_red := suit == "H" or suit == "D"
		var color := Color(0.85, 0.14, 0.14) if is_red else Color(0.10, 0.12, 0.16)
		rank_label.add_theme_color_override("font_color", color)
		suit_label.add_theme_color_override("font_color", color)

func _gui_input(event: InputEvent) -> void:
	if not is_interactive or card_id == "":
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		card_clicked.emit(card_id)
