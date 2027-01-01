extends Control

const Workshop3DScript = preload("res://src/features/workshop/workshop_3d.gd")
const MarketPhotoServiceScript = preload("res://src/features/marketplace/market_photo_service.gd")

signal listing_selected(car_data: Dictionary)
signal save_toggled(car_data: Dictionary, is_saved: bool)

var car_data: Dictionary = {}
var _hero_thumb: TextureRect = null
var _base_style: StyleBoxFlat = null
var _hover_style: StyleBoxFlat = null
var _save_btn: Button = null

@onready var panel: PanelContainer = $PanelContainer

func _ready() -> void:
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))

func _on_hover(is_hovered: bool) -> void:
	if is_instance_valid(panel) and _base_style and _hover_style:
		panel.add_theme_stylebox_override("panel", _hover_style if is_hovered else _base_style)

func _make_box(bg: Color, border: Color, radius: int = 8, pad_h: int = 12, pad_v: int = 10, border_w: int = 1) -> StyleBoxFlat:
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

func _make_pill(text: String, bg: Color, fg: Color, font_size: int = 11, radius: int = 5) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _make_box(bg, bg, radius, 7, 2, 0))
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", fg)
	p.add_child(l)
	return p

func _make_styled_button(text: String, bg: Color, hover_bg: Color, fg: Color = Color.WHITE, radius: int = 8, pad_v: int = 8) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_stylebox_override("normal", _make_box(bg, bg, radius, 12, pad_v, 0))
	btn.add_theme_stylebox_override("hover", _make_box(hover_bg, hover_bg, radius, 12, pad_v, 0))
	btn.add_theme_stylebox_override("pressed", _make_box(bg.darkened(0.15), bg.darkened(0.15), radius, 12, pad_v, 0))
	btn.pressed.connect(func(): emit_signal("listing_selected", car_data))
	return btn

func _make_save_button(is_ebay: bool = false) -> Button:
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.custom_minimum_size = Vector2(30, 28)
	_apply_save_btn_visual(btn, bool(car_data.get("saved", false)), is_ebay)
	btn.pressed.connect(func():
		var next_saved := not bool(car_data.get("saved", false))
		car_data["saved"] = next_saved
		_apply_save_btn_visual(btn, next_saved, is_ebay)
		emit_signal("save_toggled", car_data, next_saved)
	)
	_save_btn = btn
	return btn

func _apply_save_btn_visual(btn: Button, is_saved: bool, is_ebay: bool) -> void:
	if is_ebay:
		btn.text = "★" if is_saved else "☆"
		btn.tooltip_text = "Remove from Watchlist" if is_saved else "Add to Watchlist"
		var fg := Color("#D97706") if is_saved else Color("#334155")
		var bg := Color("#FEF3C7") if is_saved else Color(1, 1, 1, 0.92)
		btn.add_theme_font_size_override("font_size", 15)
		btn.add_theme_color_override("font_color", fg)
		btn.add_theme_color_override("font_hover_color", fg)
		btn.add_theme_stylebox_override("normal", _make_box(bg, Color("#CBD5E1"), 14, 6, 2, 1))
		btn.add_theme_stylebox_override("hover", _make_box(Color("#FEF3C7"), Color("#F59E0B"), 14, 6, 2, 1))
	else:
		btn.text = "♥" if is_saved else "♡"
		btn.tooltip_text = "Remove from Saved" if is_saved else "Save listing"
		var fg := Color("#DC2626") if is_saved else Color("#334155")
		var bg := Color("#FEE2E2") if is_saved else Color(1, 1, 1, 0.92)
		btn.add_theme_font_size_override("font_size", 15)
		btn.add_theme_color_override("font_color", fg)
		btn.add_theme_color_override("font_hover_color", Color("#DC2626"))
		btn.add_theme_stylebox_override("normal", _make_box(bg, Color("#CBD5E1"), 14, 6, 2, 1))
		btn.add_theme_stylebox_override("hover", _make_box(Color("#FEE2E2"), Color("#EF4444"), 14, 6, 2, 1))

