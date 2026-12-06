class_name CombatEffectPool
extends Node3D
## Object-pooled 3D visual effects: floating damage/heal numbers, archetype projectiles & arcing mortar shells,
## melee slash bursts, shockwave rings, and skill callouts.

const DMG_POOL_SIZE := 20
const FX_POOL_SIZE := 22
const RING_POOL_SIZE := 16

var _dmg_pool: Array[Dictionary] = []
var _fx_pool: Array[Dictionary] = []
var _ring_pool: Array[Dictionary] = []

var _arrow_mesh: BoxMesh
var _shell_mesh: SphereMesh
var _orb_mesh: SphereMesh
var _ring_mesh: ArrayMesh
var _mat_phys: StandardMaterial3D
var _mat_arrow: StandardMaterial3D
var _mat_shell: StandardMaterial3D
var _mat_mag: StandardMaterial3D
var _mat_cryo: StandardMaterial3D
var _mat_solar: StandardMaterial3D
var _mat_crit: StandardMaterial3D
var _mat_merge: StandardMaterial3D
var _mat_death: StandardMaterial3D
var _mat_obj_a: StandardMaterial3D
var _mat_obj_b: StandardMaterial3D


func _ready() -> void:
	_arrow_mesh = BoxMesh.new()
	_arrow_mesh.size = Vector3(0.08, 0.08, 0.56)

	_shell_mesh = SphereMesh.new()
	_shell_mesh.radius = 0.16
	_shell_mesh.height = 0.30
	_shell_mesh.radial_segments = 8
	_shell_mesh.rings = 5

	_orb_mesh = SphereMesh.new()
	_orb_mesh.radius = 0.13
	_orb_mesh.height = 0.24
	_orb_mesh.radial_segments = 8
	_orb_mesh.rings = 5

	_ring_mesh = HexMeshFactory.get_ring_mesh(0.45, 0.78, 0.04)
	_mat_phys = HexMeshFactory.make_standard_material(Color(1.0, 0.85, 0.32), 0.25, 0.0, Color(1.0, 0.80, 0.20), 1.8)
	_mat_arrow = HexMeshFactory.make_standard_material(Color(0.45, 0.98, 0.62), 0.20, 0.0, Color(0.32, 0.96, 0.52), 2.1)
	_mat_shell = HexMeshFactory.make_standard_material(Color(1.0, 0.58, 0.16), 0.25, 0.3, Color(1.0, 0.45, 0.10), 2.2)
	_mat_mag = HexMeshFactory.make_standard_material(Color(0.68, 0.45, 1.0), 0.25, 0.0, Color(0.62, 0.35, 1.0), 2.0)
	_mat_cryo = HexMeshFactory.make_standard_material(Color(0.48, 0.90, 1.0), 0.20, 0.0, Color(0.35, 0.82, 1.0), 2.2)
	_mat_solar = HexMeshFactory.make_standard_material(Color(1.0, 0.88, 0.30), 0.20, 0.0, Color(1.0, 0.80, 0.20), 2.2)
	_mat_crit = HexMeshFactory.make_standard_material(Color(1.0, 0.94, 0.22), 0.2, 0.0, Color(1.0, 0.88, 0.12), 2.5)
	_mat_merge = HexMeshFactory.make_standard_material(Color(0.32, 0.98, 0.70), 0.2, 0.0, Color(0.28, 0.94, 0.62), 2.1)
	_mat_death = HexMeshFactory.make_standard_material(Color(1.0, 0.36, 0.30), 0.2, 0.0, Color(1.0, 0.30, 0.24), 2.0)
	_mat_obj_a = HexMeshFactory.make_standard_material(Color(0.28, 0.78, 1.0), 0.2, 0.0, Color(0.24, 0.72, 1.0), 2.0)
	_mat_obj_b = HexMeshFactory.make_standard_material(Color(1.0, 0.34, 0.38), 0.2, 0.0, Color(1.0, 0.28, 0.32), 2.0)

	for _i in DMG_POOL_SIZE:
		var lbl := Label3D.new()
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.pixel_size = 0.0115
		lbl.font_size = 40
		lbl.outline_size = 8
		lbl.visible = false
		add_child(lbl)
		_dmg_pool.append({"node": lbl, "active": false, "ttl": 0.0, "max_ttl": 0.85})

	for _i in FX_POOL_SIZE:
		var mesh_inst := MeshInstance3D.new()
		mesh_inst.mesh = _arrow_mesh
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_inst.visible = false
		add_child(mesh_inst)
		_fx_pool.append({
			"node": mesh_inst,
			"active": false,
			"ttl": 0.0,
			"max_ttl": 0.20,
			"from": Vector3.ZERO,
			"to": Vector3.ZERO,
			"arc_height": 0.0,
			"splash_mat": null,
		})

	for _i in RING_POOL_SIZE:
		var ring := MeshInstance3D.new()
		ring.mesh = _ring_mesh
		ring.material_override = _mat_merge
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visible = false
		add_child(ring)
		_ring_pool.append({
			"node": ring,
			"active": false,
			"ttl": 0.0,
			"max_ttl": 0.45,
			"start_scale": 0.5,
			"end_scale": 1.6,
			"rise": 0.8,
			"base_y": 0.20,
		})


