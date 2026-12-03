extends SceneTree
## Headless localization, Persian default, RTL/LTR layout, Jalali date, font & screen check.

const LOC_SCRIPT = preload("res://scripts/autoload/localization_manager.gd")
const FORMATTER = preload("res://scripts/localization/locale_formatter.gd")


func _init() -> void:
	# Clean any prior saved preference to test genuine first-launch default (must be Persian fa-IR)
	var user_cfg := OS.get_user_data_dir().path_join("settings.cfg")
	if FileAccess.file_exists(user_cfg):
		DirAccess.remove_absolute(user_cfg)

	var loc_mgr := LOC_SCRIPT.new()
	loc_mgr._ready()

	assert(loc_mgr.get_locale() == "fa-IR", "First-launch default must be Persian fa-IR")
	assert(loc_mgr.is_rtl() == true, "Persian must enable RTL")
	assert(loc_mgr.get_layout_direction() == Control.LAYOUT_DIRECTION_RTL)

	# Key parity and non-empty check
	var val_report: Dictionary = loc_mgr.validate_translations()
	assert(bool(val_report.get("valid", false)), "Translation JSON parity must pass: %s" % str(val_report))

	# Missing translation fallback must return key safely without crashing
	assert(loc_mgr.translate("NONEXISTENT_KEY_123") == "NONEXISTENT_KEY_123")

	# Font glyph coverage for Persian letters + digits + ZWNJ
	var font: Font = loc_mgr.get_ui_font()
	assert(font != null)
	var persian_samples := "شسیبلاتنمکگپچجحخهعغفقثصضذدئوژزطظ۰۱۲۳۴۵۶۷۸۹"
	for i in persian_samples.length():
		var ch := persian_samples.unicode_at(i)
		assert(font.has_char(ch), "Font must cover Persian char U+%X" % ch)

	# Locale-aware numbers & Jalali dates
	assert(FORMATTER.format_int(1250, "fa-IR") == "۱٬۲۵۰")
	assert(FORMATTER.format_int(1250, "en-US") == "1,250")
	assert(FORMATTER.format_decimal(12.5, 1, "fa-IR") == "۱۲٫۵")
	assert(FORMATTER.format_percent(66.7, "fa-IR") == "۶۶٫۷٪")

	var nowruz := FORMATTER.gregorian_to_jalali(2026, 3, 21)
	assert(int(nowruz["year"]) == 1405 and int(nowruz["month"]) == 1 and int(nowruz["day"]) == 1)
	var dec_j := FORMATTER.gregorian_to_jalali(2026, 12, 3)
	assert(int(dec_j["year"]) == 1405 and int(dec_j["month"]) == 9 and int(dec_j["day"]) == 12)
	var formatted_j := FORMATTER.format_iso_datetime("2026-12-03T15:10:00Z", "fa-IR")
	assert("۱۴۰۵" in formatted_j and "آذر" in formatted_j and "۱۲" in formatted_j)

	# Switch to English -> verify LTR + persistence across restart
	loc_mgr.set_locale("en-US", false)
	assert(loc_mgr.get_locale() == "en-US")
	assert(loc_mgr.is_rtl() == false)
	assert(loc_mgr.get_layout_direction() == Control.LAYOUT_DIRECTION_LTR)

	var loc_reloaded := LOC_SCRIPT.new()
	loc_reloaded._ready()
	assert(loc_reloaded.get_locale() == "en-US", "Saved language preference must persist")

	# Unsupported locale fallback
	loc_reloaded.set_locale("fr-FR", false)
	assert(loc_reloaded.get_locale() == "fa-IR", "Unsupported locale must fall back to fa-IR")

	# Mixed Persian + English & long-string wrapping test on UI Controls
	var test_panel := PanelContainer.new()
	test_panel.custom_minimum_size = Vector2(360, 120)
	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.text = "گریدفرانت Gridfront Season ۱۴۰۵ — متن آزمایشی بسیار طولانی برای اطمینان از شکست صحیح خطوط بدون برش ناخواسته روی صفحه‌نمایش موبایل ۷۲۰×۱۲۸۰"
	test_panel.add_child(lbl)
	loc_reloaded.apply_control_tree(test_panel)
	assert(test_panel.layout_direction == Control.LAYOUT_DIRECTION_RTL)
	assert(lbl.text_direction == Control.TEXT_DIRECTION_AUTO)
	test_panel.free()

	# Restore clean default Persian config
	loc_reloaded.set_locale("fa-IR", false)
	loc_reloaded.free()
	loc_mgr.free()
	print("GODOT_LOCALIZATION_TESTS_OK (fa-IR default, RTL/LTR, Jalali, fonts, parity passed)")
	quit(0)
