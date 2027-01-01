extends Node2D

const PART_COORDS = {
	"water_pump": Vector2(0.5, 0.15),
	"ignition_coils": Vector2(0.5, 0.25),
	"abs_sensor_wiring": Vector2(0.8, 0.3),
	"timing_chain": Vector2(0.5, 0.12),
	"haldex_pump": Vector2(0.5, 0.75),
	"oxygen_sensor_loom": Vector2(0.5, 0.35),
	"brake_lines": Vector2(0.2, 0.5),
	"lambda_sensor": Vector2(0.5, 0.4),
	"exhaust_backbox": Vector2(0.5, 0.9),
	"clutch_assembly": Vector2(0.5, 0.3),
	"map_sensor": Vector2(0.4, 0.2),
	"boost_solenoid_wiring": Vector2(0.6, 0.2),
	"pcv_valve": Vector2(0.5, 0.22),
	"spark_plugs": Vector2(0.5, 0.25),
	"alternator_loom": Vector2(0.3, 0.2),
	"onboard_charger": Vector2(0.5, 0.6),
	"front_upper_control_arm": Vector2(0.2, 0.25),
	"hv_contactor_relay": Vector2(0.5, 0.55),
	"dpf_filter": Vector2(0.5, 0.45),
	"egr_valve": Vector2(0.5, 0.32),
	"glow_plug_harness": Vector2(0.5, 0.25)
}

@onready var money_label: Label = $CanvasLayer/Control/HBoxContainer/Sidebar/Margin/ScrollContainer/VBoxContainer/CarInfoPanel/Margin/VBox/MoneyLabel
@onready var car_name_label: Label = $CanvasLayer/Control/HBoxContainer/Sidebar/Margin/ScrollContainer/VBoxContainer/CarInfoPanel/Margin/VBox/CarNameLabel
@onready var day_time_label: Label = $CanvasLayer/Control/HBoxContainer/Sidebar/Margin/ScrollContainer/VBoxContainer/CarInfoPanel/Margin/VBox/DayTimeLabel
@onready var energy_label: Label = $CanvasLayer/Control/HBoxContainer/Sidebar/Margin/ScrollContainer/VBoxContainer/CarInfoPanel/Margin/VBox/EnergyLabel

@onready var scan_btn: Button = $CanvasLayer/Control/HBoxContainer/Sidebar/Margin/ScrollContainer/VBoxContainer/ScanButton
@onready var multi_btn: Button = $CanvasLayer/Control/HBoxContainer/Sidebar/Margin/ScrollContainer/VBoxContainer/MultimeterButton
@onready var parts_container: VBoxContainer = $CanvasLayer/Control/HBoxContainer/Sidebar/Margin/ScrollContainer/VBoxContainer/PartsContainer
@onready var fluids_dropdown: OptionButton = $CanvasLayer/Control/HBoxContainer/Sidebar/Margin/ScrollContainer/VBoxContainer/FluidsDropdown
@onready var fluids_container: VBoxContainer = $CanvasLayer/Control/HBoxContainer/Sidebar/Margin/ScrollContainer/VBoxContainer/FluidsContainer
@onready var sell_btn: Button = $CanvasLayer/Control/HBoxContainer/Sidebar/Margin/ScrollContainer/VBoxContainer/SellButton
@onready var menu_btn: Button = $CanvasLayer/Control/HBoxContainer/Sidebar/Margin/ScrollContainer/VBoxContainer/MenuButton
@onready var end_day_btn: Button = $CanvasLayer/Control/HBoxContainer/Sidebar/Margin/ScrollContainer/VBoxContainer/EndDayButton
@onready var coffee_btn: Button = $CanvasLayer/Control/HBoxContainer/Sidebar/Margin/ScrollContainer/VBoxContainer/BuyCoffeeButton

@onready var blueprint_area: ColorRect = $CanvasLayer/Control/HBoxContainer/BlueprintArea
@onready var car_shape: Control = $CanvasLayer/Control/HBoxContainer/BlueprintArea/CarShape
@onready var blueprint_overlay: Control = $CanvasLayer/Control/HBoxContainer/BlueprintArea/CarShape/BlueprintOverlay

@onready var sell_backdrop: ColorRect = $CanvasLayer/Control/SellBackdrop
@onready var sell_modal: PanelContainer = $CanvasLayer/Control/SellModal
@onready var market_value_label: Label = $CanvasLayer/Control/SellModal/Margin/VBox/MarketValueLabel
@onready var asking_input: LineEdit = $CanvasLayer/Control/SellModal/Margin/VBox/HBox/AskingInput
@onready var list_button: Button = $CanvasLayer/Control/SellModal/Margin/VBox/HBox/ListButton
@onready var offers_vbox: VBoxContainer = $CanvasLayer/Control/SellModal/Margin/VBox/OffersScroll/OffersVBox
@onready var cancel_sell_button: Button = $CanvasLayer/Control/SellModal/Margin/VBox/CancelSellButton

const FluidPanelScene = preload(ScenePaths.FLUID_PANEL)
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

var active_minigame: Control = null
var workshop_3d: SubViewportContainer = null

@onready var shop_supplies_btn: Button = $CanvasLayer/Control/HBoxContainer/Sidebar/Margin/ScrollContainer/VBoxContainer/ShopSuppliesButton
@onready var sponge_btn: Button = $CanvasLayer/Control/HBoxContainer/Sidebar/Margin/ScrollContainer/VBoxContainer/SpongeButton
@onready var supplies_label: Label = $CanvasLayer/Control/HBoxContainer/Sidebar/Margin/ScrollContainer/VBoxContainer/SuppliesLabel

@onready var order_modal: PanelContainer = $CanvasLayer/Control/OrderModal
@onready var order_part_name_label: Label = $CanvasLayer/Control/OrderModal/Margin/VBox/PartNameLabel
@onready var condition_options: OptionButton = $CanvasLayer/Control/OrderModal/Margin/VBox/ConditionOptions
@onready var delivery_options: OptionButton = $CanvasLayer/Control/OrderModal/Margin/VBox/DeliveryOptions
@onready var cancel_order_btn: Button = $CanvasLayer/Control/OrderModal/Margin/VBox/HBox/CancelOrderButton
@onready var place_order_btn: Button = $CanvasLayer/Control/OrderModal/Margin/VBox/HBox/PlaceOrderButton

var current_order_part: String = ""
var current_order_cost: float = 0.0

var active_tool: String = ""
var dirt_status_label: Label = null
var polish_status_label: Label = null
var polisher_btn: Button = null
var respray_dropdown: OptionButton = null
var respray_btn: Button = null
var wheel_dropdown: OptionButton = null
var wheel_btn: Button = null
var _publishing_ad: bool = false
var scrub_sound_cooldown: float = 0.0
var fluid_sound_cooldown: float = 0.0
var energy_bar: ProgressBar = null
var restore_label: Label = null
var restore_bar: ProgressBar = null
var wait_hour_btn: Button = null
var ignition_btn: Button = null
var part_buttons: Dictionary = {}
var part_cards: Dictionary = {}
var part_status_badges: Dictionary = {}
var fluid_panels: Dictionary = {}

# Modern floating HUD & tabbed glass drawer refs
var _hud_car_name_lbl: Label = null
var _hud_bay_badge_lbl: Label = null
var _hud_money_lbl: Label = null
var _hud_time_lbl: Label = null
var _hud_notif_box: HBoxContainer = null
var _hud_msg_badge: PanelContainer = null
var _hud_msg_lbl: Label = null
var _hud_deliv_badge: PanelContainer = null
var _hud_deliv_lbl: Label = null
var _hud_energy_lbl: Label = null
var _hud_restore_lbl: Label = null
var _drawer_panel: PanelContainer = null
var _drawer_expand_btn: Button = null
var _drawer_collapsed: bool = false
var _drawer_tab_btns: Array[Button] = []
var _drawer_tab_pages: Array[Control] = []
var _current_tab_idx: int = 0
var _diag_done_badge: PanelContainer = null
var _paint_swatches: Array[Button] = []
var _paint_name_lbl: Label = null
var _order_backdrop: ColorRect = null
var _order_breakdown_lbl: Label = null
var _sell_profit_lbl: Label = null
var _dirt_bar: ProgressBar = null
var _polish_bar: ProgressBar = null
var _drawer_parts_vbox: VBoxContainer = null
var _drawer_fluids_vbox: VBoxContainer = null
var _drawer_mot_vbox: VBoxContainer = null

var filling_fluid: String = ""
var draining_fluid: String = ""
const FILL_RATE: float = 0.5 # per second
const DRAIN_RATE: float = 1.0 # per second
const RESPRAY_COST: float = 250.0
const WHEEL_UPGRADE_COST: float = 300.0
const WHEEL_STYLE_ORDER: Array[String] = ["stock", "sport_black", "bronze_rally", "chrome_vip"]

func _ready() -> void:
	if Global.current_car.is_empty():
		get_tree().call_deferred("change_scene_to_file", ScenePaths.GARAGE_HUB)
		return
	Global.unread_deliveries = 0
		

		
	if not Global.current_car.has("parts_repaired"):
		Global.current_car["parts_repaired"] = []
	if not Global.current_car.has("parts_spent"):
		Global.current_car["parts_spent"] = 0.0
	if not Global.current_car.has("fluids_spent"):
		Global.current_car["fluids_spent"] = 0.0
	if not Global.current_car.has("cleaning_spent"):
		Global.current_car["cleaning_spent"] = 0.0
	if not Global.current_car.has("cosmetics_spent"):
		Global.current_car["cosmetics_spent"] = 0.0
	if not Global.current_car.has("paint_color_idx"):
		Global.current_car["paint_color_idx"] = absi(str(Global.current_car.get("id", "0")).hash()) % Workshop3DScript.PAINT_PALETTE.size()
	if not Global.current_car.has("paint_polish"):
		Global.current_car["paint_polish"] = 0.40
	if not Global.current_car.has("wheel_style"):
		Global.current_car["wheel_style"] = "stock"
	if not Global.current_car.has("resprayed"):
		Global.current_car["resprayed"] = false
	if not Global.current_car.has("wheels_upgraded"):
		Global.current_car["wheels_upgraded"] = false
	if not Global.current_car.has("polish_bonus_awarded"):
		Global.current_car["polish_bonus_awarded"] = false
	if not Global.current_car.has("before_snapshot"):
		Global.current_car["before_snapshot"] = ""
	if not Global.current_car.has("after_snapshot"):
		Global.current_car["after_snapshot"] = ""
	if not Global.current_car.has("lift_arms"):
		Global.current_car["lift_arms"] = {}
	if not Global.current_car.has("lift_damage_penalty"):
		Global.current_car["lift_damage_penalty"] = 0.0
	# Apply shared dark automotive theme (leaves Main Menu untouched)
	$CanvasLayer/Control.theme = UITheme.build_theme()

	sell_backdrop.visible = false
	sell_backdrop.color = Color(0.02, 0.03, 0.05, 0.68)
	sell_modal.visible = false
	sell_modal.add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL_SOLID, UITheme.BORDER_LIGHT, 14, 1, 16, 14))
	UITheme.style_button(list_button, "success", 8, 16, 9)
	UITheme.style_button(cancel_sell_button, "ghost", 8, 14, 8)
	list_button.pressed.connect(_on_publish_ad_pressed)
	cancel_sell_button.pressed.connect(func():
		sell_backdrop.visible = false
		sell_modal.visible = false
	)
	_setup_sell_modal_polish()

	if order_modal:
		_setup_order_modal_polish()
		order_modal.visible = false
		cancel_order_btn.pressed.connect(_close_order_modal)
		place_order_btn.pressed.connect(_on_place_order_pressed)
		condition_options.item_selected.connect(_update_order_price)
		delivery_options.item_selected.connect(_update_order_price)

	# Hide legacy docked sidebar so 3D garage fills 100% of screen
	var legacy_sidebar := $CanvasLayer/Control/HBoxContainer/Sidebar as Control
	if legacy_sidebar:
		legacy_sidebar.visible = false

	car_shape.visible = false
	workshop_3d = Workshop3DScript.new()
	blueprint_area.add_child(workshop_3d)
	workshop_3d.dirt_scrub_progress.connect(_on_3d_dirt_scrub_progress)
	workshop_3d.scrub_blocked.connect(_on_scrub_blocked)
	workshop_3d.polish_progress.connect(_on_3d_polish_progress)
	workshop_3d.polish_blocked.connect(_on_polish_blocked)
	workshop_3d.part_marker_clicked.connect(repair_part)
	workshop_3d.lift_arms_changed.connect(_on_lift_arms_changed)
	workshop_3d.lift_damage_occurred.connect(_on_lift_damage_occurred)
	workshop_3d.lift_setup_required.connect(_on_lift_setup_required)
	workshop_3d.bay_switch_requested.connect(_on_bay_switch_requested)
	workshop_3d.computer_clicked.connect(_on_computer_clicked)
	workshop_3d.set_vehicle_body_type(Workshop3DScript.detect_model_key(Global.current_car))
	workshop_3d.set_fuel_type(str(Global.current_car.get("fuel", "ice")))
	workshop_3d.set_car_paint(int(Global.current_car["paint_color_idx"]), float(Global.current_car["paint_polish"]))
	workshop_3d.set_wheel_style(str(Global.current_car["wheel_style"]))
	workshop_3d.setup_part_markers(PART_COORDS)
	workshop_3d.apply_lift_arms_state(Global.current_car.get("lift_arms", {}))
	workshop_3d.set_pressure_washer_upgrade(Global.has_upgrade("pressure_washer"))

	# Build modern floating Top HUD Bar & collapsible tabbed Glass Drawer
	_build_modern_workshop_ui()
	_ensure_modals_on_top()

	if is_instance_valid(workshop_3d):
		workshop_3d.set_hud_insets(76.0, 392.0, 14.0)

	_spawn_dirt_spots()
	update_ui()
	_capture_before_snapshot_if_needed()

