class_name HexTile3D
extends Node3D
## Reusable 3D tile scene representing one cell of the 37-hex battlefield.

signal tile_clicked(coord: Vector2i)
signal tile_hovered(coord: Vector2i, hovered: bool)

@onready var _body_mesh: MeshInstance3D = $TileBody
@onready var _highlight: TileHighlight = $TileHighlight
@onready var _range_ring: MeshInstance3D = $RangeRing
@onready var _hover_ring: MeshInstance3D = $HoverRing
@onready var _objective_ring: MeshInstance3D = $ObjectiveRing
@onready var _objective_crystal: MeshInstance3D = $ObjectiveCrystal
@onready var _objective_label: Label3D = $ObjectiveLabel
@onready var _collider: Area3D = $PickArea

var coord: Vector2i = Vector2i.ZERO
var objective_id: String = ""
var _base_material: StandardMaterial3D
var _press_pos: Vector2 = Vector2.ZERO
var _occupied_by_unit: bool = false
var _beacon_phase: float = 0.0

static var _hover_mat: StandardMaterial3D = null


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

	_range_ring.mesh = HexMeshFactory.get_ring_mesh(0.64, 0.75, 0.015)
	_range_ring.visible = false

	if _hover_mat == null:
		_hover_mat = HexMeshFactory.make_standard_material(
			Color(0.88, 0.96, 1.0), 0.2, 0.0, Color(0.75, 0.92, 1.0), 1.3
		)
	_hover_ring.mesh = HexMeshFactory.get_ring_mesh(0.84, 0.93, 0.02)
	_hover_ring.material_override = _hover_mat
	_hover_ring.visible = false

	if not objective_id.is_empty():
		_objective_ring.mesh = HexMeshFactory.get_ring_mesh(0.50, 0.72, 0.025)
		_objective_ring.visible = true
		_objective_crystal.mesh = HexMeshFactory.get_beacon_crystal_mesh()
		_objective_crystal.visible = true
		_objective_label.visible = true
		_objective_label.text = objective_id.substr(0, 1)
		_beacon_phase = float(p_coord.x) * 0.7
	else:
		_objective_ring.visible = false
		_objective_crystal.visible = false
		_objective_label.visible = false

	if not _collider.input_event.is_connected(_on_area_input_event):
		_collider.input_event.connect(_on_area_input_event)
	if not _collider.mouse_entered.is_connected(_on_mouse_entered):
		_collider.mouse_entered.connect(_on_mouse_entered)
	if not _collider.mouse_exited.is_connected(_on_mouse_exited):
		_collider.mouse_exited.connect(_on_mouse_exited)


func set_base_material(mat: StandardMaterial3D) -> void:
	_base_material = mat
	if _body_mesh != null:
		_body_mesh.material_override = mat


func set_highlight(enabled: bool, mat: StandardMaterial3D = null, pulse: bool = false) -> void:
	_highlight.set_highlight_state(enabled, mat, pulse)


func set_range_highlight(enabled: bool, mat: StandardMaterial3D = null) -> void:
	_range_ring.visible = enabled
	if enabled and mat != null:
		_range_ring.material_override = mat


func set_occupied(occupied: bool) -> void:
	_occupied_by_unit = occupied


func set_objective_visible(enabled: bool) -> void:
	var show := enabled and not objective_id.is_empty()
	_objective_ring.visible = show
	_objective_crystal.visible = show
	_objective_label.visible = show


func set_objective_material(mat: StandardMaterial3D) -> void:
	if not objective_id.is_empty() and mat != null:
		_objective_ring.material_override = mat
		_objective_crystal.material_override = mat
		_objective_label.modulate = mat.albedo_color.lightened(0.25)


func _process(delta: float) -> void:
	if not _objective_crystal.visible:
		return
	_beacon_phase += delta * 2.1
	_objective_crystal.rotation.y += delta * 1.15
	var target_y := 0.24 if _occupied_by_unit else (0.54 + sin(_beacon_phase) * 0.06)
	var target_s := 0.42 if _occupied_by_unit else 1.0
	_objective_crystal.position.y = lerpf(_objective_crystal.position.y, target_y, clampf(delta * 8.0, 0.0, 1.0))
	var s := lerpf(_objective_crystal.scale.x, target_s, clampf(delta * 8.0, 0.0, 1.0))
	_objective_crystal.scale = Vector3.ONE * s


func _on_mouse_entered() -> void:
	_hover_ring.visible = true
	tile_hovered.emit(coord, true)


func _on_mouse_exited() -> void:
	_hover_ring.visible = false
	tile_hovered.emit(coord, false)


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
