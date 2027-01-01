extends Control

@onready var info_label: Label = $VBoxContainer/TopNav/Margin/HBox/InfoLabel
@onready var menu_button: Button = $VBoxContainer/TopNav/Margin/HBox/MenuButton
@onready var computer_button: Button = $VBoxContainer/CenterArea/HBox/Margin1/ComputerButton
@onready var bays_header_label: Label = $VBoxContainer/CenterArea/HBox/Margin2/BaysPanelVBox/BaysHeaderLabel
@onready var bays_vbox: VBoxContainer = $VBoxContainer/CenterArea/HBox/Margin2/BaysPanelVBox/BaysScroll/BaysVBox
@onready var upgrade_garage_button: Button = $VBoxContainer/CenterArea/HBox/Margin2/BaysPanelVBox/UpgradeGarageButton
@onready var inventory_button: Button = $VBoxContainer/BottomNav/Margin/HBox/InventoryButton
@onready var end_day_button: Button = $VBoxContainer/BottomNav/Margin/HBox/EndDayButton
@onready var past_projects_button: Button = $VBoxContainer/BottomNav/Margin/HBox/PastProjectsButton

var trend_banner_label: Label = null
var kpi_strip: HBoxContainer = null
var sfx_toggle_btn: Button = null
var wait_hour_btn: Button = null
var upgrades_button: Button = null
var upgrades_modal: PanelContainer = null
var upgrades_backdrop: ColorRect = null
var upgrades_list_vbox: VBoxContainer = null

func _ready() -> void:
	# Apply shared dark automotive theme (leaves Main Menu untouched)
	theme = UITheme.build_theme()
	var bg := get_node_or_null("Background") as ColorRect
	if bg:
		bg.color = UITheme.BG_DEEP

	menu_button.pressed.connect(_on_menu_pressed)
	computer_button.pressed.connect(_on_computer_pressed)
	upgrade_garage_button.pressed.connect(_on_upgrade_garage_pressed)
	end_day_button.pressed.connect(_on_end_day_pressed)
	inventory_button.pressed.connect(func(): get_tree().change_scene_to_file(ScenePaths.INVENTORY))
	past_projects_button.pressed.connect(func(): get_tree().change_scene_to_file(ScenePaths.PAST_PROJECTS))
	_build_phase3_hub_ui()
	update_ui()

