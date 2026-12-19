class_name MatchHUD
extends CanvasLayer

signal reset_pressed
signal menu_pressed
signal clear_shot(aim_x: float, manual_aim: bool)
signal drop_shot(aim_x: float, manual_aim: bool)
signal smash_shot(aim_x: float, manual_aim: bool)

var move_stick: TouchJoystick

var _score_wrap: VBoxContainer
var _score_home_lbl: Label
var _score_away_lbl: Label
var _set_lbl: Label
var _toast_lbl: Label
var _toast_timer: float = 0.0
var _flash_rect: ColorRect
var _flash_timer: float = 0.0
var _flash_duration: float = 0.14
var _flash_peak: float = 0.0
var _settings_modal: SettingsModal


func _ready() -> void:
	_build_ui()


func _process(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.12)
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - real_dt)
		if _toast_timer <= 0.0:
			_toast_lbl.visible = false
	if _flash_timer > 0.0 and _flash_rect != null:
		_flash_timer = maxf(0.0, _flash_timer - real_dt)
		var frac := clampf(_flash_timer / maxf(_flash_duration, 0.01), 0.0, 1.0)
		_flash_rect.color.a = _flash_peak * frac * frac
		if _flash_timer <= 0.0:
			_flash_rect.visible = false


func is_settings_open() -> bool:
	return _settings_modal != null and _settings_modal.visible


func close_settings() -> void:
	if _settings_modal != null:
		_settings_modal.close_modal()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Zero-clutter impact flash overlay (only flashes 0.14s on Jump Smash contact!)
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1.0, 0.90, 0.48, 0.0)
	_flash_rect.visible = false
	root.add_child(_flash_rect)

	# Ultra-minimalist top-center BWF Scoreboard (Score + tiny Set/Mode sub-pill!)
	_score_wrap = VBoxContainer.new()
	_score_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_score_wrap.offset_left = -114.0
	_score_wrap.offset_right = 114.0
	_score_wrap.offset_top = 12.0
	_score_wrap.offset_bottom = 86.0
	_score_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	_score_wrap.add_theme_constant_override("separation", 4)
	_score_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_score_wrap)

	var score_panel := PanelContainer.new()
	score_panel.custom_minimum_size = Vector2(216.0, 46.0)
	var sb_st := StyleBoxFlat.new()
	sb_st.bg_color = Color(0.08, 0.10, 0.14, 0.92)
	sb_st.set_corner_radius_all(22)
	sb_st.set_border_width_all(3)
	sb_st.border_color = Color(0.04, 0.05, 0.08, 1.0)
	score_panel.add_theme_stylebox_override("panel", sb_st)
	_score_wrap.add_child(score_panel)

	var sr := HBoxContainer.new()
	sr.alignment = BoxContainer.ALIGNMENT_CENTER
	sr.add_theme_constant_override("separation", 18)
	score_panel.add_child(sr)

	_score_home_lbl = UIPalette.make_label("0", 28, Color(0.26, 0.92, 0.64), &"extrabold")
	var dash := UIPalette.make_label("—", 20, Color(0.65, 0.72, 0.82), &"extrabold")
	_score_away_lbl = UIPalette.make_label("0", 28, Color(0.98, 0.42, 0.64), &"extrabold")
	sr.add_child(_score_home_lbl)
	sr.add_child(dash)
	sr.add_child(_score_away_lbl)

	var sub_pill := PanelContainer.new()
	sub_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sub_st := StyleBoxFlat.new()
	sub_st.bg_color = Color(0.08, 0.10, 0.15, 0.84)
	sub_st.set_corner_radius_all(10)
	sub_st.content_margin_left = 10
	sub_st.content_margin_right = 10
	sub_st.content_margin_top = 2
	sub_st.content_margin_bottom = 2
	sub_pill.add_theme_stylebox_override("panel", sub_st)
	_score_wrap.add_child(sub_pill)

	_set_lbl = UIPalette.make_label("SET 1  •  0 - 0  •  ĐƠN", 10, Color(0.84, 0.90, 0.96), &"extrabold")
	sub_pill.add_child(_set_lbl)

	# Tiny unobtrusive back button (top-left)
	var back_btn := UIPalette.make_button("←", &"glass", Vector2(46.0, 38.0), 18)
	back_btn.position = Vector2(16.0, 16.0)
	back_btn.pressed.connect(func() -> void: menu_pressed.emit())
	root.add_child(back_btn)

	# Tiny Settings + Reset icons (top-right — clean & zero clutter!)
	var util := HBoxContainer.new()
	util.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	util.offset_left = -112.0
	util.offset_right = -16.0
	util.offset_top = 16.0
	util.offset_bottom = 54.0
	util.alignment = BoxContainer.ALIGNMENT_END
	util.add_theme_constant_override("separation", 8)
	root.add_child(util)

	var gear_btn := UIPalette.make_button("⚙", &"glass", Vector2(44.0, 38.0), 17)
	gear_btn.pressed.connect(func() -> void:
		var bus := get_node_or_null("/root/GameBus")
		if bus != null:
			bus.ui_clicked.emit()
		if _settings_modal != null:
			_settings_modal.open_modal()
	)
	util.add_child(gear_btn)

	var reset_btn := UIPalette.make_button("↻", &"glass", Vector2(44.0, 38.0), 16)
	reset_btn.pressed.connect(func() -> void: reset_pressed.emit())
	util.add_child(reset_btn)

	# Brief crisp point / fault flash
	_toast_lbl = UIPalette.make_label("", 34, Color(1.0, 0.96, 0.65), &"extrabold")
	_toast_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_lbl.offset_left = -220.0
	_toast_lbl.offset_right = 220.0
	_toast_lbl.offset_top = 92.0
	_toast_lbl.offset_bottom = 142.0
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.14, 0.95))
	_toast_lbl.add_theme_constant_override("outline_size", 8)
	_toast_lbl.visible = false
	root.add_child(_toast_lbl)

	# Mobile-only 2-thumb HUD (never built on PC builds!)
	if PlatformProfile.is_mobile():
		_build_mobile_controls(root)

	# Shared Volume / Audio Settings Modal (hidden until gear button clicked)
	_settings_modal = SettingsModal.new()
	root.add_child(_settings_modal)


