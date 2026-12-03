class_name UnitView3D
extends Node3D
## Reusable 3D tactical unit presenter (non-humanoid geometric silhouettes + shared materials).

signal unit_clicked(unit_id: String)

@onready var _visual_root: Node3D = $VisualRoot
@onready var _body_mesh: MeshInstance3D = $VisualRoot/BodyMesh
@onready var _crest_mesh: MeshInstance3D = $VisualRoot/CrestMesh
@onready var _selection_ring: MeshInstance3D = $SelectionRing
@onready var _health_bar: HealthBar3D = $HealthBar3D
@onready var _animator: UnitAnimator = $UnitAnimator
@onready var _pick_area: Area3D = $PickArea

var unit_id: String = ""
var coord: Vector2i = Vector2i.ZERO
var unit_data: Dictionary = {}
var _press_pos: Vector2 = Vector2.ZERO
var _alive: bool = true

static var _shared_meshes: Dictionary = {}
static var _shared_mats: Dictionary = {}


func _ready() -> void:
	_pick_area.input_event.connect(_on_pick_input_event)
	_selection_ring.mesh = HexMeshFactory.get_ring_mesh(0.42, 0.54, 0.03)
	_selection_ring.material_override = _get_mat("select", Color(1.0, 0.92, 0.32, 1.0), 0.2, 0.6)
	_selection_ring.visible = false


func setup_from_dict(data: Dictionary, world_pos: Vector3) -> void:
	unit_data = data.duplicate(true)
	unit_id = str(data.get("unit_id", ""))
	_alive = bool(data.get("alive", true))

	if data.has("position") and data["position"] is Dictionary:
		var pos_d: Dictionary = data["position"]
		coord = Vector2i(int(pos_d["q"]), int(pos_d["r"]))
	else:
		coord = Vector2i(int(data.get("q", 0)), int(data.get("r", 0)))

	_animator.set_immediate_position(world_pos)
	visible = _alive

	var side := str(data.get("owner_side", "A"))
	var utype := str(data.get("unit_type", "GUARDIAN"))
	var tier := int(data.get("tier", 1))
	var spec := str(data.get("specialization", "NONE"))
	var max_hp := int(data.get("max_hp", 100))
	var cur_hp := int(data.get("current_hp", max_hp))

	_apply_archetype_visuals(utype, side, tier, spec)
	_health_bar.configure(max_hp, cur_hp, side, tier, spec)


func _apply_archetype_visuals(utype: String, side: String, tier: int, spec: String) -> void:
	_body_mesh.mesh = _get_archetype_mesh(utype)
	var team_col := Color(0.20, 0.56, 0.96, 1.0) if side == "A" else Color(0.92, 0.32, 0.34, 1.0)
	if tier >= 2:
		team_col = team_col.lightened(0.16)
	_body_mesh.material_override = _get_mat("team_%s_t%d" % [side, tier], team_col, 0.35, 0.0)

	if tier >= 2:
		_crest_mesh.visible = true
		_crest_mesh.mesh = _get_crest_mesh()
		var crest_col := Color(1.0, 0.52, 0.22, 1.0) if spec == "OFFENSIVE" else Color(0.28, 0.92, 0.96, 1.0)
		_crest_mesh.material_override = _get_mat("spec_%s" % spec, crest_col, 0.25, 0.55)
		_visual_root.scale = Vector3.ONE * 1.15
	else:
		_crest_mesh.visible = false
		_visual_root.scale = Vector3.ONE


func set_selected(selected: bool) -> void:
	_selection_ring.visible = selected


func move_to_world(new_coord: Vector2i, world_pos: Vector3) -> void:
	coord = new_coord
	_animator.play_move(world_pos, 0.24)


func play_attack(target_world_pos: Vector3) -> void:
	_animator.play_attack(target_world_pos)


func apply_damage_visual(remaining_hp: int) -> void:
	_health_bar.set_hp(remaining_hp)
	_animator.play_hit()


func play_merge_visual() -> void:
	_animator.play_merge()


func play_death_visual() -> void:
	_alive = false
	_health_bar.set_hp(0, true)
	_selection_ring.visible = false
	_animator.play_death()


func _on_pick_input_event(
	_camera: Node,
	event: InputEvent,
	_event_position: Vector3,
	_normal: Vector3,
	_shape_idx: int
) -> void:
	if not _alive:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_pos = event.position
		elif event.position.distance_to(_press_pos) < 18.0:
			unit_clicked.emit(unit_id)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_press_pos = event.position
		elif event.position.distance_to(_press_pos) < 24.0:
			unit_clicked.emit(unit_id)


static func _get_archetype_mesh(utype: String) -> Mesh:
	if _shared_meshes.has(utype):
		return _shared_meshes[utype]
	var m: Mesh
	match utype:
		"GUARDIAN":
			var box := BoxMesh.new()
			box.size = Vector3(0.68, 0.78, 0.56)
			m = box
		"RUNNER":
			var prism := PrismMesh.new()
			prism.size = Vector3(0.54, 0.72, 0.66)
			m = prism
		"RANGER":
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.14
			cyl.bottom_radius = 0.34
			cyl.height = 0.96
			cyl.radial_segments = 8
			m = cyl
		"ARTILLERY":
			var cyl2 := CylinderMesh.new()
			cyl2.top_radius = 0.38
			cyl2.bottom_radius = 0.44
			cyl2.height = 0.64
			cyl2.radial_segments = 8
			m = cyl2
		"RELAY":
			var sph := SphereMesh.new()
			sph.radius = 0.36
			sph.height = 0.72
			sph.radial_segments = 10
			sph.rings = 6
			m = sph
		_:
			var oct := CylinderMesh.new()
			oct.top_radius = 0.32
			oct.bottom_radius = 0.22
			oct.height = 0.84
			oct.radial_segments = 6
			m = oct
	_shared_meshes[utype] = m
	return m


static func _get_crest_mesh() -> Mesh:
	if _shared_meshes.has("CREST"):
		return _shared_meshes["CREST"]
	var torus := TorusMesh.new()
	torus.inner_radius = 0.32
	torus.outer_radius = 0.44
	torus.rings = 12
	torus.ring_segments = 6
	_shared_meshes["CREST"] = torus
	return torus


static func _get_mat(key: String, col: Color, rough: float, emit_energy: float) -> StandardMaterial3D:
	if _shared_mats.has(key):
		return _shared_mats[key]
	var mat := HexMeshFactory.make_standard_material(col, rough, 0.25, col, emit_energy)
	_shared_mats[key] = mat
	return mat
