class_name UnitView3D
extends Node3D
## Reusable 3D tactical unit presenter (multi-part geometric silhouettes + shared materials).

signal unit_clicked(unit_id: String)
signal unit_press_started(unit_id: String, screen_pos: Vector2)

@onready var _visual_root: Node3D = $VisualRoot
@onready var _pedestal_mesh: MeshInstance3D = $VisualRoot/PedestalMesh
@onready var _body_mesh: MeshInstance3D = $VisualRoot/BodyMesh
@onready var _part_a_mesh: MeshInstance3D = $VisualRoot/PartAMesh
@onready var _part_b_mesh: MeshInstance3D = $VisualRoot/PartBMesh
@onready var _accent_mesh: MeshInstance3D = $VisualRoot/AccentMesh
@onready var _crest_mesh: MeshInstance3D = $VisualRoot/CrestMesh
@onready var _team_base_ring: MeshInstance3D = $TeamBaseRing
@onready var _selection_ring: MeshInstance3D = $SelectionRing
@onready var _aura_ring: MeshInstance3D = $AuraRing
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
	_selection_ring.mesh = HexMeshFactory.get_ring_mesh(0.52, 0.64, 0.025)
	_selection_ring.material_override = _get_mat("select", Color(1.0, 0.92, 0.28, 1.0), 0.2, 1.2)
	_selection_ring.visible = false

	_team_base_ring.mesh = HexMeshFactory.get_ring_mesh(0.38, 0.50, 0.02)
	_pedestal_mesh.mesh = _get_pedestal_mesh()


func setup_from_dict(data: Dictionary, world_pos: Vector3, is_friendly: bool = true) -> void:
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
	var energy := int(data.get("energy", 0))
	var max_energy := int(data.get("max_energy", 0))
	var shield_hp := int(data.get("shield_hp", 0))

	# Face toward opponent across the board (-Z is forward in Godot)
	_visual_root.rotation.y = 0.0 if is_friendly else PI
	_apply_archetype_visuals(utype, side, tier, spec, is_friendly)
	_health_bar.configure(max_hp, cur_hp, side, tier, spec, is_friendly, energy, max_energy, shield_hp)


func _apply_archetype_visuals(
	utype: String,
	_side: String,
	tier: int,
	spec: String,
	is_friendly: bool
) -> void:
	var team_key := "ally" if is_friendly else "enemy"
	var hull_col := Color(0.16, 0.54, 0.98) if is_friendly else Color(0.94, 0.26, 0.28)
	var trim_col := Color(0.42, 0.88, 1.0) if is_friendly else Color(1.0, 0.62, 0.28)
	var dark_col := Color(0.18, 0.24, 0.34) if is_friendly else Color(0.30, 0.16, 0.20)
	if tier >= 2:
		hull_col = hull_col.lightened(0.12)

	var hull_mat := _get_mat("hull_%s_t%d" % [team_key, tier], hull_col, 0.35, 0.12)
	var dark_mat := _get_mat("dark_%s" % team_key, dark_col, 0.48, 0.0)
	var accent_mat := _get_mat("accent_%s" % team_key, trim_col, 0.20, 1.35)
	var base_mat := _get_mat("base_%s" % team_key, trim_col, 0.25, 0.95)

	_pedestal_mesh.material_override = dark_mat
	_team_base_ring.material_override = base_mat
	_body_mesh.material_override = hull_mat
	_part_a_mesh.material_override = dark_mat
	_part_b_mesh.material_override = hull_mat
	_accent_mesh.material_override = accent_mat

	_configure_archetype_parts(utype)

	# Aura ring for Guardian (-10% dmg aura) & Relay (+10% atk speed aura)
	if utype == "GUARDIAN":
		_aura_ring.mesh = HexMeshFactory.get_ring_mesh(0.68, 0.74, 0.015)
		_aura_ring.material_override = _get_mat("aura_guard", Color(0.28, 0.74, 1.0), 0.2, 0.7)
		_aura_ring.visible = true
	elif utype == "RELAY":
		_aura_ring.mesh = HexMeshFactory.get_ring_mesh(0.68, 0.74, 0.015)
		_aura_ring.material_override = _get_mat("aura_relay", Color(0.74, 0.42, 1.0), 0.2, 0.7)
		_aura_ring.visible = true
	else:
		_aura_ring.visible = false

	if tier >= 3:
		_crest_mesh.visible = true
		_crest_mesh.mesh = _get_crest_mesh()
		_crest_mesh.material_override = _get_mat("tier_3_gold", Color(1.0, 0.86, 0.18), 0.18, 1.6)
		_animator.set_base_scale(1.30)
	elif tier == 2:
		_crest_mesh.visible = true
		_crest_mesh.mesh = _get_crest_mesh()
		var crest_col := Color(1.0, 0.56, 0.18) if spec == "OFFENSIVE" else Color(0.32, 0.94, 1.0)
		_crest_mesh.material_override = _get_mat("spec_%s" % spec, crest_col, 0.22, 1.15)
		_animator.set_base_scale(1.16)
	else:
		_crest_mesh.visible = false
		_animator.set_base_scale(1.0)