func spawn_damage_number(world_pos: Vector3, amount: int, is_critical: bool) -> void:
	for entry in _dmg_pool:
		if not bool(entry["active"]):
			var lbl: Label3D = entry["node"]
			lbl.text = ("CRIT -%d!" % amount) if is_critical else ("-%d" % amount)
			lbl.modulate = Color(1.0, 0.90, 0.20, 1.0) if is_critical else Color(1.0, 0.42, 0.42, 1.0)
			lbl.scale = Vector3.ONE * (1.35 if is_critical else 1.0)
			var jitter_x := randf_range(-0.22, 0.22)
			lbl.position = world_pos + Vector3(jitter_x, 1.82, 0.0)
			lbl.visible = true
			entry["active"] = true
			entry["ttl"] = 0.85
			entry["max_ttl"] = 0.85
			return


func spawn_heal_number(world_pos: Vector3, amount: int) -> void:
	_spawn_ring(world_pos + Vector3(0.0, 0.22, 0.0), _mat_arrow, 0.42, 1.35, 0.65, 0.42)
	for entry in _dmg_pool:
		if not bool(entry["active"]):
			var lbl: Label3D = entry["node"]
			lbl.text = "+%d" % amount
			lbl.modulate = Color(0.28, 0.98, 0.58, 1.0)
			lbl.scale = Vector3.ONE * 1.18
			lbl.position = world_pos + Vector3(0.0, 1.88, 0.0)
			lbl.visible = true
			entry["active"] = true
			entry["ttl"] = 0.90
			entry["max_ttl"] = 0.90
			return


func spawn_skill_callout(world_pos: Vector3, skill_label: String, is_friendly: bool) -> void:
	_spawn_ring(
		world_pos + Vector3(0.0, 0.24, 0.0),
		_mat_obj_a if is_friendly else _mat_obj_b,
		0.55,
		2.15,
		1.05,
		0.52
	)
	for entry in _dmg_pool:
		if not bool(entry["active"]):
			var lbl: Label3D = entry["node"]
			lbl.text = skill_label
			lbl.modulate = Color(1.0, 0.92, 0.28, 1.0) if is_friendly else Color(1.0, 0.56, 0.26, 1.0)
			lbl.scale = Vector3.ONE * 1.32
			lbl.position = world_pos + Vector3(0.0, 2.04, 0.0)
			lbl.visible = true
			entry["active"] = true
			entry["ttl"] = 0.95
			entry["max_ttl"] = 0.95
			return


func spawn_attack_fx(from_pos: Vector3, to_pos: Vector3, attack_type: String) -> void:
	spawn_unit_attack_fx(from_pos, to_pos, "", attack_type)


