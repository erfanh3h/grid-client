extends Node
## Main playable match scene coordinating 3D Battlefield, Bo5 Star-Stacking HUD, Broadcast Combat HUD, and NetworkManager.

const OBJ_IDS: PackedStringArray = ["LEFT", "CENTER", "RIGHT"]

@onready var _battlefield: Battlefield3D = $Battlefield3D
@onready var _hud_control: Control = $HUDLayer/RootControl
@onready var _top_bar: PanelContainer = %TopBar
@onready var _guide_banner: PanelContainer = %GuideBanner
@onready var _zoom_bar: PanelContainer = %ZoomBar
@onready var _zoom_out_btn: Button = %ZoomOutBtn
@onready var _zoom_reset_btn: Button = %ZoomResetBtn
@onready var _zoom_in_btn: Button = %ZoomInBtn
@onready var _prep_dock: PanelContainer = %PreparationDock
@onready var _combat_dock: PanelContainer = %CombatDock

@onready var _round_lbl: Label = %RoundLabel
@onready var _opp_lbl: Label = %OpponentLabel
@onready var _timer_lbl: Label = %TimerLabel
@onready var _conn_lbl: Label = %ConnectionLabel
@onready var _reconnect_overlay: PanelContainer = %ReconnectOverlay
@onready var _reconnect_lbl: Label = %ReconnectLabel
@onready var _banner_msg_lbl: Label = %MessageLabel
@onready var _supply_lbl: Label = %SupplyLabel
@onready var _slot_pips: Array[ColorRect] = [%SlotPip0, %SlotPip1, %SlotPip2]
@onready var _inspect_panel: PanelContainer = %InspectPanel
@onready var _inspector_portrait_box: PanelContainer = %InspectorPortraitBox
@onready var _inspector_portrait: TextureRect = %InspectorPortrait
@onready var _unit_info_lbl: Label = %UnitInfoLabel
@onready var _unit_skill_lbl: Label = %UnitSkillLabel
@onready var _clear_sel_btn: Button = %ClearSelBtn

@onready var _combat_you_score_lbl: Label = %CombatYouScore
@onready var _combat_enemy_score_lbl: Label = %CombatEnemyScore
@onready var _combat_score_bar: ProgressBar = %CombatScoreBar
@onready var _combat_score_lbl: Label = %CombatScoreLabel
@onready var _combat_feed_box: PanelContainer = %CombatFeedBox
@onready var _combat_log_lbl: Label = %CombatLogLabel
@onready var _obj_status_row: HBoxContainer = %ObjectiveStatusRow
@onready var _obj_badges: Dictionary = {
	"LEFT": %ObjLeftBadge,
	"CENTER": %ObjCenterBadge,
	"RIGHT": %ObjRightBadge,
}
@onready var _obj_badge_lbls: Dictionary = {
	"LEFT": %ObjLeftLbl,
	"CENTER": %ObjCenterLbl,
	"RIGHT": %ObjRightLbl,
}

@onready var _draft_cards: Array[DraftCardUI] = [%DraftCard0, %DraftCard1, %DraftCard2]
@onready var _reroll_btn: Button = %RerollBtn
@onready var _merge_btn: Button = %MergeBtn
@onready var _ready_btn: Button = %ReadyBtn

@onready var _help_btn: Button = %HelpBtn
@onready var _help_overlay: PanelContainer = %HelpOverlay
@onready var _help_close_btn: Button = %HelpCloseBtn
@onready var _ai_debug_btn: Button = %AiDebugBtn
@onready var _ai_debug_panel: PanelContainer = %AiDebugPanel
@onready var _ai_debug_label: Label = %AiDebugLabel
@onready var _ai_debug_http: HTTPRequest = %AiDebugHttp
@onready var _menu_btn: Button = %BackMenuBtn
@onready var _merge_dialog: MergeDialogUI = %MergeDialog
@onready var _transition: BattleTransitionUI = %BattleTransition
@onready var _results_dialog: ResultsDialogUI = %ResultsDialog
@onready var _drag_pill: PanelContainer = %DragCursorPill
@onready var _drag_pill_lbl: Label = %DragCursorLabel

const UNIT_DRAG_THRESHOLD_PX := 14.0

var _view: Dictionary = {}
var _phase: String = "PLANNING"
var _my_side: String = "A"
var _selected_card_idx: int = -1
var _selected_unit_id: String = ""
var _planning_timer_sec: float = 20.0
var _battle_tick: int = 0
var _battle_max_ticks: int = 90
var _match_finished: bool = false
var _combat_logs: PackedStringArray = []
var _error_flash_timer: float = 0.0
var _battle_alive: Dictionary = {"A": 0, "B": 0}
var _battle_unit_sides: Dictionary = {}
var _obj_states: Dictionary = {"LEFT": "NEUTRAL", "CENTER": "NEUTRAL", "RIGHT": "NEUTRAL"}
var _combat_scores: Dictionary = {"A": 0, "B": 0}
var _objectives_enabled: bool = false

var _active_drag_card_idx: int = -1
var _pending_drag_unit_id: String = ""
var _pending_drag_start: Vector2 = Vector2.ZERO
var _active_drag_unit_id: String = ""
var _hovered_coord: Vector2i = Vector2i(999, 999)


func _ready() -> void:
	_apply_tactical_styles()
	_apply_translations()
	EventBus.locale_updated.connect(func(_l: String) -> void:
		_apply_translations()
		_refresh_ui()
	)
	_connect_signals()
	_reconnect_overlay.visible = false
	_help_overlay.visible = false
	_drag_pill.visible = false
	_battlefield.set_objectives_enabled(false)
	_refresh_zoom_label()
	if NetworkManager.is_pvp_match():
		var cached := NetworkManager.consume_latest_snapshot()
		if not cached.is_empty():
			_on_match_snapshot(cached)
		else:
			_set_guide_message(LocalizationManager.translate("BATTLE_SYNC_PVP"), Color(0.75, 0.90, 1.0))
			if NetworkManager.is_ws_connected():
				NetworkManager.request_state_sync()
	else:
		_start_new_match()


