class_name ArenaEnvironmentBuilder
extends RefCounted
## Builds the rich 3D Sky-Citadel Courtyard surrounding the 9x9 hex battlefield:
## carved stone terrace, moat river, battlements, 4 corner watchtowers with flickering braziers,
## heraldic banners, stylized trees, stone bridges, crystal pylons, and distant valley cliffs.

const ARENA_CX := 0.35


static func build_environment(
	parent: Node3D,
	my_side: String,
	quality_tier: int = 1
) -> Dictionary:
	## Populates `parent` with the 3D arena environment and returns animated node refs.
	var mats := _create_env_materials()
	var refs := {
		"flames": [] as Array[Node3D],
		"flame_lights": [] as Array[OmniLight3D],
		"banners_yours": [] as Array[MeshInstance3D],
		"banners_enemy": [] as Array[MeshInstance3D],
		"crystals": [] as Array[Node3D],
		"water_mesh": null,
		"motes_root": null,
		"mats": mats,
	}

	# 1. Carved Arena Plinth & Courtyard Deck directly beneath the 9x9 hex grid
	_add_box(parent, "CourtyardStoneDeck", Vector3(15.2, 0.34, 12.6), Vector3(ARENA_CX, -0.32, 0.0), mats["stone_dark"], false)
	_add_box(parent, "CourtyardGoldTrim", Vector3(15.65, 0.14, 13.05), Vector3(ARENA_CX, -0.42, 0.0), mats["sandstone_trim"], false)
	_add_box(parent, "CourtyardFoundation", Vector3(17.2, 0.50, 14.8), Vector3(ARENA_CX, -0.68, 0.0), mats["stone_wall"], false)

	# 2. Lush Emerald Meadow Terrace + Water Moat + Cliff Skirt (fills full view so zero void)
	_build_meadow_and_moat(parent, mats, refs)

	# 3. Carved Battlements, Archways & Stone Bridges around the Courtyard
	_build_walls_and_arches(parent, mats)

	# 4. Four Corner Bastion Watchtowers with Braziers & Team Banners
	_build_corner_towers(parent, mats, my_side, quality_tier, refs)

	# 5. Mid-Flank Shared Center Crystal Pylons
	_build_center_pylons(parent, mats, refs)

	# 6. Stylized Cypress / Pine Trees & Mossy Boulders outside arena walls
	_build_foliage_and_props(parent, mats)

	# 7. Subtle Floating Sunlit Dust Motes / Embers
	_build_ambient_motes(parent, mats, refs)

	return refs


static func update_team_banners(refs: Dictionary, my_side: String) -> void:
	var mats: Dictionary = refs.get("mats", {})
	if mats.is_empty():
		return
	var your_mat: StandardMaterial3D = mats["banner_blue"]
	var enemy_mat: StandardMaterial3D = mats["banner_red"]
	for b in refs.get("banners_yours", []):
		if b is MeshInstance3D:
			(b as MeshInstance3D).material_override = your_mat if my_side == "A" else your_mat
	for b in refs.get("banners_enemy", []):
		if b is MeshInstance3D:
			(b as MeshInstance3D).material_override = enemy_mat


static func animate_environment(refs: Dictionary, elapsed: float, delta: float) -> void:
	# Flickering brazier flames & warm light pulse
	var flames: Array = refs.get("flames", [])
	for i in flames.size():
		var f := flames[i] as Node3D
		if f != null:
			var s := 0.92 + 0.14 * sin(elapsed * 7.5 + float(i) * 1.7)
			f.scale = Vector3(s, 0.95 + 0.22 * cos(elapsed * 9.2 + float(i)), s)
			f.rotation.y += delta * 1.4

	var lights: Array = refs.get("flame_lights", [])
	for i in lights.size():
		var l := lights[i] as OmniLight3D
		if l != null:
			l.light_energy = 1.15 + 0.24 * sin(elapsed * 8.4 + float(i) * 2.1)

	# Floating center crystal rotation
	for c in refs.get("crystals", []):
		if c is Node3D:
			var cn := c as Node3D
			cn.rotation.y += delta * 0.9
			cn.position.y = 1.95 + 0.08 * sin(elapsed * 2.4)

	# Subtle water shimmer
	var water := refs.get("water_mesh") as MeshInstance3D
	if water != null and water.material_override is StandardMaterial3D:
		var wm := water.material_override as StandardMaterial3D
		wm.uv1_offset.x = fmod(elapsed * 0.015, 1.0)
		wm.uv1_offset.y = fmod(elapsed * 0.010, 1.0)

	# Drifting golden dust motes
	var motes := refs.get("motes_root") as Node3D
	if motes != null:
		var children := motes.get_children()
		for i in children.size():
			var m := children[i] as Node3D
			if m != null:
				m.position.y += delta * 0.22
				m.position.x += sin(elapsed * 0.9 + float(i)) * delta * 0.14
				if m.position.y > 3.6:
					m.position.y = 0.25