func spawn_unit_attack_fx(
	from_pos: Vector3,
	to_pos: Vector3,
	unit_type: String,
	attack_type: String
) -> void:
	var ut := unit_type.to_upper()
	if ut == "GUARDIAN" or ut == "RUNNER":
		# Crisp melee impact spark ring right at target
		var mat := _mat_phys if ut == "GUARDIAN" else _mat_cryo
		_spawn_ring(to_pos + Vector3(0.0, 0.45, 0.0), mat, 0.28, 1.05, 0.16, 0.22)
		return

	var mesh: Mesh = _arrow_mesh
	var mat: StandardMaterial3D = _mat_mag if attack_type == "MAGICAL" else _mat_phys
	var arc_h := 0.0
	var dur := 0.18
	var splash_mat: StandardMaterial3D = null

	match ut:
		"RANGER":
			mesh = _arrow_mesh
			mat = _mat_arrow
			arc_h = 0.22
			dur = 0.16
		"ARTILLERY":
			mesh = _shell_mesh
			mat = _mat_shell
			arc_h = 1.45
			dur = 0.28
			splash_mat = _mat_shell
		"DISRUPTOR":
			mesh = _orb_mesh
			mat = _mat_cryo
			arc_h = 0.18
			dur = 0.20
			splash_mat = _mat_cryo
		"RELAY":
			mesh = _orb_mesh
			mat = _mat_solar
			arc_h = 0.12
			dur = 0.18

	for entry in _fx_pool:
		if not bool(entry["active"]):
			var m: MeshInstance3D = entry["node"]
			m.mesh = mesh
			m.material_override = mat
			var p_from := from_pos + Vector3(0.0, 0.72, 0.0)
			var p_to := to_pos + Vector3(0.0, 0.62, 0.0)
			m.position = p_from
			m.scale = Vector3.ONE
			m.visible = true
			if p_from.distance_squared_to(p_to) > 0.001 and m.is_inside_tree():
				m.look_at(m.to_global(p_to - p_from), Vector3.UP)
			entry["active"] = true
			entry["from"] = p_from
			entry["to"] = p_to
			entry["ttl"] = dur
			entry["max_ttl"] = dur
			entry["arc_height"] = arc_h
			entry["splash_mat"] = splash_mat
			return


func spawn_crit_burst(world_pos: Vector3) -> void:
	_spawn_ring(world_pos + Vector3(0.0, 0.35, 0.0), _mat_crit, 0.45, 1.55, 0.35, 0.32)


func spawn_death_burst(world_pos: Vector3) -> void:
	_spawn_ring(world_pos + Vector3(0.0, 0.22, 0.0), _mat_death, 0.45, 1.75, 0.45, 0.42)


func spawn_objective_pulse(world_pos: Vector3, is_friendly: bool) -> void:
	_spawn_ring(
		world_pos + Vector3(0.0, 0.20, 0.0),
		_mat_obj_a if is_friendly else _mat_obj_b,
		0.75,
		1.85,
		1.15,
		0.55
	)


func spawn_merge_effect(world_pos: Vector3) -> void:
	_spawn_ring(world_pos + Vector3(0.0, 0.22, 0.0), _mat_merge, 0.55, 1.95, 1.05, 0.50)


func _spawn_ring(
	pos: Vector3,
	mat: StandardMaterial3D,
	start_s: float,
	end_s: float,
	rise: float,
	duration: float
) -> void:
	for entry in _ring_pool:
		if not bool(entry["active"]):
			var ring: MeshInstance3D = entry["node"]
			ring.material_override = mat
			ring.position = pos
			ring.scale = Vector3.ONE * start_s
			ring.visible = true
			entry["active"] = true
			entry["ttl"] = duration
			entry["max_ttl"] = duration
			entry["start_scale"] = start_s
			entry["end_scale"] = end_s
			entry["rise"] = rise
			entry["base_y"] = pos.y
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
			var pos := (entry["from"] as Vector3).lerp(entry["to"] as Vector3, ratio)
			var arc := float(entry["arc_height"])
			if arc > 0.0:
				pos.y += sin(ratio * PI) * arc
			m.position = pos
			if float(entry["ttl"]) <= 0.0:
				m.visible = false
				entry["active"] = false
				var smat: Variant = entry["splash_mat"]
				if smat is StandardMaterial3D:
					_spawn_ring((entry["to"] as Vector3) - Vector3(0.0, 0.35, 0.0), smat as StandardMaterial3D, 0.35, 1.65, 0.12, 0.28)

	for entry in _ring_pool:
		if bool(entry["active"]):
			entry["ttl"] = float(entry["ttl"]) - delta
			var progress := 1.0 - clampf(float(entry["ttl"]) / float(entry["max_ttl"]), 0.0, 1.0)
			var ring: MeshInstance3D = entry["node"]
			var s := lerpf(float(entry["start_scale"]), float(entry["end_scale"]), progress)
			ring.scale = Vector3(s, 1.0, s)
			ring.position.y = float(entry["base_y"]) + progress * float(entry["rise"])
			if float(entry["ttl"]) <= 0.0:
				ring.visible = false
				entry["active"] = false
