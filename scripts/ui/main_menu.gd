extends Control
## Main entry menu for Gridfront with localized UI, backend health probe, progression, and settings.

const DIFF_IDS: PackedStringArray = ["EASY", "NORMAL", "HARD", "EXPERT"]
const DIFF_KEYS: PackedStringArray = ["DIFF_EASY", "DIFF_NORMAL", "DIFF_HARD", "DIFF_EXPERT"]

@onready var _title_lbl: Label = %Title
@onready var _subtitle_lbl: Label = %Subtitle
@onready var _play_btn: Button = %PlayMatchBtn
@onready var _pvp_btn: Button = %OnlinePvpBtn
@onready var _prog_btn: Button = %ProgressionBtn
@onready var _diff_option: OptionButton = %DifficultyOption
@onready var _settings_btn: Button = %SettingsBtn
@onready var _quit_btn: Button = %QuitBtn
@onready var _server_lbl: Label = %ServerStatusLabel
@onready var _lang_badge: Label = %LanguageBadge
@onready var _version_lbl: Label = %VersionLabel
@onready var _settings_dialog: SettingsDialogUI = %SettingsDialog
@onready var _health_http: HTTPRequest = %HealthHttp

var _last_health_state: String = "CHECKING"
var _last_health_code: int = 0


func _ready() -> void:
	_apply_menu_styles()
	_apply_translations()
	EventBus.locale_updated.connect(func(_l: String) -> void: _apply_translations())

	_quit_btn.visible = not AppConfig.is_mobile_platform()
	_diff_option.item_selected.connect(func(idx: int) -> void:
		if idx >= 0 and idx < DIFF_IDS.size():
			AppConfig.selected_bot_difficulty = DIFF_IDS[idx]
	)

	_play_btn.pressed.connect(_on_play_pressed)
	_pvp_btn.pressed.connect(func() -> void:
		AudioManager.play_cue("select")
		get_tree().change_scene_to_file("res://scenes/lobby/MatchmakingScreen.tscn")
	)
	_prog_btn.pressed.connect(func() -> void:
		AudioManager.play_cue("select")
		get_tree().change_scene_to_file("res://scenes/lobby/ProgressionScreen.tscn")
	)
	_settings_btn.pressed.connect(func() -> void:
		AudioManager.play_cue("select")
		_settings_dialog.visible = true
	)
	_quit_btn.pressed.connect(func() -> void: get_tree().quit())
	_health_http.request_completed.connect(_on_health_completed)
	_probe_backend()


func _apply_menu_styles() -> void:
	var card := get_node_or_null("SafeMargin/Center/Card") as PanelContainer
	if card != null:
		GameTheme.style_panel(card, Color(0.06, 0.10, 0.20, 0.97), Color(0.36, 0.64, 0.98, 0.92), 2, 18, 22, 20)
	_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56, 1.0))
	_title_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.08, 0.16, 1.0))
	_title_lbl.add_theme_constant_override("outline_size", 7)
	GameTheme.style_option_button(_diff_option, 10)
	GameTheme.style_cta_button(_play_btn, "EMERALD", 12, 16, 10)
	GameTheme.style_cta_button(_pvp_btn, "GOLD", 12, 16, 10)
	GameTheme.style_cta_button(_prog_btn, "ROYAL", 12, 16, 9)
	GameTheme.style_cta_button(_settings_btn, "SLATE", 10, 14, 8)
	GameTheme.style_cta_button(_quit_btn, "DANGER", 10, 14, 8)


func _apply_translations() -> void:
	LocalizationManager.apply_control_tree(self)
	_title_lbl.text = LocalizationManager.translate("APP_TITLE")
	_subtitle_lbl.text = LocalizationManager.translate("APP_SUBTITLE")
	_play_btn.text = LocalizationManager.translate("MENU_PLAY_PRACTICE")
	_pvp_btn.text = LocalizationManager.translate("MENU_PLAY_PVP")
	_prog_btn.text = LocalizationManager.translate("MENU_PROGRESSION")
	_settings_btn.text = LocalizationManager.translate("MENU_SETTINGS")
	_quit_btn.text = LocalizationManager.translate("MENU_QUIT")
	_lang_badge.text = LocalizationManager.translate("LANGUAGE_BADGE")
	_version_lbl.text = LocalizationManager.trf(
		"LBL_VERSION_FMT",
		{"version": AppConfig.APP_VERSION, "protocol": AppConfig.PROTOCOL_VERSION}
	)

	var sel_idx := DIFF_IDS.find(AppConfig.selected_bot_difficulty)
	if sel_idx < 0:
		sel_idx = 1
	_diff_option.clear()
	for key in DIFF_KEYS:
		_diff_option.add_item(LocalizationManager.translate(key))
	_diff_option.selected = sel_idx
	_refresh_health_label()


func _refresh_health_label() -> void:
	match _last_health_state:
		"ONLINE":
			_server_lbl.text = LocalizationManager.trf("SERVER_ONLINE", {"url": AppConfig.api_base_url})
			_server_lbl.modulate = Color(0.45, 0.92, 0.62)
		"OFFLINE":
			_server_lbl.text = LocalizationManager.trf("SERVER_OFFLINE", {"url": AppConfig.api_base_url})
			_server_lbl.modulate = Color(0.95, 0.62, 0.35)
		"HTTP_ERR":
			_server_lbl.text = LocalizationManager.trf("SERVER_UNREACHABLE", {"code": _last_health_code})
			_server_lbl.modulate = Color(0.95, 0.62, 0.35)
		_:
			_server_lbl.text = LocalizationManager.trf("SERVER_CHECKING", {"url": AppConfig.api_base_url})
			_server_lbl.modulate = Color(0.75, 0.85, 1.0)


func _probe_backend() -> void:
	var url := "%s/health" % AppConfig.api_base_url
	_last_health_state = "CHECKING"
	_refresh_health_label()
	var err := _health_http.request(url)
	if err != OK:
		_last_health_state = "OFFLINE"
		_refresh_health_label()


func _on_health_completed(
	_result: int,
	response_code: int,
	_headers: PackedStringArray,
	_body: PackedByteArray
) -> void:
	if response_code == 200:
		_last_health_state = "ONLINE"
	else:
		_last_health_state = "HTTP_ERR"
		_last_health_code = response_code
	_refresh_health_label()


func _on_play_pressed() -> void:
	AudioManager.play_cue("select")
	get_tree().change_scene_to_file("res://scenes/match/BattleScene.tscn")
