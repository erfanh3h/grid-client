class_name HeroModelFactory
extends RefCounted
## Builds detailed, articulated, multi-material 3D troop models for every Gridfront hero archetype.
## All geometry faces -Z (Godot forward) so look_at() and combat facing align cleanly.

static var _mesh_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}


static func clear_caches() -> void:
	_mesh_cache.clear()
	_mat_cache.clear()


static func build_hero_rig(
	utype: String,
	tier: int,
	spec: String,
	is_friendly: bool
) -> Dictionary:
	## Constructs a fresh articulated rig Node3D under `root` and returns pivot references for UnitAnimator.
	var key_type := utype.to_upper()
	var rig := Node3D.new()
	rig.name = "HeroModelRig"

	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	rig.add_child(body_pivot)

	var head_pivot := Node3D.new()
	head_pivot.name = "HeadPivot"
	body_pivot.add_child(head_pivot)

	var left_arm_pivot := Node3D.new()
	left_arm_pivot.name = "LeftArmPivot"
	body_pivot.add_child(left_arm_pivot)

	var right_arm_pivot := Node3D.new()
	right_arm_pivot.name = "RightArmPivot"
	body_pivot.add_child(right_arm_pivot)

	var back_pivot := Node3D.new()
	back_pivot.name = "BackPivot"
	body_pivot.add_child(back_pivot)

	var weapon_pivot := Node3D.new()
	weapon_pivot.name = "WeaponPivot"
	body_pivot.add_child(weapon_pivot)

	var spin_pivot := Node3D.new()
	spin_pivot.name = "SpinPivot"
	body_pivot.add_child(spin_pivot)

	var crest_pivot := Node3D.new()
	crest_pivot.name = "CrestPivot"
	body_pivot.add_child(crest_pivot)

	var mats := _get_palette(key_type, tier, spec, is_friendly)
	var flash_meshes: Array[MeshInstance3D] = []

	match key_type:
		"GUARDIAN":
			_assemble_guardian(body_pivot, head_pivot, left_arm_pivot, right_arm_pivot, back_pivot, crest_pivot, mats, tier, flash_meshes)
		"RUNNER":
			_assemble_runner(body_pivot, head_pivot, left_arm_pivot, right_arm_pivot, back_pivot, crest_pivot, mats, tier, flash_meshes)
		"RANGER":
			_assemble_ranger(body_pivot, head_pivot, left_arm_pivot, right_arm_pivot, back_pivot, crest_pivot, mats, tier, flash_meshes)
		"ARTILLERY":
			_assemble_artillery(body_pivot, head_pivot, left_arm_pivot, right_arm_pivot, back_pivot, weapon_pivot, crest_pivot, mats, tier, flash_meshes)
		"RELAY":
			_assemble_relay(body_pivot, head_pivot, left_arm_pivot, right_arm_pivot, back_pivot, spin_pivot, crest_pivot, mats, tier, flash_meshes)
		_:
			_assemble_disruptor(body_pivot, head_pivot, left_arm_pivot, right_arm_pivot, back_pivot, spin_pivot, crest_pivot, mats, tier, flash_meshes)

	return {
		"rig": rig,
		"body_pivot": body_pivot,
		"head_pivot": head_pivot,
		"left_arm_pivot": left_arm_pivot,
		"right_arm_pivot": right_arm_pivot,
		"back_pivot": back_pivot,
		"weapon_pivot": weapon_pivot,
		"spin_pivot": spin_pivot,
		"crest_pivot": crest_pivot,
		"flash_meshes": flash_meshes,
	}


static func get_pedestal_mesh() -> Mesh:
	if _mesh_cache.has("PEDESTAL_OCT"):
		return _mesh_cache["PEDESTAL_OCT"]
	var prof := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(0.45, 0.0),
		Vector2(0.47, 0.03),
		Vector2(0.41, 0.09),
		Vector2(0.37, 0.10),
		Vector2(0.0, 0.10),
	])
	var m := _make_lathe("PEDESTAL_OCT", prof, 8)
	return m


