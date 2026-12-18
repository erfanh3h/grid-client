class_name Battlefield3D
extends Node3D
## Programmatic 37-tile 3D hexagonal battlefield managing arena stage, tiles, highlights, merge links, units, and pooled VFX.

signal tile_selected(coord: Vector2i)
signal unit_selected(unit_id: String)
signal unit_press_started(unit_id: String, screen_pos: Vector2)
signal tile_hovered(coord: Vector2i, hovered: bool)

const HEX_SIZE := 0.80
const TILE_SCALE := 0.78
const SECTOR_GAP_X := 0.44
const SECTOR_GAP_Y := 0.38
const TILE_SCENE: PackedScene = preload("res://scenes/battlefield/HexTile3D.tscn")
const UNIT_SCENE: PackedScene = preload("res://scenes/units/UnitView3D.tscn")

@onready var _world_env: WorldEnvironment = $WorldEnvironment
@onready var _backdrop_root: Node3D = $BackdropRoot
@onready var _tiles_root: Node3D = $TilesRoot
@onready var _merge_links_root: Node3D = $MergeLinksRoot
@onready var _units_root: Node3D = $UnitsRoot
@onready var _effect_pool: CombatEffectPool = $CombatEffectPool
@onready var _camera_rig: TacticalCamera3D = $CameraRig
@onready var _sun: DirectionalLight3D = $DirectionalLight3D

var _my_side: String = "A"
var _objectives_enabled: bool = false
var _tiles: Dictionary = {}  # Vector2i -> HexTile3D
var _sector_pads: Dictionary = {}  # Vector2i(sx, sy) -> MeshInstance3D
var _units: Dictionary = {}  # String unit_id -> UnitView3D
var _mats: Dictionary = {}
var _your_zone_lbl: Label3D
var _enemy_zone_lbl: Label3D
var _merge_beam_mesh: BoxMesh
var _merge_beams: Array[MeshInstance3D] = []
var _link_pulse_phase: float = 0.0
var _env_elapsed: float = 0.0
var _env_refs: Dictionary = {}
var _drag_ghost: UnitView3D = null
var _drag_ring: MeshInstance3D = null
var _drag_label: Label3D = null
var _selected_combat_unit_id: String = ""
var _combat_range_val: int = 0


func _play_cue(cue: String) -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_cue(cue)


func _tr(key: String, fallback: String) -> String:
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_method("translate"):
		var txt := str(loc.translate(key))
		if txt != key:
			return txt
	return fallback


func _ready() -> void:
	_init_shared_materials()
	_build_arena_backdrop()
	_build_37_hex_board()
	_refresh_zone_labels()
	var bus := get_node_or_null("/root/EventBus")
	var cfg := get_node_or_null("/root/AppConfig")
	if bus != null:
		bus.quality_changed.connect(_on_quality_changed)
		bus.locale_updated.connect(func(_l: String) -> void: _refresh_zone_labels())
	if cfg != null and "quality_tier" in cfg:
		_on_quality_changed(cfg.quality_tier)