static func _build_meadow_and_moat(parent: Node3D, mats: Dictionary, refs: Dictionary) -> void:
	# Shimmering moat ring beneath the citadel plinth
	var water_cyl := CylinderMesh.new()
	water_cyl.top_radius = 16.4
	water_cyl.bottom_radius = 16.4
	water_cyl.height = 0.22
	water_cyl.radial_segments = 32
	var water := MeshInstance3D.new()
	water.name = "CitadelMoatWater"
	water.mesh = water_cyl
	water.position = Vector3(ARENA_CX, -0.82, 0.0)
	water.material_override = mats["water"]
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(water)
	refs["water_mesh"] = water

	# Outer grassy highland terrace ring surrounding the moat (radius 15.2 to 23.5 -> reveals painted horizon panorama!)
	var outer_land := _make_ring_slab(15.2, 23.5, 0.72, 32)
	var land_inst := MeshInstance3D.new()
	land_inst.name = "OuterMeadowTerrace"
	land_inst.mesh = outer_land
	land_inst.position = Vector3(ARENA_CX, -0.88, 0.0)
	land_inst.material_override = mats["meadow"]
	land_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(land_inst)

	# Sculpted rocky cliff rim around the floating citadel island
	var cliff_rim := _make_ring_slab(22.8, 24.4, 2.2, 32)
	var cliff_inst := MeshInstance3D.new()
	cliff_inst.name = "IslandCliffRim"
	cliff_inst.mesh = cliff_rim
	cliff_inst.position = Vector3(ARENA_CX, -1.75, 0.0)
	cliff_inst.material_override = mats["stone_dark"]
	cliff_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(cliff_inst)


