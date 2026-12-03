class_name HexMeshFactory
extends RefCounted
## Generates shared pointy-topped 3D hex meshes and shared materials for mobile efficiency.

static var _cached_tile_mesh: ArrayMesh = null
static var _cached_ring_mesh: ArrayMesh = null


static func get_tile_mesh(radius: float = 0.94, height: float = 0.24) -> ArrayMesh:
	if _cached_tile_mesh != null:
		return _cached_tile_mesh

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var top_y := height * 0.5
	var bot_y := -height * 0.5
	var verts_top: Array[Vector3] = []
	var verts_bot: Array[Vector3] = []

	for i in 6:
		var angle := deg_to_rad(60.0 * float(i) - 30.0)
		var x := radius * cos(angle)
		var z := radius * sin(angle)
		verts_top.append(Vector3(x, top_y, z))
		verts_bot.append(Vector3(x, bot_y, z))

	# Top cap (clockwise when viewed from +Y -> CCW outward normal = UP)
	var top_center := Vector3(0.0, top_y, 0.0)
	for i in 6:
		var next := (i + 1) % 6
		st.set_normal(Vector3.UP)
		st.add_vertex(top_center)
		st.add_vertex(verts_top[i])
		st.add_vertex(verts_top[next])

	# Side bevel faces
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


static func get_ring_mesh(
	inner_r: float = 0.78,
	outer_r: float = 0.92,
	height: float = 0.04
) -> ArrayMesh:
	if _cached_ring_mesh != null:
		return _cached_ring_mesh

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := height

	for i in 6:
		var next := (i + 1) % 6
		var a0 := deg_to_rad(60.0 * float(i) - 30.0)
		var a1 := deg_to_rad(60.0 * float(next) - 30.0)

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

	_cached_ring_mesh = st.commit()
	return _cached_ring_mesh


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
