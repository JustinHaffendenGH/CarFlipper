extends Control

const InstallMinigameScript = preload("res://src/features/minigames/install_minigame.gd")
const FluidMinigameScript = preload("res://src/features/minigames/fluid_minigame.gd")
const DiagnosticMinigameScript = preload("res://src/features/minigames/diagnostic_minigame.gd")
const IgnitionMinigameScript = preload("res://src/features/minigames/ignition_minigame.gd")
const TimingChainMinigameScript = preload("res://src/features/minigames/timing_chain_minigame.gd")
const DPFMinigameScript = preload("res://src/features/minigames/dpf_minigame.gd")
const ExhaustMinigameScript = preload("res://src/features/minigames/exhaust_minigame.gd")
const BrakeMinigameScript = preload("res://src/features/minigames/brake_minigame.gd")
const ClutchMinigameScript = preload("res://src/features/minigames/clutch_minigame.gd")
const Workshop3DScript = preload("res://src/features/workshop/workshop_3d.gd")

const WHEEL_STYLE_ORDER: Array[String] = ["stock", "sport_black", "bronze_rally", "chrome_vip"]

var active_minigame: Control = null
var filtered_templates: Array[Dictionary] = []
var selected_template: Dictionary = {}
var fuel_filter: String = "all"

# UI references
var status_label: Label
var car_search_edit: LineEdit
var car_count_label: Label
var car_list: ItemList
var filter_all_btn: Button
var filter_ice_btn: Button
var filter_ev_btn: Button

var selected_car_label: Label
var bay_option: OptionButton
var year_spin: SpinBox
var mileage_spin: SpinBox
var source_option: OptionButton
var paint_option: OptionButton
var polish_slider: HSlider
var polish_label: Label
var wheel_option: OptionButton
var dirt_spin: SpinBox
var dirt_style_option: OptionButton
var dirt_zone_option: OptionButton
var fluid_preset_option: OptionButton
var pre_scanned_check: CheckBox
var auto_parts_check: CheckBox
var fault_checkboxes: Dictionary = {}
var fault_count_label: Label

# Minigame option selectors
var brake_part_option: OptionButton
var install_part_option: OptionButton
var fluid_part_option: OptionButton
var fluid_state_option: OptionButton
var diag_mode_option: OptionButton
var mg_lift_check: CheckBox
var mg_hood_check: CheckBox
var mg_pro_check: CheckBox
var mg_mileage_use_car: CheckBox
var mg_impact_check: CheckBox

func _ready() -> void:
	Global.debug_mode = true
	Global.garage_capacity = Global.MAX_GARAGE_CAPACITY
	Global._ensure_garage_size()
	_build_ui()
	_populate_car_list()
	if not filtered_templates.is_empty():
		car_list.select(0)
		_on_car_selected(0)
	_set_status("Debug Mode ready. Save file is protected while in Debug Mode.", Color(0.95, 0.85, 0.4))

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#0F141C")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root_margin := MarginContainer.new()
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 18)
	root_margin.add_theme_constant_override("margin_right", 18)
	root_margin.add_theme_constant_override("margin_top", 14)
	root_margin.add_theme_constant_override("margin_bottom", 12)
	add_child(root_margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	root_margin.add_child(root_vbox)

	# --- TOP BAR ---
	var top_panel := PanelContainer.new()
	root_vbox.add_child(top_panel)
	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_left", 14)
	top_margin.add_theme_constant_override("margin_right", 14)
	top_margin.add_theme_constant_override("margin_top", 8)
	top_margin.add_theme_constant_override("margin_bottom", 8)
	top_panel.add_child(top_margin)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 10)
	top_margin.add_child(top_hbox)

	var title_vbox := VBoxContainer.new()
	title_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(title_vbox)

	var title := Label.new()
	title.text = "🛠 DEBUG MODE — Sandbox"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
	title_vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Spawn any car, set exact faults, and launch any minigame. Career save file will NOT be overwritten."
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", Color(0.68, 0.74, 0.82))
	title_vbox.add_child(subtitle)

	var ws_btn := _make_btn("Open 3D Workshop", func(): _open_workshop_with_current_bay())
	var hub_btn := _make_btn("Garage Hub", func(): get_tree().change_scene_to_file(ScenePaths.GARAGE_HUB))
	var mkt_btn := _make_btn("Marketplace", func(): get_tree().change_scene_to_file(ScenePaths.MARKETPLACE))
	var exit_btn := _make_btn("Exit to Main Menu", func(): Global.exit_debug_mode())
	exit_btn.add_theme_color_override("font_color", Color(1.0, 0.55, 0.5))
	top_hbox.add_child(ws_btn)
	top_hbox.add_child(hub_btn)
	top_hbox.add_child(mkt_btn)
	top_hbox.add_child(exit_btn)

	# --- 3-COLUMN MAIN AREA ---
	var main_hbox := HBoxContainer.new()
	main_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_hbox.add_theme_constant_override("separation", 12)
	root_vbox.add_child(main_hbox)

	_build_car_browser_col(main_hbox)
	_build_car_config_col(main_hbox)
	_build_minigame_col(main_hbox)

	# --- STATUS BAR ---
	var status_panel := PanelContainer.new()
	root_vbox.add_child(status_panel)
	var status_margin := MarginContainer.new()
	status_margin.add_theme_constant_override("margin_left", 12)
	status_margin.add_theme_constant_override("margin_right", 12)
	status_margin.add_theme_constant_override("margin_top", 6)
	status_margin.add_theme_constant_override("margin_bottom", 6)
	status_panel.add_child(status_margin)

	status_label = Label.new()
	status_label.text = "Ready."
	status_label.add_theme_font_size_override("font_size", 14)
	status_margin.add_child(status_label)

