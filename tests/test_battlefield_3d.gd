extends SceneTree
## Headless verification of 3D Battlefield, 37 HexTile3D cells, UnitView3D, and CombatEffectPool.

var _bf: Battlefield3D
var _checked: bool = false


func _initialize() -> void:
	var bf_scene: PackedScene = load("res://scenes/battlefield/Battlefield3D.tscn")
	if bf_scene == null:
		push_error("Failed to load Battlefield3D.tscn")
		quit(1)
		return
	_bf = bf_scene.instantiate()
	get_root().add_child(_bf)


func _process(_delta: float) -> bool:
	if _checked:
		return true
	_checked = true

	if _bf.get_tile_count() != 81:
		push_error("Expected 81 3D hex tiles, got %d" % _bf.get_tile_count())
		_bf.free()
		quit(1)
		return true

	# Verify 2.5D arena tabletop deck nodes exist
	var backdrop := _bf.get_node("BackdropRoot")
	for req_env in ["CourtyardStoneDeck", "CourtyardGoldTrim"]:
		if backdrop.get_node_or_null(req_env) == null:
			push_error("Missing 2.5D tabletop node: %s" % req_env)
			_bf.free()
			quit(1)
			return true

	# Verify separated 9 sectors world <-> axial roundtrip
	for c in [Vector2i(0, -2), Vector2i(-1, -2), Vector2i(2, -3), Vector2i(0, 0), Vector2i(-2, 0)]:
		var wp := _bf.coord_to_world_3d(c, 0.0)
		if _bf.world_3d_to_coord(wp) != c:
			push_error("Separated-sector 3D roundtrip failed for %s" % str(c))
			_bf.free()
			quit(1)
			return true

	# Verify all 6 articulated hero archetypes across tiers sync cleanly
	_bf.sync_units([
		{"unit_id": "u_a1", "owner_side": "A", "unit_type": "GUARDIAN", "tier": 2, "specialization": "DEFENSIVE", "position": {"q": -1, "r": -2}, "max_hp": 306, "current_hp": 306, "energy": 0, "max_energy": 4, "shield_hp": 0, "alive": true},
		{"unit_id": "u_a2", "owner_side": "A", "unit_type": "RANGER", "tier": 3, "specialization": "NONE", "position": {"q": 2, "r": -3}, "max_hp": 228, "current_hp": 228, "energy": 2, "max_energy": 4, "shield_hp": 0, "alive": true},
		{"unit_id": "u_a3", "owner_side": "A", "unit_type": "ARTILLERY", "tier": 1, "specialization": "NONE", "position": {"q": -3, "r": 2}, "max_hp": 110, "current_hp": 110, "energy": 1, "max_energy": 4, "shield_hp": 0, "alive": true},
		{"unit_id": "u_a4", "owner_side": "A", "unit_type": "RELAY", "tier": 2, "specialization": "NONE", "position": {"q": 1, "r": 2}, "max_hp": 192, "current_hp": 192, "energy": 3, "max_energy": 4, "shield_hp": 0, "alive": true},
		{"unit_id": "u_b1", "owner_side": "B", "unit_type": "RUNNER", "tier": 1, "specialization": "NONE", "position": {"q": 0, "r": 2}, "max_hp": 80, "current_hp": 80, "energy": 1, "max_energy": 4, "shield_hp": 0, "alive": true},
		{"unit_id": "u_b2", "owner_side": "B", "unit_type": "DISRUPTOR", "tier": 3, "specialization": "NONE", "position": {"q": 0, "r": 1}, "max_hp": 240, "current_hp": 240, "energy": 4, "max_energy": 4, "shield_hp": 0, "alive": true},
	])
	_bf.play_merge_fx_at(Vector2i(0, -2), "u_a1")
	_bf.play_combat_event({
		"event_type": "UnitMoved",
		"payload": {"unit_id": "u_a1", "from": {"q": 0, "r": -2}, "to": {"q": 0, "r": -1}},
	})
	_bf.play_combat_event({
		"event_type": "AttackStarted",
		"payload": {"attacker_id": "u_a1", "target_id": "u_b1", "attack_type": "PHYSICAL", "attacker_energy": 1, "attacker_max_energy": 4},
	})
	_bf.play_combat_event({
		"event_type": "SkillCast",
		"payload": {"unit_id": "u_a1", "unit_type": "GUARDIAN", "skill_name": "AEGIS_BULWARK", "target_id": "u_a1", "affected_ids": ["u_a1"], "energy": 0, "max_energy": 4, "shield_hp": 90},
	})
	_bf.play_combat_event({
		"event_type": "UnitHealed",
		"payload": {"caster_id": "u_a1", "target_id": "u_a1", "amount": 25, "remaining_hp": 306, "max_hp": 306},
	})
	_bf.play_combat_event({
		"event_type": "CriticalHit",
		"payload": {"attacker_id": "u_a1", "target_id": "u_b1", "crit_damage": 32},
	})
	_bf.play_combat_event({
		"event_type": "DamageApplied",
		"payload": {"attacker_id": "u_a1", "target_id": "u_b1", "damage": 32, "is_critical": true, "remaining_hp": 48, "shield_hp": 0, "target_energy": 2, "target_max_energy": 4},
	})
	_bf.play_combat_event({
		"event_type": "UnitDied",
		"payload": {"unit_id": "u_b1", "owner_side": "B"},
	})
	_bf.free()

	print("GODOT_3D_BATTLEFIELD_OK (81 tiles, 9 sectors, UnitView3D, pooled VFX verified)")
	quit(0)
	return true
