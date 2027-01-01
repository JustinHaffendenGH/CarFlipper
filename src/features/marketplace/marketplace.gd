extends Control

const LISTING_CARD_SCENE = preload(ScenePaths.LISTING_CARD)
const Workshop3DScript = preload("res://src/features/workshop/workshop_3d.gd")
const MarketPhotoServiceScript = preload("res://src/features/marketplace/market_photo_service.gd")

const INSPECT_COST: float = 40.0
const INSPECT_ENERGY: float = 10.0
const ANY := "Any"

const SITE_INFO := {
	"autobarter": {
		"tab": "🔴 AutoBarter.co.uk",
		"domain": "https://www.autobarter.co.uk",
		"url": "https://www.autobarter.co.uk/cars/used-slightly-broken",
		"bg": Color("#F3F5F8"),
		"accent": Color("#D61F3C"),
		"accent_dark": Color("#B91C1C"),
	},
	"ebanger": {
		"tab": "🟡 eBanger Motors",
		"domain": "https://www.ebanger.co.uk",
		"url": "https://www.ebanger.co.uk/motors/spares-or-repairs?sort=ending_soon",
		"bg": Color("#F5F6F8"),
		"accent": Color("#0064D2"),
		"accent_dark": Color("#004EA6"),
	},
	"facebarge": {
		"tab": "🔵 FaceBarge Marketplace",
		"domain": "https://www.facebarge.com",
		"url": "https://www.facebarge.com/marketplace/vehicles/near-you",
		"bg": Color("#F0F2F5"),
		"accent": Color("#1877F2"),
		"accent_dark": Color("#1462C9"),
	},
	"inbox": {
		"tab": "✉️ TraderMail",
		"domain": "https://mail.tradermail.co.uk",
		"url": "https://mail.tradermail.co.uk/inbox/buyer-offers",
		"bg": Color("#EEF2F6"),
		"accent": Color("#1E3A5F"),
		"accent_dark": Color("#152944"),
	},
}

# Navigation state
var active_site: String = "autobarter"
var active_view: String = "browse" # "browse" | "detail"
var active_subfilter: String = "all" # site-specific sub-tab ("all", "saved", "ev", "salvage", "barn_find", "ending")
var selected_car: Dictionary = {}
var selected_msg_index: int = 0
var _history: Array = []
var _history_idx: int = -1
var _navigating_history: bool = false

# Filter state (persisted across re-renders)
var _filter_state := {
	"search": "",
	"make": ANY,
	"fuel": 0, # 0=Any, 1=ICE, 2=EV
	"location": ANY,
	"max_price": "",
	"sort": 0,
	"affordable": false,
	"saved_only": false,
}

# Runtime references
var listing_cards: Array = []
var photo_service: Node = null
var _modal_photos: Array = []
var _modal_photo_idx: int = 0
var _detail_photo_rect: TextureRect = null
var _detail_photo_prev_btn: Button = null
var _detail_photo_next_btn: Button = null
var _detail_photo_caption: Label = null
var _detail_photo_counter: Label = null
var _detail_thumb_strip: HBoxContainer = null
var _fb_chat_threads: Dictionary = {} # car_id -> Array of {sender, text}

# Live eBanger auction state
var _auction_states: Dictionary = {} # car_id -> Dictionary
var _auc_ui := {} # live widget refs for the currently open eBanger lot
var _auc_last_tick_sec: int = -1

# Browser chrome UI
var tab_buttons: Dictionary = {}
var back_btn: Button = null
var forward_btn: Button = null
var url_label: Label = null
var balance_label: Label = null
var trend_pill_label: Label = null

# Page containers
var page_bg: ColorRect = null
var site_header_panel: PanelContainer = null
var site_header_box: VBoxContainer = null
var page_scroll: ScrollContainer = null
var page_content: VBoxContainer = null

func _make_box(bg: Color, border: Color, radius: int = 8, pad_h: int = 12, pad_v: int = 8, border_w: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

func _style_web_button(btn: Button, bg: Color, hover_bg: Color, fg: Color = Color.WHITE, radius: int = 7, pad_h: int = 14, pad_v: int = 8) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color(0.58, 0.63, 0.69))
	btn.add_theme_stylebox_override("normal", _make_box(bg, bg, radius, pad_h, pad_v, 0))
	btn.add_theme_stylebox_override("hover", _make_box(hover_bg, hover_bg, radius, pad_h, pad_v, 0))
	btn.add_theme_stylebox_override("pressed", _make_box(bg.darkened(0.14), bg.darkened(0.14), radius, pad_h, pad_v, 0))
	btn.add_theme_stylebox_override("disabled", _make_box(Color("#CBD5E1"), Color("#CBD5E1"), radius, pad_h, pad_v, 0))

func _style_outline_button(btn: Button, border: Color, fg: Color, hover_bg: Color, radius: int = 7, pad_h: int = 12, pad_v: int = 6) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_stylebox_override("normal", _make_box(Color("#FFFFFF"), border, radius, pad_h, pad_v, 1))
	btn.add_theme_stylebox_override("hover", _make_box(hover_bg, border, radius, pad_h, pad_v, 1))
	btn.add_theme_stylebox_override("pressed", _make_box(hover_bg.darkened(0.06), border, radius, pad_h, pad_v, 1))

func _style_link_button(btn: Button, fg: Color, hover_fg: Color, font_size: int = 13) -> void:
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", hover_fg)
	btn.add_theme_color_override("font_pressed_color", hover_fg)
	var empty := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", empty)
	btn.add_theme_stylebox_override("pressed", empty)

func _style_light_input(le: LineEdit, radius: int = 6) -> void:
	le.add_theme_color_override("font_color", Color("#111827"))
	le.add_theme_color_override("font_placeholder_color", Color("#6B7280"))
	le.add_theme_color_override("caret_color", Color("#111827"))
	le.add_theme_stylebox_override("normal", _make_box(Color("#FFFFFF"), Color("#CBD5E1"), radius, 10, 6, 1))
	le.add_theme_stylebox_override("focus", _make_box(Color("#FFFFFF"), Color("#2563EB"), radius, 10, 6, 2))

func _style_light_option(opt: OptionButton) -> void:
	opt.focus_mode = Control.FOCUS_NONE
	opt.add_theme_color_override("font_color", Color("#111827"))
	opt.add_theme_color_override("font_hover_color", Color("#111827"))
	opt.add_theme_color_override("font_pressed_color", Color("#111827"))
	opt.add_theme_stylebox_override("normal", _make_box(Color("#FFFFFF"), Color("#CBD5E1"), 6, 10, 6, 1))
	opt.add_theme_stylebox_override("hover", _make_box(Color("#F1F5F9"), Color("#94A3B8"), 6, 10, 6, 1))
	opt.add_theme_stylebox_override("pressed", _make_box(Color("#E2E8F0"), Color("#64748B"), 6, 10, 6, 1))

func _make_pill(text: String, bg: Color, fg: Color, font_size: int = 11, radius: int = 5) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _make_box(bg, bg, radius, 8, 3, 0))
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", fg)
	p.add_child(l)
	return p

func _format_money(v: float) -> String:
	var s := str(int(round(v)))
	if s.length() > 3:
		var out := ""
		var count := 0
		for i in range(s.length() - 1, -1, -1):
			if count > 0 and count % 3 == 0:
				out = "," + out
			out = s[i] + out
			count += 1
		return "£" + out
	return "£" + s

func _format_miles(m: int) -> String:
	var s := str(m)
	if s.length() > 3:
		return s.substr(0, s.length() - 3) + "," + s.substr(s.length() - 3)
	return s

func _car_slug(car: Dictionary) -> String:
	var title := str(car.get("name", car.get("title", "vehicle"))).to_lower()
	var cleaned := ""
	for i in range(title.length()):
		var ch := title[i]
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			cleaned += ch
		elif ch == " " or ch == "-":
			if cleaned.length() > 0 and cleaned[cleaned.length() - 1] != "-":
				cleaned += "-"
	var cid := str(car.get("id", "0000"))
	return "%s-%s" % [cleaned.left(28).trim_suffix("-"), cid.right(6)]

func _count_saved_for_site(site_id: String) -> int:
	var n := 0
	for c in Global.market_cars:
		if str(c.get("site", "autobarter")) == site_id and bool(c.get("saved", false)):
			n += 1
	return n

func _ready() -> void:
	for child in get_children():
		if child is CanvasItem:
			(child as CanvasItem).visible = false

	_build_browser_ui()
	photo_service = MarketPhotoServiceScript.new()
	add_child(photo_service)
	photo_service.photo_set_ready.connect(_on_photo_set_ready)
	_ensure_market_populated()
	_update_balance_label()
	_navigate("autobarter", "browse", {}, "all")

func _ensure_market_populated() -> void:
	for car in Global.market_cars:
		Global.ensure_market_site_metadata(car)
	while Global.market_cars.size() < Global.MARKET_SIZE:
		Global.market_cars.append(Global.generate_car())
	Global.save_game()

func _build_browser_ui() -> void:
	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 0)
	add_child(root_vbox)

	# --- 1. BROWSER TAB STRIP ---
	var tab_bar_panel := PanelContainer.new()
	tab_bar_panel.add_theme_stylebox_override("panel", UITheme.box(Color(0.055, 0.071, 0.102, 1.0), UITheme.BORDER, 0, 1, 12, 7))
	root_vbox.add_child(tab_bar_panel)

	var tab_hbox := HBoxContainer.new()
	tab_hbox.add_theme_constant_override("separation", 6)
	tab_bar_panel.add_child(tab_hbox)

	var dots := Label.new()
	dots.text = "● ● ●  "
	dots.add_theme_font_size_override("font_size", 12)
	dots.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	tab_hbox.add_child(dots)

	for site_id in ["autobarter", "ebanger", "facebarge", "inbox"]:
		var tb := Button.new()
		tb.text = str(SITE_INFO[site_id]["tab"])
		tb.custom_minimum_size = Vector2(158, 34)
		tb.focus_mode = Control.FOCUS_NONE
		tb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tb.pressed.connect(func(): _navigate(site_id, "browse", {}, "all"))
		tab_hbox.add_child(tb)
		tab_buttons[site_id] = tb

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_hbox.add_child(spacer)

	balance_label = Label.new()
	balance_label.add_theme_font_size_override("font_size", 13)
	balance_label.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	tab_hbox.add_child(balance_label)

	var exit_btn := Button.new()
	exit_btn.text = "← Back to Garage"
	exit_btn.custom_minimum_size = Vector2(142, 32)
	UITheme.style_button(exit_btn, "secondary", 7, 12, 6)
	exit_btn.pressed.connect(_on_menu_button_pressed)
	tab_hbox.add_child(exit_btn)

	# --- 2. BROWSER ADDRESS BAR ---
	var addr_panel := PanelContainer.new()
	addr_panel.add_theme_stylebox_override("panel", UITheme.box(Color(0.086, 0.110, 0.153, 1.0), UITheme.BORDER, 0, 1, 12, 6))
	root_vbox.add_child(addr_panel)

	var addr_hbox := HBoxContainer.new()
	addr_hbox.add_theme_constant_override("separation", 6)
	addr_panel.add_child(addr_hbox)

	back_btn = Button.new()
	back_btn.text = "◀"
	back_btn.custom_minimum_size = Vector2(30, 28)
	back_btn.tooltip_text = "Back"
	UITheme.style_button(back_btn, "ghost", 6, 6, 4)
	back_btn.pressed.connect(_go_back)
	addr_hbox.add_child(back_btn)

	forward_btn = Button.new()
	forward_btn.text = "▶"
	forward_btn.custom_minimum_size = Vector2(30, 28)
	forward_btn.tooltip_text = "Forward"
	UITheme.style_button(forward_btn, "ghost", 6, 6, 4)
	forward_btn.pressed.connect(_go_forward)
	addr_hbox.add_child(forward_btn)

	var refresh_btn := Button.new()
	refresh_btn.text = "⟳"
	refresh_btn.custom_minimum_size = Vector2(30, 28)
	refresh_btn.tooltip_text = "Reload page"
	UITheme.style_button(refresh_btn, "ghost", 6, 6, 4)
	refresh_btn.pressed.connect(func():
		_ensure_market_populated()
		_render_current_route()
		Global.show_save_popup("Page reloaded!")
	)
	addr_hbox.add_child(refresh_btn)

	var url_box := PanelContainer.new()
	url_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	url_box.add_theme_stylebox_override("panel", UITheme.box(UITheme.INPUT_BG, UITheme.BORDER, 14, 1, 14, 5))
	addr_hbox.add_child(url_box)

	url_label = Label.new()
	url_label.add_theme_font_size_override("font_size", 13)
	url_label.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	url_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	url_box.add_child(url_label)

	var trend_box := PanelContainer.new()
	trend_box.add_theme_stylebox_override("panel", UITheme.box(Color(0.24, 0.18, 0.06, 0.72), Color(0.96, 0.66, 0.14, 0.55), 12, 1, 12, 4))
	addr_hbox.add_child(trend_box)

	trend_pill_label = Label.new()
	trend_pill_label.add_theme_font_size_override("font_size", 12)
	trend_pill_label.add_theme_color_override("font_color", UITheme.GOLD.lerp(Color.WHITE, 0.18))
	trend_box.add_child(trend_pill_label)

	# --- 3. WEBPAGE VIEWPORT ---
	var web_container := Control.new()
	web_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(web_container)

	page_bg = ColorRect.new()
	page_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	page_bg.color = Color("#F3F5F8")
	web_container.add_child(page_bg)

	var page_vbox := VBoxContainer.new()
	page_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	page_vbox.add_theme_constant_override("separation", 0)
	web_container.add_child(page_vbox)

	site_header_panel = PanelContainer.new()
	page_vbox.add_child(site_header_panel)
	site_header_box = VBoxContainer.new()
	site_header_box.add_theme_constant_override("separation", 6)
	site_header_panel.add_child(site_header_box)

	page_scroll = ScrollContainer.new()
	page_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page_vbox.add_child(page_scroll)

	var scroll_margin := MarginContainer.new()
	scroll_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_margin.add_theme_constant_override("margin_left", 0)
	scroll_margin.add_theme_constant_override("margin_right", 0)
	scroll_margin.add_theme_constant_override("margin_top", 0)
	scroll_margin.add_theme_constant_override("margin_bottom", 0)
	page_scroll.add_child(scroll_margin)

	page_content = VBoxContainer.new()
	page_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_content.add_theme_constant_override("separation", 0)
	scroll_margin.add_child(page_content)

