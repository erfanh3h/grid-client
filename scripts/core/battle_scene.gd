extends Node
## Main playable match scene coordinating 3D Battlefield, Preparation UI, Combat Playback, and NetworkManager.

const CMD_IDS: PackedStringArray = ["OVERDRIVE", "FOCUS_FIRE", "FORTIFY"]
const CMD_KEYS: PackedStringArray = ["CMD_OVERDRIVE", "CMD_FOCUS_FIRE", "CMD_FORTIFY"]
const OBJ_IDS: PackedStringArray = ["LEFT", "CENTER", "RIGHT"]
const OBJ_KEYS: PackedStringArray = ["OBJ_LEFT", "OBJ_CENTER", "OBJ_RIGHT"]

@onready var _battlefield: Battlefield3D = $Battlefield3D
@onready var _hud_control: Control = $HUDLayer/RootControl
@onready var _round_lbl: Label = %RoundLabel
@onready var _opp_lbl: Label = %OpponentLabel
@onready var _timer_lbl: Label = %TimerLabel
@onready var _conn_lbl: Label = %ConnectionLabel
@onready var _reconnect_overlay: PanelContainer = %ReconnectOverlay
@onready var _reconnect_lbl: Label = %ReconnectLabel
@onready var _banner_msg_lbl: Label = %MessageLabel
@onready var _prep_dock: PanelContainer = %PreparationDock
@onready var _combat_dock: PanelContainer = %CombatDock
@onready var _supply_lbl: Label = %SupplyLabel
@onready var _unit_info_lbl: Label = %UnitInfoLabel
@onready var _combat_score_lbl: Label = %CombatScoreLabel
@onready var _combat_log_lbl: Label = %CombatLogLabel

@onready var _draft_cards: Array[DraftCardUI] = [%DraftCard0, %DraftCard1, %DraftCard2]
@onready var _reroll_btn: Button = %RerollBtn
@onready var _merge_btn: Button = %MergeBtn
@onready var _ready_btn: Button = %ReadyBtn
@onready var _cmd_option: OptionButton = %CommandOption
@onready var _cmd_target_option: OptionButton = %CommandTargetOption
@onready var _set_cmd_btn: Button = %SetCommandBtn
@onready var _reset_cam_btn: Button = %ResetCamBtn
@onready var _ai_debug_btn: Button = %AiDebugBtn
@onready var _ai_debug_panel: PanelContainer = %AiDebugPanel
@onready var _ai_debug_label: Label = %AiDebugLabel
@onready var _ai_debug_http: HTTPRequest = %AiDebugHttp
@onready var _menu_btn: Button = %BackMenuBtn
@onready var _merge_dialog: MergeDialogUI = %MergeDialog
@onready var _transition: BattleTransitionUI = %BattleTransition
@onready var _results_dialog: ResultsDialogUI = %ResultsDialog

var _view: Dictionary = {}
var _phase: String = "PLANNING"
var _my_side: String = "A"
var _selected_card_idx: int = -1
var _selected_unit_id: String = ""
var _planning_timer_sec: float = 20.0
var _battle_tick: int = 0
var _match_finished: bool = false
var _combat_logs: PackedStringArray = []


func _ready() -> void:
	_setup_ui()
	_apply_translations()
	EventBus.locale_updated.connect(func(_l: String) -> void:
		_apply_translations()
		_refresh_ui()
	)
	_connect_signals()
	_reconnect_overlay.visible = false
	if NetworkManager.is_pvp_match():
		var cached := NetworkManager.consume_latest_snapshot()
		if not cached.is_empty():
			_on_match_snapshot(cached)
		else:
			_set_message(LocalizationManager.translate("BATTLE_SYNC_PVP"))
			if NetworkManager.is_ws_connected():
				NetworkManager.request_state_sync()
	else:
		_start_new_match()


func _setup_ui() -> void:
	_cmd_option.clear()
	for key in CMD_KEYS:
		_cmd_option.add_item(LocalizationManager.translate(key))

	_cmd_target_option.clear()
	for key in OBJ_KEYS:
		_cmd_target_option.add_item(LocalizationManager.translate(key))