func _build_status_bars_and_wait() -> void:
	if is_instance_valid(energy_label) and energy_label.get_parent():
		var info_vbox := energy_label.get_parent()
		energy_bar = ProgressBar.new()
		energy_bar.min_value = 0.0
		energy_bar.max_value = Global.max_energy
		energy_bar.custom_minimum_size = Vector2(0, 14)
		energy_bar.show_percentage = false
		info_vbox.add_child(energy_bar)
		info_vbox.move_child(energy_bar, energy_label.get_index() + 1)

		restore_label = Label.new()
		restore_label.text = "Restoration: 0%"
		restore_label.add_theme_color_override("font_color", Color(0.65, 0.90, 0.72))
		info_vbox.add_child(restore_label)
		info_vbox.move_child(restore_label, energy_bar.get_index() + 1)

		restore_bar = ProgressBar.new()
		restore_bar.min_value = 0.0
		restore_bar.max_value = 100.0
		restore_bar.custom_minimum_size = Vector2(0, 14)
		restore_bar.show_percentage = false
		info_vbox.add_child(restore_bar)
		info_vbox.move_child(restore_bar, restore_label.get_index() + 1)

	if is_instance_valid(end_day_btn) and end_day_btn.get_parent():
		var sidebar_vbox := end_day_btn.get_parent()
		wait_hour_btn = Button.new()
		wait_hour_btn.text = "⏱️ Wait 1 Hour"
		wait_hour_btn.custom_minimum_size = Vector2(0, 38)
		wait_hour_btn.pressed.connect(_on_wait_hour_pressed)
		sidebar_vbox.add_child(wait_hour_btn)
		sidebar_vbox.move_child(wait_hour_btn, end_day_btn.get_index() + 1)

		ignition_btn = Button.new()
		ignition_btn.text = "🔑 Ignition & Dyno"
		ignition_btn.custom_minimum_size = Vector2(0, 38)
		ignition_btn.pressed.connect(_on_ignition_pressed)
		sidebar_vbox.add_child(ignition_btn)
		sidebar_vbox.move_child(ignition_btn, wait_hour_btn.get_index() + 1)

func _on_wait_hour_pressed() -> void:
	var arrived := Global.advance_time(60)
	_show_arrived_parts(arrived)
	spawn_floating_text("Time +1h", get_global_mouse_position(), Color.CYAN)
	Global.save_game()
	update_ui()

func _on_ignition_pressed() -> void:
	if is_instance_valid(active_minigame):
		return
	if is_instance_valid(workshop_3d) and bool(workshop_3d.lift_raised):
		spawn_floating_text("Lower the 2-post lift before starting!", get_global_mouse_position(), Color(1.0, 0.55, 0.25))
		Global.play_sound("error")
		return
	var ig := IgnitionMinigameScript.new()
	ig.setup(Global.current_car)
	ig.dyno_completed.connect(_on_dyno_completed)
	ig.vehicle_state_changed.connect(func(st: Dictionary):
		if is_instance_valid(workshop_3d):
			workshop_3d.set_vehicle_lights(int(st.get("lights_stage", 0)), bool(st.get("faulty_electric", false)))
			workshop_3d.set_vehicle_exhaust(bool(st.get("exhaust_active", false)), str(st.get("smoke_kind", "clean")), float(st.get("intensity", 1.0)))
	)
	ig.closed.connect(func():
		active_minigame = null
		if is_instance_valid(workshop_3d):
			workshop_3d.set_vehicle_lights(0, false)
			workshop_3d.set_vehicle_exhaust(false, "clean", 1.0)
	)
	$CanvasLayer/Control.add_child(ig)
	active_minigame = ig

func _on_dyno_completed(result: Dictionary) -> void:
	var was_verified := bool(Global.current_car.get("roadworthy_verified", false))
	if not was_verified:
		var arrived := Global.advance_time(20)
		_show_arrived_parts(arrived)
		Global.player_energy = maxf(0.0, Global.player_energy - 5.0)
	if bool(result.get("passed", false)):
		Global.current_car["roadworthy_verified"] = true
		if not bool(Global.current_car.get("roadworthy_bonus_awarded", false)):
			var bonus := roundf(float(Global.current_car.get("base_resale_value", Global.current_car.get("resale_value", 0.0))) * 0.06)
			Global.current_car["resale_value"] = float(Global.current_car.get("resale_value", 0.0)) + bonus
			Global.current_car["roadworthy_bonus_awarded"] = true
			spawn_floating_text("Verified Roadworthy! +£%d" % int(bonus), Vector2(get_viewport_rect().size.x * 0.5, 110), Color(0.35, 0.95, 0.50))
	Global.save_game()
	update_ui()

func _compute_restoration_pct() -> float:
	if Global.current_car.is_empty():
		return 0.0
	var total := 0.0
	var done := 0.0
	for p_name in Global.current_car.get("parts", {}).keys():
		total += 1.0
		if float(Global.current_car["parts"][p_name].get("health", 0.0)) >= 100.0:
			done += 1.0
	for f_name in Global.current_car.get("fluids", {}).keys():
		var fd: Dictionary = Global.current_car["fluids"][f_name]
		total += 1.0
		if float(fd.get("cleanliness", 0.0)) >= 0.5 and float(fd.get("level", 0.0)) >= 0.8 and float(fd.get("level", 0.0)) <= 1.1:
			done += 1.0
	for sp in Global.current_car.get("dirt_spots", []):
		total += 0.5
		if float(sp.get("health", 0.0)) <= 0.0:
			done += 0.5
	return 100.0 if total <= 0.0 else clampf((done / total) * 100.0, 0.0, 100.0)

func _build_cosmetic_controls() -> void:
	if not is_instance_valid(supplies_label) or not supplies_label.get_parent():
		return
	var parent := supplies_label.get_parent()
	var insert_idx := supplies_label.get_index() + 1

	dirt_status_label = Label.new()
	dirt_status_label.name = "DirtStatusLabel"
	dirt_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(dirt_status_label)
	parent.move_child(dirt_status_label, insert_idx)
	insert_idx += 1

	polish_status_label = Label.new()
	polish_status_label.name = "PolishStatusLabel"
	polish_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(polish_status_label)
	parent.move_child(polish_status_label, insert_idx)
	insert_idx += 1

	polisher_btn = Button.new()
	polisher_btn.custom_minimum_size = Vector2(0, 38)
	polisher_btn.text = "Grab Buffer (Polish Paint)"
	polisher_btn.pressed.connect(_on_grab_polisher)
	parent.add_child(polisher_btn)
	parent.move_child(polisher_btn, insert_idx)
	insert_idx += 1

	var respray_row := HBoxContainer.new()
	respray_row.add_theme_constant_override("separation", 6)
	respray_dropdown = OptionButton.new()
	respray_dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for paint_name in Workshop3DScript.PAINT_NAMES:
		respray_dropdown.add_item(paint_name)
	respray_dropdown.select(clampi(int(Global.current_car["paint_color_idx"]), 0, Workshop3DScript.PAINT_NAMES.size() - 1))
	respray_row.add_child(respray_dropdown)

	respray_btn = Button.new()
	respray_btn.text = "Respray (£%d)" % int(RESPRAY_COST)
	respray_btn.pressed.connect(_on_respray_pressed)
	respray_row.add_child(respray_btn)
	parent.add_child(respray_row)
	parent.move_child(respray_row, insert_idx)
	insert_idx += 1

	var wheel_row := HBoxContainer.new()
	wheel_row.add_theme_constant_override("separation", 6)
	wheel_dropdown = OptionButton.new()
	wheel_dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cur_wheel := str(Global.current_car.get("wheel_style", "stock"))
	var selected_w_idx := 0
	for i in range(WHEEL_STYLE_ORDER.size()):
		var style_id: String = WHEEL_STYLE_ORDER[i]
		wheel_dropdown.add_item(str(Workshop3DScript.WHEEL_STYLES[style_id]["name"]))
		wheel_dropdown.set_item_metadata(i, style_id)
		if style_id == cur_wheel:
			selected_w_idx = i
	wheel_dropdown.select(selected_w_idx)
	wheel_row.add_child(wheel_dropdown)

	wheel_btn = Button.new()
	wheel_btn.text = "Fit Wheels (£%d)" % int(WHEEL_UPGRADE_COST)
	wheel_btn.pressed.connect(_on_fit_wheels_pressed)
	wheel_row.add_child(wheel_btn)
	parent.add_child(wheel_row)
	parent.move_child(wheel_row, insert_idx)

func _capture_before_snapshot_if_needed() -> void:
	if str(Global.current_car.get("before_snapshot", "")) != "":
		return
	var car_id := str(Global.current_car.get("id", "unknown"))
	var path := "user://snapshots/%s_before.png" % car_id
	await get_tree().create_timer(0.35).timeout
	if not is_instance_valid(workshop_3d) or Global.current_car.is_empty():
		return
	if str(Global.current_car.get("id", "")) != car_id:
		return
	var ok: bool = await workshop_3d.capture_snapshot_async(path, true)
	if ok and not Global.current_car.is_empty() and str(Global.current_car.get("id", "")) == car_id:
		Global.current_car["before_snapshot"] = path
		Global.save_game()

func _on_fluid_selected(index: int) -> void:
	var selected_f_name = fluids_dropdown.get_item_metadata(index)
	for f_name in fluid_panels.keys():
		fluid_panels[f_name].visible = (f_name == selected_f_name)
	if is_instance_valid(workshop_3d):
		workshop_3d.highlight_fluid(str(selected_f_name), "")

func _spawn_dirt_spots() -> void:
	if not Global.current_car.has("dirt_spots"):
		if is_instance_valid(workshop_3d):
			workshop_3d.setup_dirt_spots([])
		return

	if is_instance_valid(workshop_3d):
		workshop_3d.setup_dirt_spots(Global.current_car["dirt_spots"])

func _on_buy_supplies() -> void:
	if Global.player_money >= 20.0:
		Global.player_money -= 20.0
		Global.cleaning_supplies += 10
		update_ui()

func _on_grab_sponge() -> void:
	if active_tool == "sponge":
		active_tool = ""
	else:
		active_tool = "sponge"
		if is_instance_valid(workshop_3d):
			workshop_3d.exit_lift_arm_mode()
	update_ui()

func _on_grab_polisher() -> void:
	if active_tool == "polisher":
		active_tool = ""
	else:
		active_tool = "polisher"
		if is_instance_valid(workshop_3d):
			workshop_3d.exit_lift_arm_mode()
	update_ui()

func _on_lift_arms_changed(_aligned_count: int, arm_states: Dictionary) -> void:
	if Global.current_car.is_empty():
		return
	Global.current_car["lift_arms"] = arm_states
	Global.save_game()

func _on_lift_damage_occurred(damage_info: Dictionary) -> void:
	if Global.current_car.is_empty():
		return
	var penalty := float(damage_info.get("penalty", 150.0))
	var reason := str(damage_info.get("reason", "Lift Damage!"))
	Global.current_car["resale_value"] = maxf(250.0, float(Global.current_car.get("resale_value", 0.0)) - penalty)
	Global.current_car["lift_damage_penalty"] = float(Global.current_car.get("lift_damage_penalty", 0.0)) + penalty
	Global.save_game()
	var vp_center := blueprint_area.get_global_rect().get_center() if is_instance_valid(blueprint_area) else Vector2(460, 260)
	spawn_floating_text("⚠ %s (-£%d Value)" % [reason, int(penalty)], vp_center - Vector2(140, 40), Color(1.0, 0.30, 0.28))
	update_ui()

func _on_lift_setup_required(aligned_count: int) -> void:
	var vp_center := blueprint_area.get_global_rect().get_center() if is_instance_valid(blueprint_area) else Vector2(460, 260)
	spawn_floating_text("Align all 4 lift arms under the jacking points first! (%d/4)" % aligned_count, vp_center - Vector2(190, 40), Color(1.0, 0.78, 0.30))

func _on_scrub_blocked(reason: String) -> void:
	if reason == "energy":
		supplies_label.text = "OUT OF ENERGY!"
		supplies_label.add_theme_color_override("font_color", Color.RED)
	else:
		supplies_label.text = "OUT OF SUPPLIES!"
		supplies_label.add_theme_color_override("font_color", Color.RED)

func _on_polish_blocked(_reason: String) -> void:
	if is_instance_valid(polish_status_label):
		polish_status_label.text = "OUT OF ENERGY!"
		polish_status_label.add_theme_color_override("font_color", Color.RED)

func _on_3d_polish_progress(new_polish: float, is_completed: bool, screen_pos: Vector2) -> void:
	if active_tool != "polisher":
		return
	Global.current_car["paint_polish"] = snappedf(new_polish, 0.01)
	if is_completed and not Global.current_car.get("polish_bonus_awarded", false):
		Global.current_car["polish_bonus_awarded"] = true
		var bonus := maxf(150.0, snappedf(float(Global.current_car.get("resale_value", 0.0)) * 0.03, 10.0))
		Global.current_car["resale_value"] += bonus
		Global.player_energy = maxf(0.0, Global.player_energy - 10.0)
		var arrived := Global.advance_time(15)
		_show_arrived_parts(arrived)
		Global.play_sound("repair")
		var popup_pos := screen_pos if screen_pos != Vector2.ZERO else get_global_mouse_position()
		spawn_floating_text("+£%d Mirror Gloss!" % int(bonus), popup_pos, Color.GOLD)
		Global.save_game()
	update_ui()

