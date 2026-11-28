extends Control

const CardViewScene := preload("res://scenes/CardView.tscn")

@onready var turn_pill: PanelContainer = $Margin/RootVBox/TopBar/TurnPill
@onready var status_label: Label = $Margin/RootVBox/TopBar/TurnPill/StatusLabel
@onready var action_label: Label = $Margin/RootVBox/TopBar/ActionLabel
@onready var reset_btn: Button = $Margin/RootVBox/TopBar/Buttons/ResetBtn
@onready var leave_btn: Button = $Margin/RootVBox/TopBar/Buttons/LeaveBtn

@onready var top_player_box: PanelContainer = $Margin/RootVBox/TopPlayerRow/TopPlayerPanel
@onready var left_player_box: PanelContainer = $Margin/RootVBox/MiddleRow/LeftPlayerPanel
@onready var right_player_box: PanelContainer = $Margin/RootVBox/MiddleRow/RightPlayerPanel
@onready var table_panel: PanelContainer = $Margin/RootVBox/MiddleRow/TableFelt
@onready var table_grid: GridContainer = $Margin/RootVBox/MiddleRow/TableFelt/TableGrid

@onready var local_info_label: Label = $Margin/RootVBox/BottomSection/LocalHeader/LocalInfoLabel
@onready var local_captured_box: HBoxContainer = $Margin/RootVBox/BottomSection/LocalHeader/LocalCapturedScroll/LocalCapturedBox
@onready var hand_box: HBoxContainer = $Margin/RootVBox/BottomSection/HandRow/HandBox
@onready var play_btn: Button = $Margin/RootVBox/BottomSection/HandRow/ActionButtons/PlayBtn
@onready var clear_btn: Button = $Margin/RootVBox/BottomSection/HandRow/ActionButtons/ClearBtn

@onready var lobby_overlay: PanelContainer = $LobbyOverlay
@onready var lobby_label: Label = $LobbyOverlay/LobbyVBox/LobbyLabel
@onready var result_overlay: PanelContainer = $ResultOverlay
@onready var result_secret_label: Label = $ResultOverlay/ResultVBox/ResultSecretLabel
@onready var result_grid: HBoxContainer = $ResultOverlay/ResultVBox/ResultGrid
@onready var result_next_btn: Button = $ResultOverlay/ResultVBox/ResultNextBtn

var current_payload: Dictionary = {}
var selected_hand_id: String = ""
var selected_table_id: String = ""
var secret_card_open: bool = false
var _last_version: int = -1

const SUIT_SYMBOLS := {"H": "♥", "D": "♦", "C": "♣", "S": "♠"}

func _ready() -> void:
	_apply_felt_style()
	JSBridge.state_received.connect(_on_state_received)
	play_btn.pressed.connect(_on_play_pressed)
	clear_btn.pressed.connect(_on_clear_pressed)
	reset_btn.pressed.connect(func(): JSBridge.reset_game())
	leave_btn.pressed.connect(func(): JSBridge.leave_game())
	result_next_btn.pressed.connect(func(): JSBridge.reset_game())

func _apply_felt_style() -> void:
	var felt := StyleBoxFlat.new()
	felt.bg_color = Color(0.06, 0.25, 0.17, 0.96)
	felt.border_color = Color(0.76, 0.58, 0.22, 0.85)
	felt.set_border_width_all(4)
	felt.set_corner_radius_all(28)
	felt.shadow_color = Color(0, 0, 0, 0.5)
	felt.shadow_size = 14
	felt.content_margin_left = 18
	felt.content_margin_right = 18
	felt.content_margin_top = 14
	felt.content_margin_bottom = 14
	table_panel.add_theme_stylebox_override("panel", felt)

func _on_state_received(payload: Dictionary) -> void:
	current_payload = payload
	selected_hand_id = ""
	selected_table_id = ""
	var gs: Dictionary = payload.get("gameState", {})
	var ver := int(gs.get("version", 0))
	var animate_pop := (ver != _last_version)
	_last_version = ver
	_render(animate_pop)