# ---------------------------------------------------------------------------
# 1. GUARDIAN: Armored Tower-Shield Knight + Warhammer
# ---------------------------------------------------------------------------
static func _assemble_guardian(
	body: Node3D,
	head: Node3D,
	left_arm: Node3D,
	right_arm: Node3D,
	back: Node3D,
	crest: Node3D,
	mats: Dictionary,
	tier: int,
	flash_meshes: Array[MeshInstance3D]
) -> void:
	# Sturdy planted armored boots & greaves
	for side in [-1.0, 1.0]:
		_add_part(body, _cyl("g_boot", 0.08, 0.105, 0.20, 10), mats["iron"], Vector3(side * 0.15, 0.10, 0.02), Vector3.ZERO, flash_meshes)
		_add_part(body, _box("g_foot", Vector3(0.14, 0.09, 0.22)), mats["steel"], Vector3(side * 0.15, 0.045, -0.04), Vector3.ZERO, flash_meshes)
		_add_part(body, _cyl("g_thigh", 0.095, 0.085, 0.18, 10), mats["armor"], Vector3(side * 0.14, 0.27, 0.02), Vector3.ZERO, flash_meshes)

	# Armored waist belt, gold buckle & front team tabard
	_add_part(body, _cyl("g_waist", 0.23, 0.25, 0.14, 12), mats["leather"], Vector3(0.0, 0.36, 0.02), Vector3.ZERO, flash_meshes)
	_add_part(body, _box("g_buckle", Vector3(0.14, 0.10, 0.06)), mats["gold"], Vector3(0.0, 0.36, -0.22), Vector3.ZERO, flash_meshes)
	_add_part(body, _box("g_tabard", Vector3(0.22, 0.26, 0.04)), mats["cloth"], Vector3(0.0, 0.22, -0.18), Vector3(-6.0, 0.0, 0.0), flash_meshes)

	# Sculpted chest emblem integrated cleanly onto breastplate
	var torso_prof := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(0.22, 0.0),
		Vector2(0.30, 0.17),
		Vector2(0.28, 0.34),
		Vector2(0.18, 0.41),
		Vector2(0.0, 0.41),
	])
	_add_part(body, _make_lathe("g_chest", torso_prof, 14), mats["armor"], Vector3(0.0, 0.39, 0.02), Vector3.ZERO, flash_meshes)
	_add_part(body, _cyl("g_gorget", 0.19, 0.24, 0.08, 12), mats["steel"], Vector3(0.0, 0.77, 0.01), Vector3.ZERO, flash_meshes)
	_add_part(body, _prism("g_crest_emblem", Vector3(0.16, 0.16, 0.06)), mats["glow"], Vector3(0.0, 0.60, -0.27), Vector3(172.0, 0.0, 0.0), flash_meshes)

	# Heavy layered knight pauldrons
	var pauldron_mat: StandardMaterial3D = mats["gold"] if tier >= 2 else mats["steel"]
	for side in [-1.0, 1.0]:
		_add_part(body, _sphere("g_pauldron", 0.16, 0.26), mats["armor"], Vector3(side * 0.32, 0.72, 0.02), Vector3(0.0, 0.0, side * -18.0), flash_meshes)
		_add_part(body, _torus("g_pauldron_rim", 0.12, 0.165), pauldron_mat, Vector3(side * 0.33, 0.69, 0.02), Vector3(0.0, 0.0, side * -18.0), flash_meshes)
		if tier >= 2:
			_add_part(body, _cyl("g_spike", 0.005, 0.055, 0.16, 8), mats["gold"], Vector3(side * 0.40, 0.85, 0.02), Vector3(0.0, 0.0, side * -32.0), flash_meshes)

	# Knight Greathelm Head with recessed visor slit
	head.position = Vector3(0.0, 0.82, 0.0)
	var helm_prof := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(0.175, 0.0),
		Vector2(0.195, 0.14),
		Vector2(0.185, 0.27),
		Vector2(0.11, 0.35),
		Vector2(0.0, 0.37),
	])
	_add_part(head, _make_lathe("g_helm", helm_prof, 14), mats["steel"], Vector3(0.0, 0.0, 0.0), Vector3.ZERO, flash_meshes)
	_add_part(head, _box("g_visor_mask", Vector3(0.24, 0.12, 0.09)), mats["iron"], Vector3(0.0, 0.16, -0.155), Vector3.ZERO, flash_meshes)
	_add_part(head, _box("g_visor_bar", Vector3(0.20, 0.038, 0.04)), mats["glow"], Vector3(0.0, 0.17, -0.195), Vector3.ZERO, flash_meshes)
	_add_part(head, _box("g_brow", Vector3(0.27, 0.045, 0.11)), pauldron_mat, Vector3(0.0, 0.23, -0.145), Vector3.ZERO, flash_meshes)
	_add_part(head, _box("g_plume", Vector3(0.07, 0.13, 0.32)), mats["cloth"], Vector3(0.0, 0.36, 0.04), Vector3(-12.0, 0.0, 0.0), flash_meshes)

	# Left Arm + Gauntlet + Giant Tower/Kite Shield
	left_arm.position = Vector3(-0.34, 0.62, -0.02)
	_add_part(left_arm, _cyl("g_arm_l", 0.075, 0.065, 0.28, 10), mats["iron"], Vector3(-0.04, -0.08, -0.08), Vector3(55.0, 0.0, 14.0), flash_meshes)
	var shield := _make_curved_shield("g_shield", 0.50, 0.72, 0.11)
	_add_part(left_arm, shield, mats["armor"], Vector3(-0.08, -0.08, -0.32), Vector3(0.0, 22.0, 0.0), flash_meshes)
	_add_part(left_arm, _box("g_shield_rim_v", Vector3(0.075, 0.54, 0.04)), pauldron_mat, Vector3(-0.09, -0.05, -0.36), Vector3(0.0, 22.0, 0.0), flash_meshes)
	_add_part(left_arm, _box("g_shield_rim_h", Vector3(0.40, 0.075, 0.04)), pauldron_mat, Vector3(-0.09, -0.03, -0.36), Vector3(0.0, 22.0, 0.0), flash_meshes)
	_add_part(left_arm, _sphere("g_shield_boss", 0.08, 0.14), mats["glow"], Vector3(-0.10, -0.03, -0.39), Vector3(0.0, 22.0, 0.0), flash_meshes)

	# Right Arm + Gauntlet + Heavy Warhammer
	right_arm.position = Vector3(0.35, 0.62, -0.02)
	_add_part(right_arm, _cyl("g_arm_r", 0.075, 0.065, 0.28, 10), mats["iron"], Vector3(0.05, -0.06, -0.08), Vector3(52.0, 0.0, -16.0), flash_meshes)
	_add_part(right_arm, _sphere("g_fist_r", 0.07, 0.12), mats["steel"], Vector3(0.09, -0.10, -0.20), Vector3.ZERO, flash_meshes)
	_add_part(right_arm, _cyl("g_hammer_shaft", 0.030, 0.030, 0.72, 8), mats["wood"], Vector3(0.10, 0.06, -0.23), Vector3(-24.0, 0.0, -6.0), flash_meshes)
	_add_part(right_arm, _box("g_hammer_head", Vector3(0.20, 0.18, 0.34)), mats["steel"], Vector3(0.12, 0.37, -0.36), Vector3(-24.0, 0.0, -6.0), flash_meshes)
	_add_part(right_arm, _box("g_hammer_band", Vector3(0.22, 0.20, 0.08)), mats["gold"], Vector3(0.12, 0.37, -0.36), Vector3(-24.0, 0.0, -6.0), flash_meshes)
	_add_part(right_arm, _box("g_hammer_glow", Vector3(0.21, 0.07, 0.16)), mats["glow"], Vector3(0.12, 0.37, -0.36), Vector3(-24.0, 0.0, -6.0), flash_meshes)

	# Tier-3 Royal Cape + Golden Crown
	if tier >= 2:
		_add_part(back, _make_cape("g_cape", 0.40, 0.56, 0.64, 0.12), mats["cloth"], Vector3(0.0, 0.72, 0.22), Vector3(14.0, 0.0, 0.0), flash_meshes)
	if tier >= 3:
		_add_part(crest, _make_crown("crown_mesh", 0.19, 0.17, 6), mats["gold"], Vector3(0.0, 1.18, 0.0), Vector3.ZERO, flash_meshes)


