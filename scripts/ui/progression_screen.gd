extends Control
## Persistent player profile, XP level bar, currencies, daily rewards, unlocks, stats, achievements, and match history.

const HISTORY_PAGE_SIZE: int = 6
const DECK_SIZE: int = 5
const DEFAULT_HERO_ROSTER: Array[Dictionary] = [
	{"unit_type": "GUARDIAN", "name_key": "UNIT_GUARDIAN", "role_key": "ROLE_TANK_AND_DEFENSIVE_FORMATION_SUPPORT", "skill_key": "SKILL_AEGIS_BULWARK", "skill_desc_key": "SKILL_AEGIS_BULWARK_DESC"},
	{"unit_type": "RUNNER", "name_key": "UNIT_RUNNER", "role_key": "ROLE_FAST_OBJECTIVE_CONTROL", "skill_key": "SKILL_SHADOW_DASH", "skill_desc_key": "SKILL_SHADOW_DASH_DESC"},
	{"unit_type": "RANGER", "name_key": "UNIT_RANGER", "role_key": "ROLE_LONG_RANGE_DAMAGE", "skill_key": "SKILL_TWIN_VOLLEY", "skill_desc_key": "SKILL_TWIN_VOLLEY_DESC"},
	{"unit_type": "ARTILLERY", "name_key": "UNIT_ARTILLERY", "role_key": "ROLE_AREA_DAMAGE", "skill_key": "SKILL_SIEGE_BARRAGE", "skill_desc_key": "SKILL_SIEGE_BARRAGE_DESC"},
	{"unit_type": "RELAY", "name_key": "UNIT_RELAY", "role_key": "ROLE_FORMATION_SUPPORT", "skill_key": "SKILL_SOLAR_PULSE", "skill_desc_key": "SKILL_SOLAR_PULSE_DESC"},
	{"unit_type": "DISRUPTOR", "name_key": "UNIT_DISRUPTOR", "role_key": "ROLE_ENEMY_MOVEMENT_DISRUPTION", "skill_key": "SKILL_STASIS_NOVA", "skill_desc_key": "SKILL_STASIS_NOVA_DESC"},
]

@onready var _back_btn: Button = %BackBtn
@onready var _title_lbl: Label = %TitleLabel
@onready var _soft_lbl: Label = %SoftCurrencyLabel
@onready var _prem_lbl: Label = %PremiumCurrencyLabel
@onready var _toast_lbl: Label = %ToastLabel
@onready var _tabs: TabContainer = %Tabs

@onready var _username_lbl: Label = %UsernameLabel
@onready var _level_lbl: Label = %LevelLabel
@onready var _xp_bar: ProgressBar = %XpProgressBar
@onready var _xp_lbl: Label = %XpLabel
@onready var _record_lbl: Label = %RecordLabel
@onready var _name_prompt_lbl: Label = %NamePromptLabel
@onready var _name_input: LineEdit = %DisplayNameInput
@onready var _save_name_btn: Button = %SaveNameBtn
@onready var _avatar_prompt_lbl: Label = %AvatarPromptLabel
@onready var _avatar_opt: OptionButton = %AvatarOption
@onready var _equip_avatar_btn: Button = %EquipAvatarBtn

@onready var _daily_title: Label = %DailyTitle
@onready var _daily_streak_lbl: Label = %DailyStreakLabel
@onready var _daily_reset_lbl: Label = %DailyResetLabel
@onready var _daily_claim_btn: Button = %DailyClaimBtn
@onready var _daily_schedule_box: VBoxContainer = %DailyScheduleBox
@onready var _unlocks_title: Label = %UnlocksTitle
@onready var _unlocks_box: VBoxContainer = %UnlocksBox
@onready var _tx_title: Label = %TxTitle
@onready var _tx_box: VBoxContainer = %TxBox

@onready var _stats_title: Label = %StatsTitle
@onready var _stats_lbl: Label = %StatsLabel
@onready var _ach_title: Label = %AchTitle
@onready var _ach_box: VBoxContainer = %AchievementsBox

