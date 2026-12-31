extends Control

# Inventory (cars in garage), Active Listings (For Sale), and Parts & Deliveries.

var _tab_btns: Array[Button] = []
var _tab_pages: Array[Control] = []
var _current_tab: int = 0

var _funds_lbl: Label
var _bays_lbl: Label
var _sale_lbl: Label
var _rep_lbl: Label

var garage_list: VBoxContainer
var sale_list: VBoxContainer
var parts_list: VBoxContainer

func _ready() -> void:
	theme = UITheme.build_theme()

	var bg := ColorRect.new()
	bg.color = UITheme.BG_DEEP
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	# --- TOP BAR ---
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL_GLASS, UITheme.BORDER, 0, 1, 20, 12))
	root.add_child(top)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	top.add_child(hbox)

	var title := Label.new()
	title.text = "Inventory & Sales"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	hbox.add_child(title)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(sp)

	_funds_lbl = _add_stat_pill(hbox, "FUNDS", "£0", UITheme.SUCCESS)
	_bays_lbl = _add_stat_pill(hbox, "BAYS", "0/1", UITheme.ACCENT)
	_sale_lbl = _add_stat_pill(hbox, "FOR SALE", "0", UITheme.WARNING)
	_rep_lbl = _add_stat_pill(hbox, "REP", "2.5/5", UITheme.GOLD)

	var back := Button.new()
	back.text = "← Back to Garage"
	back.custom_minimum_size = Vector2(142, 34)
	UITheme.style_button(back, "secondary", 8, 14, 6)
	back.pressed.connect(func(): get_tree().change_scene_to_file(ScenePaths.GARAGE_HUB))
	hbox.add_child(back)

	# --- SEGMENTED TAB BAR ---
	var tab_wrap := MarginContainer.new()
	tab_wrap.add_theme_constant_override("margin_left", 28)
	tab_wrap.add_theme_constant_override("margin_right", 28)
	tab_wrap.add_theme_constant_override("margin_top", 16)
	tab_wrap.add_theme_constant_override("margin_bottom", 6)
	root.add_child(tab_wrap)

	var tab_bar := UITheme.make_card(Color(0.045, 0.062, 0.090, 0.85), UITheme.BORDER, 10, 5, 5)
	tab_wrap.add_child(tab_bar)
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	tab_bar.add_child(tab_row)

	var body_holder := Control.new()
	body_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body_holder)

	_tab_btns.clear()
	_tab_pages.clear()
	var names := ["In Garage", "For Sale (AutoTrader)", "Parts & Deliveries"]
	for i in range(names.size()):
		var btn := Button.new()
		btn.text = names[i]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 36)
		btn.add_theme_font_size_override("font_size", 14)
		btn.pressed.connect(_switch_tab.bind(i))
		tab_row.add_child(btn)
		_tab_btns.append(btn)

	garage_list = _make_tab(body_holder)
	sale_list = _make_tab(body_holder)
	parts_list = _make_tab(body_holder)
	_switch_tab(0)
	refresh()

func _add_stat_pill(parent: Node, caption: String, initial_val: String, color: Color) -> Label:
	var p := UITheme.make_card(UITheme.CARD_BG, UITheme.BORDER, 8, 10, 5)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var cap := UITheme.make_section_title(caption, 10)
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(cap)
	var val := Label.new()
	val.text = initial_val
	val.add_theme_font_size_override("font_size", 13)
	val.add_theme_color_override("font_color", color.lerp(Color.WHITE, 0.22))
	h.add_child(val)
	p.add_child(h)
	parent.add_child(p)
	return val

func _switch_tab(idx: int) -> void:
	_current_tab = idx
	for i in range(_tab_pages.size()):
		_tab_pages[i].visible = (i == idx)
	for i in range(_tab_btns.size()):
		UITheme.style_button(_tab_btns[i], "pill_active" if i == idx else "ghost", 8, 12, 6)

func _make_tab(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	_tab_pages.append(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 24)
	scroll.add_child(margin)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 14)
	margin.add_child(list)
	return list

