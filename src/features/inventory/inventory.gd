extends Control

# Inventory (cars in garage) + "AutoTrader"-style page for cars listed for sale.

var balance_label: Label
var tabs: TabContainer
var garage_list: VBoxContainer
var sale_list: VBoxContainer
var parts_list: VBoxContainer

func _ready() -> void:
	var bg = ColorRect.new()
	bg.color = Color(0.12, 0.14, 0.16, 1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root = VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var top = PanelContainer.new()
	root.add_child(top)
	var top_margin = MarginContainer.new()
	for side in ["left", "right"]:
		top_margin.add_theme_constant_override("margin_" + side, 20)
	for side in ["top", "bottom"]:
		top_margin.add_theme_constant_override("margin_" + side, 10)
	top.add_child(top_margin)
	var hbox = HBoxContainer.new()
	top_margin.add_child(hbox)
	balance_label = Label.new()
	balance_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	balance_label.add_theme_font_size_override("font_size", 24)
	hbox.add_child(balance_label)
	var back = Button.new()
	back.text = " Back to Garage "
	back.pressed.connect(func(): get_tree().change_scene_to_file(ScenePaths.GARAGE_HUB))
	hbox.add_child(back)

	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)
	garage_list = _make_tab("🚗 Inventory (In Garage)")
	sale_list = _make_tab("🏷️ For Sale (AutoTrader)")
	parts_list = _make_tab("📦 Parts & Deliveries")
	refresh()

func _make_tab(tab_name: String) -> VBoxContainer:
	var scroll = ScrollContainer.new()
	scroll.name = tab_name
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_child(scroll)
	var margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	scroll.add_child(margin)
	var list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 20)
	margin.add_child(list)
	return list

func refresh() -> void:
	balance_label.text = "Funds: £%d | Garage: %d/%d | For sale: %d | ⭐ %.1f/5.0" % [
		int(Global.player_money), Global.get_occupied_bay_count(),
		Global.garage_capacity, Global.listed_cars.size(), Global.trader_reputation]
	_populate_garage()
	_populate_sales()
	_populate_parts_and_deliveries()