func _on_respray_pressed() -> void:
	var target_idx := respray_dropdown.selected
	if target_idx == int(Global.current_car.get("paint_color_idx", -1)) and float(Global.current_car.get("paint_polish", 0.0)) >= 0.99:
		spawn_floating_text("Already that colour!", get_global_mouse_position(), Color.YELLOW)
		return
	if Global.player_money < RESPRAY_COST:
		spawn_floating_text("Not enough money!", get_global_mouse_position(), Color.RED)
		return
	if not try_consume_energy_and_time(15.0, 45):
		return
	Global.player_money -= RESPRAY_COST
	Global.current_car["money_spent"] = float(Global.current_car.get("money_spent", 0.0)) + RESPRAY_COST
	Global.current_car["cosmetics_spent"] = float(Global.current_car.get("cosmetics_spent", 0.0)) + RESPRAY_COST
	Global.current_car["paint_color_idx"] = target_idx
	Global.current_car["paint_polish"] = 1.0
	if not Global.current_car.get("resprayed", false):
		Global.current_car["resprayed"] = true
		Global.current_car["resale_value"] += 350.0
		spawn_floating_text("Resprayed! (+£350 Value)", get_global_mouse_position(), Color.GOLD)
	else:
		spawn_floating_text("Paint Updated!", get_global_mouse_position(), Color.CYAN)
	if is_instance_valid(workshop_3d):
		workshop_3d.set_car_paint(target_idx, 1.0)
	Global.play_sound("buy")
	Global.save_game()
	update_ui()

func _on_fit_wheels_pressed() -> void:
	if is_instance_valid(active_minigame):
		return
	var selected_style := str(wheel_dropdown.get_item_metadata(wheel_dropdown.selected))
	if selected_style == str(Global.current_car.get("wheel_style", "stock")):
		spawn_floating_text("Already fitted!", get_global_mouse_position(), Color.YELLOW)
		return
	var cost := 0.0 if selected_style == "stock" else WHEEL_UPGRADE_COST
	if Global.player_money < cost:
		spawn_floating_text("Not enough money!", get_global_mouse_position(), Color.RED)
		return
	if Global.player_energy < 15.0:
		spawn_floating_text("Not enough Energy!", get_global_mouse_position(), Color.RED)
		return
	var style_name := str(Workshop3DScript.WHEEL_STYLES[selected_style]["name"])
	var mg = InstallMinigameScript.new()
	mg.setup("Alloy Wheels (" + style_name + ")", "wheel", WHEEL_UPGRADE_COST, {"mileage": int(Global.current_car.get("mileage", 60000))})
	mg.completed.connect(_on_wheel_minigame_completed.bind(selected_style, cost))
	mg.cancelled.connect(func(): active_minigame = null)
	active_minigame = mg
	$CanvasLayer/Control.add_child(mg)

func _on_wheel_minigame_completed(misses: int, selected_style: String, cost: float) -> void:
	active_minigame = null
	if Global.current_car.is_empty():
		return
	var e_cost := 10.0 if misses == 0 else (15.0 + float(misses) * 3.0)
	var t_cost := 20 if misses == 0 else (30 + misses * 10)
	Global.player_energy = maxf(0.0, Global.player_energy - e_cost)
	var arrived := Global.advance_time(t_cost)
	_show_arrived_parts(arrived)
	Global.player_money -= cost
	Global.current_car["money_spent"] = float(Global.current_car.get("money_spent", 0.0)) + cost
	Global.current_car["cosmetics_spent"] = float(Global.current_car.get("cosmetics_spent", 0.0)) + cost
	Global.current_car["wheel_style"] = selected_style
	if selected_style != "stock" and not Global.current_car.get("wheels_upgraded", false):
		Global.current_car["wheels_upgraded"] = true
		Global.current_car["resale_value"] += 420.0
		spawn_floating_text("Alloys Fitted! (+£420 Value)", get_global_mouse_position(), Color.GOLD)
	else:
		spawn_floating_text("Wheels Swapped!", get_global_mouse_position(), Color.CYAN)
	if is_instance_valid(workshop_3d):
		workshop_3d.set_wheel_style(selected_style)
	Global.play_sound("repair")
	Global.save_game()
	update_ui()

func _show_arrived_parts(arrived: Array) -> void:
	if not arrived.is_empty():
		Global.play_sound("chime", 0.04)
	for p in arrived:
		spawn_floating_text(str(p).replace("_", " ").capitalize() + " arrived!", Vector2(400, 300), Color.CYAN)
	Global.unread_deliveries = 0

func _on_3d_dirt_scrub_progress(spot_index: int, new_health: float, is_completed: bool, screen_pos: Vector2) -> void:
	if active_tool != "sponge":
		return
	if not Global.current_car.has("dirt_spots"):
		return
	var spots: Array = Global.current_car["dirt_spots"]
	if spot_index < 0 or spot_index >= spots.size():
		return
	var spot: Dictionary = spots[spot_index]
	if float(spot.get("health", 0.0)) <= 0.0:
		return

	if scrub_sound_cooldown <= 0.0:
		scrub_sound_cooldown = 0.26
		Global.play_sound("sponge_scrub", 0.06, lerpf(0.92, 1.18, clampf(1.0 - new_health, 0.0, 1.0)))

	spot["health"] = new_health
	if is_completed:
		spot["health"] = 0.0
		var spot_val := Global.get_dirt_spot_value(Global.current_car)
		var scrub_energy := 2.0 if Global.has_upgrade("pressure_washer") else 5.0
		Global.current_car["resale_value"] += spot_val
		Global.cleaning_supplies = max(0, Global.cleaning_supplies - 1)
		if not Global.current_car.has("money_spent"):
			Global.current_car["money_spent"] = 0.0
		Global.current_car["money_spent"] += 2.0
		Global.current_car["cleaning_spent"] += 2.0
		Global.player_energy = maxf(0.0, Global.player_energy - scrub_energy)
		var arrived := Global.advance_time(5)
		_show_arrived_parts(arrived)
		var popup_pos := screen_pos if screen_pos != Vector2.ZERO else get_global_mouse_position()
		spawn_floating_text("+£%d Clean!" % int(spot_val), popup_pos, Color.GREEN)

		var any_dirty := false
		for sp in spots:
			if float(sp.get("health", 0.0)) > 0.0:
				any_dirty = true
				break
		if not any_dirty and not bool(Global.current_car.get("showroom_bonus_awarded", false)):
			Global.current_car["showroom_bonus_awarded"] = true
			var bonus := Global.get_showroom_clean_bonus(Global.current_car)
			Global.current_car["resale_value"] += bonus
			spawn_floating_text("+£%d Showroom Clean!" % int(bonus), popup_pos + Vector2(0, -28), Color.GOLD)

		Global.save_game()
		update_ui()

func _process(delta: float) -> void:
	if scrub_sound_cooldown > 0.0:
		scrub_sound_cooldown -= delta
	if fluid_sound_cooldown > 0.0:
		fluid_sound_cooldown -= delta
	var needs_ui_update = false
	
	if (filling_fluid != "" or draining_fluid != "") and Global.player_energy <= 0:
		filling_fluid = ""
		draining_fluid = ""
		needs_ui_update = true
		if supplies_label.text != "OUT OF ENERGY!":
			supplies_label.text = "OUT OF ENERGY!"
			supplies_label.add_theme_color_override("font_color", Color.RED)
	
	if filling_fluid != "":
		var f_data = Global.current_car["fluids"][filling_fluid]
		var f_info = Global.FLUID_POOL[filling_fluid]
		if f_data["level"] < 1.5:
			var fill_amount = FILL_RATE * delta
			var cost = fill_amount * f_info["cost_per_unit"]
			if Global.player_money >= cost:
				Global.player_money -= cost
				if not Global.current_car.has("money_spent"):
					Global.current_car["money_spent"] = 0.0
				Global.current_car["money_spent"] += cost
				Global.current_car["fluids_spent"] += cost
				f_data["level"] += fill_amount
				Global.player_energy -= 2.0 * delta
				needs_ui_update = true
				if fluid_sound_cooldown <= 0.0:
					fluid_sound_cooldown = 0.26
					Global.play_sound("fluid", 0.08)
	
	if draining_fluid != "":
		var f_data = Global.current_car["fluids"][draining_fluid]
		if f_data["level"] > 0:
			f_data["level"] -= DRAIN_RATE * delta
			if f_data["level"] <= 0:
				f_data["level"] = 0
				f_data["cleanliness"] = 1.0 # Fully drained becomes clean
			Global.player_energy -= 2.0 * delta
			needs_ui_update = true
			if fluid_sound_cooldown <= 0.0:
				fluid_sound_cooldown = 0.26
				Global.play_sound("fluid", 0.08)
			
	if needs_ui_update:
		update_ui()
		# Only save periodically, maybe not every frame. For now, rely on manual save or save on exit.

func format_time(mins: int) -> String:
	return Global.format_time(mins)

