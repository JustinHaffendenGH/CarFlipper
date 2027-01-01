extends Control

signal dyno_completed(result: Dictionary)
signal vehicle_state_changed(state: Dictionary)
signal closed()

const WARNING_DEFS := [
	{"id": "mil", "label": "CHECK ENG", "ev_label": "EV FAULT", "color": Color(1.0, 0.72, 0.16)},
	{"id": "oil", "label": "OIL", "ev_label": "DRIVE", "color": Color(1.0, 0.25, 0.22)},
	{"id": "temp", "label": "TEMP", "ev_label": "BATT TMP", "color": Color(1.0, 0.34, 0.20)},
	{"id": "batt", "label": "BATT", "ev_label": "HV CHG", "color": Color(1.0, 0.65, 0.18)},
	{"id": "brake", "label": "BRAKE", "ev_label": "BRAKE", "color": Color(1.0, 0.28, 0.25)},
	{"id": "exh", "label": "EXH/DPF", "ev_label": "REGEN", "color": Color(1.0, 0.78, 0.22)},
]

var car: Dictionary = {}
var is_ev: bool = false
var car_year: int = 2012
var uses_push_start: bool = false
var already_verified: bool = false

# Key ignition barrel state (for older ICE cars)
var _key_angle_deg: float = 0.0 # 0=LOCK, 35=ACC, 70=ON, 105=START
var _key_dragging: bool = false
var _key_prev_detent: int = 0
var _ignition_stage: int = 0 # 0=OFF, 1=ACC, 2=ON, 3=RUNNING
var _ignition_widget: Control = null
var _push_hover: bool = false
var _push_pressed_anim: float = 0.0

# Exhaust profile sent to the real 3D car tailpipe
var _smoke_profile: Dictionary = {"kind": "clean", "label": "Clean Vapor"}

# Engine state: "off", "cranking", "running", "dyno"
var engine_state: String = "off"
var _crank_timer: float = 0.0
var _idle_sfx_timer: float = 0.0
var _rev_held: bool = false
var _dyno_progress: float = 0.0
var _dyno_done: bool = false
var _dyno_passed: bool = false

# Instrument readouts
var _rpm_norm: float = 0.0 # 0.0..1.0 (0..7000 RPM or 0..220 kW)
var _target_rpm_norm: float = 0.0
var _needle_jitter: float = 0.0
var _temp_norm: float = 0.15
var _pressure_norm: float = 0.0
var _dyno_points: Array[Vector2] = []
var _peak_power: float = 0.0
var _base_peak_power: float = 140.0
var _blink_phase: float = 0.0

# Fault evaluation
var _fault_count: int = 0
var _bad_fluids: Array[String] = []
var _active_warnings: Dictionary = {}
var _warning_reasons: Array[String] = []
var _no_start_reason: String = ""
var _hard_start: bool = false
var _crank_second_sfx: bool = false

# Vehicle-specific real-time physical-modeling engine synthesizer
var _engine_profile: String = "hatchback"
var _engine_audio: Dictionary = {}
var _starter_player: AudioStreamPlayer = null
var _engine_synth: EngineSynth = null

# UI nodes
var _gauge_canvas: Control = null
var _status_label: Label = null
var _report_label: Label = null
var _start_btn: Button = null
var _rev_btn: Button = null
var _dyno_btn: Button = null
var _close_btn: Button = null
var _warning_pills: Dictionary = {}

func setup(car_dict: Dictionary) -> void:
	car = car_dict
	is_ev = (str(car.get("fuel", "ice")) == "ev") or (str(car.get("type", "ice")) == "ev")
	_engine_profile = "ev" if is_ev else WorkshopCatalog.detect_body_type(car)
	_setup_engine_audio()
	car_year = int(car.get("year", 0))
	if car_year <= 0:
		var m := RegEx.new()
		m.compile("\\b(19\\d\\d|20\\d\\d)\\b")
		var res := m.search(str(car.get("name", "")))
		car_year = int(res.get_string()) if res else 2012
	uses_push_start = is_ev or (car_year >= 2016)
	already_verified = bool(car.get("roadworthy_verified", false))
	var base_val := float(car.get("base_resale_value", car.get("resale_value", 5000.0)))
	if is_ev:
		_base_peak_power = clampf(95.0 + (base_val / 35000.0) * 185.0, 95.0, 290.0)
	else:
		_base_peak_power = clampf(85.0 + (base_val / 28000.0) * 240.0, 85.0, 340.0)
	_evaluate_car_health()

func _setup_engine_audio() -> void:
	if not is_instance_valid(_starter_player):
		_starter_player = AudioStreamPlayer.new()
		add_child(_starter_player)
	if not is_instance_valid(_engine_synth):
		_engine_synth = EngineSynth.new()
		add_child(_engine_synth)
	_engine_audio = Global.load_engine_audio(_engine_profile)
	_engine_synth.configure(_engine_profile, is_ev, _engine_audio)

func _play_engine_starter(_pitch: float = 1.0) -> void:
	if is_instance_valid(_engine_synth):
		_engine_synth.trigger_solenoid()

func _play_ev_ready_once() -> void:
	if Global.mute_sfx or not is_instance_valid(_starter_player):
		return
	var stream: AudioStream = _engine_audio.get("ready", null)
	if stream:
		_starter_player.stream = stream
		_starter_player.pitch_scale = 1.0
		_starter_player.volume_db = -2.0
		_starter_player.play()
	else:
		Global.play_sound("ev_ready", 0.03)

func _stop_engine_loops() -> void:
	if is_instance_valid(_starter_player):
		_starter_player.stop()
	if is_instance_valid(_engine_synth):
		_engine_synth.stop_all()

func _update_engine_audio(_delta: float, rough: bool) -> void:
	if not is_instance_valid(_engine_synth):
		return
	var throttle := 0.0
	if engine_state == "dyno":
		throttle = clampf(0.45 + _dyno_progress * 0.55, 0.0, 1.0)
	elif engine_state == "running":
		throttle = 0.92 if _rev_held else 0.08
	_engine_synth.set_state(engine_state, _rpm_norm, throttle, rough, _hard_start)

