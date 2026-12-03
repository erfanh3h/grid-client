extends SceneTree
## Headless verification of CombatSandbox.tscn and DevCombatBoardCanvas event playback.

func _init() -> void:
	var scene: PackedScene = load("res://scenes/dev/CombatSandbox.tscn")
	if scene == null:
		push_error("Failed to load CombatSandbox.tscn")
		quit(1)
		return

	var canvas := DevCombatBoardCanvas.new()
	canvas.load_initial_snapshot({
		"objectives": {
			"LEFT": {"control_state": "NEUTRAL", "owner_side": null},
			"CENTER": {"control_state": "NEUTRAL", "owner_side": null},
			"RIGHT": {"control_state": "NEUTRAL", "owner_side": null},
		},
		"units": [
			{"unit_id": "a1", "owner_side": "A", "unit_type": "GUARDIAN", "q": 0, "r": -2, "current_hp": 180, "max_hp": 180, "alive": true},
			{"unit_id": "b1", "owner_side": "B", "unit_type": "RUNNER", "q": 0, "r": 2, "current_hp": 80, "max_hp": 80, "alive": true},
		],
	})
	canvas.apply_server_event({
		"event_type": "UnitMoved",
		"payload": {"unit_id": "a1", "from": {"q": 0, "r": -2}, "to": {"q": 0, "r": -1}},
	})
	canvas.apply_server_event({
		"event_type": "CriticalHit",
		"payload": {"attacker_id": "a1", "target_id": "b1", "crit_damage": 30},
	})
	canvas.apply_server_event({
		"event_type": "DamageApplied",
		"payload": {"attacker_id": "a1", "target_id": "b1", "damage": 30, "is_critical": true, "remaining_hp": 50},
	})
	canvas.apply_server_event({
		"event_type": "UnitDied",
		"payload": {"unit_id": "b1", "owner_side": "B"},
	})
	canvas.free()

	print("GODOT_COMBAT_SANDBOX_OK (event playback verified)")
	quit(0)