func update_ui() -> void:
	supplies_label.text = "Supplies: " + str(Global.cleaning_supplies) + " Uses Left"
	supplies_label.remove_theme_color_override("font_color")
	
	if active_tool == "sponge":
		sponge_btn.text = "[ ACTIVE ] Sponge"
		sponge_btn.modulate = Color(0.5, 1.0, 0.5)
	else:
		sponge_btn.text = "Grab Sponge (Clean Car)"
		sponge_btn.modulate = Color.WHITE
	if is_instance_valid(polisher_btn):
		if active_tool == "polisher":
			polisher_btn.text = "[ ACTIVE ] Buffer"
			polisher_btn.modulate = Color(0.55, 0.85, 1.0)
		else:
			polisher_btn.text = "Grab Buffer (Polish Paint)"
			polisher_btn.modulate = Color.WHITE
	if is_instance_valid(polish_status_label):
		var polish_pct := int(round(clampf(float(Global.current_car.get("paint_polish", 0.4)), 0.0, 1.0) * 100.0))
		if polish_pct >= 100:
			polish_status_label.text = "Paint Finish: Mirror Gloss!"
			polish_status_label.add_theme_color_override("font_color", Color(0.35, 0.92, 0.45))
		elif polish_pct >= 65:
			polish_status_label.text = "Paint Finish: Glossy (%d%%)" % polish_pct
			polish_status_label.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
		else:
			polish_status_label.text = "Paint Finish: Oxidized (%d%%)" % polish_pct
			polish_status_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
	if is_instance_valid(workshop_3d):
		workshop_3d.set_sponge_active(active_tool == "sponge")
		workshop_3d.set_polisher_active(active_tool == "polisher")
		workshop_3d.set_scrub_availability(Global.cleaning_supplies > 0, Global.player_energy > 0.0)
		workshop_3d.set_polish_availability(Global.player_energy > 0.0)
	if is_instance_valid(dirt_status_label):
		var remaining_dirt := 0
		if Global.current_car.has("dirt_spots"):
			for sp in Global.current_car["dirt_spots"]:
				if float(sp.get("health", 0.0)) > 0.0:
					remaining_dirt += 1
		if remaining_dirt == 0:
			dirt_status_label.text = "Exterior: Spotless!"
			dirt_status_label.add_theme_color_override("font_color", Color(0.35, 0.92, 0.45))
		elif remaining_dirt == 1:
			dirt_status_label.text = "Exterior Dirt: 1 spot left"
			dirt_status_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
		else:
			dirt_status_label.text = "Exterior Dirt: %d spots left" % remaining_dirt
			dirt_status_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
	money_label.text = "Bank: £" + str(int(Global.player_money))
	car_name_label.text = "Bay %d: %s" % [Global.active_bay_index + 1, Global.current_car["name"]]
	
	var unread_msgs = 0
	for m in Global.messages:
		if not m.get("read", true):
			unread_msgs += 1
			
	var notification_str = ""
	if unread_msgs > 0:
		notification_str += " | ✉️ " + str(unread_msgs)
	if Global.unread_deliveries > 0:
		notification_str += " | 📦 " + str(Global.unread_deliveries)

	day_time_label.text = "Day " + str(Global.current_day) + " - " + format_time(Global.current_time_mins) + notification_str
	energy_label.text = "Energy: " + str(int(Global.player_energy)) + "/" + str(int(Global.max_energy))

	# Modern HUD top bar sync
	if is_instance_valid(_hud_bay_badge_lbl):
		_hud_bay_badge_lbl.text = "BAY %d" % (Global.active_bay_index + 1)
	if is_instance_valid(_hud_car_name_lbl):
		_hud_car_name_lbl.text = str(Global.current_car.get("name", "Vehicle"))
	if is_instance_valid(_hud_money_lbl):
		_hud_money_lbl.text = "£%s" % _format_money(Global.player_money)
	if is_instance_valid(_hud_time_lbl):
		_hud_time_lbl.text = "Day %d  ·  %s" % [Global.current_day, format_time(Global.current_time_mins)]
	if is_instance_valid(_hud_msg_badge) and is_instance_valid(_hud_msg_lbl):
		_hud_msg_badge.visible = unread_msgs > 0
		_hud_msg_lbl.text = "%d MSG" % unread_msgs
	if is_instance_valid(_hud_deliv_badge) and is_instance_valid(_hud_deliv_lbl):
		_hud_deliv_badge.visible = Global.unread_deliveries > 0
		_hud_deliv_lbl.text = "%d DEL" % Global.unread_deliveries
	if is_instance_valid(_hud_energy_lbl):
		_hud_energy_lbl.text = "%d/%d" % [int(Global.player_energy), int(Global.max_energy)]
		_hud_energy_lbl.add_theme_color_override("font_color", UITheme.DANGER if Global.player_energy < 20 else UITheme.TEXT_PRIMARY)
	if is_instance_valid(energy_bar):
		energy_bar.max_value = Global.max_energy
		energy_bar.value = Global.player_energy
		var e_col := UITheme.DANGER if Global.player_energy < 20 else (UITheme.WARNING if Global.player_energy < 50 else UITheme.ACCENT)
		UITheme.style_progress_bar(energy_bar, e_col, 4)
	if is_instance_valid(_hud_restore_lbl) and is_instance_valid(restore_bar):
		var pct := int(round(_compute_restoration_pct()))
		_hud_restore_lbl.text = "%d%%" % pct
		restore_bar.value = pct
		UITheme.style_progress_bar(restore_bar, UITheme.SUCCESS if pct >= 100 else UITheme.ACCENT, 4)
	if is_instance_valid(_dirt_bar):
		var dirt_list: Array = Global.current_car.get("dirt_spots", [])
		var total_d := dirt_list.size()
		var clean_d := 0
		for sp in dirt_list:
			if float(sp.get("health", 0.0)) <= 0.0:
				clean_d += 1
		var d_pct := 100.0 if total_d <= 0 else (float(clean_d) / float(total_d)) * 100.0
		_dirt_bar.value = d_pct
		UITheme.style_progress_bar(_dirt_bar, UITheme.SUCCESS if d_pct >= 99.9 else UITheme.WARNING, 4)
	if is_instance_valid(_polish_bar):
		var pol := clampf(float(Global.current_car.get("paint_polish", 0.4)), 0.0, 1.0)
		_polish_bar.value = pol * 100.0
		UITheme.style_progress_bar(_polish_bar, UITheme.SUCCESS if pol >= 0.99 else (UITheme.ACCENT if pol >= 0.65 else UITheme.WARNING), 4)
	if is_instance_valid(sponge_btn):
		if active_tool == "sponge":
			sponge_btn.text = "Sponge Active"
			UITheme.style_button(sponge_btn, "pill_active", 8, 10, 7)
		else:
			sponge_btn.text = "Wash Sponge"
			UITheme.style_button(sponge_btn, "secondary", 8, 10, 7)
	if is_instance_valid(polisher_btn):
		if active_tool == "polisher":
			polisher_btn.text = "Buffer Active"
			UITheme.style_button(polisher_btn, "pill_active", 8, 10, 7)
		else:
			polisher_btn.text = "Paint Buffer"
			UITheme.style_button(polisher_btn, "secondary", 8, 10, 7)
	if is_instance_valid(ignition_btn):
		var verified := bool(Global.current_car.get("roadworthy_verified", false))
		var is_ev_car := (str(Global.current_car.get("fuel", "ice")) == "ev") or (str(Global.current_car.get("type", "ice")) == "ev")
		if verified:
			ignition_btn.text = "Verified Roadworthy  ·  Dyno"
			UITheme.style_button(ignition_btn, "pill_success", 8, 12, 8)
		else:
			ignition_btn.text = "EV Check & Dyno" if is_ev_car else "Ignition & Dyno"
			UITheme.style_button(ignition_btn, "accent", 8, 12, 8)
	
	if Global.player_energy < 20:
		energy_label.add_theme_color_override("font_color", Color.RED)
	else:
		energy_label.remove_theme_color_override("font_color")
		
	var scanner_used = Global.current_car["scanner_used"]
	var multimeter_used = Global.current_car["multimeter_used"]
	
	if Global.has_upgrade("pro_scanner"):
		scan_btn.visible = (not scanner_used) or (not multimeter_used)
		scan_btn.text = "Pro Full Scan (OBD + Wiring)"
		multi_btn.visible = false
	else:
		scan_btn.visible = not scanner_used
		scan_btn.text = "OBD Scan (Solus Pro)"
		multi_btn.visible = not multimeter_used
	if is_instance_valid(_diag_done_badge):
		_diag_done_badge.visible = (not scan_btn.visible) and (not multi_btn.visible)
	
	var parts = Global.current_car["parts"]
	var pending_issues := 0
	for p_name in parts.keys():
		var p_data = parts[p_name]
		var btn = part_buttons[p_name]
		var card = part_cards.get(p_name, null)
		
		var required_tool_used = (p_data["tool"] == "scanner" and scanner_used) or (p_data["tool"] == "multimeter" and multimeter_used)
		
		if required_tool_used:
			btn.visible = true
			if is_instance_valid(card):
				card.visible = true
			var info := update_part_status(btn, p_name, p_data)
			if float(p_data.get("health", 0.0)) < 100.0:
				pending_issues += 1
			if is_instance_valid(workshop_3d):
				workshop_3d.update_part_marker(p_name, true, info["color"], info["status"])
		else:
			btn.visible = false
			if is_instance_valid(card):
				card.visible = false
			if is_instance_valid(workshop_3d):
				workshop_3d.update_part_marker(p_name, false, Color.RED, "")

	var pending_fluids := 0
	if Global.current_car.has("fluids"):
		var fluids = Global.current_car["fluids"]
		for f_name in fluids.keys():
			var f_data = fluids[f_name]
			if float(f_data.get("cleanliness", 0.0)) < 0.5 or float(f_data.get("level", 0.0)) < 0.8 or float(f_data.get("level", 0.0)) > 1.1:
				pending_fluids += 1
			if fluid_panels.has(f_name):
				fluid_panels[f_name].update_visuals(f_data)

	# Update tab labels with compact pending counts
	if _drawer_tab_btns.size() >= 3:
		_drawer_tab_btns[0].text = "Repairs (%d)" % pending_issues if pending_issues > 0 else "Repairs"
		_drawer_tab_btns[1].text = "Fluids (%d)" % pending_fluids if pending_fluids > 0 else "Fluids"
		_drawer_tab_btns[2].text = "Detailing"
	if _drawer_tab_btns.size() >= 4:
		var mot_d := Global.get_car_mot(Global.current_car)
		var mot_st := str(mot_d.get("status", "none"))
		if mot_st == "pass":
			_drawer_tab_btns[3].text = "MOT ✓"
		elif mot_st == "pending":
			_drawer_tab_btns[3].text = "MOT..."
		elif mot_st == "fail":
			var unfixed := MOTService.get_unfixed_count(Global.current_car)
			_drawer_tab_btns[3].text = "MOT (%d)" % unfixed if unfixed > 0 else "MOT"
		else:
			_drawer_tab_btns[3].text = "MOT"
	_refresh_mot_tab()
	if is_instance_valid(workshop_3d) and workshop_3d.has_method("apply_mot_defect_visuals"):
		workshop_3d.apply_mot_defect_visuals(Global.current_car)

	_refresh_paint_swatch_selection()

	check_car_status()
	sell_btn.disabled = not Global.current_car["is_fully_repaired"]
	if Global.current_car["is_fully_repaired"]:
		sell_btn.text = "List Car For Sale"
		UITheme.style_button(sell_btn, "success", 9, 14, 10)
	else:
		sell_btn.text = "Complete Repairs to Sell"
		UITheme.style_button(sell_btn, "ghost", 9, 14, 10)

func update_part_status(btn: Button, p_name: String, p_data: Dictionary) -> Dictionary:
	var display_name = p_name.replace("_", " ").capitalize()
	var zone := Workshop3DScript.get_part_zone(p_name)
	var badge_info: Dictionary = part_status_badges.get(p_name, {})
	var badge_panel: PanelContainer = badge_info.get("panel", null)
	var badge_lbl: Label = badge_info.get("label", null)

	var status_label := "OK"
	var status_col := UITheme.SUCCESS
	var marker_col := Color(0.2, 0.8, 0.2, 1.0)
	var marker_txt := "Repaired [OK]"
	var btn_text := "Done"
	var btn_variant := "ghost"
	var btn_disabled := true

	if p_data["health"] < 100.0:
		var in_transit = false
		var cur_car_id = Global.current_car.get("id", "")
		for o in Global.pending_orders:
			if o["part_name"] == p_name:
				var order_car_id = o.get("car_id", "")
				if order_car_id == "" or order_car_id == cur_car_id:
					in_transit = true
					break
				
		if Global.part_inventory.get(p_name, 0) > 0 or Global.part_inventory.get(p_name + "_used", 0) > 0:
			status_label = "READY"
			status_col = UITheme.ACCENT
			marker_col = Color(0.2, 0.5, 1.0, 1.0)
			marker_txt = "Ready to Install"
			btn_text = "Install"
			btn_variant = "primary"
			btn_disabled = false
		elif in_transit:
			status_label = "TRANSIT"
			status_col = UITheme.WARNING
			marker_col = Color(1.0, 0.8, 0.2, 1.0)
			marker_txt = "In Transit"
			btn_text = "Shipping"
			btn_variant = "ghost"
			btn_disabled = true
		else:
			status_label = "FAULT"
			status_col = UITheme.DANGER
			marker_col = Color(0.9, 0.2, 0.2, 1.0)
			marker_txt = "Needs Order"
			btn_text = "Order"
			btn_variant = "danger"
			btn_disabled = false

	btn.text = btn_text
	btn.disabled = btn_disabled
	UITheme.style_button(btn, btn_variant, 7, 10, 5)
	btn.tooltip_text = "%s (%s)" % [display_name, "Hood" if zone == "engine_bay" else "Lift"]

	if is_instance_valid(badge_panel) and is_instance_valid(badge_lbl):
		badge_lbl.text = status_label
		badge_lbl.add_theme_color_override("font_color", status_col.lerp(Color.WHITE, 0.25))
		badge_panel.add_theme_stylebox_override(
			"panel",
			UITheme.box(Color(status_col.r, status_col.g, status_col.b, 0.18), Color(status_col.r, status_col.g, status_col.b, 0.65), 5, 1, 6, 2)
		)

	return {"color": marker_col, "status": marker_txt}

func _open_fluid_minigame(f_name: String) -> void:
	if is_instance_valid(active_minigame) or Global.current_car.is_empty():
		return
	if not Global.current_car.has("fluids") or not Global.current_car["fluids"].has(f_name):
		return
	var f_data: Dictionary = Global.current_car["fluids"][f_name]
	var f_info: Dictionary = Global.FLUID_POOL[f_name]
	var is_lifted: bool = is_instance_valid(workshop_3d) and workshop_3d.is_zone_accessible("undercarriage")
	var is_hood: bool = is_instance_valid(workshop_3d) and workshop_3d.is_zone_accessible("engine_bay")
	if is_instance_valid(workshop_3d):
		workshop_3d.highlight_fluid(f_name, "")
	var fg = FluidMinigameScript.new()
	fg.setup(f_name, str(f_info["name"]), float(f_data["level"]), float(f_data["cleanliness"]), float(f_info["cost_per_unit"]), {
		"lift_raised": is_lifted,
		"hood_open": is_hood,
	})
	fg.completed.connect(_on_fluid_minigame_completed)
	fg.cancelled.connect(func():
		active_minigame = null
		if is_instance_valid(workshop_3d):
			workshop_3d.highlight_fluid(f_name, "")
	)
	fg.raise_lift_requested.connect(func():
		active_minigame = null
		if is_instance_valid(workshop_3d):
			if not workshop_3d.are_all_lift_arms_aligned():
				workshop_3d.enter_lift_arm_mode()
				spawn_floating_text("Position all 4 lift arms first! (%d/4)" % workshop_3d.get_aligned_arm_count(), get_global_mouse_position(), Color(1.0, 0.78, 0.30))
			else:
				workshop_3d.focus_undercarriage()
				spawn_floating_text("Raising lift — click Service Fluid again to drain!", get_global_mouse_position(), Color.CYAN)
	)
	active_minigame = fg
	$CanvasLayer/Control.add_child(fg)

func _on_fluid_minigame_completed(f_name: String, new_level: float, new_cleanliness: float, money_spent: float, perfect: bool) -> void:
	active_minigame = null
	if is_instance_valid(workshop_3d):
		workshop_3d.highlight_fluid(f_name, "")
	if Global.current_car.is_empty() or not Global.current_car.get("fluids", {}).has(f_name):
		return
	var f_data: Dictionary = Global.current_car["fluids"][f_name]
	f_data["level"] = snappedf(new_level, 0.01)
	f_data["cleanliness"] = snappedf(new_cleanliness, 0.01)
	Global.player_money = maxf(0.0, Global.player_money - money_spent)
	Global.current_car["money_spent"] = float(Global.current_car.get("money_spent", 0.0)) + money_spent
	Global.current_car["fluids_spent"] = float(Global.current_car.get("fluids_spent", 0.0)) + money_spent
	if not perfect:
		Global.player_energy = maxf(0.0, Global.player_energy - 5.0)
	var arrived := Global.advance_time(10)
	_show_arrived_parts(arrived)
	spawn_floating_text("Perfect Fluid Service!" if perfect else "Fluid Serviced!", get_global_mouse_position(), Color.GOLD if perfect else Color.GREEN)
	Global.save_game()
	update_ui()