# ---------------------------------------------------------------------------
# 2. RUNNER: Hooded Shadow Assassin with Twin Curved Blades & Scarf
# ---------------------------------------------------------------------------
static func _assemble_runner(
	body: Node3D,
	head: Node3D,
	left_arm: Node3D,
	right_arm: Node3D,
	back: Node3D,
	crest: Node3D,
	mats: Dictionary,
	tier: int,
	flash_meshes: Array[MeshInstance3D]
) -> void:
	# Dynamic forward-lunging sprint stance
	body.rotation_degrees = Vector3(-14.0, 0.0, 0.0)

	# Agile dark greaves & sprinting boots (staggered stride)
	_add_part(body, _cyl("rn_leg_l", 0.065, 0.055, 0.34, 8), mats["dark_hood"], Vector3(-0.12, 0.18, -0.10), Vector3(-18.0, 0.0, 0.0), flash_meshes)
	_add_part(body, _box("rn_boot_l", Vector3(0.10, 0.07, 0.20)), mats["leather"], Vector3(-0.12, 0.04, -0.18), Vector3.ZERO, flash_meshes)
	_add_part(body, _cyl("rn_leg_r", 0.065, 0.055, 0.34, 8), mats["dark_hood"], Vector3(0.12, 0.18, 0.12), Vector3(26.0, 0.0, 0.0), flash_meshes)
	_add_part(body, _box("rn_boot_r", Vector3(0.10, 0.07, 0.20)), mats["leather"], Vector3(0.12, 0.06, 0.16), Vector3(24.0, 0.0, 0.0), flash_meshes)

	# Lean stealth cuirass + bandolier strap + sash
	var torso_prof := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(0.15, 0.0),
		Vector2(0.21, 0.20),
		Vector2(0.19, 0.34),
		Vector2(0.12, 0.39),
		Vector2(0.0, 0.39),
	])
	_add_part(body, _make_lathe("rn_torso", torso_prof, 12), mats["armor"], Vector3(0.0, 0.32, 0.0), Vector3.ZERO, flash_meshes)
	_add_part(body, _cyl("rn_sash", 0.17, 0.19, 0.09, 10), mats["cloth"], Vector3(0.0, 0.35, 0.0), Vector3.ZERO, flash_meshes)
	_add_part(body, _sphere("rn_core", 0.055, 0.11), mats["glow"], Vector3(0.0, 0.56, -0.18), Vector3.ZERO, flash_meshes)

	# Shoulder stealth guards
	var trim_mat: StandardMaterial3D = mats["gold"] if tier >= 2 else mats["steel"]
	for side in [-1.0, 1.0]:
		_add_part(body, _prism("rn_shld", Vector3(0.15, 0.14, 0.22)), mats["armor"], Vector3(side * 0.22, 0.65, 0.0), Vector3(12.0, 0.0, side * -35.0), flash_meshes)
		if tier >= 2:
			_add_part(body, _make_blade("rn_shld_blade", 0.22, 0.06, 0.02), trim_mat, Vector3(side * 0.28, 0.72, 0.04), Vector3(-28.0, 0.0, side * -32.0), flash_meshes)

	# Hooded Assassin Head + Mask + Glowing Eyes
	head.position = Vector3(0.0, 0.72, -0.02)
	_add_part(head, _sphere("rn_head", 0.145, 0.26), mats["dark_hood"], Vector3(0.0, 0.11, 0.0), Vector3.ZERO, flash_meshes)
	_add_part(head, _cyl("rn_hood_cone", 0.02, 0.175, 0.30, 10), mats["cloth"], Vector3(0.0, 0.16, 0.06), Vector3(-54.0, 0.0, 0.0), flash_meshes)
	_add_part(head, _cyl("rn_mask", 0.13, 0.145, 0.10, 10), mats["armor"], Vector3(0.0, 0.06, -0.02), Vector3.ZERO, flash_meshes)
	for side in [-1.0, 1.0]:
		_add_part(head, _box("rn_eye", Vector3(0.052, 0.025, 0.04)), mats["glow"], Vector3(side * 0.056, 0.13, -0.135), Vector3(0.0, 0.0, side * -14.0), flash_meshes)

	# Trailing Twin Assassin Scarf Tails
	_add_part(back, _make_cape("rn_scarf_l", 0.13, 0.08, 0.66, 0.10), mats["cloth"], Vector3(-0.07, 0.68, 0.14), Vector3(44.0, -12.0, 6.0), flash_meshes)
	_add_part(back, _make_cape("rn_scarf_r", 0.13, 0.08, 0.58, 0.10), mats["armor"], Vector3(0.08, 0.67, 0.14), Vector3(38.0, 14.0, -6.0), flash_meshes)

	# Twin Curved Shadow Daggers (Left + Right)
	var blade_mat: StandardMaterial3D = mats["glow"] if tier >= 3 else mats["steel"]
	left_arm.position = Vector3(-0.24, 0.58, -0.02)
	_add_part(left_arm, _cyl("rn_arm_l", 0.052, 0.045, 0.28, 8), mats["dark_hood"], Vector3(-0.04, -0.06, -0.10), Vector3(58.0, 0.0, 12.0), flash_meshes)
	_add_part(left_arm, _sphere("rn_hand_l", 0.055, 0.10), mats["leather"], Vector3(-0.08, -0.10, -0.22), Vector3.ZERO, flash_meshes)
	_add_part(left_arm, _cyl("rn_hilt_l", 0.024, 0.024, 0.14, 6), mats["gold"], Vector3(-0.08, -0.10, -0.24), Vector3(92.0, 0.0, 0.0), flash_meshes)
	_add_part(left_arm, _make_blade("rn_blade_l", 0.46, 0.085, 0.022), blade_mat, Vector3(-0.08, -0.10, -0.32), Vector3(-92.0, 0.0, 12.0), flash_meshes)

	right_arm.position = Vector3(0.24, 0.58, -0.02)
	_add_part(right_arm, _cyl("rn_arm_r", 0.052, 0.045, 0.28, 8), mats["dark_hood"], Vector3(0.04, -0.04, -0.06), Vector3(42.0, 0.0, -18.0), flash_meshes)
	_add_part(right_arm, _sphere("rn_hand_r", 0.055, 0.10), mats["leather"], Vector3(0.09, -0.06, -0.16), Vector3.ZERO, flash_meshes)
	_add_part(right_arm, _cyl("rn_hilt_r", 0.024, 0.024, 0.14, 6), mats["gold"], Vector3(0.10, -0.06, -0.18), Vector3(72.0, 0.0, 0.0), flash_meshes)
	_add_part(right_arm, _make_blade("rn_blade_r", 0.46, 0.085, 0.022), blade_mat, Vector3(0.10, -0.06, -0.26), Vector3(-72.0, 0.0, -12.0), flash_meshes)

	if tier >= 3:
		_add_part(crest, _make_crown("crown_mesh", 0.16, 0.15, 6), mats["gold"], Vector3(0.0, 1.02, -0.02), Vector3.ZERO, flash_meshes)


# ---------------------------------------------------------------------------
# 3. RANGER: Hooded Sharpshooter with Quiver & Drawn Bow/Arrow
# ---------------------------------------------------------------------------
static func _assemble_ranger(
	body: Node3D,
	head: Node3D,
	left_arm: Node3D,
	right_arm: Node3D,
	back: Node3D,
	crest: Node3D,
	mats: Dictionary,
	tier: int,
	flash_meshes: Array[MeshInstance3D]
) -> void:
	# Planted archer stance
	for side in [-1.0, 1.0]:
		var z_off := -0.08 if side < 0.0 else 0.08
		_add_part(body, _cyl("rg_leg", 0.068, 0.058, 0.34, 8), mats["leather"], Vector3(side * 0.12, 0.18, z_off), Vector3.ZERO, flash_meshes)
		_add_part(body, _box("rg_boot", Vector3(0.11, 0.08, 0.20)), mats["dark_hood"], Vector3(side * 0.12, 0.04, z_off - 0.03), Vector3.ZERO, flash_meshes)

	# Fitted ranger tunic + leather chest harness + belt
	var tunic_prof := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(0.17, 0.0),
		Vector2(0.21, 0.20),
		Vector2(0.20, 0.36),
		Vector2(0.13, 0.42),
		Vector2(0.0, 0.42),
	])
	_add_part(body, _make_lathe("rg_tunic", tunic_prof, 12), mats["armor"], Vector3(0.0, 0.34, 0.0), Vector3.ZERO, flash_meshes)
	_add_part(body, _cyl("rg_belt", 0.185, 0.20, 0.08, 12), mats["leather"], Vector3(0.0, 0.38, 0.0), Vector3.ZERO, flash_meshes)
	_add_part(body, _box("rg_buckle", Vector3(0.09, 0.07, 0.04)), mats["gold"], Vector3(0.0, 0.38, -0.19), Vector3.ZERO, flash_meshes)

	# Shoulder mantle
	var mantle_mat: StandardMaterial3D = mats["gold"] if tier >= 2 else mats["cloth"]
	_add_part(body, _cyl("rg_mantle", 0.18, 0.30, 0.14, 12), mantle_mat, Vector3(0.0, 0.72, 0.02), Vector3.ZERO, flash_meshes)

	# Hooded Head + Dark Cowl + Target Visor Eye + Anchored Feather Plume
	head.position = Vector3(0.0, 0.78, 0.0)
	_add_part(head, _sphere("rg_face", 0.13, 0.24), mats["skin"], Vector3(0.0, 0.11, -0.02), Vector3.ZERO, flash_meshes)
	_add_part(head, _cyl("rg_hood", 0.03, 0.185, 0.28, 12), mats["cloth"], Vector3(0.0, 0.19, 0.03), Vector3(-32.0, 0.0, 0.0), flash_meshes)
	_add_part(head, _box("rg_visor_frame", Vector3(0.22, 0.07, 0.08)), mats["dark_hood"], Vector3(0.0, 0.13, -0.12), Vector3.ZERO, flash_meshes)
	_add_part(head, _box("rg_goggles", Vector3(0.18, 0.040, 0.04)), mats["glow"], Vector3(0.0, 0.13, -0.155), Vector3.ZERO, flash_meshes)
	_add_part(head, _make_blade("rg_feather", 0.20, 0.048, 0.014), mats["gold"], Vector3(0.11, 0.16, 0.04), Vector3(-24.0, 12.0, -28.0), flash_meshes)

	# Back Cloak & Quiver full of feathered arrows
	_add_part(back, _make_cape("rg_cloak", 0.30, 0.44, 0.62, 0.10), mats["cloth"], Vector3(0.0, 0.72, 0.17), Vector3(14.0, 0.0, 0.0), flash_meshes)
	_add_part(back, _cyl("rg_quiver", 0.07, 0.055, 0.42, 8), mats["leather"], Vector3(0.14, 0.64, 0.21), Vector3(18.0, 0.0, -24.0), flash_meshes)
	for idx in 3:
		var qx := 0.11 + float(idx) * 0.03
		_add_part(back, _cyl("rg_q_arr", 0.012, 0.012, 0.16, 6), mats["wood"], Vector3(qx, 0.86, 0.25), Vector3(18.0, 0.0, -24.0), flash_meshes)
		_add_part(back, _box("rg_q_fletch", Vector3(0.04, 0.05, 0.01)), mats["glow"], Vector3(qx, 0.92, 0.27), Vector3(18.0, 0.0, -24.0), flash_meshes)

	# Left Arm holding Sculpted Recurve Bow + Glowing Nocked Arrow pointing -Z
	left_arm.position = Vector3(-0.22, 0.64, -0.06)
	_add_part(left_arm, _cyl("rg_arm_l", 0.055, 0.048, 0.32, 8), mats["leather"], Vector3(-0.02, -0.02, -0.16), Vector3(86.0, 0.0, 8.0), flash_meshes)
	_add_part(left_arm, _sphere("rg_hand_l", 0.052, 0.09), mats["leather"], Vector3(0.02, -0.01, -0.32), Vector3.ZERO, flash_meshes)
	var bow_mat: StandardMaterial3D = mats["gold"] if tier >= 2 else mats["wood"]
	_add_part(left_arm, _make_bow("rg_bow", 0.82, 0.22), bow_mat, Vector3(0.04, 0.0, -0.34), Vector3(0.0, 0.0, 8.0), flash_meshes)
	# Bowstring + Arrow
	_add_part(left_arm, _cyl("rg_string", 0.008, 0.008, 0.76, 6), mats["steel"], Vector3(0.04, 0.0, -0.16), Vector3(0.0, 0.0, 8.0), flash_meshes)
	_add_part(left_arm, _cyl("rg_arrow_shaft", 0.015, 0.015, 0.56, 6), mats["steel"], Vector3(0.04, 0.01, -0.38), Vector3(90.0, 0.0, 0.0), flash_meshes)
	_add_part(left_arm, _prism("rg_arrow_tip", Vector3(0.08, 0.12, 0.02)), mats["glow"], Vector3(0.04, 0.01, -0.68), Vector3(-90.0, 0.0, 0.0), flash_meshes)

	# Right Arm drawing bowstring cleanly
	right_arm.position = Vector3(0.20, 0.64, -0.04)
	_add_part(right_arm, _cyl("rg_arm_r", 0.055, 0.048, 0.26, 8), mats["leather"], Vector3(-0.08, -0.01, -0.08), Vector3(84.0, -34.0, 0.0), flash_meshes)
	_add_part(right_arm, _sphere("rg_hand_r", 0.050, 0.09), mats["leather"], Vector3(-0.15, 0.01, -0.16), Vector3.ZERO, flash_meshes)

	if tier >= 3:
		_add_part(crest, _make_crown("crown_mesh", 0.16, 0.15, 6), mats["gold"], Vector3(0.0, 1.08, 0.0), Vector3.ZERO, flash_meshes)


