extends Node
## Centralized client configuration, quality presets, and platform-aware runtime constants.

const APP_VERSION: String = "0.2.0"
const PROTOCOL_VERSION: String = "1.0"

enum QualityTier { LOW = 0, MEDIUM = 1, HIGH = 2 }

var api_base_url: String = "http://127.0.0.1:6000"
var ws_base_url: String = "ws://127.0.0.1:6000"
var quality_tier: int = QualityTier.MEDIUM
var audio_enabled: bool = true
var sfx_volume_db: float = -6.0
var rotate_board_for_player_b: bool = true
var selected_bot_difficulty: String = "NORMAL"
var selected_hero_deck: PackedStringArray = PackedStringArray([
	"GUARDIAN", "RUNNER", "RANGER", "ARTILLERY", "RELAY"
])


func _ready() -> void:
	var env_api := OS.get_environment("GRIDFRONT_API_URL")
	if not env_api.is_empty():
		api_base_url = env_api
	var env_ws := OS.get_environment("GRIDFRONT_WS_URL")
	if not env_ws.is_empty():
		ws_base_url = env_ws

	if is_mobile_platform():
		quality_tier = QualityTier.MEDIUM
	apply_quality_settings()


func is_mobile_platform() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios")


func set_quality_tier(tier: int) -> void:
	quality_tier = clampi(tier, QualityTier.LOW, QualityTier.HIGH)
	apply_quality_settings()
	var bus := get_node_or_null("/root/EventBus")
	if bus != null:
		bus.quality_changed.emit(quality_tier)


func apply_quality_settings() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	match quality_tier:
		QualityTier.LOW:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.scaling_3d_scale = 0.75
			RenderingServer.directional_shadow_atlas_set_size(1024, false)
		QualityTier.MEDIUM:
			vp.msaa_3d = Viewport.MSAA_2X
			vp.scaling_3d_scale = 0.90 if is_mobile_platform() else 1.0
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
		QualityTier.HIGH:
			vp.msaa_3d = Viewport.MSAA_4X
			vp.scaling_3d_scale = 1.0
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