func _configure_archetype_parts(utype: String) -> void:
	# Reset transforms before applying archetype layout (front is -Z)
	_body_mesh.transform = Transform3D.IDENTITY
	_part_a_mesh.transform = Transform3D.IDENTITY
	_part_b_mesh.transform = Transform3D.IDENTITY
	_accent_mesh.transform = Transform3D.IDENTITY
	_part_a_mesh.visible = true
	_part_b_mesh.visible = true
	_accent_mesh.visible = true

	match utype:
		"GUARDIAN":
			# Heavy armored core + wide forward bulwark shield + shoulder blocks + visor
			_body_mesh.mesh = _cached_box("guard_body", Vector3(0.56, 0.54, 0.42))
			_body_mesh.position = Vector3(0.0, 0.0, 0.06)
			_part_a_mesh.mesh = _cached_box("guard_shield", Vector3(0.76, 0.68, 0.12))
			_part_a_mesh.position = Vector3(0.0, 0.04, -0.24)
			_part_b_mesh.mesh = _cached_box("guard_shoulders", Vector3(0.78, 0.22, 0.34))
			_part_b_mesh.position = Vector3(0.0, 0.22, 0.04)
			_accent_mesh.mesh = _cached_box("guard_visor", Vector3(0.46, 0.10, 0.06))
			_accent_mesh.position = Vector3(0.0, 0.18, -0.30)
		"RUNNER":
			# Swept delta striker + forward nose blade + twin rear thrusters
			_body_mesh.mesh = _cached_prism("runner_hull", Vector3(0.54, 0.28, 0.72))
			_body_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			_body_mesh.position = Vector3(0.0, 0.04, 0.0)
			_part_a_mesh.mesh = _cached_box("runner_wing", Vector3(0.78, 0.08, 0.24))
			_part_a_mesh.position = Vector3(0.0, -0.02, 0.14)
			_part_b_mesh.mesh = _cached_box("runner_fin", Vector3(0.08, 0.30, 0.36))
			_part_b_mesh.position = Vector3(0.0, 0.18, 0.10)
			_accent_mesh.mesh = _cached_box("runner_core", Vector3(0.28, 0.12, 0.12))
			_accent_mesh.position = Vector3(0.0, 0.04, 0.32)
		"RANGER":
			# Tall precision sniper spire + long forward railgun barrel + optic
			_body_mesh.mesh = _cached_cyl("ranger_spire", 0.18, 0.30, 0.78, 8)
			_body_mesh.position = Vector3(0.0, 0.10, 0.04)
			_part_a_mesh.mesh = _cached_box("ranger_barrel", Vector3(0.10, 0.12, 0.74))
			_part_a_mesh.position = Vector3(0.0, 0.30, -0.26)
			_part_b_mesh.mesh = _cached_box("ranger_mount", Vector3(0.42, 0.16, 0.26))
			_part_b_mesh.position = Vector3(0.0, 0.28, 0.04)
			_accent_mesh.mesh = _cached_sphere("ranger_optic", 0.11, 0.20)
			_accent_mesh.position = Vector3(0.0, 0.42, -0.14)
		"ARTILLERY":
			# Wide heavy siege base + angled mortar barrel + rear shield
			_body_mesh.mesh = _cached_cyl("arty_hull", 0.38, 0.44, 0.38, 8)
			_body_mesh.position = Vector3(0.0, -0.08, 0.04)
			_part_a_mesh.mesh = _cached_cyl("arty_cannon", 0.13, 0.17, 0.72, 8)
			_part_a_mesh.position = Vector3(0.0, 0.24, -0.14)
			_part_a_mesh.rotation_degrees = Vector3(52.0, 0.0, 0.0)
			_part_b_mesh.mesh = _cached_box("arty_brace", Vector3(0.62, 0.26, 0.24))
			_part_b_mesh.position = Vector3(0.0, 0.08, 0.16)
			_accent_mesh.mesh = _cached_torus("arty_ring", 0.14, 0.20)
			_accent_mesh.position = Vector3(0.0, 0.44, -0.34)
			_accent_mesh.rotation_degrees = Vector3(52.0, 0.0, 0.0)
		"RELAY":
			# Floating crystal obelisk + orbiting energy halo
			_body_mesh.mesh = _cached_cyl("relay_obelisk", 0.06, 0.24, 0.74, 6)
			_body_mesh.position = Vector3(0.0, 0.12, 0.0)
			_part_a_mesh.mesh = _cached_torus("relay_halo", 0.30, 0.38)
			_part_a_mesh.position = Vector3(0.0, 0.16, 0.0)
			_part_b_mesh.mesh = _cached_cyl("relay_base", 0.28, 0.34, 0.18, 6)
			_part_b_mesh.position = Vector3(0.0, -0.20, 0.0)
			_accent_mesh.mesh = _cached_sphere("relay_orb", 0.18, 0.36)
			_accent_mesh.position = Vector3(0.0, 0.50, 0.0)
		_:
			# DISRUPTOR: Twin stasis prongs + glowing stasis core
			_body_mesh.mesh = _cached_cyl("disrupt_core", 0.20, 0.32, 0.56, 6)
			_body_mesh.position = Vector3(0.0, -0.02, 0.0)
			_part_a_mesh.mesh = _cached_box("disrupt_prongs", Vector3(0.56, 0.38, 0.14))
			_part_a_mesh.position = Vector3(0.0, 0.26, -0.06)
			_part_b_mesh.mesh = _cached_torus("disrupt_coil", 0.26, 0.34)
			_part_b_mesh.position = Vector3(0.0, 0.08, 0.0)
			_accent_mesh.mesh = _cached_sphere("disrupt_orb", 0.16, 0.32)
			_accent_mesh.position = Vector3(0.0, 0.44, -0.06)