func _make_clickable_thumb_overlay(parent: Control) -> void:
	var click_btn := Button.new()
	click_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	click_btn.focus_mode = Control.FOCUS_NONE
	click_btn.flat = true
	click_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	click_btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	click_btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	click_btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	click_btn.pressed.connect(func(): emit_signal("listing_selected", car_data))
	parent.add_child(click_btn)

func _make_clickable_title(text: String, color: Color, hover_color: Color, font_size: int, wrap: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.autowrap_mode = TextServer.AUTOWRAP_WORD if wrap else TextServer.AUTOWRAP_OFF
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", hover_color)
	b.add_theme_color_override("font_pressed_color", hover_color)
	var empty := StyleBoxEmpty.new()
	b.add_theme_stylebox_override("normal", empty)
	b.add_theme_stylebox_override("hover", empty)
	b.add_theme_stylebox_override("pressed", empty)
	b.pressed.connect(func(): emit_signal("listing_selected", car_data))
	return b

func _load_car_texture(data: Dictionary) -> Texture2D:
	if data.has("_hero_photo_tex") and data["_hero_photo_tex"] is Texture2D:
		return data["_hero_photo_tex"]
	var body_type := Workshop3DScript.detect_body_type(data)
	var sprite_path := "res://sprites/%s.jpg" % body_type
	if not ResourceLoader.exists(sprite_path):
		sprite_path = "res://sprites/hatchback.jpg"
	return load(sprite_path)

func set_photo_texture(tex: Texture2D) -> void:
	if is_instance_valid(_hero_thumb) and tex:
		_hero_thumb.texture = tex
		car_data["_hero_photo_tex"] = tex

func _attach_photo_count_badge(thumb_wrap: Control) -> void:
	var count := 0
	if MarketPhotoServiceScript.supports_3d_photos(car_data):
		count = MarketPhotoServiceScript.get_shot_count()
	else:
		var body_type := Workshop3DScript.detect_body_type(car_data)
		for suffix in ["", "_rear_3q", "_side"]:
			if ResourceLoader.exists("res://sprites/%s%s.jpg" % [body_type, suffix]):
				count += 1
	if count <= 1:
		return
	var badge := _make_pill("📷 %d" % count, Color(0.06, 0.08, 0.12, 0.84), Color.WHITE, 10)
	badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	badge.offset_left = -48
	badge.offset_top = -24
	badge.offset_right = -6
	badge.offset_bottom = -6
	thumb_wrap.add_child(badge)

func _build_price_bar(rating: String) -> HBoxContainer:
	var active_idx := 1
	var colors := [Color("#16A34A"), Color("#0284C7"), Color("#D97706"), Color("#DC2626")]
	match rating:
		"GREAT PRICE": active_idx = 0
		"GOOD PRICE": active_idx = 1
		"FAIR PRICE": active_idx = 2
		_: active_idx = 3

	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.add_theme_constant_override("separation", 3)
	for i in range(4):
		var seg := ColorRect.new()
		seg.custom_minimum_size = Vector2(28, 6 if i == active_idx else 4)
		seg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		seg.color = colors[i] if i == active_idx else Color("#CBD5E1")
		bar.add_child(seg)
	return bar

func _format_miles(m: int) -> String:
	var s := str(m)
	if s.length() > 3:
		return s.substr(0, s.length() - 3) + "," + s.substr(s.length() - 3)
	return s

func setup(data: Dictionary) -> void:
	car_data = data
	Global.ensure_market_site_metadata(car_data)
	var site := str(car_data.get("site", "autobarter"))

	for c in panel.get_children():
		panel.remove_child(c)
		c.queue_free()

	if site == "facebarge":
		_build_facebarge_card()
	elif site == "ebanger":
		_build_ebanger_card()
	else:
		_build_autobarter_card()

func _build_autobarter_card() -> void:
	custom_minimum_size = Vector2(0, 174)
	_base_style = _make_box(Color("#FFFFFF"), Color("#DCE3EC"), 10, 14, 12, 1)
	_hover_style = _make_box(Color("#FFFFFF"), Color("#94A3B8"), 10, 14, 12, 1)
	panel.add_theme_stylebox_override("panel", _base_style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)

	# Thumbnail with corner badges + save button
	var thumb_wrap := Control.new()
	thumb_wrap.custom_minimum_size = Vector2(220, 148)
	row.add_child(thumb_wrap)

	var thumb := TextureRect.new()
	thumb.set_anchors_preset(Control.PRESET_FULL_RECT)
	thumb.texture = _load_car_texture(car_data)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb_wrap.add_child(thumb)
	_hero_thumb = thumb
	_make_clickable_thumb_overlay(thumb_wrap)
	_attach_photo_count_badge(thumb_wrap)

	var badge_row := HBoxContainer.new()
	badge_row.position = Vector2(6, 6)
	badge_row.add_theme_constant_override("separation", 4)
	badge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb_wrap.add_child(badge_row)
	var is_ev := str(car_data.get("fuel", "ice")) == "ev"
	badge_row.add_child(_make_pill("⚡ EV" if is_ev else "⛽ ICE", Color(0.06, 0.09, 0.16, 0.88), Color.WHITE, 10))
	if bool(car_data.get("inspected", false)):
		badge_row.add_child(_make_pill("✓ INSPECTED", Color("#16A34A"), Color.WHITE, 10))

	var save_btn := _make_save_button(false)
	save_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	save_btn.offset_left = -36
	save_btn.offset_top = 6
	save_btn.offset_right = -6
	save_btn.offset_bottom = 34
	thumb_wrap.add_child(save_btn)

	# Middle info column
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	row.add_child(info)

	var title_btn := _make_clickable_title(
		str(car_data.get("name", car_data.get("title", "Vehicle"))),
		Color("#0F172A"), Color("#D61F3C"), 18, false
	)
	info.add_child(title_btn)

	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 6)
	pills.add_child(_make_pill(str(car_data.get("year", 2014)), Color("#F1F5F9"), Color("#334155"), 11))
	pills.add_child(_make_pill(_format_miles(int(car_data.get("mileage", 60000))) + " mi", Color("#F1F5F9"), Color("#334155"), 11))
	pills.add_child(_make_pill(str(car_data.get("mot_status", "MOT Expired")), Color("#FEF3C7"), Color("#92400E"), 11))
	pills.add_child(_make_pill("📍 " + str(car_data.get("location", "UK")), Color("#F1F5F9"), Color("#334155"), 11))
	info.add_child(pills)

	var snippet := Label.new()
	snippet.text = str(car_data.get("seller_notes", ""))
	snippet.autowrap_mode = TextServer.AUTOWRAP_WORD
	snippet.max_lines_visible = 2
	snippet.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	snippet.add_theme_font_size_override("font_size", 13)
	snippet.add_theme_color_override("font_color", Color("#475569"))
	info.add_child(snippet)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(sp)

	var seller := Label.new()
	seller.text = "🏪 %s  •  %s  •  AutoBarter Checked-ish" % [
		str(car_data.get("seller_handle", "Dealer")),
		str(car_data.get("listed_ago", "Listed today")),
	]
	seller.add_theme_font_size_override("font_size", 11)
	seller.add_theme_color_override("font_color", Color("#64748B"))
	info.add_child(seller)

	# Divider
	var sep := VSeparator.new()
	sep.modulate = Color(1, 1, 1, 0.35)
	row.add_child(sep)

	# Right price + rating gauge + CTA
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(162, 0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 6)
	row.add_child(right)

	var price := Label.new()
	price.text = "£" + _format_miles(int(car_data.get("current_asking", car_data["price"])))
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price.add_theme_font_size_override("font_size", 24)
	price.add_theme_color_override("font_color", Color("#0F172A"))
	right.add_child(price)

	var rating := str(car_data.get("price_rating", "GOOD PRICE"))
	var r_bg := Color("#16A34A")
	if rating == "GOOD PRICE":
		r_bg = Color("#0284C7")
	elif rating == "FAIR PRICE":
		r_bg = Color("#D97706")
	elif rating == "OPTIMISTIC":
		r_bg = Color("#DC2626")
	var r_wrap := HBoxContainer.new()
	r_wrap.alignment = BoxContainer.ALIGNMENT_END
	r_wrap.add_child(_make_pill(rating, r_bg, Color.WHITE, 10))
	right.add_child(r_wrap)

	right.add_child(_build_price_bar(rating))

	var btn := _make_styled_button("View Full Ad →", Color("#D61F3C"), Color("#B91C1C"), Color.WHITE, 8, 7)
	btn.custom_minimum_size = Vector2(148, 34)
	right.add_child(btn)

