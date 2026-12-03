extends Control
## Development-only combat playback client connecting to FastAPI REST + WebSocket battle server.

@onready var _board: DevCombatBoardCanvas = %CombatBoardCanvas
@onready var _header_label: Label = %HeaderLabel
@onready var _score_label: Label = %ScoreLabel
@onready var _result_banner: Label = %ResultBanner
@onready var _log_label: Label = %EventLogLabel
@onready var _start_btn: Button = %StartBattleBtn
@onready var _reconnect_btn: Button = %ReconnectBtn
@onready var _http: HTTPRequest = %HttpRequest

var _ws: WebSocketPeer = WebSocketPeer.new()
var _ws_connected: bool = false
var _battle_id: String = ""
var _last_sequence: int = 0
var _log_lines: PackedStringArray = []


func _ready() -> void:
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null:
		layout_direction = loc.get_layout_direction()
	_start_btn.pressed.connect(_on_start_battle_pressed)
	_reconnect_btn.pressed.connect(_on_reconnect_pressed)
	_http.request_completed.connect(_on_http_completed)
	_result_banner.visible = false


func _api_base() -> String:
	var cfg := get_node_or_null("/root/AppConfig")
	return cfg.api_base_url if cfg != null else "http://127.0.0.1:6000"


func _ws_base() -> String:
	var cfg := get_node_or_null("/root/AppConfig")
	return cfg.ws_base_url if cfg != null else "ws://127.0.0.1:6000"


func _on_start_battle_pressed() -> void:
	_result_banner.visible = false
	_log_lines.clear()
	_last_sequence = 0
	var url := "%s/api/v1/battles" % _api_base()
	var body := JSON.stringify({
		"player_a_id": "player_a",
		"player_b_id": "player_b",
		"tick_ms": 250,
		"max_ticks": 180,
		"battle_seed": "combat-demo-%d" % Time.get_ticks_msec(),
		"auto_run": true,
	})
	var err := _http.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		_append_log("HTTP request failed to start (%d). Is FastAPI running?" % err)
	else:
		_append_log("Requesting authoritative battle from %s..." % url)


func _on_reconnect_pressed() -> void:
	if _battle_id.is_empty():
		return
	_ws.close()
	_ws_connected = false
	_connect_ws()


func _on_http_completed(_result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code != 201:
		_append_log("Server returned HTTP %d. Start FastAPI first (uvicorn app.main:app)." % response_code)
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary):
		_append_log("Invalid snapshot JSON from server.")
		return

	var snap: Dictionary = parsed
	_battle_id = str(snap["battle_id"])
	_last_sequence = int(snap.get("latest_sequence", 0))
	_board.load_initial_snapshot(snap)
	_header_label.text = "[DEV COMBAT] Battle %s | Tick %d/%d" % [
		_battle_id, int(snap["tick"]), int(snap["max_ticks"])
	]
	_reconnect_btn.disabled = false
	_connect_ws()


func _connect_ws() -> void:
	var ws_url := "%s/ws/v1/battles/%s?player_id=player_a&after_sequence=%d" % [
		_ws_base(), _battle_id, _last_sequence
	]
	var err := _ws.connect_to_url(ws_url)
	if err != OK:
		_append_log("WebSocket connect failed (%d)" % err)
	else:
		_ws_connected = true
		_append_log("Connecting WS to %s" % ws_url)


func _process(_delta: float) -> void:
	if not _ws_connected:
		return
	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		while _ws.get_available_packet_count() > 0:
			var text := _ws.get_packet().get_string_from_utf8()
			_handle_ws_message(text)
	elif state == WebSocketPeer.STATE_CLOSED:
		_ws_connected = false
		_append_log("WebSocket closed (code=%d)." % _ws.get_close_code())


func _handle_ws_message(raw_text: String) -> void:
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return
	var msg: Dictionary = parsed
	var msg_type := str(msg.get("type", ""))
	var payload: Dictionary = msg.get("payload", {})

	if msg_type == "MATCH_STATE":
		_board.load_initial_snapshot(payload)
		_last_sequence = int(payload.get("latest_sequence", _last_sequence))
		for ev in payload.get("missed_events", []):
			_process_event(ev)
	elif msg_type == "BATTLE_EVENT_BATCH":
		_header_label.text = "[DEV COMBAT] Battle %s | Tick %d" % [
			_battle_id, int(payload.get("tick", 0))
		]
		for ev in payload.get("events", []):
			_process_event(ev)


func _process_event(ev: Dictionary) -> void:
	_last_sequence = maxi(_last_sequence, int(ev.get("sequence", 0)))
	_board.apply_server_event(ev)

	var ev_type := str(ev.get("event_type", ""))
	var tick := int(ev.get("tick", 0))
	var payload: Dictionary = ev.get("payload", {})
	if ev_type == "ObjectiveScored":
		var scores: Dictionary = payload.get("scores", {})
		_score_label.text = "Objective Score  A: %d  |  B: %d" % [
			int(scores.get("A", 0)), int(scores.get("B", 0))
		]
	elif ev_type == "BattleEnded":
		var winner: Variant = payload.get("winner_side", null)
		var reason := str(payload.get("reason", ""))
		_result_banner.visible = true
		if winner == null:
			_result_banner.text = "DRAW (%s) in %d ticks" % [reason, int(payload.get("total_ticks", tick))]
		else:
			_result_banner.text = "PLAYER %s VICTORY (%s) in %d ticks" % [str(winner), reason, int(payload.get("total_ticks", tick))]

	if ev_type in ["BattleStarted", "UnitMoved", "DamageApplied", "CriticalHit", "UnitDied", "ObjectiveCaptured", "ObjectiveScored", "BattleEnded"]:
		_append_log("[t=%d #%d] %s" % [tick, _last_sequence, ev_type])


func _append_log(line: String) -> void:
	_log_lines.append(line)
	if _log_lines.size() > 8:
		_log_lines = _log_lines.slice(_log_lines.size() - 8)
	_log_label.text = "\n".join(_log_lines)