func _fmt(val: float) -> String:
	var n := int(round(absf(val)))
	var s := str(n)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return ("-" if val < 0.0 else "") + out

func refresh() -> void:
	_funds_lbl.text = "£%s" % _fmt(Global.player_money)
	_bays_lbl.text = "%d/%d" % [Global.get_occupied_bay_count(), Global.garage_capacity]
	_sale_lbl.text = "%d" % Global.listed_cars.size()
	_rep_lbl.text = "%.1f/5.0" % Global.trader_reputation

	if _tab_btns.size() >= 3:
		_tab_btns[0].text = "In Garage (%d)" % Global.get_occupied_bay_count()
		_tab_btns[1].text = "For Sale (%d)" % Global.listed_cars.size()
		_tab_btns[2].text = "Parts & Deliveries (%d)" % Global.pending_orders.size()

	_populate_garage()
	_populate_sales()
	_populate_parts_and_deliveries()

func _clear(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()

func _total_spent(car: Dictionary) -> float:
	return float(car.get("purchase_price", 0.0)) + float(car.get("money_spent", 0.0))

func _card(parent: Node) -> VBoxContainer:
	var panel := UITheme.make_card(UITheme.CARD_BG, UITheme.BORDER, 12, 18, 16)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	parent.add_child(panel)
	return v

func _label(parent: Node, text: String, color: Color = UITheme.TEXT_PRIMARY, size: int = 14) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _add_cost_grid(parent: Node, car: Dictionary) -> void:
	var box := UITheme.make_card(Color(0.067, 0.086, 0.118, 0.85), UITheme.BORDER, 9, 12, 9)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 4)
	box.add_child(grid)

	var items := [
		["BOUGHT", "£%s" % _fmt(float(car.get("purchase_price", 0.0))), UITheme.TEXT_PRIMARY],
		["PARTS", "£%s" % _fmt(float(car.get("parts_spent", 0.0))), UITheme.TEXT_PRIMARY],
		["FLUIDS", "£%s" % _fmt(float(car.get("fluids_spent", 0.0))), UITheme.TEXT_PRIMARY],
		["CLEANING", "£%s" % _fmt(float(car.get("cleaning_spent", 0.0))), UITheme.TEXT_PRIMARY],
		["COSMETICS", "£%s" % _fmt(float(car.get("cosmetics_spent", 0.0))), UITheme.TEXT_PRIMARY],
		["TOTAL SPENT", "£%s" % _fmt(_total_spent(car)), UITheme.ACCENT],
	]
	for item in items:
		var cv := VBoxContainer.new()
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.add_theme_constant_override("separation", 1)
		cv.add_child(UITheme.make_section_title(item[0], 10))
		var vl := Label.new()
		vl.text = item[1]
		vl.add_theme_font_size_override("font_size", 14)
		vl.add_theme_color_override("font_color", item[2])
		cv.add_child(vl)
		grid.add_child(cv)
	parent.add_child(box)

func _load_snapshot_texture(path: String) -> Texture2D:
	if path == "" or not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if not img or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)

func _add_snapshot_strip(parent: Node, car: Dictionary) -> void:
	var before_tex := _load_snapshot_texture(str(car.get("before_snapshot", "")))
	var after_tex := _load_snapshot_texture(str(car.get("after_snapshot", "")))
	if not before_tex and not after_tex:
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	for entry in [["BEFORE", before_tex, UITheme.WARNING], ["AFTER", after_tex, UITheme.SUCCESS]]:
		var tex: Texture2D = entry[1]
		if not tex:
			continue
		var frame := UITheme.make_card(Color(0.05, 0.07, 0.10, 0.95), UITheme.BORDER, 9, 6, 6)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 5)
		var rect := TextureRect.new()
		rect.texture = tex
		rect.custom_minimum_size = Vector2(210, 118)
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		box.add_child(rect)
		var b_row := HBoxContainer.new()
		b_row.alignment = BoxContainer.ALIGNMENT_CENTER
		b_row.add_child(UITheme.make_badge(str(entry[0]), entry[2], 10))
		box.add_child(b_row)
		frame.add_child(box)
		row.add_child(frame)
	parent.add_child(row)