# ------------------------------------------------------------------------------
# Browser History & Routing
# ------------------------------------------------------------------------------
func _current_url() -> String:
	var info: Dictionary = SITE_INFO[active_site]
	if active_site == "inbox":
		return str(info["url"])
	if active_view == "detail" and not selected_car.is_empty():
		var slug := _car_slug(selected_car)
		if active_site == "ebanger":
			return "%s/itm/%s" % [info["domain"], slug]
		elif active_site == "facebarge":
			return "%s/marketplace/item/%s" % [info["domain"], str(selected_car.get("id", "0"))]
		else:
			return "%s/car-details/%s" % [info["domain"], slug]
	if active_subfilter != "all":
		return "%s/%s?filter=%s" % [info["domain"], "marketplace" if active_site == "facebarge" else "cars", active_subfilter]
	return str(info["url"])

func _navigate(site_id: String, view: String, car: Dictionary = {}, subfilter: String = "all") -> void:
	active_site = site_id
	active_view = view
	active_subfilter = subfilter
	selected_car = car
	_filter_state["saved_only"] = (subfilter == "saved")

	if not _navigating_history:
		if _history_idx < _history.size() - 1:
			_history = _history.slice(0, _history_idx + 1)
		_history.append({
			"site": site_id,
			"view": view,
			"car_id": str(car.get("id", "")),
			"subfilter": subfilter,
		})
		_history_idx = _history.size() - 1

	_update_history_buttons()
	_render_current_route()

func _go_back() -> void:
	if _history_idx <= 0:
		return
	_history_idx -= 1
	_apply_history_entry(_history[_history_idx])

func _go_forward() -> void:
	if _history_idx >= _history.size() - 1:
		return
	_history_idx += 1
	_apply_history_entry(_history[_history_idx])

func _apply_history_entry(entry: Dictionary) -> void:
	_navigating_history = true
	var car_dict: Dictionary = {}
	var cid := str(entry.get("car_id", ""))
	if cid != "":
		for c in Global.market_cars:
			if str(c.get("id", "")) == cid:
				car_dict = c
				break
	var view := str(entry.get("view", "browse"))
	if view == "detail" and car_dict.is_empty():
		view = "browse"
	_navigate(str(entry.get("site", "autobarter")), view, car_dict, str(entry.get("subfilter", "all")))
	_navigating_history = false

func _update_history_buttons() -> void:
	if is_instance_valid(back_btn):
		back_btn.disabled = (_history_idx <= 0)
	if is_instance_valid(forward_btn):
		forward_btn.disabled = (_history_idx >= _history.size() - 1)

func _render_current_route() -> void:
	url_label.text = "🔒  " + _current_url()
	page_bg.color = SITE_INFO[active_site]["bg"]
	_build_site_header(active_site)
	_update_tab_styles()
	_update_balance_label()

	for c in page_content.get_children():
		page_content.remove_child(c)
		c.queue_free()
	listing_cards.clear()
	_detail_photo_rect = null

	if active_site == "inbox":
		_build_tradermail_view()
	elif active_view == "detail" and not selected_car.is_empty():
		_build_detail_page(selected_car)
	elif active_site == "autobarter":
		_build_autobarter_browse()
	elif active_site == "ebanger":
		_build_ebanger_browse()
	else:
		_build_facebarge_browse()

	_append_site_footer(active_site)
	page_scroll.scroll_vertical = 0

func _on_photo_set_ready(cache_key: String, textures: Array) -> void:
	if textures.is_empty():
		return
	var hero_tex: Texture2D = textures[0]
	for card in listing_cards:
		if not is_instance_valid(card):
			continue
		var c: Dictionary = card.get_meta("car")
		if MarketPhotoServiceScript.supports_3d_photos(c) and MarketPhotoServiceScript.get_cache_key(c) == cache_key:
			card.set_photo_texture(hero_tex)
	if active_view == "detail" and not selected_car.is_empty() and is_instance_valid(_detail_photo_rect):
		if MarketPhotoServiceScript.supports_3d_photos(selected_car) and MarketPhotoServiceScript.get_cache_key(selected_car) == cache_key:
			_modal_photos = textures.duplicate()
			_modal_photo_idx = clampi(_modal_photo_idx, 0, _modal_photos.size() - 1)
			_refresh_detail_gallery()

func _on_card_save_toggled(car: Dictionary, is_saved: bool) -> void:
	car["saved"] = is_saved
	Global.save_game()
	Global.play_sound("chime", 0.03, 1.15 if is_saved else 0.92)
	Global.show_save_popup("Saved to Watchlist!" if is_saved else "Removed from Saved.")
	_build_site_header(active_site)
	if active_subfilter == "saved":
		_render_current_route()

