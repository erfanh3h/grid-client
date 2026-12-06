class_name HeroCatalogUI
extends RefCounted
## Centralized client UI lookup for hero portraits, baseline attack cadence, and signature skill keys.

const PORTRAIT_PATHS := {
	"GUARDIAN": "res://assets/portraits/guardian.png",
	"RUNNER": "res://assets/portraits/runner.png",
	"RANGER": "res://assets/portraits/ranger.png",
	"ARTILLERY": "res://assets/portraits/artillery.png",
	"RELAY": "res://assets/portraits/relay.png",
	"DISRUPTOR": "res://assets/portraits/disruptor.png",
}

const DEFAULT_INTERVALS_MS := {
	"GUARDIAN": 1250,
	"RUNNER": 800,
	"RANGER": 1500,
	"ARTILLERY": 2000,
	"RELAY": 1400,
	"DISRUPTOR": 1300,
}

const SKILL_IDS := {
	"GUARDIAN": "AEGIS_BULWARK",
	"RUNNER": "SHADOW_DASH",
	"RANGER": "TWIN_VOLLEY",
	"ARTILLERY": "SIEGE_BARRAGE",
	"RELAY": "SOLAR_PULSE",
	"DISRUPTOR": "STASIS_NOVA",
}

static var _portrait_cache: Dictionary = {}


static func portrait_texture(unit_type: String) -> Texture2D:
	var ut := unit_type.to_upper()
	if _portrait_cache.has(ut):
		return _portrait_cache[ut] as Texture2D
	var path: String = str(PORTRAIT_PATHS.get(ut, ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_portrait_cache[ut] = tex
		return tex
	return null


static func default_interval_ms(unit_type: String) -> int:
	return int(DEFAULT_INTERVALS_MS.get(unit_type.to_upper(), 1250))


static func skill_id(unit_type: String) -> String:
	return str(SKILL_IDS.get(unit_type.to_upper(), "AEGIS_BULWARK"))


static func skill_name(unit_type: String) -> String:
	var sid := skill_id(unit_type)
	return LocalizationManager.translate("SKILL_" + sid)


static func skill_desc(unit_type: String) -> String:
	var sid := skill_id(unit_type)
	return LocalizationManager.translate("SKILL_" + sid + "_DESC")