@onready var _history_title: Label = %HistoryTitle
@onready var _history_box: VBoxContainer = %HistoryBox
@onready var _prev_page_btn: Button = %PrevPageBtn
@onready var _page_lbl: Label = %PageLabel
@onready var _next_page_btn: Button = %NextPageBtn

@onready var _deck_title: Label = %DeckTitle
@onready var _deck_summary_lbl: Label = %DeckSummaryLabel
@onready var _deck_heroes_box: VBoxContainer = %DeckHeroesBox
@onready var _save_deck_btn: Button = %SaveDeckBtn

@onready var _trophy_title: Label = %TrophyTitle
@onready var _trophy_summary_lbl: Label = %TrophySummaryLabel
@onready var _trophy_road_box: VBoxContainer = %TrophyRoadBox

var _profile: Dictionary = {}
var _wallet: Dictionary = {}
var _stats: Dictionary = {}
var _daily: Dictionary = {}
var _unlocks_data: Dictionary = {}
var _achievements: Array = []
var _transactions_data: Dictionary = {}
var _history_data: Dictionary = {}
var _deck_data: Dictionary = {}
var _trophy_data: Dictionary = {}
var _pending_deck: PackedStringArray = PackedStringArray(AppConfig.selected_hero_deck)
var _history_offset: int = 0
var _owned_avatar_ids: PackedStringArray = []