func _apply_translations() -> void:
	LocalizationManager.apply_control_tree(_hud_control)
	_merge_btn.text = LocalizationManager.translate("BATTLE_MERGE")
	_set_cmd_btn.text = LocalizationManager.translate("BATTLE_SET_CMD")
	_reset_cam_btn.text = LocalizationManager.translate("BATTLE_RESET_CAM")
	_ai_debug_btn.text = LocalizationManager.translate("BATTLE_AI_DEBUG")
	_menu_btn.text = LocalizationManager.translate("BATTLE_MENU")
	var prev_cmd := maxi(0, _cmd_option.selected)
	var prev_obj := maxi(0, _cmd_target_option.selected)
	_setup_ui()
	_cmd_option.selected = prev_cmd
	_cmd_target_option.selected = prev_obj


func _connect_signals() -> void:
	_battlefield.tile_selected.connect(_on_tile_selected)
	_battlefield.unit_selected.connect(_on_unit_selected)

	for i in 3:
		_draft_cards[i].card_chosen.connect(_on_draft_card_chosen)

	_reroll_btn.pressed.connect(func() -> void:
		AudioManager.play_cue("select")
		NetworkManager.send_reroll_draft()
	)
	_merge_btn.pressed.connect(_on_merge_button_pressed)
	_ready_btn.pressed.connect(func() -> void:
		AudioManager.play_cue("select")
		NetworkManager.send_lock_deployment()
	)
	_set_cmd_btn.pressed.connect(_on_set_command_pressed)
	_reset_cam_btn.pressed.connect(func() -> void: _battlefield.reset_camera())
	_menu_btn.pressed.connect(_on_back_to_menu)

	_ai_debug_btn.visible = OS.is_debug_build()
	_ai_debug_panel.visible = false
	_ai_debug_btn.pressed.connect(_on_ai_debug_pressed)
	_ai_debug_http.request_completed.connect(_on_ai_debug_completed)

	_merge_dialog.merge_confirmed.connect(func(ua: String, ub: String, spec: String, target: Vector2i) -> void:
		NetworkManager.send_merge_units(ua, ub, spec, target)
	)
	_results_dialog.next_round_requested.connect(func() -> void: NetworkManager.send_next_round())
	_results_dialog.rematch_requested.connect(func() -> void:
		if NetworkManager.is_pvp_match():
			NetworkManager.leave_match()
			get_tree().change_scene_to_file("res://scenes/lobby/MatchmakingScreen.tscn")
		else:
			_start_new_match()
	)
	_results_dialog.main_menu_requested.connect(_on_back_to_menu)

	EventBus.network_status_changed.connect(_on_network_status)
	EventBus.match_created.connect(_on_match_snapshot)
	EventBus.match_state_received.connect(_on_match_snapshot)
	EventBus.state_delta_received.connect(_on_state_delta)
	EventBus.match_action_acked.connect(_on_action_acked)
	EventBus.match_action_rejected.connect(_on_action_rejected)
	EventBus.phase_changed.connect(_on_phase_changed)
	EventBus.player_ready_changed.connect(_on_player_ready_changed)
	EventBus.formation_revealed.connect(_on_formation_revealed)
	EventBus.battle_event_batch_received.connect(_on_battle_event_batch)
	EventBus.round_result_received.connect(_on_round_result)
	EventBus.match_result_received.connect(_on_match_result)
	EventBus.opponent_connection_changed.connect(_on_opponent_connection_changed)
	EventBus.network_error_occurred.connect(_on_network_error)


func _start_new_match() -> void:
	_match_finished = false
	_selected_card_idx = -1
	_selected_unit_id = ""
	_combat_logs.clear()
	_battlefield.reset_objectives_visual()
	_set_message(LocalizationManager.translate("BATTLE_STARTING_PRACTICE"))
	NetworkManager.create_test_match(NetworkManager.get_player_id(), 20)


func _on_back_to_menu() -> void:
	NetworkManager.leave_match()
	get_tree().change_scene_to_file("res://scenes/main/MainMenu.tscn")


func _process(delta: float) -> void:
	if _phase == "PLANNING" and _planning_timer_sec > 0.0:
		_planning_timer_sec = maxf(0.0, _planning_timer_sec - delta)
		_timer_lbl.text = "%s: %s" % [
			LocalizationManager.translate("BATTLE_PHASE_PLANNING"),
			LocalizationManager.format_number(ceili(_planning_timer_sec)),
		]


