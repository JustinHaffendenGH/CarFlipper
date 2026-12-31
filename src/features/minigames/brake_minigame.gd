extends Control

signal completed(misses: int)
signal cancelled()

const ARENA_SIZE := Vector2(680, 340)

# Visual layout rects / positions inside ARENA_SIZE
const RESERVOIR_RECT := Rect2(Vector2(28, 34), Vector2(74, 108))
const PEDAL_RECT := Rect2(Vector2(24, 198), Vector2(102, 118))
const GAUGE_CENTER := Vector2(182, 252)
const GAUGE_RADIUS := 42.0
const CALIPER_CENTER := Vector2(332, 168)
const NIPPLE_POS := Vector2(396, 126)
const CATCH_JAR_RECT := Rect2(Vector2(552, 198), Vector2(96, 114))

# Stage 1 bolt positions (banjo bolt + caliper carrier bolt)
const STAGE1_BOLT_POSITIONS: Array[Vector2] = [Vector2(304, 114), Vector2(304, 224)]
const STAGE1_PART_RECT := Rect2(Vector2(204, 134), Vector2(90, 68))

# Hydraulic tuning constants
const PRESSURE_GREEN_MIN := 52.0
const PRESSURE_GREEN_MAX := 92.0
const PRESSURE_SUCKBACK_LIMIT := 14.0
const RESERVOIR_MIN_SAFE := 18.0
const RESERVOIR_MAX := 100.0

var part_id: String = "brake_lines"
var part_display_name: String = "Brake Lines"
var part_cost: float = 0.0
var misses: int = 0
var finished: bool = false
var has_impact_wrench: bool = false
var _mileage: int = 60000
var _source_type: String = "classified"

# 3 stages: 0 = Caliper & Line Prep, 1 = Hydraulic Bleed, 2 = Firm Pedal Test
var stage: int = 0

# Stage 0 state (unbolt -> swap -> torque)
var _s0_substep: int = 0 # 0=unbolt, 1=swap, 2=torque
var _bolt_removed: Array[bool] = [false, false]
var _bolt_clicks: Array[int] = [0, 0]
var _bolt_rusty: Array[bool] = [false, false]
var _bolt_torqued: Array[bool] = [false, false]
var _part_swapped: bool = false

# Stage 1 state (hydraulic brake bleeding)
var _reservoir_level: float = 72.0 # 0..100%
var _pressure: float = 0.0 # 0..100 PSI
var _pedal_depress: float = 0.0 # 0..1 visual animation
var _nipple_open: bool = false
var _topping_up: bool = false
var _air_total: float = 100.0
var _air_remaining: float = 100.0
var _catch_level: float = 0.14 # 0..0.90 visual fill in catch jar
var _fluid_clarity: float = 0.0 # 0=murky brown, 1=clean golden DOT4
var _hose_flow_phase: float = 0.0
var _bubbles: Array[Dictionary] = [] # {t: 0..1, r: float, offset: float}
var _suckback_cd: float = 0.0
var _dry_reservoir_cd: float = 0.0
var _fluid_sfx_cd: float = 0.0
var _sparks: Array[Dictionary] = []

# Stage 2 state (firm pedal hold test)
var _holding_test_pedal: bool = false
var _firm_hold_progress: float = 0.0 # 0..1.4s
const FIRM_HOLD_TARGET := 1.35

# FX
var _anim_time: float = 0.0
var _flash_alpha: float = 0.0
var _flash_color: Color = Color.GREEN
var _shake_timer: float = 0.0
var _shake_strength: float = 0.0

# UI nodes
var _arena: Control = null
var _stepper_labels: Array[Label] = []
var _subtitle_label: Label = null
var _feedback_label: Label = null
var _controls_row: HBoxContainer = null
var _pump_btn: Button = null
var _bleed_btn: Button = null
var _topup_btn: Button = null
var _cancel_btn: Button = null

func setup(p_name: String, _p_tool: String, p_cost: float, p_options: Dictionary = {}) -> void:
	part_id = p_name
	if p_name == "brake_lines":
		part_display_name = "Brake Lines & Caliper"
	elif p_name == "front_upper_control_arm":
		part_display_name = "Upper Control Arm & Caliper"
	else:
		part_display_name = p_name.replace("_", " ").capitalize()
	part_cost = p_cost
	_mileage = int(p_options.get("mileage", 60000))
	_source_type = str(p_options.get("source_type", "classified"))