func _populate_garage() -> void:
	_clear(garage_list)
	for i in range(Global.garage_capacity):
		var car: Dictionary = Global.garage_cars[i]
		var v := _card(garage_list)
		if car.is_empty():
			_label(v, "Bay %d  ·  Empty Slot" % (i + 1), UITheme.TEXT_DIM, 16)
			_label(v, "Visit the Marketplace to purchase a project vehicle.", UITheme.TEXT_DIM, 12)
			continue

		var ready := bool(car.get("is_fully_repaired", false))
		var is_ev := str(car.get("fuel", "ice")) == "ev"

		var hdr := HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 10)
		var left_v := VBoxContainer.new()
		left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left_v.add_theme_constant_override("separation", 5)

		var badges := HBoxContainer.new()
		badges.add_theme_constant_override("separation", 6)
		badges.add_child(UITheme.make_badge("BAY %d" % (i + 1), UITheme.ACCENT, 10))
		badges.add_child(UITheme.make_badge("EV" if is_ev else "ICE", UITheme.ACCENT if is_ev else UITheme.TEXT_MUTED, 10))
		badges.add_child(UITheme.make_badge("READY TO SELL" if ready else "NEEDS WORK", UITheme.SUCCESS if ready else UITheme.WARNING, 10))
		if bool(car.get("roadworthy_verified", false)):
			badges.add_child(UITheme.make_badge("ROADWORTHY +6%", UITheme.SUCCESS, 10))
		left_v.add_child(badges)

		_label(left_v, str(car.get("name", "Vehicle")), UITheme.TEXT_PRIMARY, 19)
		_label(left_v, "%s miles  ·  %s  ·  Est. Market Value: £%s" % [
			_fmt(float(car.get("mileage", 0))),
			str(car.get("location", "UK")),
			_fmt(float(car.get("resale_value", 0.0))),
		], UITheme.TEXT_MUTED, 13)
		hdr.add_child(left_v)

		var btn := Button.new()
		btn.text = "Work on Vehicle"
		btn.custom_minimum_size = Vector2(150, 40)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UITheme.style_button(btn, "success" if ready else "primary", 8, 14, 8)
		btn.pressed.connect(func():
			Global.select_bay(i)
			get_tree().change_scene_to_file(ScenePaths.WORKSHOP))
		hdr.add_child(btn)
		v.add_child(hdr)

		_add_cost_grid(v, car)