# ---------------------------------------------------------------------------
# 4. ARTILLERY: Wheeled Siege Bombard Cannon + Gunner Operator + Cannonballs
# ---------------------------------------------------------------------------
static func _assemble_artillery(
	body: Node3D,
	head: Node3D,
	_left_arm: Node3D,
	right_arm: Node3D,
	back: Node3D,
	weapon: Node3D,
	crest: Node3D,
	mats: Dictionary,
	tier: int,
	flash_meshes: Array[MeshInstance3D]
) -> void:
	# Heavy Oak & Iron Gun Carriage Chassis
	_add_part(body, _box("art_frame_l", Vector3(0.10, 0.18, 0.72)), mats["wood"], Vector3(-0.22, 0.24, 0.05), Vector3(-8.0, 0.0, 0.0), flash_meshes)
	_add_part(body, _box("art_frame_r", Vector3(0.10, 0.18, 0.72)), mats["wood"], Vector3(0.22, 0.24, 0.05), Vector3(-8.0, 0.0, 0.0), flash_meshes)
	_add_part(body, _box("art_axle_f", Vector3(0.68, 0.10, 0.12)), mats["iron"], Vector3(0.0, 0.24, -0.14), Vector3.ZERO, flash_meshes)
	_add_part(body, _box("art_axle_r", Vector3(0.56, 0.09, 0.10)), mats["iron"], Vector3(0.0, 0.17, 0.26), Vector3.ZERO, flash_meshes)

	# 4 Spoked Artillery Wheels (front big, rear smaller stabilizer wheels)
	var wheel_f := _make_wheel("art_wheel_f", 0.24, 0.08, 6)
	var wheel_r := _make_wheel("art_wheel_r", 0.17, 0.07, 6)
	for side in [-1.0, 1.0]:
		_add_part(body, wheel_f, mats["wood"], Vector3(side * 0.34, 0.24, -0.14), Vector3.ZERO, flash_meshes)
		_add_part(body, _cyl("art_hub_f", 0.07, 0.07, 0.11, 8), mats["gold"], Vector3(side * 0.34, 0.24, -0.14), Vector3(0.0, 0.0, 90.0), flash_meshes)
		_add_part(body, wheel_r, mats["wood"], Vector3(side * 0.29, 0.17, 0.26), Vector3.ZERO, flash_meshes)
		_add_part(body, _cyl("art_hub_r", 0.05, 0.05, 0.10, 8), mats["iron"], Vector3(side * 0.29, 0.17, 0.26), Vector3(0.0, 0.0, 90.0), flash_meshes)

	# Sculpted Bombard Cannon Barrel (under WeaponPivot for kickback recoil!)
	weapon.position = Vector3(0.0, 0.44, -0.06)
	weapon.rotation_degrees = Vector3(24.0, 0.0, 0.0)
	var barrel_prof := PackedVector2Array([
		Vector2(0.0, -0.34),
		Vector2(0.14, -0.34),
		Vector2(0.22, -0.22),
		Vector2(0.21, 0.0),
		Vector2(0.18, 0.28),
		Vector2(0.21, 0.38),
		Vector2(0.17, 0.42),
		Vector2(0.12, 0.42),
		Vector2(0.11, 0.26),
		Vector2(0.0, 0.26),
	])
	# Lathe axis is Y, so rotate -90 deg X so barrel points toward -Z!
	var barrel_mat: StandardMaterial3D = mats["gold"] if tier >= 3 else mats["iron"]
	_add_part(weapon, _make_lathe("art_barrel", barrel_prof, 14), barrel_mat, Vector3.ZERO, Vector3(-90.0, 0.0, 0.0), flash_meshes)
	var band_mat: StandardMaterial3D = mats["gold"] if tier >= 2 else mats["armor"]
	_add_part(weapon, _torus("art_band_1", 0.17, 0.225), band_mat, Vector3(0.0, 0.0, -0.02), Vector3(90.0, 0.0, 0.0), flash_meshes)
	_add_part(weapon, _torus("art_band_2", 0.16, 0.215), mats["gold"], Vector3(0.0, 0.0, -0.34), Vector3(90.0, 0.0, 0.0), flash_meshes)
	# Glowing molten charge in bore
	_add_part(weapon, _sphere("art_bore_glow", 0.10, 0.12), mats["glow"], Vector3(0.0, 0.0, -0.33), Vector3.ZERO, flash_meshes)

	if tier >= 2:
		# Front armored gun shield with team paint
		_add_part(body, _box("art_shield", Vector3(0.56, 0.34, 0.06)), mats["armor"], Vector3(0.0, 0.44, -0.28), Vector3(-14.0, 0.0, 0.0), flash_meshes)

	# Stacked Cannonball Pyramid next to rear wheel
	_add_part(back, _sphere("art_ball", 0.075, 0.15), mats["iron"], Vector3(-0.18, 0.08, 0.40), Vector3.ZERO, flash_meshes)
	_add_part(back, _sphere("art_ball", 0.075, 0.15), mats["iron"], Vector3(-0.04, 0.08, 0.40), Vector3.ZERO, flash_meshes)
	_add_part(back, _sphere("art_ball", 0.075, 0.15), mats["iron"], Vector3(-0.11, 0.19, 0.40), Vector3.ZERO, flash_meshes)

	# Miniature Bombardier Gunner behind the cannon
	_add_part(body, _cyl("art_op_body", 0.11, 0.14, 0.28, 10), mats["armor"], Vector3(0.16, 0.30, 0.36), Vector3.ZERO, flash_meshes)
	head.position = Vector3(0.16, 0.48, 0.36)
	_add_part(head, _sphere("art_op_helm", 0.125, 0.22), mats["steel"], Vector3(0.0, 0.06, 0.0), Vector3.ZERO, flash_meshes)
	_add_part(head, _box("art_op_goggle", Vector3(0.18, 0.055, 0.08)), mats["glow"], Vector3(0.0, 0.06, -0.10), Vector3.ZERO, flash_meshes)
	right_arm.position = Vector3(0.28, 0.38, 0.34)
	_add_part(right_arm, _cyl("art_linstock", 0.018, 0.018, 0.36, 6), mats["wood"], Vector3(0.0, 0.10, -0.12), Vector3(-35.0, 0.0, 0.0), flash_meshes)
	_add_part(right_arm, _sphere("art_spark", 0.045, 0.09), mats["glow"], Vector3(0.0, 0.25, -0.22), Vector3.ZERO, flash_meshes)

	if tier >= 3:
		_add_part(crest, _make_crown("crown_mesh", 0.18, 0.16, 6), mats["gold"], Vector3(0.0, 0.86, 0.02), Vector3.ZERO, flash_meshes)