func _ready() -> void:
	has_impact_wrench = Global.has_upgrade("impact_wrench")
	var rust_chance := clampf(float(_mileage) / 135000.0, 0.30, 0.85)
	if _source_type in ["barn_find", "salvage_auction"]:
		rust_chance = 0.90
	for i in range(2):
		_bolt_rusty[i] = (not has_impact_wrench) and (randf() < rust_chance)

	# More air & lower starting fluid on high-mileage / barn find cars
	_air_total = 115.0 if (_mileage > 95000 or _source_type in ["barn_find", "salvage_auction"]) else 95.0
	_air_remaining = _air_total
	_reservoir_level = 64.0 if _source_type == "barn_find" else 74.0
	_seed_initial_bubbles()

	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.0, 0.0, 0.0, 0.78)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(730, 565)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.09, 0.11, 0.15, 0.98)
	psb.border_color = Color(0.88, 0.34, 0.28, 0.92)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", psb)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "🛑 %s — Caliper & Brake Bleed" % part_display_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36))
	vbox.add_child(title)

	var step_row := HBoxContainer.new()
	step_row.alignment = BoxContainer.ALIGNMENT_CENTER
	step_row.add_theme_constant_override("separation", 14)
	for step_name in ["1. Caliper & Line Swap", "2. Hydraulic Bleed", "3. Firm Pedal Check"]:
		var lbl := Label.new()
		lbl.text = step_name
		lbl.custom_minimum_size = Vector2(180, 24)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 14)
		step_row.add_child(lbl)
		_stepper_labels.append(lbl)
	vbox.add_child(step_row)

	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_subtitle_label.add_theme_font_size_override("font_size", 14)
	_subtitle_label.add_theme_color_override("font_color", Color(0.86, 0.91, 0.97))
	vbox.add_child(_subtitle_label)

	_arena = Control.new()
	_arena.custom_minimum_size = ARENA_SIZE
	_arena.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_arena.mouse_filter = Control.MOUSE_FILTER_STOP
	_arena.draw.connect(_draw_arena)
	_arena.gui_input.connect(_on_arena_input)
	vbox.add_child(_arena)

	_feedback_label = Label.new()
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_font_size_override("font_size", 14)
	_feedback_label.add_theme_color_override("font_color", Color(0.72, 0.84, 0.96))
	vbox.add_child(_feedback_label)

	_controls_row = HBoxContainer.new()
	_controls_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_controls_row.add_theme_constant_override("separation", 12)
	vbox.add_child(_controls_row)

	_pump_btn = Button.new()
	_pump_btn.text = "🦶 Pump Pedal [Space]"
	_pump_btn.custom_minimum_size = Vector2(185, 38)
	_pump_btn.focus_mode = Control.FOCUS_NONE
	_pump_btn.button_down.connect(_on_pump_down)
	_pump_btn.button_up.connect(_on_pump_up)
	_controls_row.add_child(_pump_btn)

	_bleed_btn = Button.new()
	_bleed_btn.text = "🔧 Hold: Crack Nipple [E]"
	_bleed_btn.custom_minimum_size = Vector2(205, 38)
	_bleed_btn.focus_mode = Control.FOCUS_NONE
	_bleed_btn.button_down.connect(_on_bleed_down)
	_bleed_btn.button_up.connect(_on_bleed_up)
	_controls_row.add_child(_bleed_btn)

	_topup_btn = Button.new()
	_topup_btn.text = "🧴 Hold: Top Up DOT4 [R]"
	_topup_btn.custom_minimum_size = Vector2(195, 38)
	_topup_btn.focus_mode = Control.FOCUS_NONE
	_topup_btn.button_down.connect(_on_topup_down)
	_topup_btn.button_up.connect(_on_topup_up)
	_controls_row.add_child(_topup_btn)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(footer)

	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancel"
	_cancel_btn.custom_minimum_size = Vector2(130, 34)
	_cancel_btn.focus_mode = Control.FOCUS_NONE
	_cancel_btn.pressed.connect(_on_cancel)
	footer.add_child(_cancel_btn)

	_enter_stage(0)

func _seed_initial_bubbles() -> void:
	_bubbles.clear()
	for i in range(9):
		_bubbles.append({
			"t": randf_range(0.06, 0.92),
			"r": randf_range(3.2, 6.2),
			"offset": randf_range(-2.6, 2.6),
		})

func _update_stepper() -> void:
	for i in range(_stepper_labels.size()):
		var lbl := _stepper_labels[i]
		var base_txt := lbl.text.trim_prefix("✓ ")
		if i < stage:
			lbl.text = "✓ " + base_txt
			lbl.add_theme_color_override("font_color", Color(0.35, 0.95, 0.52))
		elif i == stage:
			lbl.text = base_txt
			lbl.add_theme_color_override("font_color", Color.GOLD)
		else:
			lbl.text = base_txt
			lbl.add_theme_color_override("font_color", Color(0.45, 0.50, 0.58))

func _enter_stage(new_stage: int) -> void:
	stage = new_stage
	_nipple_open = false
	_topping_up = false
	_holding_test_pedal = false
	_update_stepper()

	if stage == 0:
		_controls_row.visible = false
		_s0_substep = 0
		var bolt_tip := "Impact Wrench active: 1-click bolts!" if has_impact_wrench else "Rusty bolts take 2 clicks to crack loose."
		_subtitle_label.text = "Step 1: Unbolt the caliper & fitting bolts, swap the worn part, then torque bolts down."
		_set_feedback(bolt_tip, Color(0.75, 0.85, 0.96))
	elif stage == 1:
		_controls_row.visible = true
		_pump_btn.visible = true
		_bleed_btn.visible = true
		_topup_btn.visible = true
		_pump_btn.text = "🦶 Pump Pedal [Space]"
		_pressure = 0.0
		_subtitle_label.text = "Pump pedal to 55–90 PSI, then HOLD Crack Nipple to push air bubbles out. Release before pressure hits 14 PSI & keep reservoir above MIN!"
		_set_feedback("Tip: Alternate Pump → Bleed → Top Up DOT4 until 100% air is purged.", Color(0.65, 0.90, 1.0))
	elif stage == 2:
		_controls_row.visible = true
		_pump_btn.visible = true
		_bleed_btn.visible = false
		_topup_btn.visible = false
		_pump_btn.text = "🦶 Hold Pedal to Test [Space]"
		_pressure = 0.0
		_firm_hold_progress = 0.0
		_subtitle_label.text = "Line is air-free! Press and HOLD the brake pedal to verify a rock-solid hydraulic lock."
		_set_feedback("Hold the pedal steady until the caliper pressure check passes.", Color(0.45, 0.95, 0.60))

	if is_instance_valid(_arena):
		_arena.queue_redraw()

func _set_feedback(msg: String, col: Color) -> void:
	if is_instance_valid(_feedback_label):
		_feedback_label.text = msg
		_feedback_label.add_theme_color_override("font_color", col)

func _trigger_flash(col: Color, alpha: float = 0.55) -> void:
	_flash_color = col
	_flash_alpha = alpha

func _trigger_shake(strength: float = 5.0, dur: float = 0.16) -> void:
	_shake_strength = strength
	_shake_timer = dur

