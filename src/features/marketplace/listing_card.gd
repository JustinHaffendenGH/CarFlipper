extends Control

const Workshop3DScript = preload("res://src/features/workshop/workshop_3d.gd")
const MarketPhotoServiceScript = preload("res://src/features/marketplace/market_photo_service.gd")

signal listing_selected(car_data: Dictionary)

var car_data: Dictionary = {}
var _hero_thumb: TextureRect = null

@onready var panel: PanelContainer = $PanelContainer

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

func _make_pill(text: String, bg: Color, fg: Color, font_size: int = 11) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _make_box(bg, bg, 5, 7, 2, 0))
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", fg)
	p.add_child(l)
	return p

func _make_styled_button(text: String, bg: Color, hover_bg: Color, fg: Color = Color.WHITE, radius: int = 8) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_stylebox_override("normal", _make_box(bg, bg, radius, 12, 8, 0))
	btn.add_theme_stylebox_override("hover", _make_box(hover_bg, hover_bg, radius, 12, 8, 0))
	btn.add_theme_stylebox_override("pressed", _make_box(bg.darkened(0.15), bg.darkened(0.15), radius, 12, 8, 0))
	btn.pressed.connect(func(): emit_signal("listing_selected", car_data))
	return btn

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
	if not MarketPhotoServiceScript.supports_3d_photos(car_data):
		return
	var badge := _make_pill("📷 %d" % MarketPhotoServiceScript.get_shot_count(), Color(0.06, 0.08, 0.12, 0.84), Color.WHITE, 10)
	badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	badge.offset_left = -48
	badge.offset_top = -24
	badge.offset_right = -6
	badge.offset_bottom = -6
	thumb_wrap.add_child(badge)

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
	custom_minimum_size = Vector2(0, 168)
	panel.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#DCE3EC"), 10, 14, 12, 1))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)

	# Thumbnail with corner overlay
	var thumb_wrap := Control.new()
	thumb_wrap.custom_minimum_size = Vector2(204, 140)
	row.add_child(thumb_wrap)

	var thumb := TextureRect.new()
	thumb.set_anchors_preset(Control.PRESET_FULL_RECT)
	thumb.texture = _load_car_texture(car_data)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb_wrap.add_child(thumb)
	_hero_thumb = thumb
	_attach_photo_count_badge(thumb_wrap)

	var badge_row := HBoxContainer.new()
	badge_row.position = Vector2(6, 6)
	badge_row.add_theme_constant_override("separation", 4)
	thumb_wrap.add_child(badge_row)
	var is_ev := str(car_data.get("fuel", "ice")) == "ev"
	badge_row.add_child(_make_pill("⚡ EV" if is_ev else "⛽ ICE", Color(0.06, 0.09, 0.16, 0.88), Color.WHITE, 10))
	if bool(car_data.get("inspected", false)):
		badge_row.add_child(_make_pill("✓ INSPECTED", Color("#16A34A"), Color.WHITE, 10))

	# Middle info column
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	row.add_child(info)

	var title := Label.new()
	title.text = str(car_data.get("name", car_data.get("title", "Vehicle")))
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color("#111827"))
	info.add_child(title)

	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 6)
	pills.add_child(_make_pill(str(car_data.get("year", 2014)), Color("#EEF2F7"), Color("#334155"), 11))
	pills.add_child(_make_pill(_format_miles(int(car_data.get("mileage", 60000))) + " miles", Color("#EEF2F7"), Color("#334155"), 11))
	pills.add_child(_make_pill(str(car_data.get("mot_status", "MOT Expired")), Color("#FEF3C7"), Color("#92400E"), 11))
	pills.add_child(_make_pill("📍 " + str(car_data.get("location", "UK")), Color("#EEF2F7"), Color("#334155"), 11))
	info.add_child(pills)

	var snippet := Label.new()
	snippet.text = str(car_data.get("seller_notes", ""))
	snippet.autowrap_mode = TextServer.AUTOWRAP_WORD
	snippet.max_lines_visible = 2
	snippet.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	snippet.add_theme_font_size_override("font_size", 13)
	snippet.add_theme_color_override("font_color", Color("#4B5563"))
	info.add_child(snippet)

	var seller := Label.new()
	seller.text = "🏪 %s  •  AutoBarter Checked-ish" % str(car_data.get("seller_handle", "Dealer"))
	seller.add_theme_font_size_override("font_size", 12)
	seller.add_theme_color_override("font_color", Color("#64748B"))
	info.add_child(seller)

	# Right price + rating + CTA
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(168, 0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 8)
	row.add_child(right)

	var price := Label.new()
	price.text = "£" + _format_miles(int(car_data.get("current_asking", car_data["price"])))
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price.add_theme_font_size_override("font_size", 24)
	price.add_theme_color_override("font_color", Color("#111827"))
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
	r_wrap.add_child(_make_pill(rating, r_bg, Color.WHITE, 11))
	right.add_child(r_wrap)

	var btn := _make_styled_button("View Car →", Color("#D61F3C"), Color("#B91C1C"), Color.WHITE, 8)
	btn.custom_minimum_size = Vector2(150, 36)
	right.add_child(btn)