func _ready() -> void:
	_apply_progression_styles()
	_apply_translations()
	EventBus.locale_updated.connect(func(_l: String) -> void:
		_apply_translations()
		_render_all()
	)

	_back_btn.pressed.connect(func() -> void:
		AudioManager.play_cue("select")
		get_tree().change_scene_to_file("res://scenes/main/MainMenu.tscn")
	)
	_save_name_btn.pressed.connect(_on_save_name_pressed)
	_equip_avatar_btn.pressed.connect(_on_equip_avatar_pressed)
	_daily_claim_btn.pressed.connect(func() -> void:
		AudioManager.play_cue("purchase")
		NetworkManager.claim_daily_reward()
	)
	_prev_page_btn.pressed.connect(func() -> void:
		_history_offset = maxi(0, _history_offset - HISTORY_PAGE_SIZE)
		NetworkManager.fetch_match_history(HISTORY_PAGE_SIZE, _history_offset)
	)
	_next_page_btn.pressed.connect(func() -> void:
		_history_offset += HISTORY_PAGE_SIZE
		NetworkManager.fetch_match_history(HISTORY_PAGE_SIZE, _history_offset)
	)
	_save_deck_btn.pressed.connect(_on_save_deck_pressed)

	EventBus.guest_session_ready.connect(func(_id: String, _nm: String) -> void: _load_all_data())
	EventBus.profile_loaded.connect(func(d: Dictionary) -> void:
		_profile = d
		_render_profile()
	)
	EventBus.wallet_loaded.connect(func(d: Dictionary) -> void:
		_wallet = d
		_render_wallet()
	)
	EventBus.statistics_loaded.connect(func(d: Dictionary) -> void:
		_stats = d
		_render_stats()
	)
	EventBus.achievements_loaded.connect(func(items: Array) -> void:
		_achievements = items
		_render_achievements()
	)
	EventBus.achievement_claimed.connect(func(res: Dictionary) -> void:
		AudioManager.play_cue("victory")
		_show_toast(LocalizationManager.trf("ACH_CLAIMED_TOAST_FMT", {
			"soft": int(res.get("soft_awarded", 0)),
			"xp": int(res.get("xp_awarded", 0)),
		}), Color(0.45, 0.95, 0.62))
		_load_all_data()
	)
	EventBus.daily_rewards_loaded.connect(func(d: Dictionary) -> void:
		_daily = d
		_render_daily()
	)
	EventBus.daily_reward_claimed.connect(func(res: Dictionary) -> void:
		AudioManager.play_cue("victory")
		_show_toast(LocalizationManager.trf("DAILY_CLAIMED_TOAST_FMT", {
			"day": int(res.get("day", 1)),
			"soft": int(res.get("soft_awarded", 0)),
			"xp": int(res.get("xp_awarded", 0)),
		}), Color(0.45, 0.95, 0.62))
		_load_all_data()
	)
	EventBus.unlocks_loaded.connect(func(d: Dictionary) -> void:
		_unlocks_data = d
		_render_unlocks()
		_render_profile()
	)
	EventBus.unlock_acquired.connect(func(res: Dictionary) -> void:
		AudioManager.play_cue("purchase")
		var uid := str(res.get("unlock_id", ""))
		_show_toast(LocalizationManager.trf("UNLOCKS_ACQUIRED_TOAST_FMT", {"name": uid}), Color(0.55, 0.92, 1.0))
		_load_all_data()
	)
	EventBus.transactions_loaded.connect(func(d: Dictionary) -> void:
		_transactions_data = d
		_render_transactions()
	)
	EventBus.match_history_loaded.connect(func(d: Dictionary) -> void:
		_history_data = d
		_render_history()
	)
	EventBus.deck_loaded.connect(func(d: Dictionary) -> void:
		_deck_data = d
		var dt: Variant = d.get("deck_unit_types", [])
		if dt is Array and (dt as Array).size() == DECK_SIZE:
			_pending_deck = PackedStringArray(dt)
		_render_deck()
	)
	EventBus.deck_updated.connect(func(d: Dictionary) -> void:
		_deck_data = d
		var dt: Variant = d.get("deck_unit_types", [])
		if dt is Array and (dt as Array).size() == DECK_SIZE:
			_pending_deck = PackedStringArray(dt)
		AudioManager.play_cue("victory")
		_show_toast(LocalizationManager.translate("DECK_SAVED_TOAST"), Color(0.45, 0.95, 0.62))
		_render_deck()
	)
	EventBus.trophy_road_loaded.connect(func(d: Dictionary) -> void:
		_trophy_data = d
		_render_trophy_road()
	)
	EventBus.trophy_milestone_claimed.connect(func(res: Dictionary) -> void:
		AudioManager.play_cue("victory")
		_show_toast(LocalizationManager.trf("TROPHY_CLAIMED_TOAST_FMT", {
			"soft": int(res.get("soft_awarded", 0)),
			"xp": int(res.get("xp_awarded", 0)),
		}), Color(0.45, 0.95, 0.62))
		_load_all_data()
	)
	EventBus.network_error_occurred.connect(func(msg: String) -> void:
		_show_toast(msg, Color(1.0, 0.45, 0.45))
	)
	_render_deck()

	if NetworkManager.has_guest_session():
		_load_all_data()
	else:
		_show_toast(LocalizationManager.translate("PROF_SIGNING_IN"), Color(0.75, 0.88, 1.0))
		NetworkManager.login_guest()