func _render(animate_pop: bool = false) -> void:
	var gs: Dictionary = current_payload.get("gameState", {})
	if gs.is_empty():
		return

	var local_idx_var = current_payload.get("localPlayerIndex", 0)
	var local_idx: int = int(local_idx_var) if local_idx_var != null else 0
	var status: String = str(gs.get("status", "LOBBY"))
	var players: Array = gs.get("players", [])
	var players_count: int = int(gs.get("modeConfig", {}).get("players", players.size()))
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
		lobby_label.text = "Phòng chờ (%s)\nĐang chờ người chơi khác... (%d/%d)" % [str(mode_cfg.get("name", "")), cur, req]
		return
	lobby_overlay.visible = false

	var is_my_turn: bool = (current_turn == local_idx) and (status == "PLAYING")
	var turn_name := "LƯỢT CỦA BẠN" if is_my_turn else "LƯỢT CỦA %s" % str(players[current_turn].get("name", "P%d" % (current_turn + 1))) if current_turn < players.size() else "---"
	status_label.text = "Ván %d  •  %s" % [int(gs.get("round", 1)), turn_name]
	_style_turn_pill(is_my_turn)
	action_label.text = str(gs.get("lastAction", "")).replace("\n", "  |  ")

	# Phân bổ vị trí quanh bàn giống Renderer.js
	if players_count == 2 and players.size() >= 2:
		left_player_box.visible = false
		right_player_box.visible = false
		top_player_box.visible = true
		_fill_opponent_panel(top_player_box, players[(local_idx + 1) % 2], (local_idx + 1) % 2, current_turn, gs)
	elif players.size() >= 4:
		left_player_box.visible = true
		right_player_box.visible = true
		top_player_box.visible = true
		_fill_opponent_panel(right_player_box, players[(local_idx + 1) % 4], (local_idx + 1) % 4, current_turn, gs)
		_fill_opponent_panel(top_player_box, players[(local_idx + 2) % 4], (local_idx + 2) % 4, current_turn, gs)
		_fill_opponent_panel(left_player_box, players[(local_idx + 3) % 4], (local_idx + 3) % 4, current_turn, gs)
	else:
		left_player_box.visible = false
		right_player_box.visible = false
		top_player_box.visible = false

	_render_table(gs, is_my_turn, animate_pop)
	_render_local_player(players, local_idx, is_my_turn, gs, animate_pop)
	_update_action_buttons(is_my_turn)
	_render_round_result(gs)

func _style_turn_pill(is_my_turn: bool) -> void:
	var pill := StyleBoxFlat.new()
	pill.bg_color = Color(0.05, 0.32, 0.22, 0.95) if is_my_turn else Color(0.14, 0.17, 0.24, 0.92)
	pill.border_color = Color(0.13, 0.83, 0.55) if is_my_turn else Color(0.98, 0.75, 0.14)
	pill.set_border_width_all(2)
	pill.set_corner_radius_all(18)
	pill.content_margin_left = 14
	pill.content_margin_right = 14
	pill.content_margin_top = 6
	pill.content_margin_bottom = 6
	turn_pill.add_theme_stylebox_override("panel", pill)

