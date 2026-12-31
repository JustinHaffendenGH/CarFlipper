extends Control

@onready var back_button: Button = $VBox/TopNav/Margin/HBox/BackButton
@onready var projects_list: VBoxContainer = $VBox/Scroll/Margin/ProjectsList

func _ready() -> void:
	back_button.pressed.connect(func(): get_tree().change_scene_to_file("res://garage_hub.tscn"))
	_populate_list()

func _populate_list() -> void:
	for child in projects_list.get_children():
		child.queue_free()
		
	if Global.past_projects.size() == 0:
		var lbl = Label.new()
		lbl.text = "You haven't sold any cars yet."
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		projects_list.add_child(lbl)
		return
		
	for car in Global.past_projects:
		var panel = PanelContainer.new()
		var margin = MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 20)
		margin.add_theme_constant_override("margin_top", 20)
		margin.add_theme_constant_override("margin_right", 20)
		margin.add_theme_constant_override("margin_bottom", 20)
		panel.add_child(margin)
		
		var vbox = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 10)
		margin.add_child(vbox)
		
		# Header
		var title = Label.new()
		title.text = car["name"]
		title.add_theme_font_size_override("font_size", 22)
		title.add_theme_color_override("font_color", Color.GOLD)
		vbox.add_child(title)
		_add_snapshot_strip(vbox, car)
		
		# Finance Breakdown
		var purchase = car.get("purchase_price", 0.0)
		var cleaning = car.get("cleaning_spent", 0.0)
		var fluids = car.get("fluids_spent", 0.0)
		var parts = car.get("parts_spent", 0.0)
		var cosmetics = car.get("cosmetics_spent", 0.0)
		var total_cost = purchase + cleaning + fluids + parts + cosmetics
		var sold_price = car.get("sold_price", 0.0)
		var profit = sold_price - total_cost
		
		var finances = Label.new()
		finances.text = "FINANCIAL BREAKDOWN:\n"
		finances.text += "- Purchase Price: £" + str(int(purchase)) + "\n"
		finances.text += "- Cleaning Cost: £" + str(int(cleaning)) + "\n"
		finances.text += "- Fluids Cost: £" + str(int(fluids)) + "\n"
		finances.text += "- Parts Cost: £" + str(int(parts)) + "\n"
		if cosmetics > 0.0:
			finances.text += "- Cosmetics Cost: £" + str(int(cosmetics)) + "\n"
		finances.text += "-------------------------\n"
		finances.text += "Total Spent: £" + str(int(total_cost)) + "\n"
		finances.text += "Sold For: £" + str(int(sold_price)) + "\n"
		finances.text += "PROFIT: £" + str(int(profit))
		
		if profit >= 0:
			finances.add_theme_color_override("font_color", Color(0.5, 1.0, 0.5))
		else:
			finances.add_theme_color_override("font_color", Color(1.0, 0.5, 0.5))
			
		vbox.add_child(finances)
		
		# Parts Fixed
		var repaired = car.get("parts_repaired", [])
		if repaired.size() > 0:
			var parts_lbl = Label.new()
			var p_names = []
			for p in repaired:
				p_names.append(p.replace("_", " ").capitalize())
			parts_lbl.text = "Parts Replaced: " + ", ".join(p_names)
			parts_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
			parts_lbl.add_theme_color_override("font_color", Color.LIGHT_GRAY)
			vbox.add_child(parts_lbl)
		
		projects_list.add_child(panel)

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