# ------------------------------------------------------------------------------
# Branded Site Headers
# ------------------------------------------------------------------------------
func _build_site_header(site_id: String) -> void:
	for c in site_header_box.get_children():
		site_header_box.remove_child(c)
		c.queue_free()

	if site_id == "autobarter":
		site_header_panel.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#E2E8F0"), 0, 24, 10, 1))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		site_header_box.add_child(row)

		var logo_btn := Button.new()
		logo_btn.flat = true
		logo_btn.focus_mode = Control.FOCUS_NONE
		logo_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var logo_h := HBoxContainer.new()
		logo_h.add_theme_constant_override("separation", 6)
		logo_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var badge := PanelContainer.new()
		badge.add_theme_stylebox_override("panel", _make_box(Color("#D61F3C"), Color("#D61F3C"), 6, 9, 3, 0))
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bl := Label.new()
		bl.text = "AUTO"
		bl.add_theme_font_size_override("font_size", 19)
		bl.add_theme_color_override("font_color", Color.WHITE)
		badge.add_child(bl)
		logo_h.add_child(badge)
		var brand := Label.new()
		brand.text = "BARTER"
		brand.add_theme_font_size_override("font_size", 21)
		brand.add_theme_color_override("font_color", Color("#0F172A"))
		logo_h.add_child(brand)
		logo_btn.custom_minimum_size = Vector2(158, 34)
		logo_btn.add_child(logo_h)
		logo_btn.pressed.connect(func(): _navigate("autobarter", "browse", {}, "all"))
		row.add_child(logo_btn)

		for nav in [
			["Used Cars", "all"],
			["Electric", "ev"],
			["Saved (%d)" % _count_saved_for_site("autobarter"), "saved"],
		]:
			var nb := Button.new()
			nb.text = nav[0]
			var is_cur: bool = (active_view == "browse" and active_subfilter == nav[1])
			_style_link_button(nb, Color("#D61F3C") if is_cur else Color("#334155"), Color("#D61F3C"), 13)
			var sf: String = nav[1]
			nb.pressed.connect(func(): _navigate("autobarter", "browse", {}, sf))
			row.add_child(nb)

		var fin_btn := Button.new()
		fin_btn.text = "49.9% APR Finance"
		_style_link_button(fin_btn, Color("#64748B"), Color("#D61F3C"), 13)
		fin_btn.pressed.connect(func(): Global.show_save_popup("Computer says NO. Try paying cash!"))
		row.add_child(fin_btn)

		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sp)

		var tag := Label.new()
		tag.text = "Britain's #1 Place to Overpay for Someone Else's Project"
		tag.add_theme_font_size_override("font_size", 12)
		tag.add_theme_color_override("font_color", Color("#64748B"))
		row.add_child(tag)

	elif site_id == "ebanger":
		site_header_panel.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#E5E7EB"), 0, 24, 10, 1))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		site_header_box.add_child(row)

		var logo_btn := Button.new()
		logo_btn.flat = true
		logo_btn.focus_mode = Control.FOCUS_NONE
		logo_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		logo_btn.custom_minimum_size = Vector2(126, 36)
		var logo_h := HBoxContainer.new()
		logo_h.add_theme_constant_override("separation", 0)
		logo_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for pair in [["e", "#E53238"], ["B", "#0064D2"], ["a", "#F5AF02"], ["n", "#86B817"], ["ger", "#E53238"]]:
			var ch := Label.new()
			ch.text = pair[0]
			ch.add_theme_font_size_override("font_size", 26)
			ch.add_theme_color_override("font_color", Color(pair[1]))
			logo_h.add_child(ch)
		logo_btn.add_child(logo_h)
		logo_btn.pressed.connect(func(): _navigate("ebanger", "browse", {}, "all"))
		row.add_child(logo_btn)

		# Integrated header search bar
		var search_le := LineEdit.new()
		search_le.placeholder_text = "Search spares, repairs, barn finds, or optimistic projects..."
		search_le.text = str(_filter_state["search"])
		search_le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_light_input(search_le, 20)
		search_le.text_submitted.connect(func(t):
			_filter_state["search"] = t
			_navigate("ebanger", "browse", {}, active_subfilter)
		)
		row.add_child(search_le)

		var search_btn := Button.new()
		search_btn.text = "Search"
		search_btn.custom_minimum_size = Vector2(96, 36)
		_style_web_button(search_btn, Color("#3665F3"), Color("#2750CC"), Color.WHITE, 20)
		search_btn.pressed.connect(func():
			_filter_state["search"] = search_le.text
			_navigate("ebanger", "browse", {}, active_subfilter)
		)
		row.add_child(search_btn)

		var watch_btn := Button.new()
		watch_btn.text = "★ Watchlist (%d)" % _count_saved_for_site("ebanger")
		_style_outline_button(watch_btn, Color("#CBD5E1"), Color("#1E293B"), Color("#FEF3C7"), 18)
		watch_btn.pressed.connect(func(): _navigate("ebanger", "browse", {}, "saved"))
		row.add_child(watch_btn)

		# Sub-navigation category strip
		var cats := HBoxContainer.new()
		cats.add_theme_constant_override("separation", 18)
		site_header_box.add_child(cats)
		for cat in [
			["All Motors", "all"],
			["🔨 Salvage Auctions", "salvage"],
			["⚡ Electric", "ev"],
			["⏰ Ending Soon", "ending"],
			["★ Watchlist", "saved"],
		]:
			var cb := Button.new()
			cb.text = cat[0]
			var is_cur: bool = (active_view == "browse" and active_subfilter == cat[1])
			_style_link_button(cb, Color("#0064D2") if is_cur else Color("#4B5563"), Color("#0064D2"), 12)
			var sf: String = cat[1]
			cb.pressed.connect(func(): _navigate("ebanger", "browse", {}, sf))
			cats.add_child(cb)

		var sp2 := Control.new()
		sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cats.add_child(sp2)

		var warn := Label.new()
		warn.text = "⚠️ Sold As Seen • Bring Jump Leads"
		warn.add_theme_font_size_override("font_size", 11)
		warn.add_theme_color_override("font_color", Color("#B45309"))
		cats.add_child(warn)

	elif site_id == "facebarge":
		site_header_panel.add_theme_stylebox_override("panel", _make_box(Color("#1877F2"), Color("#1565C0"), 0, 22, 9, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		site_header_box.add_child(row)

		var logo_btn := Button.new()
		logo_btn.text = "facebarge"
		_style_link_button(logo_btn, Color.WHITE, Color("#DBEAFE"), 25)
		logo_btn.pressed.connect(func(): _navigate("facebarge", "browse", {}, "all"))
		row.add_child(logo_btn)

		var search_le := LineEdit.new()
		search_le.placeholder_text = "Search Marketplace vehicles..."
		search_le.text = str(_filter_state["search"])
		search_le.custom_minimum_size = Vector2(320, 34)
		_style_light_input(search_le, 18)
		search_le.text_submitted.connect(func(t):
			_filter_state["search"] = t
			_navigate("facebarge", "browse", {}, active_subfilter)
		)
		row.add_child(search_le)

		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sp)

		var saved_pill := Button.new()
		saved_pill.text = "♥ Saved (%d)" % _count_saved_for_site("facebarge")
		_style_web_button(saved_pill, Color(1, 1, 1, 0.18), Color(1, 1, 1, 0.28), Color.WHITE, 16, 12, 6)
		saved_pill.pressed.connect(func(): _navigate("facebarge", "browse", {}, "saved"))
		row.add_child(saved_pill)

		var inbox_pill := Button.new()
		inbox_pill.text = "💬 Offers Inbox"
		_style_web_button(inbox_pill, Color(1, 1, 1, 0.18), Color(1, 1, 1, 0.28), Color.WHITE, 16, 12, 6)
		inbox_pill.pressed.connect(func(): _navigate("inbox", "browse", {}, "all"))
		row.add_child(inbox_pill)

	else: # inbox
		site_header_panel.add_theme_stylebox_override("panel", _make_box(Color("#1E3A5F"), Color("#152944"), 0, 24, 12, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		site_header_box.add_child(row)

		var brand := Label.new()
		brand.text = "✉️ TraderMail"
		brand.add_theme_font_size_override("font_size", 21)
		brand.add_theme_color_override("font_color", Color.WHITE)
		row.add_child(brand)

		var sub := Label.new()
		sub.text = "Buyer Offers & Negotiations • Inbox (%d)" % Global.messages.size()
		sub.add_theme_font_size_override("font_size", 13)
		sub.add_theme_color_override("font_color", Color("#BFDBFE"))
		row.add_child(sub)

		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sp)

		var note := Label.new()
		note.text = "Spam filter: 94% effective against 'swap for a PS5?'"
		note.add_theme_font_size_override("font_size", 11)
		note.add_theme_color_override("font_color", Color("#93C5FD"))
		row.add_child(note)

func _update_tab_styles() -> void:
	var unread_msgs := 0
	for m in Global.messages:
		if not m.get("read", true):
			unread_msgs += 1
	for site_id in tab_buttons.keys():
		var btn: Button = tab_buttons[site_id]
		var base_txt := str(SITE_INFO[site_id]["tab"])
		if site_id == "inbox" and unread_msgs > 0:
			btn.text = "%s (%d)" % [base_txt, unread_msgs]
		elif site_id != "inbox":
			var count := 0
			for c in Global.market_cars:
				if str(c.get("site", "autobarter")) == site_id:
					count += 1
			btn.text = "%s (%d)" % [base_txt, count]
		else:
			btn.text = base_txt

		var is_active: bool = (site_id == active_site)
		var bg: Color = Color(0.145, 0.192, 0.263, 1.0) if is_active else Color(0.086, 0.114, 0.157, 1.0)
		var border: Color = SITE_INFO[site_id]["accent"] if is_active else UITheme.BORDER
		var fg: Color = Color.WHITE if is_active else UITheme.TEXT_MUTED
		btn.add_theme_color_override("font_color", fg)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_stylebox_override("normal", UITheme.box(bg, border, 8, 2 if is_active else 1, 12, 6))
		btn.add_theme_stylebox_override("hover", UITheme.box(UITheme.CARD_HOVER, border, 8, 2 if is_active else 1, 12, 6))

func _update_balance_label() -> void:
	var notif_str := ""
	if Global.unread_deliveries > 0:
		notif_str = " • 📦 " + str(Global.unread_deliveries)
	balance_label.text = "%s  •  Bays %d/%d  •  ⭐ %.1f%s  " % [
		_format_money(Global.player_money),
		Global.get_occupied_bay_count(),
		Global.garage_capacity,
		Global.trader_reputation,
		notif_str
	]
	var trend := Global.get_active_trend()
	trend_pill_label.text = "📈 %s (%s)" % [str(trend.get("name", "")), str(trend.get("desc", ""))]

func _on_menu_button_pressed() -> void:
	Global.save_game()
	if Global.return_to_workshop_from_market and not Global.current_car.is_empty():
		Global.return_to_workshop_from_market = false
		get_tree().change_scene_to_file(ScenePaths.WORKSHOP)
		return
	Global.return_to_workshop_from_market = false
	get_tree().change_scene_to_file(ScenePaths.GARAGE_HUB)

# ------------------------------------------------------------------------------
# Filtering & Data Helpers
# ------------------------------------------------------------------------------
func _car_make(car: Dictionary) -> String:
	var m := str(car.get("make", "")).strip_edges()
	if m != "":
		return m
	var model := str(car.get("model", "")).strip_edges()
	if model != "":
		return model
	for t in Global.CAR_TEMPLATES:
		var t_make := str(t.get("make", "")).strip_edges()
		if t_make != "" and str(car.get("name", "")).contains(t_make):
			return t_make
	return "Other"

func _car_year(car: Dictionary) -> int:
	if car.has("year"):
		return int(car["year"])
	return int(str(car.get("name", "0")).get_slice(" ", 0))

func _get_site_cars(site_id: String) -> Array:
	var arr := []
	for car in Global.market_cars:
		if str(car.get("site", "autobarter")) == site_id:
			Global.ensure_market_site_metadata(car)
			arr.append(car)
	return arr

func _get_filtered_cars(site_id: String) -> Array:
	var make_sel := str(_filter_state["make"])
	var fuel_idx := int(_filter_state["fuel"])
	var loc_sel := str(_filter_state["location"])
	var query := str(_filter_state["search"]).strip_edges().to_lower()
	var max_price := INF
	var max_raw := str(_filter_state["max_price"]).strip_edges()
	if max_raw.is_valid_float():
		max_price = max_raw.to_float()
	var affordable_only := bool(_filter_state["affordable"])
	var saved_only := bool(_filter_state["saved_only"]) or active_subfilter == "saved"

	var results := []
	for car in _get_site_cars(site_id):
		var price := float(car.get("current_asking", car["price"]))
		if active_subfilter == "ev" and str(car.get("fuel", "ice")) != "ev":
			continue
		if active_subfilter == "salvage" and str(car.get("source_type", "")) != "salvage_auction":
			continue
		if active_subfilter == "barn_find" and str(car.get("source_type", "")) != "barn_find":
			continue
		if saved_only and not bool(car.get("saved", false)):
			continue
		if make_sel != ANY and _car_make(car) != make_sel:
			continue
		if fuel_idx == 1 and str(car.get("fuel", "ice")) != "ice":
			continue
		if fuel_idx == 2 and str(car.get("fuel", "ice")) != "ev":
			continue
		if loc_sel != ANY and str(car.get("location", "")) != loc_sel:
			continue
		if price > max_price:
			continue
		if affordable_only and price > Global.player_money:
			continue
		if query != "" and not (
			str(car.get("title", "")).to_lower().contains(query) or
			str(car.get("name", "")).to_lower().contains(query) or
			str(car.get("seller_notes", "")).to_lower().contains(query)
		):
			continue
		results.append(car)

	match int(_filter_state["sort"]):
		1: results.sort_custom(func(a, b): return float(a.get("current_asking", a["price"])) < float(b.get("current_asking", b["price"])))
		2: results.sort_custom(func(a, b): return float(a.get("current_asking", a["price"])) > float(b.get("current_asking", b["price"])))
		3: results.sort_custom(func(a, b): return _car_year(a) > _car_year(b))
		4: results.sort_custom(func(a, b): return _car_year(a) < _car_year(b))
		5: results.sort_custom(func(a, b): return int(a.get("mileage", 0)) < int(b.get("mileage", 0)))
	if active_subfilter == "ending":
		results.sort_custom(func(a, b): return str(a.get("time_left", "9")) < str(b.get("time_left", "9")))
	return results

func _reset_filters() -> void:
	_filter_state = {
		"search": "",
		"make": ANY,
		"fuel": 0,
		"location": ANY,
		"max_price": "",
		"sort": 0,
		"affordable": false,
		"saved_only": (active_subfilter == "saved"),
	}
	_render_current_route()

func _spawn_card(parent: Control, car: Dictionary) -> void:
	if MarketPhotoServiceScript.supports_3d_photos(car):
		var cached: Array = photo_service.get_cached_photos(car)
		if not cached.is_empty():
			car["_hero_photo_tex"] = cached[0]
		else:
			photo_service.request_photos(car)
	var card := LISTING_CARD_SCENE.instantiate()
	parent.add_child(card)
	card.setup(car)
	card.set_meta("car", car)
	card.listing_selected.connect(func(c): _navigate(active_site, "detail", c, active_subfilter))
	card.save_toggled.connect(_on_card_save_toggled)
	listing_cards.append(card)

func _build_empty_results(parent: Control, message: String) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#E2E8F0"), 10, 28, 32, 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var lbl := Label.new()
	lbl.text = message
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color("#475569"))
	v.add_child(lbl)
	var reset_btn := Button.new()
	reset_btn.text = "Clear all filters"
	reset_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_web_button(reset_btn, SITE_INFO[active_site]["accent"], SITE_INFO[active_site]["accent_dark"], Color.WHITE, 7)
	reset_btn.pressed.connect(func():
		active_subfilter = "all"
		_reset_filters()
	)
	v.add_child(reset_btn)
	card.add_child(v)
	parent.add_child(card)

func _make_sidebar_label(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color("#475569"))
	return l

func _populate_make_option(opt: OptionButton, site_id: String) -> void:
	opt.clear()
	opt.add_item(ANY)
	var makes := {}
	for c in _get_site_cars(site_id):
		makes[_car_make(c)] = true
	var keys := makes.keys()
	keys.sort()
	for m in keys:
		opt.add_item(str(m))
	for i in range(opt.item_count):
		if opt.get_item_text(i) == str(_filter_state["make"]):
			opt.select(i)
			break

# ------------------------------------------------------------------------------
# 1. AutoBarter.co.uk Browse Page (Left Filter Sidebar + Results List)
# ------------------------------------------------------------------------------
func _build_autobarter_browse() -> void:
	var margin := MarginContainer.new()
	for s in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + s, 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 24)
	page_content.add_child(margin)

	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation", 20)
	margin.add_child(layout)

	# Left filter sidebar
	var sidebar := PanelContainer.new()
	sidebar.custom_minimum_size = Vector2(246, 0)
	sidebar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	sidebar.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#DCE3EC"), 10, 16, 16, 1))
	layout.add_child(sidebar)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	sidebar.add_child(sv)

	var st := Label.new()
	st.text = "Filter Results"
	st.add_theme_font_size_override("font_size", 16)
	st.add_theme_color_override("font_color", Color("#0F172A"))
	sv.add_child(st)

	sv.add_child(_make_sidebar_label("Keyword"))
	var search_le := LineEdit.new()
	search_le.placeholder_text = "e.g. Fiesta, BMW, MOT..."
	search_le.text = str(_filter_state["search"])
	_style_light_input(search_le)
	search_le.text_submitted.connect(func(t): _filter_state["search"] = t; _render_current_route())
	sv.add_child(search_le)

	sv.add_child(_make_sidebar_label("Make"))
	var make_opt := OptionButton.new()
	_populate_make_option(make_opt, "autobarter")
	_style_light_option(make_opt)
	make_opt.item_selected.connect(func(i): _filter_state["make"] = make_opt.get_item_text(i); _render_current_route())
	sv.add_child(make_opt)

	sv.add_child(_make_sidebar_label("Fuel type"))
	var fuel_opt := OptionButton.new()
	for f in [ANY, "Petrol / Diesel", "Electric"]:
		fuel_opt.add_item(f)
	fuel_opt.select(int(_filter_state["fuel"]))
	_style_light_option(fuel_opt)
	fuel_opt.item_selected.connect(func(i): _filter_state["fuel"] = i; _render_current_route())
	sv.add_child(fuel_opt)

	sv.add_child(_make_sidebar_label("Town"))
	var loc_opt := OptionButton.new()
	loc_opt.add_item(ANY)
	for l in Global.LOCATIONS:
		loc_opt.add_item(l)
	for i in range(loc_opt.item_count):
		if loc_opt.get_item_text(i) == str(_filter_state["location"]):
			loc_opt.select(i)
			break
	_style_light_option(loc_opt)
	loc_opt.item_selected.connect(func(i): _filter_state["location"] = loc_opt.get_item_text(i); _render_current_route())
	sv.add_child(loc_opt)

	sv.add_child(_make_sidebar_label("Max price (£)"))
	var price_le := LineEdit.new()
	price_le.placeholder_text = "No limit"
	price_le.text = str(_filter_state["max_price"])
	_style_light_input(price_le)
	price_le.text_submitted.connect(func(t): _filter_state["max_price"] = t; _render_current_route())
	sv.add_child(price_le)

	var aff_chk := CheckBox.new()
	aff_chk.text = "Affordable only"
	aff_chk.focus_mode = Control.FOCUS_NONE
	aff_chk.button_pressed = bool(_filter_state["affordable"])
	aff_chk.add_theme_color_override("font_color", Color("#1F2937"))
	aff_chk.toggled.connect(func(b): _filter_state["affordable"] = b; _render_current_route())
	sv.add_child(aff_chk)

	var apply_btn := Button.new()
	apply_btn.text = "Search cars"
	_style_web_button(apply_btn, Color("#D61F3C"), Color("#B91C1C"), Color.WHITE, 7)
	apply_btn.pressed.connect(func():
		_filter_state["search"] = search_le.text
		_filter_state["max_price"] = price_le.text
		_render_current_route()
	)
	sv.add_child(apply_btn)

	var reset_btn := Button.new()
	reset_btn.text = "Reset filters"
	_style_link_button(reset_btn, Color("#64748B"), Color("#D61F3C"), 12)
	reset_btn.pressed.connect(_reset_filters)
	sv.add_child(reset_btn)

	# Right results column
	var main_col := VBoxContainer.new()
	main_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_col.add_theme_constant_override("separation", 12)
	layout.add_child(main_col)

	var cars := _get_filtered_cars("autobarter")
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	var heading := Label.new()
	heading.text = "%d %s" % [cars.size(), "saved cars" if active_subfilter == "saved" else "used cars found"]
	heading.add_theme_font_size_override("font_size", 20)
	heading.add_theme_color_override("font_color", Color("#0F172A"))
	hdr.add_child(heading)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(sp)

	var sort_opt := OptionButton.new()
	for s in ["Featured", "Price: Low to High", "Price: High to Low", "Year: Newest", "Year: Oldest", "Mileage: Lowest"]:
		sort_opt.add_item(s)
	sort_opt.select(int(_filter_state["sort"]))
	_style_light_option(sort_opt)
	sort_opt.item_selected.connect(func(i): _filter_state["sort"] = i; _render_current_route())
	hdr.add_child(sort_opt)
	main_col.add_child(hdr)

	if cars.is_empty():
		_build_empty_results(main_col, "No AutoBarter listings match your filters right now.")
	else:
		for c in cars:
			_spawn_card(main_col, c)