func _clear(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()

func _total_spent(car: Dictionary) -> float:
	return car.get("purchase_price", 0.0) + car.get("money_spent", 0.0)

func _card(parent: Node) -> VBoxContainer:
	var panel = PanelContainer.new()
	var m = MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(m)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	parent.add_child(panel)
	return v

func _label(parent: Node, text: String, color: Color = Color.WHITE, size: int = 18) -> Label:
	var l = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _cost_breakdown(car: Dictionary) -> String:
	return "Bought for £%d  |  Parts £%d  |  Fluids £%d  |  Cleaning £%d  |  Cosmetics £%d\nTOTAL SPENT: £%d" % [
		int(car.get("purchase_price", 0.0)), int(car.get("parts_spent", 0.0)),
		int(car.get("fluids_spent", 0.0)), int(car.get("cleaning_spent", 0.0)),
		int(car.get("cosmetics_spent", 0.0)),
		int(_total_spent(car))]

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
	row.add_theme_constant_override("separation", 16)
	for entry in [["BEFORE", before_tex], ["AFTER", after_tex]]:
		var tex: Texture2D = entry[1]
		if not tex:
			continue
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		var rect := TextureRect.new()
		rect.texture = tex
		rect.custom_minimum_size = Vector2(192, 108)
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		box.add_child(rect)
		var cap := Label.new()
		cap.text = str(entry[0])
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.add_theme_font_size_override("font_size", 12)
		cap.add_theme_color_override("font_color", Color.LIGHT_GRAY)
		box.add_child(cap)
		row.add_child(box)
	parent.add_child(row)

func _populate_garage() -> void:
	_clear(garage_list)
	for i in range(Global.garage_capacity):
		var car: Dictionary = Global.garage_cars[i]
		var v = _card(garage_list)
		if car.is_empty():
			_label(v, "Bay %d - Empty" % (i + 1), Color.GRAY, 20)
			continue
		_label(v, "Bay %d: %s" % [i + 1, car["name"]], Color.GOLD, 22)
		_label(v, "%s miles | %s" % [str(car.get("mileage", "?")), car.get("location", "")], Color.LIGHT_GRAY)
		_label(v, _cost_breakdown(car))
		var ready = car.get("is_fully_repaired", false)
		_label(v, "Est. market value: £%d" % int(car.get("resale_value", 0.0)))
		if bool(car.get("roadworthy_verified", false)):
			_label(v, "✓ Verified Roadworthy (+6% Dyno Bonus)", Color(0.35, 0.95, 0.50), 15)
		_label(v, "Status: Ready to sell" if ready else "Status: Needs work",
			Color(0.5, 1, 0.5) if ready else Color(1, 0.7, 0.3))
		var btn = Button.new()
		btn.text = "Work on Vehicle"
		btn.pressed.connect(func():
			Global.select_bay(i)
			get_tree().change_scene_to_file(ScenePaths.WORKSHOP))
		v.add_child(btn)

func _populate_sales() -> void:
	_clear(sale_list)
	if Global.listed_cars.is_empty():
		_label(sale_list, "No vehicles listed for sale. Finish repairs and list a car from the workshop.", Color.GRAY, 20)
		return
	for car in Global.listed_cars:
		var v = _card(sale_list)
		var asking = car.get("asking_price", 0.0)
		var spent = _total_spent(car)
		_label(v, car["name"], Color.GOLD, 24)
		if bool(car.get("roadworthy_verified", false)):
			_label(v, "✓ Verified Roadworthy", Color(0.35, 0.95, 0.50), 15)
		_add_snapshot_strip(v, car)
		_label(v, "ASKING: £%d" % int(asking), Color(0.4, 0.8, 1.0), 26)
		_label(v, "%s miles | %s" % [str(car.get("mileage", "?")), car.get("location", "")], Color.LIGHT_GRAY)
		_label(v, _cost_breakdown(car))
		var margin = asking - spent
		_label(v, "Profit if sold at asking: £%d" % int(margin),
			Color(0.5, 1, 0.5) if margin >= 0 else Color(1, 0.5, 0.5))

		var manage_row := HBoxContainer.new()
		manage_row.add_theme_constant_override("separation", 10)
		var price_input := LineEdit.new()
		price_input.text = str(int(asking))
		price_input.placeholder_text = "New £"
		price_input.custom_minimum_size = Vector2(130, 0)
		manage_row.add_child(price_input)

		var update_btn := Button.new()
		update_btn.text = "Update Price"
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
		delist_btn.pressed.connect(func():
			if Global.delist_car(str(car["id"])) != -1:
				refresh()
		)
		manage_row.add_child(delist_btn)
		v.add_child(manage_row)

		var offers = []
		for m in Global.messages:
			if m["car_id"] == car["id"] and m["amount"] > 0:
				offers.append(m)
		_label(v, "Offers (%d):" % offers.size(), Color.WHITE, 20)
		if offers.is_empty():
			_label(v, "No offers yet. End the day to get enquiries.", Color.GRAY)
		for o in offers:
			var row = HBoxContainer.new()
			var profit = o["amount"] - spent
			var l = Label.new()
			l.text = "%s offers £%d  (profit £%d)" % [o["name"], int(o["amount"]), int(profit)]
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.add_theme_color_override("font_color", Color(0.5, 1, 0.5) if profit >= 0 else Color(1, 0.5, 0.5))
			row.add_child(l)
			if not bool(o.get("countered", false)):
				var counter_input := LineEdit.new()
				counter_input.text = str(int(o["amount"]) + 150)
				counter_input.placeholder_text = "£"
				counter_input.custom_minimum_size = Vector2(90, 0)
				row.add_child(counter_input)
				var counter_btn := Button.new()
				counter_btn.text = "Counter"
				counter_btn.pressed.connect(func():
					var raw := counter_input.text.strip_edges()
					if raw.is_valid_float() or raw.is_valid_int():
						var res := Global.counter_offer(o, raw.to_float())
						Global.show_save_popup(str(res.get("message", "")))
						refresh()
				)
				row.add_child(counter_btn)
			var accept = Button.new()
			accept.text = "Accept"
			accept.pressed.connect(_accept.bind(o))
			row.add_child(accept)
			var decline = Button.new()
			decline.text = "Decline"
			decline.pressed.connect(_decline.bind(o))
			row.add_child(decline)
			v.add_child(row)

func _accept(msg: Dictionary) -> void:
	if Global.accept_offer(msg):
		refresh()

func _decline(msg: Dictionary) -> void:
	if Global.decline_offer(msg):
		refresh()

func _populate_parts_and_deliveries() -> void:
	_clear(parts_list)

	var stock_card := _card(parts_list)
	_label(stock_card, "Owned Spare Parts", Color.GOLD, 22)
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
		var tag := "[USED]" if is_used else "[NEW]"
		var col := Color(1.0, 0.78, 0.35) if is_used else Color(0.45, 0.95, 0.6)
		_label(stock_card, "• %s %s  × %d" % [clean_name, tag, count], col, 18)
	if not has_stock:
		_label(stock_card, "No spare parts in stock yet. Order parts from the workshop.", Color.GRAY, 17)

	var order_card := _card(parts_list)
	_label(order_card, "Incoming Deliveries (%d)" % Global.pending_orders.size(), Color(0.45, 0.85, 1.0), 22)
	if Global.pending_orders.is_empty():
		_label(order_card, "No deliveries currently in transit.", Color.GRAY, 17)
	else:
		for order in Global.pending_orders:
			var p_name := str(order.get("part_name", "part")).replace("_", " ").capitalize()
			var cond := "Used" if bool(order.get("is_used", false)) else "New"
			var eta_day := int(order.get("arrival_day", Global.current_day))
			var eta_time := Global.format_time(int(order.get("arrival_time_mins", 480)))
			var car_label := ""
			var cid := str(order.get("car_id", ""))
			if cid != "":
				for c in Global.garage_cars:
					if str(c.get("id", "")) == cid:
						car_label = " • For: %s" % str(c.get("name", ""))
						break
			_label(order_card, "• %s (%s) — Arrives Day %d at %s%s" % [p_name, cond, eta_day, eta_time, car_label], Color.WHITE, 18)