func _fill_opponent_panel(panel: PanelContainer, p: Dictionary, p_idx: int, current_turn: int, gs: Dictionary) -> void:
	for c in panel.get_children():
		c.queue_free()

	var is_turn := (p_idx == current_turn)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.16, 0.24, 0.9)
	style.border_color = Color(0.98, 0.75, 0.14) if is_turn else Color(0.28, 0.36, 0.46, 0.65)
	style.set_border_width_all(2 if is_turn else 1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var name_lbl := Label.new()
	name_lbl.text = "%s%s" % [str(p.get("name", "P%d" % (p_idx + 1))), " ★" if is_turn else ""]
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", Color(0.98, 0.75, 0.14) if is_turn else Color(0.95, 0.96, 0.98))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(name_lbl)

	var stat_lbl := Label.new()
	stat_lbl.text = "Điểm: %d  |  Tay: %d  |  Ăn: %d\n💰 %s" % [
		int(p.get("score", 0)),
		p.get("hand", []).size(),
		p.get("capturedCards", []).size(),
		_format_money(p.get("money", 10000000))
	]
	stat_lbl.add_theme_font_size_override("font_size", 11)
	stat_lbl.add_theme_color_override("font_color", Color(0.78, 0.84, 0.90))
	stat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(stat_lbl)

	# Lá bài tượng trưng + lá bí mật nếu đối thủ giữ
	var cards_row := HBoxContainer.new()
	cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cards_row.add_theme_constant_override("separation", 6)
	vbox.add_child(cards_row)

	var back_color := str(gs.get("cardBackColor", "blue"))
	var rep := CardViewScene.instantiate()
	rep.custom_minimum_size = Vector2(42, 60)
	cards_row.add_child(rep)
	rep.setup({}, true, false, false, false, back_color, "x%d" % p.get("hand", []).size())

	var secret_owner = gs.get("secretCardOwner", null)
	if secret_owner != null and int(secret_owner) == p_idx:
		var sec := CardViewScene.instantiate()
		sec.custom_minimum_size = Vector2(42, 60)
		cards_row.add_child(sec)
		var sec_revealed := bool(gs.get("secretCardRevealed", false))
		var sec_card = gs.get("secretCard", null)
		sec.setup(sec_card, not (sec_revealed and sec_card != null), false, false, false, back_color, "BÍ MẬT")

func _render_table(gs: Dictionary, is_my_turn: bool, animate_pop: bool) -> void:
	for c in table_grid.get_children():
		c.queue_free()

	var table_cards: Array = gs.get("tableCards", [])
	var capturable_map: Dictionary = current_payload.get("capturableMap", {})
	var allowed_table_ids: Array = capturable_map.get(selected_hand_id, []) if selected_hand_id != "" else []

	# Bố cục 9 cột x 2 hàng giống Renderer.js: Nọc ở vị trí 4 (cột giữa)
	var inner_indices := [1, 2, 3, 5, 6, 7, 10, 11, 12, 13, 14, 15]
	var edge_indices := [0, 8, 9, 16]
	var grid_items: Array = []
	grid_items.resize(18)
	for k in range(18):
		grid_items[k] = null
	grid_items[4] = "NOC"
	grid_items[13] = "NOC_BOTTOM"

	var inner_slot_idx := 0
	var edge_slot_idx := 0
	for i in range(table_cards.size()):
		if i < 12:
			# Tránh ô 13 (dùng cho nọc) bằng cách dịch sang danh sách 12 ô quanh nọc
			var safe_inner := [1, 2, 3, 5, 6, 7, 10, 11, 12, 14, 15, 16]
			grid_items[safe_inner[inner_slot_idx]] = table_cards[i]
			inner_slot_idx += 1
		elif edge_slot_idx < 4:
			var safe_edge := [0, 8, 9, 17]
			grid_items[safe_edge[edge_slot_idx]] = table_cards[i]
			edge_slot_idx += 1

	var deck_rem: int = int(gs.get("deckRemaining", gs.get("deck", []).size()))
	var back_color := str(gs.get("cardBackColor", "blue"))

	for idx in range(grid_items.size()):
		var item = grid_items[idx]
		if typeof(item) == TYPE_STRING and item == "NOC":
			var noc_card := CardViewScene.instantiate()
			noc_card.custom_minimum_size = Vector2(68, 96)
			table_grid.add_child(noc_card)
			noc_card.setup({}, true, false, false, false, back_color, "QUE (%d)" % deck_rem)
		elif typeof(item) == TYPE_STRING and item == "NOC_BOTTOM":
			var noc_info := PanelContainer.new()
			noc_info.custom_minimum_size = Vector2(68, 96)
			var st := StyleBoxFlat.new()
			st.bg_color = Color(0.04, 0.16, 0.11, 0.7)
			st.border_color = Color(0.76, 0.58, 0.22, 0.4)
			st.set_border_width_all(1)
			st.set_corner_radius_all(8)
			noc_info.add_theme_stylebox_override("panel", st)
			var lbl := Label.new()
			lbl.text = "NỌC\n%d lá" % deck_rem
			lbl.add_theme_font_size_override("font_size", 12)
			lbl.add_theme_color_override("font_color", Color(0.98, 0.82, 0.35))
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			noc_info.add_child(lbl)
			table_grid.add_child(noc_info)
		elif item != null and typeof(item) == TYPE_DICTIONARY:
			var cid := str(item.get("id", ""))
			var is_capturable := cid in allowed_table_ids
			var is_selected := (cid == selected_table_id)
			var card_node := CardViewScene.instantiate()
			card_node.custom_minimum_size = Vector2(68, 96)
			table_grid.add_child(card_node)
			card_node.setup(item, false, is_selected, is_capturable, is_my_turn and is_capturable)
			card_node.card_clicked.connect(_on_table_card_clicked)
			card_node.card_double_clicked.connect(_on_table_card_double_clicked)
			if animate_pop:
				card_node.play_pop_in(idx * 0.015)
		else:
			var empty_slot := Panel.new()
			empty_slot.custom_minimum_size = Vector2(68, 96)
			var est := StyleBoxFlat.new()
			est.bg_color = Color(0.03, 0.14, 0.09, 0.35)
			est.border_color = Color(0.2, 0.45, 0.32, 0.35)
			est.set_border_width_all(1)
			est.set_corner_radius_all(8)
			empty_slot.add_theme_stylebox_override("panel", est)
			table_grid.add_child(empty_slot)

func _render_local_player(players: Array, local_idx: int, is_my_turn: bool, gs: Dictionary, animate_pop: bool) -> void:
	for c in hand_box.get_children():
		c.queue_free()
	for c in local_captured_box.get_children():
		c.queue_free()

	if local_idx < 0 or local_idx >= players.size():
		return

	var p: Dictionary = players[local_idx]
	var captured: Array = p.get("capturedCards", [])
	local_info_label.text = "%s (Bạn)  •  💰 %s VNĐ  •  Điểm: %d  •  Đã ăn: %d lá" % [
		str(p.get("name", "Bạn")),
		_format_money(p.get("money", 10000000)),
		int(p.get("score", 0)),
		captured.size()
	]

	for c in captured:
		if typeof(c) != TYPE_DICTIONARY:
			continue
		var mini := Label.new()
		var s := str(c.get("suit", ""))
		mini.text = " %s%s " % [str(c.get("rank", "")), SUIT_SYMBOLS.get(s, s)]
		mini.add_theme_font_size_override("font_size", 11)
		var is_red := (s == "H" or s == "D")
		mini.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45) if is_red else Color(0.9, 0.94, 0.98))
		local_captured_box.add_child(mini)

	var hand: Array = p.get("hand", [])
	for i in range(hand.size()):
		var item = hand[i]
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var cid := str(item.get("id", ""))
		var card_node := CardViewScene.instantiate()
		card_node.custom_minimum_size = Vector2(78, 112)
		hand_box.add_child(card_node)
		card_node.setup(item, false, cid == selected_hand_id, false, is_my_turn)
		card_node.card_clicked.connect(_on_hand_card_clicked)
		card_node.card_double_clicked.connect(_on_hand_card_double_clicked)
		if animate_pop:
			card_node.play_pop_in(i * 0.03)

	# Lá bí mật nếu người chơi local giữ
	var secret_owner = gs.get("secretCardOwner", null)
	if secret_owner != null and int(secret_owner) == local_idx:
		var sec_node := CardViewScene.instantiate()
		sec_node.custom_minimum_size = Vector2(78, 112)
		hand_box.add_child(sec_node)
		var is_rev := bool(gs.get("secretCardRevealed", false)) or secret_card_open
		var sec_card = gs.get("secretCard", null)
		sec_node.setup(sec_card, not (is_rev and sec_card != null), false, false, not bool(gs.get("secretCardRevealed", false)), str(gs.get("cardBackColor", "blue")), "BÍ MẬT")
		sec_node.card_clicked.connect(func(_id):
			secret_card_open = not secret_card_open
			_render(false)
		)

