class_name UnitAnimator
extends Node
## Reusable procedural + articulated 3D animation controller for HeroModelFactory rigs.
## Drives idle hover/breathing, rotating crystals/halos, archetype-specific weapon/recoil attacks,
## hit reactions, skill leaps, merge pops, and death collapse.

@export var visual_root_path: NodePath = NodePath("../VisualRoot")

var _unit_node: Node3D
var _visual_root: Node3D
var _base_visual_y: float = 0.0
var _base_scale: float = 1.0
var _idle_phase: float = 0.0
var _unit_type: String = "GUARDIAN"

var _body_pivot: Node3D
var _head_pivot: Node3D
var _left_arm_pivot: Node3D
var _right_arm_pivot: Node3D
var _back_pivot: Node3D
var _weapon_pivot: Node3D
var _spin_pivot: Node3D
var _crest_pivot: Node3D

var _base_left_rot: Vector3 = Vector3.ZERO
var _base_right_rot: Vector3 = Vector3.ZERO
var _base_body_rot: Vector3 = Vector3.ZERO
var _base_weapon_pos: Vector3 = Vector3.ZERO

var _move_from: Vector3 = Vector3.ZERO
var _move_to: Vector3 = Vector3.ZERO
var _move_progress: float = 1.0
var _move_duration: float = 0.25
var _attack_timer: float = 0.0
var _attack_lunge_dist: float = 0.36
var _attack_dir: Vector3 = Vector3.FORWARD
var _hit_timer: float = 0.0
var _merge_timer: float = 0.0
var _skill_timer: float = 0.0
var _is_dying: bool = false
var _death_timer: float = 0.0
var _target_yaw: float = 0.0


func _ready() -> void:
	_unit_node = get_parent() as Node3D
	_visual_root = get_node_or_null(visual_root_path) as Node3D
	if _visual_root != null:
		_base_visual_y = _visual_root.position.y
	_idle_phase = randf() * TAU


func bind_rig(refs: Dictionary, p_unit_type: String) -> void:
	_unit_type = p_unit_type.to_upper()
	_body_pivot = refs.get("body_pivot") as Node3D
	_head_pivot = refs.get("head_pivot") as Node3D
	_left_arm_pivot = refs.get("left_arm_pivot") as Node3D
	_right_arm_pivot = refs.get("right_arm_pivot") as Node3D
	_back_pivot = refs.get("back_pivot") as Node3D
	_weapon_pivot = refs.get("weapon_pivot") as Node3D
	_spin_pivot = refs.get("spin_pivot") as Node3D
	_crest_pivot = refs.get("crest_pivot") as Node3D

	_base_left_rot = _left_arm_pivot.rotation_degrees if _left_arm_pivot != null else Vector3.ZERO
	_base_right_rot = _right_arm_pivot.rotation_degrees if _right_arm_pivot != null else Vector3.ZERO
	_base_body_rot = _body_pivot.rotation_degrees if _body_pivot != null else Vector3.ZERO
	_base_weapon_pos = _weapon_pivot.position if _weapon_pivot != null else Vector3.ZERO


func set_base_scale(s: float) -> void:
	_base_scale = s
	if _visual_root != null and not _is_dying:
		_visual_root.scale = Vector3.ONE * _base_scale


func set_default_yaw(yaw_rad: float) -> void:
	_target_yaw = yaw_rad
	if _visual_root != null:
		_visual_root.rotation.y = yaw_rad


func set_immediate_position(pos: Vector3) -> void:
	_move_from = pos
	_move_to = pos
	_move_progress = 1.0
	_attack_timer = 0.0
	_hit_timer = 0.0
	_skill_timer = 0.0
	_is_dying = false
	if _visual_root != null:
		_visual_root.rotation.x = 0.0
		_visual_root.rotation.z = 0.0
		_visual_root.position = Vector3(0.0, _base_visual_y, 0.0)
	if _unit_node != null:
		_unit_node.position = pos


func play_move(to_pos: Vector3, duration: float = 0.25) -> void:
	if _unit_node == null:
		return
	_move_from = _unit_node.position
	_move_to = to_pos
	_move_duration = maxf(0.05, duration)
	_move_progress = 0.0
	var dir := (_move_to - _move_from)
	dir.y = 0.0
	if dir.length_squared() > 0.001:
		_target_yaw = atan2(-dir.x, -dir.z)


func play_attack(target_world_pos: Vector3, lunge_dist: float = 0.36) -> void:
	if _unit_node == null:
		return
	var dir := target_world_pos - _unit_node.position
	dir.y = 0.0
	if dir.length_squared() > 0.001:
		_attack_dir = dir.normalized()
		_target_yaw = atan2(-_attack_dir.x, -_attack_dir.z)
	_attack_lunge_dist = lunge_dist
	_attack_timer = 0.28


func play_hit() -> void:
	_hit_timer = 0.20


func play_skill_cast(target_world_pos: Vector3 = Vector3.INF) -> void:
	if _unit_node != null and target_world_pos != Vector3.INF:
		var dir := target_world_pos - _unit_node.position
		dir.y = 0.0
		if dir.length_squared() > 0.001:
			_target_yaw = atan2(-dir.x, -dir.z)
	_skill_timer = 0.44


func play_merge() -> void:
	_merge_timer = 0.45


func play_death() -> void:
	_is_dying = true
	_death_timer = 0.48


