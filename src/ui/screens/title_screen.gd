class_name TitleScreen
extends Control

# Clean, lively sports-arcade Title Lobby:
# - Slim top bar (Player Lv + Coins pill, Sound toggle)
# - Crisp left play card (1v1, 2v2, TẬP LUYỆN, TỦ ĐỒ)
# - Compact lobby dock (XẾP HẠNG live DB modal + GIẢI ĐẤU / ĐẤU ONLINE coming-soon previews)
# - Full sunlit 3D Chibi athlete + cheering stadium showcase on the right!

var _backdrop: MenuBackdrop3D
var _player_lbl: Label
var _coins_lbl: Label
var _settings_btn: Button
var _settings_modal: SettingsModal
var _notice_panel: PanelContainer
var _notice_lbl: Label
var _notice_timer: float = 0.0

var _lb_overlay: Control
var _lb_rows_box: VBoxContainer
var _lb_tab_1v1: Button
var _lb_tab_2v2: Button
var _lb_mode: String = "1v1"


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_layout()
	_refresh_header()
	ProfileStore.profile_updated.connect(_on_data_updated)
	CatalogDB.catalog_synced.connect(_on_data_updated)


func _process(delta: float) -> void:
	if _notice_timer > 0.0:
		_notice_timer = maxf(0.0, _notice_timer - delta)
		if _notice_timer <= 0.0 and _notice_panel != null:
			_notice_panel.visible = false