func _build_car_browser_col(parent: HBoxContainer) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 0.30
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)

	var m := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 12)
	panel.add_child(m)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)

	var hdr := Label.new()
	hdr.text = "1. All Cars"
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", Color("#7CC4FA"))
	v.add_child(hdr)

	car_search_edit = LineEdit.new()
	car_search_edit.placeholder_text = "Search make or model..."
	car_search_edit.clear_button_enabled = true
	car_search_edit.text_changed.connect(func(_t): _populate_car_list())
	v.add_child(car_search_edit)

	var filter_hbox := HBoxContainer.new()
	filter_hbox.add_theme_constant_override("separation", 6)
	v.add_child(filter_hbox)

	filter_all_btn = _make_btn("All", func(): _set_fuel_filter("all"))
	filter_all_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_ice_btn = _make_btn("ICE", func(): _set_fuel_filter("ice"))
	filter_ice_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_ev_btn = _make_btn("EV", func(): _set_fuel_filter("ev"))
	filter_ev_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_hbox.add_child(filter_all_btn)
	filter_hbox.add_child(filter_ice_btn)
	filter_hbox.add_child(filter_ev_btn)

	car_count_label = Label.new()
	car_count_label.add_theme_font_size_override("font_size", 12)
	car_count_label.add_theme_color_override("font_color", Color(0.65, 0.72, 0.8))
	v.add_child(car_count_label)

	car_list = ItemList.new()
	car_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	car_list.item_selected.connect(_on_car_selected)
	v.add_child(car_list)

	var rand_btn := _make_btn("🎲 Pick Random Car", func():
		if not filtered_templates.is_empty():
			var idx := randi() % filtered_templates.size()
			car_list.select(idx)
			car_list.ensure_current_is_visible()
			_on_car_selected(idx)
	)
	v.add_child(rand_btn)

