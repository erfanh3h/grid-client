extends Control
## Development-only interactive planning sandbox driven by authoritative Python PlanningPhaseService.

const REQUEST_FILE_USER_PATH := "user://dev_planning_req.json"

@onready var _board_canvas: DevHexBoardCanvas = %BoardCanvas
@onready var _status_label: Label = %StatusLabel
@onready var _phase_label: Label = %PhaseLabel
@onready var _formation_label: Label = %FormationLabel
@onready var _player_a_btn: Button = %PlayerABtn
@onready var _player_b_btn: Button = %PlayerBBtn
@onready var _flip_b_check: CheckBox = %FlipBCheck
@onready var _reroll_btn: Button = %RerollBtn
@onready var _lock_btn: Button = %LockBtn
@onready var _timeout_btn: Button = %TimeoutBtn
@onready var _reset_btn: Button = %ResetBtn
@onready var _cmd_option: OptionButton = %CommandOption
@onready var _cmd_target_option: OptionButton = %CommandTargetOption
@onready var _apply_cmd_btn: Button = %ApplyCommandBtn
@onready var _merge_box: VBoxContainer = %MergeBox
@onready var _merge_info_label: Label = %MergeInfoLabel
@onready var _merge_off_btn: Button = %MergeOffensiveBtn
@onready var _merge_def_btn: Button = %MergeDefensiveBtn
@onready var _merge_keep_a_btn: Button = %KeepCellABtn
@onready var _merge_keep_b_btn: Button = %KeepCellBBtn

@onready var _draft_buttons: Array[Button] = [%CardBtn0, %CardBtn1, %CardBtn2]

var _python_exe: String = ""
var _server_dir: String = ""
var _state: Dictionary = {}
var _view: Dictionary = {}
var _active_player_id: String = "dev_player_a"
var _selected_card_idx: int = -1
var _selected_unit: Dictionary = {}
var _merge_partner: Dictionary = {}
var _survivor_coord: Vector2i = Vector2i(999, 999)


func _ready() -> void:
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null:
		layout_direction = loc.get_layout_direction()
	_resolve_backend_paths()
	_setup_controls()
	_call_python({"action": "init", "seed": "dev-sandbox-seed-1", "player_id": _active_player_id})


func _resolve_backend_paths() -> void:
	var project_root := ProjectSettings.globalize_path("res://").simplify_path()
	var repo_root := project_root.get_base_dir()
	_server_dir = repo_root.path_join("server")
	_python_exe = _server_dir.path_join(".venv/Scripts/python.exe")
	if not FileAccess.file_exists(_python_exe):
		_python_exe = "python"


func _setup_controls() -> void:
	_board_canvas.hex_clicked.connect(_on_hex_clicked)
	_player_a_btn.pressed.connect(func() -> void: _switch_player("dev_player_a"))
	_player_b_btn.pressed.connect(func() -> void: _switch_player("dev_player_b"))
	_flip_b_check.toggled.connect(func(_v: bool) -> void: _refresh_ui())
	_reroll_btn.pressed.connect(_on_reroll_pressed)
	_lock_btn.pressed.connect(_on_lock_pressed)
	_timeout_btn.pressed.connect(_on_timeout_pressed)
	_reset_btn.pressed.connect(_on_reset_pressed)
	_apply_cmd_btn.pressed.connect(_on_apply_command_pressed)
	_merge_off_btn.pressed.connect(func() -> void: _execute_merge("OFFENSIVE"))
	_merge_def_btn.pressed.connect(func() -> void: _execute_merge("DEFENSIVE"))
	_merge_keep_a_btn.pressed.connect(func() -> void: _set_survivor_from_unit(_selected_unit))
	_merge_keep_b_btn.pressed.connect(func() -> void: _set_survivor_from_unit(_merge_partner))

	for idx in 3:
		var captured_idx := idx
		_draft_buttons[idx].pressed.connect(func() -> void: _on_draft_card_selected(captured_idx))

	_cmd_option.clear()
	_cmd_option.add_item("OVERDRIVE")
	_cmd_option.add_item("FOCUS_FIRE")
	_cmd_option.add_item("FORTIFY")

	_cmd_target_option.clear()
	_cmd_target_option.add_item("LEFT")
	_cmd_target_option.add_item("CENTER")
	_cmd_target_option.add_item("RIGHT")


