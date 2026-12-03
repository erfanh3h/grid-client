class_name DraftCardUI
extends Button
## Reusable localized draft unit selection card for Preparation Phase UI.

signal card_chosen(slot_choice_index: int)

@onready var _title_lbl: Label = %CardTitle
@onready var _role_lbl: Label = %CardRole
@onready var _stats_lbl: Label = %CardStats

var choice_index: int = 0


func _ready() -> void:
	pressed.connect(func() -> void: card_chosen.emit(choice_index))


func set_offer(p_index: int, unit_def: Dictionary, is_selected: bool) -> void:
	choice_index = p_index
	var utype := str(unit_def.get("unit_type", "UNIT"))
	var uname := LocalizationManager.translate("UNIT_%s" % utype.to_upper())
	var raw_role := str(unit_def.get("role", "")).to_upper().replace("-", "_").replace(" ", "_")
	var role_key := "ROLE_%s" % raw_role
	var role_disp := LocalizationManager.translate(role_key)
	var hp := int(unit_def.get("max_hp", 0))
	var dmg := int(unit_def.get("damage", 0))
	var rng := int(unit_def.get("attack_range", 1))
	var atk_s := float(unit_def.get("attack_interval_ms", 1000)) / 1000.0
	var spd := float(unit_def.get("move_speed_fp", 10000)) / 10000.0

	_title_lbl.text = ("▶ %s" % uname) if is_selected else uname
	_role_lbl.text = role_disp
	_stats_lbl.text = LocalizationManager.trf("CARD_STATS_FMT", {
		"hp": hp,
		"dmg": dmg,
		"rng": rng,
		"atk": LocaleFormatter.format_decimal(atk_s, 2, LocalizationManager.get_locale()),
		"spd": LocaleFormatter.format_decimal(spd, 2, LocalizationManager.get_locale()),
	})
	modulate = Color(1.05, 1.15, 1.35, 1.0) if is_selected else Color.WHITE