func _apply_translations() -> void:
	LocalizationManager.apply_control_tree(self)
	_back_btn.text = LocalizationManager.translate("NAV_BACK_ICON")
	_title_lbl.text = LocalizationManager.translate("PROG_TITLE")
	_tabs.set_tab_title(0, LocalizationManager.translate("TAB_PROFILE"))
	_tabs.set_tab_title(1, LocalizationManager.translate("TAB_REWARDS"))
	_tabs.set_tab_title(2, LocalizationManager.translate("TAB_STATS"))
	_tabs.set_tab_title(3, LocalizationManager.translate("TAB_HISTORY"))
	_tabs.set_tab_title(4, LocalizationManager.translate("TAB_DECK"))
	_tabs.set_tab_title(5, LocalizationManager.translate("TAB_TROPHY_ROAD"))

	_name_prompt_lbl.text = LocalizationManager.translate("PROF_DISPLAY_NAME")
	_save_name_btn.text = LocalizationManager.translate("PROF_UPDATE_BTN")
	_avatar_prompt_lbl.text = LocalizationManager.translate("PROF_AVATAR_LABEL")
	_equip_avatar_btn.text = LocalizationManager.translate("BTN_EQUIP")
	_daily_title.text = LocalizationManager.translate("DAILY_TITLE")
	_unlocks_title.text = LocalizationManager.translate("UNLOCKS_TITLE")
	_tx_title.text = LocalizationManager.translate("TX_HISTORY_TITLE")
	_stats_title.text = LocalizationManager.translate("STAT_TITLE")
	_ach_title.text = LocalizationManager.translate("ACH_TITLE")
	_history_title.text = LocalizationManager.translate("HISTORY_TITLE")
	_prev_page_btn.text = LocalizationManager.translate("HISTORY_PREV")
	_next_page_btn.text = LocalizationManager.translate("HISTORY_NEXT")
	_deck_title.text = LocalizationManager.translate("DECK_TITLE")
	_save_deck_btn.text = LocalizationManager.translate("DECK_SAVE_BTN")
	_trophy_title.text = LocalizationManager.translate("TROPHY_ROAD_TITLE")


func _load_all_data() -> void:
	NetworkManager.fetch_profile()
	NetworkManager.fetch_wallet()
	NetworkManager.fetch_statistics()
	NetworkManager.fetch_achievements()
	NetworkManager.fetch_daily_rewards()
	NetworkManager.fetch_unlocks()
	NetworkManager.fetch_transactions(10, 0)
	NetworkManager.fetch_match_history(HISTORY_PAGE_SIZE, _history_offset)
	NetworkManager.fetch_hero_deck()
	NetworkManager.fetch_trophy_road()


func _render_all() -> void:
	_render_wallet()
	_render_profile()
	_render_daily()
	_render_unlocks()
	_render_transactions()
	_render_stats()
	_render_achievements()
	_render_history()
	_render_deck()
	_render_trophy_road()


func _render_wallet() -> void:
	var soft := int(_wallet.get("soft_currency", _profile.get("soft_currency", 0)))
	var prem := int(_wallet.get("premium_currency", _profile.get("premium_currency", 0)))
	_soft_lbl.text = LocalizationManager.trf("PROF_CURRENCY_SOFT_FMT", {"val": soft})
	_prem_lbl.text = LocalizationManager.trf("PROF_CURRENCY_PREM_FMT", {"val": prem})


func _render_profile() -> void:
	if _profile.is_empty():
		return
	_username_lbl.text = LocalizationManager.trf(
		"PROF_USERNAME_FMT",
		{"username": str(_profile.get("username", "-"))}
	)
	var lvl := int(_profile.get("account_level", 1))
	var high := int(_profile.get("highest_achieved_level", lvl))
	_level_lbl.text = LocalizationManager.trf("PROF_LEVEL_FMT", {"level": lvl, "high": high})

	var xp_cur := int(_profile.get("xp_in_current_level", 0))
	var xp_next := maxi(1, int(_profile.get("xp_for_next_level", 100)))
	var xp_total := int(_profile.get("total_xp", 0))
	_xp_bar.max_value = xp_next
	var tween := create_tween()
	tween.tween_property(_xp_bar, "value", float(xp_cur), 0.35)
	_xp_lbl.text = LocalizationManager.trf(
		"PROF_XP_FMT",
		{"cur": xp_cur, "next": xp_next, "total": xp_total}
	)

	var rate_str := LocalizationManager.format_percent(float(_profile.get("win_rate", 0.0)))
	_record_lbl.text = LocalizationManager.trf("PROF_RECORD_FMT", {
		"total": int(_profile.get("total_matches", 0)),
		"wins": int(_profile.get("wins", 0)),
		"losses": int(_profile.get("losses", 0)),
		"draws": int(_profile.get("draws", 0)),
		"rate": rate_str,
	})
	if _name_input.text.is_empty():
		_name_input.text = str(_profile.get("display_name", "Commander"))

	_avatar_opt.clear()
	_owned_avatar_ids.clear()
	var current_avatar := str(_profile.get("avatar", "avatar_commander_default"))
	var sel_idx := 0
	for item in _unlocks_data.get("items", []):
		if str(item.get("category", "")) == "AVATAR" and bool(item.get("owned", false)):
			var uid := str(item["unlock_id"])
			_owned_avatar_ids.append(uid)
			_avatar_opt.add_item(LocalizationManager.translate(str(item.get("name_key", uid))))
			if uid == current_avatar:
				sel_idx = _owned_avatar_ids.size() - 1
	if _avatar_opt.item_count > 0:
		_avatar_opt.selected = sel_idx


