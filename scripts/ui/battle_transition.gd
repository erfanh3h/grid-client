class_name BattleTransitionUI
extends PanelContainer
## Reusable animated phase transition banner (Preparation, Reveal, Combat, Victory/Defeat).

@onready var _banner_label: Label = %BannerLabel

var _timer: float = 0.0


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	GameTheme.style_panel(self, Color(0.04, 0.08, 0.15, 0.90), Color(0.35, 0.78, 1.0, 0.85), 2, 0, 16, 10)


func show_banner(text: String, color: Color = Color(0.95, 0.85, 0.35), duration: float = 1.6) -> void:
	_banner_label.text = text
	_banner_label.modulate = color
	_timer = duration
	modulate.a = 1.0
	visible = true


func _process(delta: float) -> void:
	if not visible:
		return
	_timer -= delta
	if _timer <= 0.35:
		modulate.a = clampf(_timer / 0.35, 0.0, 1.0)
	if _timer <= 0.0:
		visible = false