func _on_network_status(online: bool) -> void:
	_conn_lbl.text = LocalizationManager.translate("BATTLE_ONLINE" if online else "BATTLE_RECONNECTING")
	_conn_lbl.modulate = Color(0.45, 0.92, 0.62) if online else Color(0.95, 0.65, 0.25)
	if online:
		_reconnect_overlay.visible = false
	elif not _match_finished:
		_reconnect_overlay.visible = true
		_reconnect_lbl.text = LocalizationManager.translate("BATTLE_RECONNECTING")


func _on_opponent_connection_changed(connected: bool, info: Dictionary) -> void:
	if _view.is_empty():
		return
	_view["opponent_connected"] = connected
	if connected:
		_set_message(LocalizationManager.translate("COMBAT_OPP_RECONNECTED"), Color(0.45, 0.92, 0.62))
	else:
		var win_sec := int(info.get("reconnect_window_seconds", 30))
		_set_message(
			LocalizationManager.trf("COMBAT_OPP_DISCONNECTED_FMT", {"sec": win_sec}),
			Color(0.95, 0.72, 0.28)
		)
	_refresh_ui()


func _on_player_ready_changed(payload: Dictionary) -> void:
	var slot := str(payload.get("player_slot", ""))
	if not slot.is_empty() and slot != _my_side:
		_view["opponent_locked"] = bool(payload.get("locked", true))
		_view["opponent_ready"] = _view["opponent_locked"]
		_set_message("Opponent locked formation and is READY!", Color(0.75, 0.90, 1.0))
		_refresh_ui()


func _on_state_delta(delta: Dictionary) -> void:
	if _view.is_empty():
		return
	for key in delta.keys():
		if key != "action":
			_view[key] = delta[key]
	if delta.has("owned_units"):
		_view["visible_units"] = delta["owned_units"]
		_battlefield.sync_units(_view.get("visible_units", []))
	_refresh_ui()


func _on_match_snapshot(snap: Dictionary) -> void:
	_view = snap
	_phase = str(snap.get("phase", "PLANNING"))
	_my_side = str(snap.get("player_side", "A"))
	_planning_timer_sec = float(snap.get("planning_remaining_ms", 20000)) / 1000.0

	if _phase == "BATTLE" and snap.get("battle") is Dictionary:
		var bsnap: Dictionary = snap["battle"]
		_battlefield.sync_units(bsnap.get("units", []))
		_battle_tick = int(bsnap.get("tick", 0))
		_timer_lbl.text = "TICK %d/%d" % [_battle_tick, int(bsnap.get("max_ticks", 180))]
	else:
		_battlefield.sync_units(snap.get("visible_units", []))

	_refresh_ui()


func _on_action_acked(action_name: String, payload: Dictionary) -> void:
	if payload.has("view") and payload["view"] is Dictionary:
		_view = payload["view"]
	_selected_card_idx = -1

	match action_name:
		"DEPLOY_UNIT":
			AudioManager.play_cue("place")
			_set_message(LocalizationManager.translate("BATTLE_DEPLOY_HINT"))
		"REPOSITION_UNIT":
			AudioManager.play_cue("move")
			_set_message(LocalizationManager.translate("BATTLE_MOVED_UNIT_HINT"))
		"MERGE_UNITS":
			AudioManager.play_cue("merge")
			var merged: Dictionary = payload.get("merged_unit", {})
			var pos: Dictionary = merged.get("position", {})
			var coord := Vector2i(int(pos.get("q", 0)), int(pos.get("r", 0)))
			_selected_unit_id = str(merged.get("unit_id", ""))
			_battlefield.sync_units(_view.get("visible_units", []))
			_battlefield.play_merge_fx_at(coord, _selected_unit_id)
			_set_message(LocalizationManager.translate("BATTLE_MERGE"))
			_refresh_ui()
			return
		"REROLL_DRAFT", "DRAFT_OFFER":
			AudioManager.play_cue("purchase")
			_set_message(LocalizationManager.translate("BATTLE_REROLL"))
		"SELECT_COMMAND":
			AudioManager.play_cue("select")
			_set_message(LocalizationManager.translate("BATTLE_SET_CMD"))

	_battlefield.sync_units(_view.get("visible_units", []))
	_refresh_ui()


func _on_action_rejected(code: String, reason: String) -> void:
	_set_message(
		LocalizationManager.trf("BATTLE_ERR_PREFIX", {"msg": LocalizationManager.translate_error(code, reason)}),
		Color(1.0, 0.45, 0.45)
	)


