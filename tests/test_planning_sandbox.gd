extends SceneTree
## Headless integration test verifying PlanningSandbox.tscn + authoritative Python CLI bridge.

func _call_cli(python_exe: String, server_dir: String, payload: Dictionary) -> Dictionary:
	var req_abs := ProjectSettings.globalize_path("user://dev_planning_test_req.json")
	var f := FileAccess.open("user://dev_planning_test_req.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(payload))
	f.close()

	var output: Array = []
	var args := PackedStringArray([
		"-c",
		"import os, sys; os.chdir(sys.argv[1]); from app.services.planning_cli import main; raise SystemExit(main(['planning_cli', sys.argv[2]]))",
		server_dir,
		req_abs,
	])
	var code := OS.execute(python_exe, args, output, true)
	if code != 0 or output.is_empty():
		return {"ok": false, "message": "CLI exited %d" % code}
	var parsed: Variant = JSON.parse_string(str(output[0]).strip_edges())
	return parsed if (parsed is Dictionary) else {"ok": false, "message": "Invalid JSON"}


func _init() -> void:
	var scene: PackedScene = load("res://scenes/dev/PlanningSandbox.tscn")
	if scene == null:
		push_error("Failed to load PlanningSandbox.tscn")
		quit(1)
		return
	var sandbox := scene.instantiate()
	if sandbox == null:
		push_error("Failed to instantiate PlanningSandbox.tscn")
		quit(1)
		return
	sandbox.free()

	var project_root := ProjectSettings.globalize_path("res://").simplify_path()
	var server_dir := project_root.get_base_dir().path_join("server")
	var python_exe := server_dir.path_join(".venv/Scripts/python.exe")

	# 1) Init
	var r1 := _call_cli(python_exe, server_dir, {"action": "init", "seed": "godot-e2e-1", "player_id": "dev_player_a"})
	if not bool(r1.get("ok", false)):
		push_error("Init failed: %s" % str(r1))
		quit(1)
		return

	# 2) Deploy unit 0 at (0, -2)
	var r2 := _call_cli(python_exe, server_dir, {
		"action": "deploy", "player_id": "dev_player_a", "state": r1["state"],
		"choice_index": 0, "q": 0, "r": -2,
	})
	if not bool(r2.get("ok", false)):
		push_error("Deploy failed: %s" % str(r2))
		quit(1)
		return

	# 3) Reject illegal deployment outside zone (0, 0)
	var r3 := _call_cli(python_exe, server_dir, {
		"action": "deploy", "player_id": "dev_player_a", "state": r2["state"],
		"choice_index": 0, "q": 0, "r": 0,
	})
	if bool(r3.get("ok", false)) or str(r3.get("code", "")) != "OUTSIDE_DEPLOYMENT_ZONE":
		push_error("Expected OUTSIDE_DEPLOYMENT_ZONE rejection, got: %s" % str(r3))
		quit(1)
		return

	# 4) Reposition deployed unit to (1, -2)
	var deployed_id := str(r2["view"]["visible_units"][0]["unit_id"])
	var r4 := _call_cli(python_exe, server_dir, {
		"action": "reposition", "player_id": "dev_player_a", "state": r3["state"],
		"unit_id": deployed_id, "q": 1, "r": -2,
	})
	if not bool(r4.get("ok", false)):
		push_error("Reposition failed: %s" % str(r4))
		quit(1)
		return

	print("GODOT_PLANNING_SANDBOX_OK (init, deploy, zone rejection, reposition verified)")
	quit(0)
