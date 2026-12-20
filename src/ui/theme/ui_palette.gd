class_name UIPalette
extends RefCounted

const FONT_MEDIUM: FontFile = preload("res://assets/fonts/BeVietnamPro-Medium.ttf")
const FONT_BOLD: FontFile = preload("res://assets/fonts/BeVietnamPro-Bold.ttf")
const FONT_EXTRABOLD: FontFile = preload("res://assets/fonts/BeVietnamPro-ExtraBold.ttf")
const FONT_EMOJI: FontFile = preload("res://assets/fonts/UIEmojiColorFallback.ttf")
const FONT_SYMBOLS: FontFile = preload("res://assets/fonts/UISymbolsFallback.ttf")
const FONT_ARROWS: FontFile = preload("res://assets/fonts/UIArrowsFallback.ttf")

static var _fallbacks_wired: bool = false


static func ensure_font_fallbacks() -> void:
	if _fallbacks_wired:
		return
	_fallbacks_wired = true
	var fb: Array[Font] = [FONT_EMOJI, FONT_SYMBOLS, FONT_ARROWS]
	for base_font: FontFile in [FONT_MEDIUM, FONT_BOLD, FONT_EXTRABOLD]:
		base_font.fallbacks = fb
	# Also configure Godot's default project theme font so every Control inherits full Vietnamese + Emoji + Symbols!
	var proj_theme := ThemeDB.get_project_theme()
	if proj_theme != null:
		proj_theme.default_font = FONT_BOLD

const BG_GLASS: Color = Color(0.07, 0.11, 0.19, 0.80)
const BG_LIGHT_CARD: Color = Color(0.97, 0.98, 1.0, 0.95)
const ACCENT_BLUE: Color = Color(0.09, 0.56, 0.98, 1.0)
const ACCENT_CYAN: Color = Color(0.16, 0.84, 0.98, 1.0)
const ACCENT_CORAL: Color = Color(0.95, 0.34, 0.34, 1.0)
const ACCENT_AMBER: Color = Color(1.0, 0.64, 0.14, 1.0)
const ACCENT_MINT: Color = Color(0.14, 0.84, 0.58, 1.0)
const TEXT_PRIMARY: Color = Color(0.98, 0.99, 1.0, 1.0)
const TEXT_DARK: Color = Color(0.09, 0.14, 0.24, 1.0)
const TEXT_MUTED: Color = Color(0.78, 0.86, 0.94, 0.85)


static func make_glass_card(border_color: Color = Color(1.0, 1.0, 1.0, 0.18), radius: int = 18) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = BG_GLASS
	st.set_corner_radius_all(radius)
	st.set_border_width_all(1)
	st.border_color = border_color
	st.shadow_color = Color(0.02, 0.05, 0.12, 0.35)
	st.shadow_size = 16
	st.shadow_offset = Vector2(0.0, 6.0)
	return st


static func make_light_pill(radius: int = 16) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = BG_LIGHT_CARD
	st.set_corner_radius_all(radius)
	st.border_width_bottom = 3
	st.border_color = Color(0.80, 0.86, 0.94, 1.0)
	st.shadow_color = Color(0.02, 0.06, 0.14, 0.28)
	st.shadow_size = 12
	st.shadow_offset = Vector2(0.0, 4.0)
	return st


static func make_label(text: String, font_size: int, color: Color = TEXT_PRIMARY, weight: StringName = &"bold") -> Label:
	ensure_font_fallbacks()
	var lbl := Label.new()
	lbl.text = text
	var f: FontFile = FONT_EXTRABOLD if weight == &"extrabold" else (FONT_MEDIUM if weight == &"medium" else FONT_BOLD)
	lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


static func make_button(text: String, variant: StringName = &"primary", min_size: Vector2 = Vector2(120.0, 44.0), font_size: int = 15) -> Button:
	ensure_font_fallbacks()
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", FONT_EXTRABOLD if variant == &"primary" or variant == &"amber" else FONT_BOLD)
	btn.add_theme_font_size_override("font_size", font_size)

	var bg: Color
	var bg_hover: Color
	var bg_press: Color
	var border_bot: Color
	var txt_col: Color = TEXT_PRIMARY

	match variant:
		&"amber":
			bg = ACCENT_AMBER
			bg_hover = Color(1.0, 0.72, 0.24)
			bg_press = Color(0.88, 0.52, 0.08)
			border_bot = Color(0.76, 0.42, 0.04)
			txt_col = Color(0.10, 0.12, 0.18)
		&"mint":
			bg = ACCENT_MINT
			bg_hover = Color(0.22, 0.92, 0.66)
			bg_press = Color(0.10, 0.70, 0.48)
			border_bot = Color(0.06, 0.56, 0.38)
			txt_col = Color(0.05, 0.14, 0.12)
		&"glass":
			bg = Color(0.08, 0.13, 0.23, 0.78)
			bg_hover = Color(0.14, 0.22, 0.36, 0.90)
			bg_press = Color(0.05, 0.09, 0.16, 0.92)
			border_bot = Color(1.0, 1.0, 1.0, 0.20)
		&"light":
			bg = Color(0.96, 0.98, 1.0, 0.95)
			bg_hover = Color(1.0, 1.0, 1.0, 1.0)
			bg_press = Color(0.86, 0.90, 0.96, 1.0)
			border_bot = Color(0.76, 0.82, 0.90, 1.0)
			txt_col = TEXT_DARK
		_:
			bg = ACCENT_BLUE
			bg_hover = Color(0.18, 0.66, 1.0)
			bg_press = Color(0.05, 0.44, 0.84)
			border_bot = Color(0.04, 0.36, 0.72)

	btn.add_theme_color_override("font_color", txt_col)
	btn.add_theme_color_override("font_hover_color", txt_col)
	btn.add_theme_color_override("font_pressed_color", txt_col)
	btn.add_theme_color_override("font_disabled_color", Color(txt_col.r, txt_col.g, txt_col.b, 0.45))

	btn.add_theme_stylebox_override("normal", _btn_box(bg, border_bot, 3))
	btn.add_theme_stylebox_override("hover", _btn_box(bg_hover, border_bot, 3))
	btn.add_theme_stylebox_override("pressed", _btn_box(bg_press, border_bot, 1))
	btn.add_theme_stylebox_override("disabled", _btn_box(Color(bg.r, bg.g, bg.b, 0.38), Color(0, 0, 0, 0.15), 1))
	return btn


static func _btn_box(bg: Color, border_bot: Color, bot_w: int) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.set_corner_radius_all(12)
	st.border_width_bottom = bot_w
	st.border_color = border_bot
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	return st