func _exit_tree() -> void:
	_stop_engine_loops()

func _evaluate_car_health() -> void:
	_fault_count = 0
	_bad_fluids.clear()
	_active_warnings.clear()
	_warning_reasons.clear()
	_no_start_reason = ""
	_hard_start = false

	var parts: Dictionary = car.get("parts", {})
	var broken_timing := float(parts.get("timing_chain", {}).get("health", 100.0)) < 100.0
	var broken_coils := float(parts.get("ignition_coils", {}).get("health", 100.0)) < 100.0
	var broken_plugs := float(parts.get("spark_plugs", {}).get("health", 100.0)) < 100.0
	var broken_charger := float(parts.get("onboard_charger", {}).get("health", 100.0)) < 100.0
	var broken_fuel_air := (float(parts.get("map_sensor", {}).get("health", 100.0)) < 100.0) or (float(parts.get("pcv_valve", {}).get("health", 100.0)) < 100.0)
	var broken_exhaust := float(parts.get("exhaust_backbox", {}).get("health", 100.0)) < 100.0
	var broken_glow_plug := float(parts.get("glow_plug_harness", {}).get("health", 100.0)) < 100.0
	if is_instance_valid(_engine_synth):
		_engine_synth.set_faults({
			"exhaust_fault": broken_exhaust,
			"glow_plug_fault": broken_glow_plug,
		})

	if is_ev:
		if broken_charger:
			_no_start_reason = "HV system fault (Onboard Charger offline). Cannot enter READY mode."
	else:
		if broken_timing:
			_no_start_reason = "Timing fault! Engine cranks with no compression — repair Timing Chain before starting."
		elif broken_coils and broken_plugs:
			_no_start_reason = "No spark! Both Ignition Coils and Spark Plugs are faulty — engine won't fire."
		elif broken_coils or broken_plugs or broken_fuel_air:
			_hard_start = true
	for p_name in parts.keys():
		var p_data: Dictionary = parts[p_name]
		if float(p_data.get("health", 100.0)) < 100.0:
			_fault_count += 1
			_active_warnings["mil"] = true
			if p_name in ["water_pump"]:
				_active_warnings["temp"] = true
				_warning_reasons.append("Cooling pump issue")
			elif p_name in ["onboard_charger", "ignition_coils", "spark_plugs"]:
				_active_warnings["batt"] = true
				_warning_reasons.append("Ignition / charging fault")
			elif p_name in ["brake_lines"]:
				_active_warnings["brake"] = true
				_warning_reasons.append("Brake line fault")
			elif p_name in ["exhaust_backbox", "dpf_filter", "egr_valve"]:
				_active_warnings["exh"] = true
				_warning_reasons.append("Emissions / exhaust fault")
			elif p_name in ["haldex_pump", "clutch_assembly", "timing_chain"]:
				_active_warnings["oil"] = true
				_warning_reasons.append("Drivetrain / timing wear")

	var fluids: Dictionary = car.get("fluids", {})
	for f_name in fluids.keys():
		var fd: Dictionary = fluids[f_name]
		var lvl := float(fd.get("level", 1.0))
		var cln := float(fd.get("cleanliness", 1.0))
		if cln < 0.5 or lvl < 0.8 or lvl > 1.1:
			_bad_fluids.append(f_name)
			if f_name == "engine_oil":
				_active_warnings["oil"] = true
				_warning_reasons.append("Engine oil low/dirty")
			elif f_name == "coolant":
				_active_warnings["temp"] = true
				_warning_reasons.append("Coolant low/dirty")
			elif f_name == "brake_fluid":
				_active_warnings["brake"] = true
				_warning_reasons.append("Brake fluid needs service")

	if _warning_reasons.is_empty() and (_fault_count > 0 or not _bad_fluids.is_empty()):
		_warning_reasons.append("Active mechanical/fluid fault detected")

	# Determine exhaust emissions profile from actual vehicle faults
	if is_ev:
		_smoke_profile = {"kind": "ev", "label": "Zero Emissions", "color": Color(0.35, 0.95, 0.50, 0.0), "rate": 99.0, "size": 0.0}
	elif _bad_fluids.has("engine_oil") or (float(parts.get("timing_chain", {}).get("health", 100.0)) < 100.0):
		_smoke_profile = {"kind": "blue", "label": "Blue Smoke (Oil / Head Gasket)", "color": Color(0.46, 0.62, 0.92, 0.58), "rate": 0.085, "size": 15.0}
	elif _bad_fluids.has("coolant") or (float(parts.get("water_pump", {}).get("health", 100.0)) < 100.0):
		_smoke_profile = {"kind": "white", "label": "White Steam (Coolant / Head Gasket)", "color": Color(0.92, 0.95, 1.0, 0.64), "rate": 0.075, "size": 18.0}
	elif (float(parts.get("exhaust_backbox", {}).get("health", 100.0)) < 100.0) or (float(parts.get("dpf_filter", {}).get("health", 100.0)) < 100.0) or (float(parts.get("egr_valve", {}).get("health", 100.0)) < 100.0):
		_smoke_profile = {"kind": "black", "label": "Dark Soot (Exhaust / DPF / EGR)", "color": Color(0.24, 0.25, 0.28, 0.72), "rate": 0.08, "size": 16.0}
	elif _fault_count > 0 or not _bad_fluids.is_empty():
		_smoke_profile = {"kind": "rich", "label": "Hazy Grey (Unburnt Fuel)", "color": Color(0.58, 0.60, 0.64, 0.44), "rate": 0.13, "size": 13.0}
	else:
		_smoke_profile = {"kind": "clean", "label": "Clean Vapor", "color": Color(0.84, 0.88, 0.92, 0.20), "rate": 0.24, "size": 9.0}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.0, 0.0, 0.0, 0.18)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var margin_outer := MarginContainer.new()
	margin_outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin_outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		margin_outer.add_theme_constant_override("margin_" + side, 18)
	add_child(margin_outer)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(700, 460)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	panel.size_flags_vertical = Control.SIZE_SHRINK_END
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.09, 0.11, 0.14, 0.94)
	psb.border_color = Color(0.32, 0.42, 0.54, 0.95)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", psb)
	margin_outer.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = ("⚡ EV Power Check & Dyno — " if is_ev else "🔑 Ignition, Cluster & Dyno — ") + str(car.get("name", "Vehicle"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color.GOLD)
	header.add_child(title)

	var badge := Label.new()
	if already_verified:
		badge.text = "✓ VERIFIED ROADWORTHY"
		badge.add_theme_color_override("font_color", Color(0.35, 0.95, 0.50))
	else:
		badge.text = "UNVERIFIED"
		badge.add_theme_color_override("font_color", Color(0.95, 0.72, 0.35))
	badge.add_theme_font_size_override("font_size", 14)
	header.add_child(badge)
	vbox.add_child(header)

	# Warning Lights Strip
	var warn_row := HBoxContainer.new()
	warn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	warn_row.add_theme_constant_override("separation", 8)
	for def in WARNING_DEFS:
		var wid: String = def["id"]
		var pill := PanelContainer.new()
		pill.custom_minimum_size = Vector2(96, 28)
		var pill_sb := StyleBoxFlat.new()
		pill_sb.bg_color = Color(0.14, 0.16, 0.19, 1.0)
		pill_sb.border_color = Color(0.25, 0.28, 0.33, 1.0)
		pill_sb.set_border_width_all(1)
		pill_sb.set_corner_radius_all(5)
		pill.add_theme_stylebox_override("panel", pill_sb)

		var lbl := Label.new()
		lbl.text = def["ev_label"] if is_ev else def["label"]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(0.36, 0.40, 0.46))
		pill.add_child(lbl)
		warn_row.add_child(pill)
		_warning_pills[wid] = {"panel": pill, "style": pill_sb, "label": lbl, "color": def["color"]}
	vbox.add_child(warn_row)

	# Gauge & Dyno Graph Canvas
	_gauge_canvas = Control.new()
	_gauge_canvas.custom_minimum_size = Vector2(0, 260)
	_gauge_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_gauge_canvas.draw.connect(_draw_cluster)
	vbox.add_child(_gauge_canvas)

	# Status + Report
	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 16)
	_status_label.add_theme_color_override("font_color", Color(0.82, 0.90, 0.98))
	_status_label.text = ("Press START/STOP to power on the vehicle." if uses_push_start else ("Turn the %d ignition key to START to crank the engine." % car_year))
	vbox.add_child(_status_label)

	_report_label = Label.new()
	_report_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_report_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_report_label.custom_minimum_size = Vector2(0, 44)
	_report_label.add_theme_font_size_override("font_size", 14)
	_report_label.add_theme_color_override("font_color", Color(0.70, 0.78, 0.86))
	_report_label.text = ("Modern Push-Button Start (%d)" % car_year) if uses_push_start else ("Classic Key Ignition (%d) — drag clockwise or hold to crank" % car_year)
	vbox.add_child(_report_label)

	# Action Controls
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)

	var ig_box := VBoxContainer.new()
	ig_box.alignment = BoxContainer.ALIGNMENT_CENTER
	ig_box.add_theme_constant_override("separation", 4)
	_ignition_widget = Control.new()
	_ignition_widget.custom_minimum_size = Vector2(108, 108)
	_ignition_widget.mouse_filter = Control.MOUSE_FILTER_STOP
	_ignition_widget.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_ignition_widget.draw.connect(_draw_ignition_widget)
	_ignition_widget.gui_input.connect(_on_ignition_widget_input)
	_ignition_widget.mouse_entered.connect(func(): _push_hover = true)
	_ignition_widget.mouse_exited.connect(func(): _push_hover = false)
	ig_box.add_child(_ignition_widget)

	_start_btn = Button.new()
	_start_btn.custom_minimum_size = Vector2(138, 30)
	_start_btn.focus_mode = Control.FOCUS_NONE
	_start_btn.text = ("START / STOP" if uses_push_start else "Key Off")
	_start_btn.disabled = (not uses_push_start)
	_start_btn.pressed.connect(_on_start_pressed)
	ig_box.add_child(_start_btn)
	btn_row.add_child(ig_box)

	var right_btns := VBoxContainer.new()
	right_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	right_btns.add_theme_constant_override("separation", 8)

	_rev_btn = Button.new()
	_rev_btn.custom_minimum_size = Vector2(195, 38)
	_rev_btn.focus_mode = Control.FOCUS_NONE
	_rev_btn.text = "Hold to Test Throttle" if is_ev else "Hold to Rev (Space)"
	_rev_btn.disabled = true
	_rev_btn.button_down.connect(func(): _rev_held = true)
	_rev_btn.button_up.connect(func(): _rev_held = false)
	right_btns.add_child(_rev_btn)

	_dyno_btn = Button.new()
	_dyno_btn.custom_minimum_size = Vector2(195, 38)
	_dyno_btn.focus_mode = Control.FOCUS_NONE
	_dyno_btn.text = "🏁 Run Dyno (5 Energy)" if not already_verified else "🏁 Re-Run Dyno (Free)"
	_dyno_btn.disabled = true
	_dyno_btn.pressed.connect(_on_dyno_pressed)
	right_btns.add_child(_dyno_btn)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(195, 34)
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.text = "Close"
	_close_btn.pressed.connect(_on_close_pressed)
	right_btns.add_child(_close_btn)
	btn_row.add_child(right_btns)
	vbox.add_child(btn_row)

	_update_warning_pills(false)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_SPACE and engine_state == "running":
		_rev_held = event.pressed
		get_viewport().set_input_as_handled()

