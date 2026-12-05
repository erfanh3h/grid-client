class_name HexGridUtility
extends RefCounted
## Centralized axial hexagonal grid utility for Godot client.
## Mirrors server/app/domain/hex_grid.py and docs/HEX_GRID_SPECIFICATION.md.
##
## Conventions:
## - Pointy-topped hexagons with axial integer coordinates Vector2i(q, r).
## - 9x9 rectangular hex grid (81 total cells): r in -4..4, col in -4..4 where q = col - floor(r / 2.0).
## - Divided into nine 3x3 tactical sectors:
##   * Player A (4 sectors = 36 cells): corners (0,0), (0,2), (2,0), (2,2).
##   * Player B (4 sectors = 36 cells): edges (0,1), (1,0), (1,2), (2,1).
##   * Common Center (1 sector = 9 cells): (1,1) shared by both sides.
## - Canonical neighbor order: (1,0), (-1,0), (0,1), (0,-1), (1,-1), (-1,1).

const BOARD_RADIUS: int = 4
const GRID_DIM: int = 9
const SECTOR_DIM: int = 3
const TOTAL_CELLS: int = 81
const PLAYER_A_MAX_DEPLOY_R: int = 4
const PLAYER_B_MIN_DEPLOY_R: int = -4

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


static func from_offset(col: int, row: int) -> Vector2i:
	return Vector2i(col - floori(float(row) / 2.0), row)


static func to_offset(coord: Vector2i) -> Vector2i:
	return Vector2i(coord.x + floori(float(coord.y) / 2.0), coord.y)


static func is_valid(coord: Vector2i) -> bool:
	if absi(coord.y) > BOARD_RADIUS:
		return false
	var col: int = coord.x + floori(float(coord.y) / 2.0)
	return absi(col) <= BOARD_RADIUS


static func get_sector_coords(coord: Vector2i) -> Vector2i:
	var off := to_offset(coord)
	return Vector2i((off.x + BOARD_RADIUS) / SECTOR_DIM, (off.y + BOARD_RADIUS) / SECTOR_DIM)


static func get_sector_owner(coord: Vector2i) -> String:
	if not is_valid(coord):
		return ""
	var sec := get_sector_coords(coord) # x=col_sector(0..2), y=row_sector(0..2)
	if sec == Vector2i(1, 1):
		return "COMMON"
	if (sec.x == 0 or sec.x == 2) and (sec.y == 0 or sec.y == 2):
		return "A"
	return "B"


static func is_common_zone(coord: Vector2i) -> bool:
	return is_valid(coord) and get_sector_coords(coord) == Vector2i(1, 1)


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
	for col in range(-BOARD_RADIUS, BOARD_RADIUS + 1):
		result.append(from_offset(col, r))
	return result


static func all_coordinates() -> Array[Vector2i]:
	var coords: Array[Vector2i] = []
	for r in range(-BOARD_RADIUS, BOARD_RADIUS + 1):
		coords.append_array(row_coordinates(r))
	return coords


static func rotate_180(coord: Vector2i) -> Vector2i:
	var off := to_offset(coord)
	return from_offset(-off.x, -off.y)


static func to_player_view(coord: Vector2i, _player_side: String) -> Vector2i:
	return coord


static func from_player_view(view_coord: Vector2i, _player_side: String) -> Vector2i:
	return view_coord


static func is_in_deployment_zone(coord: Vector2i, player_side: String) -> bool:
	if not is_valid(coord):
		return false
	var owner := get_sector_owner(coord)
	return owner == player_side or owner == "COMMON"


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