func _on_scan_button_pressed() -> void:
	if is_instance_valid(active_minigame):
		return
	if Global.player_energy < 10.0:
		spawn_floating_text("Not enough Energy!", get_global_mouse_position(), Color.RED)
		return
	var dg = DiagnosticMinigameScript.new()
	dg.setup("scanner", Global.current_car.get("parts", {}), Global.has_upgrade("pro_scanner"))
	dg.completed.connect(_on_diagnostic_completed)
	dg.cancelled.connect(func(): active_minigame = null)
	active_minigame = dg
	$CanvasLayer/Control.add_child(dg)

func _on_multimeter_button_pressed() -> void:
	if is_instance_valid(active_minigame):
		return
	if Global.player_energy < 10.0:
		spawn_floating_text("Not enough Energy!", get_global_mouse_position(), Color.RED)
		return
	var dg = DiagnosticMinigameScript.new()
	dg.setup("multimeter", Global.current_car.get("parts", {}), false)
	dg.completed.connect(_on_diagnostic_completed)
	dg.cancelled.connect(func(): active_minigame = null)
	active_minigame = dg
	$CanvasLayer/Control.add_child(dg)

func _on_diagnostic_completed(diag_mode: String) -> void:
	active_minigame = null
	if not try_consume_energy_and_time(10.0, 15):
		return
	if diag_mode == "pro":
		Global.current_car["scanner_used"] = true
		Global.current_car["multimeter_used"] = true
	elif diag_mode == "scanner":
		Global.current_car["scanner_used"] = true
	elif diag_mode == "multimeter":
		Global.current_car["multimeter_used"] = true
	Global.save_game()
	update_ui()

func repair_part(part_name: String) -> void:
	if is_instance_valid(active_minigame):
		return
	var part = Global.current_car["parts"][part_name]
	
	if Global.part_inventory.get(part_name, 0) > 0 or Global.part_inventory.get(part_name + "_used", 0) > 0:
		var zone := Workshop3DScript.get_part_zone(part_name)
		if is_instance_valid(workshop_3d) and not workshop_3d.is_zone_accessible(zone):
			if zone == "engine_bay":
				workshop_3d.focus_engine_bay()
				spawn_floating_text("Opening hood — click again to install!", get_global_mouse_position(), Color.CYAN)
			else:
				if not workshop_3d.are_all_lift_arms_aligned():
					workshop_3d.enter_lift_arm_mode()
					spawn_floating_text("Position all 4 lift arms under the car first! (%d/4)" % workshop_3d.get_aligned_arm_count(), get_global_mouse_position(), Color(1.0, 0.78, 0.30))
				else:
					workshop_3d.focus_undercarriage()
					spawn_floating_text("Raising lift — click again to install!", get_global_mouse_position(), Color.CYAN)
			return
		if Global.player_energy < 20.0:
			spawn_floating_text("Not enough Energy!", get_global_mouse_position(), Color.RED)
			return
		var mg: Control
		if part_name == "timing_chain":
			mg = TimingChainMinigameScript.new()
		elif part_name == "dpf_filter":
			mg = DPFMinigameScript.new()
		elif part_name == "exhaust_backbox":
			mg = ExhaustMinigameScript.new()
		elif part_name == "brake_lines" or part_name == "front_upper_control_arm":
			mg = BrakeMinigameScript.new()
		elif part_name == "clutch_assembly":
			mg = ClutchMinigameScript.new()
		else:
			mg = InstallMinigameScript.new()
		mg.setup(part_name, part.get("tool", "scanner"), part.get("cost", 100.0), {
			"mileage": int(Global.current_car.get("mileage", 60000)),
			"source_type": str(Global.current_car.get("source_type", "classified")),
		})
		mg.completed.connect(_on_minigame_completed.bind(part_name))
		mg.cancelled.connect(func(): active_minigame = null)
		active_minigame = mg
		$CanvasLayer/Control.add_child(mg)
	else:
		current_order_part = part_name
		current_order_cost = Global.get_discounted_part_cost(float(part["cost"]))
		order_part_name_label.text = "Part: " + part_name.replace("_", " ").capitalize()
		if Global.has_upgrade("trade_account"):
			order_part_name_label.text += " (Trade -15%)"
		
		condition_options.clear()
		condition_options.add_item("New (100% Reliable)")
		condition_options.add_item("Used (50% Cost, 20% Fail Rate)")
		
		delivery_options.clear()
		delivery_options.add_item("Standard (2 Days) - Free")
		if Global.has_upgrade("trade_account"):
			delivery_options.add_item("Next Day (Tomorrow) - Free (Trade)")
			delivery_options.add_item("Same Day (2 Hours) - £25 (Trade)")
		else:
			delivery_options.add_item("Next Day (Tomorrow) - £15")
			delivery_options.add_item("Same Day (2 Hours) - £50")
		
		_update_order_price(0)
		if is_instance_valid(_order_backdrop):
			_order_backdrop.visible = true
		order_modal.visible = true

func _on_minigame_completed(misses: int, part_name: String) -> void:
	active_minigame = null
	if Global.current_car.is_empty() or not Global.current_car["parts"].has(part_name):
		return
	var part = Global.current_car["parts"][part_name]
	var energy_cost = 15.0 if misses == 0 else (20.0 + misses * 5.0)
	var time_cost = 40 if misses == 0 else (60 + misses * 15)
	Global.player_energy = maxf(0.0, Global.player_energy - energy_cost)
	var arrived := Global.advance_time(time_cost)
	_show_arrived_parts(arrived)

	var used_failed = false
	var installed_used = false
	if Global.part_inventory.get(part_name, 0) > 0:
		Global.part_inventory[part_name] -= 1
	elif Global.part_inventory.get(part_name + "_used", 0) > 0:
		Global.part_inventory[part_name + "_used"] -= 1
		installed_used = true
		if randf() < 0.20:
			used_failed = true

	if used_failed:
		spawn_floating_text("Part Failed!", get_global_mouse_position(), Color.RED)
	else:
		if installed_used:
			Global.current_car["used_parts_installed"] = int(Global.current_car.get("used_parts_installed", 0)) + 1
		Global.current_car["parts_repaired"].append(part_name)
		part["health"] = 100.0
		Global.play_sound("repair")
		if misses == 0:
			spawn_floating_text("Perfect Install! (-20m)", get_global_mouse_position(), Color.GOLD)
		else:
			spawn_floating_text("Installed (+%dm)" % (misses * 15), get_global_mouse_position(), Color.ORANGE)

	Global.save_game()
	if is_instance_valid(workshop_3d):
		workshop_3d.refresh_exhaust_condition()
		if not arrived.is_empty():
			workshop_3d.refresh_computer_notifications()
	update_ui()

func check_car_status() -> void:
	var all_fixed = true
	for part_name in Global.current_car["parts"]:
		if Global.current_car["parts"][part_name]["health"] < 100.0:
			all_fixed = false
			break
			
	if all_fixed and Global.current_car.has("fluids"):
		for f_name in Global.current_car["fluids"]:
			var f_data = Global.current_car["fluids"][f_name]
			if f_data["cleanliness"] < 0.5 or f_data["level"] < 0.8 or f_data["level"] > 1.1:
				all_fixed = false
				break
				
	Global.current_car["is_fully_repaired"] = all_fixed

func _on_sell_button_pressed() -> void:
	if Global.current_car["is_fully_repaired"]:
		var purchase = float(Global.current_car.get("purchase_price", 0.0))
		var spent = float(Global.current_car.get("money_spent", 0.0))
		var total_cost = purchase + spent
		var est_val = float(Global.current_car.get("resale_value", 0.0))
		var default_ask = int(round(est_val + 500.0))
		var mot_d := Global.get_car_mot(Global.current_car)
		var mot_st := str(mot_d.get("status", "none"))
		var mot_note := "MOT: Valid 12-Month Pass (+8% included)" if mot_st == "pass" else "Tip: Pass an MOT test for +8% resale value"
		market_value_label.text = "Market Value: £%s   ·   Purchase: £%s\nRepair & Cosmetics: £%s   ·   Total Cost: £%s\n%s" % [
			_format_money(est_val),
			_format_money(purchase),
			_format_money(spent),
			_format_money(total_cost),
			mot_note,
		]
		asking_input.text = str(default_ask)
		_update_sell_profit_preview(asking_input.text)
		
		for child in offers_vbox.get_children():
			child.queue_free()

			
		list_button.text = "Publish Ad"
		list_button.disabled = false
		asking_input.editable = true
		sell_backdrop.visible = true
		sell_modal.visible = true
		sell_modal.pivot_offset = sell_modal.size / 2
		sell_modal.scale = Vector2.ZERO
		var tween = create_tween()
		tween.tween_property(sell_modal, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_publish_ad_pressed() -> void:
	if _publishing_ad:
		return
	var asking_text = asking_input.text.strip_edges()
	if not asking_text.is_valid_float() and not asking_text.is_valid_int():
		return
	_publishing_ad = true
	list_button.disabled = true
	if is_instance_valid(workshop_3d) and not Global.current_car.is_empty():
		var car_id := str(Global.current_car.get("id", "unknown"))
		var after_path := "user://snapshots/%s_after.png" % car_id
		var ok: bool = await workshop_3d.capture_snapshot_async(after_path, true)
		if ok:
			Global.current_car["after_snapshot"] = after_path
		
	var asking_price = asking_text.to_float()
	Global.current_car["asking_price"] = asking_price
	Global.listed_cars.append(Global.current_car.duplicate(true))
	Global.current_car.clear()
	Global.save_game()
	
	get_tree().change_scene_to_file(ScenePaths.GARAGE_HUB)

func _on_menu_button_pressed() -> void:
	Global.save_game()
	get_tree().change_scene_to_file(ScenePaths.GARAGE_HUB)

func _on_computer_clicked() -> void:
	Global.save_game()
	Global.return_to_workshop_from_market = true
	get_tree().change_scene_to_file(ScenePaths.MARKETPLACE)

func _on_bay_switch_requested(bay_index: int) -> void:
	if bay_index == Global.active_bay_index:
		return
	if bay_index < 0 or bay_index >= Global.garage_capacity:
		return
	if bay_index >= Global.garage_cars.size() or Global.garage_cars[bay_index].is_empty():
		return
	Global.save_game()
	Global.select_bay(bay_index)
	get_tree().change_scene_to_file(ScenePaths.WORKSHOP)

func try_consume_energy_and_time(energy_cost: float, time_mins: int) -> bool:
	if Global.player_energy >= energy_cost:
		Global.player_energy -= energy_cost
		var arrived := Global.advance_time(time_mins)
		_show_arrived_parts(arrived)
		if is_instance_valid(workshop_3d) and not arrived.is_empty():
			workshop_3d.refresh_computer_notifications()
		return true
	
	spawn_floating_text("Not enough Energy!", get_global_mouse_position(), Color.RED)
	return false

func _on_end_day() -> void:
	var summary := Global.end_day()
	_show_arrived_parts(summary.get("arrived_parts", []))
	Global.show_day_summary_modal(summary)
	update_ui()

func _on_buy_coffee() -> void:
	if Global.player_money >= 5.0:
		if Global.player_energy >= Global.max_energy:
			spawn_floating_text("Energy Full!", get_global_mouse_position(), Color.YELLOW)
			return
			
		Global.player_money -= 5.0
		Global.player_energy = min(Global.player_energy + 30.0, Global.max_energy)
		spawn_floating_text("+30 Energy", get_global_mouse_position(), Color.CYAN)
		Global.save_game()
		update_ui()
	else:
		spawn_floating_text("Not enough money!", get_global_mouse_position(), Color.RED)


func spawn_floating_text(text: String, pos: Vector2, color: Color = Color.WHITE) -> void:
	var label = Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.position = pos
	add_child(label)
	
	var tween = create_tween()
	tween.tween_property(label, "position", pos + Vector2(0, -50), 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 1.0)
	tween.tween_callback(label.queue_free)

func _update_order_price(_idx: int) -> void:
	var orig_base := current_order_cost
	var is_used := (condition_options.selected == 1)
	var cond_base := orig_base * (0.5 if is_used else 1.0)
	var has_trade := Global.has_upgrade("trade_account")
	var delivery_fee := 0.0
	var eta := "2 Days"
	if delivery_options.selected == 1:
		delivery_fee = 0.0 if has_trade else 15.0
		eta = "Tomorrow"
	elif delivery_options.selected == 2:
		delivery_fee = 25.0 if has_trade else 50.0
		eta = "2 Hours"
	var total := cond_base + delivery_fee
	place_order_btn.text = "Place Order (£%s)" % _format_money(total)
	if is_instance_valid(_order_breakdown_lbl):
		var cond_line := "Used (50% off, 20% fail risk)" if is_used else "New OEM (100% reliable)"
		var trade_note := "  [Trade -15%]" if has_trade else ""
		_order_breakdown_lbl.text = "Part: £%s%s   ·   %s\nDelivery: %s (%s)\nTotal: £%s" % [
			_format_money(cond_base),
			trade_note,
			cond_line,
			"Free" if delivery_fee <= 0.0 else "£%s" % _format_money(delivery_fee),
			eta,
			_format_money(total),
		]

func _on_place_order_pressed() -> void:
	var base = current_order_cost
	var is_used = (condition_options.selected == 1)
	if is_used:
		base = base * 0.5
		
	var has_trade := Global.has_upgrade("trade_account")
	var delivery_fee = 0.0
	var days_to_add = 2
	var mins_to_add = 0
	
	if delivery_options.selected == 1:
		delivery_fee = 0.0 if has_trade else 15.0
		days_to_add = 1
	elif delivery_options.selected == 2:
		delivery_fee = 25.0 if has_trade else 50.0
		days_to_add = 0
		mins_to_add = 120
		
	var total_cost = base + delivery_fee
	if Global.player_money >= total_cost:
		Global.player_money -= total_cost
		if not Global.current_car.has("money_spent"):
			Global.current_car["money_spent"] = 0.0
		Global.current_car["money_spent"] += total_cost
		Global.current_car["parts_spent"] += total_cost
		
		var arrival_day = Global.current_day + days_to_add
		var arrival_time = Global.current_time_mins + mins_to_add
		if arrival_time >= 1440:
			arrival_day += 1
			arrival_time -= 1440
			
		Global.pending_orders.append({
			"part_name": current_order_part,
			"car_id": Global.current_car.get("id", ""),
			"arrival_day": arrival_day,
			"arrival_time_mins": arrival_time,
			"is_used": is_used
		})
		
		Global.play_sound("buy")
		Global.save_game()
		
		_close_order_modal()
		spawn_floating_text("-£" + str(int(total_cost)), get_global_mouse_position(), Color.RED)
		update_ui()
	else:
		spawn_floating_text("Not enough money!", get_global_mouse_position(), Color.RED)

# ------------------------------------------------------------------------------
# Modern Floating HUD, Tabbed Glass Drawer & Polished Modals
# ------------------------------------------------------------------------------

func _format_money(val: float) -> String:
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

func _close_order_modal() -> void:
	if is_instance_valid(_order_backdrop):
		_order_backdrop.visible = false
	if is_instance_valid(order_modal):
		order_modal.visible = false

func _setup_order_modal_polish() -> void:
	var root_ctrl := $CanvasLayer/Control as Control
	_order_backdrop = ColorRect.new()
	_order_backdrop.name = "OrderBackdrop"
	_order_backdrop.visible = false
	_order_backdrop.color = Color(0.02, 0.03, 0.05, 0.68)
	_order_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_order_backdrop.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_close_order_modal()
	)
	root_ctrl.add_child(_order_backdrop)
	root_ctrl.move_child(_order_backdrop, order_modal.get_index())

	order_modal.custom_minimum_size = Vector2(440, 340)
	order_modal.offset_left = -220
	order_modal.offset_top = -170
	order_modal.offset_right = 220
	order_modal.offset_bottom = 170
	order_modal.add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL_SOLID, UITheme.BORDER_LIGHT, 14, 1, 18, 16))
	UITheme.style_button(cancel_order_btn, "ghost", 8, 14, 8)
	UITheme.style_button(place_order_btn, "primary", 8, 14, 8)

	var vbox := order_modal.get_node_or_null("Margin/VBox") as VBoxContainer
	if vbox:
		var breakdown_card := UITheme.make_card(UITheme.CARD_BG, UITheme.BORDER, 8, 12, 8)
		_order_breakdown_lbl = Label.new()
		_order_breakdown_lbl.add_theme_font_size_override("font_size", 12)
		_order_breakdown_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		breakdown_card.add_child(_order_breakdown_lbl)
		vbox.add_child(breakdown_card)
		vbox.move_child(breakdown_card, max(0, vbox.get_child_count() - 2))