func _build_phase3_hub_ui() -> void:
	var main_vbox := $VBoxContainer as VBoxContainer
	main_vbox.add_theme_constant_override("separation", 10)

	# Style TopNav bar
	var top_nav := $VBoxContainer/TopNav as PanelContainer
	top_nav.add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL_GLASS, UITheme.BORDER, 0, 1, 8, 6))
	info_label.add_theme_font_size_override("font_size", 18)
	info_label.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)

	# Trend banner pill
	var trend_wrap := MarginContainer.new()
	trend_wrap.add_theme_constant_override("margin_left", 24)
	trend_wrap.add_theme_constant_override("margin_right", 24)
	var trend_card := UITheme.make_card(Color(0.24, 0.18, 0.06, 0.65), Color(0.96, 0.66, 0.14, 0.48), 9, 16, 7)
	trend_banner_label = Label.new()
	trend_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trend_banner_label.add_theme_font_size_override("font_size", 14)
	trend_banner_label.add_theme_color_override("font_color", UITheme.GOLD.lerp(Color.WHITE, 0.18))
	trend_card.add_child(trend_banner_label)
	trend_wrap.add_child(trend_card)
	main_vbox.add_child(trend_wrap)
	main_vbox.move_child(trend_wrap, 1)

	kpi_strip = HBoxContainer.new()
	kpi_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	kpi_strip.add_theme_constant_override("separation", 12)
	main_vbox.add_child(kpi_strip)
	main_vbox.move_child(kpi_strip, 2)

	var top_hbox := $VBoxContainer/TopNav/Margin/HBox as HBoxContainer
	top_hbox.add_theme_constant_override("separation", 8)
	if Global.debug_mode:
		var dbg_btn := Button.new()
		dbg_btn.text = "Debug Menu"
		dbg_btn.add_theme_font_size_override("font_size", 13)
		UITheme.style_button(dbg_btn, "warning", 8, 12, 6)
		dbg_btn.pressed.connect(func(): get_tree().change_scene_to_file(ScenePaths.DEBUG_MODE))
		top_hbox.add_child(dbg_btn)
		top_hbox.move_child(dbg_btn, menu_button.get_index())
	sfx_toggle_btn = Button.new()
	sfx_toggle_btn.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(sfx_toggle_btn, "ghost", 8, 12, 6)
	sfx_toggle_btn.pressed.connect(_on_toggle_sfx)
	top_hbox.add_child(sfx_toggle_btn)
	top_hbox.move_child(sfx_toggle_btn, menu_button.get_index())

	menu_button.text = "Main Menu"
	menu_button.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(menu_button, "secondary", 8, 14, 6)

	# Feature Marketplace Computer button
	computer_button.text = "COMPUTER\nMarketplace & Offers"
	computer_button.add_theme_font_size_override("font_size", 26)
	UITheme.style_button(computer_button, "accent", 14, 24, 20)

	bays_header_label.add_theme_font_size_override("font_size", 20)
	bays_header_label.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)

	upgrade_garage_button.add_theme_font_size_override("font_size", 16)
	UITheme.style_button(upgrade_garage_button, "primary", 10, 16, 12)

	# Style BottomNav bar
	var bottom_nav := $VBoxContainer/BottomNav as PanelContainer
	bottom_nav.add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL_GLASS, UITheme.BORDER, 0, 1, 8, 6))
	var bottom_hbox := $VBoxContainer/BottomNav/Margin/HBox as HBoxContainer
	bottom_hbox.add_theme_constant_override("separation", 10)

	inventory_button.text = "Inventory & Sales"
	inventory_button.add_theme_font_size_override("font_size", 15)
	UITheme.style_button(inventory_button, "secondary", 9, 18, 10)

	past_projects_button.text = "Past Projects"
	past_projects_button.add_theme_font_size_override("font_size", 15)
	UITheme.style_button(past_projects_button, "secondary", 9, 18, 10)

	end_day_button.text = "End Day"
	end_day_button.add_theme_font_size_override("font_size", 15)
	UITheme.style_button(end_day_button, "warning", 9, 18, 10)

	wait_hour_btn = Button.new()
	wait_hour_btn.text = "Wait 1 Hour"
	wait_hour_btn.add_theme_font_size_override("font_size", 15)
	UITheme.style_button(wait_hour_btn, "ghost", 9, 18, 10)
	wait_hour_btn.pressed.connect(_on_wait_hour_pressed)
	bottom_hbox.add_child(wait_hour_btn)
	bottom_hbox.move_child(wait_hour_btn, end_day_button.get_index())

	upgrades_button = Button.new()
	upgrades_button.text = "Workshop Upgrades"
	upgrades_button.add_theme_font_size_override("font_size", 15)
	UITheme.style_button(upgrades_button, "accent", 9, 18, 10)
	upgrades_button.pressed.connect(_open_upgrades_modal)
	bottom_hbox.add_child(upgrades_button)
	bottom_hbox.move_child(upgrades_button, 1)

	# Dimmed backdrop for Upgrades modal
	upgrades_backdrop = ColorRect.new()
	upgrades_backdrop.visible = false
	upgrades_backdrop.color = Color(0.02, 0.03, 0.05, 0.68)
	upgrades_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	upgrades_backdrop.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			upgrades_backdrop.visible = false
			upgrades_modal.visible = false
	)
	add_child(upgrades_backdrop)

	upgrades_modal = UITheme.make_card(UITheme.PANEL_SOLID, UITheme.BORDER_LIGHT, 14, 0, 0)
	upgrades_modal.visible = false
	upgrades_modal.custom_minimum_size = Vector2(680, 480)
	upgrades_modal.set_anchors_preset(Control.PRESET_CENTER)
	upgrades_modal.offset_left = -340
	upgrades_modal.offset_top = -240
	upgrades_modal.offset_right = 340
	upgrades_modal.offset_bottom = 240
	add_child(upgrades_modal)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	upgrades_modal.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	margin.add_child(v)

	var hdr := Label.new()
	hdr.text = "Workshop & Tool Upgrades"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", UITheme.GOLD)
	v.add_child(hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)

	upgrades_list_vbox = VBoxContainer.new()
	upgrades_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upgrades_list_vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(upgrades_list_vbox)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_button(close_btn, "ghost", 8, 16, 8)
	close_btn.pressed.connect(func():
		upgrades_backdrop.visible = false
		upgrades_modal.visible = false
	)
	v.add_child(close_btn)