func _spawn_sparks(pos: Vector2, col: Color, count: int = 8) -> void:
	for i in range(count):
		var ang := randf_range(0.0, TAU)
		var spd := randf_range(45.0, 145.0)
		_sparks.append({
			"pos": pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"life": randf_range(0.18, 0.36),
			"max_life": 0.36,
			"color": col,
		})

func _unhandled_key_input(event: InputEvent) -> void:
	if finished or not visible:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.echo:
			return
		if ke.keycode == KEY_SPACE:
			if ke.pressed:
				_on_pump_down()
			else:
				_on_pump_up()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_E and stage == 1:
			if ke.pressed:
				_on_bleed_down()
			else:
				_on_bleed_up()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_R and stage == 1:
			if ke.pressed:
				_on_topup_down()
			else:
				_on_topup_up()
			get_viewport().set_input_as_handled()

func _on_pump_down() -> void:
	if finished:
		return
	if stage == 1:
		_do_pump_pedal()
	elif stage == 2:
		_holding_test_pedal = true
		Global.play_sound("ratchet", 0.06, 0.72)

func _on_pump_up() -> void:
	if stage == 2:
		_holding_test_pedal = false

func _do_pump_pedal() -> void:
	if stage != 1 or finished:
		return
	_pedal_depress = 1.0
	if _nipple_open:
		# Pumping while nipple is wide open wastes fluid and drops pressure unevenly
		_reservoir_level = maxf(0.0, _reservoir_level - 5.0)
		_pressure = minf(100.0, _pressure + 12.0)
		Global.play_sound("fluid", 0.08, 0.90)
		_set_feedback("Close the bleed nipple while pumping to build clean pressure!", Color(1.0, 0.76, 0.30))
		return
	var air_ratio := clampf(_air_remaining / maxf(1.0, _air_total), 0.0, 1.0)
	var gain := lerpf(32.0, 24.0, air_ratio) # spongy pedal builds slightly less per pump until air clears
	_pressure = minf(98.0, _pressure + gain)
	Global.play_sound("ratchet", 0.05, 0.65 + (_pressure / 100.0) * 0.35)
	if _pressure >= PRESSURE_GREEN_MIN:
		_set_feedback("Pressure ready (%d PSI)! Hold CRACK NIPPLE to purge air bubbles." % int(_pressure), Color(0.45, 0.95, 0.58))
	else:
		_set_feedback("Building hydraulic pressure: %d PSI — pump again!" % int(_pressure), Color(0.75, 0.88, 1.0))

func _on_bleed_down() -> void:
	if stage != 1 or finished:
		return
	_nipple_open = true
	Global.play_sound("plug_clip", 0.05, 1.15)
	if _pressure < PRESSURE_SUCKBACK_LIMIT + 6.0:
		_set_feedback("Low pressure! Pump the brake pedal first before cracking the nipple.", Color(1.0, 0.68, 0.32))

func _on_bleed_up() -> void:
	if _nipple_open:
		_nipple_open = false
		Global.play_sound("torque_click", 0.04, 1.18)
		if stage == 1 and _air_remaining <= 0.5:
			_check_bleed_complete()

func _on_topup_down() -> void:
	if stage != 1 or finished:
		return
	_topping_up = true

func _on_topup_up() -> void:
	_topping_up = false

func _check_bleed_complete() -> void:
	if _air_remaining > 0.5 or _nipple_open:
		return
	if _reservoir_level < RESERVOIR_MIN_SAFE + 10.0:
		_set_feedback("Air purged! Top up the DOT4 reservoir above MIN before finishing.", Color(1.0, 0.82, 0.36))
		return
	Global.play_sound("chime", 0.04, 1.08)
	_trigger_flash(Color(0.35, 0.95, 0.55), 0.55)
	_enter_stage(2)

func _on_arena_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		var pos := mb.position
		if stage == 0 and mb.pressed:
			_handle_stage0_click(pos)
		elif stage == 1:
			if mb.pressed:
				if PEDAL_RECT.grow(10.0).has_point(pos):
					_do_pump_pedal()
				elif pos.distance_to(NIPPLE_POS) <= 34.0:
					_on_bleed_down()
				elif RESERVOIR_RECT.grow(14.0).has_point(pos):
					_on_topup_down()
			else:
				if _nipple_open:
					_on_bleed_up()
				if _topping_up:
					_on_topup_up()
		elif stage == 2:
			if mb.pressed and PEDAL_RECT.grow(12.0).has_point(pos):
				_on_pump_down()
			elif not mb.pressed:
				_on_pump_up()

func _handle_stage0_click(pos: Vector2) -> void:
	if _s0_substep == 0:
		for i in range(2):
			if _bolt_removed[i]:
				continue
			if pos.distance_to(STAGE1_BOLT_POSITIONS[i]) <= 26.0:
				var needed := 2 if _bolt_rusty[i] else 1
				_bolt_clicks[i] += 1
				if _bolt_clicks[i] >= needed:
					_bolt_removed[i] = true
					Global.play_sound("bolt_pop", 0.06, 1.05)
					_spawn_sparks(STAGE1_BOLT_POSITIONS[i], Color(1.0, 0.85, 0.35), 9)
				else:
					Global.play_sound("ratchet", 0.07, 0.82)
					_trigger_shake(3.0, 0.10)
					_spawn_sparks(STAGE1_BOLT_POSITIONS[i], Color(0.95, 0.55, 0.20), 6)
					_set_feedback("Seized bolt cracked loose! Click once more to pull it.", Color(1.0, 0.78, 0.36))
				if _bolt_removed[0] and _bolt_removed[1]:
					_s0_substep = 1
					_set_feedback("Both bolts out! Click the worn %s to swap in the new part." % ("hose" if part_id == "brake_lines" else "arm"), Color(0.45, 0.92, 1.0))
				_arena.queue_redraw()
				return
	elif _s0_substep == 1:
		if STAGE1_PART_RECT.grow(14.0).has_point(pos):
			_part_swapped = true
			_s0_substep = 2
			Global.play_sound("part_clunk", 0.05, 1.0)
			_trigger_flash(Color(0.35, 0.92, 0.55), 0.40)
			_spawn_sparks(STAGE1_PART_RECT.get_center(), Color(0.45, 0.95, 0.60), 12)
			_set_feedback("New component seated! Click both mounting bolts to torque them down.", Color(0.50, 0.95, 0.60))
			_arena.queue_redraw()
			return
	elif _s0_substep == 2:
		for i in range(2):
			if _bolt_torqued[i]:
				continue
			if pos.distance_to(STAGE1_BOLT_POSITIONS[i]) <= 26.0:
				_bolt_torqued[i] = true
				Global.play_sound("torque_click", 0.04, 1.0 + i * 0.08)
				_spawn_sparks(STAGE1_BOLT_POSITIONS[i], Color(0.40, 0.95, 0.55), 10)
				if _bolt_torqued[0] and _bolt_torqued[1]:
					_trigger_flash(Color(0.35, 0.95, 0.55), 0.50)
					_enter_stage(1)
				_arena.queue_redraw()
				return

