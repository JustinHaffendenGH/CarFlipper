extends Control

@onready var back_button: Button = $VBox/TopNav/Margin/HBox/BackButton
@onready var projects_list: VBoxContainer = $VBox/Scroll/Margin/ProjectsList

var _summary_strip: HBoxContainer = null

func _ready() -> void:
	theme = UITheme.build_theme()

	var bg := get_node_or_null("Background") as ColorRect
	if bg:
		bg.color = UITheme.BG_DEEP

	var top_nav := get_node_or_null("VBox/TopNav") as PanelContainer
	if top_nav:
		top_nav.add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL_GLASS, UITheme.BORDER, 0, 1, 12, 8))

	var title_lbl := get_node_or_null("VBox/TopNav/Margin/HBox/Title") as Label
	if title_lbl:
		title_lbl.text = "Past Projects"
		title_lbl.add_theme_font_size_override("font_size", 20)
		title_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)

	back_button.text = "← Back to Garage"
	back_button.custom_minimum_size = Vector2(142, 34)
	UITheme.style_button(back_button, "secondary", 8, 14, 6)
	back_button.pressed.connect(func(): get_tree().change_scene_to_file(ScenePaths.GARAGE_HUB))

	# Insert lifetime KPI summary strip below TopNav
	var vbox := $VBox as VBoxContainer
	var strip_wrap := MarginContainer.new()
	strip_wrap.add_theme_constant_override("margin_left", 40)
	strip_wrap.add_theme_constant_override("margin_right", 40)
	strip_wrap.add_theme_constant_override("margin_top", 16)
	strip_wrap.add_theme_constant_override("margin_bottom", 4)
	_summary_strip = HBoxContainer.new()
	_summary_strip.add_theme_constant_override("separation", 12)
	strip_wrap.add_child(_summary_strip)
	vbox.add_child(strip_wrap)
	vbox.move_child(strip_wrap, 1)

	_populate_list()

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

func _build_summary_strip() -> void:
	if not is_instance_valid(_summary_strip):
		return
	for c in _summary_strip.get_children():
		c.queue_free()

	var total_invested := 0.0
	var total_revenue := 0.0
	var best_profit := -INF
	var has_any := not Global.past_projects.is_empty()
	for car in Global.past_projects:
		var spent := float(car.get("purchase_price", 0.0)) + float(car.get("cleaning_spent", 0.0)) + float(car.get("fluids_spent", 0.0)) + float(car.get("parts_spent", 0.0)) + float(car.get("cosmetics_spent", 0.0))
		var sold := float(car.get("sold_price", 0.0))
		total_invested += spent
		total_revenue += sold
		best_profit = maxf(best_profit, sold - spent)
	var net_profit := total_revenue - total_invested

	var stats := [
		["CARS FLIPPED", str(Global.past_projects.size()), UITheme.ACCENT],
		["TOTAL INVESTED", "£%s" % _fmt(total_invested), UITheme.TEXT_PRIMARY],
		["TOTAL REVENUE", "£%s" % _fmt(total_revenue), UITheme.TEXT_PRIMARY],
		["NET PROFIT", ("+" if net_profit >= 0.0 else "-") + "£%s" % _fmt(absf(net_profit)), UITheme.SUCCESS if net_profit >= 0.0 else UITheme.DANGER],
		["BEST FLIP", ("+" if best_profit >= 0.0 else "-") + "£%s" % _fmt(absf(best_profit)) if has_any else "—", UITheme.GOLD],
	]
	for st in stats:
		var card := UITheme.make_card(UITheme.CARD_BG, UITheme.BORDER, 10, 14, 10)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		v.add_child(UITheme.make_section_title(st[0], 10))
		var vl := Label.new()
		vl.text = st[1]
		vl.add_theme_font_size_override("font_size", 18)
		vl.add_theme_color_override("font_color", st[2])
		v.add_child(vl)
		card.add_child(v)
		_summary_strip.add_child(card)

