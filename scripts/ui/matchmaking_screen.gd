extends Control
## Online 2-player casual matchmaking screen with localized RTL/LTR status and queue controls.

@onready var _title_lbl: Label = %Title
@onready var _name_input: LineEdit = %NameInput
@onready var _find_btn: Button = %FindMatchBtn
@onready var _cancel_btn: Button = %CancelBtn
@onready var _back_btn: Button = %BackBtn
@onready var _status_lbl: Label = %StatusLabel
@onready var _poll_timer: Timer = %PollTimer

var _searching: bool = false
var _transitioning: bool = false


func _ready() -> void:
	var card := get_node_or_null("Center/Card") as PanelContainer
	if card != null:
		GameTheme.style_panel(card, Color(0.06, 0.10, 0.20, 0.97), Color(0.36, 0.64, 0.98, 0.92), 2, 18, 20, 18)
	GameTheme.style_input(_name_input, 10)
	GameTheme.style_cta_button(_find_btn, "EMERALD", 12, 16, 10)
	GameTheme.style_cta_button(_cancel_btn, "DANGER", 10, 14, 9)
	GameTheme.style_cta_button(_back_btn, "SLATE", 10, 14, 8)
	_apply_translations()
	EventBus.locale_updated.connect(func(_l: String) -> void: _apply_translations())

	_cancel_btn.visible = false
	_find_btn.pressed.connect(_on_find_pressed)
	_cancel_btn.pressed.connect(_on_cancel_pressed)
	_back_btn.pressed.connect(_on_back_pressed)
	_poll_timer.timeout.connect(_on_poll_timeout)

	EventBus.guest_session_ready.connect(_on_session_ready)
	EventBus.matchmaking_status_updated.connect(_on_status_updated)
	EventBus.match_found.connect(_on_match_found)
	EventBus.network_error_occurred.connect(_on_network_error)


func _apply_translations() -> void:
	LocalizationManager.apply_control_tree(self)
	_title_lbl.text = LocalizationManager.translate("MM_TITLE")
	_name_input.placeholder_text = LocalizationManager.translate("MM_NAME_PLACEHOLDER")
	_find_btn.text = LocalizationManager.translate("MM_FIND_MATCH")
	_cancel_btn.text = LocalizationManager.translate("MM_CANCEL_SEARCH")
	_back_btn.text = LocalizationManager.translate("NAV_BACK_ICON")
	if not _searching and not _transitioning:
		_status_lbl.text = LocalizationManager.translate("MM_READY_STATUS")


func _on_find_pressed() -> void:
	AudioManager.play_cue("select")
	_searching = true
	_find_btn.disabled = true
	_name_input.editable = false
	if not NetworkManager.has_guest_session():
		_status_lbl.text = LocalizationManager.translate("MM_SIGNING_IN")
		NetworkManager.login_guest(_name_input.text)
	else:
		_status_lbl.text = LocalizationManager.translate("MM_JOINING_QUEUE")
		NetworkManager.join_matchmaking_queue()


func _on_session_ready(player_id: String, _name: String) -> void:
	if _searching:
		_status_lbl.text = LocalizationManager.trf("MM_AUTH_JOINING", {"id": player_id})
		NetworkManager.join_matchmaking_queue()


func _on_status_updated(data: Dictionary) -> void:
	var st := str(data.get("status", "IDLE"))
	match st:
		"QUEUED":
			_searching = true
			_find_btn.visible = false
			_cancel_btn.visible = true
			_poll_timer.start()
			_status_lbl.text = LocalizationManager.trf(
				"MM_SEARCHING_FMT",
				{
					"seconds": int(data.get("wait_seconds", 0)),
					"queue": int(data.get("queue_size", 1)),
				}
			)
		"IDLE":
			_searching = false
			_poll_timer.stop()
			_find_btn.visible = true
			_find_btn.disabled = false
			_cancel_btn.visible = false
			_name_input.editable = true
			_status_lbl.text = LocalizationManager.translate("MM_CANCELLED")


func _on_match_found(data: Dictionary) -> void:
	if _transitioning:
		return
	_transitioning = true
	_searching = false
	_poll_timer.stop()
	AudioManager.play_cue("victory")
	_status_lbl.text = LocalizationManager.trf(
		"MM_MATCH_FOUND_FMT",
		{"opponent": str(data.get("opponent_name", ""))}
	)
	NetworkManager.enter_pvp_match(str(data["match_id"]))
	await get_tree().create_timer(0.6).timeout
	get_tree().change_scene_to_file("res://scenes/match/BattleScene.tscn")


func _on_poll_timeout() -> void:
	if _searching and not _transitioning:
		NetworkManager.poll_matchmaking_status()


func _on_cancel_pressed() -> void:
	AudioManager.play_cue("select")
	_searching = false
	_poll_timer.stop()
	NetworkManager.cancel_matchmaking_queue()


func _on_back_pressed() -> void:
	if _searching:
		NetworkManager.cancel_matchmaking_queue()
	_poll_timer.stop()
	get_tree().change_scene_to_file("res://scenes/main/MainMenu.tscn")


func _on_network_error(msg: String) -> void:
	_searching = false
	_poll_timer.stop()
	_find_btn.visible = true
	_find_btn.disabled = false
	_cancel_btn.visible = false
	_name_input.editable = true
	_status_lbl.text = msg
