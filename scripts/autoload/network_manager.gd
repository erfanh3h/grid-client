extends Node
## Manages guest authentication, matchmaking, HTTP match creation, and WebSocket synchronization.
## Supports both Practice matches and 2-player PvP matches with snapshot/delta/resync recovery.

const PING_INTERVAL_SEC := 5.0
const RECONNECT_DELAY_SEC := 2.0

var _http: HTTPRequest
var _http_kind: String = ""
var _ws: WebSocketPeer = WebSocketPeer.new()
var _ws_active: bool = false
var _is_connected: bool = false

var _access_token: String = ""
var _display_name: String = "Commander"
var _player_id: String = "player_a"
var _match_id: String = ""
var _is_pvp_mode: bool = false

var _last_sequence: int = 0
var _state_version: int = 0
var _last_battle_event_seq: int = 0
var _latest_snapshot: Dictionary = {}
var _req_counter: int = 0
var _ping_timer: float = 0.0
var _reconnect_timer: float = 0.0
var _should_reconnect: bool = false


func _ready() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_http_completed)


func is_ws_connected() -> bool:
	return _is_connected


func is_pvp_match() -> bool:
	return _is_pvp_mode


func get_active_match_id() -> String:
	return _match_id


func get_player_id() -> String:
	return _player_id


func has_guest_session() -> bool:
	return not _access_token.is_empty()


func _prepare_http(kind: String) -> void:
	_http.cancel_request()
	_http_kind = kind


func login_guest(display_name: String = "Commander") -> void:
	_display_name = display_name.strip_edges()
	if _display_name.is_empty():
		_display_name = "Commander"
	_prepare_http("guest_auth")
	var loc_mgr := get_node_or_null("/root/LocalizationManager")
	var pref_lang := "fa-IR"
	if loc_mgr != null and loc_mgr.has_method("get_locale"):
		pref_lang = str(loc_mgr.get_locale())
	var url := "%s/api/v1/auth/guest" % AppConfig.api_base_url
	var body := JSON.stringify({
		"display_name": _display_name,
		"preferred_language": pref_lang,
	})
	var err := _http.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		EventBus.network_error_occurred.emit("Failed to reach auth endpoint (%d)." % err)


func join_matchmaking_queue() -> void:
	if _access_token.is_empty():
		EventBus.network_error_occurred.emit("Authenticate guest session first.")
		return
	_prepare_http("mm_join")
	var url := "%s/api/v1/matchmaking/queue" % AppConfig.api_base_url
	var headers := ["Content-Type: application/json", "Authorization: Bearer %s" % _access_token]
	var err := _http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify({"mode": "CASUAL"}))
	if err != OK:
		EventBus.network_error_occurred.emit("Failed to join queue (%d)." % err)


func poll_matchmaking_status() -> void:
	if _access_token.is_empty():
		return
	_prepare_http("mm_status")
	var url := "%s/api/v1/matchmaking/status" % AppConfig.api_base_url
	var headers := ["Authorization: Bearer %s" % _access_token]
	_http.request(url, headers, HTTPClient.METHOD_GET)


func cancel_matchmaking_queue() -> void:
	if _access_token.is_empty():
		return
	_prepare_http("mm_cancel")
	var url := "%s/api/v1/matchmaking/queue" % AppConfig.api_base_url
	var headers := ["Authorization: Bearer %s" % _access_token]
	_http.request(url, headers, HTTPClient.METHOD_DELETE)


func enter_pvp_match(match_id: String) -> void:
	_is_pvp_mode = true
	_match_id = match_id
	_last_sequence = 0
	_state_version = 0
	_last_battle_event_seq = 0
	connect_to_match(match_id, _player_id)


func create_test_match(
	player_id: String = "player_a",
	planning_seconds: int = 20,
	bot_difficulty: String = ""
) -> void:
	_is_pvp_mode = false
	_player_id = player_id
	_should_reconnect = false
	_close_ws()
	_last_sequence = 0
	_state_version = 0
	_last_battle_event_seq = 0

	var diff := bot_difficulty if not bot_difficulty.is_empty() else AppConfig.selected_bot_difficulty
	_prepare_http("create_practice")
	var url := "%s/api/v1/matches/test" % AppConfig.api_base_url
	var req_payload := {
		"player_a_id": player_id,
		"player_b_id": "bot_practice",
		"planning_seconds": planning_seconds,
		"auto_opponent": true,
		"bot_difficulty": diff,
		"auto_timers": true,
	}
	if AppConfig.selected_hero_deck.size() == 5:
		req_payload["player_deck"] = Array(AppConfig.selected_hero_deck)
	var body := JSON.stringify(req_payload)
	var err := _http.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		EventBus.network_error_occurred.emit("Failed to reach backend at %s (err=%d)." % [url, err])


