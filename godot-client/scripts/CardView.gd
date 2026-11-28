extends PanelContainer

signal card_clicked(card_id: String)
signal card_double_clicked(card_id: String)

@onready var texture_rect: TextureRect = $MarginContainer/TextureRect
@onready var face_box: Control = $MarginContainer/FaceBox
@onready var top_label: Label = $MarginContainer/FaceBox/TopLabel
@onready var center_label: Label = $MarginContainer/FaceBox/CenterLabel
@onready var bottom_label: Label = $MarginContainer/FaceBox/BottomLabel
@onready var back_box: VBoxContainer = $MarginContainer/BackBox
@onready var back_icon: Label = $MarginContainer/BackBox/BackIcon
@onready var back_sub: Label = $MarginContainer/BackBox/BackSub

var card_id: String = ""
var is_interactive: bool = false
var is_selected_state: bool = false
var _hover_tween: Tween = null
var _base_pos_y: float = 0.0

const SUIT_SYMBOLS := {
	"H": "♥",
	"D": "♦",
	"C": "♣",
	"S": "♠"
}

const BACK_COLORS := {
	"blue": Color(0.11, 0.24, 0.48),
	"gold": Color(0.48, 0.34, 0.08),
	"orange": Color(0.55, 0.23, 0.07),
	"gray": Color(0.22, 0.26, 0.32)
}

func _ready() -> void:
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)

func setup(card_data: Variant, face_down: bool = false, selected: bool = false, capturable: bool = false, interactive: bool = false, back_color: String = "blue", secret_tag: String = "") -> void:
	is_interactive = interactive
	is_selected_state = selected
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if interactive else Control.CURSOR_ARROW

	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0, 0, 0, 0.42)
	style.shadow_size = 6 if selected else 3
	style.shadow_offset = Vector2(0, 4 if selected else 2)

	if selected:
		style.bg_color = Color(1.0, 0.97, 0.86)
		style.border_color = Color(0.98, 0.75, 0.14)
		style.set_border_width_all(3)
	elif capturable:
		style.bg_color = Color(0.90, 1.0, 0.93)
		style.border_color = Color(0.06, 0.73, 0.51)
		style.set_border_width_all(3)
	elif face_down:
		style.bg_color = BACK_COLORS.get(back_color, BACK_COLORS["blue"])
		style.border_color = Color(0.85, 0.72, 0.36) if secret_tag != "" else Color(0.55, 0.68, 0.88)
		style.set_border_width_all(2)
	else:
		style.bg_color = Color(0.98, 0.98, 0.99)
		style.border_color = Color(0.76, 0.81, 0.87)
		style.set_border_width_all(1)

	add_theme_stylebox_override("panel", style)

	if face_down or typeof(card_data) != TYPE_DICTIONARY or not card_data.has("rank"):
		card_id = str(card_data.get("id", "")) if typeof(card_data) == TYPE_DICTIONARY else ""
		texture_rect.visible = false
		face_box.visible = false
		back_box.visible = true
		back_icon.text = "🂠"
		back_sub.text = secret_tag
		back_sub.visible = secret_tag != ""
		return

	back_box.visible = false
	card_id = str(card_data.get("id", ""))
	var rank: String = str(card_data.get("rank", ""))
	var suit: String = str(card_data.get("suit", ""))
	var sym: String = SUIT_SYMBOLS.get(suit, suit)
	var img_path := "res://assets/cards/%s-%s.png" % [rank, suit]

	if rank in ["J", "Q", "K"] and ResourceLoader.exists(img_path):
		var tex := load(img_path)
		if tex != null:
			texture_rect.texture = tex
			texture_rect.visible = true
			face_box.visible = false
			if selected:
				_animate_lift(-16.0)
			return

	texture_rect.visible = false
	face_box.visible = true
	var is_red := suit == "H" or suit == "D"
	var col := Color(0.86, 0.13, 0.15) if is_red else Color(0.10, 0.12, 0.16)

	top_label.text = "%s\n%s" % [rank, sym]
	center_label.text = sym
	bottom_label.text = "%s\n%s" % [sym, rank]
	top_label.add_theme_color_override("font_color", col)
	center_label.add_theme_color_override("font_color", col)
	bottom_label.add_theme_color_override("font_color", col)

	if selected:
		_animate_lift(-16.0)

func _on_mouse_entered() -> void:
	if not is_interactive or is_selected_state:
		return
	_animate_lift(-10.0)

func _on_mouse_exited() -> void:
	if not is_interactive or is_selected_state:
		return
	_animate_lift(0.0)

func _animate_lift(target_offset_y: float) -> void:
	if _hover_tween and _hover_tween.is_valid():
		_hover_tween.kill()
	_hover_tween = create_tween()
	_hover_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_hover_tween.tween_property(self, "position:y", _base_pos_y + target_offset_y, 0.12)

func play_pop_in(delay: float = 0.0) -> void:
	modulate.a = 0.0
	scale = Vector2(0.82, 0.82)
	pivot_offset = custom_minimum_size * 0.5
	var tw := create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.18)
	tw.tween_property(self, "scale", Vector2.ONE, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

func _gui_input(event: InputEvent) -> void:
	if not is_interactive:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.double_click:
			card_double_clicked.emit(card_id)
		else:
			card_clicked.emit(card_id)