func _render_daily() -> void:
	if _daily.is_empty():
		return
	var claimed := bool(_daily.get("claimed_today", false))
	_daily_streak_lbl.text = LocalizationManager.trf("DAILY_STREAK_FMT", {
		"streak": int(_daily.get("current_streak_days", 0)),
		"day": int(_daily.get("next_reward_day", 1)),
	})
	_daily_reset_lbl.text = LocalizationManager.trf("DAILY_NEXT_RESET_FMT", {
		"time": LocalizationManager.format_date(str(_daily.get("next_reset_utc", ""))),
	})
	_daily_claim_btn.disabled = claimed
	_daily_claim_btn.text = LocalizationManager.translate(
		"DAILY_CLAIMED_TODAY" if claimed else "DAILY_CLAIM_BTN"
	)

	_clear_children(_daily_schedule_box)
	for row in _daily.get("schedule", []):
		var lbl := Label.new()
		lbl.text = LocalizationManager.trf("DAILY_DAY_ITEM_FMT", {
			"day": int(row.get("day", 1)),
			"soft": int(row.get("soft", 0)),
			"xp": int(row.get("xp", 0)),
		})
		lbl.text_direction = Control.TEXT_DIRECTION_AUTO
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_daily_schedule_box.add_child(lbl)


func _render_unlocks() -> void:
	_clear_children(_unlocks_box)
	for item in _unlocks_data.get("items", []):
		var panel := PanelContainer.new()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		panel.add_child(hbox)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title := Label.new()
		title.text = LocalizationManager.translate(str(item.get("name_key", item["unlock_id"])))
		title.text_direction = Control.TEXT_DIRECTION_AUTO
		var desc := Label.new()
		desc.text = LocalizationManager.translate(str(item.get("desc_key", "")))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.text_direction = Control.TEXT_DIRECTION_AUTO
		desc.modulate = Color(0.75, 0.85, 0.96)
		info.add_child(title)
		info.add_child(desc)
		hbox.add_child(info)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(98, 40)
		if bool(item.get("owned", false)):
			btn.text = LocalizationManager.translate("UNLOCKS_OWNED")
			btn.disabled = true
		else:
			btn.text = "%s (%s)" % [
				LocalizationManager.translate("BTN_BUY"),
				LocalizationManager.format_number(int(item.get("soft_cost", 0))),
			]
			var uid := str(item["unlock_id"])
			btn.pressed.connect(func() -> void: NetworkManager.acquire_unlock(uid))
		hbox.add_child(btn)
		_unlocks_box.add_child(panel)


func _render_transactions() -> void:
	_clear_children(_tx_box)
	for tx in _transactions_data.get("items", []):
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.text_direction = Control.TEXT_DIRECTION_AUTO
		var sign_s := "+" if str(tx.get("direction", "CREDIT")) == "CREDIT" else "-"
		lbl.text = "%s%s %s  |  %s  |  %s" % [
			sign_s,
			LocalizationManager.format_number(int(tx.get("amount", 0))),
			str(tx.get("currency_type", "SOFT")),
			str(tx.get("source", "")),
			LocalizationManager.format_date(str(tx.get("created_at", ""))),
		]
		_tx_box.add_child(lbl)


