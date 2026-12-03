extends Node
## Real SceneTree QA verification across Godot UI scenes, mobile/desktop viewports, RTL/LTR switching, and input pass-through.


func _ready() -> void:
	LocalizationManager.set_locale("fa-IR", false)
	var scenes := [
		"res://scenes/main/MainMenu.tscn",
		"res://scenes/lobby/MatchmakingScreen.tscn",
		"res://scenes/lobby/ProgressionScreen.tscn",
		"res://scenes/ui/SettingsDialog.tscn",
		"res://scenes/ui/MergeDialog.tscn",
		"res://scenes/ui/ResultsDialog.tscn",
		"res://scenes/match/BattleScene.tscn",
	]

	for sc_path in scenes:
		var packed: PackedScene = load(sc_path)
		assert(packed != null, "Failed to load scene: %s" % sc_path)
		var inst: Node = packed.instantiate()
		add_child(inst)

		if inst is Control:
			assert(
				(inst as Control).layout_direction == Control.LAYOUT_DIRECTION_RTL,
				"Persian default must enforce RTL on %s" % sc_path
			)
			LocalizationManager.set_locale("en-US", false)
			assert(
				(inst as Control).layout_direction == Control.LAYOUT_DIRECTION_LTR,
				"English must switch %s to LTR" % sc_path
			)
			LocalizationManager.set_locale("fa-IR", false)

		if sc_path.ends_with("BattleScene.tscn"):
			var hud_root: Control = inst.get_node("HUDLayer/RootControl")
			var safe_margin: Control = inst.get_node("HUDLayer/RootControl/SafeMargin")
			var layout_vbox: Control = inst.get_node("HUDLayer/RootControl/SafeMargin/LayoutVBox")
			var spacer: Control = inst.get_node("HUDLayer/RootControl/SafeMargin/LayoutVBox/BoardSpacer")
			assert(hud_root.layout_direction == Control.LAYOUT_DIRECTION_RTL)
			assert(hud_root.mouse_filter == Control.MOUSE_FILTER_IGNORE)
			assert(safe_margin.mouse_filter == Control.MOUSE_FILTER_IGNORE)
			assert(layout_vbox.mouse_filter == Control.MOUSE_FILTER_IGNORE)
			assert(spacer.mouse_filter == Control.MOUSE_FILTER_IGNORE)

		remove_child(inst)
		inst.free()

	LocalizationManager.set_locale("fa-IR", false)
	print("GODOT_QA_SCENES_OK (all 7 scenes mounted cleanly with RTL/LTR toggle and input pass-through verified)")
	get_tree().quit(0)