func _call_python(payload: Dictionary) -> void:
	if not _state.is_empty():
		payload["state"] = _state
	payload["player_id"] = _active_player_id

	var req_abs := ProjectSettings.globalize_path(REQUEST_FILE_USER_PATH)
	var file := FileAccess.open(REQUEST_FILE_USER_PATH, FileAccess.WRITE)
	if file == null:
		_status_label.text = "ERROR: Could not write dev request file."
		return
	file.store_string(JSON.stringify(payload))
	file.close()

	var output: Array = []
	var args := PackedStringArray([
		"-c",
		"import os, sys; os.chdir(sys.argv[1]); from app.services.planning_cli import main; raise SystemExit(main(['planning_cli', sys.argv[2]]))",
		_server_dir,
		req_abs,
	])
	var exit_code := OS.execute(_python_exe, args, output, true)
	if exit_code != 0 or output.is_empty():
		_status_label.text = "Backend error (exit=%d): %s" % [exit_code, str(output)]
		return

	var raw_json := str(output[0]).strip_edges()
	var parsed: Variant = JSON.parse_string(raw_json)
	if not (parsed is Dictionary):
		_status_label.text = "Invalid JSON from backend: %s" % raw_json
		return

	var resp: Dictionary = parsed
	if resp.has("state"):
		_state = resp["state"]
	if resp.has("view"):
		_view = resp["view"]
	var prefix := "OK" if bool(resp.get("ok", false)) else ("REJECTED [%s]" % str(resp.get("code", "")))
	_status_label.text = "%s: %s" % [prefix, str(resp.get("message", ""))]
	if bool(resp.get("ok", false)):
		_selected_card_idx = -1
		_selected_unit = {}
		_merge_partner = {}
		_survivor_coord = Vector2i(999, 999)
	_refresh_ui()


func _switch_player(player_id: String) -> void:
	_active_player_id = player_id
	_selected_card_idx = -1
	_selected_unit = {}
	_merge_partner = {}
	_call_python({"action": "view"})


func _on_draft_card_selected(idx: int) -> void:
	_selected_card_idx = idx
	_selected_unit = {}
	_merge_partner = {}
	_status_label.text = "Draft card #%d selected. Tap an empty highlighted hex in your deployment zone." % (idx + 1)
	_refresh_ui()


func _on_hex_clicked(coord: Vector2i) -> void:
	var units: Array = _view.get("visible_units", [])
	var clicked_unit := _find_unit_at(units, coord)

	# 1) Deploying newly selected draft card
	if _selected_card_idx >= 0:
		_call_python({
			"action": "deploy",
			"choice_index": _selected_card_idx,
			"q": coord.x,
			"r": coord.y,
		})
		return

	# 2) If a friendly unit is already selected, check merge partner or reposition
	if not _selected_unit.is_empty():
		var sel_id := str(_selected_unit.get("unit_id", ""))
		if not clicked_unit.is_empty():
			var clicked_id := str(clicked_unit.get("unit_id", ""))
			if clicked_id == sel_id:
				_selected_unit = {}
				_merge_partner = {}
				_refresh_ui()
				return
			if _are_mergeable(sel_id, clicked_id):
				_merge_partner = clicked_unit
				_set_survivor_from_unit(_selected_unit)
				_refresh_ui()
				return
			_selected_unit = clicked_unit
			_merge_partner = {}
			_refresh_ui()
			return
		# Clicked empty hex -> request authoritative reposition
		_call_python({
			"action": "reposition",
			"unit_id": sel_id,
			"q": coord.x,
			"r": coord.y,
		})
		return

	# 3) Otherwise select unit on hex if present
	if not clicked_unit.is_empty():
		_selected_unit = clicked_unit
		_merge_partner = {}
		_status_label.text = "Selected %s. Tap an empty zone hex to reposition or a green neighbor to merge." % str(clicked_unit.get("unit_type", ""))
		_refresh_ui()


func _find_unit_at(units: Array, coord: Vector2i) -> Dictionary:
	for u in units:
		var pos: Dictionary = u.get("position", {})
		if not pos.is_empty() and int(pos["q"]) == coord.x and int(pos["r"]) == coord.y:
			return u
	return {}


func _are_mergeable(id_a: String, id_b: String) -> bool:
	for pair in _view.get("mergeable_pairs", []):
		if (pair[0] == id_a and pair[1] == id_b) or (pair[0] == id_b and pair[1] == id_a):
			return true
	return false


func _set_survivor_from_unit(u: Dictionary) -> void:
	var pos: Dictionary = u.get("position", {})
	if not pos.is_empty():
		_survivor_coord = Vector2i(int(pos["q"]), int(pos["r"]))
	_refresh_ui()


func _execute_merge(spec: String) -> void:
	if _selected_unit.is_empty() or _merge_partner.is_empty():
		return
	_call_python({
		"action": "merge",
		"unit_a_id": str(_selected_unit["unit_id"]),
		"unit_b_id": str(_merge_partner["unit_id"]),
		"specialization": spec,
		"q": _survivor_coord.x,
		"r": _survivor_coord.y,
	})


func _on_reroll_pressed() -> void:
	_call_python({"action": "reroll"})


func _on_lock_pressed() -> void:
	_call_python({"action": "lock"})


func _on_timeout_pressed() -> void:
	_call_python({"action": "timeout"})


func _on_reset_pressed() -> void:
	_state = {}
	_call_python({"action": "init", "seed": "dev-sandbox-seed-%d" % Time.get_ticks_msec()})