func _open_upgrades_modal() -> void:
	_populate_upgrades_modal()
	if is_instance_valid(upgrades_backdrop):
		upgrades_backdrop.visible = true
	upgrades_modal.visible = true

func _populate_upgrades_modal() -> void:
	if not is_instance_valid(upgrades_list_vbox):
		return
	for child in upgrades_list_vbox.get_children():
		child.queue_free()
	for up_id in Global.UPGRADE_CATALOG.keys():
		var info: Dictionary = Global.UPGRADE_CATALOG[up_id]
		var card := UITheme.make_card(UITheme.CARD_BG, UITheme.BORDER, 10, 14, 12)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		card.add_child(row)

		var text_box := VBoxContainer.new()
		text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_box.add_theme_constant_override("separation", 3)
		var name_lbl := Label.new()
		name_lbl.text = str(info["name"])
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		text_box.add_child(name_lbl)
		var desc_lbl := Label.new()
		desc_lbl.text = str(info["desc"])
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		desc_lbl.add_theme_font_size_override("font_size", 13)
		desc_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		text_box.add_child(desc_lbl)
		row.add_child(text_box)

		var buy_btn := Button.new()
		buy_btn.custom_minimum_size = Vector2(138, 40)
		buy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy_btn.add_theme_font_size_override("font_size", 13)
		if Global.has_upgrade(up_id):
			buy_btn.text = "Owned"
			buy_btn.disabled = true
			UITheme.style_button(buy_btn, "pill_success", 8, 12, 8)
		else:
			buy_btn.text = "Buy (£%d)" % int(info["cost"])
			buy_btn.disabled = not Global.can_buy_upgrade(up_id)
			UITheme.style_button(buy_btn, "primary" if not buy_btn.disabled else "ghost", 8, 12, 8)
			buy_btn.pressed.connect(func():
				if Global.buy_upgrade(up_id):
					Global.show_save_popup("Purchased %s!" % str(info["name"]))
					_populate_upgrades_modal()
					update_ui()
			)
		row.add_child(buy_btn)
		upgrades_list_vbox.add_child(card)

func format_time(mins: int) -> String:
	var h = (mins / 60) % 24
	var m = mins % 60
	return "%02d:%02d" % [h, m]

func update_ui() -> void:
	var unread_msgs = 0
	for m in Global.messages:
		if not m.get("read", true):
			unread_msgs += 1
			
	var notification_str = ""
	if unread_msgs > 0:
		notification_str += " | ✉️ " + str(unread_msgs)
	if Global.unread_deliveries > 0:
		notification_str += " | 📦 " + str(Global.unread_deliveries)

	info_label.text = "Day %d | %s | Bank: £%d | Energy: %d/%d | ⭐ %.1f/5.0%s" % [
		Global.current_day, format_time(Global.current_time_mins),
		int(Global.player_money), int(Global.player_energy), int(Global.max_energy),
		Global.trader_reputation,
		notification_str
	]
	if is_instance_valid(trend_banner_label):
		var trend := Global.get_active_trend()
		var lux_txt := "Luxury tier unlocked!" if Global.trader_reputation >= 3.5 else "Reach ⭐ 3.5 for luxury listings"
		trend_banner_label.text = "Weekly Trend: %s (%s)  •  %s" % [trend.get("name", ""), trend.get("desc", ""), lux_txt]
	if is_instance_valid(sfx_toggle_btn):
		sfx_toggle_btn.text = "SFX: Off" if Global.mute_sfx else "SFX: On"
	_update_kpi_strip()
	
	bays_header_label.text = "Garage Bays (%d/%d)" % [Global.get_occupied_bay_count(), Global.garage_capacity]
	_populate_bay_buttons()
	
	var next_cost = Global.get_next_upgrade_cost()
	if next_cost > 0.0:
		upgrade_garage_button.visible = true
		upgrade_garage_button.text = "Expand Garage  ·  Unlock Bay %d (£%d)" % [Global.garage_capacity + 1, int(next_cost)]
		upgrade_garage_button.disabled = not Global.can_upgrade_garage()
	else:
		upgrade_garage_button.visible = false