# ---------------------------------------------------------------------------
# 5. RELAY: Astral Sun-Cleric with Solar Scepter & Orbiting Crystal Halo
# ---------------------------------------------------------------------------
static func _assemble_relay(
	body: Node3D,
	head: Node3D,
	left_arm: Node3D,
	right_arm: Node3D,
	back: Node3D,
	spin: Node3D,
	crest: Node3D,
	mats: Dictionary,
	tier: int,
	flash_meshes: Array[MeshInstance3D]
) -> void:
	# Ceremonial floating Sun-Priest robes
	var robe_prof := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(0.29, 0.0),
		Vector2(0.24, 0.22),
		Vector2(0.18, 0.44),
		Vector2(0.22, 0.62),
		Vector2(0.13, 0.70),
		Vector2(0.0, 0.70),
	])
	_add_part(body, _make_lathe("rl_robe", robe_prof, 12), mats["cloth"], Vector3(0.0, 0.08, 0.0), Vector3.ZERO, flash_meshes)
	_add_part(body, _torus("rl_base_ring", 0.26, 0.32), mats["glow"], Vector3(0.0, 0.07, 0.0), Vector3.ZERO, flash_meshes)

	# Gold & Team-Armored Chest Sash + Solar Heart Core
	_add_part(body, _cyl("rl_sash_chest", 0.20, 0.22, 0.34, 12), mats["armor"], Vector3(0.0, 0.50, 0.0), Vector3.ZERO, flash_meshes)
	_add_part(body, _cyl("rl_collar", 0.22, 0.28, 0.12, 12), mats["gold"], Vector3(0.0, 0.70, 0.0), Vector3.ZERO, flash_meshes)
	_add_part(body, _sphere("rl_heart", 0.085, 0.16), mats["glow"], Vector3(0.0, 0.56, -0.20), Vector3.ZERO, flash_meshes)

	# Mitre / Priest Sun-Crown Head
	head.position = Vector3(0.0, 0.78, 0.0)
	var mitre_prof := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(0.15, 0.0),
		Vector2(0.17, 0.14),
		Vector2(0.13, 0.28),
		Vector2(0.04, 0.40),
		Vector2(0.0, 0.42),
	])
	_add_part(head, _make_lathe("rl_mitre", mitre_prof, 10), mats["armor"], Vector3(0.0, 0.0, 0.0), Vector3.ZERO, flash_meshes)
	_add_part(head, _box("rl_visor", Vector3(0.19, 0.065, 0.08)), mats["glow"], Vector3(0.0, 0.13, -0.14), Vector3.ZERO, flash_meshes)
	_add_part(head, _torus("rl_brow", 0.14, 0.175), mats["gold"], Vector3(0.0, 0.19, 0.0), Vector3.ZERO, flash_meshes)

	# Left Arm holding Radiant Sigil Tome
	left_arm.position = Vector3(-0.24, 0.62, -0.04)
	_add_part(left_arm, _cyl("rl_arm_l", 0.055, 0.075, 0.26, 8), mats["cloth"], Vector3(-0.04, -0.06, -0.10), Vector3(58.0, 0.0, 12.0), flash_meshes)
	_add_part(left_arm, _box("rl_tome", Vector3(0.18, 0.05, 0.22)), mats["gold"], Vector3(-0.08, -0.08, -0.26), Vector3(-18.0, 0.0, 0.0), flash_meshes)
	_add_part(left_arm, _box("rl_tome_glow", Vector3(0.14, 0.03, 0.17)), mats["glow"], Vector3(-0.08, -0.05, -0.26), Vector3(-18.0, 0.0, 0.0), flash_meshes)

	# Right Arm wielding Tall Solar Beacon Staff
	right_arm.position = Vector3(0.25, 0.62, -0.04)
	_add_part(right_arm, _cyl("rl_arm_r", 0.055, 0.075, 0.26, 8), mats["cloth"], Vector3(0.04, -0.05, -0.10), Vector3(64.0, 0.0, -10.0), flash_meshes)
	_add_part(right_arm, _cyl("rl_staff", 0.026, 0.022, 0.94, 8), mats["gold"], Vector3(0.10, 0.06, -0.24), Vector3(6.0, 0.0, 0.0), flash_meshes)
	_add_part(right_arm, _torus("rl_staff_ring", 0.105, 0.145), mats["gold"], Vector3(0.10, 0.56, -0.27), Vector3(90.0, 0.0, 0.0), flash_meshes)
	_add_part(right_arm, _crystal("rl_staff_gem", 0.08, 0.14), mats["glow"], Vector3(0.10, 0.56, -0.27), Vector3.ZERO, flash_meshes)

	# Spinning Solar Astrolabe Halo & Wing Fins
	spin.position = Vector3(0.0, 0.64, 0.18)
	_add_part(spin, _torus("rl_halo", 0.34, 0.39), mats["gold"], Vector3.ZERO, Vector3(90.0, 0.0, 0.0), flash_meshes)
	for i in 4:
		var a := deg_to_rad(90.0 * float(i))
		_add_part(spin, _crystal("rl_halo_gem", 0.05, 0.10), mats["glow"], Vector3(cos(a) * 0.36, sin(a) * 0.36, 0.0), Vector3.ZERO, flash_meshes)

	if tier >= 2:
		for side in [-1.0, 1.0]:
			_add_part(back, _make_blade("rl_wing", 0.42, 0.14, 0.03), mats["gold"], Vector3(side * 0.28, 0.72, 0.14), Vector3(12.0, side * -18.0, side * -42.0), flash_meshes)
	if tier >= 3:
		_add_part(crest, _make_crown("crown_mesh", 0.16, 0.14, 6), mats["gold"], Vector3(0.0, 1.22, 0.0), Vector3.ZERO, flash_meshes)