func _init_shared_materials() -> void:
	# Light, uniform carved-stone texture for all 81 hexes + full-hex player-colored unit tiles
	_mats["light_stone"] = HexMeshFactory.make_textured_tile_material(Color(0.86, 0.90, 0.95), 0.52, 0.06)
	_mats["unit_tile_yours"] = HexMeshFactory.make_textured_tile_material(Color(0.14, 0.44, 0.92), 0.40, 0.14, Color(0.08, 0.32, 0.78), 0.22)
	_mats["unit_tile_enemy"] = HexMeshFactory.make_textured_tile_material(Color(0.86, 0.18, 0.24), 0.40, 0.14, Color(0.68, 0.10, 0.16), 0.22)

	_mats["sector_pad_yours"] = HexMeshFactory.make_standard_material(Color(0.10, 0.18, 0.32), 0.62, 0.22, Color(0.12, 0.44, 0.88), 0.18)
	_mats["sector_pad_enemy"] = HexMeshFactory.make_standard_material(Color(0.28, 0.10, 0.14), 0.62, 0.22, Color(0.80, 0.20, 0.24), 0.16)
	_mats["sector_pad_common"] = HexMeshFactory.make_standard_material(Color(0.32, 0.25, 0.11), 0.50, 0.28, Color(0.88, 0.68, 0.18), 0.24)
	_mats["sector_trim_yours"] = HexMeshFactory.make_standard_material(Color(0.24, 0.76, 1.0), 0.24, 0.40, Color(0.18, 0.72, 1.0), 0.85)
	_mats["sector_trim_enemy"] = HexMeshFactory.make_standard_material(Color(0.96, 0.32, 0.36), 0.24, 0.40, Color(0.92, 0.26, 0.30), 0.80)
	_mats["sector_trim_common"] = HexMeshFactory.make_standard_material(Color(1.0, 0.84, 0.28), 0.20, 0.45, Color(1.0, 0.78, 0.22), 0.95)
	_mats["zone_strip_yours"] = HexMeshFactory.make_standard_material(Color(0.18, 0.72, 1.0), 0.25, 0.15, Color(0.16, 0.66, 1.0), 0.95)
	_mats["zone_strip_enemy"] = HexMeshFactory.make_standard_material(Color(0.96, 0.30, 0.32), 0.25, 0.15, Color(0.92, 0.26, 0.28), 0.90)

	_mats["obj_neutral"] = HexMeshFactory.make_standard_material(Color(0.98, 0.80, 0.26), 0.26, 0.25, Color(0.95, 0.74, 0.18), 1.05)
	_mats["obj_yours"] = HexMeshFactory.make_standard_material(Color(0.24, 0.78, 1.0), 0.25, 0.25, Color(0.20, 0.72, 1.0), 1.35)
	_mats["obj_enemy"] = HexMeshFactory.make_standard_material(Color(1.0, 0.34, 0.38), 0.25, 0.25, Color(1.0, 0.28, 0.32), 1.35)
	_mats["obj_contested"] = HexMeshFactory.make_standard_material(Color(1.0, 0.56, 0.14), 0.25, 0.25, Color(1.0, 0.50, 0.10), 1.55)

	_mats["hl_zone_idle"] = HexMeshFactory.make_standard_material(Color(0.24, 0.68, 1.0), 0.25, 0.0, Color(0.20, 0.64, 0.98), 0.75)
	_mats["hl_valid"] = HexMeshFactory.make_standard_material(Color(0.06, 0.72, 1.0), 0.2, 0.0, Color(0.06, 0.74, 1.0), 1.55)
	_mats["hl_select"] = HexMeshFactory.make_standard_material(Color(1.0, 0.86, 0.18), 0.2, 0.0, Color(1.0, 0.82, 0.14), 1.70)
	_mats["hl_merge"] = HexMeshFactory.make_standard_material(Color(0.14, 0.92, 0.48), 0.2, 0.0, Color(0.12, 0.90, 0.46), 1.75)
	_mats["hl_occupied"] = HexMeshFactory.make_standard_material(Color(0.54, 0.66, 0.80), 0.3, 0.0, Color(0.36, 0.48, 0.64), 0.42)
	_mats["hl_range"] = HexMeshFactory.make_standard_material(Color(1.0, 0.48, 0.06), 0.22, 0.0, Color(1.0, 0.42, 0.04), 1.55)
	_mats["merge_beam"] = HexMeshFactory.make_standard_material(Color(0.14, 0.92, 0.48), 0.2, 0.0, Color(0.12, 0.90, 0.46), 1.7)