func _build_mobile_controls(root: Control) -> void:
	var touch_container := Control.new()
	touch_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(touch_container)

	move_stick = TouchJoystick.new()
	move_stick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	move_stick.offset_left = 30.0
	move_stick.offset_right = 210.0
	move_stick.offset_top = -210.0
	move_stick.offset_bottom = -30.0
	touch_container.add_child(move_stick)

	var clear_pad := _add_pad(touch_container, "CLEAR", UIPalette.ACCENT_BLUE, Vector2(-118.0, -118.0), 86.0)
	clear_pad.shot_triggered.connect(func(ax: float, man: bool) -> void: clear_shot.emit(ax, man))

	var smash_pad := _add_pad(touch_container, "SMASH", UIPalette.ACCENT_CORAL, Vector2(-214.0, -172.0), 92.0)
	smash_pad.shot_triggered.connect(func(ax: float, man: bool) -> void: smash_shot.emit(ax, man))

	var drop_pad := _add_pad(touch_container, "DROP", UIPalette.ACCENT_MINT, Vector2(-298.0, -108.0), 80.0)
	drop_pad.shot_triggered.connect(func(ax: float, man: bool) -> void: drop_shot.emit(ax, man))


func _add_pad(parent: Control, lbl: String, col: Color, off: Vector2, dia: float) -> TouchActionPad:
	var p := TouchActionPad.new()
	p.label_text = lbl
	p.accent_color = col
	p.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	p.offset_left = off.x
	p.offset_right = off.x + dia
	p.offset_top = off.y
	p.offset_bottom = off.y + dia
	parent.add_child(p)
	return p


func set_practice_mode(is_practice: bool) -> void:
	_score_wrap.visible = not is_practice


func update_scoreboard(rules: MatchRules) -> void:
	_score_home_lbl.text = str(rules.scores[0])
	_score_away_lbl.text = str(rules.scores[1])
	var mtag := "ĐÔI" if rules.mode.is_doubles() else "ĐƠN"
	_set_lbl.text = "SET %d  •  %d - %d  •  %s" % [rules.current_set, rules.sets[0], rules.sets[1], mtag]


func flash_toast(text: String, duration: float = 0.90, color: Color = Color(1.0, 0.96, 0.65)) -> void:
	_toast_lbl.text = text
	_toast_lbl.add_theme_color_override("font_color", color)
	_toast_lbl.visible = true
	_toast_timer = duration


func flash_impact(color: Color = Color(1.0, 0.90, 0.45), peak_alpha: float = 0.20, duration: float = 0.14) -> void:
	if _flash_rect == null:
		return
	_flash_rect.color = Color(color.r, color.g, color.b, peak_alpha)
	_flash_rect.visible = true
	_flash_peak = peak_alpha
	_flash_duration = duration
	_flash_timer = duration