func set_selected(selected: bool) -> void:
	_selection_ring.visible = selected


func set_pickable(enabled: bool) -> void:
	if _pick_area != null:
		_pick_area.input_ray_pickable = enabled
		_pick_area.monitoring = enabled
		_pick_area.monitorable = enabled


func set_ghost_mode(enabled: bool) -> void:
	set_pickable(not enabled)
	if _health_bar != null:
		_health_bar.visible = not enabled
	if _aura_ring != null and enabled:
		_aura_ring.visible = false
	if _team_base_ring != null and enabled:
		_team_base_ring.visible = false


func set_dimmed(dimmed: bool) -> void:
	if dimmed:
		_animator.set_base_scale(0.62)
	else:
		var tier := int(unit_data.get("tier", 1))
		_animator.set_base_scale(1.30 if tier >= 3 else (1.16 if tier == 2 else 1.0))


func move_to_world(new_coord: Vector2i, world_pos: Vector3) -> void:
	coord = new_coord
	_animator.play_move(world_pos, 0.24)


func play_attack(target_world_pos: Vector3) -> void:
	var ut := str(unit_data.get("unit_type", ""))
	var is_melee := ut in ["GUARDIAN", "RUNNER", "RELAY"]
	var dist := Vector3(position.x, 0.0, position.z).distance_to(
		Vector3(target_world_pos.x, 0.0, target_world_pos.z)
	)
	var lunge := clampf(dist * 0.65, 0.45, 1.85) if is_melee else 0.24
	_animator.play_attack(target_world_pos, lunge)