func _on_ignition_widget_input(event: InputEvent) -> void:
	if engine_state == "dyno":
		return
	if uses_push_start:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_push_pressed_anim = 1.0
			Global.play_sound("plug_clip", 0.04)
			_on_start_pressed()
		return

	# Key ignition barrel (older ICE cars)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_key_dragging = true
			if engine_state == "off":
				_set_key_angle_from_pos(event.position)
		else:
			_key_dragging = false
			if _key_angle_deg > 75.0:
				_key_angle_deg = 70.0 # spring back from START to ON
			elif _key_angle_deg < 20.0 and engine_state == "running":
				_on_start_pressed()
	elif event is InputEventMouseMotion and _key_dragging:
		_set_key_angle_from_pos(event.position)

func _set_key_angle_from_pos(local_pos: Vector2) -> void:
	var c := _ignition_widget.size * 0.5
	var d := local_pos - c
	if d.length() < 8.0:
		return
	var ang := rad_to_deg(atan2(d.y, d.x)) + 90.0 # 0 deg at top (LOCK)
	if ang < 0.0:
		ang += 360.0
	if ang > 240.0:
		ang = 0.0
	_key_angle_deg = clampf(ang, 0.0, 108.0)

	var detent := 0
	if _key_angle_deg >= 92.0:
		detent = 3
	elif _key_angle_deg >= 62.0:
		detent = 2
	elif _key_angle_deg >= 28.0:
		detent = 1

	if detent != _key_prev_detent:
		_key_prev_detent = detent
		if engine_state == "off":
			_ignition_stage = detent
			if detent == 0:
				_status_label.text = "Ignition OFF — dashboard lights dark."
				_status_label.add_theme_color_override("font_color", Color(0.75, 0.82, 0.90))
			elif detent == 1:
				_status_label.text = "ACC — Accessories powered."
				_status_label.add_theme_color_override("font_color", Color(0.88, 0.82, 0.56))
			elif detent == 2:
				_status_label.text = "ON — Bulb check active. Turn to S to crank!"
				_status_label.add_theme_color_override("font_color", Color(0.95, 0.82, 0.40))
			_update_warning_pills(detent == 2)
		if detent in [1, 2]:
			Global.play_sound("ratchet", 0.05, 0.92 + float(detent) * 0.12)
		if detent == 3 and engine_state == "off":
			_on_start_pressed()
		elif detent == 0 and engine_state == "running":
			_on_start_pressed()