func _on_phase_changed(payload: Dictionary) -> void:
	_phase = str(payload.get("phase", "PLANNING"))
	if _phase == "PLANNING":
		_planning_timer_sec = float(payload.get("duration_ms", 20000)) / 1000.0
		_battlefield.reset_objectives_visual()
		_combat_logs.clear()
		_transition.show_banner(
			LocalizationManager.trf("BATTLE_ROUND_FMT", {"round": int(payload.get("round_id", 1)), "a": 0, "b": 0}),
			Color(0.45, 0.85, 1.0)
		)
		NetworkManager.request_state_sync()
	elif _phase == "BATTLE":
		_selected_card_idx = -1
		_selected_unit_id = ""
		_battlefield.clear_highlights()
		if payload.has("battle_snapshot") and payload["battle_snapshot"] is Dictionary:
			var bsnap: Dictionary = payload["battle_snapshot"]
			_battlefield.sync_units(bsnap.get("units", []))
		_transition.show_banner(LocalizationManager.translate("BATTLE_PHASE_COMBAT"), Color(1.0, 0.82, 0.30))
	_refresh_ui()


func _on_formation_revealed(payload: Dictionary) -> void:
	var all_units: Array = []
	all_units.append_array(payload.get("player_a_units", []))
	all_units.append_array(payload.get("player_b_units", []))
	_battlefield.sync_units(all_units)


func _on_battle_event_batch(events: Array) -> void:
	for ev in events:
		_battle_tick = int(ev.get("tick", _battle_tick))
		_timer_lbl.text = "BATTLE %ds" % ceili(float(maxi(0, 180 - _battle_tick)) * 0.25)
		_battlefield.play_combat_event(ev)

		var ev_type := str(ev.get("event_type", ""))
		var payload: Dictionary = ev.get("payload", {})
		if ev_type == "ObjectiveScored":
			var s: Dictionary = payload.get("scores", {})
			_combat_score_lbl.text = LocalizationManager.trf(
				"COMBAT_SCORE_FMT",
				{"tick": _battle_tick, "sa": int(s.get("A", 0)), "sb": int(s.get("B", 0))}
			)
		if ev_type in ["UnitMoved", "DamageApplied", "CriticalHit", "UnitDied", "ObjectiveCaptured", "ObjectiveScored"]:
			_combat_logs.append("[t=%d] %s" % [_battle_tick, ev_type])
			if _combat_logs.size() > 3:
				_combat_logs = _combat_logs.slice(_combat_logs.size() - 3)
			_combat_log_lbl.text = "  |  ".join(_combat_logs)


func _on_round_result(payload: Dictionary) -> void:
	_phase = "ROUND_END"
	var winner: Variant = payload.get("winner_slot", null)
	if winner != null and str(winner) == _my_side:
		AudioManager.play_cue("victory")
	elif winner != null:
		AudioManager.play_cue("defeat")
	_results_dialog.show_round_result(payload, _my_side, _match_finished)
	_refresh_ui()


func _on_match_result(payload: Dictionary) -> void:
	_match_finished = true
	_results_dialog.show_match_result(payload, _my_side)


func _on_network_error(msg: String) -> void:
	_set_message(msg, Color(1.0, 0.42, 0.42))


func _on_draft_card_chosen(idx: int) -> void:
	if _phase != "PLANNING":
		return
	AudioManager.play_cue("select")
	_selected_card_idx = -1 if _selected_card_idx == idx else idx
	_selected_unit_id = ""
	if _selected_card_idx >= 0:
		_set_message(LocalizationManager.translate("BATTLE_DEPLOY_HINT"))
	_refresh_ui()


func _on_unit_selected(unit_id: String) -> void:
	if _phase != "PLANNING":
		return
	var u := _find_visible_unit(unit_id)
	if u.is_empty() or str(u.get("owner_side", "")) != _my_side:
		return

	AudioManager.play_cue("select")
	# If a mergeable partner was clicked while another unit is selected -> open MergeDialog
	if not _selected_unit_id.is_empty() and _selected_unit_id != unit_id:
		if _is_mergeable_pair(_selected_unit_id, unit_id):
			_merge_dialog.open_for_pair(_find_visible_unit(_selected_unit_id), u)
			return

	_selected_card_idx = -1
	_selected_unit_id = unit_id
	_refresh_ui()


