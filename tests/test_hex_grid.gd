extends SceneTree
## Headless unit tests for Godot HexGridUtility verifying 1:1 parity with Python hex_grid.py.

var _failures: int = 0


func _assert_true(condition: bool, message: String) -> void:
	if not condition:
		push_error("ASSERT FAILED: %s" % message)
		_failures += 1


func _assert_eq(actual: Variant, expected: Variant, message: String) -> void:
	if actual != expected:
		push_error("ASSERT FAILED: %s (expected=%s, actual=%s)" % [message, str(expected), str(actual)])
		_failures += 1


func _init() -> void:
	_test_37_cells_and_rows()
	_test_validity_boundaries()
	_test_six_directions_and_neighbors()
	_test_distance_symmetry_and_vectors()
	_test_objectives_and_deployment_zones()
	_test_rotation_and_world_projection()

	if _failures > 0:
		push_error("GODOT_HEX_TESTS_FAILED failures=%d" % _failures)
		quit(1)
		return

	print("GODOT_HEX_TESTS_OK (all assertions passed)")
	quit(0)


func _test_37_cells_and_rows() -> void:
	var coords := HexGridUtility.all_coordinates()
	_assert_eq(coords.size(), 81, "Board must contain exactly 81 cells (9x9 sectors)")

	var unique := {}
	for c in coords:
		unique[c] = true
	_assert_eq(unique.size(), 81, "All 81 cells must be unique")

	for r in range(-4, 5):
		_assert_eq(HexGridUtility.row_coordinates(r).size(), 9, "Row %d cell count" % r)


func _test_validity_boundaries() -> void:
	_assert_true(HexGridUtility.is_valid(Vector2i(0, 0)), "Center valid")
	_assert_true(HexGridUtility.is_valid(Vector2i(3, -3)), "Cell (3,-3) valid")
	_assert_true(not HexGridUtility.is_valid(Vector2i(6, 0)), "(6,0) invalid")
	_assert_true(not HexGridUtility.is_valid(Vector2i(0, 5)), "(0,5) invalid")


func _test_six_directions_and_neighbors() -> void:
	var center_nbrs := HexGridUtility.neighbors(Vector2i(0, 0))
	_assert_eq(center_nbrs.size(), 6, "Center has 6 neighbors")
	_assert_eq(HexGridUtility.neighbors(HexGridUtility.from_offset(-4, -4)).size(), 2, "Corner (-4,-4) has 2 neighbors")

	for cell in HexGridUtility.all_coordinates():
		var nbrs := HexGridUtility.neighbors(cell)
		_assert_true(nbrs.size() >= 2 and nbrs.size() <= 6, "Neighbor count in 2..6")
		for nbr in nbrs:
			_assert_true(HexGridUtility.is_adjacent(cell, nbr), "Neighbor is distance 1")
			_assert_true(HexGridUtility.neighbors(nbr).has(cell), "Neighbor symmetry")


func _test_distance_symmetry_and_vectors() -> void:
	var all_cells := HexGridUtility.all_coordinates()
	for a in all_cells:
		_assert_eq(HexGridUtility.distance(a, a), 0, "Self distance is 0")
		for b in all_cells:
			_assert_eq(HexGridUtility.distance(a, b), HexGridUtility.distance(b, a), "Distance symmetry")

	# Shared parity vectors matching server/tests/test_hex_grid.py
	_assert_eq(HexGridUtility.distance(Vector2i(-2, 0), Vector2i(2, 0)), 4, "Left to Right")
	_assert_eq(HexGridUtility.distance(Vector2i(-2, 0), Vector2i(0, 0)), 2, "Left to Center")
	_assert_eq(HexGridUtility.distance(Vector2i(1, -1), Vector2i(-1, 1)), 2, "(1,-1) to (-1,1)")


func _test_objectives_and_deployment_zones() -> void:
	_assert_eq(HexGridUtility.get_objective_id(Vector2i(-2, 0)), "LEFT", "LEFT objective")
	_assert_eq(HexGridUtility.get_objective_id(Vector2i(0, 0)), "CENTER", "CENTER objective")
	_assert_eq(HexGridUtility.get_objective_id(Vector2i(2, 0)), "RIGHT", "RIGHT objective")

	var zone_a := HexGridUtility.deployment_zone("A")
	var zone_b := HexGridUtility.deployment_zone("B")
	_assert_eq(zone_a.size(), 45, "Player A zone has 45 cells (4x9 + 9 common)")
	_assert_eq(zone_b.size(), 45, "Player B zone has 45 cells (4x9 + 9 common)")
	_assert_eq(HexGridUtility.get_sector_owner(Vector2i(-1, -2)), "A", "Sector (0,0) belongs to A")
	_assert_eq(HexGridUtility.get_sector_owner(Vector2i(0, -2)), "B", "Sector (0,1) belongs to B")
	_assert_eq(HexGridUtility.get_sector_owner(Vector2i(0, 0)), "COMMON", "Center (1,1) is COMMON")


func _test_rotation_and_world_projection() -> void:
	for c in HexGridUtility.all_coordinates():
		var rot := HexGridUtility.rotate_180(c)
		_assert_true(HexGridUtility.is_valid(rot), "Rotated coord valid")
		_assert_eq(HexGridUtility.rotate_180(rot), c, "Double rotation is identity")
		_assert_eq(HexGridUtility.from_player_view(HexGridUtility.to_player_view(c, "B"), "B"), c, "View B roundtrip")

		var world_pt := HexGridUtility.axial_to_world(c, 48.0)
		var picked := HexGridUtility.world_to_axial(world_pt, 48.0)
		_assert_eq(picked, c, "axial_to_world -> world_to_axial roundtrip")