# ------------------------------------------------------------------------------
# 2. eBanger Motors Browse Page (Auction List + Compact Toolbar)
# ------------------------------------------------------------------------------
func _build_ebanger_browse() -> void:
	var margin := MarginContainer.new()
	for s in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + s, 28)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 24)
	page_content.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)

	var cars := _get_filtered_cars("ebanger")

	var toolbar := PanelContainer.new()
	toolbar.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#E2E5E9"), 8, 14, 10, 1))
	col.add_child(toolbar)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 10)
	toolbar.add_child(th)

	var count_lbl := Label.new()
	count_lbl.text = "%d results for %s" % [cars.size(), "Watchlist" if active_subfilter == "saved" else "Cars, Spares & Repairs"]
	count_lbl.add_theme_font_size_override("font_size", 15)
	count_lbl.add_theme_color_override("font_color", Color("#111827"))
	th.add_child(count_lbl)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(sp)

	var loc_opt := OptionButton.new()
	loc_opt.add_item("Any Town")
	for l in Global.LOCATIONS:
		loc_opt.add_item(l)
	for i in range(loc_opt.item_count):
		if loc_opt.get_item_text(i) == str(_filter_state["location"]):
			loc_opt.select(i)
			break
	_style_light_option(loc_opt)
	loc_opt.item_selected.connect(func(i):
		_filter_state["location"] = ANY if i == 0 else loc_opt.get_item_text(i)
		_render_current_route()
	)
	th.add_child(loc_opt)

	var sort_opt := OptionButton.new()
	for s in ["Best Match", "Price + P&P: lowest", "Price + P&P: highest", "Year: newest", "Year: oldest", "Mileage: lowest"]:
		sort_opt.add_item(s)
	sort_opt.select(int(_filter_state["sort"]))
	_style_light_option(sort_opt)
	sort_opt.item_selected.connect(func(i): _filter_state["sort"] = i; _render_current_route())
	th.add_child(sort_opt)

	var aff := CheckBox.new()
	aff.text = "Affordable"
	aff.focus_mode = Control.FOCUS_NONE
	aff.button_pressed = bool(_filter_state["affordable"])
	aff.add_theme_color_override("font_color", Color("#1F2937"))
	aff.toggled.connect(func(b): _filter_state["affordable"] = b; _render_current_route())
	th.add_child(aff)

	if cars.is_empty():
		_build_empty_results(col, "No eBanger lots match your current search or watchlist.")
	else:
		for c in cars:
			_spawn_card(col, c)

# ------------------------------------------------------------------------------
# 3. FaceBarge Marketplace Browse Page (Left Nav Rail + Photo Grid)
# ------------------------------------------------------------------------------
func _build_facebarge_browse() -> void:
	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation", 0)
	page_content.add_child(layout)

	# Left sidebar rail
	var rail := PanelContainer.new()
	rail.custom_minimum_size = Vector2(236, 0)
	rail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#DADDE1"), 0, 14, 16, 1))
	layout.add_child(rail)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	rail.add_child(rv)

	var rtitle := Label.new()
	rtitle.text = "Marketplace"
	rtitle.add_theme_font_size_override("font_size", 21)
	rtitle.add_theme_color_override("font_color", Color("#050505"))
	rv.add_child(rtitle)

	for item in [
		["🚗  Vehicles", "all"],
		["🏚️  Barn finds", "barn_find"],
		["⚡  Electric", "ev"],
		["♥  Saved (%d)" % _count_saved_for_site("facebarge"), "saved"],
	]:
		var btn := Button.new()
		btn.text = item[0]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var is_cur: bool = (active_subfilter == item[1])
		_style_web_button(
			btn,
			Color("#E7F3FF") if is_cur else Color("#FFFFFF"),
			Color("#F0F2F5"),
			Color("#1877F2") if is_cur else Color("#1C1E21"),
			8, 12, 8
		)
		var sf: String = item[1]
		btn.pressed.connect(func(): _navigate("facebarge", "browse", {}, sf))
		rv.add_child(btn)

	var div := HSeparator.new()
	rv.add_child(div)

	var ft := Label.new()
	ft.text = "Filters"
	ft.add_theme_font_size_override("font_size", 15)
	ft.add_theme_color_override("font_color", Color("#050505"))
	rv.add_child(ft)

	rv.add_child(_make_sidebar_label("Town"))
	var loc_opt := OptionButton.new()
	loc_opt.add_item(ANY)
	for l in Global.LOCATIONS:
		loc_opt.add_item(l)
	for i in range(loc_opt.item_count):
		if loc_opt.get_item_text(i) == str(_filter_state["location"]):
			loc_opt.select(i)
			break
	_style_light_option(loc_opt)
	loc_opt.item_selected.connect(func(i): _filter_state["location"] = loc_opt.get_item_text(i); _render_current_route())
	rv.add_child(loc_opt)

	rv.add_child(_make_sidebar_label("Sort by"))
	var sort_opt := OptionButton.new()
	for s in ["Suggested", "Price: Low to High", "Price: High to Low", "Year: Newest", "Year: Oldest", "Mileage: Lowest"]:
		sort_opt.add_item(s)
	sort_opt.select(int(_filter_state["sort"]))
	_style_light_option(sort_opt)
	sort_opt.item_selected.connect(func(i): _filter_state["sort"] = i; _render_current_route())
	rv.add_child(sort_opt)

	var aff := CheckBox.new()
	aff.text = "Affordable only"
	aff.focus_mode = Control.FOCUS_NONE
	aff.button_pressed = bool(_filter_state["affordable"])
	aff.add_theme_color_override("font_color", Color("#1C1E21"))
	aff.toggled.connect(func(b): _filter_state["affordable"] = b; _render_current_route())
	rv.add_child(aff)

	var tip := PanelContainer.new()
	tip.add_theme_stylebox_override("panel", _make_box(Color("#F0F2F5"), Color("#E2E8F0"), 8, 10, 8, 1))
	var tip_l := Label.new()
	tip_l.text = "💡 Buyer Tip:\n\"If the seller says 'mint for its age', bring a torch and a recovery truck.\""
	tip_l.autowrap_mode = TextServer.AUTOWRAP_WORD
	tip_l.add_theme_font_size_override("font_size", 11)
	tip_l.add_theme_color_override("font_color", Color("#65676B"))
	tip.add_child(tip_l)
	rv.add_child(tip)

	# Right grid area
	var gm := MarginContainer.new()
	gm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s in ["left", "right", "top", "bottom"]:
		gm.add_theme_constant_override("margin_" + s, 20)
	layout.add_child(gm)

	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 14)
	gm.add_child(gv)

	var cars := _get_filtered_cars("facebarge")
	var heading := Label.new()
	heading.text = "Saved listings (%d)" % cars.size() if active_subfilter == "saved" else "Today's picks • %d vehicles near you" % cars.size()
	heading.add_theme_font_size_override("font_size", 19)
	heading.add_theme_color_override("font_color", Color("#050505"))
	gv.add_child(heading)

	if cars.is_empty():
		_build_empty_results(gv, "No FaceBarge listings match that right now.")
	else:
		var grid := GridContainer.new()
		grid.columns = 3
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 14)
		gv.add_child(grid)
		for c in cars:
			_spawn_card(grid, c)

# ------------------------------------------------------------------------------
# Full-Page Listing Detail Views (AutoBarter / eBanger / FaceBarge)
# ------------------------------------------------------------------------------
const PHOTO_ANGLES := [
	{"suffix": "", "label": "Front 3/4 View"},
	{"suffix": "_rear_3q", "label": "Rear 3/4 View"},
	{"suffix": "_side", "label": "Side Profile"},
]

func _prepare_detail_photos(car: Dictionary) -> void:
	_modal_photo_idx = 0
	_modal_photos.clear()
	if MarketPhotoServiceScript.supports_3d_photos(car):
		var cached: Array = photo_service.get_cached_photos(car)
		if not cached.is_empty():
			_modal_photos = cached.duplicate()
		else:
			photo_service.request_photos(car)
	if _modal_photos.is_empty():
		var body_type := Workshop3DScript.detect_body_type(car)
		for ang in PHOTO_ANGLES:
			var sprite_path := "res://sprites/%s%s.jpg" % [body_type, str(ang["suffix"])]
			if ResourceLoader.exists(sprite_path):
				_modal_photos.append(load(sprite_path))
		if _modal_photos.is_empty():
			_modal_photos = [load("res://sprites/hatchback.jpg")]

func _build_photo_gallery_widget(height: float = 310.0) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)

	var frame := Control.new()
	frame.custom_minimum_size = Vector2(0, height)
	col.add_child(frame)

	_detail_photo_rect = TextureRect.new()
	_detail_photo_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_detail_photo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_photo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(_detail_photo_rect)

	_detail_photo_prev_btn = Button.new()
	_detail_photo_prev_btn.text = "◀"
	_detail_photo_prev_btn.custom_minimum_size = Vector2(36, 40)
	_detail_photo_prev_btn.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_detail_photo_prev_btn.offset_left = 10
	_detail_photo_prev_btn.offset_right = 46
	_detail_photo_prev_btn.offset_top = -20
	_detail_photo_prev_btn.offset_bottom = 20
	_style_web_button(_detail_photo_prev_btn, Color(0, 0, 0, 0.58), Color(0, 0, 0, 0.82), Color.WHITE, 20, 4, 4)
	_detail_photo_prev_btn.pressed.connect(func():
		if _modal_photos.size() > 1:
			_modal_photo_idx = posmod(_modal_photo_idx - 1, _modal_photos.size())
			_refresh_detail_gallery()
	)
	frame.add_child(_detail_photo_prev_btn)

	_detail_photo_next_btn = Button.new()
	_detail_photo_next_btn.text = "▶"
	_detail_photo_next_btn.custom_minimum_size = Vector2(36, 40)
	_detail_photo_next_btn.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_detail_photo_next_btn.offset_left = -46
	_detail_photo_next_btn.offset_right = -10
	_detail_photo_next_btn.offset_top = -20
	_detail_photo_next_btn.offset_bottom = 20
	_style_web_button(_detail_photo_next_btn, Color(0, 0, 0, 0.58), Color(0, 0, 0, 0.82), Color.WHITE, 20, 4, 4)
	_detail_photo_next_btn.pressed.connect(func():
		if _modal_photos.size() > 1:
			_modal_photo_idx = posmod(_modal_photo_idx + 1, _modal_photos.size())
			_refresh_detail_gallery()
	)
	frame.add_child(_detail_photo_next_btn)

	var cap_bg := PanelContainer.new()
	cap_bg.add_theme_stylebox_override("panel", _make_box(Color(0, 0, 0, 0.65), Color(0, 0, 0, 0.65), 6, 10, 4, 0))
	cap_bg.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	cap_bg.offset_left = 10
	cap_bg.offset_bottom = -10
	cap_bg.offset_top = -34
	cap_bg.offset_right = 210
	frame.add_child(cap_bg)
	_detail_photo_caption = Label.new()
	_detail_photo_caption.add_theme_font_size_override("font_size", 12)
	_detail_photo_caption.add_theme_color_override("font_color", Color.WHITE)
	cap_bg.add_child(_detail_photo_caption)

	var cnt_bg := PanelContainer.new()
	cnt_bg.add_theme_stylebox_override("panel", _make_box(Color(0, 0, 0, 0.65), Color(0, 0, 0, 0.65), 6, 9, 4, 0))
	cnt_bg.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	cnt_bg.offset_left = -64
	cnt_bg.offset_top = 10
	cnt_bg.offset_right = -10
	cnt_bg.offset_bottom = 34
	frame.add_child(cnt_bg)
	_detail_photo_counter = Label.new()
	_detail_photo_counter.add_theme_font_size_override("font_size", 12)
	_detail_photo_counter.add_theme_color_override("font_color", Color.WHITE)
	_detail_photo_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cnt_bg.add_child(_detail_photo_counter)

	_detail_thumb_strip = HBoxContainer.new()
	_detail_thumb_strip.add_theme_constant_override("separation", 6)
	col.add_child(_detail_thumb_strip)

	_refresh_detail_gallery()
	return col

func _refresh_detail_gallery() -> void:
	if _modal_photos.is_empty() or not is_instance_valid(_detail_photo_rect):
		return
	_modal_photo_idx = clampi(_modal_photo_idx, 0, _modal_photos.size() - 1)
	_detail_photo_rect.texture = _modal_photos[_modal_photo_idx]
	var multi := _modal_photos.size() > 1
	_detail_photo_prev_btn.visible = multi
	_detail_photo_next_btn.visible = multi
	_detail_photo_counter.text = "%d / %d" % [_modal_photo_idx + 1, _modal_photos.size()]
	if MarketPhotoServiceScript.supports_3d_photos(selected_car) and multi:
		_detail_photo_caption.text = MarketPhotoServiceScript.get_shot_label(_modal_photo_idx)
	elif multi and _modal_photo_idx < PHOTO_ANGLES.size():
		_detail_photo_caption.text = str(PHOTO_ANGLES[_modal_photo_idx]["label"])
	else:
		_detail_photo_caption.text = "Loading 3D angles..." if MarketPhotoServiceScript.supports_3d_photos(selected_car) else "Seller Photo"

	for c in _detail_thumb_strip.get_children():
		_detail_thumb_strip.remove_child(c)
		c.queue_free()
	if not multi:
		_detail_thumb_strip.visible = false
		return
	_detail_thumb_strip.visible = true
	for i in range(_modal_photos.size()):
		var tbtn := Button.new()
		tbtn.custom_minimum_size = Vector2(74, 48)
		tbtn.focus_mode = Control.FOCUS_NONE
		tbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var is_sel := (i == _modal_photo_idx)
		var border_col: Color = SITE_INFO[active_site]["accent"] if is_sel else Color("#CBD5E1")
		tbtn.add_theme_stylebox_override("normal", _make_box(Color("#FFFFFF"), border_col, 5, 2, 2, 2 if is_sel else 1))
		tbtn.add_theme_stylebox_override("hover", _make_box(Color("#EFF6FF"), SITE_INFO[active_site]["accent"], 5, 2, 2, 2))
		var tr := TextureRect.new()
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.offset_left = 2; tr.offset_top = 2; tr.offset_right = -2; tr.offset_bottom = -2
		tr.texture = _modal_photos[i]
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tbtn.add_child(tr)
		tbtn.pressed.connect(func():
			_modal_photo_idx = i
			_refresh_detail_gallery()
		)
		_detail_thumb_strip.add_child(tbtn)

