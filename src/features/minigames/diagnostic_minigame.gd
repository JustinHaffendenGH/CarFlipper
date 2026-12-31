extends Control

signal completed(mode: String)
signal cancelled()

const DTC_CODES := {
	"water_pump": "P0115",
	"ignition_coils": "P0300",
	"timing_chain": "P0016",
	"haldex_pump": "C0267",
	"brake_lines": "C1095",
	"exhaust_backbox": "P0420",
	"clutch_assembly": "P0730",
	"map_sensor": "P0106",
	"pcv_valve": "P0171",
	"spark_plugs": "P0301",
	"onboard_charger": "P0AA6",
	"front_upper_control_arm": "C0144",
	"dpf_filter": "P2002",
	"egr_valve": "P0401",
}

var diag_mode: String = "scanner" # "scanner", "multimeter", "pro"
var car_parts: Dictionary = {}
var has_pro: bool = false
var finished: bool = false

var _scan_progress: float = 0.0
var _scan_done: bool = false
var _scan_bar: ProgressBar = null
var _status_label: Label = null
var _lcd_label: Label = null
var _list_vbox: VBoxContainer = null
var _finish_btn: Button = null
var _cancel_btn: Button = null

var _target_faults: Array = []
var _logged_faults: Dictionary = {}
var _probed_ok_count: int = 0

func setup(mode_str: String, parts_dict: Dictionary, pro_upgrade: bool = false) -> void:
	has_pro = pro_upgrade
	diag_mode = "pro" if pro_upgrade else mode_str
	car_parts = parts_dict

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.color = Color(0, 0, 0, 0.74)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 440)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var title := Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color.GOLD)
	match diag_mode:
		"pro":
			title.text = "📟 Pro Diagnostic Full Scan"
		"multimeter":
			title.text = "🔌 Multimeter Circuit Probe"
		_:
			title.text = "💻 OBD-II Solus Pro Scanner"
	vbox.add_child(title)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_status_label.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))
	vbox.add_child(_status_label)

	if diag_mode == "scanner" or diag_mode == "pro":
		_scan_bar = ProgressBar.new()
		_scan_bar.min_value = 0.0
		_scan_bar.max_value = 100.0
		_scan_bar.custom_minimum_size = Vector2(0, 22)
		vbox.add_child(_scan_bar)
		_status_label.text = "Scanning vehicle modules..." if diag_mode == "scanner" else "Running full OBD-II + Electrical auto-sweep..."
	else:
		var lcd_panel := PanelContainer.new()
		var lcd_sb := StyleBoxFlat.new()
		lcd_sb.bg_color = Color(0.06, 0.14, 0.10)
		lcd_sb.border_color = Color(0.28, 0.58, 0.42)
		lcd_sb.set_border_width_all(2)
		lcd_sb.set_corner_radius_all(6)
		lcd_sb.content_margin_top = 12
		lcd_sb.content_margin_bottom = 12
		lcd_panel.add_theme_stylebox_override("panel", lcd_sb)
		vbox.add_child(lcd_panel)

		_lcd_label = Label.new()
		_lcd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lcd_label.add_theme_font_size_override("font_size", 24)
		_lcd_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.62))
		_lcd_label.text = "--.- V  |  SELECT TEST POINT"
		lcd_panel.add_child(_lcd_label)
		_status_label.text = "Click test points on the harness to locate any open/shorted circuits!"

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_vbox)

	_finish_btn = Button.new()
	_finish_btn.text = "Finish Diagnostics"
	_finish_btn.custom_minimum_size = Vector2(0, 40)
	_finish_btn.visible = false
	_finish_btn.pressed.connect(_finish_diag)
	vbox.add_child(_finish_btn)

	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancel"
	_cancel_btn.pressed.connect(_on_cancel_pressed)
	vbox.add_child(_cancel_btn)

	_collect_faults()
	if diag_mode == "multimeter":
		_build_multimeter_nodes()

func _collect_faults() -> void:
	_target_faults.clear()
	for p_name in car_parts.keys():
		var pd: Dictionary = car_parts[p_name]
		var tool := str(pd.get("tool", "scanner"))
		if diag_mode == "pro":
			_target_faults.append(p_name)
		elif diag_mode == "scanner" and tool == "scanner":
			_target_faults.append(p_name)
		elif diag_mode == "multimeter" and tool == "multimeter":
			_target_faults.append(p_name)

