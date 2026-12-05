class_name ResultsDialogUI
extends PanelContainer
## Localized end-of-round and end-of-match authoritative results presentation.

signal next_round_requested()
signal rematch_requested()
signal main_menu_requested()

@onready var _title_lbl: Label = %ResultTitle
@onready var _details_lbl: Label = %ResultDetails
@onready var _next_round_btn: Button = %NextRoundBtn
@onready var _rematch_btn: Button = %RematchBtn
@onready var _menu_btn: Button = %MenuBtn


func _ready() -> void:
	visible = false
	GameTheme.style_panel(self, Color(0.06, 0.10, 0.20, 0.98), Color(1.0, 0.82, 0.30, 0.94), 2, 18, 20, 18)
	GameTheme.style_cta_button(_next_round_btn, "EMERALD", 11, 14, 9)
	GameTheme.style_cta_button(_rematch_btn, "ROYAL", 11, 14, 9)
	GameTheme.style_cta_button(_menu_btn, "SLATE", 10, 12, 8)
	_apply_texts()
	EventBus.locale_updated.connect(func(_l: String) -> void: _apply_texts())
	_next_round_btn.pressed.connect(func() -> void:
		visible = false
		next_round_requested.emit()
	)
	_rematch_btn.pressed.connect(func() -> void:
		visible = false
		rematch_requested.emit()
	)
	_menu_btn.pressed.connect(func() -> void:
		visible = false
		main_menu_requested.emit()
	)


func _apply_texts() -> void:
	LocalizationManager.apply_control_tree(self)
	_next_round_btn.text = LocalizationManager.translate("RES_NEXT_ROUND")
	_rematch_btn.text = LocalizationManager.translate("RES_REMATCH")
	_menu_btn.text = LocalizationManager.translate("RES_MAIN_MENU")


func show_round_result(payload: Dictionary, my_side: String, match_finished: bool) -> void:
	_apply_texts()
	var winner: Variant = payload.get("winner_slot", null)
	var reason := str(payload.get("reason", ""))
	var wins: Dictionary = payload.get("round_wins", {})
	var scores: Dictionary = payload.get("scores", {})
	var round_id := int(payload.get("round_id", 1))
	var surviving: Dictionary = payload.get("surviving_counts", {})
	var enemy_side := "B" if my_side == "A" else "A"

	if winner == null:
		_title_lbl.text = LocalizationManager.trf("RES_ROUND_DRAW_FMT", {"round": round_id})
		_title_lbl.modulate = Color(0.95, 0.85, 0.35)
	elif str(winner) == my_side:
		_title_lbl.text = LocalizationManager.trf("RES_ROUND_WIN_FMT", {"round": round_id})
		_title_lbl.modulate = Color(0.35, 0.95, 0.55)
	else:
		_title_lbl.text = LocalizationManager.trf("RES_ROUND_LOSS_FMT", {"round": round_id})
		_title_lbl.modulate = Color(0.96, 0.40, 0.42)

	if not surviving.is_empty():
		_details_lbl.text = LocalizationManager.trf("RES_ROUND_COMBAT_FMT", {
			"reason": reason,
			"mine": int(surviving.get(my_side, 0)),
			"opp": int(surviving.get(enemy_side, 0)),
			"wa": int(wins.get(my_side, 0)),
			"wb": int(wins.get(enemy_side, 0)),
		})
	else:
		_details_lbl.text = LocalizationManager.trf("RES_ROUND_DETAILS_FMT", {
			"reason": reason,
			"sa": int(scores.get("A", 0)),
			"sb": int(scores.get("B", 0)),
			"wa": int(wins.get("A", 0)),
			"wb": int(wins.get("B", 0)),
		})
	_next_round_btn.visible = not match_finished
	_rematch_btn.visible = match_finished
	visible = true


func show_match_result(payload: Dictionary, my_side: String) -> void:
	_apply_texts()
	var winner: Variant = payload.get("winner_slot", null)
	var wins: Dictionary = payload.get("round_wins", {})
	var reason := str(payload.get("reason", ""))

	if winner == null:
		_title_lbl.text = LocalizationManager.translate("RES_MATCH_DRAW")
		_title_lbl.modulate = Color(0.95, 0.85, 0.35)
	elif str(winner) == my_side:
		_title_lbl.text = LocalizationManager.translate("RES_MATCH_WIN")
		_title_lbl.modulate = Color(0.35, 0.95, 0.55)
	else:
		_title_lbl.text = LocalizationManager.translate("RES_MATCH_LOSS")
		_title_lbl.modulate = Color(0.96, 0.40, 0.42)

	_details_lbl.text = LocalizationManager.trf("RES_MATCH_DETAILS_FMT", {
		"wa": int(wins.get("A", 0)),
		"wb": int(wins.get("B", 0)),
		"reason": reason,
	})
	_next_round_btn.visible = false
	_rematch_btn.visible = true
	visible = true
