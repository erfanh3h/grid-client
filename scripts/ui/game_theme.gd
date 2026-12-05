class_name GameTheme
extends RefCounted
## Centralized tactile Hero-Tactics arcade palette, beveled panels, and 3D CTA button styling.


static func make_box(
	bg: Color,
	border: Color,
	border_w: int = 2,
	radius: int = 10,
	pad_x: int = 10,
	pad_y: int = 7,
	bottom_lip: int = 0,
	shadow: int = 0
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.0
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = maxi(border_w, bottom_lip)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	if shadow > 0:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, 3)
	return sb


static func style_panel(
	ctrl: Control,
	bg: Color,
	border: Color,
	border_w: int = 2,
	radius: int = 14,
	pad_x: int = 12,
	pad_y: int = 9
) -> void:
	if ctrl == null:
		return
	var lip := maxi(border_w + 2, 4)
	ctrl.add_theme_stylebox_override("panel", make_box(bg, border, border_w, radius, pad_x, pad_y, lip, 8))


static func style_button(
	btn: BaseButton,
	bg: Color,
	border: Color,
	radius: int = 10,
	border_w: int = 2,
	pad_x: int = 12,
	pad_y: int = 7
) -> void:
	if btn == null:
		return
	var lip := maxi(border_w + 3, 5)
	var normal := make_box(bg, border, border_w, radius, pad_x, pad_y, lip, 5)
	var hover := make_box(bg.lightened(0.11), border.lightened(0.18), border_w, radius, pad_x, pad_y, lip, 6)
	var pressed := make_box(bg.darkened(0.15), border.lightened(0.28), border_w, radius, pad_x, pad_y + 2, border_w, 1)
	var disabled := make_box(
		Color(bg.r * 0.55, bg.g * 0.55, bg.b * 0.55, 0.58),
		Color(border.r, border.g, border.b, 0.25),
		border_w,
		radius,
		pad_x,
		pad_y,
		border_w,
		0
	)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("disabled", disabled)


static func style_cta_button(
	btn: BaseButton,
	palette: String = "ROYAL",
	radius: int = 10,
	pad_x: int = 14,
	pad_y: int = 8
) -> void:
	match palette.to_upper():
		"EMERALD":
			style_button(btn, Color(0.08, 0.44, 0.25, 0.99), Color(0.28, 0.96, 0.60, 1.0), radius, 2, pad_x, pad_y)
		"GOLD":
			style_button(btn, Color(0.56, 0.34, 0.06, 0.99), Color(1.0, 0.84, 0.28, 1.0), radius, 2, pad_x, pad_y)
		"DANGER":
			style_button(btn, Color(0.42, 0.12, 0.16, 0.97), Color(0.98, 0.38, 0.42, 0.95), radius, 2, pad_x, pad_y)
		"SLATE":
			style_button(btn, Color(0.12, 0.18, 0.28, 0.96), Color(0.40, 0.56, 0.80, 0.78), radius, 1, pad_x, pad_y)
		_:
			# ROYAL
			style_button(btn, Color(0.10, 0.28, 0.56, 0.99), Color(0.32, 0.84, 1.0, 1.0), radius, 2, pad_x, pad_y)


static func style_input(input_ctrl: LineEdit, radius: int = 9) -> void:
	if input_ctrl == null:
		return
	var normal := make_box(Color(0.05, 0.08, 0.14, 0.96), Color(0.30, 0.48, 0.74, 0.80), 2, radius, 12, 8, 2, 2)
	var focus := make_box(Color(0.07, 0.11, 0.20, 0.99), Color(0.36, 0.86, 1.0, 1.0), 2, radius, 12, 8, 2, 4)
	input_ctrl.add_theme_stylebox_override("normal", normal)
	input_ctrl.add_theme_stylebox_override("focus", focus)
	input_ctrl.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0, 1.0))
	input_ctrl.add_theme_color_override("font_placeholder_color", Color(0.52, 0.65, 0.82, 0.85))


static func style_option_button(opt: OptionButton, radius: int = 9) -> void:
	if opt == null:
		return
	style_cta_button(opt, "SLATE", radius, 12, 7)


static func style_tab_container(tabs: TabContainer) -> void:
	if tabs == null:
		return
	var panel_sb := make_box(Color(0.07, 0.11, 0.20, 0.96), Color(0.32, 0.54, 0.86, 0.85), 2, 14, 12, 12, 4, 8)
	var tab_sel := make_box(Color(0.12, 0.30, 0.58, 0.98), Color(1.0, 0.82, 0.28, 0.98), 2, 8, 12, 7, 3, 2)
	var tab_unsel := make_box(Color(0.08, 0.13, 0.22, 0.88), Color(0.26, 0.40, 0.60, 0.55), 1, 8, 10, 6, 1, 0)
	var tab_hov := make_box(Color(0.11, 0.20, 0.35, 0.95), Color(0.42, 0.78, 1.0, 0.85), 1, 8, 10, 6, 2, 0)
	tabs.add_theme_stylebox_override("panel", panel_sb)
	tabs.add_theme_stylebox_override("tab_selected", tab_sel)
	tabs.add_theme_stylebox_override("tab_unselected", tab_unsel)
	tabs.add_theme_stylebox_override("tab_hovered", tab_hov)
	tabs.add_theme_color_override("font_selected_color", Color(1.0, 0.94, 0.74, 1.0))
	tabs.add_theme_color_override("font_unselected_color", Color(0.66, 0.78, 0.94, 0.92))


static func role_color(utype: String) -> Color:
	match utype.to_upper():
		"GUARDIAN":
			return Color(0.28, 0.72, 1.0)
		"RUNNER":
			return Color(0.20, 0.94, 0.78)
		"RANGER":
			return Color(0.38, 0.94, 0.48)
		"ARTILLERY":
			return Color(1.0, 0.62, 0.20)
		"RELAY":
			return Color(0.78, 0.48, 1.0)
		"DISRUPTOR":
			return Color(0.98, 0.38, 0.74)
		_:
			return Color(0.55, 0.75, 0.95)