func _render_stats() -> void:
	if _stats.is_empty():
		return
	_stats_lbl.text = LocalizationManager.trf("STAT_LINES_FMT", {
		"total": int(_stats.get("total_matches", 0)),
		"rate": LocalizationManager.format_percent(float(_stats.get("win_rate", 0.0))),
		"wins": int(_stats.get("wins", 0)),
		"losses": int(_stats.get("losses", 0)),
		"draws": int(_stats.get("draws", 0)),
		"cstreak": int(_stats.get("current_win_streak", 0)),
		"bstreak": int(_stats.get("best_win_streak", 0)),
		"dur": LocalizationManager.format_duration(float(_stats.get("average_match_duration_seconds", 0.0))),
		"units": int(_stats.get("total_units_purchased", 0)),
		"merges": int(_stats.get("total_merges", 0)),
		"battles": int(_stats.get("total_battles_completed", 0)),
	})


func _render_achievements() -> void:
	_clear_children(_ach_box)
	for ach in _achievements:
		var panel := PanelContainer.new()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		panel.add_child(hbox)

		var vbox := VBoxContainer.new()
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title := Label.new()
		title.text = LocalizationManager.translate(str(ach.get("title_key", ach["achievement_id"])))
		title.text_direction = Control.TEXT_DIRECTION_AUTO
		var prog := Label.new()
		prog.text = LocalizationManager.trf("ACH_PROGRESS_FMT", {
			"cur": int(ach.get("progress", 0)),
			"target": int(ach.get("target", 1)),
			"soft": int(ach.get("soft_reward", 0)),
			"xp": int(ach.get("xp_reward", 0)),
		})
		prog.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		prog.text_direction = Control.TEXT_DIRECTION_AUTO
		vbox.add_child(title)
		vbox.add_child(prog)
		hbox.add_child(vbox)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(98, 40)
		var comp := bool(ach.get("completed", false))
		var claimed := bool(ach.get("reward_claimed", false))
		btn.text = LocalizationManager.translate("BTN_CLAIMED" if claimed else "BTN_CLAIM")
		btn.disabled = (not comp) or claimed
		var aid := str(ach["achievement_id"])
		btn.pressed.connect(func() -> void: NetworkManager.claim_achievement(aid))
		hbox.add_child(btn)
		_ach_box.add_child(panel)


func _render_history() -> void:
	_clear_children(_history_box)
	var items: Array = _history_data.get("items", [])
	var total := int(_history_data.get("total", 0))
	if items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = LocalizationManager.translate("HISTORY_EMPTY")
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_history_box.add_child(empty_lbl)
	else:
		for item in items:
			var panel := PanelContainer.new()
			var lbl := Label.new()
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.text_direction = Control.TEXT_DIRECTION_AUTO
			var cw: Dictionary = item.get("currency_rewards", {})
			lbl.text = LocalizationManager.trf("HISTORY_ROW_FMT", {
				"result": str(item.get("result", "")),
				"mode": str(item.get("mode", "")),
				"date": LocalizationManager.format_date(str(item.get("completed_at", ""))),
				"dur": LocalizationManager.format_duration(float(item.get("duration_seconds", 0.0))),
				"rounds": int(item.get("rounds_played", 1)),
				"xp": int(item.get("xp_awarded", 0)),
				"soft": int(cw.get("soft", 0)),
			})
			panel.add_child(lbl)
			_history_box.add_child(panel)

	var total_pages := maxi(1, ceili(float(total) / float(HISTORY_PAGE_SIZE)))
	var cur_page := (_history_offset / HISTORY_PAGE_SIZE) + 1
	_page_lbl.text = LocalizationManager.trf("HISTORY_PAGE_FMT", {
		"page": cur_page,
		"pages": total_pages,
		"total": total,
	})
	_prev_page_btn.disabled = (_history_offset <= 0)
	_next_page_btn.disabled = (_history_offset + HISTORY_PAGE_SIZE >= total)