func _setup_sell_modal_polish() -> void:
	sell_modal.custom_minimum_size = Vector2(480, 380)
	sell_modal.offset_left = -240
	sell_modal.offset_top = -190
	sell_modal.offset_right = 240
	sell_modal.offset_bottom = 190
	var vbox := sell_modal.get_node_or_null("Margin/VBox") as VBoxContainer
	if vbox:
		_sell_profit_lbl = Label.new()
		_sell_profit_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_sell_profit_lbl.add_theme_font_size_override("font_size", 14)
		_sell_profit_lbl.add_theme_color_override("font_color", UITheme.SUCCESS)
		vbox.add_child(_sell_profit_lbl)
		vbox.move_child(_sell_profit_lbl, 2)
	if is_instance_valid(asking_input):
		asking_input.text_changed.connect(_update_sell_profit_preview)

func _update_sell_profit_preview(text: String) -> void:
	if not is_instance_valid(_sell_profit_lbl) or Global.current_car.is_empty():
		return
	var clean := text.strip_edges()
	if not clean.is_valid_float() and not clean.is_valid_int():
		_sell_profit_lbl.text = "Enter a valid asking price"
		_sell_profit_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		return
	var ask := clean.to_float()
	var total_cost := float(Global.current_car.get("purchase_price", 0.0)) + float(Global.current_car.get("money_spent", 0.0))
	var profit := ask - total_cost
	if profit >= 0.0:
		_sell_profit_lbl.text = "Projected Profit: +£%s" % _format_money(profit)
		_sell_profit_lbl.add_theme_color_override("font_color", UITheme.SUCCESS)
	else:
		_sell_profit_lbl.text = "Projected Loss: -£%s" % _format_money(absf(profit))
		_sell_profit_lbl.add_theme_color_override("font_color", UITheme.DANGER)

func _ensure_modals_on_top() -> void:
	var root_ctrl := $CanvasLayer/Control as Control
	if is_instance_valid(_order_backdrop):
		root_ctrl.move_child(_order_backdrop, -1)
	if is_instance_valid(order_modal):
		root_ctrl.move_child(order_modal, -1)
	if is_instance_valid(sell_backdrop):
		root_ctrl.move_child(sell_backdrop, -1)
	if is_instance_valid(sell_modal):
		root_ctrl.move_child(sell_modal, -1)

func _build_modern_workshop_ui() -> void:
	var root_ctrl := $CanvasLayer/Control as Control

	# --- 1. Persistent Floating Top HUD Bar ---
	var top_bar := UITheme.make_card(UITheme.PANEL_GLASS, UITheme.BORDER, 12, 14, 8)
	top_bar.name = "WorkshopTopHUD"
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.anchor_top = 0.0
	top_bar.anchor_bottom = 0.0
	top_bar.offset_left = 14
	top_bar.offset_right = -14
	top_bar.offset_top = 12
	top_bar.offset_bottom = 64
	root_ctrl.add_child(top_bar)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 18)
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_child(top_row)

	# Left: Bay badge + Car name
	var car_group := HBoxContainer.new()
	car_group.add_theme_constant_override("separation", 10)
	top_row.add_child(car_group)

	var bay_badge := UITheme.make_badge("BAY 1", UITheme.ACCENT, 11)
	_hud_bay_badge_lbl = bay_badge.get_child(0) as Label
	car_group.add_child(bay_badge)

	_hud_car_name_lbl = Label.new()
	_hud_car_name_lbl.text = "Vehicle"
	_hud_car_name_lbl.add_theme_font_size_override("font_size", 16)
	_hud_car_name_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	car_group.add_child(_hud_car_name_lbl)

	var spacer_l := Control.new()
	spacer_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer_l)

	# Center: Compact Energy & Restoration gauges
	var meters_group := HBoxContainer.new()
	meters_group.add_theme_constant_override("separation", 18)
	top_row.add_child(meters_group)

	var energy_box := VBoxContainer.new()
	energy_box.add_theme_constant_override("separation", 3)
	var e_hdr := HBoxContainer.new()
	e_hdr.add_theme_constant_override("separation", 8)
	var e_cap := UITheme.make_section_title("Energy", 10)
	e_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e_hdr.add_child(e_cap)
	_hud_energy_lbl = Label.new()
	_hud_energy_lbl.text = "100/100"
	_hud_energy_lbl.add_theme_font_size_override("font_size", 11)
	e_hdr.add_child(_hud_energy_lbl)
	energy_box.add_child(e_hdr)
	energy_bar = ProgressBar.new()
	energy_bar.custom_minimum_size = Vector2(130, 8)
	energy_bar.min_value = 0.0
	energy_bar.max_value = Global.max_energy
	energy_bar.show_percentage = false
	UITheme.style_progress_bar(energy_bar, UITheme.ACCENT, 4)
	energy_box.add_child(energy_bar)
	meters_group.add_child(energy_box)

	var rest_box := VBoxContainer.new()
	rest_box.add_theme_constant_override("separation", 3)
	var r_hdr := HBoxContainer.new()
	r_hdr.add_theme_constant_override("separation", 8)
	var r_cap := UITheme.make_section_title("Restoration", 10)
	r_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_hdr.add_child(r_cap)
	_hud_restore_lbl = Label.new()
	_hud_restore_lbl.text = "0%"
	_hud_restore_lbl.add_theme_font_size_override("font_size", 11)
	_hud_restore_lbl.add_theme_color_override("font_color", UITheme.SUCCESS)
	r_hdr.add_child(_hud_restore_lbl)
	rest_box.add_child(r_hdr)
	restore_bar = ProgressBar.new()
	restore_bar.custom_minimum_size = Vector2(130, 8)
	restore_bar.min_value = 0.0
	restore_bar.max_value = 100.0
	restore_bar.show_percentage = false
	UITheme.style_progress_bar(restore_bar, UITheme.SUCCESS, 4)
	rest_box.add_child(restore_bar)
	meters_group.add_child(rest_box)

	var spacer_r := Control.new()
	spacer_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer_r)

	# Right: Bank, Day/Time, Notification pills
	var right_group := HBoxContainer.new()
	right_group.add_theme_constant_override("separation", 12)
	top_row.add_child(right_group)

	_hud_notif_box = HBoxContainer.new()
	_hud_notif_box.add_theme_constant_override("separation", 6)
	right_group.add_child(_hud_notif_box)

	_hud_msg_badge = UITheme.make_badge("0 MSG", UITheme.WARNING, 10)
	_hud_msg_lbl = _hud_msg_badge.get_child(0) as Label
	_hud_msg_badge.visible = false
	_hud_notif_box.add_child(_hud_msg_badge)

	_hud_deliv_badge = UITheme.make_badge("0 DEL", UITheme.ACCENT, 10)
	_hud_deliv_lbl = _hud_deliv_badge.get_child(0) as Label
	_hud_deliv_badge.visible = false
	_hud_notif_box.add_child(_hud_deliv_badge)

	_hud_time_lbl = Label.new()
	_hud_time_lbl.text = "Day 1  ·  08:00"
	_hud_time_lbl.add_theme_font_size_override("font_size", 13)
	_hud_time_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	right_group.add_child(_hud_time_lbl)

	var money_pill := UITheme.make_card(Color(0.08, 0.22, 0.14, 0.72), Color(0.16, 0.65, 0.36, 0.65), 8, 10, 4)
	_hud_money_lbl = Label.new()
	_hud_money_lbl.text = "£0"
	_hud_money_lbl.add_theme_font_size_override("font_size", 15)
	_hud_money_lbl.add_theme_color_override("font_color", UITheme.SUCCESS.lerp(Color.WHITE, 0.22))
	money_pill.add_child(_hud_money_lbl)
	right_group.add_child(money_pill)

	# --- 2. Floating Expand Pill (shown when drawer is collapsed) ---
	_drawer_expand_btn = Button.new()
	_drawer_expand_btn.name = "ExpandDrawerButton"
	_drawer_expand_btn.text = "« Inspector"
	_drawer_expand_btn.visible = false
	_drawer_expand_btn.custom_minimum_size = Vector2(108, 36)
	_drawer_expand_btn.add_theme_font_size_override("font_size", 12)
	UITheme.style_button(_drawer_expand_btn, "accent", 9, 12, 6)
	_drawer_expand_btn.anchor_left = 1.0
	_drawer_expand_btn.anchor_right = 1.0
	_drawer_expand_btn.anchor_top = 0.0
	_drawer_expand_btn.anchor_bottom = 0.0
	_drawer_expand_btn.offset_left = -122
	_drawer_expand_btn.offset_right = -14
	_drawer_expand_btn.offset_top = 76
	_drawer_expand_btn.offset_bottom = 112
	_drawer_expand_btn.pressed.connect(_toggle_drawer)
	root_ctrl.add_child(_drawer_expand_btn)

	# --- 3. Floating Rounded Glass Right Inspector Drawer ---
	_drawer_panel = UITheme.make_card(UITheme.PANEL_GLASS, UITheme.BORDER, 14, 14, 12)
	_drawer_panel.name = "InspectorDrawer"
	_drawer_panel.anchor_left = 1.0
	_drawer_panel.anchor_right = 1.0
	_drawer_panel.anchor_top = 0.0
	_drawer_panel.anchor_bottom = 1.0
	_drawer_panel.offset_left = -378
	_drawer_panel.offset_right = -14
	_drawer_panel.offset_top = 76
	_drawer_panel.offset_bottom = -14
	root_ctrl.add_child(_drawer_panel)

	var drawer_vbox := VBoxContainer.new()
	drawer_vbox.add_theme_constant_override("separation", 10)
	_drawer_panel.add_child(drawer_vbox)

	# Drawer header
	var d_hdr := HBoxContainer.new()
	d_hdr.add_theme_constant_override("separation", 8)
	drawer_vbox.add_child(d_hdr)

	var d_title := UITheme.make_section_title("Workshop Inspector", 12)
	d_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	d_hdr.add_child(d_title)

	var collapse_btn := Button.new()
	collapse_btn.text = "Hide »"
	collapse_btn.custom_minimum_size = Vector2(68, 26)
	collapse_btn.add_theme_font_size_override("font_size", 11)
	UITheme.style_button(collapse_btn, "ghost", 6, 8, 3)
	collapse_btn.pressed.connect(_toggle_drawer)
	d_hdr.add_child(collapse_btn)

	# Segmented Tab Bar
	var tab_bg := UITheme.make_card(Color(0.045, 0.062, 0.090, 0.85), UITheme.BORDER, 9, 4, 4)
	drawer_vbox.add_child(tab_bg)
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 4)
	tab_bg.add_child(tab_row)

	_drawer_tab_btns.clear()
	_drawer_tab_pages.clear()
	var tab_names := ["Repairs", "Fluids", "Detailing", "MOT"]
	for i in range(tab_names.size()):
		var tbtn := Button.new()
		tbtn.text = tab_names[i]
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.custom_minimum_size = Vector2(0, 32)
		tbtn.add_theme_font_size_override("font_size", 12)
		tbtn.pressed.connect(_switch_drawer_tab.bind(i))
		tab_row.add_child(tbtn)
		_drawer_tab_btns.append(tbtn)

	# Scrollable tab body
	var body_holder := Control.new()
	body_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drawer_vbox.add_child(body_holder)

	_build_tab_repairs(body_holder)
	_build_tab_fluids(body_holder)
	_build_tab_detailing(body_holder)
	_build_tab_mot(body_holder)
	_switch_drawer_tab(0)

	# Sticky Drawer Footer (always visible!)
	var footer_sep := HSeparator.new()
	drawer_vbox.add_child(footer_sep)

	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation", 6)
	drawer_vbox.add_child(time_row)

	wait_hour_btn = Button.new()
	wait_hour_btn.text = "+1 Hour"
	wait_hour_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wait_hour_btn.custom_minimum_size = Vector2(0, 32)
	wait_hour_btn.add_theme_font_size_override("font_size", 12)
	UITheme.style_button(wait_hour_btn, "ghost", 7, 6, 5)
	wait_hour_btn.pressed.connect(_on_wait_hour_pressed)
	time_row.add_child(wait_hour_btn)

	coffee_btn.reparent(time_row)
	coffee_btn.text = "Coffee £5"
	coffee_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coffee_btn.custom_minimum_size = Vector2(0, 32)
	coffee_btn.add_theme_font_size_override("font_size", 12)
	UITheme.style_button(coffee_btn, "ghost", 7, 6, 5)
	coffee_btn.pressed.connect(_on_buy_coffee)

	end_day_btn.reparent(time_row)
	end_day_btn.text = "End Day"
	end_day_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end_day_btn.custom_minimum_size = Vector2(0, 32)
	end_day_btn.add_theme_font_size_override("font_size", 12)
	UITheme.style_button(end_day_btn, "warning", 7, 6, 5)
	end_day_btn.pressed.connect(_on_end_day)

	sell_btn.reparent(drawer_vbox)
	sell_btn.custom_minimum_size = Vector2(0, 42)
	sell_btn.add_theme_font_size_override("font_size", 14)

	var nav_row := HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 6)
	drawer_vbox.add_child(nav_row)

	menu_btn.reparent(nav_row)
	menu_btn.text = "Back to Garage"
	menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_btn.custom_minimum_size = Vector2(0, 34)
	menu_btn.add_theme_font_size_override("font_size", 12)
	UITheme.style_button(menu_btn, "secondary", 8, 10, 6)

	if Global.debug_mode:
		var dbg_btn := Button.new()
		dbg_btn.text = "Debug"
		dbg_btn.custom_minimum_size = Vector2(78, 34)
		dbg_btn.add_theme_font_size_override("font_size", 12)
		UITheme.style_button(dbg_btn, "warning", 8, 10, 6)
		dbg_btn.pressed.connect(func(): get_tree().change_scene_to_file(ScenePaths.DEBUG_MODE))
		nav_row.add_child(dbg_btn)

