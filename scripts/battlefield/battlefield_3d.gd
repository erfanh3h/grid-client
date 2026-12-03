class_name Battlefield3D
extends Node3D
## Programmatic 37-tile 3D hexagonal battlefield managing tiles, highlights, units, and pooled VFX.
## Uses HexGridUtility exclusively for axial coordinates and world projection.

signal tile_selected(coord: Vector2i)
signal unit_selected(unit_id: String)

const HEX_SIZE := 1.02
const TILE_SCENE: PackedScene = preload("res://scenes/battlefield/HexTile3D.tscn")
const UNIT_SCENE: PackedScene = preload("res://scenes/units/UnitView3D.tscn")

@onready var _tiles_root: Node3D = $TilesRoot
@onready var _units_root: Node3D = $UnitsRoot
@onready var _effect_pool: CombatEffectPool = $CombatEffectPool
@onready var _camera_rig: TacticalCamera3D = $CameraRig
@onready var _sun: DirectionalLight3D = $DirectionalLight3D

var _tiles: Dictionary = {}  # Vector2i -> HexTile3D
var _units: Dictionary = {}  # String unit_id -> UnitView3D
var _mats: Dictionary = {}


func _play_cue(cue: String) -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_cue(cue)


func _ready() -> void:
	_init_shared_materials()
	_build_37_hex_board()
	var bus := get_node_or_null("/root/EventBus")
	var cfg := get_node_or_null("/root/AppConfig")
	if bus != null:
		bus.quality_changed.connect(_on_quality_changed)
	if cfg != null and "quality_tier" in cfg:
		_on_quality_changed(cfg.quality_tier)


func _init_shared_materials() -> void:
	_mats["neutral"] = HexMeshFactory.make_standard_material(Color(0.16, 0.19, 0.26), 0.65, 0.12)
	_mats["zone_a"] = HexMeshFactory.make_standard_material(Color(0.13, 0.24, 0.39), 0.58, 0.16)
	_mats["zone_b"] = HexMeshFactory.make_standard_material(Color(0.34, 0.16, 0.21), 0.58, 0.16)
	_mats["obj_tile"] = HexMeshFactory.make_standard_material(Color(0.24, 0.22, 0.14), 0.52, 0.22)

	_mats["obj_neutral"] = HexMeshFactory.make_standard_material(Color(0.95, 0.78, 0.28), 0.3, 0.3, Color(0.9, 0.72, 0.2), 0.9)
	_mats["obj_a"] = HexMeshFactory.make_standard_material(Color(0.28, 0.72, 1.0), 0.3, 0.3, Color(0.25, 0.65, 1.0), 1.3)
	_mats["obj_b"] = HexMeshFactory.make_standard_material(Color(1.0, 0.36, 0.38), 0.3, 0.3, Color(1.0, 0.32, 0.34), 1.3)
	_mats["obj_contested"] = HexMeshFactory.make_standard_material(Color(1.0, 0.55, 0.14), 0.3, 0.3, Color(1.0, 0.5, 0.1), 1.5)

	_mats["hl_valid"] = HexMeshFactory.make_standard_material(Color(0.32, 0.80, 1.0), 0.2, 0.0, Color(0.28, 0.76, 1.0), 1.1)
	_mats["hl_select"] = HexMeshFactory.make_standard_material(Color(1.0, 0.92, 0.30), 0.2, 0.0, Color(1.0, 0.90, 0.25), 1.5)
	_mats["hl_merge"] = HexMeshFactory.make_standard_material(Color(0.25, 0.95, 0.56), 0.2, 0.0, Color(0.20, 0.92, 0.52), 1.6)
	_mats["hl_occupied"] = HexMeshFactory.make_standard_material(Color(0.65, 0.72, 0.84), 0.3, 0.0, Color(0.45, 0.55, 0.70), 0.4)


func _build_37_hex_board() -> void:
	for coord in HexGridUtility.all_coordinates():
		var tile: HexTile3D = TILE_SCENE.instantiate()
		_tiles_root.add_child(tile)
		var base_mat: StandardMaterial3D = _mats["neutral"]
		var obj_id := HexGridUtility.get_objective_id(coord)
		if not obj_id.is_empty():
			base_mat = _mats["obj_tile"]
		elif HexGridUtility.is_in_deployment_zone(coord, "A"):
			base_mat = _mats["zone_a"]
		elif HexGridUtility.is_in_deployment_zone(coord, "B"):
			base_mat = _mats["zone_b"]

		var world_pos := HexGridUtility.axial_to_world_3d(coord, HEX_SIZE, 0.0)
		tile.setup(coord, world_pos, base_mat, obj_id)
		tile.set_objective_material(_mats["obj_neutral"])
		tile.tile_clicked.connect(func(c: Vector2i) -> void: tile_selected.emit(c))
		_tiles[coord] = tile


func get_tile_count() -> int:
	return _tiles.size()


func reset_camera() -> void:
	_camera_rig.reset_view()


func sync_units(units_data: Array) -> void:
	var active_ids := {}
	for u in units_data:
		var uid := str(u["unit_id"])
		active_ids[uid] = true
		var coord := _extract_coord(u)
		var world_pos := HexGridUtility.axial_to_world_3d(coord, HEX_SIZE, 0.12)
		if _units.has(uid):
			var view: UnitView3D = _units[uid]
			view.setup_from_dict(u, world_pos)
		else:
			var view: UnitView3D = UNIT_SCENE.instantiate()
			_units_root.add_child(view)
			view.setup_from_dict(u, world_pos)
			view.unit_clicked.connect(func(clicked_id: String) -> void: unit_selected.emit(clicked_id))
			_units[uid] = view

	for existing_id in _units.keys():
		if not active_ids.has(existing_id):
			var stale: UnitView3D = _units[existing_id]
			stale.queue_free()
			_units.erase(existing_id)


