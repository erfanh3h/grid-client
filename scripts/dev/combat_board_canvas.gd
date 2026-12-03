class_name DevCombatBoardCanvas
extends Control
## Visual-only 2D combat renderer playing authoritative server CombatEvents.
## Never computes official damage, armor, crits, or victory locally.

var _units: Dictionary = {}        # unit_id -> Dictionary visual state
var _objectives: Dictionary = {}   # objective_id -> Dictionary control state
var _attacks: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _deaths: Array[Dictionary] = []


func load_initial_snapshot(snapshot: Dictionary) -> void:
	_units.clear()
	_attacks.clear()
	_popups.clear()
	_deaths.clear()
	_objectives = snapshot.get("objectives", {}).duplicate(true)

	for u in snapshot.get("units", []):
		var uid := str(u["unit_id"])
		var coord := Vector2i(int(u["q"]), int(u["r"]))
		_units[uid] = {
			"unit_id": uid,
			"owner_side": str(u["owner_side"]),
			"unit_type": str(u["unit_type"]),
			"from_coord": coord,
			"to_coord": coord,
			"move_t": 1.0,
			"current_hp": int(u["current_hp"]),
			"max_hp": int(u["max_hp"]),
			"alive": bool(u.get("alive", true)),
			"target_id": u.get("current_target_id", null),
			"crit_flash": 0.0,
		}
	queue_redraw()


func apply_server_event(ev: Dictionary) -> void:
	var ev_type := str(ev.get("event_type", ""))
	var payload: Dictionary = ev.get("payload", {})

	match ev_type:
		"UnitMoved":
			var uid := str(payload.get("unit_id", ""))
			if _units.has(uid):
				var from_d: Dictionary = payload["from"]
				var to_d: Dictionary = payload["to"]
				_units[uid]["from_coord"] = Vector2i(int(from_d["q"]), int(from_d["r"]))
				_units[uid]["to_coord"] = Vector2i(int(to_d["q"]), int(to_d["r"]))
				_units[uid]["move_t"] = 0.0
		"TargetSelected":
			var aid := str(payload.get("attacker_id", ""))
			if _units.has(aid):
				_units[aid]["target_id"] = str(payload.get("target_id", ""))
		"AttackStarted":
			var aid := str(payload.get("attacker_id", ""))
			var tid := str(payload.get("target_id", ""))
			if _units.has(aid) and _units.has(tid):
				_attacks.append({
					"from_id": aid,
					"to_id": tid,
					"ttl": 0.25,
					"max_ttl": 0.25,
					"is_magic": str(payload.get("attack_type", "PHYSICAL")) == "MAGICAL",
				})
		"CriticalHit":
			var tid := str(payload.get("target_id", ""))
			if _units.has(tid):
				_units[tid]["crit_flash"] = 0.35
		"DamageApplied":
			var tid := str(payload.get("target_id", ""))
			var dmg := int(payload.get("damage", 0))
			var is_crit := bool(payload.get("is_critical", false))
			if _units.has(tid):
				_units[tid]["current_hp"] = int(payload.get("remaining_hp", _units[tid]["current_hp"]))
				var coord: Vector2i = _units[tid]["to_coord"]
				_popups.append({
					"coord": coord,
					"text": ("CRIT -%d!" % dmg) if is_crit else ("-%d" % dmg),
					"is_crit": is_crit,
					"ttl": 0.85,
					"max_ttl": 0.85,
				})
		"UnitDied":
			var uid := str(payload.get("unit_id", ""))
			if _units.has(uid):
				_units[uid]["alive"] = false
				_units[uid]["current_hp"] = 0
				_deaths.append({
					"coord": _units[uid]["to_coord"],
					"side": str(_units[uid]["owner_side"]),
					"ttl": 0.6,
					"max_ttl": 0.6,
				})
		"ObjectiveCaptured":
			var oid := str(payload.get("objective_id", ""))
			if _objectives.has(oid):
				_objectives[oid]["control_state"] = "CONTROLLED"
				_objectives[oid]["owner_side"] = str(payload.get("owner_side", ""))
		"ObjectiveContested":
			var oid := str(payload.get("objective_id", ""))
			if _objectives.has(oid):
				_objectives[oid]["control_state"] = "CONTESTED"
				_objectives[oid]["owner_side"] = null


func _process(delta: float) -> void:
	var dirty := false
	for u in _units.values():
		if float(u["move_t"]) < 1.0:
			u["move_t"] = minf(1.0, float(u["move_t"]) + delta / 0.25)
			dirty = true
		if float(u["crit_flash"]) > 0.0:
			u["crit_flash"] = maxf(0.0, float(u["crit_flash"]) - delta)
			dirty = true

	for i in range(_attacks.size() - 1, -1, -1):
		_attacks[i]["ttl"] = float(_attacks[i]["ttl"]) - delta
		dirty = true
		if float(_attacks[i]["ttl"]) <= 0.0:
			_attacks.remove_at(i)

	for i in range(_popups.size() - 1, -1, -1):
		_popups[i]["ttl"] = float(_popups[i]["ttl"]) - delta
		dirty = true
		if float(_popups[i]["ttl"]) <= 0.0:
			_popups.remove_at(i)

	for i in range(_deaths.size() - 1, -1, -1):
		_deaths[i]["ttl"] = float(_deaths[i]["ttl"]) - delta
		dirty = true
		if float(_deaths[i]["ttl"]) <= 0.0:
			_deaths.remove_at(i)

	if dirty:
		queue_redraw()


func _compute_hex_size() -> float:
	return clampf(minf(size.x / 12.6, size.y / 11.4), 18.0, 48.0)