func _build_layout() -> void:
	var svc := SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	add_child(svc)

	var sv := SubViewport.new()
	sv.handle_input_locally = false
	sv.msaa_3d = Viewport.MSAA_2X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(sv)

	_backdrop = MenuBackdrop3D.new()
	_backdrop.set_framing(&"title")
	sv.add_child(_backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 12)
	margin.add_child(root_v)

	# --- 1. Slim Top Header Bar ---
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	root_v.add_child(top_bar)

	var profile_pill := PanelContainer.new()
	profile_pill.add_theme_stylebox_override("panel", _make_pill_style(Color(0.07, 0.11, 0.19, 0.84), Color(0.24, 0.90, 0.72, 0.55)))
	top_bar.add_child(profile_pill)

	var p_row := HBoxContainer.new()
	p_row.add_theme_constant_override("separation", 14)
	var p_pad := MarginContainer.new()
	p_pad.add_theme_constant_override("margin_left", 16)
	p_pad.add_theme_constant_override("margin_right", 16)
	p_pad.add_theme_constant_override("margin_top", 8)
	p_pad.add_theme_constant_override("margin_bottom", 8)
	profile_pill.add_child(p_pad)
	p_pad.add_child(p_row)

	_player_lbl = UIPalette.make_label("YunaPlayer  •  LV.1", 14, UIPalette.TEXT_PRIMARY, &"extrabold")
	_coins_lbl = UIPalette.make_label("600 XU", 14, UIPalette.ACCENT_AMBER, &"extrabold")
	p_row.add_child(_player_lbl)
	p_row.add_child(_coins_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(spacer)

	_settings_btn = UIPalette.make_button("⚙ CÀI ĐẶT", &"glass", Vector2(128.0, 38.0), 13)
	_settings_btn.pressed.connect(func() -> void:
		GameBus.ui_clicked.emit()
		if _settings_modal != null:
			_settings_modal.open_modal()
	)
	top_bar.add_child(_settings_btn)

	# --- 2. Main Lobby Content (Left Play Card + Open 3D Arena Right) ---
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(body)

	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(390.0, 0.0)
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 12)
	body.add_child(left_col)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIPalette.make_glass_card(Color(1.0, 1.0, 1.0, 0.24), 24))
	left_col.add_child(card)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 26)
	pad.add_theme_constant_override("margin_right", 26)
	pad.add_theme_constant_override("margin_top", 24)
	pad.add_theme_constant_override("margin_bottom", 24)
	card.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 13)
	pad.add_child(vbox)

	# Vibrant arcade title + compact season tag
	var season_tag := UIPalette.make_label("MÙA 1  •  ĐẤU TRƯỜNG CẦU LÔNG", 11, UIPalette.ACCENT_CYAN, &"extrabold")
	season_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(season_tag)

	var title := UIPalette.make_label("BADMINTON", 42, UIPalette.TEXT_PRIMARY, &"extrabold")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_shadow_color", Color(0.03, 0.08, 0.18, 0.72))
	title.add_theme_constant_override("shadow_offset_y", 4)
	vbox.add_child(title)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 12)
	vbox.add_child(mode_row)

	for m_id: StringName in [&"1v1", &"2v2"]:
		var btn := UIPalette.make_button(String(m_id), &"primary", Vector2(140.0, 56.0), 22)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void: _launch_mode(m_id))
		mode_row.add_child(btn)

	var mid_row := HBoxContainer.new()
	mid_row.add_theme_constant_override("separation", 12)
	vbox.add_child(mid_row)

	var practice_btn := UIPalette.make_button("TẬP LUYỆN", &"mint", Vector2(0.0, 48.0), 15)
	practice_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	practice_btn.pressed.connect(func() -> void:
		GameBus.ui_clicked.emit()
		GameBus.request_start_practice.emit()
	)
	mid_row.add_child(practice_btn)

	var locker_btn := UIPalette.make_button("TỦ ĐỒ", &"amber", Vector2(0.0, 48.0), 15)
	locker_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	locker_btn.pressed.connect(func() -> void:
		GameBus.ui_clicked.emit()
		GameBus.request_open_locker.emit()
	)
	mid_row.add_child(locker_btn)

	# Sleek divider line
	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.color = Color(1.0, 1.0, 1.0, 0.14)
	vbox.add_child(sep)

	# --- 3. Compact Exciting Feature Dock (Leaderboard + Upcoming Modes) ---
	var dock := HBoxContainer.new()
	dock.add_theme_constant_override("separation", 8)
	vbox.add_child(dock)

	var lb_btn := _make_dock_tile("XẾP HẠNG", "LIVE", UIPalette.ACCENT_MINT, false)
	lb_btn.pressed.connect(_open_leaderboard)
	dock.add_child(lb_btn)

	var cup_btn := _make_dock_tile("GIẢI ĐẤU", "SẮP MỞ", UIPalette.ACCENT_AMBER, true)
	cup_btn.pressed.connect(func() -> void: _show_notice("Giải Đấu Cúp Mùa — Đang phát triển!"))
	dock.add_child(cup_btn)

	var pvp_btn := _make_dock_tile("ONLINE", "SẮP MỞ", UIPalette.ACCENT_CYAN, true)
	pvp_btn.pressed.connect(func() -> void: _show_notice("Ghép Trận PvP Online — Đang phát triển!"))
	dock.add_child(pvp_btn)

	# Subtle compact coming-soon toast pill directly beneath card
	_notice_panel = PanelContainer.new()
	_notice_panel.add_theme_stylebox_override("panel", _make_pill_style(Color(0.08, 0.13, 0.24, 0.92), Color(1.0, 0.72, 0.20, 0.70)))
	_notice_panel.visible = false
	left_col.add_child(_notice_panel)

	var n_pad := MarginContainer.new()
	n_pad.add_theme_constant_override("margin_left", 16)
	n_pad.add_theme_constant_override("margin_right", 16)
	n_pad.add_theme_constant_override("margin_top", 10)
	n_pad.add_theme_constant_override("margin_bottom", 10)
	_notice_panel.add_child(n_pad)

	_notice_lbl = UIPalette.make_label("", 13, Color(1.0, 0.92, 0.56), &"bold")
	_notice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n_pad.add_child(_notice_lbl)

	# --- 4. Live Leaderboard Overlay Modal (Hidden until clicked) ---
	_build_leaderboard_modal()

	# --- 5. Volume & Audio Settings Modal ---
	_settings_modal = SettingsModal.new()
	add_child(_settings_modal)


