class_name TileHighlight
extends MeshInstance3D
## Reusable 3D hex border highlight with subtle pulse animation.

var _base_y: float = 0.150
var _pulse_phase: float = 0.0
var _pulse_active: bool = false


func _ready() -> void:
	mesh = HexMeshFactory.get_ring_mesh(0.76, 0.91, 0.025)
	position.y = _base_y
	visible = false


func set_highlight_state(enabled: bool, material: StandardMaterial3D, pulse: bool = false) -> void:
	visible = enabled
	_pulse_active = enabled and pulse
	if enabled and material != null:
		material_override = material
	if not _pulse_active:
		scale = Vector3.ONE


func _process(delta: float) -> void:
	if not _pulse_active:
		return
	_pulse_phase += delta * 4.4
	var s := 1.0 + 0.038 * sin(_pulse_phase)
	scale = Vector3(s, 1.0, s)