func _process(delta: float) -> void:
	_anim_time += delta
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 1.9)
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
	if _suckback_cd > 0.0:
		_suckback_cd = maxf(0.0, _suckback_cd - delta)
	if _dry_reservoir_cd > 0.0:
		_dry_reservoir_cd = maxf(0.0, _dry_reservoir_cd - delta)
	if _fluid_sfx_cd > 0.0:
		_fluid_sfx_cd = maxf(0.0, _fluid_sfx_cd - delta)

	# Update sparks
	for i in range(_sparks.size() - 1, -1, -1):
		var sp: Dictionary = _sparks[i]
		sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * delta
		sp["vel"] = (sp["vel"] as Vector2) * (1.0 - delta * 4.0)
		sp["life"] = float(sp["life"]) - delta
		if float(sp["life"]) <= 0.0:
			_sparks.remove_at(i)

	if stage == 1 and not finished:
		_pedal_depress = maxf(0.0, _pedal_depress - delta * 3.8)

		if _topping_up:
			if _reservoir_level < RESERVOIR_MAX:
				_reservoir_level = minf(RESERVOIR_MAX, _reservoir_level + delta * 42.0)
				if _fluid_sfx_cd <= 0.0:
					Global.play_sound("fluid", 0.06, 1.12)
					_fluid_sfx_cd = 0.16
			if _air_remaining <= 0.5 and not _nipple_open and _reservoir_level >= RESERVOIR_MIN_SAFE + 10.0:
				_topping_up = false
				_check_bleed_complete()

		if _nipple_open:
			if _pressure > PRESSURE_SUCKBACK_LIMIT:
				# Active pressurized bleeding!
				var pressure_factor := clampf((_pressure - PRESSURE_SUCKBACK_LIMIT) / 60.0, 0.25, 1.25)
				_pressure = maxf(0.0, _pressure - delta * 38.0)
				_reservoir_level = maxf(0.0, _reservoir_level - delta * (11.5 * pressure_factor))
				_catch_level = minf(0.88, _catch_level + delta * 0.09 * pressure_factor)
				_hose_flow_phase += delta * 2.8 * pressure_factor

				if _fluid_sfx_cd <= 0.0:
					Global.play_sound("fluid", 0.08, 0.88 + pressure_factor * 0.20)
					_fluid_sfx_cd = 0.18

				if _reservoir_level < RESERVOIR_MIN_SAFE:
					# Ran reservoir dry! Air enters from master cylinder!
					if _dry_reservoir_cd <= 0.0:
						misses += 1
						_air_remaining = minf(_air_total, _air_remaining + 22.0)
						_dry_reservoir_cd = 1.4
						Global.play_sound("error", 0.05, 0.92)
						_trigger_flash(Color(1.0, 0.24, 0.20), 0.65)
						_trigger_shake(7.0, 0.24)
						_set_feedback("RESERVOIR RAN DRY! Air sucked in from master cylinder! (+1 Miss) Top up DOT4!", Color(1.0, 0.35, 0.32))
						_bubbles.append({"t": 0.04, "r": 5.8, "offset": randf_range(-2.2, 2.2)})
				else:
					# Purge air cleanly!
					var purge_rate := 27.0 * pressure_factor
					_air_remaining = maxf(0.0, _air_remaining - delta * purge_rate)
					_fluid_clarity = clampf(1.0 - (_air_remaining / maxf(1.0, _air_total)), 0.0, 1.0)
					# Advance bubbles down the clear hose into the catch jar
					for i in range(_bubbles.size() - 1, -1, -1):
						var b: Dictionary = _bubbles[i]
						b["t"] = float(b["t"]) + delta * 0.72 * pressure_factor
						if float(b["t"]) >= 1.0:
							if _air_remaining > 8.0:
								b["t"] = randf_range(0.01, 0.10)
								b["r"] = randf_range(2.8, 5.8)
								b["offset"] = randf_range(-2.4, 2.4)
							else:
								_bubbles.remove_at(i)
					if _air_remaining <= 0.5:
						_bubbles.clear()
						_set_feedback("Clear fluid! Release the bleed nipple to seal the line!", Color(0.40, 0.98, 0.55))
					elif _pressure < PRESSURE_SUCKBACK_LIMIT + 14.0:
						_set_feedback("Pressure dropping (%d PSI) — RELEASE nipple now!" % int(_pressure), Color(1.0, 0.80, 0.30))
			else:
				# Pressure dropped too low while nipple still open -> AIR SUCK-BACK!
				_pressure = maxf(0.0, _pressure - delta * 8.0)
				_hose_flow_phase -= delta * 1.1
				for b in _bubbles:
					b["t"] = maxf(0.04, float(b["t"]) - delta * 0.25)
				if _suckback_cd <= 0.0:
					misses += 1
					_air_remaining = minf(_air_total, _air_remaining + 16.0)
					_suckback_cd = 1.25
					Global.play_sound("error", 0.06, 1.10)
					_trigger_flash(Color(1.0, 0.32, 0.22), 0.60)
					_trigger_shake(6.0, 0.20)
					_bubbles.append({"t": 0.92, "r": 5.5, "offset": randf_range(-2.0, 2.0)})
					_set_feedback("AIR SUCK-BACK! Release the nipple before pressure drops below 14 PSI! (+1 Miss)", Color(1.0, 0.40, 0.35))
		else:
			# Nipple closed: slight natural leak-down only if air remains
			var decay := 2.4 if _air_remaining > 0.5 else 0.8
			_pressure = maxf(0.0, _pressure - delta * decay)

	elif stage == 2 and not finished:
		if _holding_test_pedal:
			_pedal_depress = minf(1.0, _pedal_depress + delta * 5.0)
			_pressure = minf(90.0, _pressure + delta * 130.0)
			if _pressure >= 82.0:
				_firm_hold_progress += delta
				var pct := int(round(clampf((_firm_hold_progress / FIRM_HOLD_TARGET) * 100.0, 0.0, 100.0)))
				_set_feedback("Rock-solid pedal! Verifying hydraulic seal... %d%%" % pct, Color(0.42, 0.96, 0.56))
				if _firm_hold_progress >= FIRM_HOLD_TARGET:
					_complete_minigame()
		else:
			_pedal_depress = maxf(0.0, _pedal_depress - delta * 4.5)
			_pressure = maxf(0.0, _pressure - delta * 95.0)
			_firm_hold_progress = maxf(0.0, _firm_hold_progress - delta * 1.5)

	if is_instance_valid(_arena):
		_arena.queue_redraw()