func _populate_sales() -> void:
	_clear(sale_list)
	if Global.listed_cars.is_empty():
		var empty := _card(sale_list)
		_label(empty, "No vehicles currently listed for sale.", UITheme.TEXT_PRIMARY, 16)
		_label(empty, "Finish repairs in the 3D workshop and list a car to start receiving offers.", UITheme.TEXT_MUTED, 13)
		return

	for car in Global.listed_cars:
		var v := _card(sale_list)
		var asking := float(car.get("asking_price", 0.0))
		var spent := _total_spent(car)
		var margin := asking - spent

		var hdr := HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 12)
		var left_v := VBoxContainer.new()
		left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left_v.add_theme_constant_override("separation", 4)

		var b_row := HBoxContainer.new()
		b_row.add_theme_constant_override("separation", 6)
		b_row.add_child(UITheme.make_badge("LISTED", UITheme.ACCENT, 10))
		if bool(car.get("roadworthy_verified", false)):
			b_row.add_child(UITheme.make_badge("VERIFIED ROADWORTHY", UITheme.SUCCESS, 10))
		left_v.add_child(b_row)

		_label(left_v, str(car.get("name", "Vehicle")), UITheme.TEXT_PRIMARY, 20)
		_label(left_v, "%s miles  ·  %s" % [_fmt(float(car.get("mileage", 0))), str(car.get("location", "UK"))], UITheme.TEXT_MUTED, 13)
		hdr.add_child(left_v)

		var price_box := VBoxContainer.new()
		price_box.alignment = BoxContainer.ALIGNMENT_CENTER
		price_box.add_theme_constant_override("separation", 4)
		var ask_lbl := Label.new()
		ask_lbl.text = "£%s" % _fmt(asking)
		ask_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ask_lbl.add_theme_font_size_override("font_size", 24)
		ask_lbl.add_theme_color_override("font_color", UITheme.ACCENT)
		price_box.add_child(ask_lbl)
		var m_wrap := HBoxContainer.new()
		m_wrap.alignment = BoxContainer.ALIGNMENT_END
		m_wrap.add_child(UITheme.make_badge(
			("+" if margin >= 0 else "-") + "£%s Est. Profit" % _fmt(absf(margin)),
			UITheme.SUCCESS if margin >= 0 else UITheme.DANGER,
			10
		))
		price_box.add_child(m_wrap)
		hdr.add_child(price_box)
		v.add_child(hdr)

		_add_snapshot_strip(v, car)
		_add_cost_grid(v, car)

		var manage_row := HBoxContainer.new()
		manage_row.add_theme_constant_override("separation", 8)
		var price_input := LineEdit.new()
		price_input.text = str(int(asking))
		price_input.placeholder_text = "New £"
		price_input.custom_minimum_size = Vector2(130, 34)
		manage_row.add_child(price_input)

		var update_btn := Button.new()
		update_btn.text = "Update Price"
		update_btn.custom_minimum_size = Vector2(120, 34)
		UITheme.style_button(update_btn, "primary", 7, 12, 6)
		update_btn.pressed.connect(func():
			var raw := price_input.text.strip_edges()
			if raw.is_valid_float() or raw.is_valid_int():
				var val := raw.to_float()
				if val >= 50.0 and Global.update_listed_price(str(car["id"]), val):
					refresh()
		)
		manage_row.add_child(update_btn)

		var delist_btn := Button.new()
		var can_delist := Global.has_empty_bay()
		delist_btn.text = "Delist to Garage" if can_delist else "Garage Full"
		delist_btn.disabled = not can_delist
		delist_btn.custom_minimum_size = Vector2(136, 34)
		UITheme.style_button(delist_btn, "ghost", 7, 12, 6)
		delist_btn.pressed.connect(func():
			if Global.delist_car(str(car["id"])) != -1:
				refresh()
		)
		manage_row.add_child(delist_btn)
		v.add_child(manage_row)

		var offers := []
		for m in Global.messages:
			if m["car_id"] == car["id"] and m["amount"] > 0:
				offers.append(m)

		v.add_child(HSeparator.new())
		v.add_child(UITheme.make_section_title("Buyer Offers (%d)" % offers.size(), 11))
		if offers.is_empty():
			_label(v, "No offers yet. End the day to receive buyer enquiries.", UITheme.TEXT_MUTED, 13)
		for o in offers:
			var o_card := UITheme.make_card(Color(0.067, 0.086, 0.118, 0.85), UITheme.BORDER, 8, 12, 8)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			o_card.add_child(row)

			var profit := float(o["amount"]) - spent
			var l := Label.new()
			l.text = "%s offers £%s" % [str(o["name"]), _fmt(float(o["amount"]))]
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.add_theme_font_size_override("font_size", 14)
			l.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
			row.add_child(l)

			row.add_child(UITheme.make_badge(
				("+" if profit >= 0 else "-") + "£%s" % _fmt(absf(profit)),
				UITheme.SUCCESS if profit >= 0 else UITheme.DANGER,
				10
			))

			if not bool(o.get("countered", false)):
				var counter_input := LineEdit.new()
				counter_input.text = str(int(o["amount"]) + 150)
				counter_input.placeholder_text = "£"
				counter_input.custom_minimum_size = Vector2(90, 32)
				row.add_child(counter_input)
				var counter_btn := Button.new()
				counter_btn.text = "Counter"
				UITheme.style_button(counter_btn, "accent", 7, 10, 5)
				counter_btn.pressed.connect(func():
					var raw := counter_input.text.strip_edges()
					if raw.is_valid_float() or raw.is_valid_int():
						var res := Global.counter_offer(o, raw.to_float())
						Global.show_save_popup(str(res.get("message", "")))
						refresh()
				)
				row.add_child(counter_btn)

			var accept := Button.new()
			accept.text = "Accept"
			UITheme.style_button(accept, "success", 7, 12, 5)
			accept.pressed.connect(_accept.bind(o))
			row.add_child(accept)

			var decline := Button.new()
			decline.text = "Decline"
			UITheme.style_button(decline, "danger", 7, 12, 5)
			decline.pressed.connect(_decline.bind(o))
			row.add_child(decline)

			v.add_child(o_card)

