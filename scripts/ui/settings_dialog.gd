class_name SettingsDialogUI
extends PanelContainer
## Mobile quality preset, audio, and native language selector dialog.

const LOCALE_CODES: PackedStringArray = ["fa-IR", "en-US"]

@onready var _title_lbl: Label = %Title
@onready var _quality_lbl: Label = %QualityLabel
@onready var _quality_opt: OptionButton = %QualityOption
@onready var _audio_check: CheckBox = %AudioCheck
@onready var _lang_lbl: Label = %LanguageLabel
@onready var _lang_opt: OptionButton = %LanguageOption
@onready var _lang_preview_lbl: Label = %LanguagePreviewLabel
@onready var _close_btn: Button = %CloseBtn


func _ready() -> void:
	visible = false
	GameTheme.style_panel(self, Color(0.06, 0.10, 0.20, 0.98), Color(0.36, 0.78, 1.0, 0.92), 2, 16, 18, 16)
	GameTheme.style_option_button(_quality_opt, 10)
	GameTheme.style_option_button(_lang_opt, 10)
	GameTheme.style_cta_button(_close_btn, "ROYAL", 10, 14, 8)
	_rebuild_texts()
	EventBus.locale_updated.connect(func(_loc: String) -> void: _rebuild_texts())

	_quality_opt.item_selected.connect(func(idx: int) -> void: AppConfig.set_quality_tier(idx))
	_audio_check.toggled.connect(func(on: bool) -> void: AppConfig.audio_enabled = on)
	_lang_opt.item_selected.connect(func(idx: int) -> void:
		if idx >= 0 and idx < LOCALE_CODES.size():
			LocalizationManager.apply_locale(LOCALE_CODES[idx])
			_lang_preview_lbl.text = LocalizationManager.translate("SETTINGS_LANG_APPLIED")
	)
	_close_btn.pressed.connect(func() -> void: visible = false)


func _rebuild_texts() -> void:
	LocalizationManager.apply_control_tree(self)
	_title_lbl.text = LocalizationManager.translate("SETTINGS_TITLE")
	_quality_lbl.text = LocalizationManager.translate("SETTINGS_QUALITY")
	_quality_opt.clear()
	_quality_opt.add_item(LocalizationManager.translate("QUALITY_LOW"))
	_quality_opt.add_item(LocalizationManager.translate("QUALITY_MEDIUM"))
	_quality_opt.add_item(LocalizationManager.translate("QUALITY_HIGH"))
	_quality_opt.selected = AppConfig.quality_tier

	_audio_check.button_pressed = AppConfig.audio_enabled
	_audio_check.text = LocalizationManager.translate("SETTINGS_AUDIO")

	_lang_lbl.text = LocalizationManager.translate("SETTINGS_LANGUAGE")
	_lang_opt.clear()
	_lang_opt.add_item(LocalizationManager.translate("LANG_FA_IR"))
	_lang_opt.add_item(LocalizationManager.translate("LANG_EN_US"))
	var current := LocalizationManager.get_locale()
	_lang_opt.selected = 0 if current == "fa-IR" else 1
	_lang_preview_lbl.text = LocalizationManager.translate("SETTINGS_LANG_PREVIEW")
	_close_btn.text = LocalizationManager.translate("BTN_CLOSE")