func _build_car_config_col(parent: HBoxContainer) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 0.39
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)

	var m := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 12)
	panel.add_child(m)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)

	var hdr := Label.new()
	hdr.text = "2. Configure Car & Issues"
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", Color("#7CC4FA"))
	v.add_child(hdr)

	selected_car_label = Label.new()
	selected_car_label.text = "Select a car on the left"
	selected_car_label.add_theme_font_size_override("font_size", 15)
	selected_car_label.add_theme_color_override("font_color", Color.GOLD)
	v.add_child(selected_car_label)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)

	# Bay
	grid.add_child(_make_field_label("Target Garage Bay:"))
	bay_option = OptionButton.new()
	for i in range(Global.MAX_GARAGE_CAPACITY):
		bay_option.add_item("Bay %d" % (i + 1), i)
	bay_option.select(clampi(Global.active_bay_index, 0, Global.MAX_GARAGE_CAPACITY - 1))
	grid.add_child(bay_option)

	# Year
	grid.add_child(_make_field_label("Year:"))
	year_spin = SpinBox.new()
	year_spin.min_value = 1995
	year_spin.max_value = 2026
	year_spin.value = 2018
	grid.add_child(year_spin)

	# Mileage
	grid.add_child(_make_field_label("Mileage:"))
	mileage_spin = SpinBox.new()
	mileage_spin.min_value = 1000
	mileage_spin.max_value = 250000
	mileage_spin.step = 5000
	mileage_spin.value = 65000
	grid.add_child(mileage_spin)

	# Source type
	grid.add_child(_make_field_label("Source Type:"))
	source_option = OptionButton.new()
	source_option.add_item("Classified", 0)
	source_option.set_item_metadata(0, "classified")
	source_option.add_item("Salvage Auction", 1)
	source_option.set_item_metadata(1, "salvage_auction")
	source_option.add_item("Barn Find", 2)
	source_option.set_item_metadata(2, "barn_find")
	grid.add_child(source_option)

	# Paint
	grid.add_child(_make_field_label("Paint Color:"))
	paint_option = OptionButton.new()
	for i in range(Workshop3DScript.PAINT_NAMES.size()):
		paint_option.add_item(Workshop3DScript.PAINT_NAMES[i], i)
	grid.add_child(paint_option)

	# Polish
	polish_label = _make_field_label("Paint Polish (50%):")
	grid.add_child(polish_label)
	polish_slider = HSlider.new()
	polish_slider.min_value = 0.0
	polish_slider.max_value = 1.0
	polish_slider.step = 0.05
	polish_slider.value = 0.50
	polish_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	polish_slider.value_changed.connect(func(val): polish_label.text = "Paint Polish (%d%%):" % int(round(val * 100.0)))
	grid.add_child(polish_slider)

	# Wheel style
	grid.add_child(_make_field_label("Wheel Style:"))
	wheel_option = OptionButton.new()
	for i in range(WHEEL_STYLE_ORDER.size()):
		var w_key: String = WHEEL_STYLE_ORDER[i]
		wheel_option.add_item(str(Workshop3DScript.WHEEL_STYLES[w_key]["name"]), i)
		wheel_option.set_item_metadata(i, w_key)
	grid.add_child(wheel_option)

	# Dirt spots
	grid.add_child(_make_field_label("Dirt Spots (0–14):"))
	dirt_spin = SpinBox.new()
	dirt_spin.min_value = 0
	dirt_spin.max_value = 14
	dirt_spin.value = 0
	grid.add_child(dirt_spin)

	# Fluids
	grid.add_child(_make_field_label("Fluids Condition:"))
	fluid_preset_option = OptionButton.new()
	fluid_preset_option.add_item("Clean & Full", 0)
	fluid_preset_option.set_item_metadata(0, "ok")
	fluid_preset_option.add_item("Low Levels", 1)
	fluid_preset_option.set_item_metadata(1, "low")
	fluid_preset_option.add_item("Dirty Fluids", 2)
	fluid_preset_option.set_item_metadata(2, "dirty")
	fluid_preset_option.add_item("Low & Dirty", 3)
	fluid_preset_option.set_item_metadata(3, "empty_dirty")
	fluid_preset_option.add_item("Random", 4)
	fluid_preset_option.set_item_metadata(4, "random")
	grid.add_child(fluid_preset_option)

	var toggles_hbox := HBoxContainer.new()
	toggles_hbox.add_theme_constant_override("separation", 14)
	v.add_child(toggles_hbox)

	pre_scanned_check = CheckBox.new()
	pre_scanned_check.text = "Pre-Scanned (reveal faults)"
	pre_scanned_check.button_pressed = true
	toggles_hbox.add_child(pre_scanned_check)

	auto_parts_check = CheckBox.new()
	auto_parts_check.text = "Auto-give matching parts"
	auto_parts_check.button_pressed = true
	var auto_parts_check_spacer := auto_parts_check
	toggles_hbox.add_child(auto_parts_check_spacer)

	# Dirt style tester row for active bay car
	var dirt_test_hbox := HBoxContainer.new()
	dirt_test_hbox.add_theme_constant_override("separation", 8)
	v.add_child(dirt_test_hbox)

	dirt_test_hbox.add_child(_make_field_label("Dirt Tester:"))
	dirt_style_option = OptionButton.new()
	dirt_style_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(WorkshopCatalog.DIRT_STYLES.size()):
		var st_name: String = str(WorkshopCatalog.DIRT_STYLES[i].get("name", "dirt_%d" % i)).replace("_", " ").capitalize()
		dirt_style_option.add_item("%d: %s" % [i, st_name], i)
		dirt_style_option.set_item_metadata(i, i)
	dirt_test_hbox.add_child(dirt_style_option)

	dirt_zone_option = OptionButton.new()
	var zone_items := [
		["Auto Zone", "auto"],
		["Hood", "hood"],
		["Left Side", "left_side"],
		["Right Side", "right_side"],
		["Roof", "roof"],
		["Rear", "rear"],
	]
	for zi in range(zone_items.size()):
		dirt_zone_option.add_item(zone_items[zi][0], zi)
		dirt_zone_option.set_item_metadata(zi, zone_items[zi][1])
	dirt_test_hbox.add_child(dirt_zone_option)

	var add_one_dirt_btn := Button.new()
	add_one_dirt_btn.text = "+ Add One"
	add_one_dirt_btn.pressed.connect(_add_single_dirt_to_active_bay)
	dirt_test_hbox.add_child(add_one_dirt_btn)

	var add_all_dirt_btn := Button.new()
	add_all_dirt_btn.text = "Add All 10 Styles"
	add_all_dirt_btn.pressed.connect(_add_all_dirt_styles_to_active_bay)
	dirt_test_hbox.add_child(add_all_dirt_btn)

	var clear_dirt_btn := Button.new()
	clear_dirt_btn.text = "Clear Dirt"
	clear_dirt_btn.pressed.connect(_clear_dirt_on_active_bay)
	dirt_test_hbox.add_child(clear_dirt_btn)

	# Faults header + presets
	var fault_hdr_hbox := HBoxContainer.new()
	v.add_child(fault_hdr_hbox)
	var fault_hdr := Label.new()
	fault_hdr.text = "Issues / Faults:"
	fault_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fault_hdr.add_theme_font_size_override("font_size", 15)
	fault_hdr_hbox.add_child(fault_hdr)
	fault_count_label = Label.new()
	fault_count_label.text = "0 selected"
	fault_count_label.add_theme_font_size_override("font_size", 13)
	fault_count_label.add_theme_color_override("font_color", Color(0.75, 0.82, 0.9))
	fault_hdr_hbox.add_child(fault_count_label)

	var preset_hbox := HBoxContainer.new()
	preset_hbox.add_theme_constant_override("separation", 6)
	v.add_child(preset_hbox)
	preset_hbox.add_child(_make_btn("Clear", func(): _apply_fault_preset("clear")))
	preset_hbox.add_child(_make_btn("All", func(): _apply_fault_preset("all")))
	preset_hbox.add_child(_make_btn("Random 3", func(): _apply_fault_preset("random")))
	preset_hbox.add_child(_make_btn("Minigame Pack", func(): _apply_fault_preset("minigames")))
	preset_hbox.add_child(_make_btn("EV Faults", func(): _apply_fault_preset("ev")))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)

	var fault_grid := GridContainer.new()
	fault_grid.columns = 2
	fault_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fault_grid.add_theme_constant_override("h_separation", 8)
	fault_grid.add_theme_constant_override("v_separation", 4)
	scroll.add_child(fault_grid)

	var sorted_parts := Global.PART_POOL.keys()
	sorted_parts.sort()
	for p_name in sorted_parts:
		var p_info: Dictionary = Global.PART_POOL[p_name]
		var cb := CheckBox.new()
		cb.text = "%s (%s)" % [str(p_name).replace("_", " ").capitalize(), str(p_info.get("tool", "scanner")).left(3).to_upper()]
		cb.tooltip_text = "Part: %s | Tool: %s | Base Cost: £%d" % [p_name, p_info.get("tool", "scanner"), int(p_info.get("cost", 0))]
		cb.toggled.connect(func(_v): _update_fault_count())
		fault_grid.add_child(cb)
		fault_checkboxes[str(p_name)] = cb

	# Action buttons
	var spawn_hbox := HBoxContainer.new()
	spawn_hbox.add_theme_constant_override("separation", 8)
	v.add_child(spawn_hbox)

	var spawn_btn := _make_btn("Spawn in Bay", func(): _spawn_configured_car(false))
	spawn_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spawn_hbox.add_child(spawn_btn)

	var spawn_ws_btn := _make_btn("Spawn & Open 3D Workshop", func(): _spawn_configured_car(true))
	spawn_ws_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spawn_ws_btn.add_theme_color_override("font_color", Color(0.45, 1.0, 0.65))
	spawn_hbox.add_child(spawn_ws_btn)

	var current_hbox := HBoxContainer.new()
	current_hbox.add_theme_constant_override("separation", 8)
	v.add_child(current_hbox)

	var load_bay_btn := _make_btn("Load Issues from Active Bay", func(): _load_from_active_bay())
	load_bay_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	current_hbox.add_child(load_bay_btn)

	var apply_bay_btn := _make_btn("Apply Issues to Active Bay", func(): _apply_issues_to_active_bay())
	apply_bay_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	current_hbox.add_child(apply_bay_btn)