func _update_kpi_strip() -> void:
	if not is_instance_valid(kpi_strip):
		return
	for c in kpi_strip.get_children():
		c.queue_free()
	var unread_msgs := 0
	for m in Global.messages:
		if not m.get("read", true):
			unread_msgs += 1
	var owned_up := 0
	for k in Global.upgrades.keys():
		if bool(Global.upgrades[k]):
			owned_up += 1
	var items := [
		["Bays", "%d/%d" % [Global.get_occupied_bay_count(), Global.garage_capacity]],
		["For Sale", "%d" % Global.listed_cars.size()],
		["Offers", "%d (%d new)" % [Global.messages.size(), unread_msgs]],
		["In Transit", "%d" % Global.pending_orders.size()],
		["Upgrades", "%d/%d" % [owned_up, Global.UPGRADE_CATALOG.size()]],
	]
	for item in items:
		var p := UITheme.make_card(UITheme.CARD_BG, UITheme.BORDER, 9, 14, 7)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		var cap := UITheme.make_section_title(str(item[0]), 11)
		cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hb.add_child(cap)
		var val := Label.new()
		val.text = str(item[1])
		val.add_theme_font_size_override("font_size", 14)
		val.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		hb.add_child(val)
		p.add_child(hb)
		kpi_strip.add_child(p)

func _car_restoration_pct(car: Dictionary) -> int:
	var total := 0.0
	var done := 0.0
	for p_name in car.get("parts", {}).keys():
		total += 1.0
		if float(car["parts"][p_name].get("health", 0.0)) >= 100.0:
			done += 1.0
	for f_name in car.get("fluids", {}).keys():
		var fd: Dictionary = car["fluids"][f_name]
		total += 1.0
		if float(fd.get("cleanliness", 0.0)) >= 0.5 and float(fd.get("level", 0.0)) >= 0.8 and float(fd.get("level", 0.0)) <= 1.1:
			done += 1.0
	for sp in car.get("dirt_spots", []):
		total += 0.5
		if float(sp.get("health", 0.0)) <= 0.0:
			done += 0.5
	return 100 if total <= 0.0 else int(round(clampf((done / total) * 100.0, 0.0, 100.0)))

