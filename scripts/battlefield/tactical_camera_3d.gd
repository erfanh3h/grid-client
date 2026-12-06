class_name TacticalCamera3D
extends Node3D
## Responsive mobile & desktop 3D camera rig framing all 37 hex tiles without clipping UI.

const MIN_PITCH_DEG := -72.0
const MAX_PITCH_DEG := -26.0
const MIN_YAW_DEG := -45.0
const MAX_YAW_DEG := 45.0
const MIN_DISTANCE := 10.0
const MAX_DISTANCE := 34.0

@onready var _pitch_node: Node3D = $PitchPivot
@onready var _camera: Camera3D = $PitchPivot/Camera3D

var _target_yaw_deg: float = 0.0
var _target_pitch_deg: float = -41.5
var _target_distance: float = 19.6
var _target_focus: Vector3 = Vector3(0.35, 0.20, 1.45)
var _orbit_dragging: bool = false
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
		# Portrait: lower pitch frames all 9 columns + north citadel arch + painted sky horizon!
		_camera.keep_aspect = Camera3D.KEEP_WIDTH
		_camera.fov = 44.0
		_target_distance = 19.8
		_target_focus = Vector3(0.35, 0.25, 1.35)
		_target_pitch_deg = -41.5
	else:
		_camera.keep_aspect = Camera3D.KEEP_HEIGHT
		_camera.fov = 42.0
		_target_distance = 15.0
		_target_focus = Vector3(0.35, 0.15, 0.55)
		_target_pitch_deg = -41.0


func reset_view() -> void:
	_target_yaw_deg = 0.0
	_update_responsive_framing()


func add_shake(amount: float) -> void:
	_shake_trauma = minf(1.0, _shake_trauma + amount)


func _apply_immediate() -> void:
	position = _target_focus
	rotation_degrees.y = _target_yaw_deg
	_pitch_node.rotation_degrees.x = _target_pitch_deg
	_camera.position = Vector3(0.0, 0.0, _target_distance)


func _process(delta: float) -> void:
	var t := clampf(delta * 8.0, 0.0, 1.0)
	position = position.lerp(_target_focus, t)
	rotation_degrees.y = lerpf(rotation_degrees.y, _target_yaw_deg, t)
	_pitch_node.rotation_degrees.x = lerpf(_pitch_node.rotation_degrees.x, _target_pitch_deg, t)
	_camera.position.z = lerpf(_camera.position.z, _target_distance, t)

	if _shake_trauma > 0.001:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.8)
		var mag := _shake_trauma * _shake_trauma * 0.22
		_camera.position.x = randf_range(-mag, mag)
		_camera.position.y = randf_range(-mag, mag)
	else:
		_camera.position.x = 0.0
		_camera.position.y = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_distance = clampf(_target_distance - 0.9, MIN_DISTANCE, MAX_DISTANCE)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_distance = clampf(_target_distance + 0.9, MIN_DISTANCE, MAX_DISTANCE)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_orbit_dragging = mb.pressed
			_last_drag_pos = mb.position
	elif event is InputEventMouseMotion and _orbit_dragging:
		var mm := event as InputEventMouseMotion
		var d: Vector2 = mm.position - _last_drag_pos
		_last_drag_pos = mm.position
		_target_yaw_deg = clampf(_target_yaw_deg - d.x * 0.22, MIN_YAW_DEG, MAX_YAW_DEG)
		_target_pitch_deg = clampf(_target_pitch_deg - d.y * 0.18, MIN_PITCH_DEG, MAX_PITCH_DEG)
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
			if _prev_pinch_dist > 0.0:
				var delta_dist: float = dist - _prev_pinch_dist
				_target_distance = clampf(_target_distance - delta_dist * 0.03, MIN_DISTANCE, MAX_DISTANCE)
			_prev_pinch_dist = dist
	elif event is InputEventKey and event.pressed:
		var ke := event as InputEventKey
		if ke.keycode == KEY_Q:
			_target_yaw_deg = clampf(_target_yaw_deg + 8.0, MIN_YAW_DEG, MAX_YAW_DEG)
		elif ke.keycode == KEY_E:
			_target_yaw_deg = clampf(_target_yaw_deg - 8.0, MIN_YAW_DEG, MAX_YAW_DEG)
		elif ke.keycode == KEY_R:
			reset_view()
