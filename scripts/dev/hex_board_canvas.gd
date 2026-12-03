class_name DevHexBoardCanvas
extends Control
## Development-only 2D pointy-topped 37-hex board renderer and pointer picker.
## Uses HexGridUtility exclusively for geometry, zones, objectives, and rotation.

signal hex_clicked(coord: Vector2i)

var units_by_coord: Dictionary = {}  # Vector2i -> Dictionary (unit payload from Python)
var selected_unit_coord: Vector2i = Vector2i(999, 999)
var merge_partner_coord: Vector2i = Vector2i(999, 999)
var mergeable_coords: Array[Vector2i] = []
var legal_deploy_coords: Array[Vector2i] = []
var active_player_side: String = "A"
var rotate_for_player_b: bool = false


func update_board_state(
	p_units: Array,
	p_legal_deploy: Array,
	p_selected_coord: Vector2i,
	p_merge_partner_coord: Vector2i,
	p_mergeable_coords: Array[Vector2i],
	p_side: String,
	p_rotate_b: bool
) -> void:
	units_by_coord.clear()
	for u in p_units:
		var pos: Dictionary = u.get("position", {})
		if not pos.is_empty():
			var c := Vector2i(int(pos["q"]), int(pos["r"]))
			units_by_coord[c] = u

	legal_deploy_coords.clear()
	for c_dict in p_legal_deploy:
		legal_deploy_coords.append(Vector2i(int(c_dict["q"]), int(c_dict["r"])))

	selected_unit_coord = p_selected_coord
	merge_partner_coord = p_merge_partner_coord
	mergeable_coords = p_mergeable_coords.duplicate()
	active_player_side = p_side
	rotate_for_player_b = p_rotate_b
	queue_redraw()


func _compute_hex_size() -> float:
	var min_dim: float = minf(size.x / 12.6, size.y / 11.4)
	return clampf(min_dim, 18.0, 48.0)


func _board_center() -> Vector2:
	return size * 0.5


func _view_side() -> String:
	return "B" if (rotate_for_player_b and active_player_side == "B") else "A"


func _gui_input(event: InputEvent) -> void:
	var pressed := false
	var local_pos := Vector2.ZERO
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		pressed = true
		local_pos = event.position
	elif event is InputEventScreenTouch and event.pressed:
		pressed = true
		local_pos = event.position
	if not pressed:
		return

	var hex_size := _compute_hex_size()
	var rel := local_pos - _board_center()
	var view_coord := HexGridUtility.world_to_axial(rel, hex_size)
	if not HexGridUtility.is_valid(view_coord):
		return
	var canonical := HexGridUtility.from_player_view(view_coord, _view_side())
	hex_clicked.emit(canonical)


func _draw() -> void:
	var hex_size := _compute_hex_size()
	var center := _board_center()
	var view_side := _view_side()
	var font := ThemeDB.fallback_font

	for canonical in HexGridUtility.all_coordinates():
		var view_coord := HexGridUtility.to_player_view(canonical, view_side)
		var pos := center + HexGridUtility.axial_to_world(view_coord, hex_size)
		var pts := _hex_polygon(pos, hex_size * 0.94)

		var fill := Color(0.12, 0.15, 0.21, 1.0)
		var border := Color(0.28, 0.34, 0.45, 1.0)
		var border_w := 1.6

		if HexGridUtility.is_in_deployment_zone(canonical, "A"):
			fill = Color(0.11, 0.20, 0.34, 1.0)
		elif HexGridUtility.is_in_deployment_zone(canonical, "B"):
			fill = Color(0.30, 0.14, 0.18, 1.0)

		if HexGridUtility.is_objective(canonical):
			fill = Color(0.24, 0.22, 0.12, 1.0)
			border = Color(0.92, 0.76, 0.26, 1.0)
			border_w = 2.6

		if legal_deploy_coords.has(canonical):
			border = Color(0.35, 0.72, 0.95, 0.9)
			border_w = 2.0

		if mergeable_coords.has(canonical):
			border = Color(0.25, 0.92, 0.50, 1.0)
			border_w = 3.2

		if canonical == selected_unit_coord or canonical == merge_partner_coord:
			border = Color(1.0, 0.95, 0.35, 1.0)
			border_w = 3.6

		draw_colored_polygon(pts, fill)
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, border, border_w, true)

		var obj_id := HexGridUtility.get_objective_id(canonical)
		if not obj_id.is_empty():
			draw_string(
				font,
				pos + Vector2(-hex_size * 0.26, -hex_size * 0.42),
				obj_id.substr(0, 1),
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				maxi(10, int(hex_size * 0.32)),
				Color(0.98, 0.85, 0.35, 0.95)
			)

		if units_by_coord.has(canonical):
			_draw_unit(pos, hex_size, units_by_coord[canonical], font)


func _draw_unit(pos: Vector2, hex_size: float, u: Dictionary, font: Font) -> void:
	var side := str(u.get("owner_side", "A"))
	var unit_type := str(u.get("unit_type", ""))
	var tier := int(u.get("tier", 1))
	var spec := str(u.get("specialization", "NONE"))

	var base_color := Color(0.22, 0.58, 0.96, 1.0) if side == "A" else Color(0.94, 0.36, 0.36, 1.0)
	if tier == 2:
		base_color = base_color.lightened(0.18)

	var r := hex_size * 0.48
	match unit_type:
		"GUARDIAN":
			var sq := PackedVector2Array([
				pos + Vector2(-r, -r * 0.8),
				pos + Vector2(r, -r * 0.8),
				pos + Vector2(r, r * 0.8),
				pos + Vector2(-r, r * 0.8),
			])
			draw_colored_polygon(sq, base_color)
		"RUNNER":
			var dia := PackedVector2Array([
				pos + Vector2(0, -r),
				pos + Vector2(r, 0),
				pos + Vector2(0, r),
				pos + Vector2(-r, 0),
			])
			draw_colored_polygon(dia, base_color)
		"RANGER":
			var tri := PackedVector2Array([
				pos + Vector2(0, -r),
				pos + Vector2(r * 0.9, r * 0.8),
				pos + Vector2(-r * 0.9, r * 0.8),
			])
			draw_colored_polygon(tri, base_color)
		_:
			draw_circle(pos, r * 0.86, base_color)

	if tier == 2:
		var ring_color := Color(1.0, 0.45, 0.25, 1.0) if spec == "OFFENSIVE" else Color(0.35, 0.9, 0.95, 1.0)
		draw_arc(pos, r * 1.05, 0.0, TAU, 24, ring_color, 2.4)

	var abbr := unit_type.substr(0, 3)
	var badge := abbr if tier == 1 else ("%s*" % abbr)
	draw_string(
		font,
		pos + Vector2(-r, 4.0),
		badge,
		HORIZONTAL_ALIGNMENT_CENTER,
		r * 2.0,
		maxi(10, int(hex_size * 0.32)),
		Color.WHITE
	)
	var hp_text := "T%d %d" % [tier, int(u.get("current_hp", 0))]
	draw_string(
		font,
		pos + Vector2(-r * 1.2, hex_size * 0.62),
		hp_text,
		HORIZONTAL_ALIGNMENT_CENTER,
		r * 2.4,
		maxi(9, int(hex_size * 0.26)),
		Color(0.92, 0.95, 1.0, 0.95)
	)


func _hex_polygon(center: Vector2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var angle := deg_to_rad(60.0 * float(i) - 30.0)
		pts.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return pts