func _apply_progression_styles() -> void:
	GameTheme.style_tab_container(_tabs)
	GameTheme.style_cta_button(_back_btn, "SLATE", 9, 12, 6)
	GameTheme.style_cta_button(_save_name_btn, "ROYAL", 9, 14, 7)
	GameTheme.style_cta_button(_equip_avatar_btn, "ROYAL", 9, 14, 7)
	GameTheme.style_cta_button(_daily_claim_btn, "EMERALD", 10, 16, 8)
	GameTheme.style_cta_button(_save_deck_btn, "GOLD", 10, 16, 8)
	GameTheme.style_cta_button(_prev_page_btn, "SLATE", 8, 10, 5)
	GameTheme.style_cta_button(_next_page_btn, "SLATE", 8, 10, 5)
	GameTheme.style_input(_name_input, 9)
	GameTheme.style_option_button(_avatar_opt, 9)
	var xp_bg := GameTheme.make_box(Color(0.05, 0.08, 0.14, 0.95), Color(0.28, 0.44, 0.68, 0.80), 1, 7, 0, 0)
	var xp_fill := GameTheme.make_box(Color(0.20, 0.82, 1.0, 0.98), Color(0.55, 0.96, 1.0, 0.0), 0, 6, 0, 0)
	_xp_bar.add_theme_stylebox_override("background", xp_bg)
	_xp_bar.add_theme_stylebox_override("fill", xp_fill)


func _on_save_name_pressed() -> void:
	AudioManager.play_cue("select")
	NetworkManager.update_profile({"display_name": _name_input.text.strip_edges()})
	_show_toast(LocalizationManager.translate("PROF_NAME_UPDATED"), Color(0.45, 0.95, 0.62))


func _on_equip_avatar_pressed() -> void:
	var idx := _avatar_opt.selected
	if idx >= 0 and idx < _owned_avatar_ids.size():
		AudioManager.play_cue("select")
		NetworkManager.update_profile({"avatar": _owned_avatar_ids[idx]})
		_show_toast(LocalizationManager.translate("PROF_NAME_UPDATED"), Color(0.45, 0.95, 0.62))


func _show_toast(msg: String, col: Color) -> void:
	_toast_lbl.text = msg
	_toast_lbl.modulate = col


static func _clear_children(container: Node) -> void:
	for c in container.get_children():
		container.remove_child(c)
		c.queue_free()


func _render_deck() -> void:
	_clear_children(_deck_heroes_box)
	var count := _pending_deck.size()
	_deck_summary_lbl.text = LocalizationManager.trf("DECK_SUMMARY_FMT", {
		"count": count,
		"max": DECK_SIZE,
	})
	_save_deck_btn.disabled = (count != DECK_SIZE)

	var roster: Array = _deck_data.get("roster", DEFAULT_HERO_ROSTER)
	for entry in roster:
		var hero: Dictionary = entry
		var ut := str(hero.get("unit_type", ""))
		var in_deck := _pending_deck.has(ut)

		var panel := PanelContainer.new()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		panel.add_child(hbox)

		var txt_vbox := VBoxContainer.new()
		txt_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title_lbl := Label.new()
		title_lbl.text_direction = Control.TEXT_DIRECTION_AUTO
		title_lbl.text = "%s  —  %s" % [
			LocalizationManager.translate(str(hero.get("name_key", ut))),
			LocalizationManager.translate(str(hero.get("role_key", ""))),
		]
		var skill_lbl := Label.new()
		skill_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		skill_lbl.text_direction = Control.TEXT_DIRECTION_AUTO
		skill_lbl.modulate = Color(0.75, 0.88, 1.0)
		skill_lbl.text = "%s: %s" % [
			LocalizationManager.translate(str(hero.get("skill_key", ""))),
			LocalizationManager.translate(str(hero.get("skill_desc_key", ""))),
		]
		txt_vbox.add_child(title_lbl)
		txt_vbox.add_child(skill_lbl)
		hbox.add_child(txt_vbox)

		var toggle_btn := Button.new()
		toggle_btn.custom_minimum_size = Vector2(120, 42)
		toggle_btn.text = LocalizationManager.translate("DECK_IN_BTN" if in_deck else "DECK_ADD_BTN")
		toggle_btn.modulate = Color(0.45, 0.95, 0.62) if in_deck else Color(0.85, 0.92, 1.0)
		toggle_btn.pressed.connect(func() -> void: _toggle_hero_in_deck(ut))
		hbox.add_child(toggle_btn)

		_deck_heroes_box.add_child(panel)