func _build_minigame_col(parent: HBoxContainer) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 0.31
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)

	var m := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 12)
	panel.add_child(m)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.add_child(scroll)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	scroll.add_child(v)

	var hdr := Label.new()
	hdr.text = "3. Launch Any Minigame"
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", Color("#7CC4FA"))
	v.add_child(hdr)

	var mg_opts_grid := GridContainer.new()
	mg_opts_grid.columns = 2
	mg_opts_grid.add_theme_constant_override("h_separation", 8)
	v.add_child(mg_opts_grid)
	mg_lift_check = CheckBox.new()
	mg_lift_check.text = "Lift Raised"
	mg_lift_check.button_pressed = true
	mg_opts_grid.add_child(mg_lift_check)
	mg_hood_check = CheckBox.new()
	mg_hood_check.text = "Hood Open"
	mg_hood_check.button_pressed = true
	mg_opts_grid.add_child(mg_hood_check)
	mg_pro_check = CheckBox.new()
	mg_pro_check.text = "Pro Scanner"
	mg_pro_check.button_pressed = false
	mg_opts_grid.add_child(mg_pro_check)
	mg_mileage_use_car = CheckBox.new()
	mg_mileage_use_car.text = "Use Car Mileage"
	mg_mileage_use_car.button_pressed = true
	mg_opts_grid.add_child(mg_mileage_use_car)
	mg_impact_check = CheckBox.new()
	mg_impact_check.text = "⚡ Impact Wrench"
	mg_impact_check.button_pressed = Global.has_upgrade("impact_wrench")
	mg_impact_check.toggled.connect(func(pressed: bool):
		Global.upgrades["impact_wrench"] = pressed
		_set_status("Impact Wrench %s for minigames." % ("ENABLED ⚡" if pressed else "disabled"), Color(1.0, 0.88, 0.36) if pressed else Color(0.80, 0.84, 0.90))
	)
	mg_opts_grid.add_child(mg_impact_check)

	# Dedicated minigames
	v.add_child(_make_btn("⏱ Timing Chain Minigame", func(): _launch_timing_chain()))
	v.add_child(_make_btn("💨 DPF Filter Minigame", func(): _launch_dpf()))
	v.add_child(_make_btn("🔧 Exhaust Backbox Minigame", func(): _launch_exhaust()))
	v.add_child(_make_btn("⚙ Clutch Assembly Minigame", func(): _launch_clutch()))

	# Brake / Suspension
	var brake_box := HBoxContainer.new()
	brake_box.add_theme_constant_override("separation", 6)
	v.add_child(brake_box)
	brake_part_option = OptionButton.new()
	brake_part_option.add_item("Brake Lines", 0)
	brake_part_option.set_item_metadata(0, "brake_lines")
	brake_part_option.add_item("Upper Control Arm", 1)
	brake_part_option.set_item_metadata(1, "front_upper_control_arm")
	brake_part_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brake_box.add_child(brake_part_option)
	brake_box.add_child(_make_btn("Launch", func(): _launch_brake()))

	# Standard part install / wheels
	var inst_lbl := Label.new()
	inst_lbl.text = "Standard Install / Wheels:"
	inst_lbl.add_theme_font_size_override("font_size", 13)
	inst_lbl.add_theme_color_override("font_color", Color(0.75, 0.82, 0.9))
	v.add_child(inst_lbl)

	var inst_box := HBoxContainer.new()
	inst_box.add_theme_constant_override("separation", 6)
	v.add_child(inst_box)
	install_part_option = OptionButton.new()
	install_part_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sorted_parts := Global.PART_POOL.keys()
	sorted_parts.sort()
	var idx := 0
	for p_name in sorted_parts:
		install_part_option.add_item(str(p_name).replace("_", " ").capitalize(), idx)
		install_part_option.set_item_metadata(idx, str(p_name))
		idx += 1
	install_part_option.add_item("Alloy Wheels (Wheel Swap)", idx)
	install_part_option.set_item_metadata(idx, "__wheel__")
	inst_box.add_child(install_part_option)
	inst_box.add_child(_make_btn("Launch", func(): _launch_install()))

	# Fluid service
	var fl_lbl := Label.new()
	fl_lbl.text = "Fluid Service Minigame:"
	fl_lbl.add_theme_font_size_override("font_size", 13)
	fl_lbl.add_theme_color_override("font_color", Color(0.75, 0.82, 0.9))
	v.add_child(fl_lbl)

	var fl_box := HBoxContainer.new()
	fl_box.add_theme_constant_override("separation", 6)
	v.add_child(fl_box)
	fluid_part_option = OptionButton.new()
	fluid_part_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var f_idx := 0
	for f_id in Global.FLUID_POOL.keys():
		fluid_part_option.add_item(str(Global.FLUID_POOL[f_id]["name"]), f_idx)
		fluid_part_option.set_item_metadata(f_idx, str(f_id))
		f_idx += 1
	fl_box.add_child(fluid_part_option)
	fluid_state_option = OptionButton.new()
	fluid_state_option.add_item("Low & Dirty", 0)
	fluid_state_option.add_item("Low", 1)
	fluid_state_option.add_item("Dirty", 2)
	fluid_state_option.add_item("Full & Clean", 3)
	fl_box.add_child(fluid_state_option)
	fl_box.add_child(_make_btn("Launch", func(): _launch_fluid()))

	# Diagnostics
	var dg_lbl := Label.new()
	dg_lbl.text = "Diagnostic Scan (uses configured car faults):"
	dg_lbl.add_theme_font_size_override("font_size", 13)
	dg_lbl.add_theme_color_override("font_color", Color(0.75, 0.82, 0.9))
	v.add_child(dg_lbl)

	var dg_box := HBoxContainer.new()
	dg_box.add_theme_constant_override("separation", 6)
	v.add_child(dg_box)
	diag_mode_option = OptionButton.new()
	diag_mode_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diag_mode_option.add_item("OBD Scanner", 0)
	diag_mode_option.set_item_metadata(0, "scanner")
	diag_mode_option.add_item("Multimeter", 1)
	diag_mode_option.set_item_metadata(1, "multimeter")
	dg_box.add_child(diag_mode_option)
	dg_box.add_child(_make_btn("Launch", func(): _launch_diagnostic()))

	# Ignition & Dyno
	v.add_child(_make_btn("🔑 Ignition & Dyno Test (uses configured car)", func(): _launch_ignition()))

	v.add_child(HSeparator.new())

	# Quick cheats
	var ch_hdr := Label.new()
	ch_hdr.text = "Quick Sandbox Tools"
	ch_hdr.add_theme_font_size_override("font_size", 16)
	ch_hdr.add_theme_color_override("font_color", Color("#7CC4FA"))
	v.add_child(ch_hdr)

	var ch_grid := GridContainer.new()
	ch_grid.columns = 2
	ch_grid.add_theme_constant_override("h_separation", 6)
	ch_grid.add_theme_constant_override("v_separation", 6)
	v.add_child(ch_grid)

	ch_grid.add_child(_make_btn("💰 £999,999", func():
		Global.player_money = 999999.0
		_set_status("Bank set to £999,999.", Color.GREEN)
	))
	ch_grid.add_child(_make_btn("⚡ Refill Energy", func():
		Global.player_energy = Global.max_energy
		_set_status("Energy refilled to %d/%d." % [int(Global.player_energy), int(Global.max_energy)], Color.GREEN)
	))
	ch_grid.add_child(_make_btn("📦 +5 All Parts", func():
		for p_key in Global.PART_POOL.keys():
			Global.part_inventory[p_key] = int(Global.part_inventory.get(p_key, 0)) + 5
		_set_status("Added +5 of every part to inventory.", Color.GREEN)
	))
	ch_grid.add_child(_make_btn("⭐ Unlock Upgrades", func():
		for k in Global.upgrades.keys():
			Global.upgrades[k] = true
		if is_instance_valid(mg_impact_check):
			mg_impact_check.set_pressed_no_signal(true)
		_set_status("Unlocked all workshop upgrades!", Color.GOLD)
	))
	ch_grid.add_child(_make_btn("🏢 3 Garage Bays", func():
		Global.garage_capacity = Global.MAX_GARAGE_CAPACITY
		Global._ensure_garage_size()
		_set_status("Garage expanded to %d bays." % Global.garage_capacity, Color.GREEN)
	))
	ch_grid.add_child(_make_btn("🧹 Clear Bay Car", func():
		var b := bay_option.selected
		Global.garage_cars[b] = {}
		Global.select_bay(b)
		_set_status("Cleared Bay %d." % (b + 1), Color.YELLOW)
	))