func _apply_tactical_styles() -> void:
	GameTheme.style_panel(_top_bar, Color(0.06, 0.10, 0.19, 0.96), Color(0.32, 0.58, 0.92, 0.88), 2, 14, 12, 8)
	GameTheme.style_panel(_guide_banner, Color(0.06, 0.12, 0.24, 0.94), Color(0.32, 0.82, 1.0, 0.88), 2, 11, 14, 7)
	GameTheme.style_panel(_prep_dock, Color(0.06, 0.10, 0.19, 0.97), Color(0.36, 0.62, 0.96, 0.90), 2, 16, 12, 10)
	GameTheme.style_panel(_inspect_panel, Color(0.05, 0.08, 0.16, 0.94), Color(0.28, 0.46, 0.74, 0.72), 1, 10, 8, 6)
	GameTheme.style_panel(_inspector_portrait_box, Color(0.07, 0.12, 0.22, 0.96), Color(0.35, 0.65, 0.95, 0.70), 1, 8, 3, 3)
	GameTheme.style_panel(_combat_dock, Color(0.06, 0.10, 0.19, 0.96), Color(1.0, 0.78, 0.26, 0.92), 2, 16, 14, 10)
	GameTheme.style_panel(_combat_feed_box, Color(0.05, 0.08, 0.15, 0.92), Color(0.36, 0.56, 0.84, 0.60), 1, 9, 10, 6)
	GameTheme.style_panel(_help_overlay, Color(0.06, 0.10, 0.20, 0.98), Color(0.36, 0.84, 1.0, 0.92), 2, 16, 18, 16)
	GameTheme.style_panel(_reconnect_overlay, Color(0.08, 0.10, 0.18, 0.96), Color(1.0, 0.64, 0.22, 0.92), 2, 12, 14, 10)
	GameTheme.style_panel(_drag_pill, Color(0.07, 0.15, 0.30, 0.96), Color(1.0, 0.86, 0.32, 0.98), 2, 10, 12, 6)
	GameTheme.style_panel(_zoom_bar, Color(0.06, 0.10, 0.19, 0.90), Color(0.32, 0.56, 0.88, 0.80), 1, 8, 3, 3)
	GameTheme.style_cta_button(_zoom_out_btn, "SLATE", 10, 4, 2)
	GameTheme.style_cta_button(_zoom_reset_btn, "SLATE", 9, 4, 2)
	GameTheme.style_cta_button(_zoom_in_btn, "SLATE", 10, 4, 2)
	GameTheme.style_panel(_ai_debug_panel, Color(0.06, 0.10, 0.18, 0.94), Color(0.42, 0.64, 0.92, 0.80), 2, 12, 12, 10)

	GameTheme.style_cta_button(_menu_btn, "SLATE", 9, 10, 5)
	GameTheme.style_cta_button(_help_btn, "ROYAL", 9, 8, 5)
	GameTheme.style_button(_ai_debug_btn, Color(0.24, 0.15, 0.38, 0.96), Color(0.74, 0.50, 1.0, 0.82), 9, 2, 8, 5)
	GameTheme.style_cta_button(_reroll_btn, "ROYAL", 10, 10, 6)
	GameTheme.style_cta_button(_ready_btn, "EMERALD", 10, 12, 6)
	GameTheme.style_cta_button(_merge_btn, "GOLD", 10, 10, 6)
	GameTheme.style_cta_button(_clear_sel_btn, "SLATE", 8, 6, 4)
	GameTheme.style_cta_button(_help_close_btn, "ROYAL", 10, 14, 7)

	var bar_bg := GameTheme.make_box(Color(0.84, 0.20, 0.26, 0.96), Color(0.32, 0.44, 0.64, 0.85), 2, 8, 0, 0, 2, 2)
	var bar_fill := GameTheme.make_box(Color(0.18, 0.78, 1.0, 0.99), Color(0.55, 0.95, 1.0, 0.0), 0, 7, 0, 0)
	_combat_score_bar.add_theme_stylebox_override("background", bar_bg)
	_combat_score_bar.add_theme_stylebox_override("fill", bar_fill)


func _apply_translations() -> void:
	LocalizationManager.apply_control_tree(_hud_control)
	_merge_btn.text = LocalizationManager.translate("BATTLE_MERGE")
	_clear_sel_btn.text = LocalizationManager.translate("BTN_DESELECT")
	_ai_debug_btn.text = LocalizationManager.translate("BATTLE_AI_DEBUG")
	_menu_btn.text = LocalizationManager.translate("BATTLE_MENU")
	_help_btn.text = LocalizationManager.translate("HELP_BTN")
	_help_close_btn.text = LocalizationManager.translate("HELP_GOT_IT")

	%HelpTitle.text = LocalizationManager.translate("HELP_TITLE")
	%HelpGoalTitle.text = LocalizationManager.translate("HELP_GOAL_TITLE")
	%HelpGoalBody.text = LocalizationManager.translate("HELP_GOAL_BODY")
	%HelpUnitsTitle.text = LocalizationManager.translate("HELP_UNITS_TITLE")
	%HelpUnitsBody.text = LocalizationManager.translate("HELP_UNITS_BODY")
	%HelpMergeTitle.text = LocalizationManager.translate("HELP_MERGE_TITLE")
	%HelpMergeBody.text = LocalizationManager.translate("HELP_MERGE_BODY")
	%HelpCmdTitle.text = LocalizationManager.translate("HELP_CMD_TITLE")
	%HelpCmdBody.text = LocalizationManager.translate("HELP_CMD_BODY")

	_refresh_objective_badges()


func _connect_signals() -> void:
	_battlefield.tile_selected.connect(_on_tile_selected)
	_battlefield.tile_hovered.connect(_on_tile_hovered)
	_battlefield.unit_selected.connect(_on_unit_selected)
	_battlefield.unit_press_started.connect(_on_unit_press_started)

	for i in 3:
		_draft_cards[i].card_chosen.connect(_on_draft_card_chosen)
		_draft_cards[i].card_drag_started.connect(_on_card_drag_started)
		_draft_cards[i].card_drag_moved.connect(_on_card_drag_moved)
		_draft_cards[i].card_drag_ended.connect(_on_card_drag_ended)

	_reroll_btn.pressed.connect(func() -> void:
		AudioManager.play_cue("select")
		NetworkManager.send_reroll_draft()
	)
	_merge_btn.pressed.connect(_on_merge_button_pressed)
	_clear_sel_btn.pressed.connect(func() -> void:
		AudioManager.play_cue("select")
		_selected_card_idx = -1
		_selected_unit_id = ""
		_refresh_ui()
	)
	_ready_btn.pressed.connect(func() -> void:
		AudioManager.play_cue("select")
		NetworkManager.send_lock_deployment()
	)
	_zoom_out_btn.pressed.connect(func() -> void:
		_battlefield.zoom_out()
		_refresh_zoom_label()
	)
	_zoom_reset_btn.pressed.connect(func() -> void:
		_battlefield.reset_camera()
		_refresh_zoom_label()
	)
	_zoom_in_btn.pressed.connect(func() -> void:
		_battlefield.zoom_in()
		_refresh_zoom_label()
	)
	_menu_btn.pressed.connect(_on_back_to_menu)
	_help_btn.pressed.connect(func() -> void:
		AudioManager.play_cue("select")
		_help_overlay.visible = not _help_overlay.visible
	)
	_help_close_btn.pressed.connect(func() -> void:
		AudioManager.play_cue("select")
		_help_overlay.visible = false
	)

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
	_reset_combat_hud_state()
	_battlefield.reset_objectives_visual()
	_set_guide_message(LocalizationManager.translate("BATTLE_STARTING_PRACTICE"), Color(0.75, 0.90, 1.0))
	NetworkManager.create_test_match(NetworkManager.get_player_id(), 20)


func _refresh_zoom_label() -> void:
	if _zoom_reset_btn != null and _battlefield != null:
		_zoom_reset_btn.text = "%d%%" % _battlefield.get_zoom_percent()


func _on_back_to_menu() -> void:
	NetworkManager.leave_match()
	get_tree().change_scene_to_file("res://scenes/main/MainMenu.tscn")


func _process(delta: float) -> void:
	if _phase == "BATTLE" and _zoom_reset_btn != null:
		_refresh_zoom_label()
	if _error_flash_timer > 0.0:
		_error_flash_timer = maxf(0.0, _error_flash_timer - delta)
		if _error_flash_timer == 0.0:
			_refresh_guide_banner()

	if _phase == "PLANNING" and _planning_timer_sec > 0.0:
		_planning_timer_sec = maxf(0.0, _planning_timer_sec - delta)
		var secs := ceili(_planning_timer_sec)
		_timer_lbl.text = "%s %s" % [
			LocalizationManager.translate("BATTLE_PHASE_PLANNING"),
			LocalizationManager.format_number(secs),
		]
		if secs <= 5:
			_timer_lbl.modulate = Color(1.0, 0.42, 0.36)
		else:
			_timer_lbl.modulate = Color(0.45, 0.92, 1.0)


