class_name HealthBar3D
extends Node3D
## Billboarded 3D health, shield, energy bar and star rank indicator for Hero Tactics combat clarity.

@onready var _bar_pivot: Node3D = $BarPivot
@onready var _fill_pivot: Node3D = $BarPivot/FillPivot
@onready var _fill_mesh: MeshInstance3D = $BarPivot/FillPivot/FillMesh
@onready var _shield_pivot: Node3D = $BarPivot/ShieldPivot
@onready var _shield_mesh: MeshInstance3D = $BarPivot/ShieldPivot/ShieldMesh
@onready var _energy_bg: MeshInstance3D = $BarPivot/EnergyBgMesh
@onready var _energy_pivot: Node3D = $BarPivot/EnergyPivot
@onready var _energy_mesh: MeshInstance3D = $BarPivot/EnergyPivot/EnergyMesh
@onready var _tier_label: Label3D = $TierLabel

var _max_hp: int = 100
var _current_hp: int = 100
var _target_ratio: float = 1.0
var _display_ratio: float = 1.0
var _max_energy: int = 0
var _current_energy: int = 0
var _shield_hp: int = 0
var _fill_mat: StandardMaterial3D
var _energy_mat: StandardMaterial3D
var _shield_mat: StandardMaterial3D
var _base_color: Color = Color(0.20, 0.80, 1.0, 1.0)
var _flash_timer: float = 0.0


func _ready() -> void:
	_fill_mat = StandardMaterial3D.new()
	_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fill_mat.albedo_color = _base_color
	_fill_mesh.material_override = _fill_mat

	_energy_mat = StandardMaterial3D.new()
	_energy_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_energy_mat.albedo_color = Color(0.28, 0.84, 1.0, 1.0)
	_energy_mesh.material_override = _energy_mat

	_shield_mat = StandardMaterial3D.new()
	_shield_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shield_mat.albedo_color = Color(0.92, 0.97, 1.0, 0.95)
	_shield_mesh.material_override = _shield_mat
	_shield_pivot.visible = false


func configure(
	p_max_hp: int,
	p_current_hp: int,
	_p_side: String,
	p_tier: int,
	p_spec: String,
	p_is_friendly: bool = true,
	p_energy: int = 0,
	p_max_energy: int = 0,
	p_shield_hp: int = 0
) -> void:
	_max_hp = maxi(1, p_max_hp)
	set_hp(p_current_hp, true)
	set_energy(p_energy, p_max_energy)
	set_shield(p_shield_hp)

	_base_color = (
		Color(0.20, 0.82, 1.0, 1.0) if p_is_friendly else Color(0.98, 0.32, 0.36, 1.0)
	)
	if _fill_mat != null:
		_fill_mat.albedo_color = _base_color
	if p_tier >= 3:
		_tier_label.text = "★★★"
		_tier_label.modulate = Color(1.0, 0.90, 0.24, 1.0)
		_tier_label.font_size = 34
	elif p_tier == 2:
		var suffix := " OFF" if p_spec == "OFFENSIVE" else (" DEF" if p_spec == "DEFENSIVE" else "")
		_tier_label.text = "★★%s" % suffix
		_tier_label.modulate = Color(0.45, 0.95, 1.0, 1.0) if suffix.is_empty() else Color(1.0, 0.84, 0.30, 1.0)
		_tier_label.font_size = 30
	else:
		_tier_label.text = "★"
		_tier_label.modulate = Color(0.92, 0.96, 1.0, 1.0) if p_is_friendly else Color(1.0, 0.80, 0.80, 1.0)
		_tier_label.font_size = 24


func set_hp(p_current_hp: int, immediate: bool = false) -> void:
	var prev := _current_hp
	_current_hp = clampi(p_current_hp, 0, _max_hp)
	_target_ratio = float(_current_hp) / float(_max_hp)
	if not immediate and _current_hp < prev:
		_flash_timer = 0.14
	if immediate:
		_display_ratio = _target_ratio
		_apply_scale()


func set_energy(p_energy: int, p_max_energy: int = -1) -> void:
	if p_max_energy >= 0:
		_max_energy = p_max_energy
	_current_energy = clampi(p_energy, 0, maxi(0, _max_energy))
	var show_bar := _max_energy > 0
	if _energy_bg != null:
		_energy_bg.visible = show_bar
	if _energy_pivot != null:
		_energy_pivot.visible = show_bar and _current_energy > 0
		if show_bar:
			var ratio := clampf(float(_current_energy) / float(_max_energy), 0.0, 1.0)
			_energy_pivot.scale.x = maxf(0.001, ratio)
			if _energy_mat != null:
				_energy_mat.albedo_color = (
					Color(1.0, 0.88, 0.20, 1.0)
					if ratio >= 0.99
					else Color(0.30, 0.84, 1.0, 1.0)
				)


func set_shield(p_shield_hp: int) -> void:
	_shield_hp = maxi(0, p_shield_hp)
	if _shield_pivot != null:
		_shield_pivot.visible = _shield_hp > 0
		if _shield_hp > 0:
			var ratio := clampf(float(_shield_hp) / float(_max_hp), 0.05, 1.0)
			_shield_pivot.scale.x = ratio


func _apply_scale() -> void:
	_fill_pivot.scale.x = maxf(0.001, _display_ratio)
	_fill_pivot.visible = _display_ratio > 0.002


func _process(delta: float) -> void:
	var vp := get_viewport()
	if vp != null:
		var cam := vp.get_camera_3d()
		if cam != null and _bar_pivot != null:
			_bar_pivot.global_basis = cam.global_basis

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _fill_mat != null:
			_fill_mat.albedo_color = Color.WHITE.lerp(_base_color, 1.0 - (_flash_timer / 0.14))

	if absf(_display_ratio - _target_ratio) > 0.002:
		_display_ratio = lerpf(_display_ratio, _target_ratio, clampf(delta * 12.0, 0.0, 1.0))
		_apply_scale()
