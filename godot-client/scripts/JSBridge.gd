extends Node

signal state_received(payload: Dictionary)

var _receive_cb = null
var _bridge = null

func _ready() -> void:
	if OS.has_feature("web"):
		_setup_web_bridge()
	else:
		# Khi chạy thử trực tiếp trong Godot Editor, nạp dữ liệu mẫu để preview UI
		call_deferred("_emit_mock_state")

func _setup_web_bridge() -> void:
	var window = JavaScriptBridge.get_interface("window")
	if window == null:
		return
	_receive_cb = JavaScriptBridge.create_callback(_on_js_state)
	window.godotReceiveState = _receive_cb
	_bridge = JavaScriptBridge.get_interface("CaucaBridge")
	if _bridge != null:
		_bridge.onGodotReady()
		var cached: String = str(_bridge.getLatestStateJson())
		if cached != "":
			_parse_and_emit(cached)

func _on_js_state(args: Array) -> void:
	if args.size() > 0:
		_parse_and_emit(str(args[0]))

func _parse_and_emit(json_str: String) -> void:
	var parsed = JSON.parse_string(json_str)
	if typeof(parsed) == TYPE_DICTIONARY:
		state_received.emit(parsed)

func play_turn(hand_card_id: String, table_card_id: String = "") -> void:
	if OS.has_feature("web") and _bridge != null:
		if table_card_id == "":
			_bridge.playTurn(hand_card_id, null)
		else:
			_bridge.playTurn(hand_card_id, table_card_id)
	else:
		print("[MockBridge] playTurn:", hand_card_id, table_card_id)

func reset_game() -> void:
	if OS.has_feature("web") and _bridge != null:
		_bridge.resetGame()
	else:
		print("[MockBridge] resetGame")

func leave_game() -> void:
	if OS.has_feature("web") and _bridge != null:
		_bridge.leaveGame()
	else:
		print("[MockBridge] leaveGame")

func _emit_mock_state() -> void:
	var mock := {
		"localPlayerIndex": 0,
		"capturableMap": {
			"7H": ["3S"],
			"QS": ["QD"]
		},
		"gameState": {
			"status": "PLAYING",
			"round": 1,
			"currentPlayerIndex": 0,
			"hostPlayerIndex": 0,
			"deckRemaining": 24,
			"cardBackColor": "blue",
			"lastAction": "Chế độ xem trước trong Godot Editor",
			"modeConfig": {"id": "OFFLINE_2", "name": "Offline 2 Người", "players": 2},
			"players": [
				{
					"id": 1, "name": "NV1 (Bạn)", "score": 25, "accumulatedScore": 25,
					"hand": [
						{"id": "7H", "rank": "7", "suit": "H", "isRed": true, "score": 7},
						{"id": "QS", "rank": "Q", "suit": "S", "isRed": false, "score": 0},
						{"id": "AH", "rank": "A", "suit": "H", "isRed": true, "score": 20}
					],
					"capturedCards": []
				},
				{
					"id": 2, "name": "AI BOT", "score": 10, "accumulatedScore": 10,
					"hand": [{}, {}, {}],
					"capturedCards": []
				}
			],
			"tableCards": [
				{"id": "3S", "rank": "3", "suit": "S", "isRed": false, "score": 0},
				{"id": "QD", "rank": "Q", "suit": "D", "isRed": true, "score": 10},
				{"id": "9H", "rank": "9", "suit": "H", "isRed": true, "score": 10},
				null,
				{"id": "KD", "rank": "K", "suit": "D", "isRed": true, "score": 10}
			]
		}
	}
	state_received.emit(mock)