func _build_arena_backdrop() -> void:
	var cfg := get_node_or_null("/root/AppConfig")
	var q_tier := int(cfg.quality_tier) if (cfg != null and "quality_tier" in cfg) else 1
	_env_refs = ArenaEnvironmentBuilder.build_environment(_backdrop_root, _my_side, q_tier)

	# Carved stone zone markers cleanly positioned above front & back thresholds
	_your_zone_lbl = Label3D.new()
	_your_zone_lbl.position = Vector3(0.35, 0.48, 6.26)
	_your_zone_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_your_zone_lbl.no_depth_test = true
	_your_zone_lbl.render_priority = 4
	_your_zone_lbl.pixel_size = 0.009
	_your_zone_lbl.font_size = 30
	_your_zone_lbl.outline_size = 8
	_your_zone_lbl.modulate = Color(0.52, 0.92, 1.0)
	_backdrop_root.add_child(_your_zone_lbl)

	_enemy_zone_lbl = Label3D.new()
	_enemy_zone_lbl.position = Vector3(0.35, 0.92, -6.95)
	_enemy_zone_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_enemy_zone_lbl.no_depth_test = true
	_enemy_zone_lbl.render_priority = 4
	_enemy_zone_lbl.pixel_size = 0.0085
	_enemy_zone_lbl.font_size = 28
	_enemy_zone_lbl.outline_size = 8
	_enemy_zone_lbl.modulate = Color(1.0, 0.52, 0.52)
	_backdrop_root.add_child(_enemy_zone_lbl)

	_merge_beam_mesh = BoxMesh.new()
	_merge_beam_mesh.size = Vector3(0.14, 0.08, 1.0)
	_build_sector_bases()


func _build_sector_bases() -> void:
	# Dedicated carved 3x3 sector plinths with crisp inlaid metallic trim borders
	for sx in 3:
		for sy in 3:
			var sec := Vector2i(sx, sy)
			var min_x := 999.0
			var max_x := -999.0
			var min_z := 999.0
			var max_z := -999.0
			var center_sum := Vector3.ZERO
			var count := 0
			for dx in 3:
				for dy in 3:
					var col := sx * 3 - 4 + dx
					var row := sy * 3 - 4 + dy
					var coord := HexGridUtility.from_offset(col, row)
					var wp := coord_to_world_3d(coord, 0.0)
					min_x = minf(min_x, wp.x)
					max_x = maxf(max_x, wp.x)
					min_z = minf(min_z, wp.z)
					max_z = maxf(max_z, wp.z)
					center_sum += wp
					count += 1
			var pad_w := (max_x - min_x) + 1.06
			var pad_d := (max_z - min_z) + 1.06
			var pad_center := Vector3(center_sum.x / float(count), -0.10, center_sum.z / float(count))

			var rim_mesh := BoxMesh.new()
			rim_mesh.size = Vector3(pad_w + 0.09, 0.08, pad_d + 0.09)
			var rim := MeshInstance3D.new()
			rim.mesh = rim_mesh
			rim.position = pad_center + Vector3(0.0, -0.025, 0.0)
			rim.material_override = _sector_trim_material(sec)
			rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_backdrop_root.add_child(rim)

			var pad_mesh := BoxMesh.new()
			pad_mesh.size = Vector3(pad_w, 0.11, pad_d)
			var pad := MeshInstance3D.new()
			pad.mesh = pad_mesh
			pad.position = pad_center
			pad.material_override = _sector_pad_material(sec)
			pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_backdrop_root.add_child(pad)
			_sector_pads[sec] = {"pad": pad, "rim": rim}


func _sector_pad_material(sec: Vector2i) -> StandardMaterial3D:
	if sec == Vector2i(1, 1):
		return _mats["sector_pad_common"]
	var sec_owner := "A" if ((sec.x == 0 or sec.x == 2) and (sec.y == 0 or sec.y == 2)) else "B"
	return _mats["sector_pad_yours"] if sec_owner == _my_side else _mats["sector_pad_enemy"]


func _sector_trim_material(sec: Vector2i) -> StandardMaterial3D:
	if sec == Vector2i(1, 1):
		return _mats["sector_trim_common"]
	var sec_owner := "A" if ((sec.x == 0 or sec.x == 2) and (sec.y == 0 or sec.y == 2)) else "B"
	return _mats["sector_trim_yours"] if sec_owner == _my_side else _mats["sector_trim_enemy"]


func _refresh_zone_labels() -> void:
	if _your_zone_lbl != null:
		_your_zone_lbl.text = "%s  •  %s" % [
			_tr("ZONE_YOURS", "YOUR ZONE"),
			_tr("ZONE_COMMON", "COMMON 3x3"),
		]
	if _enemy_zone_lbl != null:
		_enemy_zone_lbl.text = _tr("ZONE_ENEMY", "ENEMY ZONE")


