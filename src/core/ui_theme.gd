class_name UITheme
extends RefCounted

const BG_DEEP := Color(0.051, 0.067, 0.090, 1.0)
const PANEL_GLASS := Color(0.063, 0.082, 0.114, 0.90)
const PANEL_SOLID := Color(0.075, 0.098, 0.133, 0.97)
const CARD_BG := Color(0.102, 0.133, 0.180, 0.94)
const CARD_HOVER := Color(0.133, 0.173, 0.231, 0.96)
const INPUT_BG := Color(0.067, 0.086, 0.118, 0.96)
const BORDER := Color(0.188, 0.239, 0.314, 0.90)
const BORDER_LIGHT := Color(0.282, 0.353, 0.459, 0.85)

const TEXT_PRIMARY := Color(0.945, 0.961, 0.976, 1.0)
const TEXT_MUTED := Color(0.580, 0.639, 0.722, 1.0)
const TEXT_DIM := Color(0.412, 0.471, 0.549, 1.0)

const ACCENT := Color(0.220, 0.741, 0.973, 1.0)
const ACCENT_DARK := Color(0.067, 0.420, 0.635, 1.0)
const SUCCESS := Color(0.133, 0.773, 0.369, 1.0)
const WARNING := Color(0.961, 0.620, 0.043, 1.0)
const DANGER := Color(0.937, 0.267, 0.267, 1.0)
const GOLD := Color(0.980, 0.800, 0.180, 1.0)

static var _cached_theme: Theme = null

static func box(
	bg: Color,
	border: Color = Color(0, 0, 0, 0),
	radius: int = 8,
	border_w: int = 1,
	pad_x: int = 12,
	pad_y: int = 8
) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w if border.a > 0.01 else 0)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	s.anti_aliasing = true
	return s