func _make_btn(text: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.pressed.connect(callback)
	return btn

func _make_field_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(0.8, 0.85, 0.92))
	return l

func _set_status(msg: String, color: Color = Color.WHITE) -> void:
	if status_label:
		status_label.text = msg
		status_label.add_theme_color_override("font_color", color)

func _set_fuel_filter(mode: String) -> void:
	fuel_filter = mode
	_populate_car_list()

func _populate_car_list() -> void:
	var query := car_search_edit.text.strip_edges().to_lower() if car_search_edit else ""
	filtered_templates.clear()
	car_list.clear()

	for t in Global.CAR_TEMPLATES:
		var t_type := str(t.get("type", "ice"))
		if fuel_filter != "all" and t_type != fuel_filter:
			continue
		var full_name := str(t.get("model", ""))
		if query != "" and not full_name.to_lower().contains(query):
			continue
		filtered_templates.append(t)
		var tag := "EV" if t_type == "ev" else "ICE"
		car_list.add_item("%s  [%s • £%d]" % [full_name, tag, int(t.get("base_value", 0))])

	car_count_label.text = "Showing %d / %d vehicles" % [filtered_templates.size(), Global.CAR_TEMPLATES.size()]
	filter_all_btn.disabled = (fuel_filter == "all")
	filter_ice_btn.disabled = (fuel_filter == "ice")
	filter_ev_btn.disabled = (fuel_filter == "ev")

func _on_car_selected(index: int) -> void:
	if index < 0 or index >= filtered_templates.size():
		return
	selected_template = filtered_templates[index]
	var tag := "EV" if str(selected_template.get("type", "ice")) == "ev" else "ICE"
	selected_car_label.text = "%s  (%s • Base £%d)" % [
		str(selected_template.get("model", "")),
		tag,
		int(selected_template.get("base_value", 0))
	]