# ---------------------------------------------------------------------------
# 6. DISRUPTOR: Horned Cryo-Arcane Warlock + Twin Tesla Coils + Stasis Orb
# ---------------------------------------------------------------------------
static func _assemble_disruptor(
	body: Node3D,
	head: Node3D,
	left_arm: Node3D,
	right_arm: Node3D,
	back: Node3D,
	spin: Node3D,
	crest: Node3D,
	mats: Dictionary,
	tier: int,
	flash_meshes: Array[MeshInstance3D]
) -> void:
	# Warlock armored greatcoat
	var coat_prof := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(0.28, 0.0),
		Vector2(0.23, 0.24),
		Vector2(0.18, 0.44),
		Vector2(0.23, 0.62),
		Vector2(0.14, 0.68),
		Vector2(0.0, 0.68),
	])
	_add_part(body, _make_lathe("ds_coat", coat_prof, 12), mats["dark_hood"], Vector3(0.0, 0.08, 0.0), Vector3.ZERO, flash_meshes)
	_add_part(body, _cyl("ds_chest", 0.21, 0.24, 0.26, 12), mats["armor"], Vector3(0.0, 0.56, 0.0), Vector3.ZERO, flash_meshes)
	_add_part(body, _cyl("ds_collar", 0.25, 0.19, 0.14, 12), mats["cloth"], Vector3(0.0, 0.72, 0.04), Vector3(12.0, 0.0, 0.0), flash_meshes)
	_add_part(body, _crystal("ds_core", 0.075, 0.13), mats["glow"], Vector3(0.0, 0.56, -0.22), Vector3.ZERO, flash_meshes)

	# Horned Arcane Helm + Glowing Rune Eyes
	head.position = Vector3(0.0, 0.78, 0.0)
	_add_part(head, _sphere("ds_helm", 0.155, 0.27), mats["armor"], Vector3(0.0, 0.12, 0.0), Vector3.ZERO, flash_meshes)
	_add_part(head, _box("ds_face", Vector3(0.20, 0.12, 0.10)), mats["dark_hood"], Vector3(0.0, 0.10, -0.11), Vector3.ZERO, flash_meshes)
	for side in [-1.0, 1.0]:
		_add_part(head, _box("ds_eye", Vector3(0.06, 0.032, 0.04)), mats["glow"], Vector3(side * 0.06, 0.12, -0.16), Vector3(0.0, 0.0, side * -14.0), flash_meshes)
		# Swept arcane horns
		_add_part(head, _cyl("ds_horn", 0.012, 0.055, 0.26, 8), mats["gold"] if tier >= 2 else mats["steel"], Vector3(side * 0.14, 0.24, 0.02), Vector3(-18.0, 0.0, side * -28.0), flash_meshes)

	# Back Twin Tesla / Cryo Stasis Coils
	for side_v in [-1.0, 1.0]:
		var side: float = float(side_v)
		var cx: float = side * 0.25
		_add_part(back, _cyl("ds_pylon", 0.045, 0.06, 0.42, 8), mats["iron"], Vector3(cx, 0.72, 0.18), Vector3(18.0, 0.0, side * -18.0), flash_meshes)
		_add_part(back, _torus("ds_coil_1", 0.055, 0.09), mats["gold"], Vector3(cx * 1.14, 0.80, 0.21), Vector3(18.0, 0.0, side * -18.0), flash_meshes)
		_add_part(back, _torus("ds_coil_2", 0.050, 0.085), mats["gold"], Vector3(cx * 1.18, 0.87, 0.23), Vector3(18.0, 0.0, side * -18.0), flash_meshes)
		_add_part(back, _sphere("ds_tip", 0.06, 0.12), mats["glow"], Vector3(cx * 1.24, 0.94, 0.25), Vector3.ZERO, flash_meshes)

	# Left Arm channeling Levitating Cryo-Stasis Orb
	left_arm.position = Vector3(-0.24, 0.60, -0.04)
	_add_part(left_arm, _cyl("ds_arm_l", 0.055, 0.072, 0.28, 8), mats["dark_hood"], Vector3(-0.04, -0.04, -0.14), Vector3(72.0, 0.0, 10.0), flash_meshes)
	spin.position = Vector3(-0.28, 0.68, -0.34)
	_add_part(spin, _crystal("ds_orb", 0.10, 0.16), mats["glow"], Vector3.ZERO, Vector3.ZERO, flash_meshes)
	_add_part(spin, _torus("ds_orb_ring", 0.15, 0.19), mats["armor"], Vector3.ZERO, Vector3(38.0, 0.0, 22.0), flash_meshes)

	# Right Arm wielding Forked Stasis Staff
	right_arm.position = Vector3(0.25, 0.60, -0.04)
	_add_part(right_arm, _cyl("ds_arm_r", 0.055, 0.072, 0.28, 8), mats["dark_hood"], Vector3(0.04, -0.04, -0.10), Vector3(60.0, 0.0, -10.0), flash_meshes)
	_add_part(right_arm, _cyl("ds_staff", 0.025, 0.022, 0.88, 8), mats["iron"], Vector3(0.09, 0.06, -0.22), Vector3(8.0, 0.0, 0.0), flash_meshes)
	_add_part(right_arm, _box("ds_prong_l", Vector3(0.032, 0.18, 0.036)), mats["steel"], Vector3(0.02, 0.54, -0.25), Vector3(8.0, 0.0, 14.0), flash_meshes)
	_add_part(right_arm, _box("ds_prong_r", Vector3(0.032, 0.18, 0.036)), mats["steel"], Vector3(0.16, 0.54, -0.25), Vector3(8.0, 0.0, -14.0), flash_meshes)
	_add_part(right_arm, _crystal("ds_staff_core", 0.065, 0.12), mats["glow"], Vector3(0.09, 0.55, -0.25), Vector3.ZERO, flash_meshes)

	if tier >= 3:
		_add_part(crest, _make_crown("crown_mesh", 0.16, 0.15, 6), mats["gold"], Vector3(0.0, 1.12, 0.0), Vector3.ZERO, flash_meshes)


# ---------------------------------------------------------------------------
# Palette & Material Factory
# ---------------------------------------------------------------------------
static func _get_palette(utype: String, tier: int, spec: String, is_friendly: bool) -> Dictionary:
	var team_tag := "ally" if is_friendly else "enemy"
	var armor_col := Color(0.18, 0.56, 0.98) if is_friendly else Color(0.92, 0.24, 0.28)
	var cloth_col := Color(0.11, 0.30, 0.66) if is_friendly else Color(0.58, 0.12, 0.16)
	var glow_col := Color(0.28, 0.94, 1.0) if is_friendly else Color(1.0, 0.44, 0.22)

	# Subtle role flavor tinting while keeping unmistakable Team Blue vs Red contrast
	match utype:
		"RUNNER":
			cloth_col = cloth_col.darkened(0.28)
		"RANGER":
			cloth_col = Color(0.12, 0.44, 0.38) if is_friendly else Color(0.54, 0.18, 0.18)
		"RELAY":
			glow_col = Color(1.0, 0.88, 0.30) if is_friendly else Color(1.0, 0.54, 0.24)
		"DISRUPTOR":
			glow_col = Color(0.45, 0.88, 1.0) if is_friendly else Color(0.98, 0.38, 0.78)
		"ARTILLERY":
			glow_col = Color(1.0, 0.72, 0.24) if is_friendly else Color(1.0, 0.38, 0.18)

	if tier >= 2:
		armor_col = armor_col.lightened(0.10)
	if spec == "OFFENSIVE":
		glow_col = glow_col.lerp(Color(1.0, 0.76, 0.22), 0.35)
	elif spec == "DEFENSIVE":
		armor_col = armor_col.lerp(Color(0.45, 0.88, 1.0), 0.22)

	return {
		"armor": _mat("armor_%s_%s_t%d_%s" % [utype, team_tag, tier, spec], armor_col, 0.34, 0.42, armor_col, 0.08),
		"cloth": _mat("cloth_%s_%s_t%d" % [utype, team_tag, tier], cloth_col, 0.78, 0.04, Color.BLACK, 0.0),
		"glow": _mat("glow_%s_%s_%s" % [utype, team_tag, spec], glow_col, 0.20, 0.10, glow_col, 0.95),
		"steel": _mat("steel", Color(0.76, 0.81, 0.88), 0.28, 0.76, Color.BLACK, 0.0),
		"iron": _mat("iron", Color(0.22, 0.25, 0.31), 0.44, 0.68, Color.BLACK, 0.0),
		"gold": _mat("gold", Color(0.96, 0.78, 0.26), 0.22, 0.84, Color(0.85, 0.62, 0.10), 0.16),
		"wood": _mat("wood", Color(0.44, 0.26, 0.14), 0.76, 0.05, Color.BLACK, 0.0),
		"leather": _mat("leather", Color(0.30, 0.19, 0.12), 0.68, 0.08, Color.BLACK, 0.0),
		"dark_hood": _mat("dark_hood", Color(0.14, 0.16, 0.22), 0.72, 0.12, Color.BLACK, 0.0),
		"skin": _mat("skin", Color(0.92, 0.76, 0.64), 0.56, 0.02, Color.BLACK, 0.0),
	}