func _on_start_pressed() -> void:
	if engine_state == "off":
		_ignition_stage = 3
		if not uses_push_start and _key_angle_deg < 90.0:
			_key_angle_deg = 102.0
		_evaluate_car_health()
		if is_ev:
			if _no_start_reason != "":
				engine_state = "off"
				_target_rpm_norm = 0.0
				_pressure_norm = 0.0
				Global.play_sound("error", 0.04)
				_status_label.text = "✗ EV FAILED TO ENTER READY"
				_status_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.28))
				_report_label.text = _no_start_reason
				_report_label.add_theme_color_override("font_color", Color(1.0, 0.68, 0.42))
				_update_warning_pills(true)
				return
			engine_state = "running"
			_target_rpm_norm = 0.08
			_play_ev_ready_once()
			_status_label.text = "EV READY — Inverter online." if _fault_count == 0 else "EV WARNING — Drive fault detected!"
			_status_label.add_theme_color_override("font_color", Color(0.35, 0.95, 0.50) if _fault_count == 0 else Color(1.0, 0.68, 0.25))
		else:
			engine_state = "cranking"
			_crank_timer = 1.50 if (_no_start_reason != "" or _hard_start) else 0.85
			_crank_second_sfx = false
			_idle_sfx_timer = 0.0
			_play_engine_starter(0.92 if _hard_start else 1.0)
			_status_label.text = "Struggling to crank..." if _hard_start else ("Cranking starter motor..." if _no_start_reason == "" else "Cranking — no catch...")
			_status_label.add_theme_color_override("font_color", Color(0.95, 0.82, 0.40))
		_start_btn.text = ("STOP" if uses_push_start else "Key Off")
		_start_btn.disabled = (engine_state == "cranking")
		_rev_btn.disabled = (engine_state != "running")
		_dyno_btn.disabled = (engine_state != "running")
		_report_label.text = ""
	elif engine_state == "running":
		engine_state = "off"
		if is_instance_valid(_starter_player):
			_starter_player.stop()
		if is_instance_valid(_engine_synth):
			_engine_synth.trigger_shutoff()
		_ignition_stage = 0
		_rev_held = false
		_target_rpm_norm = 0.0
		_pressure_norm = 0.0
		_key_angle_deg = 0.0
		_key_prev_detent = 0
		_start_btn.text = ("START / STOP" if uses_push_start else "Key Off")
		_start_btn.disabled = (not uses_push_start)
		_rev_btn.disabled = true
		_dyno_btn.disabled = true
		_status_label.text = "Ignition OFF — dashboard lights dark."
		_status_label.add_theme_color_override("font_color", Color(0.75, 0.82, 0.90))
		_update_warning_pills(false)

func _on_dyno_pressed() -> void:
	if engine_state != "running":
		return
	if not already_verified:
		if Global.player_energy < 5.0:
			_report_label.text = "Not enough energy (need 5) to run the dyno pull. Drink a coffee or rest!"
			_report_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.35))
			Global.play_sound("error")
			return
	engine_state = "dyno"
	_dyno_progress = 0.0
	_dyno_done = false
	_dyno_passed = false
	_dyno_points.clear()
	_peak_power = 0.0
	_rev_held = false
	_start_btn.disabled = true
	_rev_btn.disabled = true
	_dyno_btn.disabled = true
	_close_btn.disabled = true
	_status_label.text = "Running full dyno sweep..."
	_status_label.add_theme_color_override("font_color", Color(0.45, 0.88, 1.0))
	_report_label.text = "Measuring output curve and checking for hidden faults under load..."
	_report_label.add_theme_color_override("font_color", Color(0.78, 0.86, 0.94))