func consume_latest_snapshot() -> Dictionary:
	var copy := _latest_snapshot.duplicate(true)
	_latest_snapshot.clear()
	return copy


func leave_match() -> void:
	_should_reconnect = false
	_close_ws()
	_match_id = ""
	_is_pvp_mode = false
	_last_sequence = 0
	_state_version = 0
	_last_battle_event_seq = 0
	_latest_snapshot.clear()


func connect_to_match(match_id: String, player_id: String = "player_a") -> void:
	_match_id = match_id
	_player_id = player_id
	_should_reconnect = true
	_open_ws()


func _open_ws() -> void:
	if _match_id.is_empty():
		return
	_close_ws()
	var url := "%s/ws/v1/matches/%s?player_id=%s&after_sequence=%d" % [
		AppConfig.ws_base_url,
		_match_id,
		_player_id,
		_last_sequence,
	]
	if _is_pvp_mode and _state_version > 0:
		url += "&state_version=%d" % _state_version
	if _is_pvp_mode and not _access_token.is_empty():
		_ws.handshake_headers = PackedStringArray(["Authorization: Bearer %s" % _access_token])
	else:
		_ws.handshake_headers = PackedStringArray()

	var err := _ws.connect_to_url(url)
	if err != OK:
		_is_connected = false
		EventBus.network_status_changed.emit(false)
		_reconnect_timer = RECONNECT_DELAY_SEC
	else:
		_ws_active = true


func _close_ws() -> void:
	if _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_ws.close()
	_ws_active = false
	if _is_connected:
		_is_connected = false
		EventBus.network_status_changed.emit(false)


func _next_request_id() -> String:
	_req_counter += 1
	return "req_%s_%d_%d" % [_player_id, Time.get_ticks_msec(), _req_counter]


func send_action(action_type: String, payload: Dictionary = {}) -> void:
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		EventBus.match_action_rejected.emit("OFFLINE", "Connection is not ready; reconnecting...")
		return
	var envelope := {
		"protocol_version": AppConfig.PROTOCOL_VERSION,
		"type": action_type,
		"request_id": _next_request_id(),
		"match_id": _match_id,
		"payload": payload,
	}
	_ws.send_text(JSON.stringify(envelope))


func send_deploy_unit(offer_choice_index: int, coord: Vector2i) -> void:
	send_action("DEPLOY_UNIT", {
		"offer_choice_index": offer_choice_index,
		"q": coord.x,
		"r": coord.y,
	})


func send_reposition_unit(unit_id: String, coord: Vector2i) -> void:
	send_action("REPOSITION_UNIT", {
		"unit_id": unit_id,
		"q": coord.x,
		"r": coord.y,
	})


func send_swap_units(unit_a_id: String, unit_b_id: String) -> void:
	send_action("SWAP_UNITS", {
		"unit_a_id": unit_a_id,
		"unit_b_id": unit_b_id,
	})


func send_reroll_draft() -> void:
	send_action("REROLL_DRAFT", {})


func send_merge_units(
	unit_a_id: String,
	unit_b_id: String,
	specialization: String,
	target_coord: Vector2i
) -> void:
	send_action("MERGE_UNITS", {
		"unit_a_id": unit_a_id,
		"unit_b_id": unit_b_id,
		"specialization": specialization,
		"target_q": target_coord.x,
		"target_r": target_coord.y,
	})


func send_select_command(command_type: String, target_objective: Variant = null) -> void:
	send_action("SELECT_COMMAND", {
		"command_type": command_type,
		"target_objective": target_objective,
	})


func send_lock_deployment() -> void:
	send_action("LOCK_DEPLOYMENT", {})


func send_next_round() -> void:
	_last_battle_event_seq = 0
	send_action("NEXT_ROUND", {})


func request_state_sync() -> void:
	send_action("REQUEST_STATE", {"last_seen_sequence": _last_sequence})


