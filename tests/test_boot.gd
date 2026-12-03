extends SceneTree
## Headless project configuration and required scene/autoload verification for Godot 4 client.
## For full autoload + main scene boot check, run:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path client --quit-after 5

func _init() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load("res://project.godot")
	if err != OK:
		push_error("Failed to load res://project.godot (err=%d)" % err)
		quit(1)
		return

	var main_scene := str(cfg.get_value("application", "run/main_scene", ""))
	if main_scene.is_empty() or not FileAccess.file_exists(main_scene):
		push_error("Invalid main_scene in project.godot: %s" % main_scene)
		quit(1)
		return

	var required_files := [
		"res://scripts/autoload/app_config.gd",
		"res://scripts/autoload/event_bus.gd",
		"res://scripts/autoload/localization_manager.gd",
		"res://scripts/autoload/network_manager.gd",
		"res://scripts/autoload/audio_manager.gd",
		"res://scenes/main/MainMenu.tscn",
		"res://scenes/lobby/MatchmakingScreen.tscn",
		"res://scenes/match/BattleScene.tscn",
		"res://scenes/battlefield/Battlefield3D.tscn",
		"res://scenes/battlefield/HexTile3D.tscn",
		"res://scenes/units/UnitView3D.tscn",
		"res://scenes/units/HealthBar3D.tscn",
		"res://scenes/ui/DraftCard.tscn",
		"res://scenes/ui/MergeDialog.tscn",
		"res://scenes/ui/ResultsDialog.tscn",
		"res://scenes/ui/SettingsDialog.tscn",
		"res://scenes/ui/BattleTransition.tscn",
	]
	for path in required_files:
		if not FileAccess.file_exists(path):
			push_error("Missing required client file: %s" % path)
			quit(1)
			return

	print("GRIDFRONT_CLIENT_CHECK_OK main_scene=%s" % main_scene)
	quit(0)