func coord_to_world_3d(coord: Vector2i, y: float = 0.0) -> Vector3:
	var p := HexGridUtility.axial_to_world_3d(coord, HEX_SIZE, y)
	var sec := HexGridUtility.get_sector_coords(coord)
	p.x += float(sec.x - 1) * SECTOR_GAP_X
	p.z += float(sec.y - 1) * SECTOR_GAP_Y
	return p


func world_3d_to_coord(world_pos: Vector3) -> Vector2i:
	var best := Vector2i(999, 999)
	var best_d2 := (HEX_SIZE * 0.98) * (HEX_SIZE * 0.98)
	var p2 := Vector2(world_pos.x, world_pos.z)
	for c in HexGridUtility.all_coordinates():
		var wp := coord_to_world_3d(c, 0.0)
		var d2 := p2.distance_squared_to(Vector2(wp.x, wp.z))
		if d2 <= best_d2:
			best_d2 = d2
			best = c
	return best


func screen_pos_to_coord(screen_pos: Vector2) -> Vector2i:
	var vp := get_viewport()
	if vp == null:
		return Vector2i(999, 999)
	var cam := vp.get_camera_3d()
	if cam == null:
		return Vector2i(999, 999)
	var origin := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	var board_plane := Plane(Vector3.UP, 0.14)
	var hit: Variant = board_plane.intersects_ray(origin, dir)
	if hit is Vector3:
		return world_3d_to_coord(hit as Vector3)
	return Vector2i(999, 999)


func set_player_side(side: String) -> void:
	var normalized := "B" if side == "B" else "A"
	if normalized == _my_side and not _tiles.is_empty():
		return
	_my_side = normalized
	_refresh_tile_layout_and_materials()


func _refresh_tile_layout_and_materials() -> void:
	for coord in _tiles.keys():
		var tile: HexTile3D = _tiles[coord]
		tile.position = coord_to_world_3d(coord, 0.0)
		tile.set_base_material(_base_material_for_coord(coord))
	for sec in _sector_pads.keys():
		var entry: Dictionary = _sector_pads[sec]
		(entry["pad"] as MeshInstance3D).material_override = _sector_pad_material(sec)
		(entry["rim"] as MeshInstance3D).material_override = _sector_trim_material(sec)
	ArenaEnvironmentBuilder.update_team_banners(_env_refs, _my_side)


func _base_material_for_coord(_coord: Vector2i) -> StandardMaterial3D:
	return _mats["light_stone"]


func set_objectives_enabled(enabled: bool) -> void:
	if _objectives_enabled == enabled:
		return
	_objectives_enabled = enabled
	for coord in _tiles.keys():
		var tile: HexTile3D = _tiles[coord]
		tile.set_objective_visible(enabled)
		tile.set_base_material(_base_material_for_coord(coord))


func _build_37_hex_board() -> void:
	for coord in HexGridUtility.all_coordinates():
		var tile: HexTile3D = TILE_SCENE.instantiate()
		_tiles_root.add_child(tile)
		tile.scale = Vector3(TILE_SCALE, 1.0, TILE_SCALE)
		var base_mat := _base_material_for_coord(coord)
		var obj_id := HexGridUtility.get_objective_id(coord)
		var world_pos := coord_to_world_3d(coord, 0.0)
		tile.setup(coord, world_pos, base_mat, obj_id)
		tile.set_objective_material(_mats["obj_neutral"])
		tile.set_objective_visible(_objectives_enabled)
		tile.tile_clicked.connect(func(c: Vector2i) -> void: tile_selected.emit(c))
		tile.tile_hovered.connect(func(c: Vector2i, h: bool) -> void: tile_hovered.emit(c, h))
		_tiles[coord] = tile


func get_tile_count() -> int:
	return _tiles.size()


func reset_camera() -> void:
	_camera_rig.reset_view()


func zoom_in() -> void:
	_camera_rig.zoom_by(0.86)


func zoom_out() -> void:
	_camera_rig.zoom_by(1.16)


