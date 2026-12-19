class_name LockerScreen
extends Control

# Minimalist Locker: Rackets & Courts only (characters are auto-randomized & equal!)
var _backdrop: MenuBackdrop3D
var _active_tab: String = "rackets"
var _coins_lbl: Label
var _grid: GridContainer
var _tab_buttons: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_layout()
	ProfileStore.profile_updated.connect(_on_store_changed)
	CatalogDB.catalog_synced.connect(_on_store_changed)
	_refresh()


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
	_backdrop.set_framing(&"locker")
	sv.add_child(_backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)

	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 24)
	margin.add_child(split)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(left_col)

	var back_row := HBoxContainer.new()
	left_col.add_child(back_row)
	var back_btn := UIPalette.make_button("←", &"light", Vector2(54.0, 42.0), 20)
	back_btn.pressed.connect(func() -> void:
		GameBus.ui_clicked.emit()
		GameBus.request_return_to_title.emit()
	)
	back_row.add_child(back_btn)

	var drawer := PanelContainer.new()
	drawer.custom_minimum_size = Vector2(580.0, 0.0)
	drawer.add_theme_stylebox_override("panel", UIPalette.make_glass_card(Color(1.0, 1.0, 1.0, 0.22), 22))
	split.add_child(drawer)

	var dpad := MarginContainer.new()
	dpad.add_theme_constant_override("margin_left", 20)
	dpad.add_theme_constant_override("margin_right", 20)
	dpad.add_theme_constant_override("margin_top", 18)
	dpad.add_theme_constant_override("margin_bottom", 18)
	drawer.add_child(dpad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	dpad.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	header.add_child(UIPalette.make_label("TỦ ĐỒ", 24, UIPalette.TEXT_PRIMARY, &"extrabold"))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)
	_coins_lbl = UIPalette.make_label("600", 18, UIPalette.ACCENT_AMBER, &"extrabold")
	header.add_child(_coins_lbl)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	vbox.add_child(tab_row)
	for t in [["rackets", "VỢT"], ["courts", "SÂN"]]:
		var cat: String = t[0]
		var b := UIPalette.make_button(str(t[1]), &"glass", Vector2(180.0, 40.0), 14)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			GameBus.ui_clicked.emit()
			_active_tab = cat
			_refresh()
		)
		tab_row.add_child(b)
		_tab_buttons[cat] = b

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_grid)


func _on_store_changed() -> void:
	_refresh()
	if _backdrop != null:
		_backdrop.refresh_loadout()


func _refresh() -> void:
	_coins_lbl.text = "%d COINS" % int(ProfileStore.data.get("coins", 0))

	for cat: String in _tab_buttons.keys():
		var b: Button = _tab_buttons[cat]
		b.modulate = Color(1.0, 1.0, 1.0) if cat == _active_tab else Color(0.65, 0.72, 0.80)

	for c in _grid.get_children():
		c.queue_free()

	var order: Array[String] = CatalogDB.racket_order if _active_tab == "rackets" else CatalogDB.court_order
	var source: Dictionary = CatalogDB.rackets if _active_tab == "rackets" else CatalogDB.courts
	var equipped_id := ProfileStore.get_equipped_racket_id() if _active_tab == "rackets" else ProfileStore.get_equipped_court_id()

	for item_id: String in order:
		_grid.add_child(_build_card(item_id, source[item_id], item_id == equipped_id))


func _build_card(item_id: String, item: Dictionary, is_equipped: bool) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(250.0, 226.0)
	panel.add_theme_stylebox_override("panel", UIPalette.make_glass_card(UIPalette.ACCENT_MINT if is_equipped else Color(1.0, 1.0, 1.0, 0.16), 16))

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 12)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	pad.add_child(vbox)

	var preview := TextureRect.new()
	preview.custom_minimum_size = Vector2(0.0, 118.0)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tp := str(item.get("preview_texture", ""))
	if ResourceLoader.exists(tp):
		preview.texture = load(tp) as Texture2D
	vbox.add_child(preview)

	var name_lbl := UIPalette.make_label(str(item.get("display_name", item_id)), 15, UIPalette.TEXT_PRIMARY, &"extrabold")
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(name_lbl)

	var owned := ProfileStore.owns_item(_active_tab, item_id)
	var price := int(item.get("price_coins", 0))
	var variant := &"mint" if is_equipped else (&"primary" if owned else &"amber")
	var btn_text := "ĐANG DÙNG" if is_equipped else ("DÙNG" if owned else "%d COINS" % price)
	var btn := UIPalette.make_button(btn_text, variant, Vector2(0.0, 36.0), 13)
	btn.disabled = is_equipped or (not ProfileStore.is_online) or (not owned and int(ProfileStore.data.get("coins", 0)) < price)
	var cat_copy := _active_tab
	btn.pressed.connect(func() -> void:
		GameBus.ui_clicked.emit()
		ProfileStore.unlock_and_equip(cat_copy, item_id, price)
	)
	vbox.add_child(btn)
	return panel
