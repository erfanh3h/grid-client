class_name HexTile3D
extends Node3D
## Reusable 3D tile scene representing one cell of the 37-hex battlefield.

signal tile_clicked(coord: Vector2i)

@onready var _body_mesh: MeshInstance3D = $TileBody
@onready var _highlight: TileHighlight = $TileHighlight
@onready var _objective_ring: MeshInstance3D = $ObjectiveRing
@onready var _objective_label: Label3D = $ObjectiveLabel
@onready var _collider: Area3D = $PickArea

var coord: Vector2i = Vector2i.ZERO
var objective_id: String = ""
var _base_material: StandardMaterial3D
var _press_pos: Vector2 = Vector2.ZERO


func setup(
	p_coord: Vector2i,
	p_world_pos: Vector3,
	p_base_material: StandardMaterial3D,
	p_objective_id: String
) -> void:
	coord = p_coord
	position = p_world_pos
	objective_id = p_objective_id
	_base_material = p_base_material

	_body_mesh.mesh = HexMeshFactory.get_tile_mesh()
	_body_mesh.material_override = _base_material

	if not objective_id.is_empty():
		_objective_ring.mesh = HexMeshFactory.get_ring_mesh(0.56, 0.72, 0.05)
		_objective_ring.visible = true
		_objective_label.visible = true
		_objective_label.text = objective_id.substr(0, 1)
	else:
		_objective_ring.visible = false
		_objective_label.visible = false

	_collider.input_event.connect(_on_area_input_event)


func set_highlight(enabled: bool, mat: StandardMaterial3D = null, pulse: bool = false) -> void:
	_highlight.set_highlight_state(enabled, mat, pulse)


func set_objective_material(mat: StandardMaterial3D) -> void:
	if _objective_ring.visible and mat != null:
		_objective_ring.material_override = mat


func _on_area_input_event(
	_camera: Node,
	event: InputEvent,
	_event_position: Vector3,
	_normal: Vector3,
	_shape_idx: int
) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_pos = event.position
		elif event.position.distance_to(_press_pos) < 18.0:
			tile_clicked.emit(coord)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_press_pos = event.position
		elif event.position.distance_to(_press_pos) < 24.0:
			tile_clicked.emit(coord)
