class_name ArenaEnvironmentBuilder
extends RefCounted
## Builds a clean 2.5D tabletop tactical board deck beneath the 9 separated 3x3 hex sectors.

const ARENA_CX := 0.35


static func build_environment(
	parent: Node3D,
	_my_side: String,
	_quality_tier: int = 1
) -> Dictionary:
	var deck_mat := HexMeshFactory.make_standard_material(Color(0.08, 0.12, 0.20), 0.78, 0.12)
	var trim_mat := HexMeshFactory.make_standard_material(Color(0.24, 0.36, 0.54), 0.45, 0.35, Color(0.14, 0.26, 0.44), 0.20)

	var deck_mesh := BoxMesh.new()
	deck_mesh.size = Vector3(17.2, 0.28, 14.8)
	var deck := MeshInstance3D.new()
	deck.name = "CourtyardStoneDeck"
	deck.mesh = deck_mesh
	deck.position = Vector3(ARENA_CX, -0.32, 0.0)
	deck.material_override = deck_mat
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(deck)

	var trim_mesh := BoxMesh.new()
	trim_mesh.size = Vector3(17.6, 0.14, 15.2)
	var trim := MeshInstance3D.new()
	trim.name = "CourtyardGoldTrim"
	trim.mesh = trim_mesh
	trim.position = Vector3(ARENA_CX, -0.40, 0.0)
	trim.material_override = trim_mat
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(trim)

	return {"mats": {"deck": deck_mat, "trim": trim_mat}}


static func update_team_banners(_refs: Dictionary, _my_side: String) -> void:
	pass


static func animate_environment(_refs: Dictionary, _elapsed: float, _delta: float) -> void:
	pass
