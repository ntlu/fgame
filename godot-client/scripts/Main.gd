extends Control

const CardViewScene := preload("res://scenes/CardView.tscn")

@onready var status_label: Label = $Margin/RootVBox/TopBar/StatusLabel
@onready var action_label: Label = $Margin/RootVBox/TopBar/ActionLabel
@onready var reset_btn: Button = $Margin/RootVBox/TopBar/Buttons/ResetBtn
@onready var leave_btn: Button = $Margin/RootVBox/TopBar/Buttons/LeaveBtn
@onready var opponents_box: HBoxContainer = $Margin/RootVBox/OpponentsBox
@onready var deck_label: Label = $Margin/RootVBox/TableSection/DeckPanel/DeckLabel
@onready var table_grid: GridContainer = $Margin/RootVBox/TableSection/TableGrid
@onready var hand_box: HBoxContainer = $Margin/RootVBox/BottomSection/HandBox
@onready var play_btn: Button = $Margin/RootVBox/BottomSection/ActionButtons/PlayBtn
@onready var clear_btn: Button = $Margin/RootVBox/BottomSection/ActionButtons/ClearBtn
@onready var lobby_overlay: PanelContainer = $LobbyOverlay
@onready var lobby_label: Label = $LobbyOverlay/LobbyVBox/LobbyLabel
@onready var result_overlay: PanelContainer = $ResultOverlay
@onready var result_label: Label = $ResultOverlay/ResultVBox/ResultLabel
@onready var result_next_btn: Button = $ResultOverlay/ResultVBox/ResultNextBtn

var current_payload: Dictionary = {}
var selected_hand_id: String = ""
var selected_table_id: String = ""

func _ready() -> void:
	JSBridge.state_received.connect(_on_state_received)
	play_btn.pressed.connect(_on_play_pressed)
	clear_btn.pressed.connect(_on_clear_pressed)
	reset_btn.pressed.connect(func(): JSBridge.reset_game())
	leave_btn.pressed.connect(func(): JSBridge.leave_game())
	result_next_btn.pressed.connect(func(): JSBridge.reset_game())

func _on_state_received(payload: Dictionary) -> void:
	current_payload = payload
	selected_hand_id = ""
	selected_table_id = ""
	_render()

func _render() -> void:
	var gs: Dictionary = current_payload.get("gameState", {})
	if gs.is_empty():
		return

	var local_idx_var = current_payload.get("localPlayerIndex", 0)
	var local_idx: int = int(local_idx_var) if local_idx_var != null else 0
	var status: String = str(gs.get("status", "LOBBY"))
	var players: Array = gs.get("players", [])
	var current_turn: int = int(gs.get("currentPlayerIndex", 0))
	var host_idx = gs.get("hostPlayerIndex", 0)
	var is_host: bool = (host_idx == null) or (int(host_idx) == local_idx)

	reset_btn.visible = is_host
	result_next_btn.visible = is_host

	if status == "LOBBY":
		lobby_overlay.visible = true
		result_overlay.visible = false
		var mode_cfg: Dictionary = gs.get("modeConfig", {})
		var req := int(mode_cfg.get("players", 4))
		var cur: int = gs.get("playerAssignments", {}).size()
		lobby_label.text = "Phòng chờ (%s)\nĐang chờ người chơi... (%d/%d)" % [str(mode_cfg.get("name", "")), cur, req]
		return
	lobby_overlay.visible = false

	var is_my_turn: bool = (current_turn == local_idx) and (status == "PLAYING")
	var turn_name := "Bạn" if is_my_turn else str(players[current_turn].get("name", "P%d" % (current_turn + 1))) if current_turn < players.size() else "---"
	status_label.text = "Ván %d | Lượt: %s" % [int(gs.get("round", 1)), turn_name]
	action_label.text = str(gs.get("lastAction", ""))

	var deck_rem: int = int(gs.get("deckRemaining", gs.get("deck", []).size()))
	deck_label.text = "Nọc\n%d lá" % deck_rem

	_render_opponents(players, local_idx, current_turn)
	_render_table(gs.get("tableCards", []), is_my_turn)
	_render_hand(players, local_idx, is_my_turn)
	_update_action_buttons(is_my_turn)
	_render_round_result(gs.get("roundResult", null))