func _complete_minigame() -> void:
	if finished:
		return
	finished = true
	_nipple_open = false
	_topping_up = false
	_holding_test_pedal = false
	Global.play_sound("repair", 0.03, 1.05)
	_trigger_flash(Color(0.32, 0.98, 0.52), 0.72)
	var summary := "Perfect Bleed! Firm pedal & zero air." if misses == 0 else "Brake service complete (%d mistake%s)." % [misses, "" if misses == 1 else "s"]
	_set_feedback(summary, Color(0.45, 1.0, 0.60))
	if is_instance_valid(_cancel_btn):
		_cancel_btn.disabled = true
	await get_tree().create_timer(0.85).timeout
	completed.emit(misses)
	queue_free()

func _on_cancel() -> void:
	if finished:
		return
	cancelled.emit()
	queue_free()

# ------------------------------------------------------------------------------
# Clear Bleed Hose Curve Helper (cubic bezier from nipple -> catch jar)
# ------------------------------------------------------------------------------
func _hose_point(t: float) -> Vector2:
	var p0 := NIPPLE_POS + Vector2(14, -4)
	var p1 := Vector2(468, 72)
	var p2 := Vector2(582, 114)
	var p3 := Vector2(CATCH_JAR_RECT.position.x + CATCH_JAR_RECT.size.x * 0.5, CATCH_JAR_RECT.position.y + CATCH_JAR_RECT.size.y - 16.0)
	var u := 1.0 - t
	return (u * u * u) * p0 + (3.0 * u * u * t) * p1 + (3.0 * u * t * t) * p2 + (t * t * t) * p3

func _hose_normal(t: float) -> Vector2:
	var a := _hose_point(clampf(t - 0.01, 0.0, 1.0))
	var b := _hose_point(clampf(t + 0.01, 0.0, 1.0))
	var tangent := (b - a).normalized()
	return Vector2(-tangent.y, tangent.x)

# ------------------------------------------------------------------------------
# Procedural 2D Drawing
# ------------------------------------------------------------------------------
func _draw_arena() -> void:
	var font := ThemeDB.fallback_font
	var shake_off := Vector2.ZERO
	if _shake_timer > 0.0:
		shake_off = Vector2(randf_range(-_shake_strength, _shake_strength), randf_range(-_shake_strength, _shake_strength))

	# Workbench background
	_arena.draw_rect(Rect2(Vector2.ZERO, ARENA_SIZE), Color(0.06, 0.08, 0.11))
	# Subtle blueprint grid
	for gx in range(0, int(ARENA_SIZE.x), 34):
		_arena.draw_line(Vector2(gx, 0), Vector2(gx, ARENA_SIZE.y), Color(0.11, 0.15, 0.21, 0.55), 1.0)
	for gy in range(0, int(ARENA_SIZE.y), 34):
		_arena.draw_line(Vector2(0, gy), Vector2(ARENA_SIZE.x, gy), Color(0.11, 0.15, 0.21, 0.55), 1.0)

	_draw_hydraulic_lines(shake_off)
	_draw_reservoir(shake_off, font)
	_draw_pedal(shake_off, font)
	_draw_pressure_gauge(shake_off, font)
	_draw_caliper_and_rotor(shake_off, font)
	_draw_bleed_hose_and_jar(shake_off, font)
	_draw_hud_badges(font)

	# Sparks
	for sp in _sparks:
		var a := clampf(float(sp["life"]) / float(sp["max_life"]), 0.0, 1.0)
		var c: Color = sp["color"]
		c.a = a
		_arena.draw_circle((sp["pos"] as Vector2) + shake_off, 2.5 + a * 2.0, c)

	# Border & flash overlay
	_arena.draw_rect(Rect2(Vector2.ZERO, ARENA_SIZE), Color(0.24, 0.32, 0.42), false, 2.0)
	if _flash_alpha > 0.0:
		var fc := _flash_color
		fc.a = _flash_alpha * 0.32
		_arena.draw_rect(Rect2(Vector2.ZERO, ARENA_SIZE), fc)