func get_zoom_percent() -> int:
	return _camera_rig.get_zoom_percent()


func get_unit_state(unit_id: String) -> Dictionary:
	if _units.has(unit_id):
		return (_units[unit_id] as UnitView3D).unit_data
	return {}


func set_range_preview(origin: Vector2i, range_val: int, selected_unit_id: String = "") -> void:
	_selected_combat_unit_id = selected_unit_id
	_combat_range_val = range_val
	for uid in _units.keys():
		(_units[uid] as UnitView3D).set_selected(uid == selected_unit_id)
	for coord in _tiles.keys():
		var tile: HexTile3D = _tiles[coord]
		var in_range: bool = (
			range_val > 0
			and origin.x < 900
			and coord != origin
			and HexGridUtility.distance(origin, coord) <= range_val
		)
		tile.set_range_highlight(in_range, _mats["hl_range"])
		if coord == origin and range_val > 0:
			tile.set_highlight(true, _mats["hl_select"], true)
		else:
			tile.set_highlight(false)


func sync_units(units_data: Array) -> void:
	var active_ids := {}
	var occupied_coords := {}
	for u in units_data:
		var uid := str(u["unit_id"])
		active_ids[uid] = true
		var coord := _extract_coord(u)
		var alive := bool(u.get("alive", true))
		if alive:
			occupied_coords[coord] = true
		var world_pos := coord_to_world_3d(coord, 0.14)
		var is_friendly := (str(u.get("owner_side", "A")) == _my_side)
		if _units.has(uid):
			var view: UnitView3D = _units[uid]
			view.scale = Vector3.ONE * 1.10
			view.setup_from_dict(u, world_pos, is_friendly)
		else:
			var view: UnitView3D = UNIT_SCENE.instantiate()
			view.scale = Vector3.ONE * 1.10
			_units_root.add_child(view)
			view.setup_from_dict(u, world_pos, is_friendly)
			view.unit_clicked.connect(func(clicked_id: String) -> void: unit_selected.emit(clicked_id))
			view.unit_press_started.connect(func(pressed_id: String, spos: Vector2) -> void:
				unit_press_started.emit(pressed_id, spos)
			)
			_units[uid] = view

	for existing_id in _units.keys():
		if not active_ids.has(existing_id):
			var stale: UnitView3D = _units[existing_id]
			stale.queue_free()
			_units.erase(existing_id)

	_refresh_tile_occupancy()


func update_planning_highlights(
	legal_cells: Array,
	selected_unit_id: String,
	merge_partner_coords: Array[Vector2i],
	show_valid_zone: bool,
	show_zone_idle: bool = false,
	all_mergeable_coords: Array[Vector2i] = [],
	mergeable_pairs: Array = [],
	preview_range_origin: Vector2i = Vector2i(999, 999),
	preview_range: int = 0,
	stack_upgrade_coords: Array[Vector2i] = []
) -> void:
	var legal_set := {}
	for c in legal_cells:
		legal_set[Vector2i(int(c["q"]), int(c["r"]))] = true

	var auto_merge_set := {}
	for mc in all_mergeable_coords:
		auto_merge_set[mc] = true

	var stack_set := {}
	for sc in stack_upgrade_coords:
		stack_set[sc] = true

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
		elif stack_set.has(coord):
			tile.set_highlight(true, _mats["hl_select"], true)
		elif merge_partner_coords.has(coord):
			tile.set_highlight(true, _mats["hl_merge"], true)
		elif auto_merge_set.has(coord) and selected_unit_id.is_empty() and stack_set.is_empty():
			tile.set_highlight(true, _mats["hl_merge"], true)
		elif show_valid_zone and legal_set.has(coord):
			tile.set_highlight(true, _mats["hl_valid"], true)
		elif show_zone_idle and legal_set.has(coord):
			tile.set_highlight(true, _mats["hl_zone_idle"], false)
		else:
			tile.set_highlight(false)

		var in_range: bool = (
			preview_range > 0
			and preview_range_origin.x < 900
			and coord != preview_range_origin
			and HexGridUtility.distance(preview_range_origin, coord) <= preview_range
		)
		tile.set_range_highlight(in_range, _mats["hl_range"])

	_update_merge_beams(mergeable_pairs)