static func build_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme

	var t := Theme.new()
	t.default_font_size = 13

	# Labels
	t.set_color("font_color", "Label", TEXT_PRIMARY)

	# PanelContainer
	t.set_stylebox("panel", "PanelContainer", box(PANEL_GLASS, BORDER, 12, 1, 0, 0))

	# Buttons (default neutral dark slate)
	t.set_stylebox("normal", "Button", box(Color(0.118, 0.153, 0.208, 0.96), BORDER, 8, 1, 12, 8))
	t.set_stylebox("hover", "Button", box(Color(0.157, 0.204, 0.275, 0.98), BORDER_LIGHT, 8, 1, 12, 8))
	t.set_stylebox("pressed", "Button", box(Color(0.086, 0.114, 0.157, 1.0), ACCENT, 8, 1, 12, 8))
	t.set_stylebox("focus", "Button", box(Color(0.145, 0.188, 0.255, 0.96), ACCENT, 8, 1, 12, 8))
	t.set_stylebox("disabled", "Button", box(Color(0.086, 0.106, 0.141, 0.65), Color(0.16, 0.20, 0.26, 0.55), 8, 1, 12, 8))
	t.set_color("font_color", "Button", TEXT_PRIMARY)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", TEXT_DIM)

	# OptionButton
	t.set_stylebox("normal", "OptionButton", box(INPUT_BG, BORDER, 8, 1, 12, 7))
	t.set_stylebox("hover", "OptionButton", box(CARD_BG, BORDER_LIGHT, 8, 1, 12, 7))
	t.set_stylebox("pressed", "OptionButton", box(CARD_BG, ACCENT, 8, 1, 12, 7))
	t.set_stylebox("focus", "OptionButton", box(INPUT_BG, ACCENT, 8, 1, 12, 7))
	t.set_stylebox("disabled", "OptionButton", box(Color(0.07, 0.09, 0.12, 0.6), Color(0.15, 0.19, 0.24, 0.5), 8, 1, 12, 7))
	t.set_color("font_color", "OptionButton", TEXT_PRIMARY)
	t.set_color("font_hover_color", "OptionButton", Color.WHITE)

	# PopupMenu
	t.set_stylebox("panel", "PopupMenu", box(PANEL_SOLID, BORDER_LIGHT, 8, 1, 6, 6))
	t.set_stylebox("hover", "PopupMenu", box(Color(0.15, 0.24, 0.36, 0.96), ACCENT, 6, 0, 8, 6))
	t.set_color("font_color", "PopupMenu", TEXT_PRIMARY)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)

	# LineEdit
	t.set_stylebox("normal", "LineEdit", box(INPUT_BG, BORDER, 8, 1, 12, 8))
	t.set_stylebox("focus", "LineEdit", box(INPUT_BG, ACCENT, 8, 1, 12, 8))
	t.set_stylebox("read_only", "LineEdit", box(Color(0.07, 0.09, 0.12, 0.7), BORDER, 8, 1, 12, 8))
	t.set_color("font_color", "LineEdit", TEXT_PRIMARY)
	t.set_color("font_placeholder_color", "LineEdit", TEXT_DIM)
	t.set_color("caret_color", "LineEdit", ACCENT)

	# ProgressBar
	t.set_stylebox("background", "ProgressBar", box(Color(0.055, 0.075, 0.106, 0.92), Color(0.16, 0.21, 0.28, 0.65), 6, 1, 0, 0))
	t.set_stylebox("fill", "ProgressBar", box(ACCENT, Color(0, 0, 0, 0), 6, 0, 0, 0))

	# HSeparator
	var sep := StyleBoxLine.new()
	sep.color = Color(0.20, 0.26, 0.34, 0.65)
	sep.thickness = 1
	t.set_stylebox("separator", "HSeparator", sep)

	# ScrollBar (slim modern dark)
	var sb_track := box(Color(0.05, 0.07, 0.10, 0.35), Color(0, 0, 0, 0), 4, 0, 0, 0)
	sb_track.content_margin_left = 3
	sb_track.content_margin_right = 3
	var sb_grab := box(Color(0.28, 0.35, 0.45, 0.75), Color(0, 0, 0, 0), 4, 0, 0, 0)
	var sb_grab_h := box(Color(0.38, 0.47, 0.60, 0.92), Color(0, 0, 0, 0), 4, 0, 0, 0)
	t.set_stylebox("scroll", "VScrollBar", sb_track)
	t.set_stylebox("grabber", "VScrollBar", sb_grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", sb_grab_h)
	t.set_stylebox("grabber_pressed", "VScrollBar", box(ACCENT, Color(0, 0, 0, 0), 4, 0, 0, 0))

	_cached_theme = t
	return t

static func style_button(btn: Button, variant: String, radius: int = 8, pad_x: int = 12, pad_y: int = 7) -> void:
	var n_bg: Color
	var h_bg: Color
	var p_bg: Color
	var n_bd: Color
	var h_bd: Color
	var fg := TEXT_PRIMARY
	var dis_bg := Color(0.09, 0.11, 0.15, 0.65)
	var dis_bd := Color(0.18, 0.22, 0.29, 0.55)
	var dis_fg := TEXT_DIM

	match variant:
		"primary":
			n_bg = Color(0.094, 0.443, 0.706, 0.98)
			h_bg = Color(0.133, 0.545, 0.835, 1.0)
			p_bg = Color(0.075, 0.357, 0.573, 1.0)
			n_bd = Color(0.28, 0.72, 0.98, 0.75)
			h_bd = Color(0.50, 0.84, 1.0, 0.95)
			fg = Color.WHITE
		"accent":
			n_bg = Color(0.10, 0.27, 0.39, 0.96)
			h_bg = Color(0.13, 0.34, 0.49, 0.98)
			p_bg = Color(0.08, 0.22, 0.32, 1.0)
			n_bd = Color(0.22, 0.74, 0.97, 0.85)
			h_bd = Color(0.45, 0.85, 1.0, 1.0)
			fg = Color(0.86, 0.96, 1.0)
		"success":
			n_bg = Color(0.094, 0.369, 0.212, 0.96)
			h_bg = Color(0.118, 0.467, 0.267, 1.0)
			p_bg = Color(0.075, 0.298, 0.173, 1.0)
			n_bd = Color(0.22, 0.82, 0.46, 0.75)
			h_bd = Color(0.38, 0.92, 0.58, 0.95)
			fg = Color(0.90, 1.0, 0.94)
		"warning":
			n_bg = Color(0.392, 0.267, 0.067, 0.95)
			h_bg = Color(0.490, 0.333, 0.086, 1.0)
			p_bg = Color(0.314, 0.212, 0.055, 1.0)
			n_bd = Color(0.96, 0.66, 0.14, 0.80)
			h_bd = Color(1.0, 0.78, 0.32, 0.98)
			fg = Color(1.0, 0.95, 0.82)
		"danger":
			n_bg = Color(0.392, 0.110, 0.125, 0.95)
			h_bg = Color(0.502, 0.141, 0.161, 1.0)
			p_bg = Color(0.314, 0.086, 0.102, 1.0)
			n_bd = Color(0.94, 0.34, 0.34, 0.80)
			h_bd = Color(1.0, 0.50, 0.50, 0.98)
			fg = Color(1.0, 0.91, 0.91)
		"pill_active":
			n_bg = Color(0.094, 0.420, 0.643, 0.96)
			h_bg = Color(0.118, 0.490, 0.745, 1.0)
			p_bg = Color(0.078, 0.353, 0.541, 1.0)
			n_bd = Color(0.35, 0.78, 1.0, 0.92)
			h_bd = Color(0.55, 0.88, 1.0, 1.0)
			fg = Color.WHITE
			dis_bg = n_bg
			dis_bd = n_bd
			dis_fg = Color.WHITE
		"pill_success":
			n_bg = Color(0.094, 0.333, 0.200, 0.96)
			h_bg = Color(0.118, 0.412, 0.247, 1.0)
			p_bg = Color(0.075, 0.275, 0.165, 1.0)
			n_bd = Color(0.24, 0.84, 0.46, 0.92)
			h_bd = Color(0.42, 0.92, 0.58, 1.0)
			fg = Color(0.90, 1.0, 0.94)
			dis_bg = n_bg
			dis_bd = n_bd
			dis_fg = fg
		"ghost":
			n_bg = Color(0.10, 0.13, 0.18, 0.55)
			h_bg = Color(0.15, 0.20, 0.27, 0.85)
			p_bg = Color(0.08, 0.10, 0.14, 0.92)
			n_bd = Color(0.22, 0.28, 0.36, 0.55)
			h_bd = BORDER_LIGHT
			fg = TEXT_MUTED
		_:
			n_bg = Color(0.118, 0.153, 0.208, 0.96)
			h_bg = Color(0.157, 0.204, 0.275, 0.98)
			p_bg = Color(0.086, 0.114, 0.157, 1.0)
			n_bd = BORDER
			h_bd = BORDER_LIGHT
			fg = TEXT_PRIMARY

	btn.add_theme_stylebox_override("normal", box(n_bg, n_bd, radius, 1, pad_x, pad_y))
	btn.add_theme_stylebox_override("hover", box(h_bg, h_bd, radius, 1, pad_x, pad_y))
	btn.add_theme_stylebox_override("pressed", box(p_bg, h_bd, radius, 1, pad_x, pad_y))
	btn.add_theme_stylebox_override("focus", box(n_bg, ACCENT, radius, 1, pad_x, pad_y))
	btn.add_theme_stylebox_override("disabled", box(dis_bg, dis_bd, radius, 1, pad_x, pad_y))
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", dis_fg)
	btn.modulate = Color.WHITE

static func style_progress_bar(bar: ProgressBar, fill_color: Color, radius: int = 5) -> void:
	bar.add_theme_stylebox_override(
		"background",
		box(Color(0.055, 0.075, 0.106, 0.92), Color(0.18, 0.23, 0.30, 0.65), radius, 1, 0, 0)
	)
	bar.add_theme_stylebox_override(
		"fill",
		box(fill_color, Color(0, 0, 0, 0), radius, 0, 0, 0)
	)
	bar.modulate = Color.WHITE

static func make_card(
	bg: Color = CARD_BG,
	border: Color = BORDER,
	radius: int = 10,
	pad_x: int = 12,
	pad_y: int = 10
) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, border, radius, 1, pad_x, pad_y))
	return p

static func make_badge(text: String, color: Color, font_size: int = 11) -> PanelContainer:
	var p := PanelContainer.new()
	var bg := Color(color.r, color.g, color.b, 0.18)
	var bd := Color(color.r, color.g, color.b, 0.65)
	p.add_theme_stylebox_override("panel", box(bg, bd, 5, 1, 7, 2))
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color.lerp(Color.WHITE, 0.28))
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(lbl)
	return p

static func make_section_title(text: String, font_size: int = 11) -> Label:
	var lbl := Label.new()
	lbl.text = text.to_upper()
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", TEXT_MUTED)
	return lbl
