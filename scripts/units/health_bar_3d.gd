class_name HealthBar3D
extends Node3D
## Lightweight billboarded 3D health bar and tier indicator for mobile efficiency.

@onready var _fill_pivot: Node3D = $BarPivot/FillPivot
@onready var _fill_mesh: MeshInstance3D = $BarPivot/FillPivot/FillMesh
@onready var _tier_label: Label3D = $TierLabel

var _max_hp: int = 100
var _current_hp: int = 100
var _target_ratio: float = 1.0
var _display_ratio: float = 1.0
var _fill_mat: StandardMaterial3D


func _ready() -> void:
	_fill_mat = StandardMaterial3D.new()
	_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fill_mat.albedo_color = Color(0.24, 0.88, 0.48, 1.0)
	_fill_mesh.material_override = _fill_mat


func configure(
	p_max_hp: int,
	p_current_hp: int,
	p_side: String,
	p_tier: int,
	p_spec: String
) -> void:
	_max_hp = maxi(1, p_max_hp)
	set_hp(p_current_hp, true)
	if _fill_mat != null:
		_fill_mat.albedo_color = (
			Color(0.24, 0.78, 0.96, 1.0) if p_side == "A" else Color(0.95, 0.36, 0.38, 1.0)
		)
	if p_tier >= 2:
		var suffix := "OFF" if p_spec == "OFFENSIVE" else ("DEF" if p_spec == "DEFENSIVE" else "T2")
		_tier_label.text = "T2 %s" % suffix
		_tier_label.modulate = Color(1.0, 0.84, 0.28, 1.0)
	else:
		_tier_label.text = "T1"
		_tier_label.modulate = Color(0.90, 0.94, 1.0, 1.0)


func set_hp(p_current_hp: int, immediate: bool = false) -> void:
	_current_hp = clampi(p_current_hp, 0, _max_hp)
	_target_ratio = float(_current_hp) / float(_max_hp)
	if immediate:
		_display_ratio = _target_ratio
		_apply_scale()


func _apply_scale() -> void:
	_fill_pivot.scale.x = maxf(0.001, _display_ratio)
	_fill_pivot.visible = _display_ratio > 0.002


func _process(delta: float) -> void:
	if absf(_display_ratio - _target_ratio) > 0.002:
		_display_ratio = lerpf(_display_ratio, _target_ratio, clampf(delta * 12.0, 0.0, 1.0))
		_apply_scale()