func _update_merge_beams(mergeable_pairs: Array) -> void:
	for b in _merge_beams:
		b.visible = false

	var idx := 0
	for pair in mergeable_pairs:
		if not (pair is Array) or pair.size() < 2:
			continue
		var id_a := str(pair[0])
		var id_b := str(pair[1])
		if not _units.has(id_a) or not _units.has(id_b):
			continue
		var pos_a: Vector3 = (_units[id_a] as UnitView3D).position + Vector3(0.0, 0.38, 0.0)
		var pos_b: Vector3 = (_units[id_b] as UnitView3D).position + Vector3(0.0, 0.38, 0.0)
		var beam: MeshInstance3D
		if idx < _merge_beams.size():
			beam = _merge_beams[idx]
		else:
			beam = MeshInstance3D.new()
			beam.mesh = _merge_beam_mesh
			beam.material_override = _mats["merge_beam"]
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_merge_links_root.add_child(beam)
			_merge_beams.append(beam)

		var mid := (pos_a + pos_b) * 0.5
		var span := pos_a.distance_to(pos_b)
		beam.position = mid
		beam.scale = Vector3(1.0, 1.0, maxf(0.1, span * 0.85))
		beam.visible = true
		if span > 0.01 and beam.is_inside_tree():
			beam.look_at(beam.to_global(pos_b - pos_a), Vector3.UP)
		idx += 1


func _process(delta: float) -> void:
	_env_elapsed += delta
	_link_pulse_phase += delta * 5.0
	var pulse := 0.85 + 0.25 * sin(_link_pulse_phase)
	for b in _merge_beams:
		if b.visible:
			b.scale.x = pulse
			b.scale.y = pulse
	ArenaEnvironmentBuilder.animate_environment(_env_refs, _env_elapsed, delta)


func set_unit_dimmed(unit_id: String, dimmed: bool) -> void:
	if _units.has(unit_id):
		(_units[unit_id] as UnitView3D).set_dimmed(dimmed)


func _ensure_drag_preview_nodes() -> void:
	if _drag_ghost == null:
		_drag_ghost = UNIT_SCENE.instantiate()
		add_child(_drag_ghost)
		_drag_ghost.set_ghost_mode(true)
		_drag_ghost.visible = false
	if _drag_ring == null:
		_drag_ring = MeshInstance3D.new()
		_drag_ring.mesh = HexMeshFactory.get_ring_mesh(0.68, 0.90, 0.03)
		_drag_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_drag_ring.visible = false
		add_child(_drag_ring)
	if _drag_label == null:
		_drag_label = Label3D.new()
		_drag_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_drag_label.pixel_size = 0.011
		_drag_label.font_size = 36
		_drag_label.outline_size = 8
		_drag_label.visible = false
		add_child(_drag_label)


func show_drag_preview(
	coord: Vector2i,
	unit_type: String,
	tier: int,
	preview_mode: String,
	status_text: String = ""
) -> void:
	if not HexGridUtility.is_valid(coord):
		hide_drag_preview()
		return
	_ensure_drag_preview_nodes()
	var world_pos := coord_to_world_3d(coord, 0.24)
	_drag_ghost.setup_from_dict({
		"unit_id": "__drag_ghost__",
		"owner_side": _my_side,
		"unit_type": unit_type,
		"tier": tier,
		"specialization": "NONE",
		"q": coord.x,
		"r": coord.y,
		"max_hp": 100,
		"current_hp": 100,
		"alive": true,
	}, world_pos, true)
	_drag_ghost.set_ghost_mode(true)
	_drag_ghost.visible = true

	var mat_key := "hl_valid"
	var lbl_col := Color(0.35, 0.92, 1.0)
	match preview_mode:
		"STACK":
			mat_key = "hl_select"
			lbl_col = Color(1.0, 0.90, 0.24)
		"SWAP":
			mat_key = "hl_merge"
			lbl_col = Color(0.35, 0.96, 0.68)
		"INVALID":
			mat_key = "zone_strip_enemy"
			lbl_col = Color(1.0, 0.42, 0.42)
		_:
			mat_key = "hl_valid"
			lbl_col = Color(0.35, 0.92, 1.0)

	_drag_ring.position = coord_to_world_3d(coord, 0.16)
	_drag_ring.material_override = _mats[mat_key]
	_drag_ring.visible = true

	if not status_text.is_empty():
		_drag_label.text = status_text
		_drag_label.modulate = lbl_col
		_drag_label.position = world_pos + Vector3(0.0, 1.48, 0.0)
		_drag_label.visible = true
	else:
		_drag_label.visible = false