func _accept(msg: Dictionary) -> void:
	if Global.accept_offer(msg):
		refresh()

func _decline(msg: Dictionary) -> void:
	if Global.decline_offer(msg):
		refresh()

func _populate_parts_and_deliveries() -> void:
	_clear(parts_list)

	var stock_card := _card(parts_list)
	stock_card.add_child(UITheme.make_section_title("Owned Spare Parts", 12))
	var has_stock := false
	var keys := Global.part_inventory.keys()
	keys.sort()
	for raw_key in keys:
		var count := int(Global.part_inventory[raw_key])
		if count <= 0:
			continue
		has_stock = true
		var key_str := str(raw_key)
		var is_used := key_str.ends_with("_used")
		var clean_name := (key_str.trim_suffix("_used")).replace("_", " ").capitalize()

		var item_card := UITheme.make_card(Color(0.067, 0.086, 0.118, 0.85), UITheme.BORDER, 8, 12, 8)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		item_card.add_child(row)

		var name_lbl := Label.new()
		name_lbl.text = clean_name
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 14)
		row.add_child(name_lbl)

		row.add_child(UITheme.make_badge("USED" if is_used else "NEW OEM", UITheme.WARNING if is_used else UITheme.SUCCESS, 10))
		row.add_child(UITheme.make_badge("× %d" % count, UITheme.ACCENT, 10))
		stock_card.add_child(item_card)
	if not has_stock:
		_label(stock_card, "No spare parts in stock yet. Order parts from the 3D workshop.", UITheme.TEXT_MUTED, 13)

	var order_card := _card(parts_list)
	order_card.add_child(UITheme.make_section_title("Incoming Deliveries (%d)" % Global.pending_orders.size(), 12))
	if Global.pending_orders.is_empty():
		_label(order_card, "No deliveries currently in transit.", UITheme.TEXT_MUTED, 13)
	else:
		for order in Global.pending_orders:
			var p_name := str(order.get("part_name", "part")).replace("_", " ").capitalize()
			var is_used := bool(order.get("is_used", false))
			var eta_day := int(order.get("arrival_day", Global.current_day))
			var eta_time := Global.format_time(int(order.get("arrival_time_mins", 480)))
			var car_label := ""
			var cid := str(order.get("car_id", ""))
			if cid != "":
				for c in Global.garage_cars:
					if str(c.get("id", "")) == cid:
						car_label = "  ·  For %s" % str(c.get("name", ""))
						break

			var item_card := UITheme.make_card(Color(0.067, 0.086, 0.118, 0.85), UITheme.BORDER, 8, 12, 8)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			item_card.add_child(row)

			var info_v := VBoxContainer.new()
			info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var nl := Label.new()
			nl.text = p_name
			nl.add_theme_font_size_override("font_size", 14)
			info_v.add_child(nl)
			if car_label != "":
				var cl := Label.new()
				cl.text = car_label.strip_edges()
				cl.add_theme_font_size_override("font_size", 12)
				cl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
				info_v.add_child(cl)
			row.add_child(info_v)

			row.add_child(UITheme.make_badge("USED" if is_used else "NEW", UITheme.WARNING if is_used else UITheme.SUCCESS, 10))
			row.add_child(UITheme.make_badge("Day %d · %s" % [eta_day, eta_time], UITheme.ACCENT, 10))
			order_card.add_child(item_card)
