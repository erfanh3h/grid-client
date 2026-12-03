class_name HexGridUtility
extends RefCounted
## Centralized axial hexagonal grid utility for Godot client.
## Mirrors server/app/domain/hex_grid.py and docs/HEX_GRID_SPECIFICATION.md.
##
## Conventions:
## - Pointy-topped hexagons with axial integer coordinates Vector2i(q, r).
## - Board radius = 3 -> exactly 37 valid cells: max(|q|, |r|, |q + r|) <= 3.
## - Canonical neighbor order: (1,0), (-1,0), (0,1), (0,-1), (1,-1), (-1,1).
## - Player A deployment zone: r <= -2 (9 cells).
## - Player B deployment zone: r >= 2 (9 cells).
## - Objectives: LEFT (-2,0), CENTER (0,0), RIGHT (2,0).
## - 180-degree Player B visual rotation: (q, r) -> (-q, -r).

const BOARD_RADIUS: int = 3
const TOTAL_CELLS: int = 37
const PLAYER_A_MAX_DEPLOY_R: int = -2
const PLAYER_B_MIN_DEPLOY_R: int = 2

const OBJECTIVE_LEFT: Vector2i = Vector2i(-2, 0)
const OBJECTIVE_CENTER: Vector2i = Vector2i(0, 0)
const OBJECTIVE_RIGHT: Vector2i = Vector2i(2, 0)

const HEX_DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(-1, 0),
	Vector2i(0, 1),
	Vector2i(0, -1),
	Vector2i(1, -1),
	Vector2i(-1, 1),
]


static func is_valid(coord: Vector2i) -> bool:
	return maxi(maxi(absi(coord.x), absi(coord.y)), absi(coord.x + coord.y)) <= BOARD_RADIUS


static func distance(a: Vector2i, b: Vector2i) -> int:
	var dq: int = a.x - b.x
	var dr: int = a.y - b.y
	return (absi(dq) + absi(dr) + absi(dq + dr)) / 2


static func is_adjacent(a: Vector2i, b: Vector2i) -> bool:
	return distance(a, b) == 1


static func neighbors(coord: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not is_valid(coord):
		return result
	for dir_vec in HEX_DIRECTIONS:
		var candidate := coord + dir_vec
		if is_valid(candidate):
			result.append(candidate)
	return result


static func row_coordinates(r: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if absi(r) > BOARD_RADIUS:
		return result
	var q_min: int = maxi(-BOARD_RADIUS, -BOARD_RADIUS - r)
	var q_max: int = mini(BOARD_RADIUS, BOARD_RADIUS - r)
	for q in range(q_min, q_max + 1):
		result.append(Vector2i(q, r))
	return result


static func all_coordinates() -> Array[Vector2i]:
	var coords: Array[Vector2i] = []
	for r in range(-BOARD_RADIUS, BOARD_RADIUS + 1):
		coords.append_array(row_coordinates(r))
	return coords


static func rotate_180(coord: Vector2i) -> Vector2i:
	return Vector2i(-coord.x, -coord.y)


static func to_player_view(coord: Vector2i, player_side: String) -> Vector2i:
	if player_side == "B":
		return rotate_180(coord)
	return coord


static func from_player_view(view_coord: Vector2i, player_side: String) -> Vector2i:
	if player_side == "B":
		return rotate_180(view_coord)
	return view_coord


static func is_in_deployment_zone(coord: Vector2i, player_side: String) -> bool:
	if not is_valid(coord):
		return false
	if player_side == "A":
		return coord.y <= PLAYER_A_MAX_DEPLOY_R
	if player_side == "B":
		return coord.y >= PLAYER_B_MIN_DEPLOY_R
	return false


static func deployment_zone(player_side: String) -> Array[Vector2i]:
	var zone: Array[Vector2i] = []
	for coord in all_coordinates():
		if is_in_deployment_zone(coord, player_side):
			zone.append(coord)
	return zone


static func get_objective_id(coord: Vector2i) -> String:
	if coord == OBJECTIVE_LEFT:
		return "LEFT"
	if coord == OBJECTIVE_CENTER:
		return "CENTER"
	if coord == OBJECTIVE_RIGHT:
		return "RIGHT"
	return ""


static func is_objective(coord: Vector2i) -> bool:
	return not get_objective_id(coord).is_empty()


static func axial_to_world(coord: Vector2i, hex_size: float) -> Vector2:
	var x: float = hex_size * sqrt(3.0) * (float(coord.x) + float(coord.y) / 2.0)
	var y: float = hex_size * 1.5 * float(coord.y)
	return Vector2(x, y)


static func world_to_axial(world_pos: Vector2, hex_size: float) -> Vector2i:
	if hex_size <= 0.0:
		return Vector2i(999, 999)
	var qf: float = ((sqrt(3.0) / 3.0) * world_pos.x - (1.0 / 3.0) * world_pos.y) / hex_size
	var rf: float = ((2.0 / 3.0) * world_pos.y) / hex_size
	var sf: float = -qf - rf

	var rq: int = roundi(qf)
	var rr: int = roundi(rf)
	var rs: int = roundi(sf)

	var dq: float = absf(float(rq) - qf)
	var dr: float = absf(float(rr) - rf)
	var ds: float = absf(float(rs) - sf)

	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs
	return Vector2i(rq, rr)


static func axial_to_world_3d(coord: Vector2i, hex_size: float, y: float = 0.0) -> Vector3:
	var p2 := axial_to_world(coord, hex_size)
	return Vector3(p2.x, y, p2.y)


static func world_3d_to_axial(world_pos: Vector3, hex_size: float) -> Vector2i:
	return world_to_axial(Vector2(world_pos.x, world_pos.z), hex_size)