func _make_dock_tile(title_text: String, badge_text: String, badge_col: Color, dimmed: bool) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0.0, 56.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var bg := Color(0.10, 0.16, 0.28, 0.80 if dimmed else 0.94)
	var bg_h := Color(0.15, 0.24, 0.40, 0.95)
	var bdr := Color(badge_col.r, badge_col.g, badge_col.b, 0.35 if dimmed else 0.75)
	btn.add_theme_stylebox_override("normal", _make_pill_style(bg, bdr, 12))
	btn.add_theme_stylebox_override("hover", _make_pill_style(bg_h, badge_col, 12))
	btn.add_theme_stylebox_override("pressed", _make_pill_style(Color(0.06, 0.10, 0.18, 0.95), badge_col, 12))

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	btn.add_child(box)

	var l_title := UIPalette.make_label(title_text, 12, UIPalette.TEXT_PRIMARY if not dimmed else Color(0.86, 0.90, 0.96, 0.92), &"extrabold")
	l_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(l_title)

	var l_badge := UIPalette.make_label(badge_text, 10, badge_col, &"bold")
	l_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(l_badge)
	return btn


func _make_pill_style(bg: Color, border: Color, radius: int = 16) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.set_corner_radius_all(radius)
	st.set_border_width_all(1)
	st.border_color = border
	return st


func _build_leaderboard_modal() -> void:
	_lb_overlay = Control.new()
	_lb_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lb_overlay.visible = false
	add_child(_lb_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.06, 0.12, 0.62)
	_lb_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lb_overlay.add_child(center)

	var modal := PanelContainer.new()
	modal.custom_minimum_size = Vector2(460.0, 0.0)
	modal.add_theme_stylebox_override("panel", UIPalette.make_glass_card(Color(0.24, 0.90, 0.72, 0.55), 22))
	center.add_child(modal)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 24)
	pad.add_theme_constant_override("margin_right", 24)
	pad.add_theme_constant_override("margin_top", 20)
	pad.add_theme_constant_override("margin_bottom", 20)
	modal.add_child(pad)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	pad.add_child(v)

	var head := HBoxContainer.new()
	v.add_child(head)

	var h_title := UIPalette.make_label("BẢNG XẾP HẠNG", 22, UIPalette.TEXT_PRIMARY, &"extrabold")
	h_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(h_title)

	var close_btn := UIPalette.make_button("✕", &"glass", Vector2(40.0, 36.0), 15)
	close_btn.pressed.connect(func() -> void:
		GameBus.ui_clicked.emit()
		_lb_overlay.visible = false
	)
	head.add_child(close_btn)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)

	_lb_tab_1v1 = UIPalette.make_button("ĐƠN 1v1", &"primary", Vector2(0.0, 38.0), 13)
	_lb_tab_1v1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lb_tab_1v1.pressed.connect(func() -> void: _switch_lb_mode("1v1"))
	tabs.add_child(_lb_tab_1v1)

	_lb_tab_2v2 = UIPalette.make_button("ĐÔI 2v2", &"glass", Vector2(0.0, 38.0), 13)
	_lb_tab_2v2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lb_tab_2v2.pressed.connect(func() -> void: _switch_lb_mode("2v2"))
	tabs.add_child(_lb_tab_2v2)

	_lb_rows_box = VBoxContainer.new()
	_lb_rows_box.add_theme_constant_override("separation", 6)
	v.add_child(_lb_rows_box)


func _open_leaderboard() -> void:
	GameBus.ui_clicked.emit()
	_lb_overlay.visible = true
	_load_leaderboard(_lb_mode)


func _switch_lb_mode(mode_id: String) -> void:
	GameBus.ui_clicked.emit()
	_lb_mode = mode_id
	_lb_tab_1v1.modulate = Color(1.0, 1.0, 1.0) if mode_id == "1v1" else Color(0.70, 0.76, 0.85)
	_lb_tab_2v2.modulate = Color(1.0, 1.0, 1.0) if mode_id == "2v2" else Color(0.70, 0.76, 0.85)
	_load_leaderboard(mode_id)