func _build_ebanger_card() -> void:
	custom_minimum_size = Vector2(0, 168)
	panel.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#E2E5E9"), 6, 14, 12, 1))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)

	# Thumbnail with salvage / auction tag
	var thumb_wrap := Control.new()
	thumb_wrap.custom_minimum_size = Vector2(198, 138)
	row.add_child(thumb_wrap)

	var thumb := TextureRect.new()
	thumb.set_anchors_preset(Control.PRESET_FULL_RECT)
	thumb.texture = _load_car_texture(car_data)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb_wrap.add_child(thumb)
	_hero_thumb = thumb
	_attach_photo_count_badge(thumb_wrap)

	var tag_row := HBoxContainer.new()
	tag_row.position = Vector2(6, 6)
	tag_row.add_theme_constant_override("separation", 4)
	thumb_wrap.add_child(tag_row)
	if str(car_data.get("source_type", "")) == "salvage_auction":
		tag_row.add_child(_make_pill("🔨 SALVAGE LOT", Color("#F5AF02"), Color("#111827"), 10))
	else:
		tag_row.add_child(_make_pill("NO RESERVE", Color("#0064D2"), Color.WHITE, 10))
	if bool(car_data.get("inspected", false)):
		tag_row.add_child(_make_pill("✓ INSPECTED", Color("#16A34A"), Color.WHITE, 10))

	# Middle column
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 5)
	row.add_child(info)

	var title := Label.new()
	title.text = str(car_data.get("title", car_data.get("name", "Vehicle")))
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("#0654BA"))
	info.add_child(title)

	var fuel_txt := "Electric" if str(car_data.get("fuel", "ice")) == "ev" else "Petrol/Diesel"
	var sub := Label.new()
	sub.text = "Pre-owned • %s • %s miles • Collection in person (%s)" % [fuel_txt, _format_miles(int(car_data.get("mileage", 60000))), str(car_data.get("location", "UK"))]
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

	var seller := Label.new()
	seller.text = "Seller: %s  •  👀 %d watchers" % [str(car_data.get("seller_handle", "spares_king_uk (96%)")), int(car_data.get("watchers", 14))]
	seller.add_theme_font_size_override("font_size", 12)
	seller.add_theme_color_override("font_color", Color("#6B7280"))
	info.add_child(seller)

	# Right auction column
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(178, 0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 5)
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
	post_lbl.text = "or Best Offer • Bring a trailer"
	post_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	post_lbl.add_theme_font_size_override("font_size", 11)
	post_lbl.add_theme_color_override("font_color", Color("#6B7280"))
	right.add_child(post_lbl)

	var btn := _make_styled_button("Bid / Buy It Now", Color("#3665F3"), Color("#2750CC"), Color.WHITE, 18)
	btn.custom_minimum_size = Vector2(158, 34)
	right.add_child(btn)

func _build_facebarge_card() -> void:
	custom_minimum_size = Vector2(270, 312)
	panel.add_theme_stylebox_override("panel", _make_box(Color("#FFFFFF"), Color("#DADDE1"), 10, 0, 0, 1))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	panel.add_child(v)

	# Full-bleed top photo
	var thumb_wrap := Control.new()
	thumb_wrap.custom_minimum_size = Vector2(0, 152)
	v.add_child(thumb_wrap)

	var thumb := TextureRect.new()
	thumb.set_anchors_preset(Control.PRESET_FULL_RECT)
	thumb.texture = _load_car_texture(car_data)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb_wrap.add_child(thumb)
	_hero_thumb = thumb
	_attach_photo_count_badge(thumb_wrap)

	var tag_row := HBoxContainer.new()
	tag_row.position = Vector2(8, 8)
	tag_row.add_theme_constant_override("separation", 5)
	thumb_wrap.add_child(tag_row)
	if str(car_data.get("source_type", "")) == "barn_find":
		tag_row.add_child(_make_pill("🏚️ BARN FIND", Color("#92400E"), Color("#FEF3C7"), 10))
	elif str(car_data.get("fuel", "ice")) == "ev":
		tag_row.add_child(_make_pill("⚡ EV", Color("#1877F2"), Color.WHITE, 10))
	if bool(car_data.get("inspected", false)):
		tag_row.add_child(_make_pill("✓ INSPECTED", Color("#16A34A"), Color.WHITE, 10))

	# Body padding
	var body_m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		body_m.add_theme_constant_override("margin_" + side, 11)
	v.add_child(body_m)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	body_m.add_child(body)

	var price := Label.new()
	price.text = "£" + _format_miles(int(car_data.get("current_asking", car_data["price"])))
	price.add_theme_font_size_override("font_size", 20)
	price.add_theme_color_override("font_color", Color("#050505"))
	body.add_child(price)

	var title := Label.new()
	title.text = str(car_data.get("name", "Vehicle"))
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color("#1C1E21"))
	body.add_child(title)

	var loc := Label.new()
	loc.text = "%s • %s • %s mi" % [str(car_data.get("location", "UK")), str(car_data.get("listed_ago", "Listed today")), _format_miles(int(car_data.get("mileage", 60000)))]
	loc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	loc.add_theme_font_size_override("font_size", 12)
	loc.add_theme_color_override("font_color", Color("#65676B"))
	body.add_child(loc)

	var seller := Label.new()
	seller.text = "👤 %s" % str(car_data.get("seller_handle", "Big Bazza"))
	seller.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	seller.add_theme_font_size_override("font_size", 12)
	seller.add_theme_color_override("font_color", Color("#65676B"))
	body.add_child(seller)

	var btn := _make_styled_button("💬 View / Message Seller", Color("#1877F2"), Color("#166FE5"), Color.WHITE, 7)
	btn.custom_minimum_size = Vector2(0, 32)
	body.add_child(btn)