func _on_network_status(online: bool) -> void:
	_conn_lbl.text = "●"
	_conn_lbl.modulate = Color(0.32, 0.95, 0.58) if online else Color(0.98, 0.58, 0.22)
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
		_set_transient_error(LocalizationManager.translate("COMBAT_OPP_RECONNECTED"), Color(0.45, 0.92, 0.62))
	else:
		var win_sec := int(info.get("reconnect_window_seconds", 30))
		_set_transient_error(
			LocalizationManager.trf("COMBAT_OPP_DISCONNECTED_FMT", {"sec": win_sec}),
			Color(0.95, 0.72, 0.28)
		)
	_refresh_ui()


func _on_player_ready_changed(payload: Dictionary) -> void:
	var slot := str(payload.get("player_slot", ""))
	if not slot.is_empty() and slot != _my_side:
		_view["opponent_locked"] = bool(payload.get("locked", true))
		_view["opponent_ready"] = _view["opponent_locked"]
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
	_objectives_enabled = bool(snap.get("enable_objectives", false))
	_battlefield.set_player_side(_my_side)
	_battlefield.set_objectives_enabled(_objectives_enabled)
	_obj_status_row.visible = _objectives_enabled
	_planning_timer_sec = float(snap.get("planning_remaining_ms", 20000)) / 1000.0

	if _phase == "BATTLE" and snap.get("battle") is Dictionary:
		var bsnap: Dictionary = snap["battle"]
		var bunits: Array = bsnap.get("units", [])
		_seed_battle_unit_counts(bunits)
		_battlefield.sync_units(bunits)
		_battle_tick = int(bsnap.get("tick", 0))
		_battle_max_ticks = maxi(1, int(bsnap.get("max_ticks", 90)))
		var rem_sec := ceili(float(maxi(0, _battle_max_ticks - _battle_tick)) * 0.25)
		_timer_lbl.text = "%s %ds" % [LocalizationManager.translate("BATTLE_PHASE_COMBAT"), rem_sec]
		_timer_lbl.modulate = Color(1.0, 0.82, 0.30)
	else:
		_battlefield.sync_units(snap.get("visible_units", []))

	_refresh_ui()


func _on_action_acked(action_name: String, payload: Dictionary) -> void:
	var prev_units: Array = _view.get("visible_units", []).duplicate(true)
	if payload.has("view") and payload["view"] is Dictionary:
		_view = payload["view"]
	_selected_card_idx = -1
	_error_flash_timer = 0.0

	match action_name:
		"DEPLOY_UNIT":
			AudioManager.play_cue("place")
			# Check if a drop-to-stack upgrade occurred (board count unchanged or unit tier bumped)
			var new_units: Array = _view.get("visible_units", [])
			for nu in new_units:
				for pu in prev_units:
					if str(nu.get("unit_id", "")) == str(pu.get("unit_id", "")) and int(nu.get("tier", 1)) > int(pu.get("tier", 1)):
						AudioManager.play_cue("merge")
						var pos: Dictionary = nu.get("position", {})
						var coord := Vector2i(int(pos.get("q", 0)), int(pos.get("r", 0)))
						_selected_unit_id = str(nu.get("unit_id", ""))
						_battlefield.sync_units(new_units)
						_battlefield.play_merge_fx_at(coord, _selected_unit_id)
						_refresh_ui()
						return
		"REPOSITION_UNIT":
			AudioManager.play_cue("move")
		"SWAP_UNITS":
			AudioManager.play_cue("move")
		"MERGE_UNITS":
			AudioManager.play_cue("merge")
			var merged: Dictionary = payload.get("merged_unit", {})
			var pos: Dictionary = merged.get("position", {})
			var coord := Vector2i(int(pos.get("q", 0)), int(pos.get("r", 0)))
			_selected_unit_id = str(merged.get("unit_id", ""))
			_battlefield.sync_units(_view.get("visible_units", []))
			_battlefield.play_merge_fx_at(coord, _selected_unit_id)
			_refresh_ui()
			return
		"REROLL_DRAFT", "DRAFT_OFFER":
			AudioManager.play_cue("purchase")

	_battlefield.sync_units(_view.get("visible_units", []))
	_refresh_ui()


func _on_action_rejected(code: String, reason: String) -> void:
	_set_transient_error(
		LocalizationManager.trf("BATTLE_ERR_PREFIX", {"msg": LocalizationManager.translate_error(code, reason)}),
		Color(1.0, 0.45, 0.45)
	)


func _on_phase_changed(payload: Dictionary) -> void:
	_phase = str(payload.get("phase", "PLANNING"))
	if _phase == "PLANNING":
		_planning_timer_sec = float(payload.get("duration_ms", 20000)) / 1000.0
		_selected_card_idx = -1
		_selected_unit_id = ""
		_reset_combat_hud_state()
		_battlefield.reset_objectives_visual()
		_combat_logs.clear()
		_transition.show_banner(
			LocalizationManager.trf("BATTLE_ROUND_PILL_FMT", {"round": int(payload.get("round_id", 1))}),
			Color(0.45, 0.85, 1.0)
		)
		NetworkManager.request_state_sync()
	elif _phase == "BATTLE":
		_cancel_all_drags()
		_selected_card_idx = -1
		_selected_unit_id = ""
		_help_overlay.visible = false
		_battlefield.clear_highlights()
		_reset_combat_hud_state()
		if payload.has("battle_snapshot") and payload["battle_snapshot"] is Dictionary:
			var bsnap: Dictionary = payload["battle_snapshot"]
			_battle_tick = int(bsnap.get("tick", 0))
			_battle_max_ticks = maxi(1, int(bsnap.get("max_ticks", 90)))
			var bunits: Array = bsnap.get("units", [])
			_seed_battle_unit_counts(bunits)
			_battlefield.sync_units(bunits)
		_combat_log_lbl.text = LocalizationManager.translate("COMBAT_FEED_STARTED")
		_transition.show_banner(LocalizationManager.translate("BATTLE_PHASE_COMBAT"), Color(1.0, 0.82, 0.30))
	_refresh_ui()


func _on_formation_revealed(payload: Dictionary) -> void:
	var all_units: Array = []
	all_units.append_array(payload.get("player_a_units", []))
	all_units.append_array(payload.get("player_b_units", []))
	_seed_battle_unit_counts(all_units)
	_battlefield.sync_units(all_units)
	_refresh_combat_scoreboard()