func _ensure_negotiation_fields(car: Dictionary) -> void:
	if not car.has("lowest_acceptable"):
		randomize()
		car["lowest_acceptable"] = float(car["price"]) * randf_range(0.80, 0.95)
		car["insulted"] = false
		car["current_asking"] = float(car["price"])

func _build_inspection_card(car: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#DCE3EC"), 10, 16, 14, 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)

	var h := HBoxContainer.new()
	var title := Label.new()
	title.text = "🔎 Vehicle History & Inspection Check"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color("#0F172A"))
	h.add_child(title)
	v.add_child(h)

	if bool(car.get("inspected", false)):
		var report := PanelContainer.new()
		report.add_theme_stylebox_override("panel", _make_box(Color("#EFF6FF"), Color("#93C5FD"), 8, 12, 10, 1))
		var rl := Label.new()
		rl.text = _build_inspection_report(car)
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD
		rl.add_theme_font_size_override("font_size", 13)
		rl.add_theme_color_override("font_color", Color("#1E3A8A"))
		report.add_child(rl)
		v.add_child(report)
	else:
		var desc := Label.new()
		desc.text = "Pay a local mechanic to inspect faults, check fluids, and verify whether the seller is being honest before you hand over cash."
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		desc.add_theme_font_size_override("font_size", 13)
		desc.add_theme_color_override("font_color", Color("#475569"))
		v.add_child(desc)

		var btn := Button.new()
		btn.text = "Run Inspection / Test Drive (£%d • %d Energy)" % [int(INSPECT_COST), int(INSPECT_ENERGY)]
		btn.disabled = (Global.player_money < INSPECT_COST or Global.player_energy < INSPECT_ENERGY)
		_style_web_button(btn, Color("#0284C7"), Color("#0369A1"), Color.WHITE, 7)
		btn.pressed.connect(func():
			if Global.player_money < INSPECT_COST or Global.player_energy < INSPECT_ENERGY:
				return
			Global.player_money -= INSPECT_COST
			Global.player_energy -= INSPECT_ENERGY
			Global.advance_time(30)
			car["inspected"] = true
			Global.play_sound("buy")
			Global.save_game()
			_render_current_route()
		)
		v.add_child(btn)
	return card

func _build_specs_grid(car: Dictionary, zebra: bool = false) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#DCE3EC"), 10, 16, 14, 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)

	var t := Label.new()
	t.text = "Item Specifics" if zebra else "Key Facts & Specs"
	t.add_theme_font_size_override("font_size", 16)
	t.add_theme_color_override("font_color", Color("#0F172A"))
	v.add_child(t)

	var rows := [
		["Year", str(_car_year(car))],
		["Mileage", _format_miles(int(car.get("mileage", 60000))) + " miles"],
		["Fuel", "Electric" if str(car.get("fuel", "ice")) == "ev" else "Petrol / Diesel"],
		["Body Style", Workshop3DScript.detect_body_type(car).capitalize()],
		["MOT Status", str(car.get("mot_status", "MOT Expired"))],
		["Location", str(car.get("location", "UK"))],
		["Listing Source", str(car.get("source_type", "classified")).replace("_", " ").capitalize()],
		["Service History", "Mostly guesswork" if bool(car.get("is_shady", false)) else "Partial receipts in glovebox"],
	]

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)

	for i in range(rows.size()):
		var item_box := PanelContainer.new()
		item_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg := Color("#F8FAFC") if (not zebra or i % 2 == 0) else Color("#FFFFFF")
		item_box.add_theme_stylebox_override("panel", _make_box(bg, Color("#E2E8F0"), 6, 10, 6, 1))
		var ih := HBoxContainer.new()
		var kl := Label.new()
		kl.text = rows[i][0]
		kl.custom_minimum_size = Vector2(118, 0)
		kl.add_theme_font_size_override("font_size", 12)
		kl.add_theme_color_override("font_color", Color("#64748B"))
		var vl := Label.new()
		vl.text = rows[i][1]
		vl.add_theme_font_size_override("font_size", 13)
		vl.add_theme_color_override("font_color", Color("#0F172A"))
		ih.add_child(kl)
		ih.add_child(vl)
		item_box.add_child(ih)
		grid.add_child(item_box)
	return panel

func _build_detail_page(car: Dictionary) -> void:
	_ensure_negotiation_fields(car)
	_prepare_detail_photos(car)

	var margin := MarginContainer.new()
	for s in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + s, 26)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 26)
	page_content.add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	# Breadcrumb row
	var crumbs := HBoxContainer.new()
	crumbs.add_theme_constant_override("separation", 6)
	var back_lnk := Button.new()
	back_lnk.text = "← Back to results"
	_style_link_button(back_lnk, SITE_INFO[active_site]["accent"], SITE_INFO[active_site]["accent_dark"], 13)
	back_lnk.pressed.connect(func(): _navigate(active_site, "browse", {}, active_subfilter))
	crumbs.add_child(back_lnk)

	var sep_l := Label.new()
	sep_l.text = "  |  Home  ›  %s  ›  %s" % [
		"Vehicles" if active_site == "facebarge" else "Used Cars",
		str(car.get("name", "Listing")),
	]
	sep_l.add_theme_font_size_override("font_size", 12)
	sep_l.add_theme_color_override("font_color", Color("#64748B"))
	crumbs.add_child(sep_l)
	root.add_child(crumbs)

	if active_site == "facebarge":
		_build_facebarge_detail(root, car)
	elif active_site == "ebanger":
		_build_ebanger_detail(root, car)
	else:
		_build_autobarter_detail(root, car)

func _build_autobarter_detail(root: VBoxContainer, car: Dictionary) -> void:
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 20)
	root.add_child(cols)

	# Left main column
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 14)
	cols.add_child(left)

	var title_card := PanelContainer.new()
	title_card.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#DCE3EC"), 10, 16, 12, 1))
	var tv := VBoxContainer.new()
	var t_lbl := Label.new()
	t_lbl.text = str(car.get("name", car.get("title", "Vehicle")))
	t_lbl.add_theme_font_size_override("font_size", 24)
	t_lbl.add_theme_color_override("font_color", Color("#0F172A"))
	tv.add_child(t_lbl)
	var sub_l := Label.new()
	sub_l.text = "%s  •  %s miles  •  📍 %s  •  %s" % [
		"⚡ Electric" if str(car.get("fuel", "ice")) == "ev" else "⛽ Petrol/Diesel",
		_format_miles(int(car.get("mileage", 60000))),
		str(car.get("location", "UK")),
		str(car.get("listed_ago", "Listed today")),
	]
	sub_l.add_theme_font_size_override("font_size", 13)
	sub_l.add_theme_color_override("font_color", Color("#475569"))
	tv.add_child(sub_l)
	title_card.add_child(tv)
	left.add_child(title_card)

	left.add_child(_build_photo_gallery_widget(320.0))
	left.add_child(_build_specs_grid(car, false))

	var desc_card := PanelContainer.new()
	desc_card.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#DCE3EC"), 10, 16, 14, 1))
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 6)
	var dt := Label.new()
	dt.text = "Seller Description"
	dt.add_theme_font_size_override("font_size", 16)
	dt.add_theme_color_override("font_color", Color("#0F172A"))
	dv.add_child(dt)
	var dl := Label.new()
	dl.text = "\"%s\"" % str(car.get("seller_notes", ""))
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD
	dl.add_theme_font_size_override("font_size", 14)
	dl.add_theme_color_override("font_color", Color("#334155"))
	dv.add_child(dl)
	desc_card.add_child(dv)
	left.add_child(desc_card)

	left.add_child(_build_inspection_card(car))

	# Right action sidebar
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(318, 0)
	right.add_theme_constant_override("separation", 14)
	cols.add_child(right)

	var buy_card := PanelContainer.new()
	buy_card.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#DCE3EC"), 10, 18, 16, 1))
	right.add_child(buy_card)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 10)
	buy_card.add_child(bv)

	var price := float(car.get("current_asking", car["price"]))
	var price_lbl := Label.new()
	price_lbl.text = _format_money(price)
	price_lbl.add_theme_font_size_override("font_size", 30)
	price_lbl.add_theme_color_override("font_color", Color("#0F172A"))
	bv.add_child(price_lbl)

	var rating := str(car.get("price_rating", "GOOD PRICE"))
	var r_bg := Color("#16A34A") if rating == "GREAT PRICE" else (Color("#0284C7") if rating == "GOOD PRICE" else (Color("#D97706") if rating == "FAIR PRICE" else Color("#DC2626")))
	bv.add_child(_make_pill(rating + "  •  Market estimate", r_bg, Color.WHITE, 11))

	var has_space := Global.has_empty_bay()
	var buy_btn := Button.new()
	buy_btn.custom_minimum_size = Vector2(0, 42)
	buy_btn.disabled = (not has_space) or Global.player_money < price or bool(car.get("insulted", false))
	buy_btn.text = "Garage Full" if not has_space else ("Buy at Asking (%s)" % _format_money(price) if Global.player_money >= price else "Insufficient Funds")
	_style_web_button(buy_btn, Color("#D61F3C"), Color("#B91C1C"), Color.WHITE, 8)
	buy_btn.pressed.connect(func(): _process_purchase(car, float(car.get("current_asking", car["price"]))))
	bv.add_child(buy_btn)

	var feedback := Label.new()
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD
	feedback.add_theme_font_size_override("font_size", 13)
	feedback.add_theme_color_override("font_color", Color("#B45309"))
	if not has_space:
		feedback.text = "Your garage is full! Sell a car or expand bays in the hub."
	elif bool(car.get("insulted", false)):
		feedback.text = "Seller has blocked you after that cheeky offer."

	var offer_row := HBoxContainer.new()
	offer_row.add_theme_constant_override("separation", 8)
	var offer_in := LineEdit.new()
	offer_in.placeholder_text = "Offer (£)..."
	offer_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	offer_in.editable = has_space and not bool(car.get("insulted", false))
	_style_light_input(offer_in)
	offer_row.add_child(offer_in)
	var offer_btn := Button.new()
	offer_btn.text = "Make Offer"
	offer_btn.disabled = (not has_space) or bool(car.get("insulted", false))
	_style_web_button(offer_btn, Color("#334155"), Color("#1E293B"), Color.WHITE, 7)
	offer_btn.pressed.connect(func():
		var msg := _attempt_offer(car, offer_in.text)
		feedback.text = msg
		price_lbl.text = _format_money(float(car.get("current_asking", car["price"])))
		var np := float(car.get("current_asking", car["price"]))
		buy_btn.disabled = (not Global.has_empty_bay()) or Global.player_money < np or bool(car.get("insulted", false))
		buy_btn.text = "Buy at %s" % _format_money(np) if not buy_btn.disabled else buy_btn.text
		offer_btn.disabled = bool(car.get("insulted", false))
		offer_in.editable = not bool(car.get("insulted", false))
	)
	offer_row.add_child(offer_btn)
	bv.add_child(offer_row)
	bv.add_child(feedback)

	var save_btn := Button.new()
	var is_saved := bool(car.get("saved", false))
	save_btn.text = "♥ Saved to Watchlist" if is_saved else "♡ Save this ad"
	_style_outline_button(save_btn, Color("#CBD5E1"), Color("#DC2626") if is_saved else Color("#334155"), Color("#FEF2F2"), 8)
	save_btn.pressed.connect(func():
		_on_card_save_toggled(car, not bool(car.get("saved", false)))
		var ns := bool(car.get("saved", false))
		save_btn.text = "♥ Saved to Watchlist" if ns else "♡ Save this ad"
	)
	bv.add_child(save_btn)

	# Dealer info card
	var dealer := PanelContainer.new()
	dealer.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#DCE3EC"), 10, 16, 14, 1))
	var dbox := VBoxContainer.new()
	dbox.add_theme_constant_override("separation", 5)
	var dname := Label.new()
	dname.text = "🏪 " + str(car.get("seller_handle", "Dealer"))
	dname.add_theme_font_size_override("font_size", 15)
	dname.add_theme_color_override("font_color", Color("#0F172A"))
	dbox.add_child(dname)
	var dmeta := Label.new()
	dmeta.text = "⭐ 4.2 (Mostly forgiving reviews)\n📍 %s\n☎️ 07700 900%03d\n🕒 Open when the kettle boils" % [
		str(car.get("location", "UK")),
		absi(str(car.get("id", "0")).hash()) % 999,
	]
	dmeta.add_theme_font_size_override("font_size", 12)
	dmeta.add_theme_color_override("font_color", Color("#475569"))
	dbox.add_child(dmeta)
	dealer.add_child(dbox)
	right.add_child(dealer)