func _draw_hydraulic_lines(off: Vector2) -> void:
	# Hard steel brake line from master cylinder -> caliper
	var mc_out := Vector2(RESERVOIR_RECT.position.x + RESERVOIR_RECT.size.x * 0.5, RESERVOIR_RECT.position.y + RESERVOIR_RECT.size.y + 18.0) + off
	var bend := Vector2(mc_out.x, 168.0) + off
	var flex_start := Vector2(204.0, 168.0) + off
	var flex_end := Vector2(294.0, 168.0) + off

	_arena.draw_line(mc_out, bend, Color(0.55, 0.60, 0.68), 5.0)
	_arena.draw_line(bend, flex_start, Color(0.55, 0.60, 0.68), 5.0)
	# Highlighted pressure pulse along hard line
	if _pressure > 15.0:
		var p_col := Color(0.95, 0.72, 0.22, clampf(_pressure / 100.0, 0.2, 0.85))
		_arena.draw_line(mc_out, bend, p_col, 2.2)
		_arena.draw_line(bend, flex_start, p_col, 2.2)

	# Flex hose / control arm link segment (swapped in Stage 0)
	var old_col := Color(0.26, 0.22, 0.20)
	var new_col := Color(0.76, 0.84, 0.92)
	var seg_col := new_col if _part_swapped else old_col
	_arena.draw_line(flex_start, flex_end, seg_col, 9.0)
	if not _part_swapped:
		# Cracks / corrosion marks on worn line
		_arena.draw_line(flex_start + Vector2(22, -4), flex_start + Vector2(30, 5), Color(0.72, 0.32, 0.16), 2.0)
		_arena.draw_line(flex_start + Vector2(54, -5), flex_start + Vector2(62, 4), Color(0.72, 0.32, 0.16), 2.0)
	else:
		# Braided stainless sheen
		for k in range(5):
			var px := lerpf(flex_start.x + 8.0, flex_end.x - 8.0, float(k) / 4.0)
			_arena.draw_line(Vector2(px - 3, flex_start.y - 3), Vector2(px + 3, flex_start.y + 3), Color(0.95, 0.98, 1.0, 0.7), 1.5)

	# Stage 0 highlight box on part to swap
	if stage == 0 and _s0_substep == 1:
		var pulse := 0.55 + 0.45 * sin(_anim_time * 6.5)
		var r := Rect2(STAGE1_PART_RECT.position + off, STAGE1_PART_RECT.size)
		_arena.draw_rect(r, Color(0.25, 0.88, 1.0, 0.16 * pulse))
		_arena.draw_rect(r, Color(0.35, 0.92, 1.0, 0.85 * pulse), false, 2.0)
		_arena.draw_string(ThemeDB.fallback_font, r.position + Vector2(8, -6), "CLICK TO SWAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.45, 0.95, 1.0))

func _draw_reservoir(off: Vector2, font: Font) -> void:
	var r := Rect2(RESERVOIR_RECT.position + off, RESERVOIR_RECT.size)
	# Cap
	_arena.draw_rect(Rect2(r.position + Vector2(18, -12), Vector2(38, 12)), Color(0.18, 0.20, 0.25))
	# Translucent bottle
	_arena.draw_rect(r, Color(0.16, 0.19, 0.24, 0.92))
	# Fluid fill
	var fill_frac := clampf(_reservoir_level / RESERVOIR_MAX, 0.0, 1.0)
	var fill_h := r.size.y * fill_frac
	var fluid_col := Color(0.92, 0.72, 0.20, 0.92) if _reservoir_level >= RESERVOIR_MIN_SAFE else Color(0.95, 0.30, 0.22, 0.95)
	if fill_h > 1.0:
		_arena.draw_rect(Rect2(r.position.x + 3, r.position.y + r.size.y - fill_h, r.size.x - 6, fill_h - 2), fluid_col)

	# Pouring stream when topping up
	if _topping_up:
		var stream_x := r.position.x + r.size.x * 0.5
		_arena.draw_line(Vector2(stream_x, r.position.y - 18), Vector2(stream_x, r.position.y + r.size.y - fill_h), Color(1.0, 0.86, 0.32, 0.92), 4.0)

	# MIN and MAX lines
	var min_y := r.position.y + r.size.y * (1.0 - RESERVOIR_MIN_SAFE / RESERVOIR_MAX)
	var max_y := r.position.y + r.size.y * 0.08
	_arena.draw_line(Vector2(r.position.x + 2, min_y), Vector2(r.position.x + r.size.x - 2, min_y), Color(1.0, 0.30, 0.25), 2.0)
	_arena.draw_line(Vector2(r.position.x + 2, max_y), Vector2(r.position.x + r.size.x - 2, max_y), Color(0.35, 0.90, 0.48), 1.5)
	_arena.draw_string(font, Vector2(r.position.x + r.size.x + 5, min_y + 4), "MIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.38, 0.32))
	_arena.draw_string(font, Vector2(r.position.x + r.size.x + 5, max_y + 4), "MAX", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.45, 0.92, 0.55))

	# Warning pulse if low
	var border_col := Color(0.48, 0.56, 0.68)
	if stage == 1 and _reservoir_level < RESERVOIR_MIN_SAFE + 12.0:
		var blink := 0.5 + 0.5 * sin(_anim_time * 10.0)
		border_col = Color(1.0, 0.30, 0.22, 0.55 + 0.45 * blink)
	_arena.draw_rect(r, border_col, false, 2.0)
	# Master cylinder body underneath
	_arena.draw_rect(Rect2(r.position + Vector2(10, r.size.y), Vector2(54, 18)), Color(0.42, 0.46, 0.52))
	_arena.draw_string(font, Vector2(r.position.x - 6, r.position.y - 16), "DOT4 RESERVOIR", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.84, 0.90, 0.96))

