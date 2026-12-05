class_name UnitAnimator
extends Node
## Reusable procedural 3D animation controller (idle, move, attack, hit, merge, death).
## Purely visual; never influences authoritative simulation timing or outcomes.

@export var visual_root_path: NodePath = NodePath("../VisualRoot")

var _unit_node: Node3D
var _visual_root: Node3D
var _base_visual_y: float = 0.0
var _base_scale: float = 1.0
var _idle_phase: float = 0.0
var _move_from: Vector3 = Vector3.ZERO
var _move_to: Vector3 = Vector3.ZERO
var _move_progress: float = 1.0
var _move_duration: float = 0.25
var _attack_timer: float = 0.0
var _attack_lunge_dist: float = 0.36
var _attack_dir: Vector3 = Vector3.FORWARD
var _hit_timer: float = 0.0
var _merge_timer: float = 0.0
var _is_dying: bool = false
var _death_timer: float = 0.0


func _ready() -> void:
	_unit_node = get_parent() as Node3D
	_visual_root = get_node_or_null(visual_root_path) as Node3D
	if _visual_root != null:
		_base_visual_y = _visual_root.position.y
	_idle_phase = randf() * TAU


func set_base_scale(s: float) -> void:
	_base_scale = s
	if _visual_root != null and not _is_dying:
		_visual_root.scale = Vector3.ONE * _base_scale


func set_immediate_position(pos: Vector3) -> void:
	_move_from = pos
	_move_to = pos
	_move_progress = 1.0
	_is_dying = false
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
	if dir.length_squared() > 0.001 and _visual_root != null and _visual_root.is_inside_tree():
		_visual_root.look_at(_visual_root.global_position + dir, Vector3.UP)


func play_attack(target_world_pos: Vector3, lunge_dist: float = 0.36) -> void:
	if _unit_node == null:
		return
	var dir := target_world_pos - _unit_node.position
	dir.y = 0.0
	if dir.length_squared() > 0.001:
		_attack_dir = dir.normalized()
		if _visual_root != null and _visual_root.is_inside_tree():
			_visual_root.look_at(_visual_root.global_position + _attack_dir, Vector3.UP)
	_attack_lunge_dist = lunge_dist
	_attack_timer = 0.24


func play_hit() -> void:
	_hit_timer = 0.18


func play_merge() -> void:
	_merge_timer = 0.42


func play_death() -> void:
	_is_dying = true
	_death_timer = 0.45


func _process(delta: float) -> void:
	if _unit_node == null or _visual_root == null:
		return

	if _move_progress < 1.0:
		_move_progress = minf(1.0, _move_progress + delta / _move_duration)
		var smooth := _move_progress * _move_progress * (3.0 - 2.0 * _move_progress)
		_unit_node.position = _move_from.lerp(_move_to, smooth)

	if _is_dying:
		_death_timer = maxf(0.0, _death_timer - delta)
		var ratio := _death_timer / 0.45
		_visual_root.scale = Vector3.ONE * maxf(0.01, ratio * _base_scale)
		_visual_root.position.y = _base_visual_y - (1.0 - ratio) * 0.45
		if _death_timer <= 0.0:
			_unit_node.visible = false
		return

	_idle_phase += delta * 2.8
	var offset := Vector3(0.0, sin(_idle_phase) * 0.035, 0.0)
	if _move_progress < 1.0:
		offset.y += sin(_move_progress * PI) * 0.18

	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
		var lunge := sin((_attack_timer / 0.24) * PI) * _attack_lunge_dist
		offset += _attack_dir * lunge

	if _hit_timer > 0.0:
		_hit_timer = maxf(0.0, _hit_timer - delta)
		var jitter := sin(_hit_timer * 48.0) * 0.07
		offset.x += jitter

	var scale_mult := _base_scale
	if _merge_timer > 0.0:
		_merge_timer = maxf(0.0, _merge_timer - delta)
		scale_mult = _base_scale * (1.0 + sin((_merge_timer / 0.42) * PI) * 0.38)

	_visual_root.position = Vector3(offset.x, _base_visual_y + offset.y, offset.z)
	_visual_root.scale = Vector3.ONE * scale_mult
