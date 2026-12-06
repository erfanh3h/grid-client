class_name DraftCardUI
extends Button
## Localized hero shop card with 3D unit portrait screenshot, structured stat chips, rank-up badge, and tap/drag deploy.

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
@onready var _portrait_frame: PanelContainer = %PortraitFrame
@onready var _portrait_bg: ColorRect = %PortraitBackdrop
@onready var _portrait_glow: ColorRect = %PortraitGlow
@onready var _portrait_tex: TextureRect = %PortraitTexture
@onready var _upgrade_badge: PanelContainer = %UpgradeBadge
@onready var _upgrade_lbl: Label = %UpgradeLabel
@onready var _hp_chip: PanelContainer = %HpChip
@onready var _hp_lbl: Label = %HpChipLabel
@onready var _dmg_chip: PanelContainer = %DmgChip
@onready var _dmg_lbl: Label = %DmgChipLabel
@onready var _spd_chip: PanelContainer = %SpdChip
@onready var _spd_lbl: Label = %SpdChipLabel
@onready var _stats_lbl: Label = %CardStats
@onready var _trait_lbl: Label = %CardTrait
@onready var _select_hint_lbl: Label = %SelectHintLabel

var choice_index: int = 0
var _last_unit_type: String = "GUARDIAN"
var _last_selected: bool = false
var _pointer_down: bool = false
var _dragging: bool = false
var _press_screen_pos: Vector2 = Vector2.ZERO
var _hovered: bool = false


func _ready() -> void:
	pressed.connect(func() -> void:
		if not _dragging:
			card_chosen.emit(choice_index)
	)
	mouse_entered.connect(func() -> void:
		_hovered = true
		_update_card_lift()
	)
	mouse_exited.connect(func() -> void:
		_hovered = false
		_update_card_lift()
	)
	resized.connect(func() -> void:
		pivot_offset = Vector2(size.x * 0.5, size.y)
	)
	_apply_card_style(Color(0.28, 0.68, 1.0), false, false)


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


func set_offer(
	p_index: int,
	unit_def: Dictionary,
	is_selected: bool,
	can_stack_upgrade: bool = false
) -> void:
	choice_index = p_index
	var utype := str(unit_def.get("unit_type", "GUARDIAN")).to_upper()
	_last_unit_type = utype
	_last_selected = is_selected
	var accent := GameTheme.role_color(utype)

	var uname := LocalizationManager.translate("UNIT_%s" % utype)
	var raw_role := str(unit_def.get("role", "")).to_upper().replace("-", "_").replace(" ", "_")
	var role_disp := LocalizationManager.translate("ROLE_%s" % raw_role)
	var trait_disp := LocalizationManager.translate("TRAIT_%s" % utype)
	var hp := int(unit_def.get("max_hp", 0))
	var dmg := int(unit_def.get("damage", 0))
	var rng := int(unit_def.get("attack_range", 1))
	var atk_ms := int(unit_def.get("attack_interval_ms", HeroCatalogUI.default_interval_ms(utype)))
	var atk_sec := float(atk_ms) / 1000.0

	_header_plate.color = Color(accent.r * 0.42, accent.g * 0.42, accent.b * 0.42, 0.46 if is_selected else 0.26)
	_accent_strip.color = Color(1.0, 0.86, 0.28, 1.0) if is_selected else (Color(0.28, 0.98, 0.62, 1.0) if can_stack_upgrade else accent)
	_unit_icon.configure(utype, accent)
	_title_lbl.text = uname
	_title_lbl.modulate = Color(1.0, 0.96, 0.72) if is_selected else Color(0.96, 0.98, 1.0)
	_role_lbl.text = role_disp
	_range_lbl.text = "◈%s" % LocalizationManager.format_number(rng)

	var portrait := HeroCatalogUI.portrait_texture(utype)
	_portrait_tex.texture = portrait
	_portrait_bg.color = Color(0.05 + accent.r * 0.14, 0.08 + accent.g * 0.14, 0.16 + accent.b * 0.18, 0.98)
	_portrait_glow.color = Color(accent.r, accent.g, accent.b, 0.30 if is_selected else 0.18)

	_upgrade_badge.visible = can_stack_upgrade
	_upgrade_lbl.text = LocalizationManager.translate("CARD_UPGRADE_BADGE")

	_hp_lbl.text = LocalizationManager.trf("CARD_STAT_HP", {"hp": hp})
	_dmg_lbl.text = LocalizationManager.trf("CARD_STAT_DMG", {"dmg": dmg})
	_spd_lbl.text = LocalizationManager.trf("CARD_STAT_SPD", {"sec": snappedf(atk_sec, 0.05)})
	_stats_lbl.text = LocalizationManager.trf("CARD_STATS_COMPACT_FMT", {
		"hp": hp,
		"dmg": dmg,
		"rng": rng,
	})
	_trait_lbl.text = trait_disp
	_select_hint_lbl.text = LocalizationManager.translate(
		"CARD_DROP_STACK_HINT" if can_stack_upgrade else "CARD_TAP_HEX_HINT"
	)
	_select_hint_lbl.visible = is_selected

	_apply_card_style(accent, is_selected, can_stack_upgrade)
	_update_card_lift()


func _update_card_lift() -> void:
	pivot_offset = Vector2(size.x * 0.5, size.y)
	var target_s := Vector2.ONE
	if _last_selected:
		target_s = Vector2(1.04, 1.04)
	elif _hovered and not disabled:
		target_s = Vector2(1.02, 1.02)
	scale = target_s


func _apply_card_style(accent: Color, is_selected: bool, can_stack: bool) -> void:
	var bg := Color(0.11, 0.21, 0.38, 0.99) if is_selected else Color(0.08, 0.13, 0.23, 0.97)
	var border := (
		Color(1.0, 0.86, 0.28, 1.0)
		if is_selected
		else (Color(0.28, 0.98, 0.62, 0.95) if can_stack else Color(accent.r, accent.g, accent.b, 0.72))
	)
	GameTheme.style_button(self, bg, border, 12, 3 if is_selected else 2, 3, 3)

	if _range_pill != null:
		GameTheme.style_panel(
			_range_pill,
			Color(0.07, 0.12, 0.22, 0.96),
			Color(1.0, 0.84, 0.30, 0.95) if is_selected else Color(accent.r, accent.g, accent.b, 0.80),
			1, 6, 5, 1
		)
	if _portrait_frame != null:
		GameTheme.style_panel(
			_portrait_frame,
			Color(0.05, 0.09, 0.16, 0.98),
			Color(1.0, 0.86, 0.32, 0.90) if is_selected else Color(accent.r, accent.g, accent.b, 0.45),
			1, 8, 2, 2
		)
	if _upgrade_badge != null:
		GameTheme.style_panel(
			_upgrade_badge,
			Color(0.08, 0.36, 0.20, 0.96),
			Color(0.32, 0.98, 0.62, 1.0),
			1, 6, 5, 2
		)
	for chip in [_hp_chip, _dmg_chip, _spd_chip]:
		if chip != null:
			GameTheme.style_panel(chip, Color(0.05, 0.09, 0.16, 0.92), Color(0.26, 0.38, 0.56, 0.50), 1, 5, 1, 1)