func _process(delta: float) -> void:
	if _should_reconnect and not _ws_active:
		_reconnect_timer -= delta
		if _reconnect_timer <= 0.0:
			_reconnect_timer = RECONNECT_DELAY_SEC
			_open_ws()
		return

	if not _ws_active:
		return

	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		if not _is_connected:
			_is_connected = true
			_ping_timer = PING_INTERVAL_SEC
			EventBus.network_status_changed.emit(true)
			if _is_pvp_mode and _latest_snapshot.is_empty():
				request_state_sync()
		_ping_timer -= delta
		if _ping_timer <= 0.0:
			_ping_timer = PING_INTERVAL_SEC
			send_action("PING", {"client_time_ms": Time.get_ticks_msec()})

		while _ws.get_available_packet_count() > 0:
			var raw := _ws.get_packet().get_string_from_utf8()
			_dispatch_ws_message(raw)
	elif state == WebSocketPeer.STATE_CLOSED:
		_ws_active = false
		if _is_connected:
			_is_connected = false
			EventBus.network_status_changed.emit(false)
		if _should_reconnect:
			_reconnect_timer = RECONNECT_DELAY_SEC


func _on_http_completed(
	_result: int,
	response_code: int,
	_headers: PackedStringArray,
	body: PackedByteArray
) -> void:
	var raw := body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(raw)

	match _http_kind:
		"guest_auth":
			if response_code != 201 or not (parsed is Dictionary):
				EventBus.network_error_occurred.emit("Guest auth failed (HTTP %d)." % response_code)
				return
			var d: Dictionary = parsed
			_access_token = str(d.get("access_token", ""))
			_player_id = str(d.get("player_id", _player_id))
			_display_name = str(d.get("display_name", _display_name))
			EventBus.guest_session_ready.emit(_player_id, _display_name)
		"mm_join", "mm_status", "mm_cancel":
			if response_code >= 400 or not (parsed is Dictionary):
				EventBus.network_error_occurred.emit("Matchmaking error (HTTP %d): %s" % [response_code, raw])
				return
			var mm: Dictionary = parsed
			EventBus.matchmaking_status_updated.emit(mm)
			if str(mm.get("status", "")) == "MATCH_FOUND":
				EventBus.match_found.emit(mm)
		"create_practice":
			if response_code != 201 or not (parsed is Dictionary):
				EventBus.network_error_occurred.emit(
					"Match creation failed (HTTP %d). Start FastAPI on %s.\n%s"
					% [response_code, AppConfig.api_base_url, raw]
				)
				return
			var snap: Dictionary = parsed
			_match_id = str(snap.get("match_id", ""))
			_last_sequence = int(snap.get("latest_sequence", 0))
			EventBus.match_created.emit(snap)
			connect_to_match(_match_id, _player_id)