func _render_opponents(players: Array, local_idx: int, current_turn: int) -> void:
	for c in opponents_box.get_children():
		c.queue_free()

	for i in range(players.size()):
		if i == local_idx:
			continue
		var p: Dictionary = players[i]
		var box := PanelContainer.new()
		var lbl := Label.new()
		var mark := " ★" if i == current_turn else ""
		lbl.text = "%s%s\nĐiểm: %d | Bài: %d lá" % [
			str(p.get("name", "P%d" % (i + 1))),
			mark,
			int(p.get("score", 0)),
			p.get("hand", []).size()
		]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(lbl)
		opponents_box.add_child(box)

func _render_table(table_cards: Array, is_my_turn: bool) -> void:
	for c in table_grid.get_children():
		c.queue_free()

	var capturable_map: Dictionary = current_payload.get("capturableMap", {})
	var allowed_table_ids: Array = capturable_map.get(selected_hand_id, []) if selected_hand_id != "" else []

	for item in table_cards:
		if item == null or typeof(item) != TYPE_DICTIONARY:
			var empty_slot := Control.new()
			empty_slot.custom_minimum_size = Vector2(78, 112)
			table_grid.add_child(empty_slot)
			continue

		var cid := str(item.get("id", ""))
		var is_capturable := cid in allowed_table_ids
		var is_selected := (cid == selected_table_id)
		var card_node := CardViewScene.instantiate()
		table_grid.add_child(card_node)
		card_node.setup(item, false, is_selected, is_capturable, is_my_turn and is_capturable)
		card_node.card_clicked.connect(_on_table_card_clicked)

func _render_hand(players: Array, local_idx: int, is_my_turn: bool) -> void:
	for c in hand_box.get_children():
		c.queue_free()

	if local_idx < 0 or local_idx >= players.size():
		return
	var hand: Array = players[local_idx].get("hand", [])
	for item in hand:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var cid := str(item.get("id", ""))
		var card_node := CardViewScene.instantiate()
		hand_box.add_child(card_node)
		card_node.setup(item, false, cid == selected_hand_id, false, is_my_turn)
		card_node.card_clicked.connect(_on_hand_card_clicked)

func _on_hand_card_clicked(cid: String) -> void:
	selected_hand_id = "" if selected_hand_id == cid else cid
	selected_table_id = ""
	_render()

func _on_table_card_clicked(cid: String) -> void:
	selected_table_id = "" if selected_table_id == cid else cid
	_render()

func _update_action_buttons(is_my_turn: bool) -> void:
	clear_btn.disabled = (selected_hand_id == "" and selected_table_id == "")
	if not is_my_turn or selected_hand_id == "":
		play_btn.disabled = true
		return
	var capturable_map: Dictionary = current_payload.get("capturableMap", {})
	var allowed: Array = capturable_map.get(selected_hand_id, [])
	# Nếu có lá ăn được trên bàn thì phải chọn 1 lá trên bàn; nếu không thì đánh xuống bàn
	play_btn.disabled = (allowed.size() > 0 and selected_table_id == "")

func _on_play_pressed() -> void:
	if selected_hand_id == "":
		return
	JSBridge.play_turn(selected_hand_id, selected_table_id)

func _on_clear_pressed() -> void:
	selected_hand_id = ""
	selected_table_id = ""
	_render()

func _render_round_result(result: Variant) -> void:
	if result == null or typeof(result) != TYPE_DICTIONARY:
		result_overlay.visible = false
		return
	result_overlay.visible = true
	var lines: Array[String] = ["KẾT QUẢ VÁN ĐẤU"]
	var scores: Array = result.get("playerResults", result.get("players", []))
	for p in scores:
		if typeof(p) == TYPE_DICTIONARY:
			lines.append("%s: %s điểm" % [str(p.get("name", "")), str(p.get("score", 0))])
	result_label.text = "\n".join(lines)