func _on_hand_card_clicked(cid: String) -> void:
	selected_hand_id = "" if selected_hand_id == cid else cid
	selected_table_id = ""
	_render(false)

func _on_hand_card_double_clicked(cid: String) -> void:
	selected_hand_id = cid
	var capturable_map: Dictionary = current_payload.get("capturableMap", {})
	var allowed: Array = capturable_map.get(cid, [])
	if allowed.size() == 0:
		JSBridge.play_turn(cid, "")
	elif allowed.size() == 1:
		JSBridge.play_turn(cid, str(allowed[0]))
	else:
		_render(false)

func _on_table_card_clicked(cid: String) -> void:
	selected_table_id = "" if selected_table_id == cid else cid
	_render(false)

func _on_table_card_double_clicked(cid: String) -> void:
	if selected_hand_id != "":
		JSBridge.play_turn(selected_hand_id, cid)

func _update_action_buttons(is_my_turn: bool) -> void:
	clear_btn.disabled = (selected_hand_id == "" and selected_table_id == "")
	if not is_my_turn or selected_hand_id == "":
		play_btn.disabled = true
		return
	var capturable_map: Dictionary = current_payload.get("capturableMap", {})
	var allowed: Array = capturable_map.get(selected_hand_id, [])
	play_btn.disabled = (allowed.size() > 0 and selected_table_id == "")