func _get_or_init_auction(car: Dictionary) -> Dictionary:
	var cid := str(car.get("id", "0"))
	if _auction_states.has(cid):
		return _auction_states[cid]
	var ask := float(car.get("current_asking", car.get("price", 1000.0)))
	var start_bid := snappedf(maxf(150.0, ask * randf_range(0.76, 0.84)), 10.0)
	var is_salvage := str(car.get("source_type", "")) == "salvage_auction"
	var reserve := snappedf(ask * (0.86 if is_salvage else 0.78), 10.0)
	var rival_handles := ["g***9", "t***r", "k***2", "m***d", "w***n", "b***7"]
	rival_handles.shuffle()
	var base_val := float(car.get("base_resale_value", ask * 1.25))
	var rivals := [
		{"handle": rival_handles[0], "role": "casual", "max_bid": snappedf(minf(ask * 0.96, base_val * randf_range(0.62, 0.74)), 10.0), "bids_made": 0},
		{"handle": rival_handles[1], "role": "trader", "max_bid": snappedf(minf(ask * 1.08, base_val * randf_range(0.70, 0.82)), 10.0), "bids_made": 0},
		{"handle": rival_handles[2], "role": "sniper", "max_bid": snappedf(minf(ask * 1.14, base_val * randf_range(0.74, 0.86)), 10.0), "bids_made": 0},
	]
	var hist := [
		{"bidder": rival_handles[0], "amount": start_bid, "tag": "Opening bid", "is_player": false, "is_sniper": false},
		{"bidder": rival_handles[1], "amount": maxf(100.0, start_bid - 80.0), "tag": "Earlier", "is_player": false, "is_sniper": false},
	]
	var st := {
		"active": false,
		"ended": false,
		"won": false,
		"sold_to_rival": false,
		"reserve_failed": false,
		"current_bid": start_bid,
		"bin_price": ask,
		"reserve_price": reserve,
		"high_bidder": rival_handles[0],
		"player_max_bid": 0.0,
		"time_left": 45.0,
		"bid_count": int(car.get("bids", 6)),
		"bid_history": hist,
		"rivals": rivals,
		"next_rival_bid_in": randf_range(2.8, 5.2),
		"status_msg": "Click a quick-bid or Start Live Auction to enter the bidding war.",
	}
	_auction_states[cid] = st
	return st

func _process(delta: float) -> void:
	if active_site != "ebanger" or active_view != "detail" or selected_car.is_empty():
		return
	var cid := str(selected_car.get("id", "0"))
	if not _auction_states.has(cid):
		return
	var st: Dictionary = _auction_states[cid]
	if not bool(st["active"]) or bool(st["ended"]):
		return

	st["time_left"] = maxf(0.0, float(st["time_left"]) - delta)
	st["next_rival_bid_in"] = float(st["next_rival_bid_in"]) - delta

	var sec_left := int(ceil(float(st["time_left"])))
	if sec_left != _auc_last_tick_sec:
		_auc_last_tick_sec = sec_left
		if sec_left <= 5 and sec_left > 0:
			Global.play_sound("chime", 0.02, 1.35 if sec_left <= 2 else 1.15)
		_refresh_auction_ui(selected_car, st)

	if float(st["time_left"]) <= 0.0:
		_finalize_auction(selected_car, st)
		return

	# Check rival AI bidding
	if float(st["next_rival_bid_in"]) <= 0.0:
		_try_rival_bid(selected_car, st)

func _try_rival_bid(car: Dictionary, st: Dictionary) -> void:
	var t_left := float(st["time_left"])
	var cur := float(st["current_bid"])
	var chosen: Dictionary = {}
	for r in st["rivals"]:
		var role := str(r["role"])
		var max_b := float(r["max_bid"])
		var step := 50.0 if role == "casual" else (100.0 if cur >= 2000.0 else 50.0)
		if cur + step > max_b:
			continue
		if str(st["high_bidder"]) == str(r["handle"]):
			continue
		if role == "sniper" and t_left > 8.5:
			continue
		if role == "casual" and int(r["bids_made"]) >= 2:
			continue
		chosen = r
		break

	if chosen.is_empty():
		st["next_rival_bid_in"] = randf_range(2.5, 4.5)
		return

	var role := str(chosen["role"])
	var step := 100.0 if cur >= 2000.0 else 50.0
	var new_bid := cur + step
	chosen["bids_made"] = int(chosen["bids_made"]) + 1
	st["current_bid"] = new_bid
	st["high_bidder"] = str(chosen["handle"])
	st["bid_count"] = int(st["bid_count"]) + 1
	car["bids"] = int(st["bid_count"])
	var is_snip := (role == "sniper")
	st["bid_history"].push_front({
		"bidder": str(chosen["handle"]),
		"amount": new_bid,
		"tag": "⚡ SNIPE!" if is_snip else ("Just now" if t_left > 10.0 else "Late bid"),
		"is_player": false,
		"is_sniper": is_snip,
	})
	if st["bid_history"].size() > 10:
		st["bid_history"].resize(10)

	# Anti-snipe soft close
	if float(st["time_left"]) < 8.0:
		st["time_left"] = 8.0

	# Auto-defend if player set a Max Proxy Bid higher than rival
	var p_max := float(st["player_max_bid"])
	if p_max >= new_bid + 50.0 and Global.player_money >= new_bid + 50.0:
		var auto_bid := minf(p_max, new_bid + 50.0)
		st["current_bid"] = auto_bid
		st["high_bidder"] = "You"
		st["bid_count"] = int(st["bid_count"]) + 1
		st["bid_history"].push_front({
			"bidder": "You (auto)",
			"amount": auto_bid,
			"tag": "Proxy bid",
			"is_player": true,
			"is_sniper": false,
		})
		if st["bid_history"].size() > 10:
			st["bid_history"].resize(10)
		st["status_msg"] = "🤖 Auto-bid defended against %s! You lead at %s." % [str(chosen["handle"]), _format_money(auto_bid)]
		Global.play_sound("chime", 0.04, 1.1)
	else:
		st["status_msg"] = "⚠ %s just outbid you with %s%s!" % [
			str(chosen["handle"]),
			_format_money(new_bid),
			" (SNIPER!)" if is_snip else "",
		]
		Global.play_sound("error", 0.05, 1.05)

	st["next_rival_bid_in"] = randf_range(3.2, 6.2) if role != "sniper" else randf_range(2.2, 3.8)
	_refresh_auction_ui(car, st)

func _place_player_bid(car: Dictionary, amount: float, is_proxy_set: bool = false) -> void:
	var st := _get_or_init_auction(car)
	if bool(st["ended"]):
		return
	if not Global.has_empty_bay():
		st["status_msg"] = "Your garage is full! Free a bay before bidding."
		_refresh_auction_ui(car, st)
		return
	var cur := float(st["current_bid"])
	var min_bid := cur + 50.0
	if amount < min_bid:
		st["status_msg"] = "Minimum bid is %s." % _format_money(min_bid)
		_refresh_auction_ui(car, st)
		return
	if amount > Global.player_money:
		st["status_msg"] = "You don't have enough funds for %s." % _format_money(amount)
		_refresh_auction_ui(car, st)
		return

	st["active"] = true
	if is_proxy_set:
		st["player_max_bid"] = amount
		var actual := minf(amount, min_bid) if str(st["high_bidder"]) != "You" else cur
		if str(st["high_bidder"]) != "You":
			st["current_bid"] = actual
			st["high_bidder"] = "You"
			st["bid_count"] = int(st["bid_count"]) + 1
			st["bid_history"].push_front({
				"bidder": "You",
				"amount": actual,
				"tag": "Max %s" % _format_money(amount),
				"is_player": true,
				"is_sniper": false,
			})
		st["status_msg"] = "✓ Max proxy bid set at %s! Auto-bidding enabled." % _format_money(amount)
	else:
		st["current_bid"] = amount
		st["high_bidder"] = "You"
		st["bid_count"] = int(st["bid_count"]) + 1
		if amount > float(st["player_max_bid"]):
			st["player_max_bid"] = amount
		st["bid_history"].push_front({
			"bidder": "You",
			"amount": amount,
			"tag": "Just now",
			"is_player": true,
			"is_sniper": false,
		})
		st["status_msg"] = "✓ You're the highest bidder at %s!" % _format_money(amount)

	if st["bid_history"].size() > 10:
		st["bid_history"].resize(10)
	car["bids"] = int(st["bid_count"])
	car["current_asking"] = float(st["current_bid"])

	# Anti-snipe reset
	if float(st["time_left"]) < 8.0:
		st["time_left"] = 8.0
	st["next_rival_bid_in"] = randf_range(2.2, 4.4)
	Global.play_sound("chime", 0.04, 1.05)
	_refresh_auction_ui(car, st)

func _finalize_auction(car: Dictionary, st: Dictionary) -> void:
	st["ended"] = true
	st["active"] = false
	st["time_left"] = 0.0
	var final_bid := float(st["current_bid"])
	var reserve := float(st["reserve_price"])
	if str(st["high_bidder"]) == "You":
		if final_bid >= reserve:
			st["won"] = true
			st["status_msg"] = "🎉 AUCTION WON for %s! Collect it before the seller changes their mind (bring jump leads!)." % _format_money(final_bid)
			Global.play_sound("buy")
		else:
			st["reserve_failed"] = true
			st["status_msg"] = "Reserve not met (%s). Seller refuses to let this gem go that cheap." % _format_money(reserve)
			Global.play_sound("error", 0.06, 0.9)
	else:
		st["sold_to_rival"] = true
		st["status_msg"] = "Sold to %s for %s! Better luck next lot." % [str(st["high_bidder"]), _format_money(final_bid)]
		Global.play_sound("error", 0.06, 0.9)
		for i in range(Global.market_cars.size()):
			if Global.market_cars[i]["id"] == car["id"]:
				Global.market_cars.remove_at(i)
				break
		Global.save_game()
	_refresh_auction_ui(car, st)

func _refresh_auction_ui(car: Dictionary, st: Dictionary) -> void:
	if _auc_ui.is_empty():
		return
	var t_left := float(st["time_left"])
	var secs := int(ceil(t_left))
	var timer_lbl: Label = _auc_ui.get("timer_lbl")
	if is_instance_valid(timer_lbl):
		if bool(st["ended"]):
			timer_lbl.text = "ENDED"
			timer_lbl.add_theme_color_override("font_color", Color("#64748B"))
		elif bool(st["active"]):
			var phase := ""
			if secs <= 5:
				phase = "  🔥 GOING TWICE!"
			elif secs <= 10:
				phase = "  ⏳ GOING ONCE!"
			timer_lbl.text = "00:%02d%s" % [secs, phase]
			timer_lbl.add_theme_color_override("font_color", Color("#DC2626") if secs <= 10 else (Color("#D97706") if secs <= 20 else Color("#15803D")))
		else:
			timer_lbl.text = "LIVE READY  •  00:45"
			timer_lbl.add_theme_color_override("font_color", Color("#0064D2"))

	var price_lbl: Label = _auc_ui.get("price_lbl")
	if is_instance_valid(price_lbl):
		price_lbl.text = _format_money(float(st["current_bid"])) + ".00"

	var meta_lbl: Label = _auc_ui.get("meta_lbl")
	if is_instance_valid(meta_lbl):
		var res_ok := float(st["current_bid"]) >= float(st["reserve_price"])
		var res_txt := "✓ Reserve met" if res_ok else "Reserve not met"
		meta_lbl.text = "🔨 %d bids  •  %s  •  High: %s" % [int(st["bid_count"]), res_txt, str(st["high_bidder"])]

	var status_lbl: Label = _auc_ui.get("status_lbl")
	if is_instance_valid(status_lbl):
		status_lbl.text = str(st["status_msg"])
		if bool(st["won"]):
			status_lbl.add_theme_color_override("font_color", Color("#15803D"))
		elif str(st["high_bidder"]) == "You" and not bool(st["ended"]):
			status_lbl.add_theme_color_override("font_color", Color("#15803D"))
		elif bool(st["sold_to_rival"]) or bool(st["reserve_failed"]):
			status_lbl.add_theme_color_override("font_color", Color("#DC2626"))
		else:
			status_lbl.add_theme_color_override("font_color", Color("#B45309"))

	var bin_btn: Button = _auc_ui.get("bin_btn")
	if is_instance_valid(bin_btn):
		bin_btn.visible = (not bool(st["active"])) and (not bool(st["ended"]))

	var collect_btn: Button = _auc_ui.get("collect_btn")
	if is_instance_valid(collect_btn):
		collect_btn.visible = bool(st["won"])
		collect_btn.text = "🚗 Collect Won Car (%s)" % _format_money(float(st["current_bid"]))

	var controls_box: Control = _auc_ui.get("controls_box")
	if is_instance_valid(controls_box):
		controls_box.visible = not bool(st["ended"])

	var hist_box: VBoxContainer = _auc_ui.get("hist_box")
	if is_instance_valid(hist_box):
		for ch in hist_box.get_children():
			hist_box.remove_child(ch)
			ch.queue_free()
		for h in st["bid_history"]:
			var row := HBoxContainer.new()
			var bl := Label.new()
			bl.text = "%s%s" % ["▶ " if bool(h["is_player"]) else "", str(h["bidder"])]
			bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bl.add_theme_font_size_override("font_size", 12)
			bl.add_theme_color_override("font_color", Color("#15803D") if bool(h["is_player"]) else (Color("#DC2626") if bool(h["is_sniper"]) else Color("#334155")))
			var al := Label.new()
			al.text = _format_money(float(h["amount"]))
			al.custom_minimum_size = Vector2(72, 0)
			al.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			al.add_theme_font_size_override("font_size", 12)
			al.add_theme_color_override("font_color", Color("#0F172A"))
			var tl := Label.new()
			tl.text = "  " + str(h["tag"])
			tl.custom_minimum_size = Vector2(82, 0)
			tl.add_theme_font_size_override("font_size", 11)
			tl.add_theme_color_override("font_color", Color("#64748B"))
			row.add_child(bl)
			row.add_child(al)
			row.add_child(tl)
			hist_box.add_child(row)