func _populate_list() -> void:
	_build_summary_strip()
	for child in projects_list.get_children():
		child.queue_free()

	if Global.past_projects.is_empty():
		var empty_card := UITheme.make_card(UITheme.CARD_BG, UITheme.BORDER, 12, 24, 28)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		var t := Label.new()
		t.text = "No completed flips yet"
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_font_size_override("font_size", 18)
		t.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		v.add_child(t)
		var sub := Label.new()
		sub.text = "Restore a vehicle, list it for sale, and accept an offer to build your history."
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 13)
		sub.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		v.add_child(sub)
		empty_card.add_child(v)
		projects_list.add_child(empty_card)
		return

	for car in Global.past_projects:
		var card := UITheme.make_card(UITheme.CARD_BG, UITheme.BORDER, 12, 20, 18)
		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 12)
		card.add_child(vbox)

		var purchase := float(car.get("purchase_price", 0.0))
		var cleaning := float(car.get("cleaning_spent", 0.0))
		var fluids := float(car.get("fluids_spent", 0.0))
		var parts := float(car.get("parts_spent", 0.0))
		var cosmetics := float(car.get("cosmetics_spent", 0.0))
		var total_cost := purchase + cleaning + fluids + parts + cosmetics
		var sold_price := float(car.get("sold_price", 0.0))
		var profit := sold_price - total_cost

		# Header row with profit hero badge
		var hdr := HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 12)
		var title_v := VBoxContainer.new()
		title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title := Label.new()
		title.text = str(car.get("name", "Vehicle"))
		title.add_theme_font_size_override("font_size", 20)
		title.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		title_v.add_child(title)
		var sub_meta := Label.new()
		sub_meta.text = "Sold for £%s  ·  Total spent £%s" % [_fmt(sold_price), _fmt(total_cost)]
		sub_meta.add_theme_font_size_override("font_size", 13)
		sub_meta.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		title_v.add_child(sub_meta)
		hdr.add_child(title_v)

		hdr.add_child(UITheme.make_badge(
			("+" if profit >= 0.0 else "-") + "£%s PROFIT" % _fmt(absf(profit)),
			UITheme.SUCCESS if profit >= 0.0 else UITheme.DANGER,
			13
		))
		vbox.add_child(hdr)

		_add_snapshot_strip(vbox, car)

		# Structured financial breakdown grid
		var fin_box := UITheme.make_card(Color(0.067, 0.086, 0.118, 0.85), UITheme.BORDER, 9, 14, 10)
		var grid := GridContainer.new()
		grid.columns = 6
		grid.add_theme_constant_override("h_separation", 18)
		grid.add_theme_constant_override("v_separation", 4)
		fin_box.add_child(grid)
		var items := [
			["PURCHASE", "£%s" % _fmt(purchase), UITheme.TEXT_PRIMARY],
			["PARTS", "£%s" % _fmt(parts), UITheme.TEXT_PRIMARY],
			["FLUIDS", "£%s" % _fmt(fluids), UITheme.TEXT_PRIMARY],
			["CLEANING", "£%s" % _fmt(cleaning), UITheme.TEXT_PRIMARY],
			["COSMETICS", "£%s" % _fmt(cosmetics), UITheme.TEXT_PRIMARY],
			["SOLD FOR", "£%s" % _fmt(sold_price), UITheme.ACCENT],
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
		vbox.add_child(fin_box)

		# Parts replaced pill tags
		var repaired: Array = car.get("parts_repaired", [])
		if not repaired.is_empty():
			var p_row := HFlowContainer.new()
			p_row.add_theme_constant_override("h_separation", 6)
			p_row.add_theme_constant_override("v_separation", 6)
			var cap := UITheme.make_section_title("Parts Replaced:", 10)
			cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			p_row.add_child(cap)
			for p in repaired:
				p_row.add_child(UITheme.make_badge(str(p).replace("_", " ").capitalize(), UITheme.ACCENT, 10))
			vbox.add_child(p_row)

		projects_list.add_child(card)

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
