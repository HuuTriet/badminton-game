class_name LockerScreen
extends Control

# Full Locker: Heroes (with signature Ultimate Skills!), Rackets, and Arenas — works both Online & Offline!
var _backdrop: MenuBackdrop3D
var _snow_overlay: FestiveSnowOverlay
var _active_tab: String = "outfits"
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
	sv.msaa_3d = Viewport.MSAA_DISABLED if UserSettings.is_smooth_graphics() else Viewport.MSAA_2X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(sv)

	_backdrop = MenuBackdrop3D.new()
	_backdrop.set_framing(&"locker")
	sv.add_child(_backdrop)

	_snow_overlay = FestiveSnowOverlay.new()
	add_child(_snow_overlay)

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
	drawer.custom_minimum_size = Vector2(610.0, 0.0)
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
	header.add_child(UIPalette.make_label("TỦ ĐỒ & TUYỆT KỸ", 24, UIPalette.TEXT_PRIMARY, &"extrabold"))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)
	_coins_lbl = UIPalette.make_label("800 XU", 18, UIPalette.ACCENT_AMBER, &"extrabold")
	header.add_child(_coins_lbl)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	vbox.add_child(tab_row)
	for t in [["outfits", "NHÂN VẬT (10)"], ["rackets", "VỢT (8)"], ["courts", "SÂN (6)"]]:
		var cat: String = t[0]
		var b := UIPalette.make_button(str(t[1]), &"glass", Vector2(140.0, 40.0), 14)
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
	if _snow_overlay != null:
		_snow_overlay.set_festive_enabled(ProfileStore.get_equipped_court_id() == "christmas_concert")


func _refresh() -> void:
	if _snow_overlay != null:
		_snow_overlay.set_festive_enabled(ProfileStore.get_equipped_court_id() == "christmas_concert")
	_coins_lbl.text = "%d XU" % int(ProfileStore.data.get("coins", 0))

	for cat: String in _tab_buttons.keys():
		var b: Button = _tab_buttons[cat]
		b.modulate = Color(1.0, 1.0, 1.0) if cat == _active_tab else Color(0.65, 0.72, 0.80)

	for c in _grid.get_children():
		c.queue_free()

	var order: Array[String]
	var source: Dictionary
	var equipped_id: String
	match _active_tab:
		"outfits":
			order = CatalogDB.outfit_order
			source = CatalogDB.outfits
			equipped_id = ProfileStore.get_equipped_outfit_id()
		"rackets":
			order = CatalogDB.racket_order
			source = CatalogDB.rackets
			equipped_id = ProfileStore.get_equipped_racket_id()
		_:
			order = CatalogDB.court_order
			source = CatalogDB.courts
			equipped_id = ProfileStore.get_equipped_court_id()

	for item_id: String in order:
		_grid.add_child(_build_card(item_id, source[item_id], item_id == equipped_id))


func _build_card(item_id: String, item: Dictionary, is_equipped: bool) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(265.0, 260.0 if _active_tab == "outfits" else 226.0)
	panel.add_theme_stylebox_override("panel", UIPalette.make_glass_card(UIPalette.ACCENT_MINT if is_equipped else Color(1.0, 1.0, 1.0, 0.16), 16))

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 12)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	pad.add_child(vbox)

	var preview := TextureRect.new()
	preview.custom_minimum_size = Vector2(0.0, 118.0)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tp := str(item.get("preview_texture", ""))
	if ResourceLoader.exists(tp):
		preview.texture = load(tp) as Texture2D
	vbox.add_child(preview)

	var rarity := str(item.get("rarity", "starter")).to_upper()
	var rarity_col := Color(1.0, 0.78, 0.22) if rarity == "LEGENDARY" else (Color(0.84, 0.42, 1.0) if rarity == "EPIC" else (Color(0.28, 0.88, 1.0) if rarity == "RARE" else Color(0.72, 0.84, 0.94)))
	var name_lbl := UIPalette.make_label(str(item.get("display_name", item_id)), 15, UIPalette.TEXT_PRIMARY, &"extrabold")
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(name_lbl)

	if _active_tab == "outfits":
		var sk := HeroSkillDB.get_skill_for_outfit(item_id)
		var role_lbl := UIPalette.make_label("%s  •  %s" % [rarity, str(sk.get("role_tag", ""))], 10, rarity_col, &"extrabold")
		role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(role_lbl)
		var sk_lbl := UIPalette.make_label(str(sk["badge"]), 11, sk["accent_color"] as Color, &"extrabold")
		sk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(sk_lbl)
		var desc_lbl := UIPalette.make_label(str(sk["short_desc"]), 10, UIPalette.TEXT_MUTED, &"medium")
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(desc_lbl)
	else:
		var r_lbl := UIPalette.make_label(rarity, 10, rarity_col, &"extrabold")
		r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(r_lbl)

	var owned := ProfileStore.owns_item(_active_tab, item_id)
	var price := int(item.get("price_coins", 0))
	var variant := &"mint" if is_equipped else (&"primary" if owned else &"amber")
	var btn_text := "ĐANG DÙNG" if is_equipped else ("CHỌN" if owned else "%d XU" % price)
	var btn := UIPalette.make_button(btn_text, variant, Vector2(0.0, 36.0), 13)
	btn.disabled = is_equipped or (not owned and int(ProfileStore.data.get("coins", 0)) < price)
	var cat_copy := _active_tab
	btn.pressed.connect(func() -> void:
		GameBus.ui_clicked.emit()
		ProfileStore.unlock_and_equip(cat_copy, item_id, price)
	)
	vbox.add_child(btn)
	return panel