static func _mat(
	key: String,
	albedo: Color,
	roughness: float,
	metallic: float,
	emission: Color,
	emit_energy: float
) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := HexMeshFactory.make_standard_material(albedo, roughness, metallic, emission, emit_energy)
	_mat_cache[key] = m
	return m


# ---------------------------------------------------------------------------
# Node & Custom Sculpted Mesh Helpers
# ---------------------------------------------------------------------------
static func _add_part(
	parent: Node3D,
	mesh: Mesh,
	mat: Material,
	pos: Vector3,
	rot_deg: Vector3,
	flash_meshes: Array[MeshInstance3D]
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	flash_meshes.append(mi)
	return mi


static func _box(key: String, size: Vector3) -> BoxMesh:
	var k := "box_%s_%.3f_%.3f_%.3f" % [key, size.x, size.y, size.z]
	if _mesh_cache.has(k):
		return _mesh_cache[k]
	var b := BoxMesh.new()
	b.size = size
	_mesh_cache[k] = b
	return b


static func _prism(key: String, size: Vector3) -> PrismMesh:
	var k := "prism_%s_%.3f_%.3f_%.3f" % [key, size.x, size.y, size.z]
	if _mesh_cache.has(k):
		return _mesh_cache[k]
	var p := PrismMesh.new()
	p.size = size
	_mesh_cache[k] = p
	return p


static func _cyl(key: String, top_r: float, bot_r: float, h: float, segs: int) -> CylinderMesh:
	var k := "cyl_%s_%.3f_%.3f_%.3f_%d" % [key, top_r, bot_r, h, segs]
	if _mesh_cache.has(k):
		return _mesh_cache[k]
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bot_r
	c.height = h
	c.radial_segments = segs
	_mesh_cache[k] = c
	return c


static func _sphere(key: String, r: float, h: float) -> SphereMesh:
	var k := "sph_%s_%.3f_%.3f" % [key, r, h]
	if _mesh_cache.has(k):
		return _mesh_cache[k]
	var s := SphereMesh.new()
	s.radius = r
	s.height = h
	s.radial_segments = 12
	s.rings = 8
	_mesh_cache[k] = s
	return s


static func _torus(key: String, inner_r: float, outer_r: float) -> TorusMesh:
	var k := "tor_%s_%.3f_%.3f" % [key, inner_r, outer_r]
	if _mesh_cache.has(k):
		return _mesh_cache[k]
	var t := TorusMesh.new()
	t.inner_radius = inner_r
	t.outer_radius = outer_r
	t.rings = 14
	t.ring_segments = 8
	_mesh_cache[k] = t
	return t


static func _crystal(key: String, r: float, half_h: float) -> ArrayMesh:
	var k := "cryst_%s_%.3f_%.3f" % [key, r, half_h]
	if _mesh_cache.has(k):
		return _mesh_cache[k]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.0, half_h, 0.0)
	var bot := Vector3(0.0, -half_h, 0.0)
	var ring: Array[Vector3] = []
	for i in 6:
		var a := deg_to_rad(60.0 * float(i))
		ring.append(Vector3(r * cos(a), 0.0, r * sin(a)))
	for i in 6:
		var nxt := (i + 1) % 6
		_add_tri(st, top, ring[nxt], ring[i])
		_add_tri(st, bot, ring[i], ring[nxt])
	var m := st.commit()
	_mesh_cache[k] = m
	return m


static func _make_lathe(key: String, profile: PackedVector2Array, radial_segs: int = 12) -> ArrayMesh:
	var k := "lathe_%s_%d" % [key, radial_segs]
	if _mesh_cache.has(k):
		return _mesh_cache[k]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p_idx in range(profile.size() - 1):
		var p0 := profile[p_idx]
		var p1 := profile[p_idx + 1]
		for s in radial_segs:
			var a0 := TAU * float(s) / float(radial_segs)
			var a1 := TAU * float(s + 1) / float(radial_segs)
			var v00 := Vector3(p0.x * cos(a0), p0.y, p0.x * sin(a0))
			var v01 := Vector3(p0.x * cos(a1), p0.y, p0.x * sin(a1))
			var v10 := Vector3(p1.x * cos(a0), p1.y, p1.x * sin(a0))
			var v11 := Vector3(p1.x * cos(a1), p1.y, p1.x * sin(a1))
			if p0.x > 0.0005:
				_add_tri(st, v00, v01, v10)
			if p1.x > 0.0005:
				_add_tri(st, v01, v11, v10)
	st.index()
	st.generate_normals()
	var m := st.commit()
	_mesh_cache[k] = m
	return m


static func _make_curved_shield(key: String, w: float, h: float, thick: float) -> ArrayMesh:
	var k := "shield_%s_%.2f_%.2f" % [key, w, h]
	if _mesh_cache.has(k):
		return _mesh_cache[k]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := w * 0.5
	var hh := h * 0.5
	var fz := -thick * 0.5
	var bz := thick * 0.5
	# Kite shield outline (curved top arch, tapered bottom point)
	var pts := PackedVector2Array([
		Vector2(0.0, hh * 1.05),
		Vector2(hw * 0.82, hh * 0.92),
		Vector2(hw, hh * 0.42),
		Vector2(hw * 0.72, -hh * 0.42),
		Vector2(0.0, -hh),
		Vector2(-hw * 0.72, -hh * 0.42),
		Vector2(-hw, hh * 0.42),
		Vector2(-hw * 0.82, hh * 0.92),
	])
	var f_center := Vector3(0.0, 0.05 * hh, fz - 0.05)
	var b_center := Vector3(0.0, 0.05 * hh, bz)
	for i in pts.size():
		var nxt := (i + 1) % pts.size()
		var p0 := pts[i]
		var p1 := pts[nxt]
		var curve0 := 0.03 * (1.0 - absf(p0.x) / hw)
		var curve1 := 0.03 * (1.0 - absf(p1.x) / hw)
		var f0 := Vector3(p0.x, p0.y, fz - curve0)
		var f1 := Vector3(p1.x, p1.y, fz - curve1)
		var b0 := Vector3(p0.x, p0.y, bz)
		var b1 := Vector3(p1.x, p1.y, bz)
		_add_tri(st, f_center, f1, f0)
		_add_tri(st, b_center, b0, b1)
		_add_tri(st, f0, f1, b1)
		_add_tri(st, f0, b1, b0)
	var m := st.commit()
	_mesh_cache[k] = m
	return m


static func _make_blade(key: String, length: float, width: float, thick: float) -> ArrayMesh:
	var k := "blade_%s_%.2f_%.2f" % [key, length, width]
	if _mesh_cache.has(k):
		return _mesh_cache[k]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base_l := Vector3(-width * 0.5, 0.0, 0.0)
	var base_r := Vector3(width * 0.5, 0.0, 0.0)
	var mid_l := Vector3(-width * 0.36, length * 0.62, -0.02)
	var mid_r := Vector3(width * 0.36, length * 0.62, -0.02)
	var tip := Vector3(0.0, length, -0.05)
	var ridge_b := Vector3(0.0, 0.0, thick * 0.5)
	var ridge_m := Vector3(0.0, length * 0.62, thick * 0.4 - 0.02)
	var back_b := Vector3(0.0, 0.0, -thick * 0.5)
	var back_m := Vector3(0.0, length * 0.62, -thick * 0.4 - 0.02)

	# Front faces
	_add_tri(st, base_l, mid_l, ridge_m)
	_add_tri(st, base_l, ridge_m, ridge_b)
	_add_tri(st, ridge_b, ridge_m, mid_r)
	_add_tri(st, ridge_b, mid_r, base_r)
	_add_tri(st, mid_l, tip, ridge_m)
	_add_tri(st, ridge_m, tip, mid_r)
	# Back faces
	_add_tri(st, base_l, back_m, mid_l)
	_add_tri(st, base_l, back_b, back_m)
	_add_tri(st, back_b, mid_r, back_m)
	_add_tri(st, back_b, base_r, mid_r)
	_add_tri(st, mid_l, back_m, tip)
	_add_tri(st, back_m, mid_r, tip)
	var m := st.commit()
	_mesh_cache[k] = m
	return m


