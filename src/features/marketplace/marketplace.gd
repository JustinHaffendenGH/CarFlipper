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
		"url": "https://www.autobarter.co.uk/cars/used-slightly-broken",
		"bg": Color("#F3F5F8"),
		"accent": Color("#D61F3C"),
		"accent_dark": Color("#B91C1C"),
	},
	"ebanger": {
		"tab": "🟡 eBanger Motors",
		"url": "https://www.ebanger.co.uk/motors/spares-or-repairs?sort=ending_soon",
		"bg": Color("#F8F9FA"),
		"accent": Color("#0064D2"),
		"accent_dark": Color("#004EA6"),
	},
	"facebarge": {
		"tab": "🔵 FaceBarge Marketplace",
		"url": "https://www.facebarge.com/marketplace/vehicles/near-you",
		"bg": Color("#F0F2F5"),
		"accent": Color("#1877F2"),
		"accent_dark": Color("#1462C9"),
	},
	"inbox": {
		"tab": "✉️ TraderMail",
		"url": "https://mail.tradermail.co.uk/inbox/buyer-offers",
		"bg": Color("#EFF2F6"),
		"accent": Color("#1E3A5F"),
		"accent_dark": Color("#152944"),
	},
}

var active_site: String = "autobarter"
var selected_car: Dictionary = {}
var listing_cards: Array = []
var photo_service: Node = null
var _modal_photos: Array = []
var _modal_photo_idx: int = 0
var _modal_photo_prev_btn: Button = null
var _modal_photo_next_btn: Button = null
var _modal_photo_caption: Label = null
var _modal_photo_counter: Label = null
var _modal_thumb_strip: HBoxContainer = null

# Browser chrome UI
var tab_buttons: Dictionary = {}
var url_label: Label = null
var balance_label: Label = null
var trend_pill_label: Label = null

# Page body UI
var page_bg: ColorRect = null
var site_header_panel: PanelContainer = null
var site_header_box: VBoxContainer = null
var filter_panel: PanelContainer = null
var filter_search: LineEdit = null
var filter_make: OptionButton = null
var filter_fuel: OptionButton = null
var filter_location: OptionButton = null
var filter_max_price: LineEdit = null
var filter_sort: OptionButton = null
var filter_affordable: CheckBox = null
var results_label: Label = null
var page_scroll: ScrollContainer = null
var list_container: VBoxContainer = null
var grid_container: GridContainer = null
var inbox_container: VBoxContainer = null

# Detail modal UI
var modal_backdrop: ColorRect = null
var modal_panel: PanelContainer = null
var modal_header_bar: PanelContainer = null
var modal_site_badge: Label = null
var modal_thumb: TextureRect = null
var modal_title: Label = null
var modal_meta: Label = null
var modal_price: Label = null
var modal_seller: Label = null
var modal_notes: Label = null
var inspect_btn: Button = null
var inspection_report_panel: PanelContainer = null
var inspection_report_label: Label = null
var fb_quick_btn: Button = null
var offer_input: LineEdit = null
var make_offer_btn: Button = null
var seller_feedback: Label = null
var buy_button: Button = null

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

func _style_web_button(btn: Button, bg: Color, hover_bg: Color, fg: Color = Color.WHITE, radius: int = 7) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color(0.60, 0.64, 0.70))
	btn.add_theme_stylebox_override("normal", _make_box(bg, bg, radius, 14, 8, 0))
	btn.add_theme_stylebox_override("hover", _make_box(hover_bg, hover_bg, radius, 14, 8, 0))
	btn.add_theme_stylebox_override("pressed", _make_box(bg.darkened(0.16), bg.darkened(0.16), radius, 14, 8, 0))
	btn.add_theme_stylebox_override("disabled", _make_box(Color("#CBD5E1"), Color("#CBD5E1"), radius, 14, 8, 0))

func _style_light_input(le: LineEdit) -> void:
	le.add_theme_color_override("font_color", Color("#111827"))
	le.add_theme_color_override("font_placeholder_color", Color("#6B7280"))
	le.add_theme_color_override("caret_color", Color("#111827"))
	le.add_theme_stylebox_override("normal", _make_box(Color("#FFFFFF"), Color("#CBD5E1"), 6, 10, 6, 1))
	le.add_theme_stylebox_override("focus", _make_box(Color("#FFFFFF"), Color("#2563EB"), 6, 10, 6, 2))

func _style_light_option(opt: OptionButton) -> void:
	opt.focus_mode = Control.FOCUS_NONE
	opt.add_theme_color_override("font_color", Color("#111827"))
	opt.add_theme_color_override("font_hover_color", Color("#111827"))
	opt.add_theme_color_override("font_pressed_color", Color("#111827"))
	opt.add_theme_stylebox_override("normal", _make_box(Color("#FFFFFF"), Color("#CBD5E1"), 6, 10, 6, 1))
	opt.add_theme_stylebox_override("hover", _make_box(Color("#F1F5F9"), Color("#94A3B8"), 6, 10, 6, 1))
	opt.add_theme_stylebox_override("pressed", _make_box(Color("#E2E8F0"), Color("#64748B"), 6, 10, 6, 1))