func _build_scanner_results() -> void:
	for c in _list_vbox.get_children():
		c.queue_free()

	if _target_faults.is_empty():
		var ok_lbl := Label.new()
		ok_lbl.text = "✓ No fault codes detected in this system!"
		ok_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ok_lbl.add_theme_color_override("font_color", Color(0.42, 1.0, 0.56))
		ok_lbl.add_theme_font_size_override("font_size", 18)
		_list_vbox.add_child(ok_lbl)
		_status_label.text = "Scan complete — system healthy."
		_finish_btn.visible = true
		return

	_status_label.text = "Click each flagged DTC code to log it to your repair checklist!"
	for p_name in _target_faults:
		var code := str(DTC_CODES.get(p_name, "P0700"))
		var pretty := str(p_name).replace("_", " ").capitalize()
		var btn := Button.new()
		btn.text = "⚠ %s — %s  [Click to Log]" % [code, pretty]
		btn.custom_minimum_size = Vector2(0, 42)
		btn.modulate = Color(1.0, 0.52, 0.45)
		btn.pressed.connect(_on_dtc_clicked.bind(p_name, btn, code, pretty))
		_list_vbox.add_child(btn)

func _on_dtc_clicked(p_name: String, btn: Button, code: String, pretty: String) -> void:
	if finished or _logged_faults.has(p_name):
		return
	_logged_faults[p_name] = true
	btn.disabled = true
	btn.text = "✓ %s — %s  [LOGGED]" % [code, pretty]
	btn.modulate = Color(0.48, 1.0, 0.60)
	Global.play_sound("chime", 0.05)
	if _logged_faults.size() >= _target_faults.size():
		_finish_diag()

func _build_multimeter_nodes() -> void:
	var nodes: Array = []
	for p_name in _target_faults:
		nodes.append({"id": p_name, "label": str(p_name).replace("_", " ").capitalize(), "faulty": true})
	var fillers := ["Battery Bus (B+)", "ECU Main Ground", "CAN-High Trunk"]
	for f in fillers:
		if nodes.size() >= 5:
			break
		nodes.append({"id": f, "label": f, "faulty": false})
	nodes.shuffle()

	for item in nodes:
		var btn := Button.new()
		btn.text = "Probe: %s" % str(item["label"])
		btn.custom_minimum_size = Vector2(0, 42)
		btn.pressed.connect(_on_probe_clicked.bind(item, btn))
		_list_vbox.add_child(btn)

	if _target_faults.is_empty():
		_finish_btn.text = "Finish Probe (No Faults Expected)"

func _on_probe_clicked(item: Dictionary, btn: Button) -> void:
	if finished or btn.disabled:
		return
	btn.disabled = true
	var nid := str(item["id"])
	if bool(item["faulty"]):
		_logged_faults[nid] = true
		btn.text = "⚡ %s — 0.0V OPEN (FAULT!)" % str(item["label"])
		btn.modulate = Color(1.0, 0.45, 0.42)
		_lcd_label.text = "0.0V  |  OPEN CIRCUIT"
		_lcd_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.40))
		Global.play_sound("error", 0.06)
		if _logged_faults.size() >= _target_faults.size():
			_finish_diag()
	else:
		_probed_ok_count += 1
		btn.text = "✓ %s — 12.4V OK" % str(item["label"])
		btn.modulate = Color(0.48, 1.0, 0.60)
		_lcd_label.text = "12.4V  |  CONTINUITY OK"
		_lcd_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.62))
		Global.play_sound("plug_clip", 0.05, 1.15)
		if _target_faults.is_empty() and _probed_ok_count >= 2:
			_finish_btn.visible = true

func _process(delta: float) -> void:
	if finished or _scan_done:
		return
	if diag_mode == "scanner":
		_scan_progress = minf(1.0, _scan_progress + delta * 1.1)
		_scan_bar.value = _scan_progress * 100.0
		if _scan_progress >= 1.0:
			_scan_done = true
			Global.play_sound("chime", 0.04)
			_build_scanner_results()
	elif diag_mode == "pro":
		_scan_progress = minf(1.0, _scan_progress + delta * 0.85)
		_scan_bar.value = _scan_progress * 100.0
		if _scan_progress >= 1.0:
			_scan_done = true
			_status_label.text = "Full Pro Sweep Complete — %d fault(s) auto-logged!" % _target_faults.size()
			Global.play_sound("chime", 0.03)
			for p_name in _target_faults:
				var lbl := Label.new()
				lbl.text = "✓ Auto-Logged: %s (%s)" % [str(p_name).replace("_", " ").capitalize(), str(DTC_CODES.get(p_name, "ELEC"))]
				lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.60))
				_list_vbox.add_child(lbl)
			_finish_diag()

func _finish_diag() -> void:
	if finished:
		return
	finished = true
	_cancel_btn.disabled = true
	_finish_btn.disabled = true
	await get_tree().create_timer(0.55).timeout
	completed.emit(diag_mode)
	queue_free()

func _on_cancel_pressed() -> void:
	if finished:
		return
	finished = true
	cancelled.emit()
	queue_free()
