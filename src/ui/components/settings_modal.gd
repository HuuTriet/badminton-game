class_name SettingsModal
extends Control

# Clean, minimalist audio & settings overlay shared by TitleScreen and MatchHUD.
signal closed

var _master_slider: HSlider
var _master_val: Label
var _sfx_slider: HSlider
var _sfx_val: Label
var _crowd_slider: HSlider
var _crowd_val: Label
var _mute_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()
	_sync_from_settings()


func _emit_click() -> void:
	var bus := get_node_or_null("/root/GameBus")
	if bus != null:
		bus.ui_clicked.emit()


func _get_settings() -> Node:
	return get_node_or_null("/root/UserSettings")


func open_modal() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sync_from_settings()
	visible = true


func close_modal() -> void:
	visible = false
	closed.emit()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.06, 0.12, 0.58)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(400.0, 0.0)
	card.add_theme_stylebox_override("panel", UIPalette.make_glass_card(Color(0.24, 0.90, 0.72, 0.55), 22))
	center.add_child(card)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 24)
	pad.add_theme_constant_override("margin_right", 24)
	pad.add_theme_constant_override("margin_top", 20)
	pad.add_theme_constant_override("margin_bottom", 20)
	card.add_child(pad)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	pad.add_child(v)

	var head := HBoxContainer.new()
	v.add_child(head)

	var ttl := UIPalette.make_label("CÀI ĐẶT ÂM THANH", 20, UIPalette.TEXT_PRIMARY, &"extrabold")
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(ttl)

	var x_btn := UIPalette.make_button("✕", &"glass", Vector2(38.0, 36.0), 15)
	x_btn.pressed.connect(func() -> void:
		_emit_click()
		close_modal()
	)
	head.add_child(x_btn)

	var m_row := _make_slider_row("Âm lượng tổng", func(val: float) -> void:
		var us := _get_settings()
		if us != null:
			us.master_volume = val
			us.sfx_enabled = val > 0.005
			us.save_settings()
		_sync_from_settings()
	)
	v.add_child(m_row["root"])
	_master_slider = m_row["slider"]
	_master_val = m_row["label"]

	var s_row := _make_slider_row("Tiếng vợt & hiệu ứng", func(val: float) -> void:
		var us := _get_settings()
		if us != null:
			us.sfx_volume = val
			us.save_settings()
		_sync_from_settings()
	)
	v.add_child(s_row["root"])
	_sfx_slider = s_row["slider"]
	_sfx_val = s_row["label"]

	var c_row := _make_slider_row("Tiếng khán giả", func(val: float) -> void:
		var us := _get_settings()
		if us != null:
			us.crowd_volume = val
			us.save_settings()
		_sync_from_settings()
	)
	v.add_child(c_row["root"])
	_crowd_slider = c_row["slider"]
	_crowd_val = c_row["label"]

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	v.add_child(foot)

	_mute_btn = UIPalette.make_button("TẮT TIẾNG", &"glass", Vector2(0.0, 42.0), 13)
	_mute_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mute_btn.pressed.connect(func() -> void:
		var us := _get_settings()
		if us != null:
			us.sfx_enabled = not us.sfx_enabled
			us.save_settings()
			if us.sfx_enabled:
				_emit_click()
		_sync_from_settings()
	)
	foot.add_child(_mute_btn)

	var ok_btn := UIPalette.make_button("XONG", &"mint", Vector2(0.0, 42.0), 14)
	ok_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok_btn.pressed.connect(func() -> void:
		_emit_click()
		close_modal()
	)
	foot.add_child(ok_btn)


func _make_slider_row(title_text: String, on_change: Callable) -> Dictionary:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)

	var top := HBoxContainer.new()
	box.add_child(top)

	var l := UIPalette.make_label(title_text, 13, UIPalette.TEXT_PRIMARY, &"bold")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(l)

	var vl := UIPalette.make_label("70%", 13, UIPalette.ACCENT_CYAN, &"extrabold")
	top.add_child(vl)

	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.custom_minimum_size = Vector2(0.0, 24.0)
	sl.value_changed.connect(on_change)
	box.add_child(sl)

	return {"root": box, "slider": sl, "label": vl}


func _sync_from_settings() -> void:
	var us := _get_settings()
	if _master_slider == null or us == null:
		return
	_master_slider.set_value_no_signal(us.master_volume)
	_master_val.text = "%d%%" % int(round(us.master_volume * 100.0))
	_sfx_slider.set_value_no_signal(us.sfx_volume)
	_sfx_val.text = "%d%%" % int(round(us.sfx_volume * 100.0))
	_crowd_slider.set_value_no_signal(us.crowd_volume)
	_crowd_val.text = "%d%%" % int(round(us.crowd_volume * 100.0))
	_mute_btn.text = "TẮT TIẾNG" if us.sfx_enabled else "BẬT TIẾNG"