static func _build_walls_and_arches(parent: Node3D, mats: Dictionary) -> void:
	# Side parapet stone walls with crenelations (left & right of board)
	for side_v in [-1.0, 1.0]:
		var side: float = float(side_v)
		var wall_x: float = ARENA_CX + side * 8.15
		_add_box(parent, "ParapetBase_%d" % int(side), Vector3(0.75, 0.72, 13.0), Vector3(wall_x, -0.08, 0.0), mats["stone_wall"], true)
		_add_box(parent, "ParapetCap_%d" % int(side), Vector3(0.92, 0.14, 13.2), Vector3(wall_x, 0.32, 0.0), mats["sandstone_trim"], false)
		for z_step_v in [-4.5, -2.5, 2.5, 4.5]:
			var z_step: float = float(z_step_v)
			_add_box(parent, "Merlon_%d_%d" % [int(side), int(z_step * 10.0)], Vector3(0.68, 0.36, 0.92), Vector3(wall_x, 0.56, z_step), mats["stone_wall"], true)

	# North (Enemy Side) & South (Your Side) stepped stone bridges across the moat
	for z_dir_v in [-1.0, 1.0]:
		var z_dir: float = float(z_dir_v)
		var b_len := 4.4 if z_dir < 0.0 else 2.6
		var bz: float = z_dir * (6.5 + b_len * 0.5)
		_add_box(parent, "BridgeDeck_%d" % int(z_dir), Vector3(4.6, 0.30, b_len), Vector3(ARENA_CX, -0.36, bz), mats["stone_wall"], false)
		for r_side_v in [-1.0, 1.0]:
			var r_side: float = float(r_side_v)
			_add_box(parent, "BridgeRail_%d_%d" % [int(z_dir), int(r_side)], Vector3(0.42, 0.44, b_len), Vector3(ARENA_CX + r_side * 2.25, -0.10, bz), mats["sandstone_trim"], true)
		# Low threshold step bars along front & back edges of the arena
		_add_box(parent, "ArenaStep_%d" % int(z_dir), Vector3(13.8, 0.24, 0.95), Vector3(ARENA_CX, -0.34, z_dir * 6.55), mats["sandstone_trim"], false)

	# Grand North Citadel Archway Gate framing the Enemy backline without blocking board view
	var gate_z := -7.25
	for side_v in [-1.0, 1.0]:
		var side: float = float(side_v)
		var px: float = ARENA_CX + side * 2.55
		_add_cyl(parent, "GatePillar_%d" % int(side), 0.38, 0.46, 2.35, 10, Vector3(px, 0.72, gate_z), mats["stone_wall"], true)
		_add_box(parent, "GateCap_%d" % int(side), Vector3(0.95, 0.24, 0.95), Vector3(px, 1.96, gate_z), mats["sandstone_trim"], true)
	_add_box(parent, "GateLintel", Vector3(6.2, 0.42, 0.76), Vector3(ARENA_CX, 2.24, gate_z), mats["stone_wall"], true)
	_add_box(parent, "GateCrest", Vector3(2.4, 0.36, 0.88), Vector3(ARENA_CX, 2.58, gate_z), mats["gold_trim"], true)
	_add_box(parent, "GateRune", Vector3(1.1, 0.16, 0.92), Vector3(ARENA_CX, 2.24, gate_z), mats["banner_red"], false)


static func _build_corner_towers(
	parent: Node3D,
	mats: Dictionary,
	my_side: String,
	quality_tier: int,
	refs: Dictionary
) -> void:
	var corners := [
		{"pos": Vector3(ARENA_CX - 7.75, 0.0, 6.45), "yours": true},
		{"pos": Vector3(ARENA_CX + 7.75, 0.0, 6.45), "yours": true},
		{"pos": Vector3(ARENA_CX - 7.75, 0.0, -6.45), "yours": false},
		{"pos": Vector3(ARENA_CX + 7.75, 0.0, -6.45), "yours": false},
	]
	for i in corners.size():
		var c: Dictionary = corners[i]
		var base_pos: Vector3 = c["pos"]
		var is_yours := bool(c["yours"])
		var tower := Node3D.new()
		tower.name = "BastionTower_%d" % i
		tower.position = base_pos
		parent.add_child(tower)

		# Octagonal stone tower body + plinth + crown parapet
		_add_cyl(tower, "TowerPlinth", 0.96, 1.12, 0.65, 8, Vector3(0.0, -0.24, 0.0), mats["stone_dark"], true)
		_add_cyl(tower, "TowerShaft", 0.78, 0.90, 2.05, 8, Vector3(0.0, 1.05, 0.0), mats["stone_wall"], true)
		_add_cyl(tower, "TowerCrown", 0.95, 0.80, 0.32, 8, Vector3(0.0, 2.18, 0.0), mats["sandstone_trim"], true)

		# Iron Brazier Bowl & Flickering Flame
		_add_cyl(tower, "BrazierBowl", 0.44, 0.24, 0.28, 8, Vector3(0.0, 2.44, 0.0), mats["iron"], true)
		var flame_node := Node3D.new()
		flame_node.position = Vector3(0.0, 2.66, 0.0)
		tower.add_child(flame_node)
		var flame_mesh := PrismMesh.new()
		flame_mesh.size = Vector3(0.42, 0.54, 0.42)
		var fi := MeshInstance3D.new()
		fi.mesh = flame_mesh
		fi.material_override = mats["flame"]
		fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame_node.add_child(fi)
		(refs["flames"] as Array).append(flame_node)

		if quality_tier >= 1:
			var light := OmniLight3D.new()
			light.position = Vector3(0.0, 3.05, 0.0)
			light.light_color = Color(1.0, 0.64, 0.28)
			light.light_energy = 1.2
			light.omni_range = 6.5
			light.shadow_enabled = false
			tower.add_child(light)
			(refs["flame_lights"] as Array).append(light)

		# Heraldic Banner Pole & Pennant facing toward the arena
		var pole_x := -0.78 if base_pos.x > ARENA_CX else 0.78
		_add_cyl(tower, "BannerPole", 0.045, 0.055, 2.45, 6, Vector3(pole_x, 1.28, 0.0), mats["gold_trim"], true)
		_add_box(tower, "BannerCrossbar", Vector3(0.08, 0.08, 0.85), Vector3(pole_x, 2.38, 0.0), mats["gold_trim"], false)
		var b_mat: StandardMaterial3D = mats["banner_blue"] if is_yours else mats["banner_red"]
		var banner := _add_box(tower, "BannerCloth", Vector3(0.05, 1.25, 0.72), Vector3(pole_x, 1.72, 0.0), b_mat, false)
		if is_yours:
			(refs["banners_yours"] as Array).append(banner)
		else:
			(refs["banners_enemy"] as Array).append(banner)

	update_team_banners(refs, my_side)