func hide_drag_preview() -> void:
	if _drag_ghost != null:
		_drag_ghost.visible = false
	if _drag_ring != null:
		_drag_ring.visible = false
	if _drag_label != null:
		_drag_label.visible = false


func clear_highlights() -> void:
	hide_drag_preview()
	for u in _units.values():
		u.set_selected(false)
	for tile in _tiles.values():
		(tile as HexTile3D).set_highlight(false)
		(tile as HexTile3D).set_range_highlight(false)
	for b in _merge_beams:
		b.visible = false


func play_merge_fx_at(coord: Vector2i, merged_unit_id: String) -> void:
	var pos := coord_to_world_3d(coord, 0.14)
	_effect_pool.spawn_merge_effect(pos)
	_camera_rig.add_shake(0.28)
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
				var world_pos := coord_to_world_3d(dest, 0.14)
				(_units[uid] as UnitView3D).move_to_world(dest, world_pos)
				if uid == _selected_combat_unit_id and _combat_range_val > 0:
					set_range_preview(dest, _combat_range_val, uid)
				_refresh_tile_occupancy()
				_play_cue("move")
		"AttackStarted":
			var aid := str(payload.get("attacker_id", ""))
			var tid := str(payload.get("target_id", ""))
			if _units.has(aid) and _units.has(tid):
				var atk_u: UnitView3D = _units[aid]
				var trg_u: UnitView3D = _units[tid]
				if payload.has("attacker_energy"):
					atk_u.set_energy_visual(int(payload.get("attacker_energy", 0)), int(payload.get("attacker_max_energy", -1)))
				atk_u.play_attack(trg_u.position)
				var atk_utype := str(atk_u.unit_data.get("unit_type", "GUARDIAN")).to_upper()
				_effect_pool.spawn_unit_attack_fx(atk_u.position, trg_u.position, atk_utype, str(payload.get("attack_type", "PHYSICAL")))
				_play_cue("attack_" + atk_utype.to_lower() if atk_utype in ["GUARDIAN", "RUNNER", "RANGER", "ARTILLERY", "RELAY", "DISRUPTOR"] else "attack")
		"SkillCast":
			var uid := str(payload.get("unit_id", ""))
			var tid := str(payload.get("target_id", ""))
			var sname := str(payload.get("skill_name", ""))
			if _units.has(uid):
				var caster_u: UnitView3D = _units[uid]
				var caster_side := str(caster_u.unit_data.get("owner_side", ""))
				var is_friendly := (caster_side == _my_side)
				caster_u.set_energy_visual(int(payload.get("energy", 0)), int(payload.get("max_energy", -1)))
				var shield_val := int(payload.get("shield_hp", -1))
				if shield_val >= 0:
					caster_u.set_shield_visual(shield_val)
				var trg_u: UnitView3D = _units[tid] if _units.has(tid) else null
				caster_u.play_skill_cast_visual(trg_u.position if (trg_u != null and tid != uid) else Vector3.INF)
				_effect_pool.spawn_skill_callout(caster_u.position, _skill_callout_label(sname), is_friendly)
				if trg_u != null and tid != uid:
					_effect_pool.spawn_attack_fx(caster_u.position, trg_u.position, "MAGICAL")
				_camera_rig.add_shake(0.18)
				_play_cue("crit")
		"CriticalHit":
			var tid := str(payload.get("target_id", ""))
			if _units.has(tid):
				_effect_pool.spawn_crit_burst((_units[tid] as UnitView3D).position)
				_camera_rig.add_shake(0.22)
				_play_cue("crit")
		"DamageApplied":
			var tid := str(payload.get("target_id", ""))
			var dmg := int(payload.get("damage", 0))
			var is_crit := bool(payload.get("is_critical", false))
			var rem_hp := int(payload.get("remaining_hp", 0))
			var shield_hp := int(payload.get("shield_hp", -1))
			if _units.has(tid):
				var trg_u: UnitView3D = _units[tid]
				trg_u.apply_damage_visual(rem_hp, shield_hp)
				if payload.has("target_energy"):
					trg_u.set_energy_visual(int(payload.get("target_energy", 0)), int(payload.get("target_max_energy", -1)))
				_effect_pool.spawn_damage_number(trg_u.position, dmg, is_crit)
				if not is_crit:
					_play_cue("damage")
		"UnitHealed":
			var tid := str(payload.get("target_id", ""))
			var heal_amt := int(payload.get("amount", 0))
			var rem_hp := int(payload.get("remaining_hp", 0))
			if _units.has(tid):
				var trg_u: UnitView3D = _units[tid]
				trg_u.apply_heal_visual(rem_hp)
				_effect_pool.spawn_heal_number(trg_u.position, heal_amt)
				_play_cue("merge")
		"UnitDied":
			var uid := str(payload.get("unit_id", ""))
			if _units.has(uid):
				var u: UnitView3D = _units[uid]
				if uid == _selected_combat_unit_id:
					set_range_preview(Vector2i(999, 999), 0, "")
				_effect_pool.spawn_death_burst(u.position)
				_camera_rig.add_shake(0.32)
				u.play_death_visual()
				_refresh_tile_occupancy()
				_play_cue("death")
		"ObjectiveCaptured":
			var oid := str(payload.get("objective_id", ""))
			var owner := str(payload.get("owner_side", ""))
			var is_yours := (owner == _my_side)
			var mat: StandardMaterial3D = _mats["obj_yours"] if is_yours else _mats["obj_enemy"]
			_set_objective_ring_mat(oid, mat)
			var opos := _objective_world_pos(oid)
			if opos != Vector3.INF:
				_effect_pool.spawn_objective_pulse(opos, is_yours)
		"ObjectiveContested":
			var oid := str(payload.get("objective_id", ""))
			_set_objective_ring_mat(oid, _mats["obj_contested"])