func _on_play_pressed() -> void:
	if selected_hand_id == "":
		return
	JSBridge.play_turn(selected_hand_id, selected_table_id)

func _on_clear_pressed() -> void:
	selected_hand_id = ""
	selected_table_id = ""
	_render(false)

func _render_round_result(gs: Dictionary) -> void:
	var result = gs.get("roundResult", null)
	if result == null or typeof(result) != TYPE_DICTIONARY:
		result_overlay.visible = false
		return

	result_overlay.visible = true
	for c in result_grid.get_children():
		c.queue_free()

	var players: Array = gs.get("players", [])
	var settlement: Array = result.get("settlement", [])
	var card_scores: Array = result.get("cardScores", [])
	var winner_idx := int(result.get("winnerIndex", -1))
	var secret_card = gs.get("secretCard", null)
	var secret_owner = gs.get("secretCardOwner", null)
	var secret_bonus := int(gs.get("secretCardBonus", 0))

	if secret_card != null and typeof(secret_card) == TYPE_DICTIONARY:
		var s_suit := str(secret_card.get("suit", ""))
		var owner_name := str(players[int(secret_owner)].get("name", "")) if secret_owner != null and int(secret_owner) < players.size() else "---"
		result_secret_label.text = "Lá Bí Mật: %s%s  |  Sở hữu: %s  |  Thưởng: +%d điểm" % [
			str(secret_card.get("rank", "")),
			SUIT_SYMBOLS.get(s_suit, s_suit),
			owner_name,
			secret_bonus
		]
	else:
		result_secret_label.text = ""

	for i in range(players.size()):
		var p: Dictionary = players[i]
		var profit := int(settlement[i]) if i < settlement.size() else 0
		var c_score := int(card_scores[i]) if i < card_scores.size() else 0
		var is_win := (i == winner_idx)

		var card_box := PanelContainer.new()
		card_box.custom_minimum_size = Vector2(180, 0)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.11, 0.22, 0.16, 0.96) if is_win else Color(0.10, 0.13, 0.20, 0.96)
		st.border_color = Color(0.98, 0.75, 0.14) if is_win else Color(0.35, 0.42, 0.52)
		st.set_border_width_all(2 if is_win else 1)
		st.set_corner_radius_all(10)
		st.content_margin_left = 12
		st.content_margin_right = 12
		st.content_margin_top = 10
		st.content_margin_bottom = 10
		card_box.add_theme_stylebox_override("panel", st)

		var lbl := Label.new()
		var sign := "+" if profit > 0 else ""
		lbl.text = "%s%s\nĐiểm bài: %d\nTổng kết: %s%d\n💰 %s VNĐ" % [
			"🏆 " if is_win else "",
			str(p.get("name", "P%d" % (i + 1))),
			c_score,
			sign,
			profit,
			_format_money(p.get("money", 10000000))
		]
		lbl.add_theme_font_size_override("font_size", 13)
		card_box.add_child(lbl)
		result_grid.add_child(card_box)

func _format_money(amount: Variant) -> String:
	var s := str(int(amount))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0 and s[i - 1] != "-":
			out = "." + out
	return out