func _make_tab_scroll(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	_drawer_tab_pages.append(scroll)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	scroll.add_child(v)
	return v

func _build_tab_repairs(parent: Control) -> void:
	var v := _make_tab_scroll(parent)

	v.add_child(UITheme.make_section_title("Diagnostics", 11))
	var diag_card := UITheme.make_card(UITheme.CARD_BG, UITheme.BORDER, 10, 10, 10)
	var diag_v := VBoxContainer.new()
	diag_v.add_theme_constant_override("separation", 6)
	diag_card.add_child(diag_v)

	scan_btn.reparent(diag_v)
	scan_btn.custom_minimum_size = Vector2(0, 36)
	scan_btn.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(scan_btn, "primary", 8, 12, 6)

	multi_btn.reparent(diag_v)
	multi_btn.custom_minimum_size = Vector2(0, 36)
	multi_btn.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(multi_btn, "accent", 8, 12, 6)

	_diag_done_badge = UITheme.make_badge("ALL DIAGNOSTICS COMPLETE", UITheme.SUCCESS, 11)
	_diag_done_badge.visible = false
	diag_v.add_child(_diag_done_badge)
	v.add_child(diag_card)

	v.add_child(UITheme.make_section_title("Testing", 11))
	ignition_btn = Button.new()
	ignition_btn.text = "Ignition & Dyno"
	ignition_btn.custom_minimum_size = Vector2(0, 38)
	ignition_btn.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(ignition_btn, "accent", 8, 12, 8)
	ignition_btn.pressed.connect(_on_ignition_pressed)
	v.add_child(ignition_btn)

	v.add_child(UITheme.make_section_title("Identified Issues", 11))
	_drawer_parts_vbox = VBoxContainer.new()
	_drawer_parts_vbox.add_theme_constant_override("separation", 6)
	v.add_child(_drawer_parts_vbox)

	part_buttons.clear()
	part_cards.clear()
	part_status_badges.clear()
	var parts: Dictionary = Global.current_car.get("parts", {})
	for p_name in parts.keys():
		var display_name := str(p_name).replace("_", " ").capitalize()
		var zone := Workshop3DScript.get_part_zone(p_name)

		var card := UITheme.make_card(UITheme.CARD_BG, UITheme.BORDER, 9, 10, 8)
		card.visible = false
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 3)
		var name_lbl := Label.new()
		name_lbl.text = display_name
		name_lbl.add_theme_font_size_override("font_size", 13)
		name_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		info_v.add_child(name_lbl)

		var meta_row := HBoxContainer.new()
		meta_row.add_theme_constant_override("separation", 5)
		var zone_badge := UITheme.make_badge("HOOD" if zone == "engine_bay" else "LIFT", UITheme.TEXT_MUTED, 9)
		meta_row.add_child(zone_badge)
		var st_badge := UITheme.make_badge("FAULT", UITheme.DANGER, 9)
		meta_row.add_child(st_badge)
		info_v.add_child(meta_row)
		row.add_child(info_v)

		var btn := Button.new()
		btn.text = "Order"
		btn.custom_minimum_size = Vector2(74, 32)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.add_theme_font_size_override("font_size", 12)
		btn.pressed.connect(repair_part.bind(p_name))
		row.add_child(btn)

		_drawer_parts_vbox.add_child(card)
		part_buttons[p_name] = btn
		part_cards[p_name] = card
		part_status_badges[p_name] = {"panel": st_badge, "label": st_badge.get_child(0)}

func _build_tab_fluids(parent: Control) -> void:
	var v := _make_tab_scroll(parent)
	v.add_child(UITheme.make_section_title("All Vehicle Fluids", 11))

	var hint := Label.new()
	hint.text = "Shaded bar band marks the 80%–110% ideal level."
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	v.add_child(hint)

	_drawer_fluids_vbox = VBoxContainer.new()
	_drawer_fluids_vbox.add_theme_constant_override("separation", 8)
	v.add_child(_drawer_fluids_vbox)

	fluid_panels.clear()
	if Global.current_car.has("fluids"):
		var fluids: Dictionary = Global.current_car["fluids"]
		for f_name in fluids.keys():
			var f_info: Dictionary = Global.FLUID_POOL[f_name]
			var panel = FluidPanelScene.instantiate()
			_drawer_fluids_vbox.add_child(panel)
			panel.setup(f_name, f_info["name"])
			panel.visible = true
			panel.service_requested.connect(_open_fluid_minigame)
			panel.fill_started.connect(func(fn):
				filling_fluid = fn
				if is_instance_valid(workshop_3d):
					workshop_3d.highlight_fluid(fn, "fill")
			)
			panel.fill_stopped.connect(func(fn):
				if filling_fluid == fn:
					filling_fluid = ""
					if is_instance_valid(workshop_3d):
						workshop_3d.highlight_fluid(fn, "")
			)
			panel.drain_started.connect(func(fn):
				draining_fluid = fn
				if is_instance_valid(workshop_3d):
					workshop_3d.highlight_fluid(fn, "drain")
			)
			panel.drain_stopped.connect(func(fn):
				if draining_fluid == fn:
					draining_fluid = ""
					if is_instance_valid(workshop_3d):
						workshop_3d.highlight_fluid(fn, "")
			)
			fluid_panels[f_name] = panel

func _build_tab_detailing(parent: Control) -> void:
	var v := _make_tab_scroll(parent)

	v.add_child(UITheme.make_section_title("Condition", 11))
	var cond_card := UITheme.make_card(UITheme.CARD_BG, UITheme.BORDER, 10, 10, 10)
	var cond_v := VBoxContainer.new()
	cond_v.add_theme_constant_override("separation", 6)
	cond_card.add_child(cond_v)

	dirt_status_label = Label.new()
	dirt_status_label.add_theme_font_size_override("font_size", 12)
	cond_v.add_child(dirt_status_label)
	_dirt_bar = ProgressBar.new()
	_dirt_bar.custom_minimum_size = Vector2(0, 8)
	_dirt_bar.min_value = 0.0
	_dirt_bar.max_value = 100.0
	_dirt_bar.show_percentage = false
	UITheme.style_progress_bar(_dirt_bar, UITheme.WARNING, 4)
	cond_v.add_child(_dirt_bar)

	polish_status_label = Label.new()
	polish_status_label.add_theme_font_size_override("font_size", 12)
	cond_v.add_child(polish_status_label)
	_polish_bar = ProgressBar.new()
	_polish_bar.custom_minimum_size = Vector2(0, 8)
	_polish_bar.min_value = 0.0
	_polish_bar.max_value = 100.0
	_polish_bar.show_percentage = false
	UITheme.style_progress_bar(_polish_bar, UITheme.ACCENT, 4)
	cond_v.add_child(_polish_bar)
	v.add_child(cond_card)

	v.add_child(UITheme.make_section_title("Cleaning & Polishing Tools", 11))
	var tool_row := HBoxContainer.new()
	tool_row.add_theme_constant_override("separation", 6)
	v.add_child(tool_row)

	sponge_btn.reparent(tool_row)
	sponge_btn.text = "Wash Sponge"
	sponge_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sponge_btn.custom_minimum_size = Vector2(0, 38)
	sponge_btn.add_theme_font_size_override("font_size", 12)
	sponge_btn.pressed.connect(_on_grab_sponge)

	polisher_btn = Button.new()
	polisher_btn.text = "Paint Buffer"
	polisher_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	polisher_btn.custom_minimum_size = Vector2(0, 38)
	polisher_btn.add_theme_font_size_override("font_size", 12)
	polisher_btn.pressed.connect(_on_grab_polisher)
	tool_row.add_child(polisher_btn)

	var sup_row := HBoxContainer.new()
	sup_row.add_theme_constant_override("separation", 8)
	v.add_child(sup_row)

	supplies_label.reparent(sup_row)
	supplies_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	supplies_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	supplies_label.add_theme_font_size_override("font_size", 12)

	shop_supplies_btn.reparent(sup_row)
	shop_supplies_btn.text = "Buy 10 Uses (£20)"
	shop_supplies_btn.custom_minimum_size = Vector2(138, 30)
	shop_supplies_btn.add_theme_font_size_override("font_size", 11)
	UITheme.style_button(shop_supplies_btn, "ghost", 7, 8, 4)
	shop_supplies_btn.pressed.connect(_on_buy_supplies)

	# Respray color swatches card
	v.add_child(UITheme.make_section_title("Paint Respray", 11))
	var paint_card := UITheme.make_card(UITheme.CARD_BG, UITheme.BORDER, 10, 10, 10)
	var paint_v := VBoxContainer.new()
	paint_v.add_theme_constant_override("separation", 8)
	paint_card.add_child(paint_v)

	# Keep respray_dropdown synced invisibly for _on_respray_pressed()
	respray_dropdown = OptionButton.new()
	respray_dropdown.visible = false
	for paint_name in Workshop3DScript.PAINT_NAMES:
		respray_dropdown.add_item(paint_name)
	respray_dropdown.select(clampi(int(Global.current_car["paint_color_idx"]), 0, Workshop3DScript.PAINT_NAMES.size() - 1))
	paint_v.add_child(respray_dropdown)

	var swatch_grid := GridContainer.new()
	swatch_grid.columns = 4
	swatch_grid.add_theme_constant_override("h_separation", 8)
	swatch_grid.add_theme_constant_override("v_separation", 8)
	paint_v.add_child(swatch_grid)

	_paint_swatches.clear()
	for i in range(Workshop3DScript.PAINT_PALETTE.size()):
		var sw := Button.new()
		sw.custom_minimum_size = Vector2(0, 30)
		sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sw.tooltip_text = Workshop3DScript.PAINT_NAMES[i]
		sw.pressed.connect(_select_paint_swatch.bind(i))
		swatch_grid.add_child(sw)
		_paint_swatches.append(sw)

	var p_act := HBoxContainer.new()
	p_act.add_theme_constant_override("separation", 8)
	paint_v.add_child(p_act)

	_paint_name_lbl = Label.new()
	_paint_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paint_name_lbl.add_theme_font_size_override("font_size", 12)
	_paint_name_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	p_act.add_child(_paint_name_lbl)

	respray_btn = Button.new()
	respray_btn.text = "Respray (£%d)" % int(RESPRAY_COST)
	respray_btn.custom_minimum_size = Vector2(120, 32)
	respray_btn.add_theme_font_size_override("font_size", 12)
	UITheme.style_button(respray_btn, "primary", 7, 10, 5)
	respray_btn.pressed.connect(_on_respray_pressed)
	p_act.add_child(respray_btn)
	v.add_child(paint_card)

	# Wheel upgrade card
	v.add_child(UITheme.make_section_title("Alloy Wheels", 11))
	var wheel_card := UITheme.make_card(UITheme.CARD_BG, UITheme.BORDER, 10, 10, 10)
	var wheel_v := VBoxContainer.new()
	wheel_v.add_theme_constant_override("separation", 6)
	wheel_card.add_child(wheel_v)

	wheel_dropdown = OptionButton.new()
	wheel_dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cur_wheel := str(Global.current_car.get("wheel_style", "stock"))
	var selected_w_idx := 0
	for i in range(WHEEL_STYLE_ORDER.size()):
		var style_id: String = WHEEL_STYLE_ORDER[i]
		wheel_dropdown.add_item(str(Workshop3DScript.WHEEL_STYLES[style_id]["name"]))
		wheel_dropdown.set_item_metadata(i, style_id)
		if style_id == cur_wheel:
			selected_w_idx = i
	wheel_dropdown.select(selected_w_idx)
	wheel_v.add_child(wheel_dropdown)

	wheel_btn = Button.new()
	wheel_btn.text = "Fit Wheels (£%d)" % int(WHEEL_UPGRADE_COST)
	wheel_btn.custom_minimum_size = Vector2(0, 34)
	wheel_btn.add_theme_font_size_override("font_size", 12)
	UITheme.style_button(wheel_btn, "accent", 7, 10, 5)
	wheel_btn.pressed.connect(_on_fit_wheels_pressed)
	wheel_v.add_child(wheel_btn)
	v.add_child(wheel_card)