func _on_battle_event_batch(events: Array) -> void:
	for ev in events:
		_battle_tick = int(ev.get("tick", _battle_tick))
		var rem_sec := ceili(float(maxi(0, _battle_max_ticks - _battle_tick)) * 0.25)
		_timer_lbl.text = "%s %ds" % [LocalizationManager.translate("BATTLE_PHASE_COMBAT"), rem_sec]
		_timer_lbl.modulate = Color(1.0, 0.82, 0.30)
		_battlefield.play_combat_event(ev)

		var ev_type := str(ev.get("event_type", ""))
		var payload: Dictionary = ev.get("payload", {})
		match ev_type:
			"ObjectiveCaptured":
				var oid := str(payload.get("objective_id", ""))
				var owner := str(payload.get("owner_side", ""))
				var is_yours := (owner == _my_side)
				_obj_states[oid] = "YOU" if is_yours else "ENEMY"
				_refresh_objective_badges()
				_push_combat_feed(LocalizationManager.trf("COMBAT_FEED_CAPTURED", {
					"side": LocalizationManager.translate("COMBAT_YOU_LABEL" if is_yours else "COMBAT_ENEMY_LABEL"),
					"obj": _obj_short_name(oid),
				}))
			"ObjectiveContested":
				var oid := str(payload.get("objective_id", ""))
				_obj_states[oid] = "CONTESTED"
				_refresh_objective_badges()
				_push_combat_feed(LocalizationManager.trf("COMBAT_FEED_CONTESTED", {
					"obj": _obj_short_name(oid),
				}))
			"ObjectiveScored":
				var s: Dictionary = payload.get("scores", {})
				_combat_scores["A"] = int(s.get("A", 0))
				_combat_scores["B"] = int(s.get("B", 0))
				var owner := str(payload.get("owner_side", ""))
				var oid := str(payload.get("objective_id", ""))
				var is_yours := (owner == _my_side)
				_refresh_combat_scoreboard()
				_push_combat_feed(LocalizationManager.trf("COMBAT_FEED_SCORED", {
					"side": LocalizationManager.translate("COMBAT_YOU_LABEL" if is_yours else "COMBAT_ENEMY_LABEL"),
					"obj": _obj_short_name(oid),
				}))
			"UnitDied":
				var uid := str(payload.get("unit_id", ""))
				var dead_side := str(payload.get("owner_side", _battle_unit_sides.get(uid, "")))
				if _battle_alive.has(dead_side):
					_battle_alive[dead_side] = maxi(0, int(_battle_alive[dead_side]) - 1)
				var is_yours := (dead_side == _my_side)
				_refresh_combat_scoreboard()
				_push_combat_feed(LocalizationManager.trf("COMBAT_FEED_DIED", {
					"side": LocalizationManager.translate("COMBAT_YOU_LABEL" if is_yours else "COMBAT_ENEMY_LABEL"),
				}))
			"CriticalHit":
				var dmg := int(payload.get("crit_damage", 0))
				if dmg > 0:
					_push_combat_feed(LocalizationManager.trf("COMBAT_FEED_CRIT", {"dmg": dmg}))
			"SkillCast":
				var uid := str(payload.get("unit_id", ""))
				var caster_side := str(_battle_unit_sides.get(uid, ""))
				var is_yours := (caster_side == _my_side)
				var sname := str(payload.get("skill_name", ""))
				var skey := "SKILL_" + sname
				var skill_lbl := LocalizationManager.translate(skey)
				if skill_lbl == skey:
					skill_lbl = sname.replace("_", " ").capitalize()
				_push_combat_feed(LocalizationManager.trf("COMBAT_FEED_SKILL", {
					"side": LocalizationManager.translate("COMBAT_YOU_LABEL" if is_yours else "COMBAT_ENEMY_LABEL"),
					"skill": skill_lbl,
				}))
			"UnitHealed":
				var tid := str(payload.get("target_id", ""))
				var heal_side := str(_battle_unit_sides.get(tid, ""))
				var is_yours := (heal_side == _my_side)
				var amt := int(payload.get("amount", 0))
				if amt > 0:
					_push_combat_feed(LocalizationManager.trf("COMBAT_FEED_HEAL", {
						"side": LocalizationManager.translate("COMBAT_YOU_LABEL" if is_yours else "COMBAT_ENEMY_LABEL"),
						"amount": amt,
					}))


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
	_set_transient_error(msg, Color(1.0, 0.42, 0.42))


func _selected_card_dict() -> Dictionary:
	if _selected_card_idx < 0:
		return {}
	var offer_val: Variant = _view.get("active_offer", null)
	if offer_val is Dictionary:
		var opts: Array = offer_val.get("options", [])
		if _selected_card_idx < opts.size() and opts[_selected_card_idx] is Dictionary:
			return opts[_selected_card_idx]
	return {}


func _selected_card_unit_type() -> String:
	return str(_selected_card_dict().get("unit_type", "")).to_upper()


func _on_tile_hovered(coord: Vector2i, hovered: bool) -> void:
	if hovered and HexGridUtility.is_valid(coord):
		_hovered_coord = coord
	elif not hovered and _hovered_coord == coord:
		_hovered_coord = Vector2i(999, 999)
	if _phase == "PLANNING" and _selected_card_idx >= 0 and _selected_unit_id.is_empty():
		_refresh_ui()


func _on_draft_card_chosen(idx: int) -> void:
	if _phase != "PLANNING" or bool(_view.get("locked", false)):
		return
	AudioManager.play_cue("select")
	_selected_card_idx = -1 if _selected_card_idx == idx else idx
	_selected_unit_id = ""
	_error_flash_timer = 0.0
	_refresh_ui()


func _card_unit_type_at(idx: int) -> String:
	var offer_val: Variant = _view.get("active_offer", null)
	if offer_val is Dictionary:
		var opts: Array = offer_val.get("options", [])
		if idx >= 0 and idx < opts.size():
			return str(opts[idx].get("unit_type", "")).to_upper()
	return ""


func _on_card_drag_started(idx: int, screen_pos: Vector2) -> void:
	if _phase != "PLANNING" or bool(_view.get("locked", false)):
		return
	_cancel_all_drags()
	_active_drag_card_idx = idx
	_selected_card_idx = idx
	_selected_unit_id = ""
	_error_flash_timer = 0.0
	AudioManager.play_cue("select")
	_refresh_ui()
	_update_card_drag_visual(idx, screen_pos)


func _on_card_drag_moved(idx: int, screen_pos: Vector2) -> void:
	if _active_drag_card_idx != idx:
		return
	_update_card_drag_visual(idx, screen_pos)


func _on_card_drag_ended(idx: int, screen_pos: Vector2) -> void:
	if _active_drag_card_idx != idx:
		return
	var drop_coord := _battlefield.screen_pos_to_coord(screen_pos)
	var utype := _card_unit_type_at(idx)
	_cancel_all_drags()
	if _can_drop_card_at(utype, drop_coord):
		NetworkManager.send_deploy_unit(idx, drop_coord)
	else:
		if HexGridUtility.is_valid(drop_coord) and not HexGridUtility.is_in_deployment_zone(drop_coord, _my_side):
			_set_transient_error(LocalizationManager.translate_error("OUTSIDE_DEPLOYMENT_ZONE", "Place inside your highlighted hex zone."), Color(1.0, 0.45, 0.45))
		_refresh_ui()