func _process(delta: float) -> void:
	_blink_phase += delta * 6.0

	if engine_state == "cranking":
		_crank_timer -= delta
		_target_rpm_norm = 0.06 + sin(_blink_phase * 3.0) * 0.025
		_update_warning_pills(true)
		if _crank_timer <= 0.0:
			if _no_start_reason != "":
				engine_state = "off"
				_stop_engine_loops()
				_target_rpm_norm = 0.0
				_pressure_norm = 0.0
				_start_btn.text = ("START / STOP" if uses_push_start else "Key Off")
				_start_btn.disabled = (not uses_push_start)
				_key_angle_deg = 70.0 if not uses_push_start else 0.0
				_rev_btn.disabled = true
				_dyno_btn.disabled = true
				_status_label.text = "✗ CRANK — NO START"
				_status_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.28))
				_report_label.text = _no_start_reason
				_report_label.add_theme_color_override("font_color", Color(1.0, 0.68, 0.42))
				Global.play_sound("error", 0.04)
				_update_warning_pills(true)
			else:
				engine_state = "running"
				_rpm_norm = maxf(_rpm_norm, 0.22) # realistic ~1,250-1,400 RPM cold-start flare!
				if is_instance_valid(_engine_synth):
					_engine_synth.trigger_catch_flare()
				_start_btn.disabled = false
				_rev_btn.disabled = false
				_dyno_btn.disabled = false
				if _fault_count == 0 and _bad_fluids.is_empty():
					_status_label.text = "Engine idling smoothly (~820 RPM). Hold Space/Rev to test throttle!"
					_status_label.add_theme_color_override("font_color", Color(0.35, 0.95, 0.50))
				else:
					_status_label.text = ("Hard start! " if _hard_start else "") + "Rough idle detected! Dashboard warnings lit."
					_status_label.add_theme_color_override("font_color", Color(1.0, 0.65, 0.25))
				_idle_sfx_timer = 0.55

	elif engine_state == "running":
		_evaluate_car_health()
		var rough := (_fault_count > 0 or not _bad_fluids.is_empty())
		if _rev_held:
			_target_rpm_norm = 0.82 if not rough else 0.68
		else:
			_target_rpm_norm = (0.06 if is_ev else 0.13)
		_needle_jitter = (sin(_blink_phase * 2.7) * 0.028 + cos(_blink_phase * 4.3) * 0.015) if (rough and not is_ev) else 0.0
		_update_warning_pills(false)

	elif engine_state == "dyno":
		_dyno_progress = minf(1.0, _dyno_progress + delta / 2.8)
		var rough := (_fault_count > 0 or not _bad_fluids.is_empty())
		var max_rpm_target := 0.78 if rough else 0.96
		_target_rpm_norm = lerpf(0.14, max_rpm_target, _dyno_progress)
		_needle_jitter = (sin(_blink_phase * 5.2) * 0.03) if (rough and not is_ev) else 0.0

		var health_factor := clampf(1.0 - float(_fault_count) * 0.13 - float(_bad_fluids.size()) * 0.06, 0.38, 1.0)
		var curve_shape := sin(pow(_dyno_progress, 0.85) * PI * 0.86)
		var wobble := sin(_dyno_progress * 34.0) * 0.06 if rough else 0.0
		var cur_power := maxf(0.0, _base_peak_power * health_factor * clampf(curve_shape + wobble, 0.05, 1.05))
		_peak_power = maxf(_peak_power, cur_power)
		_dyno_points.append(Vector2(_dyno_progress, clampf(cur_power / _base_peak_power, 0.0, 1.05)))

		_update_warning_pills(false)
		if _dyno_progress >= 1.0:
			_finish_dyno()

	else:
		_target_rpm_norm = 0.0
		_needle_jitter = 0.0

	var follow := 7.5 if engine_state != "off" else 5.0
	_rpm_norm = clampf(lerpf(_rpm_norm, _target_rpm_norm + _needle_jitter, minf(1.0, delta * follow)), 0.0, 1.0)
	_update_engine_audio(delta, _fault_count > 0 or not _bad_fluids.is_empty())
	_push_pressed_anim = maxf(0.0, _push_pressed_anim - delta * 5.0)
	if not uses_push_start and not _key_dragging:
		var rest_angle := 70.0 if engine_state == "running" else (102.0 if engine_state == "cranking" else (35.0 if engine_state == "dyno" else _key_angle_deg))
		if engine_state == "off" and _key_angle_deg > 70.0:
			rest_angle = 70.0
		_key_angle_deg = lerpf(_key_angle_deg, rest_angle, minf(1.0, delta * 9.0))
	if engine_state == "off":
		_update_warning_pills(_ignition_stage == 2)

	# Realistic Coolant/Battery Temp (°C) and Oil Pressure (bar) / HV Voltage (V)
	var cooling_bad := _bad_fluids.has("coolant") or (float(car.get("parts", {}).get("water_pump", {}).get("health", 100.0)) < 100.0)
	var oil_bad := _bad_fluids.has("engine_oil")
	if is_ev:
		var target_temp := 0.14 if engine_state == "off" else (0.76 if cooling_bad else (0.34 + _rpm_norm * 0.20))
		_temp_norm = lerpf(_temp_norm, target_temp, minf(1.0, delta * (0.20 if engine_state != "off" else 0.08)))
		var target_volt := 0.0 if (engine_state == "off" and _ignition_stage == 0) else ((0.70 if _fault_count > 0 else 0.88) - _rpm_norm * 0.08)
		_pressure_norm = lerpf(_pressure_norm, target_volt, minf(1.0, delta * 4.5))
	else:
		if engine_state == "off":
			_temp_norm = lerpf(_temp_norm, 0.12, minf(1.0, delta * 0.06)) # slowly cools toward ambient
			_pressure_norm = lerpf(_pressure_norm, 0.0, minf(1.0, delta * 5.0))
		elif engine_state == "cranking":
			_pressure_norm = lerpf(_pressure_norm, 0.14 if oil_bad else 0.24, minf(1.0, delta * 2.4))
		else:
			# Warms steadily toward ~90C (0.50); climbs past 105C+ if cooling is faulty or under sustained load
			var target_temp := (0.94 if cooling_bad else (0.50 + _rpm_norm * 0.12))
			var warm_rate := (0.14 if cooling_bad else 0.075) * (1.0 + _rpm_norm * 1.4)
			_temp_norm = lerpf(_temp_norm, target_temp, minf(1.0, delta * warm_rate))
			# Oil pressure scales dynamically with RPM and drops when oil is low/dirty or overheated
			var heat_thin := maxf(0.0, _temp_norm - 0.55) * 0.28
			var base_pres := (0.16 if oil_bad else 0.36) + _rpm_norm * (0.24 if oil_bad else 0.56) - heat_thin
			_pressure_norm = clampf(lerpf(_pressure_norm, maxf(0.06, base_pres), minf(1.0, delta * 4.2)), 0.0, 1.0)

	if is_instance_valid(_gauge_canvas):
		_gauge_canvas.queue_redraw()
	if is_instance_valid(_ignition_widget):
		_ignition_widget.queue_redraw()
	_emit_vehicle_state()