func _draw_pedal(off: Vector2, font: Font) -> void:
	var r := Rect2(PEDAL_RECT.position + off, PEDAL_RECT.size)
	_arena.draw_rect(r, Color(0.10, 0.13, 0.18, 0.92))
	var active_border := Color(0.45, 0.85, 1.0) if (stage == 1 or stage == 2) else Color(0.28, 0.34, 0.42)
	_arena.draw_rect(r, active_border, false, 1.8)

	# Pedal lever arm & rubber pad
	var pivot := r.position + Vector2(50, 18)
	var pad_center := pivot + Vector2(-8 + _pedal_depress * 24.0, 62 + _pedal_depress * 10.0)
	_arena.draw_line(pivot, pad_center, Color(0.62, 0.66, 0.72), 6.0)
	_arena.draw_circle(pivot, 5.0, Color(0.42, 0.46, 0.52))
	var pad_rect := Rect2(pad_center - Vector2(22, 13), Vector2(44, 26))
	_arena.draw_rect(pad_rect, Color(0.20, 0.22, 0.26))
	_arena.draw_rect(pad_rect, Color(0.85, 0.34, 0.28) if _pedal_depress > 0.2 else Color(0.55, 0.60, 0.68), false, 2.0)
	for g in range(3):
		var gy := pad_rect.position.y + 6 + g * 7
		_arena.draw_line(Vector2(pad_rect.position.x + 6, gy), Vector2(pad_rect.position.x + pad_rect.size.x - 6, gy), Color(0.38, 0.42, 0.48), 2.0)

	var lbl := "HOLD PEDAL" if stage == 2 else "BRAKE PEDAL"
	_arena.draw_string(font, r.position + Vector2(10, r.size.y - 8), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.85, 0.90, 0.96))