func _ready() -> void:
	# Hide legacy scene children and build the full satirical browser cleanly
	for child in get_children():
		if child is CanvasItem:
			(child as CanvasItem).visible = false

	_build_browser_ui()
	_build_detail_modal()
	photo_service = MarketPhotoServiceScript.new()
	add_child(photo_service)
	photo_service.photo_set_ready.connect(_on_photo_set_ready)
	_ensure_market_populated()
	_update_balance_label()
	_switch_site("autobarter")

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

	# Traffic light window dots for desktop browser feel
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
		tb.pressed.connect(_switch_site.bind(site_id))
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
	addr_hbox.add_theme_constant_override("separation", 10)
	addr_panel.add_child(addr_hbox)

	var nav_lbl := Label.new()
	nav_lbl.text = "◀  ▶"
	nav_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	addr_hbox.add_child(nav_lbl)

	var refresh_btn := Button.new()
	refresh_btn.text = "⟳"
	refresh_btn.custom_minimum_size = Vector2(32, 28)
	UITheme.style_button(refresh_btn, "ghost", 6, 8, 4)
	refresh_btn.pressed.connect(func():
		_ensure_market_populated()
		_render_active_site()
		Global.show_save_popup("Refreshed page!")
	)
	addr_hbox.add_child(refresh_btn)

	var url_box := PanelContainer.new()
	url_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	url_box.add_theme_stylebox_override("panel", UITheme.box(UITheme.INPUT_BG, UITheme.BORDER, 14, 1, 14, 5))
	addr_hbox.add_child(url_box)

	url_label = Label.new()
	url_label.add_theme_font_size_override("font_size", 13)
	url_label.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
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

	# Branded website header
	site_header_panel = PanelContainer.new()
	page_vbox.add_child(site_header_panel)
	site_header_box = VBoxContainer.new()
	site_header_box.add_theme_constant_override("separation", 4)
	site_header_panel.add_child(site_header_box)

	# Filter & Search bar
	_build_filter_bar(page_vbox)

	# Scrollable content area
	page_scroll = ScrollContainer.new()
	page_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page_vbox.add_child(page_scroll)

	var content_margin := MarginContainer.new()
	content_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_margin.add_theme_constant_override("margin_left", 24)
	content_margin.add_theme_constant_override("margin_right", 24)
	content_margin.add_theme_constant_override("margin_top", 16)
	content_margin.add_theme_constant_override("margin_bottom", 24)
	page_scroll.add_child(content_margin)

	var content_stack := VBoxContainer.new()
	content_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_stack.add_theme_constant_override("separation", 14)
	content_margin.add_child(content_stack)

	list_container = VBoxContainer.new()
	list_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_container.add_theme_constant_override("separation", 12)
	content_stack.add_child(list_container)

	grid_container = GridContainer.new()
	grid_container.columns = 3
	grid_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_container.add_theme_constant_override("h_separation", 14)
	grid_container.add_theme_constant_override("v_separation", 14)
	grid_container.visible = false
	content_stack.add_child(grid_container)

	inbox_container = VBoxContainer.new()
	inbox_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inbox_container.add_theme_constant_override("separation", 12)
	inbox_container.visible = false
	content_stack.add_child(inbox_container)

func _build_filter_bar(parent: VBoxContainer) -> void:
	filter_panel = PanelContainer.new()
	filter_panel.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#E2E8F0"), 0, 20, 10, 1))
	parent.add_child(filter_panel)

	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 8)
	filter_panel.add_child(fv)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 10)
	fv.add_child(row1)

	filter_search = LineEdit.new()
	filter_search.placeholder_text = "Search make, model, keyword..."
	filter_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_light_input(filter_search)
	filter_search.text_changed.connect(func(_t): apply_filters())
	row1.add_child(filter_search)

	filter_make = OptionButton.new()
	_style_light_option(filter_make)
	filter_make.item_selected.connect(func(_i): apply_filters())
	row1.add_child(_light_labeled("Make", filter_make))

	filter_fuel = OptionButton.new()
	for f in [ANY, "Petrol/Diesel", "Electric"]:
		filter_fuel.add_item(f)
	_style_light_option(filter_fuel)
	filter_fuel.item_selected.connect(func(_i): apply_filters())
	row1.add_child(_light_labeled("Fuel", filter_fuel))

	filter_location = OptionButton.new()
	filter_location.add_item(ANY)
	for l in Global.LOCATIONS:
		filter_location.add_item(l)
	_style_light_option(filter_location)
	filter_location.item_selected.connect(func(_i): apply_filters())
	row1.add_child(_light_labeled("Town", filter_location))

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	fv.add_child(row2)

	filter_max_price = LineEdit.new()
	filter_max_price.placeholder_text = "Max £"
	filter_max_price.custom_minimum_size = Vector2(105, 0)
	_style_light_input(filter_max_price)
	filter_max_price.text_changed.connect(func(_t): apply_filters())
	row2.add_child(filter_max_price)

	filter_sort = OptionButton.new()
	for s in ["Featured", "Price: Low to High", "Price: High to Low", "Year: Newest", "Year: Oldest", "Mileage: Lowest"]:
		filter_sort.add_item(s)
	_style_light_option(filter_sort)
	filter_sort.item_selected.connect(func(_i): apply_filters())
	row2.add_child(_light_labeled("Sort", filter_sort))

	filter_affordable = CheckBox.new()
	filter_affordable.text = "Affordable only"
	filter_affordable.focus_mode = Control.FOCUS_NONE
	filter_affordable.add_theme_stylebox_override("normal", _make_box(Color("#FFFFFF"), Color("#CBD5E1"), 6, 8, 5, 1))
	filter_affordable.add_theme_stylebox_override("hover", _make_box(Color("#F1F5F9"), Color("#94A3B8"), 6, 8, 5, 1))
	filter_affordable.add_theme_stylebox_override("pressed", _make_box(Color("#EFF6FF"), Color("#2563EB"), 6, 8, 5, 1))
	filter_affordable.add_theme_stylebox_override("hover_pressed", _make_box(Color("#DBEAFE"), Color("#2563EB"), 6, 8, 5, 1))
	filter_affordable.add_theme_color_override("font_color", Color("#1F2937"))
	filter_affordable.add_theme_color_override("font_hover_color", Color("#111827"))
	filter_affordable.add_theme_color_override("font_pressed_color", Color("#1D4ED8"))
	filter_affordable.add_theme_color_override("font_hover_pressed_color", Color("#1E40AF"))
	filter_affordable.toggled.connect(func(_b): apply_filters())
	row2.add_child(filter_affordable)

	var reset := Button.new()
	reset.text = "Reset"
	_style_web_button(reset, Color("#E2E8F0"), Color("#CBD5E1"), Color("#1E293B"), 6)
	reset.pressed.connect(_reset_filters)
	row2.add_child(reset)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(sp)

	results_label = Label.new()
	results_label.add_theme_font_size_override("font_size", 13)
	results_label.add_theme_color_override("font_color", Color("#475569"))
	row2.add_child(results_label)

func _light_labeled(text: String, ctrl: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	var l := Label.new()
	l.text = text + ":"
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color("#334155"))
	h.add_child(l)
	h.add_child(ctrl)
	return h