static func _make_cape(key: String, top_w: float, bot_w: float, height: float, curve: float) -> ArrayMesh:
	var k := "cape_%s_%.2f_%.2f_%.2f" % [key, top_w, bot_w, height]
	if _mesh_cache.has(k):
		return _mesh_cache[k]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 4
	var thick := 0.025
	var grid_f: Array = []
	var grid_b: Array = []
	for r in rows + 1:
		var t := float(r) / float(rows)
		var w := lerpf(top_w, bot_w, t) * 0.5
		var y := -t * height
		var z := sin(t * PI * 0.85) * curve
		var row_f: Array[Vector3] = [Vector3(-w, y, z), Vector3(0.0, y, z + 0.03), Vector3(w, y, z)]
		var row_b: Array[Vector3] = [Vector3(-w, y, z - thick), Vector3(0.0, y, z + 0.03 - thick), Vector3(w, y, z - thick)]
		grid_f.append(row_f)
		grid_b.append(row_b)
	for r in rows:
		for c in 2:
			_add_tri(st, grid_f[r][c], grid_f[r + 1][c], grid_f[r + 1][c + 1])
			_add_tri(st, grid_f[r][c], grid_f[r + 1][c + 1], grid_f[r][c + 1])
			_add_tri(st, grid_b[r][c], grid_b[r + 1][c + 1], grid_b[r + 1][c])
			_add_tri(st, grid_b[r][c], grid_b[r][c + 1], grid_b[r + 1][c + 1])
	st.index()
	st.generate_normals()
	var m := st.commit()
	_mesh_cache[k] = m
	return m


static func _make_wheel(key: String, radius: float, thickness: float, spokes: int) -> ArrayMesh:
	var k := "wheel_%s_%.2f_%.2f_%d" % [key, radius, thickness, spokes]
	if _mesh_cache.has(k):
		return _mesh_cache[k]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer_r := radius
	var inner_r := radius * 0.76
	var hw := thickness * 0.5
	var segs := 24
	# Wheel rim in YZ plane (rolling along Z, axle along X)
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var o0r := Vector3(hw, outer_r * sin(a0), outer_r * cos(a0))
		var o1r := Vector3(hw, outer_r * sin(a1), outer_r * cos(a1))
		var i0r := Vector3(hw, inner_r * sin(a0), inner_r * cos(a0))
		var i1r := Vector3(hw, inner_r * sin(a1), inner_r * cos(a1))
		var o0l := Vector3(-hw, outer_r * sin(a0), outer_r * cos(a0))
		var o1l := Vector3(-hw, outer_r * sin(a1), outer_r * cos(a1))
		var i0l := Vector3(-hw, inner_r * sin(a0), inner_r * cos(a0))
		var i1l := Vector3(-hw, inner_r * sin(a1), inner_r * cos(a1))
		# Outer & inner faces
		_add_tri(st, o0r, o1r, o1l)
		_add_tri(st, o0r, o1l, o0l)
		_add_tri(st, i0l, i1l, i1r)
		_add_tri(st, i0l, i1r, i0r)
		# Side faces
		_add_tri(st, i0r, o0r, o1r)
		_add_tri(st, i0r, o1r, i1r)
		_add_tri(st, i0l, o1l, o0l)
		_add_tri(st, i0l, i1l, o1l)
	# Spokes
	var sw := radius * 0.08
	var sh := thickness * 0.34
	for s in spokes:
		var a := TAU * float(s) / float(spokes)
		var dir := Vector3(0.0, sin(a), cos(a))
		var perp := Vector3(0.0, -cos(a), sin(a)) * sw
		var p0 := dir * (radius * 0.14)
		var p1 := dir * (inner_r + 0.01)
		_add_box_bar(st, p0, p1, perp, Vector3(sh, 0.0, 0.0))
	var m := st.commit()
	_mesh_cache[k] = m
	return m


static func _make_bow(key: String, span: float, depth: float) -> ArrayMesh:
	var k := "bow_%s_%.2f_%.2f" % [key, span, depth]
	if _mesh_cache.has(k):
		return _mesh_cache[k]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	var steps := 10
	for i in steps + 1:
		var t := (float(i) / float(steps)) * 2.0 - 1.0 # -1..+1
		var y := t * (span * 0.5)
		var z := -depth * (1.0 - t * t) + 0.06 * sin(absf(t) * PI)
		pts.append(Vector3(0.0, y, z))
	for i in steps:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var thick := 0.022 * (1.0 - 0.35 * absf(float(i - steps / 2)) / float(steps / 2))
		_add_box_bar(st, p0, p1, Vector3(thick, 0.0, 0.0), Vector3(0.0, 0.0, thick))
	var m := st.commit()
	_mesh_cache[k] = m
	return m


static func _make_crown(key: String, radius: float, height: float, points: int = 6) -> ArrayMesh:
	var k := "crown_%s_%.2f_%.2f_%d" % [key, radius, height, points]
	if _mesh_cache.has(k):
		return _mesh_cache[k]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner := radius * 0.78
	var band_h := height * 0.35
	var segs := points * 2
	for i in segs:
		var nxt := (i + 1) % segs
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(nxt) / float(segs)
		var top_h0 := height if (i % 2 == 0) else band_h
		var top_h1 := height if (nxt % 2 == 0) else band_h
		var bo0 := Vector3(radius * cos(a0), 0.0, radius * sin(a0))
		var bo1 := Vector3(radius * cos(a1), 0.0, radius * sin(a1))
		var to0 := Vector3(radius * cos(a0), top_h0, radius * sin(a0))
		var to1 := Vector3(radius * cos(a1), top_h1, radius * sin(a1))
		var bi0 := Vector3(inner * cos(a0), 0.0, inner * sin(a0))
		var bi1 := Vector3(inner * cos(a1), 0.0, inner * sin(a1))
		var ti0 := Vector3(inner * cos(a0), top_h0, inner * sin(a0))
		var ti1 := Vector3(inner * cos(a1), top_h1, inner * sin(a1))
		_add_tri(st, bo0, to0, to1)
		_add_tri(st, bo0, to1, bo1)
		_add_tri(st, bi0, ti1, ti0)
		_add_tri(st, bi0, bi1, ti1)
		_add_tri(st, to0, ti0, ti1)
		_add_tri(st, to0, ti1, to1)
	var m := st.commit()
	_mesh_cache[k] = m
	return m


static func _add_box_bar(st: SurfaceTool, p0: Vector3, p1: Vector3, u: Vector3, v: Vector3) -> void:
	var a0 := p0 - u - v
	var b0 := p0 + u - v
	var c0 := p0 + u + v
	var d0 := p0 - u + v
	var a1 := p1 - u - v
	var b1 := p1 + u - v
	var c1 := p1 + u + v
	var d1 := p1 - u + v
	_add_tri(st, a0, a1, b1); _add_tri(st, a0, b1, b0)
	_add_tri(st, b0, b1, c1); _add_tri(st, b0, c1, c0)
	_add_tri(st, c0, c1, d1); _add_tri(st, c0, d1, d0)
	_add_tri(st, d0, d1, a1); _add_tri(st, d0, a1, a0)


static func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-10:
		n = Vector3.UP
	else:
		n = n.normalized()
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_normal(n)
	st.add_vertex(c)
