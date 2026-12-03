extends Node
## Centralized multilingual localization, Persian default, RTL/LTR layout, and font configuration.

const DEFAULT_LOCALE: String = "fa-IR"
const SUPPORTED_LOCALES: PackedStringArray = ["fa-IR", "en-US"]
const SETTINGS_PATH: String = "user://settings.cfg"

const LOCALE_FILES: Dictionary = {
	"fa-IR": "res://assets/localization/fa_IR.json",
	"en-US": "res://assets/localization/en_US.json",
}

var _current_locale: String = DEFAULT_LOCALE
var _dicts: Dictionary = {}
var _ui_theme: Theme = null
var _ui_font: SystemFont = null


func _ready() -> void:
	_build_theme_and_font()
	_load_all_translations()
	var saved_locale := _load_saved_locale()
	set_locale(saved_locale, false)


func _build_theme_and_font() -> void:
	_ui_font = SystemFont.new()
	_ui_font.font_names = PackedStringArray([
		"Vazirmatn",
		"Noto Naskh Arabic",
		"Noto Sans Arabic",
		"Tahoma",
		"Segoe UI",
		"Arial",
		"DejaVu Sans",
	])
	_ui_font.allow_system_fallback = true
	_ui_font.multichannel_signed_distance_field = false

	_ui_theme = Theme.new()
	_ui_theme.default_font = _ui_font
	_ui_theme.default_font_size = 15


func get_ui_theme() -> Theme:
	return _ui_theme


func get_ui_font() -> Font:
	return _ui_font


func _load_all_translations() -> void:
	_dicts.clear()
	for canonical in SUPPORTED_LOCALES:
		var path := str(LOCALE_FILES[canonical])
		var parsed := _read_json_dict(path)
		_dicts[canonical] = parsed
		_register_godot_translation(canonical, parsed)
		var short_code := canonical.split("-")[0]
		_register_godot_translation(short_code, parsed)
		_register_godot_translation(canonical.replace("-", "_"), parsed)


func _read_json_dict(res_path: String) -> Dictionary:
	if not FileAccess.file_exists(res_path):
		push_warning("Localization file missing: %s" % res_path)
		return {}
	var txt := FileAccess.get_file_as_string(res_path)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed
	push_warning("Invalid localization JSON: %s" % res_path)
	return {}


func _register_godot_translation(godot_locale: String, table: Dictionary) -> void:
	var tr_obj := Translation.new()
	tr_obj.locale = godot_locale
	for k in table.keys():
		tr_obj.add_message(str(k), str(table[k]))
	TranslationServer.add_translation(tr_obj)


func normalize_locale(code: String) -> String:
	var clean := code.strip_edges()
	if clean == "fa" or clean == "fa_IR" or clean == "fa-IR":
		return "fa-IR"
	if clean == "en" or clean == "en_US" or clean == "en-US":
		return "en-US"
	return DEFAULT_LOCALE


func is_supported_locale(code: String) -> bool:
	var clean := code.strip_edges()
	return clean in ["fa-IR", "fa_IR", "fa", "en-US", "en_US", "en"]


func _load_saved_locale() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return DEFAULT_LOCALE
	var saved := str(cfg.get_value("localization", "locale", DEFAULT_LOCALE))
	return normalize_locale(saved)