func _toggle_hero_in_deck(unit_type: String) -> void:
	AudioManager.play_cue("select")
	var arr: Array[String] = []
	for item in _pending_deck:
		arr.append(item)
	var idx := arr.find(unit_type)
	if idx >= 0:
		arr.remove_at(idx)
	elif arr.size() < DECK_SIZE:
		arr.append(unit_type)
	else:
		_show_toast(LocalizationManager.trf("DECK_FULL_TOAST_FMT", {"max": DECK_SIZE}), Color(1.0, 0.78, 0.30))
		return
	_pending_deck = PackedStringArray(arr)
	_render_deck()


func _on_save_deck_pressed() -> void:
	if _pending_deck.size() != DECK_SIZE:
		return
	AudioManager.play_cue("select")
	AppConfig.selected_hero_deck = PackedStringArray(_pending_deck)
	if NetworkManager.has_guest_session():
		NetworkManager.update_hero_deck(_pending_deck)
	else:
		_show_toast(LocalizationManager.translate("DECK_SAVED_TOAST"), Color(0.45, 0.95, 0.62))


func _render_trophy_road() -> void:
	_clear_children(_trophy_road_box)
	if _trophy_data.is_empty():
		_trophy_summary_lbl.text = LocalizationManager.trf("TROPHY_SUMMARY_FMT", {
			"trophies": 0,
			"highest": 0,
			"arena": LocalizationManager.translate("ARENA_COURTYARD"),
		})
		return
	var cur_trophies := int(_trophy_data.get("trophies", 0))
	var high_trophies := int(_trophy_data.get("highest_trophies", cur_trophies))
	var arena_key := str(_trophy_data.get("arena_key", "ARENA_COURTYARD"))
	_trophy_summary_lbl.text = LocalizationManager.trf("TROPHY_SUMMARY_FMT", {
		"trophies": cur_trophies,
		"highest": high_trophies,
		"arena": LocalizationManager.translate(arena_key),
	})
	var milestones: Array = _trophy_data.get("milestones", [])
	for item in milestones:
		var ms: Dictionary = item
		var mid := str(ms.get("milestone_id", ""))
		var req := int(ms.get("required_trophies", 0))
		var soft_r := int(ms.get("soft_reward", 0))
		var prem_r := int(ms.get("premium_reward", 0))
		var unlocked := bool(ms.get("unlocked", false))
		var claimed := bool(ms.get("claimed", false))

		var panel := PanelContainer.new()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		panel.add_child(hbox)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.text_direction = Control.TEXT_DIRECTION_AUTO
		lbl.text = LocalizationManager.trf("TROPHY_ROW_FMT", {
			"arena": LocalizationManager.translate(str(ms.get("arena_key", "ARENA_COURTYARD"))),
			"req": req,
			"soft": soft_r,
			"prem": prem_r,
		})
		hbox.add_child(lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(115, 42)
		if claimed:
			btn.text = LocalizationManager.translate("BTN_CLAIMED")
			btn.disabled = true
		elif unlocked:
			btn.text = LocalizationManager.translate("BTN_CLAIM")
			btn.disabled = false
			btn.pressed.connect(func() -> void:
				AudioManager.play_cue("purchase")
				NetworkManager.claim_trophy_milestone(mid)
			)
		else:
			btn.text = LocalizationManager.trf("TROPHY_LOCKED_FMT", {"req": req})
			btn.disabled = true
		hbox.add_child(btn)
		_trophy_road_box.add_child(panel)