func _skill_callout_label(skill_name: String) -> String:
	var fallbacks := {
		"AEGIS_BULWARK": "AEGIS SHIELD!",
		"SHADOW_DASH": "SHADOW DASH!",
		"TWIN_VOLLEY": "TWIN VOLLEY!",
		"SIEGE_BARRAGE": "SIEGE BARRAGE!",
		"SOLAR_PULSE": "SOLAR PULSE!",
		"STASIS_NOVA": "STASIS NOVA!",
	}
	var key := "SKILL_" + skill_name
	return _tr(key, str(fallbacks.get(skill_name, skill_name.replace("_", " "))))


func _refresh_tile_occupancy() -> void:
	var occ_side := {}
	for u in _units.values():
		var uv := u as UnitView3D
		if uv.visible:
			occ_side[uv.coord] = (str(uv.unit_data.get("owner_side", "A")) == _my_side)
	for coord in _tiles.keys():
		var tile: HexTile3D = _tiles[coord]
		var has_u := occ_side.has(coord)
		tile.set_occupied(has_u)
		if has_u:
			tile.set_base_material(_mats["unit_tile_yours"] if bool(occ_side[coord]) else _mats["unit_tile_enemy"])
		else:
			tile.set_base_material(_base_material_for_coord(coord))


func _objective_world_pos(oid: String) -> Vector3:
	for tile in _tiles.values():
		var t := tile as HexTile3D
		if t.objective_id == oid:
			return t.position
	return Vector3.INF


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
	if _sun != null:
		_sun.shadow_enabled = tier > AppConfig.QualityTier.LOW
	if _world_env != null and _world_env.environment != null:
		_world_env.environment.glow_enabled = tier > AppConfig.QualityTier.LOW
