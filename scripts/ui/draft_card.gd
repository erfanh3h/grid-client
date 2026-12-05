class_name DraftCardUI
extends Button
## Reusable localized draft unit selection card supporting both tap-to-select and drag-to-deploy.

signal card_chosen(slot_choice_index: int)
signal card_drag_started(slot_choice_index: int, screen_pos: Vector2)
signal card_drag_moved(slot_choice_index: int, screen_pos: Vector2)
signal card_drag_ended(slot_choice_index: int, screen_pos: Vector2)

const DRAG_THRESHOLD_PX := 12.0

@onready var _header_plate: ColorRect = %HeaderPlate
@onready var _accent_strip: ColorRect = %AccentStrip
@onready var _unit_icon: UnitEmblemIcon = %UnitIcon
@onready var _title_lbl: Label = %CardTitle
@onready var _role_lbl: Label = %CardRole
@onready var _range_pill: PanelContainer = %RangePill
@onready var _range_lbl: Label = %RangeLabel
@onready var _stats_lbl: Label = %CardStats
@onready var _trait_lbl: Label = %CardTrait
@onready var _select_hint_lbl: Label = %SelectHintLabel

var choice_index: int = 0
var _last_unit_type: String = "GUARDIAN"
var _last_selected: bool = false
var _pointer_down: bool = false
var _dragging: bool = false
var _press_screen_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	pressed.connect(func() -> void:
		if not _dragging:
			card_chosen.emit(choice_index)
	)
	_apply_card_style(Color(0.28, 0.68, 1.0), false)


func _gui_input(event: InputEvent) -> void:
	if disabled:
		_pointer_down = false
		_dragging = false
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		var screen_pos: Vector2 = get_global_transform_with_canvas() * mb.position
		if mb.pressed:
			_pointer_down = true
			_dragging = false
			_press_screen_pos = screen_pos
		else:
			if _dragging:
				_dragging = false
				_pointer_down = false
				card_drag_ended.emit(choice_index, screen_pos)
				accept_event()
			else:
				_pointer_down = false
	elif event is InputEventMouseMotion and _pointer_down:
		var mm := event as InputEventMouseMotion
		var screen_pos: Vector2 = get_global_transform_with_canvas() * mm.position
		if not _dragging and screen_pos.distance_to(_press_screen_pos) > DRAG_THRESHOLD_PX:
			_dragging = true
			card_drag_started.emit(choice_index, screen_pos)
		elif _dragging:
			card_drag_moved.emit(choice_index, screen_pos)
	elif event is InputEventScreenTouch and event.index == 0:
		var st := event as InputEventScreenTouch
		var screen_pos: Vector2 = get_global_transform_with_canvas() * st.position
		if st.pressed:
			_pointer_down = true
			_dragging = false
			_press_screen_pos = screen_pos
		else:
			if _dragging:
				_dragging = false
				_pointer_down = false
				card_drag_ended.emit(choice_index, screen_pos)
				accept_event()
			else:
				_pointer_down = false
	elif event is InputEventScreenDrag and event.index == 0 and _pointer_down:
		var sd := event as InputEventScreenDrag
		var screen_pos: Vector2 = get_global_transform_with_canvas() * sd.position
		if not _dragging and screen_pos.distance_to(_press_screen_pos) > DRAG_THRESHOLD_PX:
			_dragging = true
			card_drag_started.emit(choice_index, screen_pos)
		elif _dragging:
			card_drag_moved.emit(choice_index, screen_pos)


func set_offer(p_index: int, unit_def: Dictionary, is_selected: bool) -> void:
	choice_index = p_index
	var utype := str(unit_def.get("unit_type", "UNIT")).to_upper()
	_last_unit_type = utype
	_last_selected = is_selected
	var accent := GameTheme.role_color(utype)

	var uname := LocalizationManager.translate("UNIT_%s" % utype)
	var raw_role := str(unit_def.get("role", "")).to_upper().replace("-", "_").replace(" ", "_")
	var role_disp := LocalizationManager.translate("ROLE_%s" % raw_role)
	var trait_key := "TRAIT_%s" % utype
	var trait_disp := LocalizationManager.translate(trait_key)
	var hp := int(unit_def.get("max_hp", 0))
	var dmg := int(unit_def.get("damage", 0))
	var rng := int(unit_def.get("attack_range", 1))

	_header_plate.color = Color(accent.r * 0.45, accent.g * 0.45, accent.b * 0.45, 0.42 if is_selected else 0.24)
	_accent_strip.color = Color(1.0, 0.86, 0.28, 1.0) if is_selected else accent
	_unit_icon.configure(utype, accent)
	_title_lbl.text = uname
	_title_lbl.modulate = Color(1.0, 0.95, 0.72) if is_selected else Color(0.96, 0.98, 1.0)
	_role_lbl.text = role_disp
	_range_lbl.text = "◈%s" % LocalizationManager.format_number(rng)
	_stats_lbl.text = LocalizationManager.trf("CARD_STATS_COMPACT_FMT", {
		"hp": hp,
		"dmg": dmg,
		"rng": rng,
	})
	_trait_lbl.text = trait_disp
	_select_hint_lbl.text = LocalizationManager.translate("CARD_TAP_HEX_HINT")
	_select_hint_lbl.visible = is_selected

	_apply_card_style(accent, is_selected)


func _apply_card_style(accent: Color, is_selected: bool) -> void:
	var bg := Color(0.11, 0.21, 0.38, 0.99) if is_selected else Color(0.08, 0.13, 0.23, 0.96)
	var border := Color(1.0, 0.86, 0.30, 1.0) if is_selected else Color(accent.r, accent.g, accent.b, 0.68)
	GameTheme.style_button(self, bg, border, 11, 2, 4, 4)
	if _range_pill != null:
		GameTheme.style_panel(
			_range_pill,
			Color(0.08, 0.13, 0.24, 0.96),
			Color(1.0, 0.84, 0.30, 0.95) if is_selected else Color(accent.r, accent.g, accent.b, 0.78),
			1,
			6,
			5,
			2
		)