func _save_locale(locale_code: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("localization", "locale", locale_code)
	cfg.save(SETTINGS_PATH)


func get_locale() -> String:
	return _current_locale


func is_rtl() -> bool:
	return _current_locale.begins_with("fa")


func get_layout_direction() -> Control.LayoutDirection:
	return Control.LAYOUT_DIRECTION_RTL if is_rtl() else Control.LAYOUT_DIRECTION_LTR


func set_locale(locale_code: String, sync_server: bool = true) -> void:
	var canonical := normalize_locale(locale_code)
	if not is_supported_locale(locale_code) and not locale_code.is_empty():
		push_warning("Unsupported locale '%s'; falling back to %s" % [locale_code, DEFAULT_LOCALE])
	_current_locale = canonical
	var godot_loc := canonical.replace("-", "_")
	TranslationServer.set_locale(godot_loc)
	_save_locale(canonical)

	if is_inside_tree():
		var net := get_node_or_null("/root/NetworkManager")
		if sync_server and net != null and net.has_method("update_language_preference"):
			net.update_language_preference(canonical)

		var bus := get_node_or_null("/root/EventBus")
		if bus != null:
			bus.locale_updated.emit(canonical)


func apply_locale(locale_code: String) -> void:
	set_locale(locale_code, true)


func apply_control_tree(root: Control) -> void:
	## Apply theme font, RTL/LTR layout direction, and BiDi text direction cleanly.
	if root == null:
		return
	if _ui_theme != null:
		root.theme = _ui_theme
	root.layout_direction = get_layout_direction()
	_apply_bidi_recursive(root)


func _apply_bidi_recursive(node: Node) -> void:
	if node is Control:
		var ctrl := node as Control
		if ctrl is Label:
			(ctrl as Label).text_direction = Control.TEXT_DIRECTION_AUTO
		elif ctrl is LineEdit:
			(ctrl as LineEdit).text_direction = Control.TEXT_DIRECTION_AUTO
		elif ctrl is Button:
			(ctrl as Button).text_direction = Control.TEXT_DIRECTION_AUTO
	for child in node.get_children():
		_apply_bidi_recursive(child)


func translate(key: String) -> String:
	var cur_dict: Dictionary = _dicts.get(_current_locale, {})
	if cur_dict.has(key):
		return str(cur_dict[key])
	var default_dict: Dictionary = _dicts.get(DEFAULT_LOCALE, {})
	if default_dict.has(key):
		if OS.is_debug_build():
			push_warning("Missing translation for '%s' in locale '%s'" % [key, _current_locale])
		return str(default_dict[key])
	var en_dict: Dictionary = _dicts.get("en-US", {})
	if en_dict.has(key):
		return str(en_dict[key])
	if OS.is_debug_build():
		push_warning("Unknown localization key '%s'" % key)
	return key


func trf(key: String, params: Dictionary = {}) -> String:
	var out := translate(key)
	for p_key in params.keys():
		var val: Variant = params[p_key]
		var rendered: String
		if val is int:
			rendered = LocaleFormatter.format_int(val, _current_locale)
		elif val is float:
			rendered = LocaleFormatter.format_decimal(val, 2, _current_locale)
		else:
			rendered = str(val)
			if is_rtl() and str(p_key) in ["a", "b", "round", "used", "rerolls", "sa", "sb", "wa", "wb", "hp", "dmg", "rng", "tier", "q", "r", "sec", "seconds", "queue"]:
				rendered = LocaleFormatter.to_persian_digits(rendered)
		out = out.replace("{%s}" % str(p_key), rendered)
	return out


func tr_plural(one_key: String, other_key: String, count: int) -> String:
	var k := one_key if count == 1 else other_key
	return trf(k, {"count": count})


func translate_error(code: String, fallback: String = "") -> String:
	var key := "ERR_%s" % code.to_upper()
	var cur_dict: Dictionary = _dicts.get(_current_locale, {})
	if cur_dict.has(key):
		return str(cur_dict[key])
	if not fallback.is_empty():
		return fallback
	return translate("ERR_UNKNOWN")


func format_number(value: int) -> String:
	return LocaleFormatter.format_int(value, _current_locale)


func format_percent(value: float) -> String:
	return LocaleFormatter.format_percent(value, _current_locale)


func format_duration(seconds: float) -> String:
	return LocaleFormatter.format_duration(seconds, _current_locale)


func format_date(iso_utc: String) -> String:
	return LocaleFormatter.format_iso_datetime(iso_utc, _current_locale)


func validate_translations() -> Dictionary:
	## Verifies parity across supported locale dictionaries and catches missing keys.
	var fa_dict: Dictionary = _dicts.get("fa-IR", {})
	var en_dict: Dictionary = _dicts.get("en-US", {})
	var missing_in_en: Array[String] = []
	var missing_in_fa: Array[String] = []
	for k in fa_dict.keys():
		if not en_dict.has(k):
			missing_in_en.append(str(k))
	for k in en_dict.keys():
		if not fa_dict.has(k):
			missing_in_fa.append(str(k))
	return {
		"fa_count": fa_dict.size(),
		"en_count": en_dict.size(),
		"missing_in_en": missing_in_en,
		"missing_in_fa": missing_in_fa,
		"valid": missing_in_en.is_empty() and missing_in_fa.is_empty() and fa_dict.size() > 0,
	}