func _draw_pressure_gauge(off: Vector2, font: Font) -> void:
	var c := GAUGE_CENTER + off
	_arena.draw_circle(c, GAUGE_RADIUS, Color(0.09, 0.11, 0.15))
	_arena.draw_arc(c, GAUGE_RADIUS, 0.0, TAU, 36, Color(0.42, 0.48, 0.58), 2.5)

	# Danger red zone (0..14 PSI)
	var a_start := deg_to_rad(145.0)
	var a_span := deg_to_rad(250.0)
	_arena.draw_arc(c, GAUGE_RADIUS - 6.0, a_start, a_start + a_span * (PRESSURE_SUCKBACK_LIMIT / 100.0), 16, Color(0.95, 0.26, 0.22), 5.0)
	# Green bleed zone (52..92 PSI)
	_arena.draw_arc(c, GAUGE_RADIUS - 6.0, a_start + a_span * (PRESSURE_GREEN_MIN / 100.0), a_start + a_span * (PRESSURE_GREEN_MAX / 100.0), 20, Color(0.28, 0.90, 0.46), 5.0)

	# Needle
	var p_frac := clampf(_pressure / 100.0, 0.0, 1.0)
	var needle_ang := a_start + a_span * p_frac
	var tip := c + Vector2(cos(needle_ang), sin(needle_ang)) * (GAUGE_RADIUS - 10.0)
	_arena.draw_line(c, tip, Color(1.0, 0.84, 0.30), 2.6)
	_arena.draw_circle(c, 4.5, Color(0.85, 0.88, 0.92))

	_arena.draw_string(font, c + Vector2(-24, 24), "%d PSI" % int(round(_pressure)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	_arena.draw_string(font, c + Vector2(-34, -GAUGE_RADIUS - 8), "LINE PRESSURE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.74, 0.82, 0.92))

func _draw_caliper_and_rotor(off: Vector2, font: Font) -> void:
	var c := CALIPER_CENTER + off
	# Ventilated brake rotor disc
	_arena.draw_circle(c, 84.0, Color(0.36, 0.39, 0.44))
	_arena.draw_arc(c, 84.0, 0.0, TAU, 48, Color(0.56, 0.60, 0.66), 2.5)
	_arena.draw_arc(c, 64.0, 0.0, TAU, 36, Color(0.28, 0.31, 0.36), 1.5)
	_arena.draw_circle(c, 32.0, Color(0.22, 0.25, 0.30))
	# Lug studs
	for k in range(5):
		var a := float(k) * (TAU / 5.0)
		_arena.draw_circle(c + Vector2(cos(a), sin(a)) * 20.0, 3.8, Color(0.68, 0.72, 0.78))

	# Brake caliper housing (clamps visually on Stage 2 pedal hold)
	var clamp_shift := -3.0 * _pedal_depress if stage == 2 else 0.0
	var cal_rect := Rect2(c + Vector2(-38 + clamp_shift, -64), Vector2(92, 128))
	var cal_col := Color(0.76, 0.20, 0.18) if _part_swapped else Color(0.44, 0.34, 0.30)
	_arena.draw_rect(cal_rect, cal_col)
	_arena.draw_rect(cal_rect, Color(0.92, 0.44, 0.36) if _part_swapped else Color(0.58, 0.48, 0.42), false, 2.2)
	_arena.draw_string(font, cal_rect.position + Vector2(12, 68), "CALIPER", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.96, 0.94, 0.92))

	# Stage 0 mounting bolts
	for i in range(2):
		var bp: Vector2 = STAGE1_BOLT_POSITIONS[i] + off
		var removed := _bolt_removed[i] and not _bolt_torqued[i]
		var bolt_col := Color(0.32, 0.92, 0.48) if _bolt_torqued[i] else (Color(0.58, 0.32, 0.16) if _bolt_rusty[i] else Color(0.76, 0.80, 0.86))
		if removed:
			_arena.draw_circle(bp, 10.0, Color(0.12, 0.14, 0.18))
			_arena.draw_arc(bp, 10.0, 0.0, TAU, 18, Color(0.38, 0.44, 0.52), 1.5)
		else:
			_arena.draw_circle(bp, 11.0, bolt_col)
			_arena.draw_circle(bp, 5.5, Color(0.16, 0.18, 0.22))
		# Pulse ring when interactive in Stage 0
		var active_unbolt := (stage == 0 and _s0_substep == 0 and not _bolt_removed[i])
		var active_torque := (stage == 0 and _s0_substep == 2 and not _bolt_torqued[i])
		if active_unbolt or active_torque:
			var pulse := 0.5 + 0.5 * sin(_anim_time * 7.0)
			var ring_col := Color(1.0, 0.82, 0.28, 0.9 * pulse) if active_unbolt else Color(0.35, 0.96, 0.52, 0.9 * pulse)
			_arena.draw_arc(bp, 16.0 + pulse * 3.0, 0.0, TAU, 24, ring_col, 2.2)

	# Bleed nipple + 8mm wrench indicator
	var np := NIPPLE_POS + off
	var nip_col := Color(0.35, 0.95, 0.55) if _nipple_open else Color(0.84, 0.72, 0.32)
	_arena.draw_circle(np, 10.0, nip_col)
	_arena.draw_circle(np, 4.5, Color(0.12, 0.14, 0.18))
	# Spanner handle rotated when open
	var wrench_ang := -0.95 if _nipple_open else -0.35
	var w_end := np + Vector2(cos(wrench_ang), sin(wrench_ang)) * 34.0
	_arena.draw_line(np, w_end, Color(0.82, 0.86, 0.92), 5.0)
	var state_txt := "OPEN" if _nipple_open else "CLOSED"
	var state_col := Color(0.40, 0.98, 0.55) if _nipple_open else Color(0.95, 0.82, 0.40)
	_arena.draw_string(font, np + Vector2(-24, -18), "NIPPLE: " + state_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, state_col)
	if stage == 1 and not _nipple_open and _pressure >= PRESSURE_GREEN_MIN:
		var pulse := 0.5 + 0.5 * sin(_anim_time * 8.0)
		_arena.draw_arc(np, 18.0 + pulse * 4.0, 0.0, TAU, 24, Color(0.38, 0.98, 0.55, 0.85 * pulse), 2.2)

func _draw_bleed_hose_and_jar(off: Vector2, font: Font) -> void:
	# Catch jar
	var jr := Rect2(CATCH_JAR_RECT.position + off, CATCH_JAR_RECT.size)
	_arena.draw_rect(jr, Color(0.14, 0.18, 0.22, 0.75))
	var old_fluid := Color(0.36, 0.24, 0.10, 0.92)
	var clean_fluid := Color(0.92, 0.76, 0.22, 0.92)
	var hose_fluid_col := old_fluid.lerp(clean_fluid, _fluid_clarity)

	var fill_h := jr.size.y * _catch_level
	_arena.draw_rect(Rect2(jr.position.x + 3, jr.position.y + jr.size.y - fill_h, jr.size.x - 6, fill_h - 2), old_fluid.lerp(clean_fluid, _fluid_clarity * 0.5))
	_arena.draw_rect(jr, Color(0.55, 0.65, 0.76), false, 2.0)
	_arena.draw_string(font, jr.position + Vector2(10, jr.size.y + 15), "CATCH JAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.76, 0.84, 0.92))

	# Clear PVC bleed hose (outer wall + fluid core + moving air bubbles)
	var pts := PackedVector2Array()
	var segs := 28
	for i in range(segs + 1):
		pts.append(_hose_point(float(i) / float(segs)) + off)

	_arena.draw_polyline(pts, Color(0.75, 0.86, 0.96, 0.42), 14.0, true)
	_arena.draw_polyline(pts, hose_fluid_col, 9.0, true)

	# Draw moving air bubbles inside the clear hose
	for b in _bubbles:
		var t := clampf(float(b["t"]), 0.02, 0.98)
		var bp := _hose_point(t) + _hose_normal(t) * float(b["offset"]) + off
		var br := float(b["r"])
		_arena.draw_circle(bp, br, Color(0.90, 0.97, 1.0, 0.88))
		_arena.draw_circle(bp + Vector2(-1.2, -1.2), br * 0.38, Color(1.0, 1.0, 1.0, 0.95))

	# Glass highlight along hose
	_arena.draw_polyline(pts, Color(1.0, 1.0, 1.0, 0.24), 2.0, true)
	_arena.draw_string(font, Vector2(466, 62) + off, "CLEAR BLEED HOSE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.75, 0.90, 1.0))

func _draw_hud_badges(font: Font) -> void:
	var purged_pct := int(round(clampf((1.0 - (_air_remaining / maxf(1.0, _air_total))) * 100.0, 0.0, 100.0)))
	var badge_rect := Rect2(Vector2(ARENA_SIZE.x - 196, 12), Vector2(184, 52))
	_arena.draw_rect(badge_rect, Color(0.08, 0.11, 0.16, 0.92))
	_arena.draw_rect(badge_rect, Color(0.32, 0.44, 0.58), false, 1.5)
	_arena.draw_string(font, badge_rect.position + Vector2(10, 20), "Air Purged: %d%%" % purged_pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.45, 0.95, 0.62) if purged_pct >= 100 else Color(0.95, 0.84, 0.38))
	var bar_bg := Rect2(badge_rect.position + Vector2(10, 30), Vector2(164, 12))
	_arena.draw_rect(bar_bg, Color(0.16, 0.20, 0.26))
	_arena.draw_rect(Rect2(bar_bg.position, Vector2(bar_bg.size.x * (float(purged_pct) / 100.0), bar_bg.size.y)), Color(0.32, 0.90, 0.52))

	if misses > 0:
		_arena.draw_string(font, Vector2(14, 20), "Mistakes: %d" % misses, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.46, 0.40))