func _process(delta: float) -> void:
	if _unit_node == null or _visual_root == null:
		return

	if _move_progress < 1.0:
		_move_progress = minf(1.0, _move_progress + delta / _move_duration)
		var smooth := _move_progress * _move_progress * (3.0 - 2.0 * _move_progress)
		_unit_node.position = _move_from.lerp(_move_to, smooth)

	# Smoothly turn body and head toward attack/move target
	var yaw_diff := wrapf(_target_yaw - _visual_root.rotation.y, -PI, PI)
	_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, _target_yaw, clampf(delta * 16.0, 0.0, 1.0))
	if _head_pivot != null:
		_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, clampf(yaw_diff, -0.65, 0.65), clampf(delta * 20.0, 0.0, 1.0))

	if _is_dying:
		_death_timer = maxf(0.0, _death_timer - delta)
		var ratio := _death_timer / 0.48
		_visual_root.scale = Vector3.ONE * maxf(0.01, ratio * _base_scale)
		_visual_root.rotation.x = (1.0 - ratio) * 1.15
		_visual_root.position.y = _base_visual_y - (1.0 - ratio) * 0.35
		if _death_timer <= 0.0:
			_unit_node.visible = false
		return

	_idle_phase += delta * 2.9
	var idle_bob := sin(_idle_phase) * (0.045 if _unit_type in ["RELAY", "DISRUPTOR"] else 0.022)
	var offset := Vector3(0.0, idle_bob, 0.0)
	if _move_progress < 1.0:
		offset.y += sin(_move_progress * PI) * 0.22

	# Continuous idle sub-part animation (rotating crystals/halos, breathing, cape sway)
	if _spin_pivot != null:
		_spin_pivot.rotation.y += delta * 1.9
		if _unit_type == "DISRUPTOR":
			_spin_pivot.rotation.z += delta * 1.3
	if _crest_pivot != null:
		_crest_pivot.rotation.y += delta * 0.6
	if _body_pivot != null:
		var breath := 1.0 + 0.022 * sin(_idle_phase * 1.4)
		_body_pivot.scale = Vector3(1.0, breath, 1.0)
		_body_pivot.rotation_degrees = _base_body_rot + Vector3(0.0, sin(_idle_phase * 0.65) * 3.5, 0.0)
	if _back_pivot != null and _unit_type in ["RUNNER", "RANGER", "GUARDIAN"]:
		_back_pivot.rotation_degrees.x = sin(_idle_phase * 1.5) * 4.5

	# Attack Pose Curves
	var l_arm_delta := Vector3(sin(_idle_phase) * 3.0, 0.0, 0.0)
	var r_arm_delta := Vector3(-sin(_idle_phase) * 3.0, 0.0, 0.0)
	var weapon_recoil := Vector3.ZERO

	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
		var p := 1.0 - (_attack_timer / 0.28)
		var swing := sin(p * PI)
		offset += _attack_dir * (swing * _attack_lunge_dist)
		match _unit_type:
			"GUARDIAN":
				r_arm_delta += Vector3(-72.0 * swing, -12.0 * swing, 0.0)
				l_arm_delta += Vector3(-18.0 * swing, 16.0 * swing, 0.0)
			"RUNNER":
				r_arm_delta += Vector3(-68.0 * swing, 24.0 * swing, 0.0)
				l_arm_delta += Vector3(-58.0 * swing, -24.0 * swing, 0.0)
			"RANGER":
				r_arm_delta += Vector3(0.0, 0.0, 28.0 * swing)
				l_arm_delta += Vector3(6.0 * swing, 0.0, 0.0)
			"ARTILLERY":
				weapon_recoil = Vector3(0.0, 0.08 * swing, 0.22 * swing)
				r_arm_delta += Vector3(-38.0 * swing, 0.0, 0.0)
			_:
				r_arm_delta += Vector3(-48.0 * swing, 0.0, 0.0)
				l_arm_delta += Vector3(-32.0 * swing, 0.0, 0.0)

	if _skill_timer > 0.0:
		_skill_timer = maxf(0.0, _skill_timer - delta)
		var sp := sin((_skill_timer / 0.44) * PI)
		offset.y += sp * 0.34
		r_arm_delta += Vector3(-82.0 * sp, 0.0, -18.0 * sp)
		l_arm_delta += Vector3(-82.0 * sp, 0.0, 18.0 * sp)

	if _left_arm_pivot != null:
		_left_arm_pivot.rotation_degrees = _base_left_rot + l_arm_delta
	if _right_arm_pivot != null:
		_right_arm_pivot.rotation_degrees = _base_right_rot + r_arm_delta
	if _weapon_pivot != null:
		_weapon_pivot.position = _base_weapon_pos + weapon_recoil

	if _hit_timer > 0.0:
		_hit_timer = maxf(0.0, _hit_timer - delta)
		offset.x += sin(_hit_timer * 52.0) * 0.075

	var scale_mult := _base_scale
	if _merge_timer > 0.0:
		_merge_timer = maxf(0.0, _merge_timer - delta)
		scale_mult = _base_scale * (1.0 + sin((_merge_timer / 0.45) * PI) * 0.35)
	elif _skill_timer > 0.0:
		scale_mult = _base_scale * (1.0 + sin((_skill_timer / 0.44) * PI) * 0.16)

	_visual_root.position = Vector3(offset.x, _base_visual_y + offset.y, offset.z)
	_visual_root.scale = Vector3.ONE * scale_mult