func _unit_screen_pos(u: Dictionary, center: Vector2, hex_size: float) -> Vector2:
	var p0 := center + HexGridUtility.axial_to_world(u["from_coord"], hex_size)
	var p1 := center + HexGridUtility.axial_to_world(u["to_coord"], hex_size)
	return p0.lerp(p1, float(u["move_t"]))


func _draw() -> void:
	var hex_size := _compute_hex_size()
	var center := size * 0.5
	var font := ThemeDB.fallback_font

	# 1. Draw 37-hex board & objectives
	for c in HexGridUtility.all_coordinates():
		var pos := center + HexGridUtility.axial_to_world(c, hex_size)
		var pts := _hex_polygon(pos, hex_size * 0.94)
		var fill := Color(0.11, 0.14, 0.20, 1.0)
		var border := Color(0.26, 0.32, 0.42, 1.0)
		var bw := 1.5

		if HexGridUtility.is_in_deployment_zone(c, "A"):
			fill = Color(0.10, 0.17, 0.28, 1.0)
		elif HexGridUtility.is_in_deployment_zone(c, "B"):
			fill = Color(0.26, 0.13, 0.17, 1.0)

		var oid := HexGridUtility.get_objective_id(c)
		if not oid.is_empty():
			var obj_info: Dictionary = _objectives.get(oid, {})
			var ctrl := str(obj_info.get("control_state", "NEUTRAL"))
			var owner := str(obj_info.get("owner_side", ""))
			if ctrl == "CONTESTED":
				border = Color(1.0, 0.55, 0.15, 1.0)
			elif ctrl == "CONTROLLED" and owner == "A":
				border = Color(0.30, 0.72, 1.0, 1.0)
			elif ctrl == "CONTROLLED" and owner == "B":
				border = Color(1.0, 0.38, 0.38, 1.0)
			else:
				border = Color(0.92, 0.76, 0.26, 1.0)
			bw = 2.8

		draw_colored_polygon(pts, fill)
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, border, bw, true)

	# 2. Target lines & attack beams
	for u in _units.values():
		if not bool(u["alive"]) or u["target_id"] == null:
			continue
		var tid := str(u["target_id"])
		if _units.has(tid) and bool(_units[tid]["alive"]):
			var p_from := _unit_screen_pos(u, center, hex_size)
			var p_to := _unit_screen_pos(_units[tid], center, hex_size)
			draw_line(p_from, p_to, Color(1.0, 1.0, 1.0, 0.14), 1.5)

	for atk in _attacks:
		if _units.has(atk["from_id"]) and _units.has(atk["to_id"]):
			var alpha := clampf(float(atk["ttl"]) / float(atk["max_ttl"]), 0.0, 1.0)
			var p_from := _unit_screen_pos(_units[atk["from_id"]], center, hex_size)
			var p_to := _unit_screen_pos(_units[atk["to_id"]], center, hex_size)
			var beam_col := Color(0.65, 0.45, 1.0, alpha) if bool(atk["is_magic"]) else Color(1.0, 0.85, 0.35, alpha)
			draw_line(p_from, p_to, beam_col, 3.6)

	# 3. Death rings
	for d in _deaths:
		var ratio := 1.0 - clampf(float(d["ttl"]) / float(d["max_ttl"]), 0.0, 1.0)
		var pos := center + HexGridUtility.axial_to_world(d["coord"], hex_size)
		draw_arc(pos, hex_size * (0.3 + ratio * 0.5), 0.0, TAU, 24, Color(0.9, 0.25, 0.25, 1.0 - ratio), 3.0)

	# 4. Alive units & health bars
	for u in _units.values():
		if not bool(u["alive"]):
			continue
		var pos := _unit_screen_pos(u, center, hex_size)
		var side := str(u["owner_side"])
		var col := Color(0.24, 0.60, 0.96, 1.0) if side == "A" else Color(0.94, 0.36, 0.36, 1.0)
		if float(u["crit_flash"]) > 0.0:
			col = Color(1.0, 0.92, 0.35, 1.0)

		var r := hex_size * 0.44
		draw_circle(pos, r, col)
		draw_string(
			font,
			pos + Vector2(-r, 4.0),
			str(u["unit_type"]).substr(0, 3),
			HORIZONTAL_ALIGNMENT_CENTER,
			r * 2.0,
			maxi(10, int(hex_size * 0.30)),
			Color.WHITE
		)

		# Health bar
		var max_hp := maxi(1, int(u["max_hp"]))
		var cur_hp := clampi(int(u["current_hp"]), 0, max_hp)
		var hp_ratio := float(cur_hp) / float(max_hp)
		var bar_w := hex_size * 0.95
		var bar_h := 5.0
		var bar_pos := pos + Vector2(-bar_w * 0.5, -r - 10.0)
		draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.1, 0.1, 0.12, 0.9))
		draw_rect(Rect2(bar_pos, Vector2(bar_w * hp_ratio, bar_h)), Color(0.25, 0.90, 0.45, 1.0))

	# 5. Floating damage / crit indicators
	for pop in _popups:
		var ratio := clampf(float(pop["ttl"]) / float(pop["max_ttl"]), 0.0, 1.0)
		var rise := (1.0 - ratio) * hex_size * 0.7
		var pos := center + HexGridUtility.axial_to_world(pop["coord"], hex_size) + Vector2(-28.0, -hex_size * 0.55 - rise)
		var col := Color(1.0, 0.88, 0.20, ratio) if bool(pop["is_crit"]) else Color(1.0, 0.42, 0.42, ratio)
		draw_string(font, pos, str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 56.0, 14, col)


func _hex_polygon(center: Vector2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var angle := deg_to_rad(60.0 * float(i) - 30.0)
		pts.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return pts