func _emit_vehicle_state() -> void:
	var l_stage := 3 if engine_state in ["running", "dyno"] else (2 if engine_state == "cranking" else _ignition_stage)
	var ex_active := engine_state in ["running", "dyno"] and not is_ev
	var ex_int := 1.0 + _rpm_norm * 1.9
	var elec_fault := bool(_active_warnings.get("batt", false))
	vehicle_state_changed.emit({
		"lights_stage": l_stage,
		"faulty_electric": elec_fault,
		"exhaust_active": ex_active,
		"smoke_kind": str(_smoke_profile.get("kind", "clean")),
		"intensity": ex_int,
	})

func _finish_dyno() -> void:
	engine_state = "running"
	_dyno_done = true
	_start_btn.disabled = false
	_rev_btn.disabled = false
	_dyno_btn.disabled = false
	_close_btn.disabled = false
	_dyno_passed = (_fault_count == 0 and _bad_fluids.is_empty())

	var revealed_part := ""
	if not _dyno_passed:
		# Reveal up to 1 undiscovered fault to make dyno genuinely useful
		var parts: Dictionary = car.get("parts", {})
		for p_name in parts.keys():
			if float(parts[p_name].get("health", 100.0)) < 100.0:
				var tool_req := str(parts[p_name].get("tool", "scanner"))
				if (tool_req == "scanner" and not bool(car.get("scanner_used", false))) or (tool_req == "multimeter" and not bool(car.get("multimeter_used", false))):
					revealed_part = p_name
					break

	var unit := "kW" if is_ev else "HP"
	if _dyno_passed:
		Global.play_sound("chime")
		_status_label.text = "✓ DYNO PASSED — Peak: %d %s (100%% healthy!)" % [int(round(_peak_power)), unit]
		_status_label.add_theme_color_override("font_color", Color(0.35, 0.95, 0.50))
		if not already_verified:
			already_verified = true
			_dyno_btn.text = "🏁 Re-Run Dyno (Free)"
			_report_label.text = "Verified Roadworthy badge awarded! +6% resale value bonus applied."
		else:
			_report_label.text = "Still running cleanly at peak output. Ready for AutoTrader!"
		_report_label.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55))
	else:
		Global.play_sound("error")
		_status_label.text = "⚠ DYNO FAILED — Output limited to %d %s" % [int(round(_peak_power)), unit]
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.58, 0.25))
		var msg := "Issues: %d fault(s), %d fluid(s) need attention." % [_fault_count, _bad_fluids.size()]
		if not _warning_reasons.is_empty():
			msg += " (" + _warning_reasons[0] + ")"
		if revealed_part != "":
			msg += " Run diagnostics to log " + revealed_part.replace("_", " ").capitalize() + "."
		_report_label.text = msg
		_report_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.45))

	dyno_completed.emit({
		"passed": _dyno_passed,
		"peak_power": _peak_power,
		"unit": unit,
		"fault_count": _fault_count,
		"bad_fluids": _bad_fluids.size(),
		"revealed_part": revealed_part,
	})

func _update_warning_pills(lamp_test: bool) -> void:
	var pulse := 0.72 + sin(_blink_phase) * 0.28
	var is_on := (engine_state != "off") or (_ignition_stage >= 2)
	var is_acc := (engine_state == "off") and (_ignition_stage == 1)
	for wid in _warning_pills.keys():
		var info: Dictionary = _warning_pills[wid]
		var sb: StyleBoxFlat = info["style"]
		var lbl: Label = info["label"]
		var col: Color = info["color"]
		var lit := false
		var dim := 1.0
		if lamp_test or (engine_state == "off" and _ignition_stage == 2):
			lit = true
		elif is_acc and wid in ["batt", "oil"]:
			lit = true
			dim = 0.65
		elif is_on and bool(_active_warnings.get(wid, false)):
			lit = true
		if lit:
			sb.bg_color = Color(col.r * 0.28 * dim, col.g * 0.22 * dim, col.b * 0.14 * dim, 1.0)
			sb.border_color = Color(col.r, col.g, col.b, pulse * dim)
			lbl.add_theme_color_override("font_color", Color(col.r, col.g, col.b, dim))
		else:
			sb.bg_color = Color(0.11, 0.13, 0.16, 1.0)
			sb.border_color = Color(0.20, 0.23, 0.27, 1.0)
			lbl.add_theme_color_override("font_color", Color(0.26, 0.29, 0.34, 1.0))

