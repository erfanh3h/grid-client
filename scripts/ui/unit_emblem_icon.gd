class_name UnitEmblemIcon
extends Control
## Crisp procedural geometric icon matching each unit's 3D tactical silhouette.

var unit_type: String = "GUARDIAN"
var accent_color: Color = Color(0.28, 0.68, 1.0)


func configure(p_type: String, p_color: Color) -> void:
	unit_type = p_type.to_upper()
	accent_color = p_color
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.38
	var fill := Color(accent_color.r, accent_color.g, accent_color.b, 0.24)
	var line := accent_color.lightened(0.20)

	# Layered Hero-Tactics hex medallion backdrop
	var hex_pts := PackedVector2Array()
	var inner_pts := PackedVector2Array()
	for i in 6:
		var a := deg_to_rad(60.0 * float(i) - 30.0)
		hex_pts.append(c + Vector2(cos(a), sin(a)) * (r * 1.18))
		inner_pts.append(c + Vector2(cos(a), sin(a)) * (r * 0.96))
	draw_colored_polygon(hex_pts, Color(0.06, 0.10, 0.18, 0.96))
	draw_colored_polygon(inner_pts, Color(accent_color.r * 0.35, accent_color.g * 0.35, accent_color.b * 0.35, 0.65))
	var hex_outline := hex_pts.duplicate()
	hex_outline.append(hex_pts[0])
	draw_polyline(hex_outline, Color(accent_color.r, accent_color.g, accent_color.b, 0.85), 2.0, true)

	match unit_type:
		"GUARDIAN":
			# Shield crest
			var pts := PackedVector2Array([
				c + Vector2(-r * 0.72, -r * 0.65),
				c + Vector2(r * 0.72, -r * 0.65),
				c + Vector2(r * 0.72, r * 0.05),
				c + Vector2(0.0, r * 0.82),
				c + Vector2(-r * 0.72, r * 0.05),
			])
			draw_colored_polygon(pts, fill)
			pts.append(pts[0])
			draw_polyline(pts, line, 2.2, true)
			draw_line(c + Vector2(0.0, -r * 0.38), c + Vector2(0.0, r * 0.42), line, 2.0, true)
		"RUNNER":
			# Forward speed chevron
			var pts := PackedVector2Array([
				c + Vector2(0.0, -r * 0.85),
				c + Vector2(r * 0.78, r * 0.55),
				c + Vector2(0.0, r * 0.18),
				c + Vector2(-r * 0.78, r * 0.55),
			])
			draw_colored_polygon(pts, fill)
			pts.append(pts[0])
			draw_polyline(pts, line, 2.2, true)
		"RANGER":
			# Precision sniper crosshair
			draw_circle(c, r * 0.58, fill)
			draw_arc(c, r * 0.58, 0.0, TAU, 24, line, 2.0, true)
			draw_circle(c, r * 0.18, line)
			draw_line(c + Vector2(-r * 0.85, 0.0), c + Vector2(-r * 0.35, 0.0), line, 2.0, true)
			draw_line(c + Vector2(r * 0.35, 0.0), c + Vector2(r * 0.85, 0.0), line, 2.0, true)
			draw_line(c + Vector2(0.0, -r * 0.85), c + Vector2(0.0, -r * 0.35), line, 2.0, true)
			draw_line(c + Vector2(0.0, r * 0.35), c + Vector2(0.0, r * 0.85), line, 2.0, true)
		"ARTILLERY":
			# Blast shell / explosion star
			var pts := PackedVector2Array()
			for i in 8:
				var rad := r * (0.88 if i % 2 == 0 else 0.42)
				var a := deg_to_rad(45.0 * float(i) - 90.0)
				pts.append(c + Vector2(cos(a), sin(a)) * rad)
			draw_colored_polygon(pts, fill)
			pts.append(pts[0])
			draw_polyline(pts, line, 2.0, true)
		"RELAY":
			# Diamond + signal rings
			var pts := PackedVector2Array([
				c + Vector2(0.0, -r * 0.78),
				c + Vector2(r * 0.62, 0.0),
				c + Vector2(0.0, r * 0.78),
				c + Vector2(-r * 0.62, 0.0),
			])
			draw_colored_polygon(pts, fill)
			pts.append(pts[0])
			draw_polyline(pts, line, 2.2, true)
			draw_arc(c, r * 0.34, 0.0, TAU, 16, line, 1.5, true)
		_:
			# DISRUPTOR: twin stasis arcs + core
			draw_circle(c, r * 0.25, line)
			draw_arc(c, r * 0.56, -0.7, 0.7, 12, line, 2.2, true)
			draw_arc(c, r * 0.56, PI - 0.7, PI + 0.7, 12, line, 2.2, true)
			draw_arc(c, r * 0.78, 0.9, 2.2, 12, Color(line.r, line.g, line.b, 0.55), 1.6, true)
			draw_arc(c, r * 0.78, PI + 0.9, PI + 2.2, 12, Color(line.r, line.g, line.b, 0.55), 1.6, true)