func _on_unit_press_started(unit_id: String, screen_pos: Vector2) -> void:
	if _phase != "PLANNING" or bool(_view.get("locked", false)) or _selected_card_idx >= 0:
		return
	var u := _find_visible_unit(unit_id)
	if u.is_empty() or str(u.get("owner_side", "")) != _my_side:
		return
	_pending_drag_unit_id = unit_id
	_pending_drag_start = screen_pos


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		if _help_overlay.visible:
			_help_overlay.visible = false
			return
		if _phase == "PLANNING" and (_selected_card_idx >= 0 or not _selected_unit_id.is_empty()):
			_selected_card_idx = -1
			_selected_unit_id = ""
			_refresh_ui()
			return

	if _phase != "PLANNING" or bool(_view.get("locked", false)):
		if not _pending_drag_unit_id.is_empty() or not _active_drag_unit_id.is_empty():
			_cancel_all_drags()
		return

	if _pending_drag_unit_id.is_empty() and _active_drag_unit_id.is_empty():
		return

	var local_ev := _hud_control.make_input_local(event)
	if local_ev is InputEventMouseMotion:
		_handle_unit_drag_motion((local_ev as InputEventMouseMotion).position)
	elif local_ev is InputEventScreenDrag and (local_ev as InputEventScreenDrag).index == 0:
		_handle_unit_drag_motion((local_ev as InputEventScreenDrag).position)
	elif local_ev is InputEventMouseButton and (local_ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not (local_ev as InputEventMouseButton).pressed:
		_handle_unit_drag_release((local_ev as InputEventMouseButton).position)
	elif local_ev is InputEventScreenTouch and (local_ev as InputEventScreenTouch).index == 0 and not (local_ev as InputEventScreenTouch).pressed:
		_handle_unit_drag_release((local_ev as InputEventScreenTouch).position)


func _handle_unit_drag_motion(screen_pos: Vector2) -> void:
	if _active_drag_unit_id.is_empty() and not _pending_drag_unit_id.is_empty():
		if screen_pos.distance_to(_pending_drag_start) > UNIT_DRAG_THRESHOLD_PX:
			_active_drag_unit_id = _pending_drag_unit_id
			_selected_unit_id = _active_drag_unit_id
			_battlefield.set_unit_dimmed(_active_drag_unit_id, true)
			AudioManager.play_cue("select")
			_refresh_ui()
	if not _active_drag_unit_id.is_empty():
		_update_unit_drag_visual(_active_drag_unit_id, screen_pos)


func _handle_unit_drag_release(screen_pos: Vector2) -> void:
	var uid := _active_drag_unit_id
	_pending_drag_unit_id = ""
	if uid.is_empty():
		return
	var drop_coord := _battlefield.screen_pos_to_coord(screen_pos)
	_cancel_all_drags()
	var drag_u := _find_visible_unit(uid)
	if drag_u.is_empty() or not HexGridUtility.is_valid(drop_coord):
		_refresh_ui()
		return
	var orig_p: Dictionary = drag_u.get("position", {})
	var orig_coord := Vector2i(int(orig_p.get("q", 999)), int(orig_p.get("r", 999)))
	if drop_coord == orig_coord or not HexGridUtility.is_in_deployment_zone(drop_coord, _my_side):
		_refresh_ui()
		return

	var occupant := _find_unit_at_coord(drop_coord)
	if occupant.is_empty():
		NetworkManager.send_reposition_unit(uid, drop_coord)
	else:
		var target_id := str(occupant.get("unit_id", ""))
		if target_id == uid:
			_refresh_ui()
		elif _is_mergeable_pair(uid, target_id):
			NetworkManager.send_merge_units(uid, target_id, "NONE", drop_coord)
		elif str(occupant.get("owner_side", "")) == _my_side:
			NetworkManager.send_swap_units(uid, target_id)
		else:
			_refresh_ui()


func _can_drop_card_at(utype: String, coord: Vector2i) -> bool:
	if utype.is_empty() or not HexGridUtility.is_valid(coord):
		return false
	if not HexGridUtility.is_in_deployment_zone(coord, _my_side):
		return false
	var occ := _find_unit_at_coord(coord)
	if occ.is_empty():
		var board_count := int(_view.get("board_units_count", (_view.get("visible_units", []) as Array).size()))
		var board_cap := int(_view.get("max_board_units", 5))
		return board_count < board_cap
	return (
		str(occ.get("owner_side", "")) == _my_side
		and str(occ.get("unit_type", "")).to_upper() == utype
		and int(occ.get("tier", 1)) < 3
	)


func _update_card_drag_visual(idx: int, screen_pos: Vector2) -> void:
	var utype := _card_unit_type_at(idx)
	if utype.is_empty():
		return
	var uname := LocalizationManager.translate("UNIT_%s" % utype)
	var coord := _battlefield.screen_pos_to_coord(screen_pos)
	if not HexGridUtility.is_valid(coord):
		_battlefield.hide_drag_preview()
		_show_drag_pill(uname, screen_pos, Color(0.32, 0.92, 1.0))
		return

	_drag_pill.visible = false
	var occ := _find_unit_at_coord(coord)
	if not HexGridUtility.is_in_deployment_zone(coord, _my_side):
		_battlefield.show_drag_preview(coord, utype, 1, "INVALID", LocalizationManager.translate("DRAG_INVALID_TAG"))
	elif not occ.is_empty():
		if str(occ.get("owner_side", "")) == _my_side and str(occ.get("unit_type", "")).to_upper() == utype and int(occ.get("tier", 1)) < 3:
			var next_tier := mini(3, int(occ.get("tier", 1)) + 1)
			_battlefield.show_drag_preview(coord, utype, next_tier, "STACK", LocalizationManager.translate("DRAG_STACK_TAG"))
		else:
			_battlefield.show_drag_preview(coord, utype, 1, "INVALID", LocalizationManager.translate("DRAG_INVALID_TAG"))
	else:
		var board_count := int(_view.get("board_units_count", (_view.get("visible_units", []) as Array).size()))
		var board_cap := int(_view.get("max_board_units", 5))
		if board_count < board_cap:
			_battlefield.show_drag_preview(coord, utype, 1, "DEPLOY", LocalizationManager.translate("DRAG_DEPLOY_TAG"))
		else:
			_battlefield.show_drag_preview(coord, utype, 1, "INVALID", LocalizationManager.translate("DRAG_INVALID_TAG"))


func _update_unit_drag_visual(unit_id: String, screen_pos: Vector2) -> void:
	var u := _find_visible_unit(unit_id)
	if u.is_empty():
		return
	var utype := str(u.get("unit_type", "GUARDIAN")).to_upper()
	var tier := int(u.get("tier", 1))
	var coord := _battlefield.screen_pos_to_coord(screen_pos)
	if not HexGridUtility.is_valid(coord):
		_battlefield.hide_drag_preview()
		_show_drag_pill(LocalizationManager.translate("UNIT_%s" % utype), screen_pos, Color(0.32, 0.92, 1.0))
		return

	_drag_pill.visible = false
	if not HexGridUtility.is_in_deployment_zone(coord, _my_side):
		_battlefield.show_drag_preview(coord, utype, tier, "INVALID", LocalizationManager.translate("DRAG_INVALID_TAG"))
		return
	var occ := _find_unit_at_coord(coord)
	if occ.is_empty():
		_battlefield.show_drag_preview(coord, utype, tier, "MOVE", LocalizationManager.translate("DRAG_MOVE_TAG"))
	elif str(occ.get("unit_id", "")) == unit_id:
		_battlefield.show_drag_preview(coord, utype, tier, "MOVE", "")
	elif _is_mergeable_pair(unit_id, str(occ.get("unit_id", ""))):
		_battlefield.show_drag_preview(coord, utype, mini(3, tier + 1), "STACK", LocalizationManager.translate("DRAG_STACK_TAG"))
	else:
		_battlefield.show_drag_preview(coord, utype, tier, "SWAP", LocalizationManager.translate("DRAG_SWAP_TAG"))


func _show_drag_pill(text: String, screen_pos: Vector2, accent: Color) -> void:
	_drag_pill_lbl.text = text
	_drag_pill_lbl.modulate = accent
	_drag_pill.position = screen_pos - Vector2(_drag_pill.size.x * 0.5, _drag_pill.size.y + 18.0)
	_drag_pill.visible = true


func _cancel_all_drags() -> void:
	if not _active_drag_unit_id.is_empty():
		_battlefield.set_unit_dimmed(_active_drag_unit_id, false)
	_active_drag_card_idx = -1
	_pending_drag_unit_id = ""
	_active_drag_unit_id = ""
	_drag_pill.visible = false
	_battlefield.hide_drag_preview()


func _on_unit_selected(unit_id: String) -> void:
	if not _active_drag_unit_id.is_empty():
		return
	AudioManager.play_cue("select")
	_error_flash_timer = 0.0

	if _phase != "PLANNING" or bool(_view.get("locked", false)):
		var bu := _battlefield.get_unit_state(unit_id)
		if bu.is_empty():
			return
		_selected_unit_id = "" if _selected_unit_id == unit_id else unit_id
		if _selected_unit_id.is_empty():
			_battlefield.set_range_preview(Vector2i(999, 999), 0, "")
		else:
			var bp := Vector2i(int(bu.get("position", {}).get("q", bu.get("q", 999))), int(bu.get("position", {}).get("r", bu.get("r", 999))))
			var brng := int(bu.get("attack_range", 1))
			_battlefield.set_range_preview(bp, brng, _selected_unit_id)
		return

	var u := _find_visible_unit(unit_id)
	if u.is_empty():
		u = _battlefield.get_unit_state(unit_id)
	if u.is_empty():
		return

	var is_mine := str(u.get("owner_side", "")) == _my_side
	if not is_mine:
		_selected_card_idx = -1
		_selected_unit_id = "" if _selected_unit_id == unit_id else unit_id
		_refresh_ui()
		return

	# Drop-to-stack ★ Rank-Up when a matching Draft Card is active
	if _selected_card_idx >= 0:
		var card_utype := _selected_card_unit_type()
		if not card_utype.is_empty() and str(u.get("unit_type", "")).to_upper() == card_utype and int(u.get("tier", 1)) < 3:
			var pos_d: Dictionary = u.get("position", {})
			if not pos_d.is_empty():
				NetworkManager.send_deploy_unit(_selected_card_idx, Vector2i(int(pos_d["q"]), int(pos_d["r"])))
				return

	# One-action on-board stack-merge when clicking another matching same-tier unit
	if not _selected_unit_id.is_empty() and _selected_unit_id != unit_id:
		if _is_mergeable_pair(_selected_unit_id, unit_id):
			var pos_d: Dictionary = u.get("position", {})
			var trg := Vector2i(int(pos_d.get("q", 0)), int(pos_d.get("r", 0)))
			NetworkManager.send_merge_units(_selected_unit_id, unit_id, "NONE", trg)
			return

	_selected_card_idx = -1
	_selected_unit_id = "" if _selected_unit_id == unit_id else unit_id
	_refresh_ui()


func _on_tile_selected(coord: Vector2i) -> void:
	if _phase != "PLANNING" or bool(_view.get("locked", false)):
		if not _selected_unit_id.is_empty():
			_selected_unit_id = ""
			_battlefield.set_range_preview(Vector2i(999, 999), 0, "")
		return
	if _selected_card_idx >= 0:
		if not HexGridUtility.is_in_deployment_zone(coord, _my_side):
			_set_transient_error(LocalizationManager.translate_error("OUTSIDE_DEPLOYMENT_ZONE", "Place inside your highlighted hex zone."), Color(1.0, 0.45, 0.45))
			return
		NetworkManager.send_deploy_unit(_selected_card_idx, coord)
		return
	if not _selected_unit_id.is_empty():
		var sel_u := _find_visible_unit(_selected_unit_id)
		var occupant := _find_unit_at_coord(coord)
		if occupant.is_empty():
			if not sel_u.is_empty() and str(sel_u.get("owner_side", "")) == _my_side:
				if not HexGridUtility.is_in_deployment_zone(coord, _my_side):
					_set_transient_error(LocalizationManager.translate_error("OUTSIDE_DEPLOYMENT_ZONE", "Move inside your highlighted hex zone."), Color(1.0, 0.45, 0.45))
					return
				NetworkManager.send_reposition_unit(_selected_unit_id, coord)
			else:
				_selected_unit_id = ""
				_refresh_ui()
		else:
			_on_unit_selected(str(occupant["unit_id"]))
	else:
		var occ := _find_unit_at_coord(coord)
		if not occ.is_empty():
			_on_unit_selected(str(occ["unit_id"]))


func _on_merge_button_pressed() -> void:
	var pair_a := _selected_unit_id
	var pair_b := _first_merge_partner_for(_selected_unit_id) if not _selected_unit_id.is_empty() else ""
	if pair_b.is_empty():
		var pairs: Array = _view.get("mergeable_pairs", [])
		if not pairs.is_empty() and pairs[0] is Array and (pairs[0] as Array).size() >= 2:
			pair_a = str(pairs[0][0])
			pair_b = str(pairs[0][1])
	if pair_a.is_empty() or pair_b.is_empty():
		return
	var ua := _find_visible_unit(pair_a)
	var pos_d: Dictionary = ua.get("position", {})
	var trg := Vector2i(int(pos_d.get("q", 0)), int(pos_d.get("r", 0)))
	AudioManager.play_cue("select")
	NetworkManager.send_merge_units(pair_a, pair_b, "NONE", trg)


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
	var enemy_side := "B" if _my_side == "A" else "A"
	var my_wins := int(wins.get(_my_side, 0))
	var opp_wins := int(wins.get(enemy_side, 0))
	var opp_ready := bool(_view.get("opponent_locked", false))
	var opp_conn := bool(_view.get("opponent_connected", true))

	_round_lbl.text = LocalizationManager.trf("BATTLE_ROUND_PILL_FMT", {"round": round_num})
	var you_lbl := LocalizationManager.translate("BATTLE_YOU_SHORT")
	var enemy_lbl := LocalizationManager.translate("BATTLE_ENEMY_SHORT")
	var opp_tag := LocalizationManager.translate("BATTLE_OPP_READY" if opp_ready else "BATTLE_OPP_PLANNING")
	var conn_suffix := "" if opp_conn else " | " + LocalizationManager.translate("BATTLE_OFFLINE")
	_opp_lbl.text = "%s %d - %d %s  (%s%s)" % [
		you_lbl,
		my_wins,
		opp_wins,
		enemy_lbl,
		opp_tag,
		conn_suffix,
	]

	var is_prep := (_phase == "PLANNING")
	_prep_dock.visible = is_prep
	_combat_dock.visible = (_phase == "BATTLE")

	if not is_prep:
		_battlefield.clear_highlights()
		_refresh_guide_banner()
		if _phase == "BATTLE":
			_refresh_combat_scoreboard()
			_refresh_objective_badges()
		return

	var locked := bool(_view.get("locked", false))
	var deployed := int(_view.get("deployments_used", 0))
	var max_picks := int(_view.get("max_deployments_per_round", 3))
	var board_count := int(_view.get("board_units_count", (_view.get("visible_units", []) as Array).size()))
	var board_cap := int(_view.get("max_board_units", 5))
	var rerolls := int(_view.get("rerolls_remaining", 0))
	_supply_lbl.text = LocalizationManager.trf("BATTLE_SQUAD_FMT", {
		"used": deployed,
		"max": max_picks,
		"board": board_count,
		"cap": board_cap,
	})

	for i in _slot_pips.size():
		if i < deployed:
			_slot_pips[i].color = Color(1.0, 0.86, 0.28)
		else:
			_slot_pips[i].color = Color(0.16, 0.23, 0.36)

	_reroll_btn.text = LocalizationManager.trf("BATTLE_REROLLS_FMT", {"rerolls": rerolls})
	_reroll_btn.disabled = locked or rerolls <= 0 or deployed >= max_picks
	_ready_btn.disabled = locked
	_ready_btn.text = LocalizationManager.translate("BATTLE_READY")
	if not locked and (deployed >= 1 or board_count >= 1):
		GameTheme.style_cta_button(_ready_btn, "EMERALD", 10, 12, 6)
	else:
		GameTheme.style_button(_ready_btn, Color(0.10, 0.22, 0.20, 0.92), Color(0.24, 0.62, 0.50, 0.65), 10, 1, 12, 6)

	var stackable_types := {}
	for vu in _view.get("visible_units", []):
		if str(vu.get("owner_side", "")) == _my_side and int(vu.get("tier", 1)) < 3:
			stackable_types[str(vu.get("unit_type", "")).to_upper()] = true

	var offer_val: Variant = _view.get("active_offer", null)
	for i in 3:
		if offer_val is Dictionary and not locked:
			var opts: Array = offer_val.get("options", [])
			if i < opts.size():
				var opt_type := str(opts[i].get("unit_type", "")).to_upper()
				_draft_cards[i].set_offer(i, opts[i], i == _selected_card_idx, stackable_types.has(opt_type))
				_draft_cards[i].disabled = false
				_draft_cards[i].visible = true
			else:
				_draft_cards[i].disabled = true
				_draft_cards[i].visible = false
		else:
			_draft_cards[i].disabled = true
			_draft_cards[i].visible = (deployed < max_picks)

	var pairs: Array = _view.get("mergeable_pairs", [])
	var all_merge_coords: Array[Vector2i] = []
	var merge_coord_seen := {}
	for pair in pairs:
		if pair is Array and pair.size() >= 2:
			for pid in [str(pair[0]), str(pair[1])]:
				var mu := _find_visible_unit(pid)
				var mp: Dictionary = mu.get("position", {})
				if not mp.is_empty():
					var mc := Vector2i(int(mp["q"]), int(mp["r"]))
					if not merge_coord_seen.has(mc):
						merge_coord_seen[mc] = true
						all_merge_coords.append(mc)

	# Matching friendly units that can ★ Rank-Up via drop-to-stack for selected Draft Card
	var stack_upgrade_coords: Array[Vector2i] = []
	var card_utype := _selected_card_unit_type()
	if not card_utype.is_empty():
		for vu in _view.get("visible_units", []):
			if str(vu.get("owner_side", "")) == _my_side and str(vu.get("unit_type", "")).to_upper() == card_utype and int(vu.get("tier", 1)) < 3:
				var vp_d: Dictionary = vu.get("position", {})
				if not vp_d.is_empty():
					stack_upgrade_coords.append(Vector2i(int(vp_d["q"]), int(vp_d["r"])))

	var partner_coords: Array[Vector2i] = []
	var range_origin := Vector2i(999, 999)
	var range_val := 0

	if not _selected_unit_id.is_empty():
		var su := _find_visible_unit(_selected_unit_id)
		if not su.is_empty():
			var utype := str(su["unit_type"]).to_upper()
			var uname := LocalizationManager.translate("UNIT_%s" % utype)
			var tier := int(su["tier"])
			var spec := str(su.get("specialization", "NONE"))
			var spec_tag := "" if spec == "NONE" else (" " + spec.substr(0, 3))
			var stats_line := LocalizationManager.trf("UNIT_INSPECT_FMT", {
				"unit": uname,
				"tier": tier,
				"spec": spec_tag,
				"hp": int(su["current_hp"]),
				"dmg": int(su["damage"]),
				"rng": int(su["attack_range"]),
				"armor": int(su.get("armor", 0)),
			})
			_unit_info_lbl.text = stats_line
			_unit_skill_lbl.text = LocalizationManager.trf("INSPECT_SKILL_FMT", {
				"energy": int(su.get("energy", 0)),
				"max_e": maxi(4, int(su.get("max_energy", 4))),
				"skill": HeroCatalogUI.skill_name(utype),
				"desc": HeroCatalogUI.skill_desc(utype),
			})
			_inspector_portrait.texture = HeroCatalogUI.portrait_texture(utype)
			_inspector_portrait_box.visible = true
			var u_col := GameTheme.role_color(utype)
			GameTheme.style_panel(_inspector_portrait_box, Color(0.06, 0.11, 0.22, 0.96), Color(u_col.r, u_col.g, u_col.b, 0.90), 2, 8, 3, 3)
			_clear_sel_btn.visible = true

			range_origin = Vector2i(int(su["position"]["q"]), int(su["position"]["r"]))
			range_val = int(su.get("attack_range", 1))

			for pair in pairs:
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
			_set_idle_inspector(pairs)
	elif _selected_card_idx >= 0:
		var cdef := _selected_card_dict()
		if not cdef.is_empty():
			var c_utype := str(cdef.get("unit_type", "GUARDIAN")).to_upper()
			var c_uname := LocalizationManager.translate("UNIT_%s" % c_utype)
			_unit_info_lbl.text = LocalizationManager.trf("UNIT_INSPECT_FMT", {
				"unit": c_uname,
				"tier": 1,
				"spec": "",
				"hp": int(cdef.get("max_hp", 0)),
				"dmg": int(cdef.get("damage", 0)),
				"rng": int(cdef.get("attack_range", 1)),
				"armor": 0,
			})
			_unit_skill_lbl.text = LocalizationManager.trf("INSPECT_SKILL_FMT", {
				"energy": 0,
				"max_e": 4,
				"skill": HeroCatalogUI.skill_name(c_utype),
				"desc": HeroCatalogUI.skill_desc(c_utype),
			})
			_inspector_portrait.texture = HeroCatalogUI.portrait_texture(c_utype)
			_inspector_portrait_box.visible = true
			var c_col := GameTheme.role_color(c_utype)
			GameTheme.style_panel(
				_inspector_portrait_box,
				Color(0.05 + c_col.r * 0.14, 0.08 + c_col.g * 0.14, 0.16 + c_col.b * 0.16, 0.96),
				Color(1.0, 0.86, 0.30, 0.95),
				2, 8, 3, 3
			)
			_clear_sel_btn.visible = true
			if _hovered_coord.x < 900 and HexGridUtility.is_in_deployment_zone(_hovered_coord, _my_side):
				range_origin = _hovered_coord
				range_val = int(cdef.get("attack_range", 1))
		else:
			_set_idle_inspector(pairs)
	else:
		_set_idle_inspector(pairs)

	var can_merge := (not locked) and (not pairs.is_empty())
	_merge_btn.disabled = not can_merge
	if can_merge:
		GameTheme.style_cta_button(_merge_btn, "GOLD", 10, 10, 6)
	else:
		GameTheme.style_button(_merge_btn, Color(0.11, 0.16, 0.24, 0.85), Color(0.30, 0.42, 0.58, 0.45), 10, 1, 10, 6)

	_refresh_guide_banner()

	var can_deploy_empty := (board_count < board_cap)
	var sel_is_mine := true
	if not _selected_unit_id.is_empty():
		var sel_u := _find_visible_unit(_selected_unit_id)
		sel_is_mine = (not sel_u.is_empty()) and (str(sel_u.get("owner_side", "")) == _my_side)
	var show_valid := (not locked) and (
		(_selected_card_idx >= 0 and can_deploy_empty)
		or (not _selected_unit_id.is_empty() and sel_is_mine)
	)
	# Keep idle grid uniform & light; highlight placement cells only when placing/moving a unit
	var show_zone_idle := false
	_battlefield.update_planning_highlights(
		_view.get("legal_deployment_cells", []),
		_selected_unit_id,
		partner_coords,
		show_valid,
		show_zone_idle,
		all_merge_coords,
		pairs,
		range_origin,
		range_val,
		stack_upgrade_coords
	)


func _set_idle_inspector(pairs: Array) -> void:
	_inspector_portrait.texture = null
	_inspector_portrait_box.visible = false
	_clear_sel_btn.visible = false
	_unit_info_lbl.text = (
		LocalizationManager.translate("UNIT_READY_MERGE_HINT")
		if not pairs.is_empty()
		else LocalizationManager.translate("BATTLE_SELECT_UNIT_HINT")
	)
	_unit_skill_lbl.text = LocalizationManager.translate("INSPECT_IDLE_TIP")


func _refresh_guide_banner() -> void:
	if _phase == "BATTLE" and _zoom_reset_btn != null:
		_refresh_zoom_label()
	if _error_flash_timer > 0.0:
		return
	if _phase == "BATTLE":
		_set_guide_message(LocalizationManager.translate("GUIDE_STEP_BATTLE"), Color(1.0, 0.86, 0.36))
		return
	if _phase != "PLANNING" or _view.is_empty():
		return

	var locked := bool(_view.get("locked", false))
	var deployed := int(_view.get("deployments_used", 0))
	var max_picks := int(_view.get("max_deployments_per_round", 3))
	var pairs: Array = _view.get("mergeable_pairs", [])

	if locked:
		_set_guide_message(LocalizationManager.translate("GUIDE_STEP_LOCKED"), Color(0.75, 0.88, 1.0))
	elif _selected_card_idx >= 0:
		var ut := _selected_card_unit_type()
		var unit_name := LocalizationManager.translate("UNIT_%s" % ut) if not ut.is_empty() else ""
		_set_guide_message(
			LocalizationManager.trf("GUIDE_STEP_DEPLOY", {"unit": unit_name}),
			Color(0.35, 0.95, 1.0)
		)
	elif not pairs.is_empty():
		_set_guide_message(LocalizationManager.translate("GUIDE_STEP_MERGE_READY"), Color(0.32, 0.98, 0.62))
	elif deployed == 0:
		_set_guide_message(
			LocalizationManager.trf("GUIDE_STEP_DRAFT", {"used": deployed, "max": max_picks}),
			Color(0.45, 0.90, 1.0)
		)
	elif deployed < max_picks:
		_set_guide_message(
			LocalizationManager.trf("GUIDE_STEP_MORE_OR_READY", {"used": deployed, "max": max_picks}),
			Color(0.76, 0.90, 1.0)
		)
	else:
		_set_guide_message(LocalizationManager.translate("GUIDE_STEP_FULL_READY"), Color(0.35, 0.96, 0.70))


func _set_guide_message(text: String, accent_col: Color) -> void:
	_banner_msg_lbl.text = text
	_banner_msg_lbl.modulate = accent_col
	GameTheme.style_panel(
		_guide_banner,
		Color(0.06, 0.12, 0.23, 0.94),
		Color(accent_col.r, accent_col.g, accent_col.b, 0.84),
		2,
		11,
		14,
		7
	)


func _set_transient_error(text: String, col: Color) -> void:
	_error_flash_timer = 3.5
	_set_guide_message(text, col)


func _reset_combat_hud_state() -> void:
	_combat_scores = {"A": 0, "B": 0}
	_battle_alive = {"A": 0, "B": 0}
	_battle_unit_sides.clear()
	_obj_states = {"LEFT": "NEUTRAL", "CENTER": "NEUTRAL", "RIGHT": "NEUTRAL"}
	_refresh_combat_scoreboard()
	_refresh_objective_badges()


func _seed_battle_unit_counts(units: Array) -> void:
	_battle_alive = {"A": 0, "B": 0}
	_battle_unit_sides.clear()
	for u in units:
		var uid := str(u.get("unit_id", ""))
		var side := str(u.get("owner_side", "A"))
		_battle_unit_sides[uid] = side
		if bool(u.get("alive", true)) and _battle_alive.has(side):
			_battle_alive[side] = int(_battle_alive[side]) + 1


func _refresh_combat_scoreboard() -> void:
	var enemy_side := "B" if _my_side == "A" else "A"
	var my_alive := int(_battle_alive.get(_my_side, 0))
	var opp_alive := int(_battle_alive.get(enemy_side, 0))

	if _objectives_enabled:
		var my_score := int(_combat_scores.get(_my_side, 0))
		var opp_score := int(_combat_scores.get(enemy_side, 0))
		_combat_you_score_lbl.text = "%s %s" % [
			LocalizationManager.translate("COMBAT_YOU_LABEL"),
			LocalizationManager.format_number(my_score),
		]
		_combat_enemy_score_lbl.text = "%s %s" % [
			LocalizationManager.format_number(opp_score),
			LocalizationManager.translate("COMBAT_ENEMY_LABEL"),
		]
		var total := my_score + opp_score
		_combat_score_bar.value = 50.0 if total <= 0 else (100.0 * float(my_score) / float(total))
	else:
		_combat_you_score_lbl.text = "%s %s" % [
			LocalizationManager.translate("COMBAT_YOU_LABEL"),
			LocalizationManager.format_number(my_alive),
		]
		_combat_enemy_score_lbl.text = "%s %s" % [
			LocalizationManager.format_number(opp_alive),
			LocalizationManager.translate("COMBAT_ENEMY_LABEL"),
		]
		var total_alive := my_alive + opp_alive
		_combat_score_bar.value = 50.0 if total_alive <= 0 else (100.0 * float(my_alive) / float(total_alive))

	_combat_score_lbl.text = LocalizationManager.trf("COMBAT_ALIVE_FMT", {
		"mine": my_alive,
		"enemy": opp_alive,
	})


func _refresh_objective_badges() -> void:
	for oid in OBJ_IDS:
		var badge: PanelContainer = _obj_badges[oid]
		var lbl: Label = _obj_badge_lbls[oid]
		var state := str(_obj_states.get(oid, "NEUTRAL"))
		var short_txt := _obj_short_name(oid)
		lbl.text = "%s: %s" % [oid.substr(0, 1), short_txt]
		match state:
			"YOU":
				GameTheme.style_panel(badge, Color(0.08, 0.24, 0.42, 0.96), Color(0.24, 0.80, 1.0, 0.95), 2, 7, 8, 4)
				lbl.modulate = Color(0.45, 0.92, 1.0)
			"ENEMY":
				GameTheme.style_panel(badge, Color(0.36, 0.10, 0.15, 0.96), Color(1.0, 0.34, 0.38, 0.95), 2, 7, 8, 4)
				lbl.modulate = Color(1.0, 0.56, 0.56)
			"CONTESTED":
				GameTheme.style_panel(badge, Color(0.34, 0.18, 0.06, 0.96), Color(1.0, 0.56, 0.16, 0.95), 2, 7, 8, 4)
				lbl.modulate = Color(1.0, 0.74, 0.30)
			_:
				GameTheme.style_panel(badge, Color(0.10, 0.13, 0.20, 0.90), Color(0.56, 0.50, 0.26, 0.72), 1, 7, 8, 4)
				lbl.modulate = Color(0.95, 0.84, 0.42)


func _obj_short_name(oid: String) -> String:
	match oid:
		"LEFT":
			return LocalizationManager.translate("OBJ_L_SHORT")
		"CENTER":
			return LocalizationManager.translate("OBJ_C_SHORT")
		"RIGHT":
			return LocalizationManager.translate("OBJ_R_SHORT")
		_:
			return oid


func _push_combat_feed(line: String) -> void:
	_combat_logs.append(line)
	if _combat_logs.size() > 2:
		_combat_logs = _combat_logs.slice(_combat_logs.size() - 2)
	_combat_log_lbl.text = "  •  ".join(_combat_logs)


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