func _dispatch_ws_message(raw_text: String) -> void:
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return
	var msg: Dictionary = parsed
	var msg_type := str(msg.get("type", ""))
	var seq := int(msg.get("sequence", 0))
	var sv := int(msg.get("state_version", 0))
	if sv > 0:
		_state_version = maxi(_state_version, sv)

	if seq > 0:
		if seq <= _last_sequence and not msg_type in ["MATCH_STATE", "STATE_SNAPSHOT", "PONG", "RESYNC_REQUIRED"]:
			return
		_last_sequence = maxi(_last_sequence, seq)

	var payload: Dictionary = msg.get("payload", {})
	match msg_type:
		"MATCH_STATE", "STATE_SNAPSHOT":
			_last_sequence = maxi(_last_sequence, int(payload.get("latest_sequence", 0)))
			_state_version = maxi(_state_version, int(payload.get("state_version", 0)))
			_latest_snapshot = payload.duplicate(true)
			EventBus.match_state_received.emit(payload)
			for missed in payload.get("missed_events", []):
				if missed is Dictionary:
					_dispatch_ws_message(JSON.stringify(missed))
		"STATE_DELTA":
			EventBus.state_delta_received.emit(payload)
		"RESYNC_REQUIRED":
			request_state_sync()
		"DEPLOYMENT_ACK", "DRAFT_OFFER", "COMMAND_ACK", "ACTION_ACCEPTED":
			EventBus.match_action_acked.emit(str(payload.get("action", msg_type)), payload)
		"COMMAND_REJECTED", "ACTION_REJECTED":
			var rej_code := str(payload.get("code", "REJECTED"))
			var rej_msg := LocalizationManager.translate_error(
				rej_code,
				str(payload.get("reason", "Action rejected by server."))
			)
			EventBus.match_action_rejected.emit(rej_code, rej_msg)
		"PHASE_CHANGED", "PREPARATION_STARTED", "COMBAT_STARTED":
			if msg_type == "COMBAT_STARTED":
				payload["phase"] = "BATTLE"
				_last_battle_event_seq = 0
			elif msg_type == "PREPARATION_STARTED":
				payload["phase"] = "PLANNING"
				_last_battle_event_seq = 0
			elif str(payload.get("phase", "")) in ["PLANNING", "BATTLE"]:
				_last_battle_event_seq = 0
			EventBus.phase_changed.emit(payload)
		"PLAYER_READY":
			EventBus.player_ready_changed.emit(payload)
		"FORMATION_REVEALED":
			EventBus.formation_revealed.emit(payload)
		"BATTLE_EVENT_BATCH", "COMBAT_EVENT":
			var filtered: Array = []
			for ev in payload.get("events", []):
				var ev_seq := int(ev.get("sequence", 0))
				if ev_seq > _last_battle_event_seq:
					_last_battle_event_seq = ev_seq
					filtered.append(ev)
			if not filtered.is_empty():
				EventBus.battle_event_batch_received.emit(filtered)
		"ROUND_RESULT":
			EventBus.round_result_received.emit(payload)
		"MATCH_RESULT", "MATCH_FINISHED":
			EventBus.match_result_received.emit(payload)
		"PLAYER_DISCONNECTED":
			EventBus.opponent_connection_changed.emit(false, payload)
		"PLAYER_RECONNECTED":
			EventBus.opponent_connection_changed.emit(true, payload)
		"ERROR":
			var err_code := str(payload.get("code", "UNKNOWN"))
			var err_msg := LocalizationManager.translate_error(
				err_code,
				str(payload.get("message", "Server error."))
			)
			EventBus.network_error_occurred.emit(err_msg)


func update_language_preference(locale_code: String) -> void:
	if _access_token.is_empty():
		return
	_api_request(
		"/api/v1/profile/me/language",
		HTTPClient.METHOD_PUT,
		{"preferred_language": locale_code},
		func(_d: Dictionary) -> void:
			EventBus.language_synced.emit(locale_code)
	)


func fetch_profile() -> void:
	_api_request("/api/v1/profile/me", HTTPClient.METHOD_GET, {}, func(d: Dictionary) -> void:
		EventBus.profile_loaded.emit(d)
	)


func update_profile(updates: Dictionary) -> void:
	_api_request("/api/v1/profile/me", HTTPClient.METHOD_PATCH, updates, func(d: Dictionary) -> void:
		EventBus.profile_loaded.emit(d)
	)


func fetch_wallet() -> void:
	_api_request("/api/v1/wallet/me", HTTPClient.METHOD_GET, {}, func(d: Dictionary) -> void:
		EventBus.wallet_loaded.emit(d)
	)


func fetch_transactions(limit: int = 20, offset: int = 0) -> void:
	var path := "/api/v1/wallet/transactions?limit=%d&offset=%d" % [limit, offset]
	_api_request(path, HTTPClient.METHOD_GET, {}, func(d: Dictionary) -> void:
		EventBus.transactions_loaded.emit(d)
	)


func fetch_progression() -> void:
	_api_request("/api/v1/progression/me", HTTPClient.METHOD_GET, {}, func(d: Dictionary) -> void:
		EventBus.progression_loaded.emit(d)
	)


func fetch_statistics() -> void:
	_api_request("/api/v1/statistics/me", HTTPClient.METHOD_GET, {}, func(d: Dictionary) -> void:
		EventBus.statistics_loaded.emit(d)
	)


func fetch_achievements() -> void:
	_api_request("/api/v1/achievements/me", HTTPClient.METHOD_GET, {}, func(d: Dictionary) -> void:
		EventBus.achievements_loaded.emit(d.get("items", []))
	)


func claim_achievement(achievement_id: String) -> void:
	var path := "/api/v1/achievements/%s/claim" % achievement_id
	_api_request(path, HTTPClient.METHOD_POST, {}, func(d: Dictionary) -> void:
		EventBus.achievement_claimed.emit(d)
	)


func fetch_daily_rewards() -> void:
	_api_request("/api/v1/rewards/daily", HTTPClient.METHOD_GET, {}, func(d: Dictionary) -> void:
		EventBus.daily_rewards_loaded.emit(d)
	)