func _draw_cluster() -> void:
	var s := _gauge_canvas.size
	if s.x < 10.0 or s.y < 10.0:
		return

	var font := ThemeDB.fallback_font
	var center := Vector2(s.x * 0.28, s.y * 0.56)
	var radius := minf(s.x * 0.21, s.y * 0.44)

	# Dial backing
	_gauge_canvas.draw_circle(center, radius + 8.0, Color(0.06, 0.08, 0.10, 1.0))
	_gauge_canvas.draw_arc(center, radius + 8.0, 0.0, TAU, 64, Color(0.26, 0.34, 0.44, 1.0), 3.0, true)

	var start_a := deg_to_rad(135.0)
	var sweep_a := deg_to_rad(270.0)
	# Base arc
	_gauge_canvas.draw_arc(center, radius - 4.0, start_a, start_a + sweep_a, 48, Color(0.20, 0.26, 0.34, 1.0), 8.0, true)
	# Redline / peak zone
	var red_start := start_a + sweep_a * 0.80
	var red_col := Color(0.25, 0.85, 1.0, 0.9) if is_ev else Color(0.95, 0.24, 0.22, 0.9)
	_gauge_canvas.draw_arc(center, radius - 4.0, red_start, start_a + sweep_a, 18, red_col, 8.0, true)

	# Ticks
	var tick_count := 7
	for i in range(tick_count + 1):
		var t := float(i) / float(tick_count)
		var ang := start_a + sweep_a * t
		var p_in := center + Vector2(cos(ang), sin(ang)) * (radius - 20.0)
		var p_out := center + Vector2(cos(ang), sin(ang)) * (radius - 8.0)
		var col := red_col if t >= 0.8 else Color(0.75, 0.82, 0.90, 0.9)
		_gauge_canvas.draw_line(p_in, p_out, col, 2.5, true)
		var num_str := str(int(round(t * 220.0))) if is_ev else str(i)
		var p_txt := center + Vector2(cos(ang), sin(ang)) * (radius - 34.0)
		_gauge_canvas.draw_string(font, p_txt - Vector2(8, -5), num_str, HORIZONTAL_ALIGNMENT_CENTER, 24, 12, Color(0.78, 0.84, 0.90))

	# Needle
	var needle_ang := start_a + sweep_a * _rpm_norm
	var needle_tip := center + Vector2(cos(needle_ang), sin(needle_ang)) * (radius - 16.0)
	_gauge_canvas.draw_line(center, needle_tip, Color(1.0, 0.45, 0.22) if not is_ev else Color(0.32, 0.92, 1.0), 4.0, true)
	_gauge_canvas.draw_circle(center, 9.0, Color(0.18, 0.22, 0.28, 1.0))
	_gauge_canvas.draw_circle(center, 5.0, Color.GOLD)

	# Digital readout under needle
	var digital := ("%d kW" % int(round(_rpm_norm * 220.0))) if is_ev else ("%d RPM" % int(round(_rpm_norm * 7000.0)))
	_gauge_canvas.draw_string(font, center + Vector2(-46, radius * 0.48), digital, HORIZONTAL_ALIGNMENT_CENTER, 92, 18, Color.WHITE)
	var sub_lbl := "POWER" if is_ev else "RPM x1000"
	_gauge_canvas.draw_string(font, center + Vector2(-46, radius * 0.68), sub_lbl, HORIZONTAL_ALIGNMENT_CENTER, 92, 11, Color(0.58, 0.66, 0.76))

	# Right panel: Dyno Graph
	var graph_rect := Rect2(Vector2(s.x * 0.54, 14.0), Vector2(s.x * 0.43, s.y * 0.68))
	_gauge_canvas.draw_rect(graph_rect, Color(0.06, 0.08, 0.11, 1.0), true)
	_gauge_canvas.draw_rect(graph_rect, Color(0.24, 0.32, 0.42, 1.0), false, 2.0)

	# Grid lines
	for g in range(1, 4):
		var gy := graph_rect.position.y + graph_rect.size.y * (float(g) / 4.0)
		_gauge_canvas.draw_line(Vector2(graph_rect.position.x, gy), Vector2(graph_rect.end.x, gy), Color(0.14, 0.18, 0.24, 1.0), 1.0)
		var gx := graph_rect.position.x + graph_rect.size.x * (float(g) / 4.0)
		_gauge_canvas.draw_line(Vector2(gx, graph_rect.position.y), Vector2(gx, graph_rect.end.y), Color(0.14, 0.18, 0.24, 1.0), 1.0)

	_gauge_canvas.draw_string(font, graph_rect.position + Vector2(10, 18), "DYNO OUTPUT CURVE", HORIZONTAL_ALIGNMENT_LEFT, 200, 12, Color(0.58, 0.72, 0.88))

	if _dyno_points.size() >= 2:
		var line_pts := PackedVector2Array()
		for pt in _dyno_points:
			var px := graph_rect.position.x + 10.0 + pt.x * (graph_rect.size.x - 20.0)
			var py := graph_rect.end.y - 12.0 - clampf(pt.y, 0.0, 1.05) * (graph_rect.size.y - 36.0)
			line_pts.append(Vector2(px, py))
		var curve_col := Color(0.32, 0.94, 0.52) if (_fault_count == 0 and _bad_fluids.is_empty()) else Color(1.0, 0.62, 0.24)
		_gauge_canvas.draw_polyline(line_pts, curve_col, 3.0, true)
		var unit := "kW" if is_ev else "HP"
		_gauge_canvas.draw_string(font, Vector2(graph_rect.end.x - 130, graph_rect.position.y + 18), "Peak: %d %s" % [int(round(_peak_power)), unit], HORIZONTAL_ALIGNMENT_RIGHT, 120, 12, curve_col)
	else:
		_gauge_canvas.draw_string(font, graph_rect.position + Vector2(12, graph_rect.size.y * 0.52), "Start vehicle & Run Dyno", HORIZONTAL_ALIGNMENT_CENTER, graph_rect.size.x - 24, 13, Color(0.42, 0.48, 0.58))

	# Realistic Temp & Oil Pressure / HV Voltage bars below dyno graph
	var bar_y := graph_rect.end.y + 14.0
	var bar_w := (graph_rect.size.x - 16.0) * 0.5
	var temp_c := int(round(lerpf(20.0, 125.0, _temp_norm)))
	var temp_lbl := ("BATT %d°C" % int(round(lerpf(18.0, 62.0, _temp_norm)))) if is_ev else ("COOLANT %d°C" % temp_c)
	var pres_val := lerpf(0.0, 6.0, _pressure_norm)
	var volt_val := int(round(lerpf(320.0, 410.0, _pressure_norm))) if _pressure_norm > 0.05 else 0
	var pres_lbl := ("HV %dV" % volt_val) if is_ev else ("OIL %.1f bar" % pres_val)
	var temp_col := Color(0.98, 0.30, 0.22) if _temp_norm > 0.78 else (Color(0.98, 0.76, 0.26) if _temp_norm > 0.64 else Color(0.35, 0.85, 0.55))
	var pres_col := Color(0.98, 0.30, 0.22) if (_pressure_norm < 0.25 and engine_state != "off") else Color(0.35, 0.78, 0.98)
	_draw_mini_bar(font, Vector2(graph_rect.position.x, bar_y), bar_w, temp_lbl, _temp_norm, temp_col)
	_draw_mini_bar(font, Vector2(graph_rect.position.x + bar_w + 16.0, bar_y), bar_w, pres_lbl, _pressure_norm, pres_col)