func _on_tile_selected(coord: Vector2i) -> void:
	if _phase != "PLANNING":
		return
	if _selected_card_idx >= 0:
		NetworkManager.send_deploy_unit(_selected_card_idx, coord)
		return
	if not _selected_unit_id.is_empty():
		var occupant := _find_unit_at_coord(coord)
		if occupant.is_empty():
			NetworkManager.send_reposition_unit(_selected_unit_id, coord)
		else:
			_on_unit_selected(str(occupant["unit_id"]))


func _on_merge_button_pressed() -> void:
	if _selected_unit_id.is_empty():
		return
	var partner_id := _first_merge_partner_for(_selected_unit_id)
	if partner_id.is_empty():
		return
	AudioManager.play_cue("select")
	_merge_dialog.open_for_pair(_find_visible_unit(_selected_unit_id), _find_visible_unit(partner_id))


func _on_set_command_pressed() -> void:
	var c_idx := clampi(_cmd_option.selected, 0, CMD_IDS.size() - 1)
	var t_idx := clampi(_cmd_target_option.selected, 0, OBJ_IDS.size() - 1)
	var cmd := CMD_IDS[c_idx]
	var trg := OBJ_IDS[t_idx]
	NetworkManager.send_select_command(cmd, null if cmd == "OVERDRIVE" else trg)


func _find_visible_unit(unit_id: String) -> Dictionary:
	for u in _view.get("visible_units", []):
		if str(u.get("unit_id", "")) == unit_id:
			return u
	return {}


func _find_unit_at_coord(coord: Vector2i) -> Dictionary:
	for u in _view.get("visible_units", []):
		var p: Dictionary = u.get("position", {})
		if not p.is_empty() and int(p.get("q", 999)) == coord.x and int(p.get("r", 999)) == coord.y:
			return u
	return {}


func _is_mergeable_pair(id_a: String, id_b: String) -> bool:
	for pair in _view.get("mergeable_pairs", []):
		if (pair[0] == id_a and pair[1] == id_b) or (pair[0] == id_b and pair[1] == id_a):
			return true
	return false


func _first_merge_partner_for(unit_id: String) -> String:
	for pair in _view.get("mergeable_pairs", []):
		if pair[0] == unit_id:
			return str(pair[1])
		if pair[1] == unit_id:
			return str(pair[0])
	return ""