func _load_leaderboard(mode_id: String) -> void:
	for c in _lb_rows_box.get_children():
		c.queue_free()
	var loading := UIPalette.make_label("Đang tải bảng xếp hạng...", 13, UIPalette.TEXT_MUTED, &"medium")
	loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lb_rows_box.add_child(loading)

	var res := await BackendClient.fetch_leaderboard(mode_id, 6)
	if not is_inside_tree():
		return
	for c in _lb_rows_box.get_children():
		c.queue_free()

	var entries: Array = []
	if res["ok"]:
		var raw: Variant = res["data"].get("entries", [])
		if raw is Array:
			entries = raw

	# Top up with seasonal AI showcase rivals if DB currently only has 1-2 test accounts
	var my_name := str(ProfileStore.data.get("display_name", "YunaPlayer"))
	if entries.size() < 5:
		var showcase := [
			{"display_name": "Kento_S", "mmr": 1420, "wins": 18, "losses": 3},
			{"display_name": "HanaSmash", "mmr": 1280, "wins": 14, "losses": 5},
			{"display_name": "KaiAero", "mmr": 1150, "wins": 9, "losses": 4},
			{"display_name": "RenDrop", "mmr": 1060, "wins": 7, "losses": 5},
		]
		for s in showcase:
			if entries.size() >= 6:
				break
			var exists := false
			for e in entries:
				if str(e.get("display_name", "")) == str(s["display_name"]):
					exists = true
					break
			if not exists:
				entries.append(s)

	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("mmr", 0)) > int(b.get("mmr", 0))
	)

	var rank := 1
	for item in entries:
		if rank > 6:
			break
		var e: Dictionary = item as Dictionary
		var pname := str(e.get("display_name", "Player"))
		var mmr := int(e.get("mmr", 1000))
		var wins := int(e.get("wins", 0))
		var losses := int(e.get("losses", 0))
		var is_me := pname == my_name
		_lb_rows_box.add_child(_make_lb_row(rank, pname, mmr, wins, losses, is_me))
		rank += 1


func _make_lb_row(rank: int, pname: String, mmr: int, wins: int, losses: int, is_me: bool) -> PanelContainer:
	var row_panel := PanelContainer.new()
	var bg := Color(0.12, 0.34, 0.32, 0.85) if is_me else Color(0.09, 0.14, 0.24, 0.78)
	var bdr := UIPalette.ACCENT_MINT if is_me else Color(1.0, 1.0, 1.0, 0.12)
	row_panel.add_theme_stylebox_override("panel", _make_pill_style(bg, bdr, 12))

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	row_panel.add_child(pad)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	pad.add_child(h)

	var r_col := Color(1.0, 0.84, 0.24) if rank == 1 else (Color(0.84, 0.90, 0.96) if rank == 2 else (Color(0.92, 0.58, 0.32) if rank == 3 else UIPalette.TEXT_MUTED))
	var r_lbl := UIPalette.make_label("#%d" % rank, 15, r_col, &"extrabold")
	r_lbl.custom_minimum_size = Vector2(34.0, 0.0)
	h.add_child(r_lbl)

	var n_lbl := UIPalette.make_label(pname + (" (BẠN)" if is_me else ""), 14, UIPalette.TEXT_PRIMARY, &"bold")
	n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(n_lbl)

	var wl_lbl := UIPalette.make_label("%dW-%dL" % [wins, losses], 12, UIPalette.TEXT_MUTED, &"medium")
	h.add_child(wl_lbl)

	var m_lbl := UIPalette.make_label("%d" % mmr, 15, UIPalette.ACCENT_CYAN, &"extrabold")
	m_lbl.custom_minimum_size = Vector2(54.0, 0.0)
	m_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(m_lbl)
	return row_panel


func _show_notice(msg: String) -> void:
	GameBus.ui_clicked.emit()
	_notice_lbl.text = msg
	_notice_panel.visible = true
	_notice_timer = 2.4


func _refresh_header() -> void:
	if _player_lbl != null:
		var pname := str(ProfileStore.data.get("display_name", "YunaPlayer"))
		var lv := int(ProfileStore.data.get("level", 1))
		_player_lbl.text = "%s  •  LV.%d" % [pname, lv]
	if _coins_lbl != null:
		_coins_lbl.text = "%d XU" % int(ProfileStore.data.get("coins", 600))


func _on_data_updated() -> void:
	_refresh_header()
	if _backdrop != null:
		_backdrop.refresh_loadout()


func _launch_mode(mode_id: StringName) -> void:
	GameBus.ui_clicked.emit()
	UserSettings.last_mode_id = mode_id
	UserSettings.save_settings()
	GameBus.request_start_match.emit(mode_id)
