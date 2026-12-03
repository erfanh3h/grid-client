extends Control
## Basic launch screen verifying Godot 4 initialization, responsive layout, and autoloads.

@onready var _safe_margin: MarginContainer = $SafeMargin
@onready var _status_label: Label = $SafeMargin/CenterBox/VBox/StatusLabel
@onready var _version_label: Label = $SafeMargin/CenterBox/VBox/VersionLabel


func _ready() -> void:
	layout_direction = LocalizationManager.get_layout_direction()
	_apply_safe_area()
	_version_label.text = "v%s  |  Protocol %s" % [AppConfig.APP_VERSION, AppConfig.PROTOCOL_VERSION]
	_status_label.text = "Client foundation ready (%s)" % OS.get_name()
	EventBus.app_initialized.emit()


func _apply_safe_area() -> void:
	var safe_rect := DisplayServer.get_display_safe_area()
	var screen_size := DisplayServer.screen_get_size()
	if screen_size.x <= 0 or screen_size.y <= 0:
		return
	var top_inset := maxi(24, safe_rect.position.y)
	var bottom_inset := maxi(24, screen_size.y - (safe_rect.position.y + safe_rect.size.y))
	_safe_margin.add_theme_constant_override("margin_top", top_inset)
	_safe_margin.add_theme_constant_override("margin_bottom", bottom_inset)