func _refresh_ui() -> void:
	if _view.is_empty():
		return

	var round_num := int(_view.get("round_number", 1))
	var wins: Dictionary = _view.get("round_wins", {})
	var my_hp := int(_view.get("player_health", 2))
	var opp_hp := int(_view.get("opponent_health", 2))
	var opp_name := str(_view.get("opponent_name", "Opponent"))
	var opp_ready := bool(_view.get("opponent_locked", false))
	var opp_conn := bool(_view.get("opponent_connected", true))
	_round_lbl.text = LocalizationManager.trf("BATTLE_ROUND_FMT", {
		"round": round_num,
		"a": int(wins.get("A", 0)),
		"b": int(wins.get("B", 0)),
	})
	var opp_status := LocalizationManager.translate("BATTLE_READY" if opp_ready else "BATTLE_PHASE_PLANNING")
	_opp_lbl.text = "%s (%s)%s" % [
		opp_name,
		opp_status,
		"" if opp_conn else " | " + LocalizationManager.translate("BATTLE_OFFLINE"),
	]

	var is_prep := (_phase == "PLANNING")
	_prep_dock.visible = is_prep
	_combat_dock.visible = (_phase == "BATTLE")

	if not is_prep:
		_battlefield.clear_highlights()
		return

	var locked := bool(_view.get("locked", false))
	var deployed := int(_view.get("deployments_used", 0))
	var rerolls := int(_view.get("rerolls_remaining", 0))
	_supply_lbl.text = LocalizationManager.trf(
		"BATTLE_SUPPLY_FMT",
		{"used": deployed, "rerolls": rerolls}
	)
	_reroll_btn.text = LocalizationManager.translate("BATTLE_REROLL")
	_reroll_btn.disabled = locked or rerolls <= 0 or deployed >= 4
	_ready_btn.disabled = locked
	_ready_btn.text = LocalizationManager.translate("BATTLE_READY")

	var offer_val: Variant = _view.get("active_offer", null)
	for i in 3:
		if offer_val is Dictionary and not locked:
			var opts: Array = offer_val.get("options", [])
			_draft_cards[i].set_offer(i, opts[i], i == _selected_card_idx)
			_draft_cards[i].disabled = false
			_draft_cards[i].visible = true
		else:
			_draft_cards[i].disabled = true
			_draft_cards[i].visible = (deployed < 4)

	# Selected unit details & merge availability
	var partner_coords: Array[Vector2i] = []
	if not _selected_unit_id.is_empty():
		var su := _find_visible_unit(_selected_unit_id)
		if not su.is_empty():
			var uname := LocalizationManager.translate("UNIT_%s" % str(su["unit_type"]).to_upper())
			_unit_info_lbl.text = LocalizationManager.trf("UNIT_INFO_FMT", {
				"unit": uname,
				"tier": int(su["tier"]),
				"spec": str(su["specialization"]),
				"q": int(su["position"]["q"]),
				"r": int(su["position"]["r"]),
				"hp": int(su["current_hp"]),
				"max_hp": int(su["max_hp"]),
				"dmg": int(su["damage"]),
				"rng": int(su["attack_range"]),
				"armor": int(su.get("armor", 0)),
			})
			var partner_id := _first_merge_partner_for(_selected_unit_id)
			_merge_btn.disabled = locked or partner_id.is_empty()
			for pair in _view.get("mergeable_pairs", []):
				var other := ""
				if pair[0] == _selected_unit_id:
					other = str(pair[1])
				elif pair[1] == _selected_unit_id:
					other = str(pair[0])
				if not other.is_empty():
					var pu := _find_visible_unit(other)
					var pp: Dictionary = pu.get("position", {})
					if not pp.is_empty():
						partner_coords.append(Vector2i(int(pp["q"]), int(pp["r"])))
		else:
			_selected_unit_id = ""
			_unit_info_lbl.text = LocalizationManager.translate("BATTLE_SELECT_UNIT_HINT")
			_merge_btn.disabled = true
	else:
		_unit_info_lbl.text = LocalizationManager.translate("BATTLE_SELECT_UNIT_HINT")
		_merge_btn.disabled = true

	var show_valid := (not locked) and (_selected_card_idx >= 0 or not _selected_unit_id.is_empty())
	_battlefield.update_planning_highlights(
		_view.get("legal_deployment_cells", []),
		_selected_unit_id,
		partner_coords,
		show_valid
	)


func _set_message(text: String, col: Color = Color(0.75, 0.90, 1.0)) -> void:
	_banner_msg_lbl.text = text
	_banner_msg_lbl.modulate = col


func _on_ai_debug_pressed() -> void:
	if not OS.is_debug_build():
		return
	if _ai_debug_panel.visible:
		_ai_debug_panel.visible = false
		return
	var match_id := NetworkManager.get_active_match_id()
	if match_id.is_empty():
		return
	_ai_debug_panel.visible = true
	_ai_debug_label.text = LocalizationManager.translate("BATTLE_AI_DEBUG_LOADING")
	_ai_debug_http.request("%s/api/v1/matches/%s/ai-debug" % [AppConfig.api_base_url, match_id])


func _on_ai_debug_completed(
	_result: int,
	response_code: int,
	_headers: PackedStringArray,
	body: PackedByteArray
) -> void:
	if response_code != 200:
		_ai_debug_label.text = LocalizationManager.translate("BATTLE_AI_DEBUG_UNAVAILABLE")
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary) or not bool(parsed.get("available", false)):
		_ai_debug_label.text = LocalizationManager.translate("BATTLE_AI_DEBUG_UNAVAILABLE")
		return
	var rep: Dictionary = parsed.get("report", {})
	var lines := PackedStringArray([
		"[DEV AI DEBUG]",
		"Difficulty: %s | Formation: %s | Objective: %s" % [
			str(rep.get("difficulty", "")),
			str(rep.get("selected_formation", "")),
			str(rep.get("strategic_objective", "")),
		],
	])
	for d in rep.get("recent_decisions", []):
		lines.append("• #%d %s (%.1f): %s" % [
			int(d.get("step", 0)),
			str(d.get("action_type", "")),
			float(d.get("score", 0.0)),
			str(d.get("reason", "")),
		])
	_ai_debug_label.text = "\n".join(lines)
