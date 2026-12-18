extends Node
## End-to-end headless UX flow test for BattleScene (Phase A: Bo5, Star-Stacking, Direct Elimination).


func _ready() -> void:
	LocalizationManager.set_locale("en-US", false)
	var packed: PackedScene = load("res://scenes/match/BattleScene.tscn")
	assert(packed != null)
	var scene: Node = packed.instantiate()
	add_child(scene)

	var snap := {
		"match_id": "m_test",
		"round_number": 1,
		"phase": "PLANNING",
		"player_side": "A",
		"planning_remaining_ms": 18000,
		"round_wins": {"A": 0, "B": 0},
		"deployments_used": 2,
		"max_deployments_per_round": 3,
		"board_units_count": 2,
		"max_board_units": 5,
		"enable_objectives": false,
		"rerolls_remaining": 1,
		"locked": false,
		"opponent_locked": false,
		"opponent_connected": true,
		"legal_deployment_cells": [
			{"q": 0, "r": -3}, {"q": 1, "r": -3}, {"q": 2, "r": -3}, {"q": 3, "r": -3},
			{"q": -1, "r": -2}, {"q": 0, "r": -2}, {"q": 1, "r": -2}, {"q": 2, "r": -2}, {"q": 3, "r": -2},
		],
		"visible_units": [
			{
				"unit_id": "u_g1", "owner_side": "A", "unit_type": "GUARDIAN", "tier": 1,
				"specialization": "NONE", "position": {"q": 0, "r": -2},
				"max_hp": 180, "current_hp": 180, "damage": 18, "attack_range": 1, "armor": 0, "alive": true,
			},
			{
				"unit_id": "u_g2", "owner_side": "A", "unit_type": "GUARDIAN", "tier": 1,
				"specialization": "NONE", "position": {"q": 1, "r": -2},
				"max_hp": 180, "current_hp": 180, "damage": 18, "attack_range": 1, "armor": 0, "alive": true,
			},
		],
		"mergeable_pairs": [["u_g1", "u_g2"]],
		"active_offer": {
			"slot_index": 3,
			"options": [
				{"unit_type": "GUARDIAN", "role": "TANK_AND_DEFENSIVE_FORMATION_SUPPORT", "max_hp": 180, "damage": 18, "attack_range": 1},
				{"unit_type": "RANGER", "role": "LONG_RANGE_DAMAGE", "max_hp": 95, "damage": 22, "attack_range": 3},
				{"unit_type": "ARTILLERY", "role": "AREA_DAMAGE", "max_hp": 110, "damage": 28, "attack_range": 2},
			],
		},
	}

	scene.call("_on_match_snapshot", snap)

	var round_lbl: Label = scene.get_node("%RoundLabel")
	assert("1/5" in round_lbl.text, "Expected Bo5 ROUND 1/5, got: %s" % round_lbl.text)
	var guide_lbl: Label = scene.get_node("%MessageLabel")
	assert("RANK-UP READY" in guide_lbl.text, "Expected rank-up banner, got: %s" % guide_lbl.text)
	var merge_btn: Button = scene.get_node("%MergeBtn")
	assert(not merge_btn.disabled, "Merge button must enable automatically when mergeable pair exists")

	# Verify all 6 troop shop portraits load and DraftCard shows portrait + stack upgrade badge
	for ut in ["GUARDIAN", "RUNNER", "RANGER", "ARTILLERY", "RELAY", "DISRUPTOR"]:
		assert(HeroCatalogUI.portrait_texture(ut) != null, "Portrait texture missing for %s" % ut)
	var card0 := scene.get_node("%DraftCard0")
	assert((card0.get_node("%PortraitTexture") as TextureRect).texture != null, "DraftCard0 must display troop portrait")
	assert((card0.get_node("%UpgradeBadge") as Control).visible, "Guardian card must show Rank Up badge when Guardian exists on board")
	var card1 := scene.get_node("%DraftCard1")
	assert(not (card1.get_node("%UpgradeBadge") as Control).visible, "Ranger card should not show Rank Up badge")

	# Select Guardian card -> banner must guide player to tap blue hex or GOLD matching hero
	scene.call("_on_draft_card_chosen", 0)
	assert("GOLD" in guide_lbl.text, "Expected stack rank-up prompt after selecting matching card, got: %s" % guide_lbl.text)
	assert((scene.get_node("%ClearSelBtn") as Control).visible, "Clear button must show when card is selected")

	# Deselect card, then select unit -> inspect text, portrait & skill update
	scene.call("_on_draft_card_chosen", 0)
	scene.call("_on_unit_selected", "u_g1")
	var info_lbl: Label = scene.get_node("%UnitInfoLabel")
	assert("Guardian" in info_lbl.text, "Expected Guardian in inspector, got: %s" % info_lbl.text)
	assert("Aegis Shield" in (scene.get_node("%UnitSkillLabel") as Label).text, "Expected Guardian skill in inspector")
	assert((scene.get_node("%InspectorPortrait") as TextureRect).texture != null, "Inspector must show selected hero portrait")
	(scene.get_node("%ClearSelBtn") as Button).emit_signal("pressed")
	assert(not (scene.get_node("%ClearSelBtn") as Control).visible, "Clear button must hide after clearing selection")

	# Verify 2.5D Battlefield3D world <-> axial coordinate roundtrip & drag ghost preview
	var bf: Battlefield3D = scene.get_node("Battlefield3D")
	for c in [Vector2i(0, -2), Vector2i(-1, -2), Vector2i(2, -3), Vector2i(0, 0), Vector2i(-2, 0)]:
		var wp := bf.coord_to_world_3d(c, 0.14)
		assert(bf.world_3d_to_coord(wp) == c, "World->coord roundtrip failed for %s" % str(c))

	scene.call("_on_card_drag_started", 0, Vector2(200, 700))
	scene.call("_on_card_drag_moved", 0, Vector2(240, 400))
	bf.show_drag_preview(Vector2i(0, -2), "GUARDIAN", 2, "STACK", "★ RANK UP!")
	scene.call("_on_card_drag_ended", 0, Vector2(20, 20))
	assert(not (scene.get_node("%DragCursorPill") as Control).visible, "Drag pill must hide after drop")

	# Toggle Help overlay
	var help_btn: Button = scene.get_node("%HelpBtn")
	var help_overlay: PanelContainer = scene.get_node("%HelpOverlay")
	help_btn.emit_signal("pressed")
	assert(help_overlay.visible, "Help overlay should open on ? press")

	# Transition to BATTLE and verify pure elimination Combat HUD
	scene.call("_on_phase_changed", {
		"phase": "BATTLE",
		"battle_snapshot": {
			"tick": 0,
			"max_ticks": 90,
			"units": [
				{
					"unit_id": "u_g1", "owner_side": "A", "unit_type": "GUARDIAN", "tier": 3,
					"specialization": "NONE", "position": {"q": 0, "r": -2},
					"max_hp": 432, "current_hp": 432, "attack_range": 1, "energy": 0, "max_energy": 4, "shield_hp": 0, "alive": true,
				},
				{
					"unit_id": "u_b1", "owner_side": "B", "unit_type": "RUNNER", "tier": 1,
					"specialization": "NONE", "position": {"q": 0, "r": 2},
					"max_hp": 80, "current_hp": 80, "attack_range": 2, "energy": 0, "max_energy": 4, "shield_hp": 0, "alive": true,
				},
			],
		},
	})
	assert(not help_overlay.visible, "Help overlay should auto-hide when battle starts")
	assert(scene.get_node("%CombatDock").visible, "CombatDock must be visible in BATTLE phase")
	assert(not scene.get_node("%ObjectiveStatusRow").visible, "Objective row must be hidden in pure elimination mode")

	# Verify tapping any unit during battle shows its attack range
	scene.call("_on_unit_selected", "u_b1")
	assert(bf._combat_range_val == 2 and bf._selected_combat_unit_id == "u_b1", "Tapping enemy unit must show attack range")
	scene.call("_on_tile_selected", Vector2i(0, 0))
	assert(bf._combat_range_val == 0, "Tapping empty tile must clear attack range preview")

	scene.call("_on_battle_event_batch", [
		{"tick": 4, "event_type": "SkillCast", "payload": {"unit_id": "u_g1", "unit_type": "GUARDIAN", "skill_name": "AEGIS_BULWARK", "target_id": "u_g1", "affected_ids": ["u_g1"], "energy": 0, "max_energy": 4, "shield_hp": 108}},
		{"tick": 6, "event_type": "UnitHealed", "payload": {"caster_id": "u_g1", "target_id": "u_g1", "amount": 20, "remaining_hp": 432, "max_hp": 432}},
	])
	assert("Aegis Shield" in (scene.get_node("%CombatLogLabel") as Label).text, "Expected SkillCast in combat feed")
	assert("+20" in (scene.get_node("%CombatLogLabel") as Label).text, "Expected UnitHealed in combat feed")
	scene.call("_on_battle_event_batch", [
		{"tick": 10, "event_type": "UnitDied", "payload": {"unit_id": "u_b1", "owner_side": "B"}},
	])
	assert("1" in (scene.get_node("%CombatYouScore") as Label).text)
	assert("0" in (scene.get_node("%CombatEnemyScore") as Label).text)
	assert("1 vs 0" in (scene.get_node("%CombatScoreLabel") as Label).text)

	# Verify Persian RTL switch on live BattleScene
	LocalizationManager.set_locale("fa-IR", false)
	var hud_root: Control = scene.get_node("HUDLayer/RootControl")
	assert(hud_root.layout_direction == Control.LAYOUT_DIRECTION_RTL)

	remove_child(scene)
	scene.free()
	LocalizationManager.set_locale("fa-IR", false)
	print("GODOT_BATTLE_SCENE_UX_OK (Bo5, Star-Stacking, Elimination Combat HUD, RTL verified)")
	get_tree().quit(0)