func update_planning_highlights(
	legal_cells: Array,
	selected_unit_id: String,
	merge_partner_coords: Array[Vector2i],
	show_valid_zone: bool
) -> void:
	var legal_set := {}
	for c in legal_cells:
		legal_set[Vector2i(int(c["q"]), int(c["r"]))] = true

	var occupied_set := {}
	var selected_coord := Vector2i(999, 999)
	for uid in _units.keys():
		var u: UnitView3D = _units[uid]
		occupied_set[u.coord] = true
		u.set_selected(uid == selected_unit_id)
		if uid == selected_unit_id:
			selected_coord = u.coord

	for coord in _tiles.keys():
		var tile: HexTile3D = _tiles[coord]
		if coord == selected_coord:
			tile.set_highlight(true, _mats["hl_select"], true)
		elif merge_partner_coords.has(coord):
			tile.set_highlight(true, _mats["hl_merge"], true)
		elif show_valid_zone and legal_set.has(coord):
			tile.set_highlight(true, _mats["hl_valid"], false)
		elif occupied_set.has(coord):
			tile.set_highlight(true, _mats["hl_occupied"], false)
		else:
			tile.set_highlight(false)


func clear_highlights() -> void:
	for u in _units.values():
		u.set_selected(false)
	for tile in _tiles.values():
		tile.set_highlight(false)


func play_merge_fx_at(coord: Vector2i, merged_unit_id: String) -> void:
	var pos := HexGridUtility.axial_to_world_3d(coord, HEX_SIZE, 0.12)
	_effect_pool.spawn_merge_effect(pos)
	if _units.has(merged_unit_id):
		(_units[merged_unit_id] as UnitView3D).play_merge_visual()


func play_combat_event(ev: Dictionary) -> void:
	var ev_type := str(ev.get("event_type", ""))
	var payload: Dictionary = ev.get("payload", {})
	match ev_type:
		"UnitMoved":
			var uid := str(payload.get("unit_id", ""))
			if _units.has(uid):
				var to_d: Dictionary = payload["to"]
				var dest := Vector2i(int(to_d["q"]), int(to_d["r"]))
				var world_pos := HexGridUtility.axial_to_world_3d(dest, HEX_SIZE, 0.12)
				(_units[uid] as UnitView3D).move_to_world(dest, world_pos)
				_play_cue("move")
		"AttackStarted":
			var aid := str(payload.get("attacker_id", ""))
			var tid := str(payload.get("target_id", ""))
			if _units.has(aid) and _units.has(tid):
				var atk_u: UnitView3D = _units[aid]
				var trg_u: UnitView3D = _units[tid]
				atk_u.play_attack(trg_u.position)
				_effect_pool.spawn_attack_fx(atk_u.position, trg_u.position, str(payload.get("attack_type", "PHYSICAL")))
				_play_cue("attack")
		"CriticalHit":
			var tid := str(payload.get("target_id", ""))
			if _units.has(tid):
				_effect_pool.spawn_crit_burst((_units[tid] as UnitView3D).position)
				_play_cue("crit")
		"DamageApplied":
			var tid := str(payload.get("target_id", ""))
			var dmg := int(payload.get("damage", 0))
			var is_crit := bool(payload.get("is_critical", false))
			var rem_hp := int(payload.get("remaining_hp", 0))
			if _units.has(tid):
				var trg_u: UnitView3D = _units[tid]
				trg_u.apply_damage_visual(rem_hp)
				_effect_pool.spawn_damage_number(trg_u.position, dmg, is_crit)
				if not is_crit:
					_play_cue("damage")
		"UnitDied":
			var uid := str(payload.get("unit_id", ""))
			if _units.has(uid):
				(_units[uid] as UnitView3D).play_death_visual()
				_play_cue("death")
		"ObjectiveCaptured":
			var oid := str(payload.get("objective_id", ""))
			var owner := str(payload.get("owner_side", ""))
			var mat: StandardMaterial3D = _mats["obj_a"] if owner == "A" else _mats["obj_b"]
			_set_objective_ring_mat(oid, mat)
		"ObjectiveContested":
			var oid := str(payload.get("objective_id", ""))
			_set_objective_ring_mat(oid, _mats["obj_contested"])


func reset_objectives_visual() -> void:
	for tile in _tiles.values():
		if not (tile as HexTile3D).objective_id.is_empty():
			(tile as HexTile3D).set_objective_material(_mats["obj_neutral"])


func _set_objective_ring_mat(oid: String, mat: StandardMaterial3D) -> void:
	for tile in _tiles.values():
		if (tile as HexTile3D).objective_id == oid:
			(tile as HexTile3D).set_objective_material(mat)


func _extract_coord(u: Dictionary) -> Vector2i:
	if u.has("position") and u["position"] is Dictionary:
		var p: Dictionary = u["position"]
		return Vector2i(int(p["q"]), int(p["r"]))
	return Vector2i(int(u.get("q", 0)), int(u.get("r", 0)))


func _on_quality_changed(tier: int) -> void:
	if _sun == null:
		return
	_sun.shadow_enabled = tier > AppConfig.QualityTier.LOW