func _populate_bay_buttons() -> void:
	for child in bays_vbox.get_children():
		child.queue_free()
		
	for i in range(Global.garage_capacity):
		var car: Dictionary = Global.garage_cars[i] if i < Global.garage_cars.size() else {}
		var card := UITheme.make_card(UITheme.CARD_BG if not car.is_empty() else Color(0.075, 0.098, 0.133, 0.55), UITheme.BORDER, 12, 16, 14)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 6)

		if car.is_empty():
			var empty_hdr := Label.new()
			empty_hdr.text = "Bay %d  ·  Empty Slot" % (i + 1)
			empty_hdr.add_theme_font_size_override("font_size", 17)
			empty_hdr.add_theme_color_override("font_color", UITheme.TEXT_DIM)
			info_v.add_child(empty_hdr)
			var empty_sub := Label.new()
			empty_sub.text = "Buy a vehicle from the Marketplace to fill this bay."
			empty_sub.add_theme_font_size_override("font_size", 12)
			empty_sub.add_theme_color_override("font_color", UITheme.TEXT_DIM)
			info_v.add_child(empty_sub)
			row.add_child(info_v)
		else:
			var is_ev := str(car.get("fuel", "ice")) == "ev"
			var ready := bool(car.get("is_fully_repaired", false))
			var pct := _car_restoration_pct(car)

			var badge_row := HBoxContainer.new()
			badge_row.add_theme_constant_override("separation", 6)
			badge_row.add_child(UITheme.make_badge("BAY %d" % (i + 1), UITheme.ACCENT, 10))
			badge_row.add_child(UITheme.make_badge("EV" if is_ev else "ICE", UITheme.ACCENT if is_ev else UITheme.TEXT_MUTED, 10))
			badge_row.add_child(UITheme.make_badge("READY TO SELL" if ready else "%d%% RESTORED" % pct, UITheme.SUCCESS if ready else UITheme.WARNING, 10))
			var mot_d := Global.get_car_mot(car)
			var mot_st := str(mot_d.get("status", "none"))
			if mot_st == "pass":
				badge_row.add_child(UITheme.make_badge("MOT PASS", UITheme.SUCCESS, 10))
			elif mot_st == "pending":
				badge_row.add_child(UITheme.make_badge("MOT TEST...", UITheme.ACCENT, 10))
			elif mot_st == "fail":
				var unfixed_cnt := MOTService.get_unfixed_count(car)
				badge_row.add_child(UITheme.make_badge("MOT FAIL (%d)" % unfixed_cnt if unfixed_cnt > 0 else "MOT RETEST", UITheme.DANGER, 10))
			info_v.add_child(badge_row)

			var name_lbl := Label.new()
			name_lbl.text = str(car.get("name", "Vehicle"))
			name_lbl.add_theme_font_size_override("font_size", 18)
			name_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
			info_v.add_child(name_lbl)

			var bar := ProgressBar.new()
			bar.custom_minimum_size = Vector2(0, 8)
			bar.min_value = 0.0
			bar.max_value = 100.0
			bar.value = 100.0 if ready else float(pct)
			bar.show_percentage = false
			UITheme.style_progress_bar(bar, UITheme.SUCCESS if ready else UITheme.ACCENT, 4)
			info_v.add_child(bar)
			row.add_child(info_v)

			var open_btn := Button.new()
			open_btn.text = "Open Bay"
			open_btn.custom_minimum_size = Vector2(118, 42)
			open_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			open_btn.add_theme_font_size_override("font_size", 14)
			UITheme.style_button(open_btn, "success" if ready else "primary", 9, 14, 8)
			open_btn.pressed.connect(_on_bay_pressed.bind(i))
			row.add_child(open_btn)

		bays_vbox.add_child(card)

func _on_toggle_sfx() -> void:
	Global.mute_sfx = not Global.mute_sfx
	Global.save_game()
	update_ui()

func _on_wait_hour_pressed() -> void:
	var arrived := Global.advance_time(60)
	Global.save_game()
	if not arrived.is_empty():
		Global.play_sound("chime", 0.04)
		Global.show_save_popup("%d part(s) delivered!" % arrived.size())
	else:
		Global.show_save_popup("1 hour passed (%s)" % Global.format_time(Global.current_time_mins))
	update_ui()

func _on_bay_pressed(bay_index: int) -> void:
	Global.select_bay(bay_index)
	if not Global.current_car.is_empty():
		get_tree().change_scene_to_file(ScenePaths.WORKSHOP)

func _on_upgrade_garage_pressed() -> void:
	if Global.upgrade_garage():
		update_ui()

func _on_menu_pressed() -> void:
	if Global.debug_mode:
		Global.exit_debug_mode()
		return
	if Global.save_game():
		Global.show_save_popup()
	get_tree().change_scene_to_file(ScenePaths.MAIN_MENU)

func _on_computer_pressed() -> void:
	Global.return_to_workshop_from_market = false
	get_tree().change_scene_to_file(ScenePaths.MARKETPLACE)

func _on_end_day_pressed() -> void:
	var summary := Global.end_day()
	Global.show_day_summary_modal(summary)
	update_ui()