func _select_paint_swatch(idx: int) -> void:
	if is_instance_valid(respray_dropdown):
		respray_dropdown.select(idx)
	_refresh_paint_swatch_selection()

func _refresh_paint_swatch_selection() -> void:
	if not is_instance_valid(respray_dropdown):
		return
	var sel := respray_dropdown.selected
	for i in range(_paint_swatches.size()):
		var sw := _paint_swatches[i]
		var col: Color = Workshop3DScript.PAINT_PALETTE[i]
		var is_sel := (i == sel)
		var bd := Color.WHITE if is_sel else Color(0.0, 0.0, 0.0, 0.45)
		var bw := 2 if is_sel else 1
		sw.add_theme_stylebox_override("normal", UITheme.box(col, bd, 6, bw, 0, 0))
		sw.add_theme_stylebox_override("hover", UITheme.box(col.lightened(0.14), Color.WHITE, 6, 2, 0, 0))
		sw.add_theme_stylebox_override("pressed", UITheme.box(col.darkened(0.08), UITheme.ACCENT, 6, 2, 0, 0))
		sw.add_theme_stylebox_override("focus", UITheme.box(col, UITheme.ACCENT, 6, 2, 0, 0))
	if is_instance_valid(_paint_name_lbl) and sel >= 0 and sel < Workshop3DScript.PAINT_NAMES.size():
		_paint_name_lbl.text = Workshop3DScript.PAINT_NAMES[sel]

func _build_tab_mot(parent: Control) -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	_drawer_tab_pages.append(scroll)

	_drawer_mot_vbox = VBoxContainer.new()
	_drawer_mot_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drawer_mot_vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(_drawer_mot_vbox)
	_refresh_mot_tab()
	if is_instance_valid(workshop_3d) and workshop_3d.has_method("apply_mot_defect_visuals"):
		workshop_3d.apply_mot_defect_visuals(Global.current_car)

func _refresh_mot_tab() -> void:
	if not is_instance_valid(_drawer_mot_vbox) or Global.current_car.is_empty():
		return
	for c in _drawer_mot_vbox.get_children():
		c.queue_free()

	Global.sync_mot_part_failures(Global.current_car)
	var mot := Global.get_car_mot(Global.current_car)
	var status := str(mot.get("status", "none"))
	var failures: Array = mot.get("failures", [])
	var fee := Global.get_mot_fee(Global.current_car)

	# Status Banner Card
	var banner_col := UITheme.CARD_BG
	var banner_bd := UITheme.BORDER
	var title_txt := "MOT Certificate"
	var desc_txt := "Send this vehicle to a local DVSA test centre (~2 hours). A pass adds +8% resale value."
	if status == "pending":
		banner_col = Color(0.14, 0.16, 0.24, 0.90)
		banner_bd = UITheme.ACCENT
		title_txt = "MOT Test In Progress"
		desc_txt = "Vehicle is at the test centre. Returns Day %d at %s." % [
			int(mot.get("due_day", Global.current_day)),
			Global.format_time(int(mot.get("due_time_mins", Global.current_time_mins))),
		]
	elif status == "pass":
		banner_col = Color(0.08, 0.20, 0.12, 0.90)
		banner_bd = UITheme.SUCCESS
		title_txt = "MOT PASS — Valid 12 Months"
		desc_txt = "Passed on Day %d. Buyers get extra peace of mind (+8%% resale bonus applied)." % int(mot.get("passed_day", Global.current_day))
	elif status == "fail":
		banner_col = Color(0.24, 0.09, 0.09, 0.90)
		banner_bd = UITheme.DANGER
		title_txt = "MOT FAIL — Action Required"
		desc_txt = "Fix every defect below, then send back for a discounted £%d retest." % int(GameCatalogs.MOT_RETEST_FEE)

	var status_card := UITheme.make_card(banner_col, banner_bd, 10, 12, 10)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	status_card.add_child(sv)

	var st_lbl := Label.new()
	st_lbl.text = title_txt
	st_lbl.add_theme_font_size_override("font_size", 15)
	st_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	sv.add_child(st_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = desc_txt
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	desc_lbl.add_theme_font_size_override("font_size", 12)
	desc_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	sv.add_child(desc_lbl)

	if status == "none" or status == "fail":
		var all_fixed := Global.are_all_mot_failures_fixed(Global.current_car)
		var send_btn := Button.new()
		send_btn.custom_minimum_size = Vector2(0, 36)
		send_btn.add_theme_font_size_override("font_size", 12)
		if status == "fail":
			send_btn.text = "Send for Retest (£%d)" % int(fee) if all_fixed else "Fix Defects to Retest (£%d)" % int(fee)
			send_btn.disabled = (not all_fixed) or Global.player_money < fee
		else:
			send_btn.text = "Send for Offsite MOT (£%d)" % int(fee)
			send_btn.disabled = Global.player_money < fee
		UITheme.style_button(send_btn, "primary" if not send_btn.disabled else "ghost", 8, 10, 6)
		send_btn.pressed.connect(func():
			var res := Global.send_car_for_mot(Global.current_car)
			if bool(res.get("ok", false)):
				Global.show_save_popup("Sent for MOT! Back %s" % Global.format_time(int(res.get("due_time_mins", 0))))
			else:
				Global.show_save_popup(str(res.get("reason", "Could not send for MOT")))
			update_ui()
		)
		sv.add_child(send_btn)
	elif status == "pending":
		var wait_mot_btn := Button.new()
		wait_mot_btn.text = "Wait 2 Hours for Result"
		wait_mot_btn.custom_minimum_size = Vector2(0, 34)
		wait_mot_btn.add_theme_font_size_override("font_size", 12)
		UITheme.style_button(wait_mot_btn, "accent", 8, 10, 6)
		wait_mot_btn.pressed.connect(func():
			Global.advance_time(GameCatalogs.MOT_DURATION_MINS)
			Global.save_game()
			var updated_st := str(Global.get_car_mot(Global.current_car).get("status", "none"))
			if updated_st == "pass":
				Global.show_save_popup("MOT PASSED! +8% resale value!")
			elif updated_st == "fail":
				Global.show_save_popup("MOT FAILED — check defects list.")
			update_ui()
		)
		sv.add_child(wait_mot_btn)

	_drawer_mot_vbox.add_child(status_card)

	# Failure items checklist
	if status == "fail" and not failures.is_empty():
		var hdr := UITheme.make_section_title("MOT Failure Items", 11)
		_drawer_mot_vbox.add_child(hdr)

		for f in failures:
			if not (f is Dictionary):
				continue
			var fid := str(f.get("id", ""))
			var fname := str(f.get("name", fid))
			var fcat := str(f.get("category", "General"))
			var fcost := float(f.get("cost", 0.0))
			var fenergy := int(f.get("energy", 0))
			var fmins := int(f.get("mins", 0))
			var is_fixed := bool(f.get("fixed", false))
			var fsrc := str(f.get("source", "mot_item"))

			var fcard := UITheme.make_card(UITheme.CARD_BG, UITheme.SUCCESS if is_fixed else UITheme.DANGER, 9, 10, 8)
			var frow := HBoxContainer.new()
			frow.add_theme_constant_override("separation", 8)
			fcard.add_child(frow)

			var fv := VBoxContainer.new()
			fv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			fv.add_theme_constant_override("separation", 2)
			frow.add_child(fv)

			var fn_lbl := Label.new()
			fn_lbl.text = fname
			fn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
			fn_lbl.add_theme_font_size_override("font_size", 12)
			fn_lbl.add_theme_color_override("font_color", UITheme.SUCCESS if is_fixed else UITheme.TEXT_PRIMARY)
			fv.add_child(fn_lbl)

			var fmeta := Label.new()
			if fsrc == "part":
				fmeta.text = "%s · Repair in Repairs tab" % fcat
			else:
				fmeta.text = "%s · £%d · %dE · %dm" % [fcat, int(fcost), fenergy, fmins]
			fmeta.add_theme_font_size_override("font_size", 11)
			fmeta.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
			fv.add_child(fmeta)

			if is_fixed:
				frow.add_child(UITheme.make_badge("FIXED", UITheme.SUCCESS, 10))
			elif fsrc == "part":
				var go_btn := Button.new()
				go_btn.text = "Repairs →"
				go_btn.custom_minimum_size = Vector2(78, 30)
				go_btn.add_theme_font_size_override("font_size", 11)
				UITheme.style_button(go_btn, "ghost", 6, 8, 4)
				go_btn.pressed.connect(func(): _switch_drawer_tab(0))
				frow.add_child(go_btn)
			else:
				var fix_btn := Button.new()
				fix_btn.text = "Fix" if fcost <= 0.0 else "Fix £%d" % int(fcost)
				fix_btn.custom_minimum_size = Vector2(74, 30)
				fix_btn.add_theme_font_size_override("font_size", 11)
				fix_btn.disabled = Global.player_money < fcost or Global.player_energy < fenergy
				UITheme.style_button(fix_btn, "primary" if not fix_btn.disabled else "ghost", 6, 8, 4)
				fix_btn.pressed.connect(func():
					var r := Global.fix_mot_failure(Global.current_car, fid)
					if bool(r.get("ok", false)):
						Global.show_save_popup("Fixed %s!" % str(r.get("name", fname)))
					else:
						Global.show_save_popup(str(r.get("reason", "Cannot fix item")))
					update_ui()
				)
				frow.add_child(fix_btn)

			_drawer_mot_vbox.add_child(fcard)

	# Future Qualifications Card
	var q_info: Dictionary = Global.QUALIFICATION_CATALOG.get("mot_tester", {})
	if not q_info.is_empty():
		var q_card := UITheme.make_card(Color(0.06, 0.08, 0.12, 0.72), UITheme.BORDER, 9, 10, 9)
		var qv := VBoxContainer.new()
		qv.add_theme_constant_override("separation", 3)
		q_card.add_child(qv)
		var q_hdr := UITheme.make_section_title("QUALIFICATIONS (COMING SOON)", 10)
		qv.add_child(q_hdr)
		var q_name := Label.new()
		q_name.text = "🔒 %s" % str(q_info.get("name", "MOT Tester"))
		q_name.add_theme_font_size_override("font_size", 12)
		q_name.add_theme_color_override("font_color", UITheme.GOLD)
		qv.add_child(q_name)
		var q_desc := Label.new()
		q_desc.text = str(q_info.get("desc", ""))
		q_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		q_desc.add_theme_font_size_override("font_size", 11)
		q_desc.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		qv.add_child(q_desc)
		_drawer_mot_vbox.add_child(q_card)

func _switch_drawer_tab(idx: int) -> void:
	_current_tab_idx = idx
	for i in range(_drawer_tab_pages.size()):
		_drawer_tab_pages[i].visible = (i == idx)
	for i in range(_drawer_tab_btns.size()):
		if i == idx:
			UITheme.style_button(_drawer_tab_btns[i], "pill_active", 7, 6, 5)
		else:
			UITheme.style_button(_drawer_tab_btns[i], "ghost", 7, 6, 5)

func _toggle_drawer() -> void:
	_drawer_collapsed = not _drawer_collapsed
	if is_instance_valid(_drawer_panel):
		_drawer_panel.visible = not _drawer_collapsed
	if is_instance_valid(_drawer_expand_btn):
		_drawer_expand_btn.visible = _drawer_collapsed
	if is_instance_valid(workshop_3d):
		workshop_3d.set_hud_insets(76.0, 16.0 if _drawer_collapsed else 392.0, 14.0)