func claim_daily_reward() -> void:
	_api_request("/api/v1/rewards/daily/claim", HTTPClient.METHOD_POST, {}, func(d: Dictionary) -> void:
		EventBus.daily_reward_claimed.emit(d)
	)


func fetch_unlocks() -> void:
	_api_request("/api/v1/unlocks/me", HTTPClient.METHOD_GET, {}, func(d: Dictionary) -> void:
		EventBus.unlocks_loaded.emit(d)
	)


func acquire_unlock(unlock_id: String) -> void:
	var path := "/api/v1/unlocks/%s/acquire" % unlock_id
	_api_request(path, HTTPClient.METHOD_POST, {}, func(d: Dictionary) -> void:
		EventBus.unlock_acquired.emit(d)
	)


func fetch_match_history(limit: int = 10, offset: int = 0) -> void:
	var path := "/api/v1/history/me?limit=%d&offset=%d" % [limit, offset]
	_api_request(path, HTTPClient.METHOD_GET, {}, func(d: Dictionary) -> void:
		EventBus.match_history_loaded.emit(d)
	)


func fetch_hero_deck() -> void:
	_api_request("/api/v1/deck/me", HTTPClient.METHOD_GET, {}, func(d: Dictionary) -> void:
		var dt: Variant = d.get("deck_unit_types", [])
		if dt is Array and (dt as Array).size() == 5:
			AppConfig.selected_hero_deck = PackedStringArray(dt)
		EventBus.deck_loaded.emit(d)
	)


func update_hero_deck(deck_unit_types: PackedStringArray) -> void:
	var payload := {"deck_unit_types": Array(deck_unit_types)}
	_api_request("/api/v1/deck/me", HTTPClient.METHOD_PUT, payload, func(d: Dictionary) -> void:
		var dt: Variant = d.get("deck_unit_types", [])
		if dt is Array and (dt as Array).size() == 5:
			AppConfig.selected_hero_deck = PackedStringArray(dt)
		EventBus.deck_updated.emit(d)
	)


func fetch_trophy_road() -> void:
	_api_request("/api/v1/trophy-road/me", HTTPClient.METHOD_GET, {}, func(d: Dictionary) -> void:
		EventBus.trophy_road_loaded.emit(d)
	)


func claim_trophy_milestone(milestone_id: String) -> void:
	var path := "/api/v1/trophy-road/%s/claim" % milestone_id
	_api_request(path, HTTPClient.METHOD_POST, {}, func(d: Dictionary) -> void:
		EventBus.trophy_milestone_claimed.emit(d)
	)


func _api_request(
	path: String,
	method: HTTPClient.Method,
	payload: Dictionary,
	on_success: Callable,
) -> void:
	if _access_token.is_empty():
		EventBus.network_error_occurred.emit(LocalizationManager.translate("MM_SIGNING_IN"))
		return
	var req := HTTPRequest.new()
	add_child(req)
	req.request_completed.connect(
		func(_res: int, code: int, _hdrs: PackedStringArray, body: PackedByteArray) -> void:
			req.queue_free()
			var raw := body.get_string_from_utf8()
			var parsed: Variant = JSON.parse_string(raw)
			if code >= 200 and code < 300 and parsed is Dictionary:
				on_success.call(parsed as Dictionary)
			else:
				var err_code := "UNKNOWN"
				var fallback := "HTTP %d" % code
				if parsed is Dictionary and (parsed as Dictionary).has("error"):
					var err_obj: Dictionary = (parsed as Dictionary)["error"]
					err_code = str(err_obj.get("code", "UNKNOWN"))
					fallback = str(err_obj.get("message", fallback))
				EventBus.network_error_occurred.emit(
					LocalizationManager.translate_error(err_code, fallback)
				)
	)
	var url := "%s%s" % [AppConfig.api_base_url, path]
	var headers := ["Authorization: Bearer %s" % _access_token]
	var body_str := ""
	if method != HTTPClient.METHOD_GET:
		headers.append("Content-Type: application/json")
		if not payload.is_empty():
			body_str = JSON.stringify(payload)
	var err := req.request(url, headers, method, body_str)
	if err != OK:
		req.queue_free()
		EventBus.network_error_occurred.emit(LocalizationManager.translate("ERR_UNKNOWN"))