func _build_ebanger_detail(root: VBoxContainer, car: Dictionary) -> void:
	var st := _get_or_init_auction(car)
	_auc_ui = {}

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 20)
	root.add_child(cols)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 14)
	cols.add_child(left)

	left.add_child(_build_photo_gallery_widget(330.0))
	left.add_child(_build_specs_grid(car, true))

	var desc_card := PanelContainer.new()
	desc_card.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#E2E5E9"), 8, 16, 14, 1))
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 6)
	var dt := Label.new()
	dt.text = "Item description from the seller"
	dt.add_theme_font_size_override("font_size", 16)
	dt.add_theme_color_override("font_color", Color("#111111"))
	dv.add_child(dt)
	var dl := Label.new()
	dl.text = "\"%s\"" % str(car.get("seller_notes", ""))
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD
	dl.add_theme_font_size_override("font_size", 14)
	dl.add_theme_color_override("font_color", Color("#333333"))
	dv.add_child(dl)
	desc_card.add_child(dv)
	left.add_child(desc_card)

	left.add_child(_build_inspection_card(car))

	# Right live auction sidebar
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(356, 0)
	right.add_theme_constant_override("separation", 14)
	cols.add_child(right)

	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#CBD5E1"), 10, 18, 16, 1))
	right.add_child(box)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 9)
	box.add_child(bv)

	var t_lbl := Label.new()
	t_lbl.text = str(car.get("title", car.get("name", "Vehicle")))
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	t_lbl.add_theme_font_size_override("font_size", 18)
	t_lbl.add_theme_color_override("font_color", Color("#111111"))
	bv.add_child(t_lbl)

	# Countdown banner
	var timer_panel := PanelContainer.new()
	timer_panel.add_theme_stylebox_override("panel", _make_box(Color("#F8FAFC"), Color("#E2E8F0"), 8, 12, 7, 1))
	var timer_lbl := Label.new()
	timer_lbl.add_theme_font_size_override("font_size", 15)
	timer_panel.add_child(timer_lbl)
	bv.add_child(timer_panel)
	_auc_ui["timer_lbl"] = timer_lbl

	var price_lbl := Label.new()
	price_lbl.add_theme_font_size_override("font_size", 30)
	price_lbl.add_theme_color_override("font_color", Color("#111111"))
	bv.add_child(price_lbl)
	_auc_ui["price_lbl"] = price_lbl

	var meta_lbl := Label.new()
	meta_lbl.add_theme_font_size_override("font_size", 12)
	meta_lbl.add_theme_color_override("font_color", Color("#475569"))
	bv.add_child(meta_lbl)
	_auc_ui["meta_lbl"] = meta_lbl

	var has_space := Global.has_empty_bay()

	# Controls container (hidden when auction ends)
	var controls_box := VBoxContainer.new()
	controls_box.add_theme_constant_override("separation", 8)
	bv.add_child(controls_box)
	_auc_ui["controls_box"] = controls_box

	# Quick bid row
	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 6)
	for inc in [50, 100, 250]:
		var qb := Button.new()
		qb.text = "+£%d" % inc
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.disabled = not has_space
		_style_web_button(qb, Color("#3665F3"), Color("#2750CC"), Color.WHITE, 16, 8, 8)
		var step := float(inc)
		qb.pressed.connect(func(): _place_player_bid(car, float(st["current_bid"]) + step, false))
		q_row.add_child(qb)
	controls_box.add_child(q_row)

	# Max proxy bid row
	var bid_row := HBoxContainer.new()
	bid_row.add_theme_constant_override("separation", 8)
	var bid_in := LineEdit.new()
	bid_in.placeholder_text = "Max proxy bid (£)..."
	bid_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bid_in.editable = has_space
	_style_light_input(bid_in, 16)
	bid_row.add_child(bid_in)
	var bid_btn := Button.new()
	bid_btn.text = "Set Max Bid"
	bid_btn.disabled = not has_space
	_style_outline_button(bid_btn, Color("#3665F3"), Color("#3665F3"), Color("#EFF6FF"), 16)
	bid_btn.pressed.connect(func():
		var raw := bid_in.text.strip_edges()
		if raw.is_valid_float() or raw.is_valid_int():
			_place_player_bid(car, raw.to_float(), true)
			bid_in.text = ""
	)
	bid_row.add_child(bid_btn)
	controls_box.add_child(bid_row)

	# Buy It Now (disappears once live bidding begins!)
	var bin_price := float(st["bin_price"])
	var bin_btn := Button.new()
	bin_btn.custom_minimum_size = Vector2(0, 38)
	bin_btn.disabled = (not has_space) or Global.player_money < bin_price
	bin_btn.text = "Buy It Now (%s)" % _format_money(bin_price) if (has_space and Global.player_money >= bin_price) else ("Garage Full" if not has_space else "Insufficient Funds")
	_style_outline_button(bin_btn, Color("#111827"), Color("#111827"), Color("#F1F5F9"), 20)
	bin_btn.pressed.connect(func(): _process_purchase(car, bin_price))
	bv.add_child(bin_btn)
	_auc_ui["bin_btn"] = bin_btn

	# Collect button (shown when won)
	var collect_btn := Button.new()
	collect_btn.custom_minimum_size = Vector2(0, 42)
	collect_btn.visible = false
	_style_web_button(collect_btn, Color("#16A34A"), Color("#15803D"), Color.WHITE, 20)
	collect_btn.pressed.connect(func(): _process_purchase(car, float(st["current_bid"])))
	bv.add_child(collect_btn)
	_auc_ui["collect_btn"] = collect_btn

	var status_lbl := Label.new()
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	status_lbl.add_theme_font_size_override("font_size", 12)
	bv.add_child(status_lbl)
	_auc_ui["status_lbl"] = status_lbl

	var watch_btn := Button.new()
	var is_saved := bool(car.get("saved", false))
	watch_btn.text = "★ Watching" if is_saved else "☆ Add to Watchlist"
	_style_outline_button(watch_btn, Color("#CBD5E1"), Color("#D97706") if is_saved else Color("#334155"), Color("#FEF3C7"), 20)
	watch_btn.pressed.connect(func():
		_on_card_save_toggled(car, not bool(car.get("saved", false)))
		watch_btn.text = "★ Watching" if bool(car.get("saved", false)) else "☆ Add to Watchlist"
	)
	bv.add_child(watch_btn)

	# Seller & Live Bid History card
	var scard := PanelContainer.new()
	scard.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#E2E5E9"), 8, 16, 14, 1))
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	var st_lbl := Label.new()
	st_lbl.text = "Live Bid History"
	st_lbl.add_theme_font_size_override("font_size", 14)
	st_lbl.add_theme_color_override("font_color", Color("#111111"))
	sv.add_child(st_lbl)
	var hist_box := VBoxContainer.new()
	hist_box.add_theme_constant_override("separation", 4)
	sv.add_child(hist_box)
	_auc_ui["hist_box"] = hist_box
	sv.add_child(HSeparator.new())
	var sm := Label.new()
	sm.text = "Seller: %s\n• Usually responds within 2 working teas\n• Collection: Bring jump leads & a tow rope" % str(car.get("seller_handle", "spares_king_uk"))
	sm.add_theme_font_size_override("font_size", 11)
	sm.add_theme_color_override("font_color", Color("#64748B"))
	sv.add_child(sm)
	scard.add_child(sv)
	right.add_child(scard)

	_refresh_auction_ui(car, st)

func _build_facebarge_detail(root: VBoxContainer, car: Dictionary) -> void:
	var cid := str(car.get("id", "0"))
	if not _fb_chat_threads.has(cid):
		_fb_chat_threads[cid] = [
			{"sender": "seller", "text": str(car.get("seller_notes", "Still here mate."))},
		]

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	root.add_child(cols)

	# Left: Big Marketplace Photo + Specs + Inspection
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 14)
	cols.add_child(left)

	left.add_child(_build_photo_gallery_widget(360.0))
	left.add_child(_build_specs_grid(car, false))
	left.add_child(_build_inspection_card(car))

	# Right: Title, Price, Buy & Live Messenger Chat
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(360, 0)
	right.add_theme_constant_override("separation", 12)
	cols.add_child(right)

	var top_card := PanelContainer.new()
	top_card.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#DADDE1"), 10, 16, 14, 1))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	var t_lbl := Label.new()
	t_lbl.text = str(car.get("name", "Vehicle"))
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	t_lbl.add_theme_font_size_override("font_size", 20)
	t_lbl.add_theme_color_override("font_color", Color("#050505"))
	tv.add_child(t_lbl)
	var price := float(car.get("current_asking", car["price"]))
	var p_lbl := Label.new()
	p_lbl.text = _format_money(price)
	p_lbl.add_theme_font_size_override("font_size", 26)
	p_lbl.add_theme_color_override("font_color", Color("#050505"))
	tv.add_child(p_lbl)
	var loc_l := Label.new()
	loc_l.text = "%s • %s • 👤 %s" % [str(car.get("listed_ago", "Listed today")), str(car.get("location", "UK")), str(car.get("seller_handle", "Big Bazza"))]
	loc_l.add_theme_font_size_override("font_size", 12)
	loc_l.add_theme_color_override("font_color", Color("#65676B"))
	tv.add_child(loc_l)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	var has_space := Global.has_empty_bay()
	var buy_btn := Button.new()
	buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_btn.disabled = (not has_space) or Global.player_money < price or bool(car.get("insulted", false))
	buy_btn.text = "Buy Now (%s)" % _format_money(price) if has_space else "Garage Full"
	_style_web_button(buy_btn, Color("#1877F2"), Color("#1462C9"), Color.WHITE, 7)
	buy_btn.pressed.connect(func(): _process_purchase(car, float(car.get("current_asking", car["price"]))))
	btn_row.add_child(buy_btn)

	var save_btn := Button.new()
	var is_saved := bool(car.get("saved", false))
	save_btn.text = "♥" if is_saved else "♡"
	save_btn.custom_minimum_size = Vector2(44, 0)
	_style_outline_button(save_btn, Color("#DADDE1"), Color("#DC2626") if is_saved else Color("#1C1E21"), Color("#F0F2F5"), 7)
	save_btn.pressed.connect(func():
		_on_card_save_toggled(car, not bool(car.get("saved", false)))
		save_btn.text = "♥" if bool(car.get("saved", false)) else "♡"
	)
	btn_row.add_child(save_btn)
	tv.add_child(btn_row)
	top_card.add_child(tv)
	right.add_child(top_card)

	# Messenger Chat Card
	var chat_card := PanelContainer.new()
	chat_card.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#DADDE1"), 10, 14, 12, 1))
	right.add_child(chat_card)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	chat_card.add_child(cv)

	var ch := Label.new()
	ch.text = "💬 Message %s" % str(car.get("seller_handle", "Seller"))
	ch.add_theme_font_size_override("font_size", 15)
	ch.add_theme_color_override("font_color", Color("#050505"))
	cv.add_child(ch)

	var chat_scroll := ScrollContainer.new()
	chat_scroll.custom_minimum_size = Vector2(0, 210)
	chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cv.add_child(chat_scroll)

	var bubble_list := VBoxContainer.new()
	bubble_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bubble_list.add_theme_constant_override("separation", 6)
	chat_scroll.add_child(bubble_list)

	var refresh_chat := func():
		for old in bubble_list.get_children():
			bubble_list.remove_child(old)
			old.queue_free()
		var thread: Array = _fb_chat_threads[cid]
		for m in thread:
			var is_me: bool = (str(m["sender"]) == "me")
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_END if is_me else BoxContainer.ALIGNMENT_BEGIN
			var b := PanelContainer.new()
			b.add_theme_stylebox_override("panel", _make_box(
				Color("#1877F2") if is_me else Color("#E4E6EB"),
				Color("#1877F2") if is_me else Color("#E4E6EB"),
				12, 10, 6, 0
			))
			var bl := Label.new()
			bl.text = str(m["text"])
			bl.autowrap_mode = TextServer.AUTOWRAP_WORD
			bl.custom_minimum_size = Vector2(0, 0)
			if bl.text.length() > 36:
				bl.custom_minimum_size = Vector2(240, 0)
			bl.add_theme_font_size_override("font_size", 12)
			bl.add_theme_color_override("font_color", Color.WHITE if is_me else Color("#050505"))
			b.add_child(bl)
			row.add_child(b)
			bubble_list.add_child(row)

	refresh_chat.call()

	var quick := Button.new()
	quick.text = "Send: \"Hi, is this still available?\""
	_style_web_button(quick, Color("#E7F3FF"), Color("#D0E6FF"), Color("#1877F2"), 16, 10, 6)
	quick.pressed.connect(func():
		var replies := [
			"YES IT IS STILL AVAILABLE. READ THE AD!!",
			"Yeah mate, got 4 people coming later unless u bring cash today.",
			"Yes. No swaps for a PlayStation or a broken pitbike.",
			"Still here pal, make me a sensible offer and it's yours.",
		]
		_fb_chat_threads[cid].append({"sender": "me", "text": "Hi, is this still available?"})
		_fb_chat_threads[cid].append({"sender": "seller", "text": replies[randi() % replies.size()]})
		Global.play_sound("chime", 0.05, 1.05)
		refresh_chat.call()
	)
	cv.add_child(quick)

	var offer_row := HBoxContainer.new()
	offer_row.add_theme_constant_override("separation", 6)
	var offer_in := LineEdit.new()
	offer_in.placeholder_text = "Type offer (£)..."
	offer_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	offer_in.editable = has_space and not bool(car.get("insulted", false))
	_style_light_input(offer_in, 16)
	offer_row.add_child(offer_in)
	var send_btn := Button.new()
	send_btn.text = "Send"
	send_btn.disabled = (not has_space) or bool(car.get("insulted", false))
	_style_web_button(send_btn, Color("#1877F2"), Color("#1462C9"), Color.WHITE, 16, 14, 6)
	send_btn.pressed.connect(func():
		var txt := offer_in.text.strip_edges()
		if txt == "":
			return
		_fb_chat_threads[cid].append({"sender": "me", "text": "Would you take £%s cash today?" % txt})
		var reply := _attempt_offer(car, txt)
		_fb_chat_threads[cid].append({"sender": "seller", "text": reply})
		offer_in.text = ""
		p_lbl.text = _format_money(float(car.get("current_asking", car["price"])))
		send_btn.disabled = bool(car.get("insulted", false))
		offer_in.editable = not bool(car.get("insulted", false))
		refresh_chat.call()
	)
	offer_row.add_child(send_btn)
	cv.add_child(offer_row)