func _on_apply_command_pressed() -> void:
	var cmd := _cmd_option.get_item_text(_cmd_option.selected)
	var target := _cmd_target_option.get_item_text(_cmd_target_option.selected)
	_call_python({
		"action": "select_command",
		"command_type": cmd,
		"target_objective": null if cmd == "OVERDRIVE" else target,
	})


func _refresh_ui() -> void:
	if _view.is_empty():
		return

	var side := str(_view.get("player_side", "A"))
	var phase := str(_view.get("phase", "PLANNING"))
	var locked := bool(_view.get("locked", false))
	var opp_locked := bool(_view.get("opponent_locked", false))
	var drafted := int(_view.get("deployments_used", 0))
	var rerolls := int(_view.get("rerolls_remaining", 0))
	var cmd := str(_view.get("selected_command", "OVERDRIVE"))
	var cmd_target := str(_view.get("selected_command_target", ""))

	_phase_label.text = "[DEV SANDBOX]  Round %d  |  Phase: %s  |  Viewing: Player %s  |  Drafted: %d/4  |  Cmd: %s%s" % [
		int(_view.get("round_number", 1)),
		phase,
		side,
		drafted,
		cmd,
		("" if cmd_target.is_empty() or cmd_target == "<null>" else " (%s)" % cmd_target),
	]
	_player_a_btn.disabled = (_active_player_id == "dev_player_a")
	_player_b_btn.disabled = (_active_player_id == "dev_player_b")
	_reroll_btn.text = "Reroll (%d left)" % rerolls
	_reroll_btn.disabled = (rerolls <= 0 or locked or phase != "PLANNING" or drafted >= 4)
	_lock_btn.disabled = (locked or phase != "PLANNING")
	_lock_btn.text = "Locked" if locked else ("Lock Formation (Opp: %s)" % ("Locked" if opp_locked else "Open"))
	_timeout_btn.disabled = (phase != "PLANNING")

	var offer_val: Variant = _view.get("active_offer", null)
	for i in 3:
		if offer_val is Dictionary and not locked and phase == "PLANNING":
			var opts: Array = offer_val.get("options", [])
			var card: Dictionary = opts[i]
			var prefix := "▶ " if i == _selected_card_idx else ""
			_draft_buttons[i].text = "%s%s\nHP:%d DMG:%d RNG:%d\nATK:%.2fs SPD:%.2f" % [
				prefix,
				str(card["unit_type"]),
				int(card["max_hp"]),
				int(card["damage"]),
				int(card["attack_range"]),
				float(card["attack_interval_ms"]) / 1000.0,
				float(card["move_speed_fp"]) / 10000.0,
			]
			_draft_buttons[i].disabled = false
		else:
			_draft_buttons[i].text = "Draft Complete" if drafted >= 4 else "Unavailable"
			_draft_buttons[i].disabled = true

	var units: Array = _view.get("visible_units", [])
	var lines := PackedStringArray()
	for u in units:
		var pos: Dictionary = u.get("position", {})
		lines.append("P%s %s T%d (%s) @(%d,%d) HP:%d/%d DMG:%d" % [
			str(u["owner_side"]),
			str(u["unit_type"]),
			int(u["tier"]),
			str(u["specialization"]),
			int(pos.get("q", 0)),
			int(pos.get("r", 0)),
			int(u["current_hp"]),
			int(u["max_hp"]),
			int(u["damage"]),
		])
	_formation_label.text = "Formation:\n" + ("\n".join(lines) if not lines.is_empty() else "(none placed)")

	# Merge UI state
	var sel_coord := Vector2i(999, 999)
	var partner_coord := Vector2i(999, 999)
	var merge_highlights: Array[Vector2i] = []
	if not _selected_unit.is_empty():
		var sp: Dictionary = _selected_unit.get("position", {})
		sel_coord = Vector2i(int(sp["q"]), int(sp["r"]))
		var sel_id := str(_selected_unit["unit_id"])
		for pair in _view.get("mergeable_pairs", []):
			var other_id := ""
			if pair[0] == sel_id:
				other_id = str(pair[1])
			elif pair[1] == sel_id:
				other_id = str(pair[0])
			if not other_id.is_empty():
				for u in units:
					if str(u["unit_id"]) == other_id:
						var op: Dictionary = u["position"]
						merge_highlights.append(Vector2i(int(op["q"]), int(op["r"])))

	if not _merge_partner.is_empty():
		var pp: Dictionary = _merge_partner.get("position", {})
		partner_coord = Vector2i(int(pp["q"]), int(pp["r"]))
		_merge_box.visible = true
		_merge_info_label.text = "Merge %s (%d,%d) + (%d,%d) | Survivor: (%d,%d)" % [
			str(_selected_unit["unit_type"]),
			sel_coord.x, sel_coord.y,
			partner_coord.x, partner_coord.y,
			_survivor_coord.x, _survivor_coord.y,
		]
	else:
		_merge_box.visible = false

	_board_canvas.update_board_state(
		units,
		_view.get("legal_deployment_cells", []),
		sel_coord,
		partner_coord,
		merge_highlights,
		side,
		_flip_b_check.button_pressed
	)
