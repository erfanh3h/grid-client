class_name TacticalCamera3D
extends Node3D
## Fixed 2.5D angled tactical camera framing all 9 separated 3x3 sectors with zoom & pan (no camera orbit/rotation).

const FIXED_PITCH_DEG := -56.0
const FIXED_YAW_DEG := 0.0
const MIN_DISTANCE := 9.5
const MAX_DISTANCE := 28.0
const MAX_PAN_X := 5.5
const MAX_PAN_Z := 5.0

@onready var _pitch_node: Node3D = $PitchPivot
@onready var _camera: Camera3D = $PitchPivot/Camera3D

var _default_distance: float = 17.5
var _default_focus: Vector3 = Vector3(0.35, 0.0, 0.65)
var _target_distance: float = 17.5
var _target_focus: Vector3 = Vector3(0.35, 0.0, 0.65)
var _pan_dragging: bool = false
var _last_drag_pos: Vector2 = Vector2.ZERO
var _touches: Dictionary = {}
var _prev_pinch_dist: float = 0.0
var _shake_trauma: float = 0.0


func _ready() -> void:
	get_viewport().size_changed.connect(_update_responsive_framing)
	_update_responsive_framing()
	_apply_immediate()


func _update_responsive_framing() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var sz := vp.get_visible_rect().size
	if sz.y <= 0.0:
		return
	var aspect := sz.x / sz.y
	if aspect < 0.85:
		_camera.keep_aspect = Camera3D.KEEP_WIDTH
		_camera.fov = 42.0
		_default_distance = 19.2
		_default_focus = Vector3(0.35, 0.0, 0.95)
	else:
		_camera.keep_aspect = Camera3D.KEEP_HEIGHT
		_camera.fov = 40.0
		_default_distance = 15.8
		_default_focus = Vector3(0.35, 0.0, 0.45)
	_target_distance = clampf(_target_distance, MIN_DISTANCE, MAX_DISTANCE)
	if absf(_target_distance - _default_distance) < 0.5:
		_target_distance = _default_distance
		_target_focus = _default_focus


func reset_view() -> void:
	_update_responsive_framing()
	_target_distance = _default_distance
	_target_focus = _default_focus


func zoom_by(factor: float) -> void:
	_target_distance = clampf(_target_distance * factor, MIN_DISTANCE, MAX_DISTANCE)
	if _target_distance >= _default_distance * 0.96:
		_target_focus = _target_focus.lerp(_default_focus, 0.5)


func get_zoom_percent() -> int:
	if _target_distance <= 0.01:
		return 100
	return int(round((_default_distance / _target_distance) * 100.0))


func add_shake(amount: float) -> void:
	_shake_trauma = minf(1.0, _shake_trauma + amount)


func _apply_immediate() -> void:
	position = _target_focus
	rotation_degrees.y = FIXED_YAW_DEG
	_pitch_node.rotation_degrees.x = FIXED_PITCH_DEG
	_camera.position = Vector3(0.0, 0.0, _target_distance)


func _process(delta: float) -> void:
	var t := clampf(delta * 10.0, 0.0, 1.0)
	position = position.lerp(_target_focus, t)
	rotation_degrees.y = FIXED_YAW_DEG
	_pitch_node.rotation_degrees.x = FIXED_PITCH_DEG
	_camera.position.z = lerpf(_camera.position.z, _target_distance, t)

	if _shake_trauma > 0.001:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.8)
		var mag := _shake_trauma * _shake_trauma * 0.16
		_camera.position.x = randf_range(-mag, mag)
		_camera.position.y = randf_range(-mag, mag)
	else:
		_camera.position.x = 0.0
		_camera.position.y = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_by(0.90)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_by(1.11)
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_pan_dragging = mb.pressed
			_last_drag_pos = mb.position
	elif event is InputEventMouseMotion and _pan_dragging:
		var mm := event as InputEventMouseMotion
		var d: Vector2 = mm.position - _last_drag_pos
		_last_drag_pos = mm.position
		var pan_scale := _target_distance * 0.0016
		_target_focus.x = clampf(_target_focus.x - d.x * pan_scale, _default_focus.x - MAX_PAN_X, _default_focus.x + MAX_PAN_X)
		_target_focus.z = clampf(_target_focus.z - d.y * pan_scale, _default_focus.z - MAX_PAN_Z, _default_focus.z + MAX_PAN_Z)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
			_prev_pinch_dist = 0.0
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() == 2:
			var pts := _touches.values()
			var dist: float = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			if _prev_pinch_dist > 0.0 and dist > 1.0:
				zoom_by(_prev_pinch_dist / dist)
			_prev_pinch_dist = dist
	elif event is InputEventKey and event.pressed:
		var ke := event as InputEventKey
		if ke.keycode == KEY_R:
			reset_view()
		elif ke.keycode == KEY_EQUAL or ke.keycode == KEY_KP_ADD:
			zoom_by(0.88)
		elif ke.keycode == KEY_MINUS or ke.keycode == KEY_KP_SUBTRACT:
			zoom_by(1.14)
