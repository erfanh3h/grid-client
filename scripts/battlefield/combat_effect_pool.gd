class_name CombatEffectPool
extends Node3D
## Object-pooled 3D visual effects: DamageNumber, CombatEffect projectiles, and MergeEffect bursts.
## Eliminates runtime scene instantiation spikes on mobile devices.

const DMG_POOL_SIZE := 16
const FX_POOL_SIZE := 16
const MERGE_POOL_SIZE := 4

var _dmg_pool: Array[Dictionary] = []
var _fx_pool: Array[Dictionary] = []
var _merge_pool: Array[Dictionary] = []

var _proj_mesh: SphereMesh
var _ring_mesh: ArrayMesh
var _mat_phys: StandardMaterial3D
var _mat_mag: StandardMaterial3D
var _mat_crit: StandardMaterial3D
var _mat_merge: StandardMaterial3D


func _ready() -> void:
	_proj_mesh = SphereMesh.new()
	_proj_mesh.radius = 0.14
	_proj_mesh.height = 0.28
	_proj_mesh.radial_segments = 8
	_proj_mesh.rings = 4

	_ring_mesh = HexMeshFactory.get_ring_mesh(0.45, 0.78, 0.06)
	_mat_phys = HexMeshFactory.make_standard_material(Color(1.0, 0.85, 0.35), 0.3, 0.0, Color(1.0, 0.8, 0.2), 1.4)
	_mat_mag = HexMeshFactory.make_standard_material(Color(0.65, 0.45, 1.0), 0.3, 0.0, Color(0.6, 0.35, 1.0), 1.6)
	_mat_crit = HexMeshFactory.make_standard_material(Color(1.0, 0.92, 0.2), 0.2, 0.0, Color(1.0, 0.85, 0.1), 2.2)
	_mat_merge = HexMeshFactory.make_standard_material(Color(0.35, 0.95, 0.72), 0.2, 0.0, Color(0.3, 0.9, 0.65), 1.8)

	for _i in DMG_POOL_SIZE:
		var lbl := Label3D.new()
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.pixel_size = 0.011
		lbl.font_size = 38
		lbl.outline_size = 8
		lbl.visible = false
		add_child(lbl)
		_dmg_pool.append({"node": lbl, "active": false, "ttl": 0.0, "max_ttl": 0.8})

	for _i in FX_POOL_SIZE:
		var mesh_inst := MeshInstance3D.new()
		mesh_inst.mesh = _proj_mesh
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_inst.visible = false
		add_child(mesh_inst)
		_fx_pool.append({
			"node": mesh_inst,
			"active": false,
			"ttl": 0.0,
			"max_ttl": 0.22,
			"from": Vector3.ZERO,
			"to": Vector3.ZERO,
		})

	for _i in MERGE_POOL_SIZE:
		var ring := MeshInstance3D.new()
		ring.mesh = _ring_mesh
		ring.material_override = _mat_merge
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visible = false
		add_child(ring)
		_merge_pool.append({"node": ring, "active": false, "ttl": 0.0, "max_ttl": 0.45})


func spawn_damage_number(world_pos: Vector3, amount: int, is_critical: bool) -> void:
	for entry in _dmg_pool:
		if not bool(entry["active"]):
			var lbl: Label3D = entry["node"]
			lbl.text = ("CRIT -%d!" % amount) if is_critical else ("-%d" % amount)
			lbl.modulate = Color(1.0, 0.90, 0.20, 1.0) if is_critical else Color(1.0, 0.38, 0.38, 1.0)
			lbl.scale = Vector3.ONE * (1.35 if is_critical else 1.0)
			lbl.position = world_pos + Vector3(0.0, 1.55, 0.0)
			lbl.visible = true
			entry["active"] = true
			entry["ttl"] = 0.80
			entry["max_ttl"] = 0.80
			return


func spawn_attack_fx(from_pos: Vector3, to_pos: Vector3, attack_type: String) -> void:
	for entry in _fx_pool:
		if not bool(entry["active"]):
			var m: MeshInstance3D = entry["node"]
			m.material_override = _mat_mag if attack_type == "MAGICAL" else _mat_phys
			m.position = from_pos + Vector3(0.0, 0.65, 0.0)
			m.scale = Vector3.ONE
			m.visible = true
			entry["active"] = true
			entry["from"] = from_pos + Vector3(0.0, 0.65, 0.0)
			entry["to"] = to_pos + Vector3(0.0, 0.65, 0.0)
			entry["ttl"] = 0.22
			entry["max_ttl"] = 0.22
			return


func spawn_crit_burst(world_pos: Vector3) -> void:
	for entry in _fx_pool:
		if not bool(entry["active"]):
			var m: MeshInstance3D = entry["node"]
			m.material_override = _mat_crit
			m.position = world_pos + Vector3(0.0, 0.75, 0.0)
			m.scale = Vector3.ONE * 1.9
			m.visible = true
			entry["active"] = true
			entry["from"] = m.position
			entry["to"] = m.position
			entry["ttl"] = 0.26
			entry["max_ttl"] = 0.26
			return


func spawn_merge_effect(world_pos: Vector3) -> void:
	for entry in _merge_pool:
		if not bool(entry["active"]):
			var ring: MeshInstance3D = entry["node"]
			ring.position = world_pos + Vector3(0.0, 0.25, 0.0)
			ring.scale = Vector3.ONE * 0.6
			ring.visible = true
			entry["active"] = true
			entry["ttl"] = 0.45
			entry["max_ttl"] = 0.45
			return


func _process(delta: float) -> void:
	for entry in _dmg_pool:
		if bool(entry["active"]):
			entry["ttl"] = float(entry["ttl"]) - delta
			var lbl: Label3D = entry["node"]
			lbl.position.y += delta * 1.15
			var ratio := clampf(float(entry["ttl"]) / float(entry["max_ttl"]), 0.0, 1.0)
			lbl.modulate.a = ratio
			if float(entry["ttl"]) <= 0.0:
				lbl.visible = false
				entry["active"] = false

	for entry in _fx_pool:
		if bool(entry["active"]):
			entry["ttl"] = float(entry["ttl"]) - delta
			var ratio := 1.0 - clampf(float(entry["ttl"]) / float(entry["max_ttl"]), 0.0, 1.0)
			var m: MeshInstance3D = entry["node"]
			m.position = (entry["from"] as Vector3).lerp(entry["to"] as Vector3, ratio)
			if float(entry["ttl"]) <= 0.0:
				m.visible = false
				entry["active"] = false

	for entry in _merge_pool:
		if bool(entry["active"]):
			entry["ttl"] = float(entry["ttl"]) - delta
			var progress := 1.0 - clampf(float(entry["ttl"]) / float(entry["max_ttl"]), 0.0, 1.0)
			var ring: MeshInstance3D = entry["node"]
			ring.scale = Vector3.ONE * (0.6 + progress * 1.2)
			ring.position.y = 0.22 + progress * 0.9
			if float(entry["ttl"]) <= 0.0:
				ring.visible = false
				entry["active"] = false
