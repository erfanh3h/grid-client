class_name MergeDialogUI
extends PanelContainer
## Localized modal dialog letting player preview Offensive vs Defensive Tier-2 merge and choose survivor hex.

signal merge_confirmed(unit_a_id: String, unit_b_id: String, specialization: String, target_coord: Vector2i)
signal cancelled()

@onready var _summary_lbl: Label = %SummaryLabel
@onready var _survivor_a_btn: Button = %SurvivorABtn
@onready var _survivor_b_btn: Button = %SurvivorBBtn
@onready var _offensive_btn: Button = %OffensiveBtn
@onready var _defensive_btn: Button = %DefensiveBtn
@onready var _cancel_btn: Button = %CancelBtn

var _unit_a: Dictionary = {}
var _unit_b: Dictionary = {}
var _target_coord: Vector2i = Vector2i.ZERO


func _ready() -> void:
	visible = false
	GameTheme.style_panel(self, Color(0.06, 0.10, 0.20, 0.98), Color(1.0, 0.82, 0.28, 0.95), 2, 16, 18, 16)
	GameTheme.style_cta_button(_survivor_a_btn, "SLATE", 9, 10, 6)
	GameTheme.style_cta_button(_survivor_b_btn, "SLATE", 9, 10, 6)
	GameTheme.style_cta_button(_offensive_btn, "GOLD", 10, 12, 8)
	GameTheme.style_cta_button(_defensive_btn, "ROYAL", 10, 12, 8)
	GameTheme.style_cta_button(_cancel_btn, "SLATE", 10, 12, 7)
	_apply_texts()
	EventBus.locale_updated.connect(func(_l: String) -> void: _apply_texts())
	_survivor_a_btn.pressed.connect(func() -> void: _select_survivor(_unit_a))
	_survivor_b_btn.pressed.connect(func() -> void: _select_survivor(_unit_b))
	_offensive_btn.pressed.connect(func() -> void: _confirm("OFFENSIVE"))
	_defensive_btn.pressed.connect(func() -> void: _confirm("DEFENSIVE"))
	_cancel_btn.pressed.connect(func() -> void:
		visible = false
		cancelled.emit()
	)


func _apply_texts() -> void:
	LocalizationManager.apply_control_tree(self)
	_offensive_btn.text = LocalizationManager.translate("MERGE_OFFENSIVE")
	_defensive_btn.text = LocalizationManager.translate("MERGE_DEFENSIVE")
	_cancel_btn.text = LocalizationManager.translate("BTN_CANCEL")


func open_for_pair(p_unit_a: Dictionary, p_unit_b: Dictionary) -> void:
	_unit_a = p_unit_a
	_unit_b = p_unit_b
	var pos_a := _pos_of(_unit_a)
	var pos_b := _pos_of(_unit_b)
	_target_coord = pos_a

	var utype := str(_unit_a.get("unit_type", "UNIT"))
	var uname := LocalizationManager.translate("UNIT_%s" % utype.to_upper())
	_summary_lbl.text = LocalizationManager.trf("MERGE_SUMMARY_FMT", {"unit": uname})
	_survivor_a_btn.text = LocalizationManager.trf("MERGE_KEEP_HEX_FMT", {"q": pos_a.x, "r": pos_a.y})
	_survivor_b_btn.text = LocalizationManager.trf("MERGE_KEEP_HEX_FMT", {"q": pos_b.x, "r": pos_b.y})
	_apply_texts()
	_refresh_survivor_buttons()
	visible = true


func _pos_of(u: Dictionary) -> Vector2i:
	var p: Dictionary = u.get("position", {})
	return Vector2i(int(p.get("q", 0)), int(p.get("r", 0)))


func _select_survivor(u: Dictionary) -> void:
	_target_coord = _pos_of(u)
	_refresh_survivor_buttons()


func _refresh_survivor_buttons() -> void:
	var pos_a := _pos_of(_unit_a)
	var a_sel := (_target_coord == pos_a)
	GameTheme.style_button(
		_survivor_a_btn,
		Color(0.12, 0.28, 0.24, 0.96) if a_sel else Color(0.10, 0.15, 0.24, 0.92),
		Color(0.28, 0.96, 0.62, 0.95) if a_sel else Color(0.32, 0.46, 0.68, 0.55),
		8,
		2 if a_sel else 1
	)
	GameTheme.style_button(
		_survivor_b_btn,
		Color(0.12, 0.28, 0.24, 0.96) if not a_sel else Color(0.10, 0.15, 0.24, 0.92),
		Color(0.28, 0.96, 0.62, 0.95) if not a_sel else Color(0.32, 0.46, 0.68, 0.55),
		8,
		2 if not a_sel else 1
	)


func _confirm(spec: String) -> void:
	visible = false
	merge_confirmed.emit(str(_unit_a["unit_id"]), str(_unit_b["unit_id"]), spec, _target_coord)