static func _build_center_pylons(parent: Node3D, mats: Dictionary, refs: Dictionary) -> void:
	for side_v in [-1.0, 1.0]:
		var side: float = float(side_v)
		var px: float = ARENA_CX + side * 7.85
		_add_cyl(parent, "CenterPylonBase_%d" % int(side), 0.52, 0.68, 1.35, 6, Vector3(px, 0.42, 0.0), mats["stone_dark"], true)
		_add_cyl(parent, "CenterPylonCap_%d" % int(side), 0.62, 0.52, 0.18, 6, Vector3(px, 1.15, 0.0), mats["gold_trim"], true)
		var cryst := MeshInstance3D.new()
		cryst.name = "CenterPylonCrystal_%d" % int(side)
		cryst.mesh = HexMeshFactory.get_beacon_crystal_mesh(0.28, 0.52)
		cryst.position = Vector3(px, 1.95, 0.0)
		cryst.material_override = mats["center_crystal"]
		cryst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(cryst)
		(refs["crystals"] as Array).append(cryst)


static func _build_foliage_and_props(parent: Node3D, mats: Dictionary) -> void:
	# Stylized layered pine trees & mossy boulders framing the outer grassy terrace
	var tree_spots := [
		Vector3(-12.2, -0.55, -8.5),
		Vector3(-14.5, -0.55, -4.2),
		Vector3(-13.8, -0.55, 2.8),
		Vector3(-11.8, -0.55, 8.8),
		Vector3(12.8, -0.55, -8.8),
		Vector3(14.8, -0.55, -3.5),
		Vector3(14.2, -0.55, 3.2),
		Vector3(12.5, -0.55, 8.6),
		Vector3(-7.5, -0.55, -12.6),
		Vector3(8.2, -0.55, -12.4),
		Vector3(-4.2, -0.55, -14.8),
		Vector3(5.0, -0.55, -14.5),
		Vector3(-17.8, -0.55, -11.5),
		Vector3(18.2, -0.55, -11.2),
	]
	for i in tree_spots.size():
		var pos: Vector3 = tree_spots[i]
		var scale_f := 0.85 + 0.35 * fmod(float(i) * 0.618, 1.0)
		var tree := Node3D.new()
		tree.name = "PineTree_%d" % i
		tree.position = pos
		tree.scale = Vector3.ONE * scale_f
		parent.add_child(tree)

		_add_cyl(tree, "Trunk", 0.16, 0.24, 1.10, 7, Vector3(0.0, 0.55, 0.0), mats["wood"], true)
		_add_cyl(tree, "Canopy1", 0.08, 1.15, 1.25, 8, Vector3(0.0, 1.35, 0.0), mats["foliage_dark"], true)
		_add_cyl(tree, "Canopy2", 0.06, 0.90, 1.10, 8, Vector3(0.0, 2.05, 0.0), mats["foliage_light"], true)
		_add_cyl(tree, "Canopy3", 0.02, 0.62, 0.90, 8, Vector3(0.0, 2.70, 0.0), mats["foliage_light"], true)

	# Mossy boulders & ruins along moat edges
	var rocks := [
		[Vector3(-11.2, -0.45, -1.5), Vector3(1.1, 0.75, 0.9)],
		[Vector3(11.8, -0.45, -1.2), Vector3(1.2, 0.80, 1.0)],
		[Vector3(-10.8, -0.45, 5.4), Vector3(0.9, 0.60, 0.8)],
		[Vector3(11.5, -0.45, 5.8), Vector3(1.0, 0.68, 0.85)],
		[Vector3(-6.2, -0.45, -10.8), Vector3(1.3, 0.85, 1.1)],
		[Vector3(6.8, -0.45, -10.6), Vector3(1.2, 0.78, 1.0)],
	]
	for i in rocks.size():
		var r: Array = rocks[i]
		var sph := SphereMesh.new()
		sph.radius = 0.6
		sph.height = 1.0
		sph.radial_segments = 8
		sph.rings = 5
		var mi := MeshInstance3D.new()
		mi.name = "Boulder_%d" % i
		mi.mesh = sph
		mi.position = r[0]
		mi.scale = r[1]
		mi.rotation_degrees = Vector3(12.0 * float(i), 37.0 * float(i), 8.0)
		mi.material_override = mats["stone_dark"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		parent.add_child(mi)


static func _build_ambient_motes(parent: Node3D, mats: Dictionary, refs: Dictionary) -> void:
	var motes := Node3D.new()
	motes.name = "SunlitMotes"
	parent.add_child(motes)
	refs["motes_root"] = motes

	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.045
	mote_mesh.height = 0.09
	mote_mesh.radial_segments = 6
	mote_mesh.rings = 4
	for i in 18:
		var mi := MeshInstance3D.new()
		mi.mesh = mote_mesh
		mi.material_override = mats["mote"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := float(i) * 1.13
		var rad := 3.0 + fmod(float(i) * 1.7, 6.2)
		mi.position = Vector3(ARENA_CX + cos(a) * rad, 0.4 + fmod(float(i) * 0.47, 2.8), sin(a) * rad * 0.82)
		motes.add_child(mi)


# ---------------------------------------------------------------------------
# Procedural Noise-Textured Materials & Geometry Helpers
# ---------------------------------------------------------------------------
static func _create_env_materials() -> Dictionary:
	var stone_tex := _make_noise_tex(256, 0.05, Color(0.24, 0.27, 0.34), Color(0.38, 0.41, 0.48))
	var sand_tex := _make_noise_tex(256, 0.06, Color(0.68, 0.58, 0.42), Color(0.86, 0.76, 0.56))
	var grass_tex := _make_noise_tex(256, 0.04, Color(0.18, 0.42, 0.22), Color(0.32, 0.60, 0.28))
	var water_tex := _make_noise_tex(256, 0.07, Color(0.10, 0.36, 0.58), Color(0.22, 0.62, 0.84))

	return {
		"stone_wall": _tex_mat(stone_tex, 0.78, 0.08),
		"stone_dark": _tex_mat(stone_tex, 0.84, 0.10, Color(0.75, 0.78, 0.82)),
		"sandstone_trim": _tex_mat(sand_tex, 0.55, 0.14),
		"meadow": _tex_mat(grass_tex, 0.88, 0.02),
		"valley_mist": HexMeshFactory.make_standard_material(Color(0.16, 0.32, 0.28), 0.92, 0.0),
		"distant_cliff": HexMeshFactory.make_standard_material(Color(0.24, 0.32, 0.40), 0.88, 0.04),
		"water": _water_mat(water_tex),
		"gold_trim": HexMeshFactory.make_standard_material(Color(0.92, 0.74, 0.26), 0.26, 0.78, Color(0.62, 0.44, 0.10), 0.15),
		"iron": HexMeshFactory.make_standard_material(Color(0.22, 0.24, 0.30), 0.42, 0.70),
		"wood": HexMeshFactory.make_standard_material(Color(0.38, 0.23, 0.14), 0.82, 0.02),
		"foliage_dark": HexMeshFactory.make_standard_material(Color(0.14, 0.38, 0.20), 0.78, 0.02),
		"foliage_light": HexMeshFactory.make_standard_material(Color(0.22, 0.52, 0.24), 0.74, 0.02),
		"flame": HexMeshFactory.make_standard_material(Color(1.0, 0.65, 0.18), 0.2, 0.0, Color(1.0, 0.55, 0.12), 2.3),
		"center_crystal": HexMeshFactory.make_standard_material(Color(1.0, 0.84, 0.28), 0.18, 0.25, Color(1.0, 0.76, 0.18), 1.6),
		"banner_blue": HexMeshFactory.make_standard_material(Color(0.16, 0.58, 0.98), 0.65, 0.08, Color(0.12, 0.45, 0.88), 0.25),
		"banner_red": HexMeshFactory.make_standard_material(Color(0.92, 0.24, 0.26), 0.65, 0.08, Color(0.84, 0.18, 0.20), 0.22),
		"mote": HexMeshFactory.make_standard_material(Color(1.0, 0.90, 0.52), 0.2, 0.0, Color(1.0, 0.86, 0.42), 1.8),
	}


static func _make_noise_tex(size: int, freq: float, c_dark: Color, c_light: Color) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = freq
	noise.fractal_octaves = 3
	var grad := Gradient.new()
	grad.colors = PackedColorArray([c_dark, c_light])
	var tex := NoiseTexture2D.new()
	tex.width = size
	tex.height = size
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = grad
	return tex


static func _tex_mat(tex: Texture2D, rough: float, metal: float, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = metal
	m.uv1_scale = Vector3(3.0, 3.0, 3.0)
	return m


static func _water_mat(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = Color(0.85, 0.95, 1.0)
	m.roughness = 0.14
	m.metallic = 0.25
	m.emission_enabled = true
	m.emission = Color(0.08, 0.30, 0.46)
	m.emission_energy_multiplier = 0.32
	m.uv1_scale = Vector3(6.0, 6.0, 6.0)
	return m


static func _make_ring_slab(inner_r: float, outer_r: float, height: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top_y := height * 0.5
	var bot_y := -height * 0.5
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var i0 := Vector3(inner_r * cos(a0), top_y, inner_r * sin(a0))
		var i1 := Vector3(inner_r * cos(a1), top_y, inner_r * sin(a1))
		var o0 := Vector3(outer_r * cos(a0), top_y, outer_r * sin(a0))
		var o1 := Vector3(outer_r * cos(a1), top_y, outer_r * sin(a1))
		var ib0 := Vector3(inner_r * cos(a0), bot_y, inner_r * sin(a0))
		var ib1 := Vector3(inner_r * cos(a1), bot_y, inner_r * sin(a1))

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(cos(a0), sin(a0)) * 0.5)
		st.add_vertex(i0)
		st.set_uv(Vector2(cos(a0), sin(a0)))
		st.add_vertex(o0)
		st.set_uv(Vector2(cos(a1), sin(a1)))
		st.add_vertex(o1)
		st.add_vertex(i0)
		st.add_vertex(o1)
		st.set_uv(Vector2(cos(a1), sin(a1)) * 0.5)
		st.add_vertex(i1)

		# Inner moat cliff face
		var n_in := Vector3(-cos(a0), 0.0, -sin(a0))
		st.set_normal(n_in)
		st.add_vertex(i0)
		st.add_vertex(i1)
		st.add_vertex(ib1)
		st.add_vertex(i0)
		st.add_vertex(ib1)
		st.add_vertex(ib0)
	return st.commit()


static func _add_box(
	parent: Node3D,
	p_name: String,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	cast_shadows: bool
) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.name = p_name
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _add_cyl(
	parent: Node3D,
	p_name: String,
	top_r: float,
	bot_r: float,
	h: float,
	segs: int,
	pos: Vector3,
	mat: Material,
	cast_shadows: bool
) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	var mi := MeshInstance3D.new()
	mi.name = p_name
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