func _build_ebanger_card() -> void:
	custom_minimum_size = Vector2(0, 170)
	_base_style = _make_box(Color("#FFFFFF"), Color("#E2E5E9"), 8, 14, 12, 1)
	_hover_style = _make_box(Color("#FFFFFF"), Color("#3665F3"), 8, 14, 12, 1)
	panel.add_theme_stylebox_override("panel", _base_style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)

	# Thumbnail with salvage / auction tag + watchlist star
	var thumb_wrap := Control.new()
	thumb_wrap.custom_minimum_size = Vector2(210, 142)
	row.add_child(thumb_wrap)

	var thumb := TextureRect.new()
	thumb.set_anchors_preset(Control.PRESET_FULL_RECT)
	thumb.texture = _load_car_texture(car_data)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb_wrap.add_child(thumb)
	_hero_thumb = thumb
	_make_clickable_thumb_overlay(thumb_wrap)
	_attach_photo_count_badge(thumb_wrap)

	var tag_row := HBoxContainer.new()
	tag_row.position = Vector2(6, 6)
	tag_row.add_theme_constant_override("separation", 4)
	tag_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb_wrap.add_child(tag_row)
	if str(car_data.get("source_type", "")) == "salvage_auction":
		tag_row.add_child(_make_pill("🔨 SALVAGE", Color("#F5AF02"), Color("#111827"), 10))
	else:
		tag_row.add_child(_make_pill("NO RESERVE", Color("#0064D2"), Color.WHITE, 10))
	if bool(car_data.get("inspected", false)):
		tag_row.add_child(_make_pill("✓ INSPECTED", Color("#16A34A"), Color.WHITE, 10))

	var save_btn := _make_save_button(true)
	save_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	save_btn.offset_left = -36
	save_btn.offset_top = 6
	save_btn.offset_right = -6
	save_btn.offset_bottom = 34
	thumb_wrap.add_child(save_btn)

	# Middle column
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 5)
	row.add_child(info)

	var title_btn := _make_clickable_title(
		str(car_data.get("title", car_data.get("name", "Vehicle"))),
		Color("#0654BA"), Color("#1E40AF"), 17, false
	)
	info.add_child(title_btn)

	var fuel_txt := "Electric" if str(car_data.get("fuel", "ice")) == "ev" else "Petrol/Diesel"
	var sub := Label.new()
	sub.text = "Pre-owned • %s • %s mi • Collection in person (%s)" % [fuel_txt, _format_miles(int(car_data.get("mileage", 60000))), str(car_data.get("location", "UK"))]
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color("#555555"))
	info.add_child(sub)

	var snippet := Label.new()
	snippet.text = str(car_data.get("seller_notes", ""))
	snippet.autowrap_mode = TextServer.AUTOWRAP_WORD
	snippet.max_lines_visible = 2
	snippet.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	snippet.add_theme_font_size_override("font_size", 13)
	snippet.add_theme_color_override("font_color", Color("#333333"))
	info.add_child(snippet)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(sp)

	var seller := Label.new()
	seller.text = "Seller: %s  •  👀 %d watching  •  %s" % [
		str(car_data.get("seller_handle", "spares_king_uk (96%)")),
		int(car_data.get("watchers", 14)),
		str(car_data.get("mot_status", "MOT Expired")),
	]
	seller.add_theme_font_size_override("font_size", 11)
	seller.add_theme_color_override("font_color", Color("#6B7280"))
	info.add_child(seller)

	# Right auction column
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(174, 0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 4)
	row.add_child(right)

	var price := Label.new()
	price.text = "£" + _format_miles(int(car_data.get("current_asking", car_data["price"]))) + ".00"
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price.add_theme_font_size_override("font_size", 22)
	price.add_theme_color_override("font_color", Color("#111111"))
	right.add_child(price)

	var bids_lbl := Label.new()
	bids_lbl.text = "%d bids  •  %s" % [int(car_data.get("bids", 8)), str(car_data.get("time_left", "3h 15m left"))]
	bids_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bids_lbl.add_theme_font_size_override("font_size", 12)
	bids_lbl.add_theme_color_override("font_color", Color("#DC2626"))
	right.add_child(bids_lbl)

	var post_lbl := Label.new()
	post_lbl.text = "or Best Offer • Bring jump leads"
	post_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	post_lbl.add_theme_font_size_override("font_size", 11)
	post_lbl.add_theme_color_override("font_color", Color("#6B7280"))
	right.add_child(post_lbl)

	var btn := _make_styled_button("View Listing", Color("#3665F3"), Color("#2750CC"), Color.WHITE, 18, 7)
	btn.custom_minimum_size = Vector2(154, 34)
	right.add_child(btn)