func apply_damage_visual(remaining_hp: int, shield_hp: int = -1) -> void:
	_health_bar.set_hp(remaining_hp)
	if shield_hp >= 0:
		_health_bar.set_shield(shield_hp)
	_animator.play_hit()


func apply_heal_visual(remaining_hp: int) -> void:
	_health_bar.set_hp(remaining_hp)


func set_energy_visual(energy: int, max_energy: int = -1) -> void:
	_health_bar.set_energy(energy, max_energy)


func set_shield_visual(shield_hp: int) -> void:
	_health_bar.set_shield(shield_hp)


func play_skill_cast_visual() -> void:
	_health_bar.set_energy(0)
	_animator.play_merge()


func play_merge_visual() -> void:
	_animator.play_merge()


func play_death_visual() -> void:
	_alive = false
	_health_bar.set_hp(0, true)
	_selection_ring.visible = false
	_aura_ring.visible = false
	_team_base_ring.visible = false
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
			unit_press_started.emit(unit_id, event.position)
		elif event.position.distance_to(_press_pos) < 18.0:
			unit_clicked.emit(unit_id)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_press_pos = event.position
			unit_press_started.emit(unit_id, event.position)
		elif event.position.distance_to(_press_pos) < 24.0:
			unit_clicked.emit(unit_id)


static func _get_pedestal_mesh() -> Mesh:
	if _shared_meshes.has("PEDESTAL"):
		return _shared_meshes["PEDESTAL"]
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.38
	cyl.bottom_radius = 0.44
	cyl.height = 0.12
	cyl.radial_segments = 8
	_shared_meshes["PEDESTAL"] = cyl
	return cyl


static func _get_crest_mesh() -> Mesh:
	if _shared_meshes.has("CREST"):
		return _shared_meshes["CREST"]
	var torus := TorusMesh.new()
	torus.inner_radius = 0.30
	torus.outer_radius = 0.42
	torus.rings = 12
	torus.ring_segments = 6
	_shared_meshes["CREST"] = torus
	return torus


static func _cached_box(key: String, size: Vector3) -> BoxMesh:
	if _shared_meshes.has(key):
		return _shared_meshes[key]
	var b := BoxMesh.new()
	b.size = size
	_shared_meshes[key] = b
	return b


static func _cached_prism(key: String, size: Vector3) -> PrismMesh:
	if _shared_meshes.has(key):
		return _shared_meshes[key]
	var p := PrismMesh.new()
	p.size = size
	_shared_meshes[key] = p
	return p


static func _cached_cyl(key: String, top_r: float, bot_r: float, h: float, segs: int) -> CylinderMesh:
	if _shared_meshes.has(key):
		return _shared_meshes[key]
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bot_r
	c.height = h
	c.radial_segments = segs
	_shared_meshes[key] = c
	return c


static func _cached_sphere(key: String, r: float, h: float) -> SphereMesh:
	if _shared_meshes.has(key):
		return _shared_meshes[key]
	var s := SphereMesh.new()
	s.radius = r
	s.height = h
	s.radial_segments = 10
	s.rings = 6
	_shared_meshes[key] = s
	return s


static func _cached_torus(key: String, inner_r: float, outer_r: float) -> TorusMesh:
	if _shared_meshes.has(key):
		return _shared_meshes[key]
	var t := TorusMesh.new()
	t.inner_radius = inner_r
	t.outer_radius = outer_r
	t.rings = 12
	t.ring_segments = 6
	_shared_meshes[key] = t
	return t


static func _get_mat(key: String, col: Color, rough: float, emit_energy: float) -> StandardMaterial3D:
	if _shared_mats.has(key):
		return _shared_mats[key]
	var mat := HexMeshFactory.make_standard_material(col, rough, 0.25, col, emit_energy)
	_shared_mats[key] = mat
	return mat
