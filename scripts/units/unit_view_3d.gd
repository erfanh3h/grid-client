class_name UnitView3D
extends Node3D
## Reusable 3D tactical unit presenter rendering articulated HeroModelFactory rigs, team rings, and HealthBar3D.

signal unit_clicked(unit_id: String)
signal unit_press_started(unit_id: String, screen_pos: Vector2)

@onready var _visual_root: Node3D = $VisualRoot
@onready var _pedestal_mesh: MeshInstance3D = $VisualRoot/PedestalMesh
@onready var _model_mount: Node3D = $VisualRoot/ModelMount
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
var _rig_key: String = ""
var _rig_node: Node3D = null
var _rig_refs: Dictionary = {}
var _is_ghost: bool = false

static var _shared_mats: Dictionary = {}


func _ready() -> void:
	_pick_area.input_event.connect(_on_pick_input_event)
	_selection_ring.mesh = HexMeshFactory.get_ring_mesh(0.52, 0.65, 0.025)
	_selection_ring.material_override = _get_mat("select", Color(1.0, 0.92, 0.28, 1.0), 0.2, 1.35)
	_selection_ring.visible = false

	_team_base_ring.mesh = HexMeshFactory.get_ring_mesh(0.40, 0.51, 0.02)
	_team_base_ring.visible = false
	_pedestal_mesh.mesh = HeroModelFactory.get_pedestal_mesh()
	_pedestal_mesh.visible = false
	_model_mount.position.y = 0.0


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
	var utype := str(data.get("unit_type", "GUARDIAN")).to_upper()
	var tier := int(data.get("tier", 1))
	var spec := str(data.get("specialization", "NONE"))
	var max_hp := int(data.get("max_hp", 100))
	var cur_hp := int(data.get("current_hp", max_hp))
	var energy := int(data.get("energy", 0))
	var max_energy := int(data.get("max_energy", 0))
	var shield_hp := int(data.get("shield_hp", 0))

	# Face toward opponent across the board (-Z is forward in Godot)
	_animator.set_default_yaw(0.0 if is_friendly else PI)
	_apply_archetype_visuals(utype, side, tier, spec, is_friendly)
	_health_bar.position.y = 1.82 if tier >= 3 else (1.72 if tier == 2 else 1.62)
	_health_bar.configure(max_hp, cur_hp, side, tier, spec, is_friendly, energy, max_energy, shield_hp)


func _apply_archetype_visuals(
	utype: String,
	_side: String,
	tier: int,
	spec: String,
	is_friendly: bool
) -> void:
	var team_key := "ally" if is_friendly else "enemy"
	var trim_col := Color(0.32, 0.86, 1.0) if is_friendly else Color(1.0, 0.48, 0.24)
	var ped_col := Color(0.24, 0.29, 0.38) if is_friendly else Color(0.34, 0.20, 0.22)
	if tier >= 3:
		ped_col = Color(0.68, 0.54, 0.22)
	elif tier == 2:
		ped_col = Color(0.36, 0.42, 0.54) if is_friendly else Color(0.46, 0.24, 0.26)

	_pedestal_mesh.material_override = _get_mat("ped_%s_t%d" % [team_key, tier], ped_col, 0.42, 0.14)
	_team_base_ring.material_override = _get_mat("base_%s" % team_key, trim_col, 0.22, 1.05)

	var new_rig_key := "%s_%s_t%d_%s" % [utype, team_key, tier, spec]
	if new_rig_key != _rig_key or _rig_node == null:
		_rig_key = new_rig_key
		if _rig_node != null:
			_rig_node.queue_free()
			_rig_node = null
		_rig_refs = HeroModelFactory.build_hero_rig(utype, tier, spec, is_friendly)
		_rig_node = _rig_refs["rig"] as Node3D
		_model_mount.add_child(_rig_node)
		_animator.bind_rig(_rig_refs, utype)
		if _is_ghost:
			_apply_ghost_materials()

	# Aura ring for Guardian (-10% dmg aura) & Relay (+10% atk speed aura)
	if utype == "GUARDIAN":
		_aura_ring.mesh = HexMeshFactory.get_ring_mesh(0.66, 0.74, 0.015)
		_aura_ring.material_override = _get_mat("aura_guard", Color(0.28, 0.78, 1.0), 0.2, 0.85)
		_aura_ring.visible = not _is_ghost
	elif utype == "RELAY":
		_aura_ring.mesh = HexMeshFactory.get_ring_mesh(0.66, 0.74, 0.015)
		_aura_ring.material_override = _get_mat("aura_relay", Color(0.95, 0.78, 0.26), 0.2, 0.85)
		_aura_ring.visible = not _is_ghost
	else:
		_aura_ring.visible = false

	_animator.set_base_scale(1.16 if tier >= 3 else (1.08 if tier == 2 else 1.0))


func set_selected(selected: bool) -> void:
	_selection_ring.visible = selected


func set_pickable(enabled: bool) -> void:
	if _pick_area != null:
		_pick_area.input_ray_pickable = enabled
		_pick_area.monitoring = enabled
		_pick_area.monitorable = enabled


func set_ghost_mode(enabled: bool) -> void:
	_is_ghost = enabled
	set_pickable(not enabled)
	if _health_bar != null:
		_health_bar.visible = not enabled
	if _aura_ring != null and enabled:
		_aura_ring.visible = false
	if _team_base_ring != null and enabled:
		_team_base_ring.visible = false
	if enabled:
		_apply_ghost_materials()


func _apply_ghost_materials() -> void:
	var ghost_mat := _get_mat("ghost_holo", Color(0.32, 0.92, 1.0, 0.62), 0.2, 0.95)
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for m in _rig_refs.get("flash_meshes", []):
		if m is MeshInstance3D:
			(m as MeshInstance3D).material_override = ghost_mat
			(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _pedestal_mesh != null:
		_pedestal_mesh.material_override = ghost_mat


func set_dimmed(dimmed: bool) -> void:
	if dimmed:
		_animator.set_base_scale(0.68)
	else:
		var tier := int(unit_data.get("tier", 1))
		_animator.set_base_scale(1.16 if tier >= 3 else (1.08 if tier == 2 else 1.0))


func move_to_world(new_coord: Vector2i, world_pos: Vector3) -> void:
	coord = new_coord
	_animator.play_move(world_pos, 0.24)


func play_attack(target_world_pos: Vector3) -> void:
	var ut := str(unit_data.get("unit_type", "")).to_upper()
	var is_melee := ut in ["GUARDIAN", "RUNNER"]
	var dist := Vector3(position.x, 0.0, position.z).distance_to(
		Vector3(target_world_pos.x, 0.0, target_world_pos.z)
	)
	var lunge := clampf(dist * 0.55, 0.38, 1.55) if is_melee else 0.16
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


func play_skill_cast_visual(target_world_pos: Vector3 = Vector3.INF) -> void:
	_health_bar.set_energy(0)
	_animator.play_skill_cast(target_world_pos)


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


static func _get_mat(key: String, col: Color, rough: float, emit_energy: float) -> StandardMaterial3D:
	if _shared_mats.has(key):
		return _shared_mats[key]
	var mat := HexMeshFactory.make_standard_material(col, rough, 0.35, col, emit_energy)
	_shared_mats[key] = mat
	return mat