func _get_selected_faults() -> Array:
	var out: Array = []
	for p_name in fault_checkboxes.keys():
		var cb: CheckBox = fault_checkboxes[p_name]
		if cb.button_pressed:
			out.append(p_name)
	return out

func _update_fault_count() -> void:
	if fault_count_label:
		fault_count_label.text = "%d selected" % _get_selected_faults().size()

func _apply_fault_preset(preset: String) -> void:
	for p_name in fault_checkboxes.keys():
		fault_checkboxes[p_name].button_pressed = false
	match preset:
		"clear":
			pass
		"all":
			for p_name in fault_checkboxes.keys():
				fault_checkboxes[p_name].button_pressed = true
		"random":
			var keys := fault_checkboxes.keys()
			keys.shuffle()
			for i in range(min(3, keys.size())):
				fault_checkboxes[keys[i]].button_pressed = true
		"minigames":
			for k in ["timing_chain", "dpf_filter", "exhaust_backbox", "clutch_assembly", "brake_lines", "front_upper_control_arm"]:
				if fault_checkboxes.has(k):
					fault_checkboxes[k].button_pressed = true
		"ev":
			for k in ["onboard_charger", "hv_contactor_relay", "abs_sensor_wiring", "brake_lines", "front_upper_control_arm"]:
				if fault_checkboxes.has(k):
					fault_checkboxes[k].button_pressed = true
	_update_fault_count()

func _build_car_from_ui() -> Dictionary:
	var tmpl := selected_template
	if tmpl.is_empty():
		tmpl = Global.CAR_TEMPLATES[0]
	var opts := {
		"year": int(year_spin.value),
		"mileage": int(mileage_spin.value),
		"source_type": str(source_option.get_item_metadata(source_option.selected)),
		"paint_color_idx": paint_option.selected,
		"paint_polish": polish_slider.value,
		"wheel_style": str(wheel_option.get_item_metadata(wheel_option.selected)),
		"dirt_count": int(dirt_spin.value),
		"fluid_preset": str(fluid_preset_option.get_item_metadata(fluid_preset_option.selected)),
		"faults": _get_selected_faults(),
		"pre_scanned": pre_scanned_check.button_pressed,
	}
	return Global.create_debug_car(tmpl, opts)

func _spawn_configured_car(open_workshop: bool) -> void:
	var bay_idx := clampi(bay_option.selected, 0, Global.MAX_GARAGE_CAPACITY - 1)
	var car := _build_car_from_ui()
	if auto_parts_check.button_pressed:
		for p_name in car["parts"].keys():
			Global.part_inventory[p_name] = max(int(Global.part_inventory.get(p_name, 0)), 3)
	Global.garage_cars[bay_idx] = car
	Global.select_bay(bay_idx)
	Global.player_energy = Global.max_energy
	_set_status("Spawned %s into Bay %d with %d fault(s)." % [car["name"], bay_idx + 1, car["parts"].size()], Color(0.45, 1.0, 0.65))
	if open_workshop:
		get_tree().change_scene_to_file(ScenePaths.WORKSHOP)

func _open_workshop_with_current_bay() -> void:
	if Global.current_car.is_empty():
		_spawn_configured_car(true)
	else:
		get_tree().change_scene_to_file(ScenePaths.WORKSHOP)

func _load_from_active_bay() -> void:
	var bay_idx := clampi(bay_option.selected, 0, Global.MAX_GARAGE_CAPACITY - 1)
	Global.select_bay(bay_idx)
	if Global.current_car.is_empty():
		_set_status("Bay %d is empty!" % (bay_idx + 1), Color.YELLOW)
		return
	var car: Dictionary = Global.current_car
	year_spin.value = int(car.get("year", 2018))
	mileage_spin.value = int(car.get("mileage", 65000))
	paint_option.select(clampi(int(car.get("paint_color_idx", 0)), 0, Workshop3DScript.PAINT_NAMES.size() - 1))
	polish_slider.value = float(car.get("paint_polish", 0.5))
	dirt_spin.value = car.get("dirt_spots", []).size()
	for p_name in fault_checkboxes.keys():
		fault_checkboxes[p_name].button_pressed = car.get("parts", {}).has(p_name) and float(car["parts"][p_name].get("health", 0.0)) < 1.0
	_update_fault_count()
	_set_status("Loaded issues from %s (Bay %d)." % [str(car.get("name", "Car")), bay_idx + 1], Color.CYAN)

func _apply_issues_to_active_bay() -> void:
	var bay_idx := clampi(bay_option.selected, 0, Global.MAX_GARAGE_CAPACITY - 1)
	Global.select_bay(bay_idx)
	if Global.current_car.is_empty():
		_set_status("Bay %d is empty — spawn a car first!" % (bay_idx + 1), Color.YELLOW)
		return
	var car: Dictionary = Global.current_car
	var new_faults: Dictionary = {}
	for p_name in _get_selected_faults():
		if Global.PART_POOL.has(p_name):
			var p_data: Dictionary = Global.PART_POOL[p_name].duplicate()
			p_data["health"] = 0.0
			new_faults[p_name] = p_data
			if auto_parts_check.button_pressed:
				Global.part_inventory[p_name] = max(int(Global.part_inventory.get(p_name, 0)), 3)
	car["parts"] = new_faults
	car["scanner_used"] = pre_scanned_check.button_pressed
	car["multimeter_used"] = pre_scanned_check.button_pressed
	car["is_fully_repaired"] = new_faults.is_empty()
	_set_status("Applied %d fault(s) to %s in Bay %d." % [new_faults.size(), str(car.get("name", "Car")), bay_idx + 1], Color(0.45, 1.0, 0.65))