func _draw_mini_bar(font: Font, pos: Vector2, width: float, label_text: String, val: float, col: Color) -> void:
	_gauge_canvas.draw_string(font, pos + Vector2(0, 11), label_text, HORIZONTAL_ALIGNMENT_LEFT, width, 11, Color(0.64, 0.72, 0.82))
	var r := Rect2(pos + Vector2(0, 17), Vector2(width, 10))
	_gauge_canvas.draw_rect(r, Color(0.14, 0.17, 0.22, 1.0), true)
	if val > 0.0:
		_gauge_canvas.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(val, 0.0, 1.0), r.size.y)), col, true)

func _draw_ignition_widget() -> void:
	var s := _ignition_widget.size
	var c := s * 0.5
	var r := minf(s.x, s.y) * 0.42
	var font := ThemeDB.fallback_font

	if uses_push_start:
		var press_scale := 1.0 - _push_pressed_anim * 0.08
		var ring_col := Color(0.28, 0.94, 0.52) if engine_state in ["running", "dyno"] else (Color(0.32, 0.85, 1.0) if is_ev else Color(1.0, 0.62, 0.22))
		if _push_hover:
			ring_col = ring_col.lightened(0.2)
		_ignition_widget.draw_circle(c, r + 5.0, Color(0.18, 0.22, 0.27, 1.0))
		_ignition_widget.draw_arc(c, r + 3.0, 0.0, TAU, 48, ring_col, 3.0, true)
		_ignition_widget.draw_circle(c, r * press_scale, Color(0.08, 0.10, 0.13, 1.0))
		var top_txt := "POWER" if is_ev else "ENGINE"
		var bot_txt := "STOP" if engine_state in ["running", "dyno"] else "START"
		_ignition_widget.draw_string(font, c + Vector2(-34, -8), top_txt, HORIZONTAL_ALIGNMENT_CENTER, 68, 11, Color(0.68, 0.76, 0.86))
		_ignition_widget.draw_string(font, c + Vector2(-34, 10), bot_txt, HORIZONTAL_ALIGNMENT_CENTER, 68, 15, ring_col)
		var led_col := Color(0.32, 0.95, 0.50) if engine_state in ["running", "dyno"] else Color(0.95, 0.60, 0.22)
		_ignition_widget.draw_line(c + Vector2(-12, 18), c + Vector2(12, 18), led_col, 3.0, true)
	else:
		# Classic key barrel
		_ignition_widget.draw_circle(c, r + 4.0, Color(0.18, 0.22, 0.27, 1.0))
		_ignition_widget.draw_arc(c, r + 4.0, 0.0, TAU, 48, Color(0.45, 0.52, 0.62, 1.0), 2.5, true)
		_ignition_widget.draw_circle(c, r - 6.0, Color(0.08, 0.10, 0.12, 1.0))

		var marks := [{"deg": 0.0, "txt": "L"}, {"deg": 35.0, "txt": "A"}, {"deg": 70.0, "txt": "ON"}, {"deg": 105.0, "txt": "S"}]
		for mk in marks:
			var rad := deg_to_rad(float(mk["deg"]) - 90.0)
			var p_in := c + Vector2(cos(rad), sin(rad)) * (r - 10.0)
			var p_out := c + Vector2(cos(rad), sin(rad)) * (r + 1.0)
			var col := Color(1.0, 0.65, 0.22) if mk["txt"] == "S" else Color(0.68, 0.76, 0.86)
			_ignition_widget.draw_line(p_in, p_out, col, 2.0, true)
			var p_t := c + Vector2(cos(rad), sin(rad)) * (r + 11.0)
			_ignition_widget.draw_string(font, p_t - Vector2(8, -4), str(mk["txt"]), HORIZONTAL_ALIGNMENT_CENTER, 16, 10, col)

		# Rotatable key head
		var k_rad := deg_to_rad(_key_angle_deg - 90.0)
		var dir := Vector2(cos(k_rad), sin(k_rad))
		var perp := Vector2(-dir.y, dir.x)
		var pts := PackedVector2Array([
			c - dir * 18.0 - perp * 11.0,
			c + dir * 24.0 - perp * 7.0,
			c + dir * 24.0 + perp * 7.0,
			c - dir * 18.0 + perp * 11.0,
		])
		_ignition_widget.draw_colored_polygon(pts, Color(0.14, 0.16, 0.19, 1.0))
		_ignition_widget.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color.GOLD if engine_state == "cranking" else Color(0.72, 0.78, 0.86), 2.0, true)
		_ignition_widget.draw_line(c - dir * 6.0, c + dir * 18.0, Color(0.86, 0.90, 0.94), 3.0, true)

func _on_close_pressed() -> void:
	vehicle_state_changed.emit({
		"lights_stage": 0,
		"faulty_electric": false,
		"exhaust_active": false,
		"smoke_kind": "clean",
		"intensity": 1.0,
	})
	closed.emit()
	queue_free()