# ------------------------------------------------------------------------------
# TraderMail Two-Pane Email Client
# ------------------------------------------------------------------------------
func _build_tradermail_view() -> void:
	var margin := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + s, 22)
	page_content.add_child(margin)

	if Global.messages.is_empty():
		var empty_card := PanelContainer.new()
		empty_card.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#CBD5E1"), 10, 28, 36, 1))
		var lbl := Label.new()
		lbl.text = "📭 Your TraderMail inbox is empty. Restore and list a car to start receiving buyer offers!"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", Color("#475569"))
		empty_card.add_child(lbl)
		margin.add_child(empty_card)
		return

	for msg in Global.messages:
		msg["read"] = true
	Global.save_game()
	_update_tab_styles()

	selected_msg_index = clampi(selected_msg_index, 0, Global.messages.size() - 1)

	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 14)
	margin.add_child(split)

	# Left inbox list
	var list_panel := PanelContainer.new()
	list_panel.custom_minimum_size = Vector2(340, 460)
	list_panel.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#CBD5E1"), 10, 10, 10, 1))
	split.add_child(list_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	list_panel.add_child(lv)

	var lh := Label.new()
	lh.text = "Inbox (%d)" % Global.messages.size()
	lh.add_theme_font_size_override("font_size", 14)
	lh.add_theme_color_override("font_color", Color("#1E3A5F"))
	lv.add_child(lh)

	for i in range(Global.messages.size()):
		var msg: Dictionary = Global.messages[i]
		var is_sel := (i == selected_msg_index)
		var row_btn := Button.new()
		row_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row_btn.focus_mode = Control.FOCUS_NONE
		row_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var amt := float(msg.get("amount", 0.0))
		row_btn.text = "%s\nRE: %s\n%s" % [
			str(msg.get("name", "Buyer")),
			str(msg.get("car_name", "Listing")),
			"Offer: " + _format_money(amt) if amt > 0.0 else "General inquiry",
		]
		row_btn.add_theme_font_size_override("font_size", 12)
		row_btn.add_theme_color_override("font_color", Color("#0F172A"))
		row_btn.add_theme_stylebox_override("normal", _make_box(Color("#EFF6FF") if is_sel else Color("#FFFFFF"), Color("#2563EB") if is_sel else Color("#E2E8F0"), 8, 12, 10, 2 if is_sel else 1))
		row_btn.add_theme_stylebox_override("hover", _make_box(Color("#EFF6FF"), Color("#93C5FD"), 8, 12, 10, 1))
		row_btn.pressed.connect(func():
			selected_msg_index = i
			_render_current_route()
		)
		lv.add_child(row_btn)

	# Right reading pane
	var msg: Dictionary = Global.messages[selected_msg_index]
	var pane := PanelContainer.new()
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pane.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#CBD5E1"), 10, 22, 20, 1))
	split.add_child(pane)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	pane.add_child(rv)

	var subj := Label.new()
	subj.text = "RE: %s" % str(msg["car_name"])
	subj.add_theme_font_size_override("font_size", 21)
	subj.add_theme_color_override("font_color", Color("#1E3A5F"))
	rv.add_child(subj)

	var headers := Label.new()
	headers.text = "From: %s  <buyer@tradermail.co.uk>\nTo: You  <dealer@garage.local>" % str(msg["name"])
	headers.add_theme_font_size_override("font_size", 12)
	headers.add_theme_color_override("font_color", Color("#64748B"))
	rv.add_child(headers)

	rv.add_child(HSeparator.new())

	var body := Label.new()
	body.text = "\"%s\"" % str(msg["message"])
	body.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_theme_font_size_override("font_size", 15)
	body.add_theme_color_override("font_color", Color("#1F2937"))
	rv.add_child(body)

	var listed: Dictionary = {}
	for lc in Global.listed_cars:
		if lc["id"] == msg["car_id"]:
			listed = lc
			break
	if not listed.is_empty():
		var spent := float(listed.get("purchase_price", 0.0)) + float(listed.get("money_spent", 0.0))
		var asking := float(listed.get("asking_price", 0.0))
		var summary := PanelContainer.new()
		summary.add_theme_stylebox_override("panel", _make_box(Color("#F8FAFC"), Color("#E2E8F0"), 8, 14, 10, 1))
		var sl := Label.new()
		sl.text = "Your asking: %s   |   Total invested: %s" % [_format_money(asking), _format_money(spent)]
		if float(msg["amount"]) > 0.0:
			var profit := float(msg["amount"]) - spent
			sl.text += "   |   Net profit at offer: %s" % _format_money(profit)
			sl.add_theme_color_override("font_color", Color("#15803D") if profit >= 0.0 else Color("#DC2626"))
		else:
			sl.add_theme_color_override("font_color", Color("#475569"))
		summary.add_child(sl)
		rv.add_child(summary)

	var btn_hbox := HBoxContainer.new()
	btn_hbox.add_theme_constant_override("separation", 10)
	if float(msg["amount"]) > 0.0:
		var accept_btn := Button.new()
		accept_btn.text = "Accept Offer (%s)" % _format_money(float(msg["amount"]))
		_style_web_button(accept_btn, Color("#16A34A"), Color("#15803D"), Color.WHITE, 7)
		accept_btn.pressed.connect(func():
			if Global.accept_offer(msg):
				selected_msg_index = 0
				_render_current_route()
		)
		btn_hbox.add_child(accept_btn)

		if not bool(msg.get("countered", false)):
			var counter_input := LineEdit.new()
			counter_input.text = str(int(msg["amount"]) + 150)
			counter_input.placeholder_text = "£"
			counter_input.custom_minimum_size = Vector2(100, 0)
			_style_light_input(counter_input)
			btn_hbox.add_child(counter_input)

			var counter_btn := Button.new()
			counter_btn.text = "Counter Offer"
			_style_web_button(counter_btn, Color("#0284C7"), Color("#0369A1"), Color.WHITE, 7)
			counter_btn.pressed.connect(func():
				var raw := counter_input.text.strip_edges()
				if raw.is_valid_float() or raw.is_valid_int():
					var res := Global.counter_offer(msg, raw.to_float())
					Global.show_save_popup(str(res.get("message", "")))
					_render_current_route()
			)
			btn_hbox.add_child(counter_btn)

		var decline_btn := Button.new()
		decline_btn.text = "Decline"
		_style_web_button(decline_btn, Color("#E2E8F0"), Color("#CBD5E1"), Color("#1E293B"), 7)
		decline_btn.pressed.connect(func():
			if Global.decline_offer(msg):
				selected_msg_index = 0
				_render_current_route()
		)
		btn_hbox.add_child(decline_btn)
	else:
		var ignore_btn := Button.new()
		ignore_btn.text = "Archive / Ignore"
		_style_web_button(ignore_btn, Color("#E2E8F0"), Color("#CBD5E1"), Color("#1E293B"), 7)
		ignore_btn.pressed.connect(func():
			if Global.decline_offer(msg):
				selected_msg_index = 0
				_render_current_route()
		)
		btn_hbox.add_child(ignore_btn)
	rv.add_child(btn_hbox)

# ------------------------------------------------------------------------------
# Satirical Website Footer
# ------------------------------------------------------------------------------
func _append_site_footer(site_id: String) -> void:
	var footer := PanelContainer.new()
	footer.add_theme_stylebox_override("panel", _make_box(Color("#E9EDF2"), Color("#DCE3EC"), 0, 26, 14, 1))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	var brand_copy := {
		"autobarter": "© AutoBarter Ltd  •  Not affiliated with common sense  •  Help & Excuses  •  Cookie Policy (We ate them)",
		"ebanger": "© eBanger Motors  •  Buyer Protection (Thoughts & Prayers)  •  Terms of Regret  •  Seller Fees",
		"facebarge": "FaceBarge ©  •  Privacy (Lol)  •  Community Standards  •  Why is everyone asking 'still available?'",
		"inbox": "TraderMail ©  •  Encrypted with pure optimism  •  Report Lowballers",
	}
	var lbl := Label.new()
	lbl.text = str(brand_copy.get(site_id, ""))
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color("#64748B"))
	h.add_child(lbl)
	footer.add_child(h)
	page_content.add_child(footer)

# ------------------------------------------------------------------------------
# Inspection, Negotiation & Purchase Logic
# ------------------------------------------------------------------------------
func _build_inspection_report(car: Dictionary) -> String:
	var parts: Dictionary = car.get("parts", {})
	var est_parts := 0.0
	var sample_fault := "None"
	for p_name in parts.keys():
		if sample_fault == "None":
			sample_fault = str(p_name).replace("_", " ").capitalize()
		est_parts += Global.get_discounted_part_cost(float(parts[p_name].get("cost", 0.0)))
	var fluid_issues := 0
	for f_name in car.get("fluids", {}).keys():
		var fd: Dictionary = car["fluids"][f_name]
		if float(fd.get("cleanliness", 1.0)) < 0.5 or float(fd.get("level", 1.0)) < 0.8:
			fluid_issues += 1
	var low_est := int(snappedf(est_parts * 0.85, 10.0))
	var high_est := int(snappedf(est_parts * 1.15, 10.0))
	var honesty := "⚠ SHADY SELLER: Bigger repairs than described!" if bool(car.get("is_shady", false)) else "✓ Description looks honest."
	var trend_mult := Global.get_trend_multiplier(car)
	var clean_val := int(float(car.get("base_resale_value", car.get("resale_value", 0.0))) * trend_mult)
	return "• Faults found: %d (includes %s)\n• Est. parts cost: £%d–£%d  |  Fluid issues: %d\n• %s\n• Est. restored market value (with trend): £%d" % [
		parts.size(), sample_fault, low_est, high_est, fluid_issues, honesty, clean_val
	]

func _attempt_offer(car: Dictionary, raw_text: String) -> String:
	if not Global.has_empty_bay() or bool(car.get("insulted", false)):
		return "Cannot make an offer right now."
	var offer_text := raw_text.strip_edges()
	if not offer_text.is_valid_float() and not offer_text.is_valid_int():
		return "Please enter a valid number."
	var offer_val := offer_text.to_float()
	if offer_val > Global.player_money:
		return "You don't have enough funds for that offer."

	var current_price := float(car["current_asking"])
	var handle := str(car.get("seller_handle", "Seller"))
	if offer_val >= current_price:
		_process_purchase(car, offer_val)
		return "%s: \"Deal!\"" % handle

	var bottom_line := float(car["lowest_acceptable"])
	if offer_val >= bottom_line:
		_process_purchase(car, offer_val)
		return "%s: \"Yeah go on then, I'll take £%d. Deal.\"" % [handle, int(offer_val)]
	elif offer_val >= bottom_line * 0.9:
		var counter := snappedf((offer_val + current_price) / 2.0, 10.0)
		car["current_asking"] = counter
		Global.play_sound("chime", 0.04, 1.0)
		return "%s: \"Can't go that low mate. Meet me at £%d?\"" % [handle, int(counter)]
	else:
		car["insulted"] = true
		Global.play_sound("error", 0.08, 0.95)
		return "%s: \"Is this a joke? Blocked. Don't waste my time.\"" % handle

func _process_purchase(car: Dictionary, amount: float) -> void:
	if Global.player_money >= amount and Global.has_empty_bay():
		Global.player_money -= amount
		Global.play_sound("buy")
		var purchased_car: Dictionary = car.duplicate(true)
		purchased_car.erase("_hero_photo_tex")
		purchased_car.erase("saved")
		purchased_car["purchase_price"] = amount
		purchased_car["money_spent"] = 0.0
		Global.add_car_to_garage(purchased_car)

		for i in range(Global.market_cars.size()):
			if Global.market_cars[i]["id"] == car["id"]:
				Global.market_cars.remove_at(i)
				break

		Global.return_to_workshop_from_market = false
		Global.save_game()
		get_tree().change_scene_to_file(ScenePaths.GARAGE_HUB)