func _pick_debug_dirt_zone(variant_idx: int) -> String:
	var sel := str(dirt_zone_option.get_item_metadata(dirt_zone_option.selected))
	if sel != "auto":
		return sel
	if variant_idx in WorkshopCatalog.DIRT_SIDE_VARIANTS and not (variant_idx in WorkshopCatalog.DIRT_TOP_VARIANTS):
		var side_zones := ["left_side", "right_side", "rear"]
		return side_zones[randi() % side_zones.size()]
	if variant_idx in WorkshopCatalog.DIRT_TOP_VARIANTS and not (variant_idx in WorkshopCatalog.DIRT_SIDE_VARIANTS):
		var top_zones := ["hood", "roof"]
		return top_zones[randi() % top_zones.size()]
	var all_zones := ["hood", "left_side", "right_side", "roof", "rear"]
	return all_zones[randi() % all_zones.size()]

func _add_single_dirt_to_active_bay() -> void:
	var bay_idx := clampi(bay_option.selected, 0, Global.MAX_GARAGE_CAPACITY - 1)
	Global.select_bay(bay_idx)
	if Global.current_car.is_empty():
		_set_status("Bay %d is empty — spawn a car first!" % (bay_idx + 1), Color.YELLOW)
		return
	var car: Dictionary = Global.current_car
	if not car.has("dirt_spots") or not (car["dirt_spots"] is Array):
		car["dirt_spots"] = []
	var spots: Array = car["dirt_spots"]
	var variant_idx := int(dirt_style_option.get_item_metadata(dirt_style_option.selected))
	var zone := _pick_debug_dirt_zone(variant_idx)
	spots.append({
		"x": randf_range(0.18, 0.82),
		"y": randf_range(0.18, 0.82),
		"health": 1.0,
		"zone": zone,
		"variant": variant_idx,
	})
	car["showroom_bonus_awarded"] = false
	dirt_spin.value = minf(float(spots.size()), dirt_spin.max_value)
	var st_name: String = str(WorkshopCatalog.DIRT_STYLES[variant_idx].get("name", "dirt_%d" % variant_idx)).replace("_", " ").capitalize()
	_set_status("Added '%s' to %s (%s) — %d total spot(s)." % [st_name, zone.replace("_", " "), str(car.get("name", "Car")), spots.size()], Color(0.45, 1.0, 0.65))

func _add_all_dirt_styles_to_active_bay() -> void:
	var bay_idx := clampi(bay_option.selected, 0, Global.MAX_GARAGE_CAPACITY - 1)
	Global.select_bay(bay_idx)
	if Global.current_car.is_empty():
		_set_status("Bay %d is empty — spawn a car first!" % (bay_idx + 1), Color.YELLOW)
		return
	var car: Dictionary = Global.current_car
	var placements := [
		{"variant": 0, "zone": "left_side",  "x": 0.30, "y": 0.42}, # road_film
		{"variant": 1, "zone": "hood",       "x": 0.32, "y": 0.40}, # fine_dust
		{"variant": 2, "zone": "rear",       "x": 0.50, "y": 0.42}, # oily_grime
		{"variant": 3, "zone": "left_side",  "x": 0.68, "y": 0.48}, # dried_mud_spray
		{"variant": 4, "zone": "roof",       "x": 0.34, "y": 0.48}, # water_spots
		{"variant": 5, "zone": "right_side", "x": 0.32, "y": 0.58}, # rain_grime_streaks
		{"variant": 6, "zone": "right_side", "x": 0.72, "y": 0.36}, # brake_dust
		{"variant": 7, "zone": "hood",       "x": 0.68, "y": 0.58}, # dry_clay_dirt
		{"variant": 8, "zone": "roof",       "x": 0.68, "y": 0.52}, # tree_sap_debris
		{"variant": 9, "zone": "rear",       "x": 0.28, "y": 0.66}, # road_salt_film
	]
	var spots: Array = []
	for p in placements:
		spots.append({
			"x": float(p["x"]),
			"y": float(p["y"]),
			"health": 1.0,
			"zone": str(p["zone"]),
			"variant": int(p["variant"]),
		})
	car["dirt_spots"] = spots
	car["showroom_bonus_awarded"] = false
	dirt_spin.value = minf(float(spots.size()), dirt_spin.max_value)
	_set_status("Applied all %d dirt styles to %s in Bay %d! Open Workshop to inspect." % [spots.size(), str(car.get("name", "Car")), bay_idx + 1], Color(0.45, 1.0, 0.65))

func _clear_dirt_on_active_bay() -> void:
	var bay_idx := clampi(bay_option.selected, 0, Global.MAX_GARAGE_CAPACITY - 1)
	Global.select_bay(bay_idx)
	if Global.current_car.is_empty():
		_set_status("Bay %d is empty — spawn a car first!" % (bay_idx + 1), Color.YELLOW)
		return
	var car: Dictionary = Global.current_car
	car["dirt_spots"] = []
	dirt_spin.value = 0
	_set_status("Cleared all dirt from %s in Bay %d." % [str(car.get("name", "Car")), bay_idx + 1], Color.CYAN)

# --- MINIGAME LAUNCHERS ---
func _get_mg_options() -> Dictionary:
	return {
		"mileage": int(mileage_spin.value) if mg_mileage_use_car.button_pressed else 60000,
		"source_type": str(source_option.get_item_metadata(source_option.selected)),
	}