func _build_site_header(site_id: String) -> void:
	for c in site_header_box.get_children():
		site_header_box.remove_child(c)
		c.queue_free()

	if site_id == "autobarter":
		site_header_panel.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#E2E8F0"), 0, 22, 12, 1))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		site_header_box.add_child(row)

		var badge := PanelContainer.new()
		badge.add_theme_stylebox_override("panel", _make_box(Color("#D61F3C"), Color("#D61F3C"), 6, 10, 4, 0))
		var bl := Label.new()
		bl.text = "AUTO"
		bl.add_theme_font_size_override("font_size", 20)
		bl.add_theme_color_override("font_color", Color.WHITE)
		badge.add_child(bl)
		row.add_child(badge)

		var brand := Label.new()
		brand.text = "BARTER"
		brand.add_theme_font_size_override("font_size", 22)
		brand.add_theme_color_override("font_color", Color("#0F172A"))
		row.add_child(brand)

		var tag := Label.new()
		tag.text = "  •  Britain's #1 Place to Overpay for Someone Else's Project"
		tag.add_theme_font_size_override("font_size", 13)
		tag.add_theme_color_override("font_color", Color("#64748B"))
		row.add_child(tag)

		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sp)

		var fake_nav := Label.new()
		fake_nav.text = "Used Cars   |   Slightly Broken   |   49.9% APR Finance   |   Part-Ex Your Shed"
		fake_nav.add_theme_font_size_override("font_size", 12)
		fake_nav.add_theme_color_override("font_color", Color("#475569"))
		row.add_child(fake_nav)

	elif site_id == "ebanger":
		site_header_panel.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#E5E7EB"), 0, 22, 12, 1))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		site_header_box.add_child(row)

		for pair in [["e", "#E53238"], ["B", "#0064D2"], ["a", "#F5AF02"], ["n", "#86B817"], ["ger", "#E53238"]]:
			var ch := Label.new()
			ch.text = pair[0]
			ch.add_theme_font_size_override("font_size", 26)
			ch.add_theme_color_override("font_color", Color(pair[1]))
			row.add_child(ch)

		var sub := Label.new()
		sub.text = "  Motors  —  Buy It Now, Regret It Later  •  🔨 Salvage & No-Reserve Lots"
		sub.add_theme_font_size_override("font_size", 13)
		sub.add_theme_color_override("font_color", Color("#4B5563"))
		row.add_child(sub)

		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sp)

		var promo := PanelContainer.new()
		promo.add_theme_stylebox_override("panel", _make_box(Color("#FEF3C7"), Color("#F59E0B"), 6, 10, 4, 1))
		var pl := Label.new()
		pl.text = "⚠️ Sold As Seen • Bring Jump Leads"
		pl.add_theme_font_size_override("font_size", 12)
		pl.add_theme_color_override("font_color", Color("#92400E"))
		promo.add_child(pl)
		row.add_child(promo)

	elif site_id == "facebarge":
		site_header_panel.add_theme_stylebox_override("panel", _make_box(Color("#1877F2"), Color("#1565C0"), 0, 22, 12, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		site_header_box.add_child(row)

		var brand := Label.new()
		brand.text = "facebarge"
		brand.add_theme_font_size_override("font_size", 25)
		brand.add_theme_color_override("font_color", Color.WHITE)
		row.add_child(brand)

		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", _make_box(Color(1, 1, 1, 0.18), Color(1, 1, 1, 0.25), 14, 12, 4, 1))
		var pl := Label.new()
		pl.text = "🛒 Marketplace • Vehicles Near You"
		pl.add_theme_font_size_override("font_size", 13)
		pl.add_theme_color_override("font_color", Color.WHITE)
		pill.add_child(pl)
		row.add_child(pill)

		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sp)

		var tagline := Label.new()
		tagline.text = "\"NO TYRE KICKERS • I KNOW WHAT I HAVE • CASH TONIGHT\""
		tagline.add_theme_font_size_override("font_size", 12)
		tagline.add_theme_color_override("font_color", Color("#DBEAFE"))
		row.add_child(tagline)

	else: # inbox
		site_header_panel.add_theme_stylebox_override("panel", _make_box(Color("#1E3A5F"), Color("#152944"), 0, 22, 12, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		site_header_box.add_child(row)

		var brand := Label.new()
		brand.text = "✉️ TraderMail"
		brand.add_theme_font_size_override("font_size", 22)
		brand.add_theme_color_override("font_color", Color.WHITE)
		row.add_child(brand)

		var sub := Label.new()
		sub.text = "Buyer Offers & Counter-Offer Inbox for Your Listed Cars"
		sub.add_theme_font_size_override("font_size", 13)
		sub.add_theme_color_override("font_color", Color("#BFDBFE"))
		row.add_child(sub)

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

func _switch_site(site_id: String) -> void:
	active_site = site_id
	url_label.text = "🔒  " + str(SITE_INFO[site_id]["url"])
	page_bg.color = SITE_INFO[site_id]["bg"]
	_build_site_header(site_id)
	_render_active_site()
	_update_tab_styles()

func _render_active_site() -> void:
	if active_site == "inbox":
		filter_panel.visible = false
		list_container.visible = false
		grid_container.visible = false
		inbox_container.visible = true
		_populate_messages()
	else:
		filter_panel.visible = true
		inbox_container.visible = false
		list_container.visible = (active_site != "facebarge")
		grid_container.visible = (active_site == "facebarge")
		_populate_site_listings()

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
	if not selected_car.is_empty() and modal_backdrop.visible:
		if MarketPhotoServiceScript.supports_3d_photos(selected_car) and MarketPhotoServiceScript.get_cache_key(selected_car) == cache_key:
			_modal_photos = textures.duplicate()
			_modal_photo_idx = clampi(_modal_photo_idx, 0, _modal_photos.size() - 1)
			_refresh_modal_gallery()

func _populate_site_listings() -> void:
	for c in list_container.get_children():
		list_container.remove_child(c)
		c.queue_free()
	for c in grid_container.get_children():
		grid_container.remove_child(c)
		c.queue_free()
	listing_cards.clear()

	var target_parent: Control = grid_container if active_site == "facebarge" else list_container
	for car in Global.market_cars:
		if str(car.get("site", "autobarter")) != active_site:
			continue
		if MarketPhotoServiceScript.supports_3d_photos(car):
			var cached: Array = photo_service.get_cached_photos(car)
			if not cached.is_empty():
				car["_hero_photo_tex"] = cached[0]
			else:
				photo_service.request_photos(car)
		var card := LISTING_CARD_SCENE.instantiate()
		target_parent.add_child(card)
		card.setup(car)
		card.set_meta("car", car)
		card.listing_selected.connect(_on_listing_opened)
		listing_cards.append(card)

	_refresh_make_options()
	apply_filters()

func _car_make(car: Dictionary) -> String:
	var m := str(car.get("make", "")).strip_edges()
	if m != "":
		return m
	var model := str(car.get("model", "")).strip_edges()
	if model != "":
		return model
	for t in Global.CAR_TEMPLATES:
		var t_make := str(t.get("make", "")).strip_edges()
		if t_make != "" and car.get("name", "").contains(t_make):
			return t_make
	return "Other"

func _car_fuel(car: Dictionary) -> String:
	if car.has("fuel"):
		return car["fuel"]
	return "ice"

func _car_year(car: Dictionary) -> int:
	if car.has("year"):
		return int(car["year"])
	return int(car.get("name", "0").get_slice(" ", 0))

func _refresh_make_options() -> void:
	var prev := filter_make.get_item_text(filter_make.selected) if filter_make.item_count > 0 else ANY
	filter_make.clear()
	filter_make.add_item(ANY)
	var makes := {}
	for card in listing_cards:
		if is_instance_valid(card):
			makes[_car_make(card.get_meta("car"))] = true
	var sorted_makes := makes.keys()
	sorted_makes.sort()
	for m in sorted_makes:
		filter_make.add_item(str(m))
	for i in range(filter_make.item_count):
		if filter_make.get_item_text(i) == prev:
			filter_make.select(i)
			break

func _reset_filters() -> void:
	filter_search.text = ""
	filter_make.select(0)
	filter_fuel.select(0)
	filter_location.select(0)
	filter_max_price.text = ""
	filter_sort.select(0)
	filter_affordable.button_pressed = false
	apply_filters()

func apply_filters() -> void:
	var make_sel := filter_make.get_item_text(filter_make.selected) if filter_make.item_count > 0 else ANY
	var fuel_idx := filter_fuel.selected
	var loc_sel := filter_location.get_item_text(filter_location.selected) if filter_location.item_count > 0 else ANY
	var query := filter_search.text.strip_edges().to_lower()
	var max_price := INF
	if filter_max_price.text.strip_edges().is_valid_float():
		max_price = filter_max_price.text.strip_edges().to_float()
	var affordable_only := filter_affordable.button_pressed

	var entries := []
	for card in listing_cards:
		if not is_instance_valid(card):
			continue
		var car: Dictionary = card.get_meta("car")
		var price := float(car.get("current_asking", car["price"]))
		var ok := true
		if make_sel != ANY and _car_make(car) != make_sel:
			ok = false
		if fuel_idx == 1 and _car_fuel(car) != "ice":
			ok = false
		if fuel_idx == 2 and _car_fuel(car) != "ev":
			ok = false
		if loc_sel != ANY and str(car.get("location", "")) != loc_sel:
			ok = false
		if price > max_price:
			ok = false
		if affordable_only and price > Global.player_money:
			ok = false
		if query != "" and not (str(car.get("title", "")).to_lower().contains(query) or str(car.get("seller_notes", "")).to_lower().contains(query)):
			ok = false
		card.visible = ok
		if ok:
			entries.append(card)

	match filter_sort.selected:
		1: entries.sort_custom(func(a, b): return a.get_meta("car")["price"] < b.get_meta("car")["price"])
		2: entries.sort_custom(func(a, b): return a.get_meta("car")["price"] > b.get_meta("car")["price"])
		3: entries.sort_custom(func(a, b): return _car_year(a.get_meta("car")) > _car_year(b.get_meta("car")))
		4: entries.sort_custom(func(a, b): return _car_year(a.get_meta("car")) < _car_year(b.get_meta("car")))
		5: entries.sort_custom(func(a, b): return a.get_meta("car")["mileage"] < b.get_meta("car")["mileage"])

	var target_parent: Control = grid_container if active_site == "facebarge" else list_container
	var pos := 0
	for card in entries:
		target_parent.move_child(card, pos)
		pos += 1
	results_label.text = "Showing %d of %d vehicles" % [entries.size(), listing_cards.size()]

func _update_balance_label() -> void:
	var notif_str := ""
	if Global.unread_deliveries > 0:
		notif_str = " • 📦 " + str(Global.unread_deliveries)
	balance_label.text = "£%d  •  Bays %d/%d  •  ⭐ %.1f%s  " % [
		int(Global.player_money),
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
# TraderMail (Offers Inbox)
# ------------------------------------------------------------------------------
func _populate_messages() -> void:
	for child in inbox_container.get_children():
		inbox_container.remove_child(child)
		child.queue_free()

	if Global.messages.is_empty():
		var empty_card := PanelContainer.new()
		empty_card.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#CBD5E1"), 10, 24, 24, 1))
		var lbl := Label.new()
		lbl.text = "📭 Your TraderMail inbox is empty. Restore and list a car to start receiving buyer offers!"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", Color("#475569"))
		empty_card.add_child(lbl)
		inbox_container.add_child(empty_card)
		return

	for msg in Global.messages:
		msg["read"] = true
	Global.save_game()
	_update_tab_styles()

	for msg in Global.messages:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#CBD5E1"), 10, 18, 14, 1))
		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 8)
		panel.add_child(vbox)

		var title := Label.new()
		title.text = "RE: %s  —  From: %s" % [str(msg["car_name"]), str(msg["name"])]
		title.add_theme_font_size_override("font_size", 16)
		title.add_theme_color_override("font_color", Color("#1E3A5F"))
		vbox.add_child(title)

		var body := Label.new()
		body.text = "\"%s\"" % str(msg["message"])
		body.autowrap_mode = TextServer.AUTOWRAP_WORD
		body.add_theme_font_size_override("font_size", 14)
		body.add_theme_color_override("font_color", Color("#1F2937"))
		vbox.add_child(body)

		var listed: Dictionary = {}
		for lc in Global.listed_cars:
			if lc["id"] == msg["car_id"]:
				listed = lc
				break
		if not listed.is_empty():
			var spent := float(listed.get("purchase_price", 0.0)) + float(listed.get("money_spent", 0.0))
			var asking := float(listed.get("asking_price", 0.0))
			var info := Label.new()
			info.text = "Your asking: £%d  |  Total spent: £%d" % [int(asking), int(spent)]
			if float(msg["amount"]) > 0.0:
				var profit := float(msg["amount"]) - spent
				info.text += "  |  Net profit at offer: £%d" % int(profit)
				info.add_theme_color_override("font_color", Color("#15803D") if profit >= 0.0 else Color("#DC2626"))
			else:
				info.add_theme_color_override("font_color", Color("#64748B"))
			vbox.add_child(info)

		var btn_hbox := HBoxContainer.new()
		btn_hbox.add_theme_constant_override("separation", 8)
		if float(msg["amount"]) > 0.0:
			var accept_btn := Button.new()
			accept_btn.text = "Accept Offer (£%d)" % int(msg["amount"])
			_style_web_button(accept_btn, Color("#16A34A"), Color("#15803D"), Color.WHITE, 7)
			accept_btn.pressed.connect(func():
				if Global.accept_offer(msg):
					_update_balance_label()
					_populate_messages()
			)
			btn_hbox.add_child(accept_btn)

			if not bool(msg.get("countered", false)):
				var counter_input := LineEdit.new()
				counter_input.text = str(int(msg["amount"]) + 150)
				counter_input.placeholder_text = "£"
				counter_input.custom_minimum_size = Vector2(96, 0)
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
						_update_balance_label()
						_populate_messages()
				)
				btn_hbox.add_child(counter_btn)

			var decline_btn := Button.new()
			decline_btn.text = "Decline"
			_style_web_button(decline_btn, Color("#E2E8F0"), Color("#CBD5E1"), Color("#1E293B"), 7)
			decline_btn.pressed.connect(func():
				if Global.decline_offer(msg):
					_populate_messages()
			)
			btn_hbox.add_child(decline_btn)
		else:
			var ignore_btn := Button.new()
			ignore_btn.text = "Archive / Ignore"
			_style_web_button(ignore_btn, Color("#E2E8F0"), Color("#CBD5E1"), Color("#1E293B"), 7)
			ignore_btn.pressed.connect(func():
				if Global.decline_offer(msg):
					_populate_messages()
			)
			btn_hbox.add_child(ignore_btn)

		vbox.add_child(btn_hbox)
		inbox_container.add_child(panel)

# ------------------------------------------------------------------------------
# Themed Listing Detail Modal
# ------------------------------------------------------------------------------
func _build_detail_modal() -> void:
	modal_backdrop = ColorRect.new()
	modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_backdrop.color = Color(0.0, 0.0, 0.0, 0.62)
	modal_backdrop.visible = false
	add_child(modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_backdrop.add_child(center)

	modal_panel = PanelContainer.new()
	modal_panel.custom_minimum_size = Vector2(680, 0)
	modal_panel.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#CBD5E1"), 12, 0, 0, 1))
	center.add_child(modal_panel)

	var outer_v := VBoxContainer.new()
	outer_v.add_theme_constant_override("separation", 0)
	modal_panel.add_child(outer_v)

	# Colored site header strip
	modal_header_bar = PanelContainer.new()
	outer_v.add_child(modal_header_bar)
	var hbar := HBoxContainer.new()
	modal_header_bar.add_child(hbar)
	modal_site_badge = Label.new()
	modal_site_badge.add_theme_font_size_override("font_size", 15)
	modal_site_badge.add_theme_color_override("font_color", Color.WHITE)
	modal_site_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbar.add_child(modal_site_badge)

	var x_btn := Button.new()
	x_btn.text = "✕ Close"
	_style_web_button(x_btn, Color(0, 0, 0, 0.25), Color(0, 0, 0, 0.42), Color.WHITE, 6)
	x_btn.pressed.connect(func(): modal_backdrop.visible = false)
	hbar.add_child(x_btn)

	# Modal body
	var bm := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		bm.add_theme_constant_override("margin_" + side, 20)
	outer_v.add_child(bm)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	bm.add_child(v)

	# Top hero row: interactive multi-angle photo gallery + key details
	var hero := HBoxContainer.new()
	hero.add_theme_constant_override("separation", 16)
	v.add_child(hero)

	var gallery_col := VBoxContainer.new()
	gallery_col.custom_minimum_size = Vector2(288, 0)
	gallery_col.add_theme_constant_override("separation", 6)
	hero.add_child(gallery_col)

	var photo_frame := Control.new()
	photo_frame.custom_minimum_size = Vector2(288, 174)
	gallery_col.add_child(photo_frame)

	modal_thumb = TextureRect.new()
	modal_thumb.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	modal_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo_frame.add_child(modal_thumb)

	_modal_photo_prev_btn = Button.new()
	_modal_photo_prev_btn.text = "◀"
	_modal_photo_prev_btn.custom_minimum_size = Vector2(30, 34)
	_modal_photo_prev_btn.position = Vector2(6, 70)
	_style_web_button(_modal_photo_prev_btn, Color(0, 0, 0, 0.58), Color(0, 0, 0, 0.80), Color.WHITE, 6)
	_modal_photo_prev_btn.pressed.connect(func():
		if _modal_photos.size() > 1:
			_modal_photo_idx = posmod(_modal_photo_idx - 1, _modal_photos.size())
			_refresh_modal_gallery()
	)
	photo_frame.add_child(_modal_photo_prev_btn)

	_modal_photo_next_btn = Button.new()
	_modal_photo_next_btn.text = "▶"
	_modal_photo_next_btn.custom_minimum_size = Vector2(30, 34)
	_modal_photo_next_btn.position = Vector2(252, 70)
	_style_web_button(_modal_photo_next_btn, Color(0, 0, 0, 0.58), Color(0, 0, 0, 0.80), Color.WHITE, 6)
	_modal_photo_next_btn.pressed.connect(func():
		if _modal_photos.size() > 1:
			_modal_photo_idx = posmod(_modal_photo_idx + 1, _modal_photos.size())
			_refresh_modal_gallery()
	)
	photo_frame.add_child(_modal_photo_next_btn)

	var cap_bg := PanelContainer.new()
	cap_bg.add_theme_stylebox_override("panel", _make_box(Color(0, 0, 0, 0.62), Color(0, 0, 0, 0.62), 4, 8, 2, 0))
	cap_bg.position = Vector2(6, 146)
	photo_frame.add_child(cap_bg)
	_modal_photo_caption = Label.new()
	_modal_photo_caption.add_theme_font_size_override("font_size", 11)
	_modal_photo_caption.add_theme_color_override("font_color", Color.WHITE)
	cap_bg.add_child(_modal_photo_caption)

	var cnt_bg := PanelContainer.new()
	cnt_bg.add_theme_stylebox_override("panel", _make_box(Color(0, 0, 0, 0.62), Color(0, 0, 0, 0.62), 4, 7, 2, 0))
	cnt_bg.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	cnt_bg.offset_left = -46
	cnt_bg.offset_top = 6
	cnt_bg.offset_right = -6
	cnt_bg.offset_bottom = 26
	photo_frame.add_child(cnt_bg)
	_modal_photo_counter = Label.new()
	_modal_photo_counter.add_theme_font_size_override("font_size", 11)
	_modal_photo_counter.add_theme_color_override("font_color", Color.WHITE)
	_modal_photo_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cnt_bg.add_child(_modal_photo_counter)

	_modal_thumb_strip = HBoxContainer.new()
	_modal_thumb_strip.add_theme_constant_override("separation", 4)
	_modal_thumb_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	gallery_col.add_child(_modal_thumb_strip)

	var hero_info := VBoxContainer.new()
	hero_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_info.add_theme_constant_override("separation", 6)
	hero.add_child(hero_info)

	modal_title = Label.new()
	modal_title.autowrap_mode = TextServer.AUTOWRAP_WORD
	modal_title.add_theme_font_size_override("font_size", 20)
	modal_title.add_theme_color_override("font_color", Color("#0F172A"))
	hero_info.add_child(modal_title)

	modal_price = Label.new()
	modal_price.add_theme_font_size_override("font_size", 24)
	modal_price.add_theme_color_override("font_color", Color("#16A34A"))
	hero_info.add_child(modal_price)

	modal_meta = Label.new()
	modal_meta.autowrap_mode = TextServer.AUTOWRAP_WORD
	modal_meta.add_theme_font_size_override("font_size", 13)
	modal_meta.add_theme_color_override("font_color", Color("#475569"))
	hero_info.add_child(modal_meta)

	modal_seller = Label.new()
	modal_seller.add_theme_font_size_override("font_size", 13)
	modal_seller.add_theme_color_override("font_color", Color("#64748B"))
	hero_info.add_child(modal_seller)

	# Seller notes box
	var notes_panel := PanelContainer.new()
	notes_panel.add_theme_stylebox_override("panel", _make_box(Color("#F8FAFC"), Color("#E2E8F0"), 8, 12, 10, 1))
	v.add_child(notes_panel)

	modal_notes = Label.new()
	modal_notes.autowrap_mode = TextServer.AUTOWRAP_WORD
	modal_notes.add_theme_font_size_override("font_size", 14)
	modal_notes.add_theme_color_override("font_color", Color("#1E293B"))
	notes_panel.add_child(modal_notes)

	# Inspection button + report
	inspect_btn = Button.new()
	inspect_btn.custom_minimum_size = Vector2(0, 36)
	_style_web_button(inspect_btn, Color("#0284C7"), Color("#0369A1"), Color.WHITE, 7)
	inspect_btn.pressed.connect(_on_inspect_car_pressed)
	v.add_child(inspect_btn)

	inspection_report_panel = PanelContainer.new()
	inspection_report_panel.add_theme_stylebox_override("panel", _make_box(Color("#EFF6FF"), Color("#93C5FD"), 8, 12, 10, 1))
	inspection_report_panel.visible = false
	v.add_child(inspection_report_panel)

	inspection_report_label = Label.new()
	inspection_report_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	inspection_report_label.add_theme_font_size_override("font_size", 13)
	inspection_report_label.add_theme_color_override("font_color", Color("#1E3A8A"))
	inspection_report_panel.add_child(inspection_report_label)

	# FaceBarge satirical quick message button
	fb_quick_btn = Button.new()
	fb_quick_btn.text = "💬 Send: \"Hi, is this still available?\""
	fb_quick_btn.custom_minimum_size = Vector2(0, 34)
	_style_web_button(fb_quick_btn, Color("#E7F3FF"), Color("#D0E6FF"), Color("#1877F2"), 7)
	fb_quick_btn.visible = false
	fb_quick_btn.pressed.connect(_on_fb_quick_message)
	v.add_child(fb_quick_btn)

	# Haggle / Bid row
	var haggle_row := HBoxContainer.new()
	haggle_row.add_theme_constant_override("separation", 10)
	v.add_child(haggle_row)

	offer_input = LineEdit.new()
	offer_input.placeholder_text = "Enter your offer (£)..."
	offer_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_light_input(offer_input)
	haggle_row.add_child(offer_input)

	make_offer_btn = Button.new()
	make_offer_btn.text = "Make Offer"
	make_offer_btn.custom_minimum_size = Vector2(160, 38)
	_style_web_button(make_offer_btn, Color("#334155"), Color("#1E293B"), Color.WHITE, 7)
	make_offer_btn.pressed.connect(_on_make_offer_pressed)
	haggle_row.add_child(make_offer_btn)

	seller_feedback = Label.new()
	seller_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD
	seller_feedback.add_theme_font_size_override("font_size", 14)
	seller_feedback.add_theme_color_override("font_color", Color("#B45309"))
	v.add_child(seller_feedback)

	# Primary Buy button
	buy_button = Button.new()
	buy_button.custom_minimum_size = Vector2(0, 42)
	buy_button.pressed.connect(_on_buy_at_asking)
	v.add_child(buy_button)

func _on_fb_quick_message() -> void:
	if selected_car.is_empty():
		return
	var replies := [
		"%s: \"YES IT IS STILL AVAILABLE. READ THE AD!!\"" % str(selected_car.get("seller_handle", "Seller")),
		"%s: \"Yeah mate, got 4 people coming later unless u bring cash today.\"" % str(selected_car.get("seller_handle", "Seller")),
		"%s: \"Yes. No swaps for a PlayStation or a broken pitbike.\"" % str(selected_car.get("seller_handle", "Seller")),
		"%s: \"Still here pal, make me a sensible offer and it's yours.\"" % str(selected_car.get("seller_handle", "Seller")),
	]
	seller_feedback.text = replies[randi() % replies.size()]
	Global.play_sound("chime", 0.06, 1.05)

func _on_listing_opened(car: Dictionary) -> void:
	selected_car = car
	Global.ensure_market_site_metadata(selected_car)
	var site := str(selected_car.get("site", "autobarter"))
	var accent: Color = SITE_INFO[site]["accent"]
	var accent_dark: Color = SITE_INFO[site]["accent_dark"]

	modal_header_bar.add_theme_stylebox_override("panel", _make_box(accent, accent, 0, 16, 10, 0))
	modal_site_badge.text = str(SITE_INFO[site]["tab"]) + "  —  " + str(SITE_INFO[site]["url"])
	_style_web_button(buy_button, accent, accent_dark, Color.WHITE, 8)

	_modal_photo_idx = 0
	_modal_photos.clear()
	if MarketPhotoServiceScript.supports_3d_photos(selected_car):
		var cached: Array = photo_service.get_cached_photos(selected_car)
		if not cached.is_empty():
			_modal_photos = cached.duplicate()
		else:
			photo_service.request_photos(selected_car)
	if _modal_photos.is_empty():
		var body_type := Workshop3DScript.detect_body_type(selected_car)
		var sprite_path := "res://sprites/%s.jpg" % body_type
		if not ResourceLoader.exists(sprite_path):
			sprite_path = "res://sprites/hatchback.jpg"
		_modal_photos = [load(sprite_path)]
	_refresh_modal_gallery()

	modal_title.text = str(selected_car.get("title", selected_car.get("name", "Vehicle")))
	var current_price := float(selected_car.get("current_asking", selected_car["price"]))
	modal_price.text = "£%d" % int(current_price)
	var fuel_txt := "⚡ Electric" if str(selected_car.get("fuel", "ice")) == "ev" else "⛽ Petrol/Diesel"
	modal_meta.text = "%s  •  %d miles  •  📍 %s  •  %s" % [
		fuel_txt,
		int(selected_car.get("mileage", 60000)),
		str(selected_car.get("location", "UK")),
		str(selected_car.get("mot_status", "MOT Expired")),
	]
	if site == "ebanger":
		modal_seller.text = "Seller: %s  •  %d bids  •  %s  •  👀 %d watching" % [
			str(selected_car.get("seller_handle", "Seller")),
			int(selected_car.get("bids", 6)),
			str(selected_car.get("time_left", "2h left")),
			int(selected_car.get("watchers", 12)),
		]
	elif site == "facebarge":
		modal_seller.text = "👤 %s  •  %s" % [str(selected_car.get("seller_handle", "Big Bazza")), str(selected_car.get("listed_ago", "Listed today"))]
	else:
		modal_seller.text = "🏪 %s  •  AutoBarter Rating: %s" % [str(selected_car.get("seller_handle", "Dealer")), str(selected_car.get("price_rating", "GOOD PRICE"))]

	modal_notes.text = "Seller Description:\n\"%s\"" % str(selected_car.get("seller_notes", ""))
	fb_quick_btn.visible = (site == "facebarge")

	if not selected_car.has("lowest_acceptable"):
		randomize()
		selected_car["lowest_acceptable"] = float(selected_car["price"]) * randf_range(0.80, 0.95)
		selected_car["insulted"] = false
		selected_car["current_asking"] = float(selected_car["price"])

	var has_space := Global.has_empty_bay()
	buy_button.disabled = (not has_space) or Global.player_money < current_price
	if not has_space:
		buy_button.text = "Garage Full (%d/%d)" % [Global.get_occupied_bay_count(), Global.garage_capacity]
	elif Global.player_money >= current_price:
		if site == "ebanger":
			buy_button.text = "Buy It Now (£%d)" % int(current_price)
		elif site == "facebarge":
			buy_button.text = "Agree Full Asking (£%d)" % int(current_price)
		else:
			buy_button.text = "Buy at Asking (£%d)" % int(current_price)
	else:
		buy_button.text = "Insufficient Funds (£%d)" % int(current_price)

	make_offer_btn.text = "Place Bid / Offer" if site == "ebanger" else ("Send Offer" if site == "facebarge" else "Make Offer")
	offer_input.text = ""
	seller_feedback.text = ""
	make_offer_btn.disabled = not has_space
	offer_input.editable = has_space

	if not has_space:
		seller_feedback.text = "Your garage is full! Sell a vehicle or expand your garage in the hub."
	elif bool(selected_car.get("insulted", false)):
		seller_feedback.text = "Seller has blocked/ignored you."
		make_offer_btn.disabled = true
		offer_input.editable = false
		buy_button.disabled = true

	_refresh_inspection_display()

	modal_backdrop.visible = true
	modal_backdrop.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(modal_backdrop, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _refresh_modal_gallery() -> void:
	if _modal_photos.is_empty():
		return
	_modal_photo_idx = clampi(_modal_photo_idx, 0, _modal_photos.size() - 1)
	modal_thumb.texture = _modal_photos[_modal_photo_idx]
	var multi := _modal_photos.size() > 1
	_modal_photo_prev_btn.visible = multi
	_modal_photo_next_btn.visible = multi
	_modal_photo_counter.text = "%d / %d" % [_modal_photo_idx + 1, _modal_photos.size()]
	if MarketPhotoServiceScript.supports_3d_photos(selected_car) and multi:
		_modal_photo_caption.text = MarketPhotoServiceScript.get_shot_label(_modal_photo_idx)
	else:
		_modal_photo_caption.text = "Rendering 3D photos..." if MarketPhotoServiceScript.supports_3d_photos(selected_car) else "Seller Photo"

	for c in _modal_thumb_strip.get_children():
		_modal_thumb_strip.remove_child(c)
		c.queue_free()
	if not multi:
		_modal_thumb_strip.visible = false
		return
	_modal_thumb_strip.visible = true
	for i in range(_modal_photos.size()):
		var tbtn := Button.new()
		tbtn.custom_minimum_size = Vector2(44, 28)
		tbtn.focus_mode = Control.FOCUS_NONE
		var is_sel := (i == _modal_photo_idx)
		var border_col := Color("#2563EB") if is_sel else Color("#CBD5E1")
		tbtn.add_theme_stylebox_override("normal", _make_box(Color("#FFFFFF"), border_col, 4, 2, 2, 2 if is_sel else 1))
		tbtn.add_theme_stylebox_override("hover", _make_box(Color("#EFF6FF"), Color("#2563EB"), 4, 2, 2, 2))
		var tr := TextureRect.new()
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.offset_left = 2
		tr.offset_top = 2
		tr.offset_right = -2
		tr.offset_bottom = -2
		tr.texture = _modal_photos[i]
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tbtn.add_child(tr)
		tbtn.pressed.connect(func():
			_modal_photo_idx = i
			_refresh_modal_gallery()
		)
		_modal_thumb_strip.add_child(tbtn)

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
	return "INSPECTION REPORT:\n• Faults found: %d (includes %s)\n• Est. parts cost: £%d–£%d  |  Fluid issues: %d\n• %s\n• Est. restored market value (with trend): £%d" % [
		parts.size(), sample_fault, low_est, high_est, fluid_issues, honesty, clean_val
	]

func _refresh_inspection_display() -> void:
	var inspected := bool(selected_car.get("inspected", false))
	if inspected:
		inspect_btn.text = "✓ Vehicle Inspected"
		inspect_btn.disabled = true
		inspection_report_panel.visible = true
		inspection_report_label.text = _build_inspection_report(selected_car)
	else:
		inspect_btn.text = "🔍 Inspect / Test Drive (£%d • %d Energy)" % [int(INSPECT_COST), int(INSPECT_ENERGY)]
		inspect_btn.disabled = (Global.player_money < INSPECT_COST or Global.player_energy < INSPECT_ENERGY)
		inspection_report_panel.visible = false

func _on_inspect_car_pressed() -> void:
	if selected_car.is_empty() or bool(selected_car.get("inspected", false)):
		return
	if Global.player_money < INSPECT_COST or Global.player_energy < INSPECT_ENERGY:
		seller_feedback.text = "Not enough funds or energy for an inspection."
		return
	Global.player_money -= INSPECT_COST
	Global.player_energy -= INSPECT_ENERGY
	Global.advance_time(30)
	selected_car["inspected"] = true
	Global.play_sound("buy")
	Global.save_game()
	_update_balance_label()
	_refresh_inspection_display()
	for card in listing_cards:
		if is_instance_valid(card) and card.get_meta("car").get("id", "") == selected_car.get("id", ""):
			card.setup(selected_car)
			break

func _on_buy_at_asking() -> void:
	if not Global.has_empty_bay():
		return
	_process_purchase(float(selected_car.get("current_asking", selected_car["price"])))

func _on_make_offer_pressed() -> void:
	if not Global.has_empty_bay() or bool(selected_car.get("insulted", false)):
		return
	var offer_text := offer_input.text.strip_edges()
	if not offer_text.is_valid_float() and not offer_text.is_valid_int():
		seller_feedback.text = "Please enter a valid number."
		return
	var offer_val := offer_text.to_float()
	if offer_val > Global.player_money:
		seller_feedback.text = "You don't have enough funds for that offer."
		return

	var current_price := float(selected_car["current_asking"])
	var handle := str(selected_car.get("seller_handle", "Seller"))
	if offer_val >= current_price:
		seller_feedback.text = "%s: \"Deal!\"" % handle
		_process_purchase(offer_val)
		return

	var bottom_line := float(selected_car["lowest_acceptable"])
	if offer_val >= bottom_line:
		seller_feedback.text = "%s: \"Yeah go on then, I'll take £%d. Deal.\"" % [handle, int(offer_val)]
		_process_purchase(offer_val)
	elif offer_val >= bottom_line * 0.9:
		var counter := snappedf((offer_val + current_price) / 2.0, 10.0)
		selected_car["current_asking"] = counter
		modal_price.text = "£%d" % int(counter)
		seller_feedback.text = "%s: \"Can't go that low mate. Meet me at £%d?\"" % [handle, int(counter)]
		buy_button.disabled = Global.player_money < counter
		buy_button.text = "Buy at £%d" % int(counter) if Global.player_money >= counter else "Insufficient Funds"
	else:
		seller_feedback.text = "%s: \"Is this a joke? Blocked. Don't waste my time.\"" % handle
		selected_car["insulted"] = true
		make_offer_btn.disabled = true
		offer_input.editable = false
		buy_button.disabled = true

func _process_purchase(amount: float) -> void:
	if Global.player_money >= amount and Global.has_empty_bay():
		Global.player_money -= amount
		Global.play_sound("buy")
		var purchased_car: Dictionary = selected_car.duplicate(true)
		purchased_car.erase("_hero_photo_tex")
		purchased_car["purchase_price"] = amount
		purchased_car["money_spent"] = 0.0
		Global.add_car_to_garage(purchased_car)

		for i in range(Global.market_cars.size()):
			if Global.market_cars[i]["id"] == selected_car["id"]:
				Global.market_cars.remove_at(i)
				break

		Global.return_to_workshop_from_market = false
		Global.save_game()
		get_tree().change_scene_to_file(ScenePaths.GARAGE_HUB)