func _build_facebarge_card() -> void:
	custom_minimum_size = Vector2(248, 306)
	_base_style = _make_box(Color("#FFFFFF"), Color("#DADDE1"), 10, 0, 0, 1)
	_hover_style = _make_box(Color("#FFFFFF"), Color("#1877F2"), 10, 0, 0, 1)
	panel.add_theme_stylebox_override("panel", _base_style)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	panel.add_child(v)

	# Full-bleed top photo
	var thumb_wrap := Control.new()
	thumb_wrap.custom_minimum_size = Vector2(0, 162)
	v.add_child(thumb_wrap)

	var thumb := TextureRect.new()
	thumb.set_anchors_preset(Control.PRESET_FULL_RECT)
	thumb.texture = _load_car_texture(car_data)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb_wrap.add_child(thumb)
	_hero_thumb = thumb
	_make_clickable_thumb_overlay(thumb_wrap)
	_attach_photo_count_badge(thumb_wrap)

	var tag_row := HBoxContainer.new()
	tag_row.position = Vector2(8, 8)
	tag_row.add_theme_constant_override("separation", 5)
	tag_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb_wrap.add_child(tag_row)
	if str(car_data.get("source_type", "")) == "barn_find":
		tag_row.add_child(_make_pill("🏚️ BARN FIND", Color("#92400E"), Color("#FEF3C7"), 10))
	elif str(car_data.get("fuel", "ice")) == "ev":
		tag_row.add_child(_make_pill("⚡ EV", Color("#1877F2"), Color.WHITE, 10))
	if bool(car_data.get("inspected", false)):
		tag_row.add_child(_make_pill("✓ INSPECTED", Color("#16A34A"), Color.WHITE, 10))

	var save_btn := _make_save_button(false)
	save_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	save_btn.offset_left = -36
	save_btn.offset_top = 8
	save_btn.offset_right = -6
	save_btn.offset_bottom = 36
	thumb_wrap.add_child(save_btn)

	# Body padding
	var body_m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		body_m.add_theme_constant_override("margin_" + side, 10)
	v.add_child(body_m)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 3)
	body_m.add_child(body)

	var price := Label.new()
	price.text = "£" + _format_miles(int(car_data.get("current_asking", car_data["price"])))
	price.add_theme_font_size_override("font_size", 19)
	price.add_theme_color_override("font_color", Color("#050505"))
	body.add_child(price)

	var title_btn := _make_clickable_title(
		str(car_data.get("name", "Vehicle")),
		Color("#1C1E21"), Color("#1877F2"), 14, false
	)
	body.add_child(title_btn)

	var loc := Label.new()
	loc.text = "%s • %s mi • %s" % [
		str(car_data.get("location", "UK")),
		_format_miles(int(car_data.get("mileage", 60000))),
		str(car_data.get("listed_ago", "Listed today")).replace("Listed ", ""),
	]
	loc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	loc.add_theme_font_size_override("font_size", 12)
	loc.add_theme_color_override("font_color", Color("#65676B"))
	body.add_child(loc)

	var seller := Label.new()
	seller.text = "👤 %s" % str(car_data.get("seller_handle", "Big Bazza"))
	seller.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	seller.add_theme_font_size_override("font_size", 11)
	seller.add_theme_color_override("font_color", Color("#65676B"))
	body.add_child(seller)

	var btn := _make_styled_button("Message Seller", Color("#E7F3FF"), Color("#D0E6FF"), Color("#1877F2"), 7, 6)
	btn.custom_minimum_size = Vector2(0, 30)
	body.add_child(btn)