func _attach_standard_mg(mg: Control, label_name: String) -> void:
	if is_instance_valid(active_minigame):
		return
	mg.completed.connect(func(misses: int):
		active_minigame = null
		_set_status("Finished %s — %d miss(es)." % [label_name, misses], Color(0.45, 1.0, 0.65))
	)
	mg.cancelled.connect(func():
		active_minigame = null
		_set_status("Cancelled %s." % label_name, Color.YELLOW)
	)
	active_minigame = mg
	add_child(mg)

func _launch_timing_chain() -> void:
	var mg := TimingChainMinigameScript.new()
	mg.setup("timing_chain", "scanner", float(Global.PART_POOL["timing_chain"]["cost"]), _get_mg_options())
	_attach_standard_mg(mg, "Timing Chain")

func _launch_dpf() -> void:
	var mg := DPFMinigameScript.new()
	mg.setup("dpf_filter", "scanner", float(Global.PART_POOL["dpf_filter"]["cost"]), _get_mg_options())
	_attach_standard_mg(mg, "DPF Filter")

func _launch_exhaust() -> void:
	var mg := ExhaustMinigameScript.new()
	mg.setup("exhaust_backbox", "scanner", float(Global.PART_POOL["exhaust_backbox"]["cost"]), _get_mg_options())
	_attach_standard_mg(mg, "Exhaust Backbox")

func _launch_clutch() -> void:
	var mg := ClutchMinigameScript.new()
	mg.setup("clutch_assembly", "scanner", float(Global.PART_POOL["clutch_assembly"]["cost"]), _get_mg_options())
	_attach_standard_mg(mg, "Clutch Assembly")

func _launch_brake() -> void:
	var p_name := str(brake_part_option.get_item_metadata(brake_part_option.selected))
	var mg := BrakeMinigameScript.new()
	mg.setup(p_name, "scanner", float(Global.PART_POOL[p_name]["cost"]), _get_mg_options())
	_attach_standard_mg(mg, p_name.replace("_", " ").capitalize())

func _launch_install() -> void:
	var p_key := str(install_part_option.get_item_metadata(install_part_option.selected))
	var mg := InstallMinigameScript.new()
	if p_key == "__wheel__":
		mg.setup("Alloy Wheels (Debug)", "wheel", 300.0, _get_mg_options())
		_attach_standard_mg(mg, "Alloy Wheels Swap")
	else:
		var p_info: Dictionary = Global.PART_POOL[p_key]
		mg.setup(p_key, str(p_info.get("tool", "scanner")), float(p_info.get("cost", 100.0)), _get_mg_options())
		_attach_standard_mg(mg, p_key.replace("_", " ").capitalize())

func _launch_fluid() -> void:
	if is_instance_valid(active_minigame):
		return
	var f_id := str(fluid_part_option.get_item_metadata(fluid_part_option.selected))
	var f_info: Dictionary = Global.FLUID_POOL[f_id]
	var lvl := 0.25
	var clean := 0.20
	match fluid_state_option.selected:
		0: lvl = 0.25; clean = 0.15 # Low & Dirty
		1: lvl = 0.25; clean = 0.90 # Low
		2: lvl = 0.65; clean = 0.15 # Dirty
		3: lvl = 0.95; clean = 0.95 # Full & Clean
	var fg := FluidMinigameScript.new()
	fg.setup(f_id, str(f_info["name"]), lvl, clean, float(f_info["cost_per_unit"]), {
		"lift_raised": mg_lift_check.button_pressed,
		"hood_open": mg_hood_check.button_pressed,
	})
	fg.completed.connect(func(fn: String, nl: float, nc: float, spent: float, perfect: bool):
		active_minigame = null
		_set_status("Finished Fluid (%s) — Lvl: %d%%, Clean: %d%%, Cost: £%d%s" % [fn, int(nl * 100), int(nc * 100), int(spent), " [PERFECT]" if perfect else ""], Color(0.45, 1.0, 0.65))
	)
	fg.cancelled.connect(func():
		active_minigame = null
		_set_status("Cancelled Fluid minigame.", Color.YELLOW)
	)
	fg.raise_lift_requested.connect(func():
		active_minigame = null
		mg_lift_check.button_pressed = true
		_set_status("Lift toggle turned ON — relaunch Fluid minigame.", Color.CYAN)
	)
	active_minigame = fg
	add_child(fg)

func _launch_diagnostic() -> void:
	if is_instance_valid(active_minigame):
		return
	var mode_str := str(diag_mode_option.get_item_metadata(diag_mode_option.selected))
	var test_car := _build_car_from_ui()
	var dg := DiagnosticMinigameScript.new()
	dg.setup(mode_str, test_car.get("parts", {}), mg_pro_check.button_pressed)
	dg.completed.connect(func(dm: String):
		active_minigame = null
		_set_status("Finished Diagnostic (%s) on %s." % [dm, test_car["name"]], Color(0.45, 1.0, 0.65))
	)
	dg.cancelled.connect(func():
		active_minigame = null
		_set_status("Cancelled Diagnostic minigame.", Color.YELLOW)
	)
	active_minigame = dg
	add_child(dg)

func _launch_ignition() -> void:
	if is_instance_valid(active_minigame):
		return
	var test_car := _build_car_from_ui()
	var ig := IgnitionMinigameScript.new()
	ig.setup(test_car)
	ig.dyno_completed.connect(func(result: Dictionary):
		var passed := bool(result.get("passed", false))
		_set_status("Dyno finished on %s — %s" % [test_car["name"], "PASSED" if passed else "FAILED"], Color(0.45, 1.0, 0.65) if passed else Color(1.0, 0.55, 0.4))
	)
	ig.closed.connect(func():
		active_minigame = null
		_set_status("Closed Ignition & Dyno.", Color.CYAN)
	)
	active_minigame = ig
	add_child(ig)
