class_name HexMeshFactory
extends RefCounted
## Generates shared pointy-topped 3D hex meshes and shared materials for mobile efficiency.

static var _cached_tile_mesh: ArrayMesh = null
static var _cached_ring_meshes: Dictionary = {}
static var _cached_crystal_mesh: ArrayMesh = null
static var _cached_hex_slabs: Dictionary = {}


static func get_tile_mesh(radius: float = 0.94, height: float = 0.24) -> ArrayMesh:
	if _cached_tile_mesh != null:
		return _cached_tile_mesh

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var top_y := height * 0.5
	var step_y := top_y + 0.025
	var bot_y := -height * 0.5
	var inner_r := radius * 0.85

	var verts_top: Array[Vector3] = []
	var verts_inner: Array[Vector3] = []
	var verts_bot: Array[Vector3] = []

	for i in 6:
		var angle := deg_to_rad(60.0 * float(i) - 30.0)
		var cx := cos(angle)
		var cz := sin(angle)
		verts_top.append(Vector3(radius * cx, top_y, radius * cz))
		verts_inner.append(Vector3(inner_r * cx, step_y, inner_r * cz))
		verts_bot.append(Vector3(radius * cx, bot_y, radius * cz))

	# Raised inner tactical cap
	var cap_center := Vector3(0.0, step_y, 0.0)
	for i in 6:
		var next := (i + 1) % 6
		st.set_normal(Vector3.UP)
		st.add_vertex(cap_center)
		st.add_vertex(verts_inner[i])
		st.add_vertex(verts_inner[next])

	# Chamfered shoulder from inner cap down to outer lip
	for i in 6:
		var next := (i + 1) % 6
		var a := verts_inner[i]
		var b := verts_inner[next]
		var c := verts_top[next]
		var d := verts_top[i]
		var n := (b - a).cross(d - a).normalized()
		if n.y < 0.0:
			n = -n
		st.set_normal(n)
		st.add_vertex(a)
		st.add_vertex(d)
		st.add_vertex(c)
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(b)

	# Side bevel walls
	for i in 6:
		var next := (i + 1) % 6
		var a := verts_top[i]
		var b := verts_top[next]
		var c := verts_bot[next]
		var d := verts_bot[i]
		var edge := b - a
		var normal := Vector3(edge.z, 0.0, -edge.x).normalized()
		st.set_normal(normal)
		st.add_vertex(a)
		st.add_vertex(d)
		st.add_vertex(c)
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(b)

	_cached_tile_mesh = st.commit()
	return _cached_tile_mesh


static func get_hex_slab_mesh(radius: float, height: float, flat_top: bool = false) -> ArrayMesh:
	var key := "%.3f_%.3f_%s" % [radius, height, str(flat_top)]
	if _cached_hex_slabs.has(key):
		return _cached_hex_slabs[key]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top_y := height * 0.5
	var bot_y := -height * 0.5
	var offset_deg := 0.0 if flat_top else -30.0
	var verts_top: Array[Vector3] = []
	var verts_bot: Array[Vector3] = []
	for i in 6:
		var angle := deg_to_rad(60.0 * float(i) + offset_deg)
		var x := radius * cos(angle)
		var z := radius * sin(angle)
		verts_top.append(Vector3(x, top_y, z))
		verts_bot.append(Vector3(x, bot_y, z))

	var top_center := Vector3(0.0, top_y, 0.0)
	for i in 6:
		var next := (i + 1) % 6
		st.set_normal(Vector3.UP)
		st.add_vertex(top_center)
		st.add_vertex(verts_top[i])
		st.add_vertex(verts_top[next])

	for i in 6:
		var next := (i + 1) % 6
		var a := verts_top[i]
		var b := verts_top[next]
		var c := verts_bot[next]
		var d := verts_bot[i]
		var edge := b - a
		var normal := Vector3(edge.z, 0.0, -edge.x).normalized()
		st.set_normal(normal)
		st.add_vertex(a)
		st.add_vertex(d)
		st.add_vertex(c)
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(b)

	var mesh := st.commit()
	_cached_hex_slabs[key] = mesh
	return mesh


static func get_ring_mesh(
	inner_r: float = 0.78,
	outer_r: float = 0.92,
	height: float = 0.04,
	flat_top: bool = false
) -> ArrayMesh:
	var key := "%.3f_%.3f_%.3f_%s" % [inner_r, outer_r, height, str(flat_top)]
	if _cached_ring_meshes.has(key):
		return _cached_ring_meshes[key]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := height
	var offset_deg := 0.0 if flat_top else -30.0

	for i in 6:
		var next := (i + 1) % 6
		var a0 := deg_to_rad(60.0 * float(i) + offset_deg)
		var a1 := deg_to_rad(60.0 * float(next) + offset_deg)

		var i0 := Vector3(inner_r * cos(a0), y, inner_r * sin(a0))
		var i1 := Vector3(inner_r * cos(a1), y, inner_r * sin(a1))
		var o0 := Vector3(outer_r * cos(a0), y, outer_r * sin(a0))
		var o1 := Vector3(outer_r * cos(a1), y, outer_r * sin(a1))

		st.set_normal(Vector3.UP)
		st.add_vertex(i0)
		st.add_vertex(o0)
		st.add_vertex(o1)
		st.add_vertex(i0)
		st.add_vertex(o1)
		st.add_vertex(i1)

	var mesh := st.commit()
	_cached_ring_meshes[key] = mesh
	return mesh


static func get_beacon_crystal_mesh(radius: float = 0.22, half_h: float = 0.34) -> ArrayMesh:
	if _cached_crystal_mesh != null:
		return _cached_crystal_mesh

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var apex := Vector3(0.0, half_h, 0.0)
	var nadir := Vector3(0.0, -half_h * 0.75, 0.0)
	var ring: Array[Vector3] = []
	for i in 6:
		var a := deg_to_rad(60.0 * float(i))
		ring.append(Vector3(radius * cos(a), 0.0, radius * sin(a)))

	for i in 6:
		var next := (i + 1) % 6
		var p1 := ring[i]
		var p2 := ring[next]
		var n_top := (p2 - apex).cross(p1 - apex).normalized()
		st.set_normal(n_top)
		st.add_vertex(apex)
		st.add_vertex(p1)
		st.add_vertex(p2)

		var n_bot := (p1 - nadir).cross(p2 - nadir).normalized()
		st.set_normal(n_bot)
		st.add_vertex(nadir)
		st.add_vertex(p2)
		st.add_vertex(p1)

	_cached_crystal_mesh = st.commit()
	return _cached_crystal_mesh


static func make_standard_material(
	albedo: Color,
	roughness: float = 0.55,
	metallic: float = 0.15,
	emission: Color = Color.BLACK,
	emission_energy: float = 0.0
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = roughness
	mat.metallic = metallic
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	return mat
