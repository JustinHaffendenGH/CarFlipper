extends Control

signal completed(fluid_name: String, new_level: float, new_cleanliness: float, money_spent: float, perfect: bool)
signal cancelled()
signal raise_lift_requested()

const FLUID_COLORS := {
	"engine_oil": Color(0.88, 0.56, 0.14),
	"coolant": Color(0.18, 0.86, 0.72),
	"brake_fluid": Color(0.92, 0.82, 0.28),
	"washer_fluid": Color(0.24, 0.62, 0.98),
}

# Fluids that must be drained from underneath the car on the lift (just like real life)
const LIFT_REQUIRED_TO_DRAIN := ["engine_oil", "coolant", "brake_fluid"]

const TARGET_MIN := 0.85
const TARGET_MAX := 1.05
const OVERFILL_LINE := 1.10

# Cap twisting constants (in radians)
const CAP_TURNS_REQUIRED := 2.6 * PI # ~1.3 full turns to unscrew / tighten

# Brake bleed constants (used when fluid_name == "brake_fluid")
const BLEED_PRESSURE_SUCKBACK := 14.0
const BLEED_PRESSURE_GREEN_MIN := 52.0
const BLEED_PRESSURE_GREEN_MAX := 92.0
const BLEED_RESERVOIR_MIN_SAFE := 18.0
const BLEED_RESERVOIR_MAX := 100.0

var fluid_name: String = ""
var is_brake_fluid: bool = false
var display_name: String = ""
var level: float = 0.5
var cleanliness: float = 1.0
var cost_per_unit: float = 10.0
var money_spent: float = 0.0
var lift_raised: bool = false
var hood_open: bool = true

# Normal fluids: 0 = unscrew cap, 1 = drain/pour, 2 = screw cap back on
# Brake fluid:   0 = unscrew cap, 1 = bleed brakes, 2 = top up DOT4, 3 = screw cap back on
var stage: int = 0
var finished: bool = false
var ever_overfilled: bool = false
var bleed_mistakes: int = 0

# Brake bleed state
var _bleed_reservoir_pct: float = 72.0
var _bleed_pressure: float = 0.0
var _bleed_pedal_depress: float = 0.0
var _bleed_nipple_open: bool = false
var _bleed_topping_up: bool = false
var _bleed_air_total: float = 100.0
var _bleed_air_remaining: float = 100.0
var _bleed_catch_level: float = 0.14
var _bleed_fluid_clarity: float = 0.0
var _bleed_bubbles: Array[Dictionary] = []
var _bleed_suckback_cd: float = 0.0
var _bleed_dry_cd: float = 0.0
var _bleed_shake: float = 0.0
var _bleed_anim_time: float = 0.0

# Cap twist state
var _cap_tightness: float = 1.0 # 1.0 = fully screwed on, 0.0 = unscrewed
var _cap_angle: float = 0.0
var _cap_dragging: bool = false
var _last_cap_drag_angle: float = 0.0
var _ratchet_accum: float = 0.0

var _pour_held: bool = false
var _drain_held: bool = false
var _pour_velocity: float = 0.0
var _wave_phase: float = 0.0
var _sound_cooldown: float = 0.0
var _spill_flash: float = 0.0
var _cap_flash: float = 0.0

var stepper_badges: Array = []
var chamber: Control
var status_label: Label
var cap_action_btn: Button
var lift_btn: Button
var drain_btn: Button
var pour_btn: Button
var bleed_row: HBoxContainer
var bleed_pump_btn: Button
var bleed_nipple_btn: Button
var bleed_topup_btn: Button
var feedback_label: Label
var cancel_btn: Button

func setup(f_name: String, disp_name: String, cur_level: float, cur_cleanliness: float, cost_unit: float, options: Dictionary = {}) -> void:
	fluid_name = f_name
	is_brake_fluid = (f_name == "brake_fluid")
	display_name = disp_name
	level = clampf(cur_level, 0.0, 1.40)
	cleanliness = clampf(cur_cleanliness, 0.0, 1.0)
	cost_per_unit = cost_unit
	lift_raised = bool(options.get("lift_raised", false))
	hood_open = bool(options.get("hood_open", true))
	if is_brake_fluid:
		_bleed_reservoir_pct = clampf(cur_level * 90.0, 28.0, 96.0)
		_bleed_fluid_clarity = clampf(cur_cleanliness, 0.0, 1.0)
		_bleed_air_total = 100.0 if cur_cleanliness < 0.8 else 55.0
		_bleed_air_remaining = _bleed_air_total
		_seed_bleed_bubbles()

func _seed_bleed_bubbles() -> void:
	_bleed_bubbles.clear()
	var count := 8 if _bleed_air_total >= 90.0 else 5
	for i in range(count):
		_bleed_bubbles.append({
			"t": 0.08 + float(i) * (0.82 / float(count)),
			"r": randf_range(2.8, 5.4),
			"offset": randf_range(-2.2, 2.2),
		})

func _tank_stage() -> int:
	return 2 if is_brake_fluid else 1

func _cap_on_stage() -> int:
	return 3 if is_brake_fluid else 2

func _requires_lift_to_drain() -> bool:
	return fluid_name in LIFT_REQUIRED_TO_DRAIN

func _can_drain_here() -> bool:
	if _requires_lift_to_drain():
		return lift_raised
	return true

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
	panel.custom_minimum_size = Vector2(680, 560) if is_brake_fluid else Vector2(560, 520)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "🛢️ Service " + display_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color.GOLD)
	vbox.add_child(title)

	var stepper_hbox := HBoxContainer.new()
	stepper_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	stepper_hbox.add_theme_constant_override("separation", 10)
	vbox.add_child(stepper_hbox)

	var step_names := ["1. Unscrew Cap", "2. Bleed Brakes", "3. Top Up DOT4", "4. Screw Cap On"] if is_brake_fluid else ["1. Unscrew Cap", "2. Drain / Pour", "3. Screw Cap On"]
	stepper_badges.clear()
	for i in range(step_names.size()):
		var badge := PanelContainer.new()
		var bm := MarginContainer.new()
		bm.add_theme_constant_override("margin_left", 12)
		bm.add_theme_constant_override("margin_right", 12)
		bm.add_theme_constant_override("margin_top", 4)
		bm.add_theme_constant_override("margin_bottom", 4)
		badge.add_child(bm)
		var lbl := Label.new()
		lbl.text = step_names[i]
		lbl.add_theme_font_size_override("font_size", 14)
		bm.add_child(lbl)
		stepper_hbox.add_child(badge)
		stepper_badges.append({"panel": badge, "label": lbl})

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 15)
	vbox.add_child(status_label)

	chamber = Control.new()
	chamber.custom_minimum_size = Vector2(620, 270) if is_brake_fluid else Vector2(480, 240)
	chamber.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chamber.mouse_filter = Control.MOUSE_FILTER_STOP
	chamber.draw.connect(_draw_chamber)
	chamber.gui_input.connect(_on_chamber_input)
	vbox.add_child(chamber)

	var cap_row := HBoxContainer.new()
	cap_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cap_row.add_theme_constant_override("separation", 10)
	vbox.add_child(cap_row)

	cap_action_btn = Button.new()
	cap_action_btn.custom_minimum_size = Vector2(240, 36)
	cap_action_btn.pressed.connect(_on_cap_action_pressed)
	cap_row.add_child(cap_action_btn)

	lift_btn = Button.new()
	lift_btn.text = "🔼 Go Raise Lift"
	lift_btn.custom_minimum_size = Vector2(160, 36)
	lift_btn.modulate = Color(1.0, 0.78, 0.35)
	lift_btn.pressed.connect(_on_raise_lift_pressed)
	cap_row.add_child(lift_btn)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_row)

	drain_btn = Button.new()
	drain_btn.text = "⬇ Hold to Drain"
	drain_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drain_btn.custom_minimum_size = Vector2(0, 44)
	drain_btn.button_down.connect(func():
		if _can_drain_here():
			_drain_held = true
	)
	drain_btn.button_up.connect(func(): _drain_held = false)
	btn_row.add_child(drain_btn)

	pour_btn = Button.new()
	pour_btn.text = "⬆ Hold to Pour (Space)"
	pour_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pour_btn.custom_minimum_size = Vector2(0, 44)
	pour_btn.button_down.connect(func(): _pour_held = true)
	pour_btn.button_up.connect(func(): _pour_held = false)
	btn_row.add_child(pour_btn)

	bleed_row = HBoxContainer.new()
	bleed_row.add_theme_constant_override("separation", 10)
	bleed_row.visible = false
	vbox.add_child(bleed_row)

	bleed_pump_btn = Button.new()
	bleed_pump_btn.text = "🦶 Pump Pedal [Space]"
	bleed_pump_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bleed_pump_btn.custom_minimum_size = Vector2(0, 44)
	bleed_pump_btn.focus_mode = Control.FOCUS_NONE
	bleed_pump_btn.pressed.connect(_on_bleed_pump_pressed)
	bleed_row.add_child(bleed_pump_btn)

	bleed_nipple_btn = Button.new()
	bleed_nipple_btn.text = "🔧 Hold: Crack Nipple [E]"
	bleed_nipple_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bleed_nipple_btn.custom_minimum_size = Vector2(0, 44)
	bleed_nipple_btn.focus_mode = Control.FOCUS_NONE
	bleed_nipple_btn.button_down.connect(_on_bleed_nipple_down)
	bleed_nipple_btn.button_up.connect(_on_bleed_nipple_up)
	bleed_row.add_child(bleed_nipple_btn)

	bleed_topup_btn = Button.new()
	bleed_topup_btn.text = "🫗 Hold: Top Up DOT4 [R]"
	bleed_topup_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bleed_topup_btn.custom_minimum_size = Vector2(0, 44)
	bleed_topup_btn.focus_mode = Control.FOCUS_NONE
	bleed_topup_btn.button_down.connect(func(): _bleed_topping_up = true)
	bleed_topup_btn.button_up.connect(func(): _bleed_topping_up = false)
	bleed_row.add_child(bleed_topup_btn)

	feedback_label = Label.new()
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.add_theme_font_size_override("font_size", 16)
	feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	feedback_label.text = "Drag the cap COUNTER-CLOCKWISE (↺) to unscrew it!"
	feedback_label.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
	vbox.add_child(feedback_label)

	cancel_btn = Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.pressed.connect(_on_cancel_pressed)
	vbox.add_child(cancel_btn)

	_update_stepper()
	_update_controls()

func _update_stepper() -> void:
	for i in range(stepper_badges.size()):
		var b: Dictionary = stepper_badges[i]
		var bp: PanelContainer = b["panel"]
		var bl: Label = b["label"]
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(6)
		sb.set_border_width_all(1)
		if i < stage:
			sb.bg_color = Color(0.12, 0.36, 0.20)
			sb.border_color = Color(0.32, 0.85, 0.45)
			bl.add_theme_color_override("font_color", Color(0.65, 1.0, 0.72))
		elif i == stage:
			sb.bg_color = Color(0.16, 0.32, 0.52)
			sb.border_color = Color(0.42, 0.78, 1.0)
			bl.add_theme_color_override("font_color", Color.WHITE)
		else:
			sb.bg_color = Color(0.11, 0.13, 0.17)
			sb.border_color = Color(0.24, 0.28, 0.35)
			bl.add_theme_color_override("font_color", Color(0.55, 0.60, 0.68))
		bp.add_theme_stylebox_override("panel", sb)

func _is_level_and_quality_ok() -> bool:
	return cleanliness >= 0.8 and level >= TARGET_MIN and level <= TARGET_MAX

func _needs_drain() -> bool:
	return cleanliness < 0.8 or level > TARGET_MAX

func _get_cap_center(s: Vector2) -> Vector2:
	# When open in tank stage, cap rests off to the side of the neck; otherwise centered on top
	if stage == _tank_stage():
		return Vector2(s.x * 0.5 - 148.0, 52.0)
	return Vector2(s.x * 0.5, 42.0)

func _get_tank_rect(s: Vector2) -> Rect2:
	return Rect2(Vector2(s.x * 0.5 - 88.0, 68.0), Vector2(176.0, s.y - 84.0))

func _is_bleed_stage() -> bool:
	return is_brake_fluid and stage == 1

func _update_controls() -> void:
	if _is_bleed_stage():
		var purged_pct := int(round(clampf((1.0 - (_bleed_air_remaining / maxf(1.0, _bleed_air_total))) * 100.0, 0.0, 100.0)))
		status_label.text = "Pressure: %d PSI  |  Reservoir: %d%%  |  Air Purged: %d%%  |  Cost: £%.2f" % [
			int(round(_bleed_pressure)),
			int(round(_bleed_reservoir_pct)),
			purged_pct,
			money_spent
		]
		if _bleed_reservoir_pct < BLEED_RESERVOIR_MIN_SAFE:
			status_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.35))
		elif purged_pct >= 100:
			status_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.58))
		else:
			status_label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.98))

		var lift_blocked := not lift_raised
		lift_btn.visible = lift_blocked
		drain_btn.get_parent().visible = false
		bleed_row.visible = true
		bleed_pump_btn.disabled = false
		bleed_topup_btn.disabled = false
		bleed_nipple_btn.disabled = lift_blocked
		bleed_nipple_btn.text = "🔒 Raise Lift to Bleed" if lift_blocked else "🔧 Hold: Crack Nipple [E]"
		if _bleed_air_remaining <= 0.5 and not _bleed_nipple_open:
			cap_action_btn.visible = true
			cap_action_btn.text = "Continue to Top Up DOT4 →"
			cap_action_btn.modulate = Color(0.48, 1.0, 0.60)
		else:
			cap_action_btn.visible = false
		return

	drain_btn.get_parent().visible = true
	bleed_row.visible = false

	var clean_txt := "CLEAN ✓" if cleanliness >= 0.8 else ("DIRTY!" if cleanliness < 0.5 else "DEGRADED")
	status_label.text = "Level: %d%%  |  Quality: %s  |  Cost: £%.2f" % [int(round(level * 100.0)), clean_txt, money_spent]
	if cleanliness < 0.5:
		status_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.42))
	elif _is_level_and_quality_ok():
		status_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.58))
	else:
		status_label.add_theme_color_override("font_color", Color(0.85, 0.90, 0.96))

	var lift_blocked := _requires_lift_to_drain() and not lift_raised
	lift_btn.visible = lift_blocked and _needs_drain()

	if stage == 0:
		cap_action_btn.visible = false
		drain_btn.disabled = true
		pour_btn.disabled = true
		drain_btn.text = "⬇ Hold to Drain"
	elif stage == _tank_stage():
		drain_btn.disabled = lift_blocked
		if lift_blocked:
			drain_btn.text = "🔒 Raise Lift to Drain"
		else:
			drain_btn.text = "⬇ Hold to Drain"
		pour_btn.disabled = false

		if _is_level_and_quality_ok():
			cap_action_btn.visible = true
			cap_action_btn.text = "Cap Back On (Screw Tight →)"
			cap_action_btn.modulate = Color(0.48, 1.0, 0.60)
		else:
			cap_action_btn.visible = false
	else: # stage == _cap_on_stage()
		cap_action_btn.visible = false
		drain_btn.disabled = true
		pour_btn.disabled = true
		drain_btn.text = "⬇ Hold to Drain"

func _on_cap_action_pressed() -> void:
	if finished:
		return
	if _is_bleed_stage() and _bleed_air_remaining <= 0.5 and not _bleed_nipple_open:
		_finish_bleed_stage()
	elif stage == _tank_stage() and _is_level_and_quality_ok():
		_enter_stage(_cap_on_stage())

func _on_bleed_pump_pressed() -> void:
	if finished or not _is_bleed_stage():
		return
	_bleed_pedal_depress = 1.0
	if _bleed_nipple_open:
		Global.play_sound("error", 0.06, 1.0)
		feedback_label.text = "Release the bleed nipple while pumping to build clean pressure!"
		feedback_label.add_theme_color_override("font_color", Color(1.0, 0.76, 0.30))
		return
	_bleed_pressure = clampf(_bleed_pressure + 23.0 + randf_range(-2.0, 3.0), 0.0, 100.0)
	Global.play_sound("part_clunk", 0.06, 0.85 + (_bleed_pressure / 100.0) * 0.25)
	if _bleed_pressure >= BLEED_PRESSURE_GREEN_MIN:
		feedback_label.text = "Good pressure (%d PSI)! Hold Crack Nipple [E] to bleed!" % int(round(_bleed_pressure))
		feedback_label.add_theme_color_override("font_color", Color(0.42, 0.98, 0.55))
	else:
		feedback_label.text = "Keep pumping! Build pressure into the green zone (52–92 PSI)."
		feedback_label.add_theme_color_override("font_color", Color(0.75, 0.90, 1.0))
	_update_controls()

func _on_bleed_nipple_down() -> void:
	if finished or not _is_bleed_stage():
		return
	if not lift_raised:
		feedback_label.text = "Raise the car on the 2-post lift first to crack the bleed nipple!"
		feedback_label.add_theme_color_override("font_color", Color(1.0, 0.68, 0.28))
		return
	_bleed_nipple_open = true
	Global.play_sound("ratchet", 0.06, 1.18)

func _on_bleed_nipple_up() -> void:
	if _bleed_nipple_open:
		_bleed_nipple_open = false
		Global.play_sound("ratchet", 0.06, 0.92)
		if _is_bleed_stage() and _bleed_air_remaining <= 0.5:
			_finish_bleed_stage()
		else:
			_update_controls()

func _finish_bleed_stage() -> void:
	cleanliness = 1.0
	level = clampf(_bleed_reservoir_pct / 95.0, 0.25, 1.02)
	Global.play_sound("chime", 0.04, 1.05)
	_enter_stage(_tank_stage())

func _on_raise_lift_pressed() -> void:
	if finished:
		return
	finished = true
	raise_lift_requested.emit()
	queue_free()

func _enter_stage(new_stage: int) -> void:
	stage = new_stage
	_pour_held = false
	_drain_held = false
	_bleed_nipple_open = false
	_bleed_topping_up = false
	_cap_dragging = false
	_ratchet_accum = 0.0
	_update_stepper()

	if _is_bleed_stage():
		_cap_tightness = 0.0
		_cap_flash = 0.65
		Global.play_sound("bolt_pop", 0.05, 1.05)
		if not lift_raised:
			feedback_label.text = "Raise the car on the lift to access the caliper bleed nipple!"
			feedback_label.add_theme_color_override("font_color", Color(1.0, 0.68, 0.28))
		else:
			feedback_label.text = "Pump Pedal [Space] to 52–92 PSI, then Hold Crack Nipple [E] to purge air & old fluid!"
			feedback_label.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
	elif stage == _tank_stage():
		_cap_tightness = 0.0
		_cap_flash = 0.7
		Global.play_sound("bolt_pop", 0.05, 1.05)
		if is_brake_fluid:
			feedback_label.text = "Brakes bled clean! Top up DOT4 into the green MIN–MAX band."
			feedback_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.58))
		elif _needs_drain() and _requires_lift_to_drain() and not lift_raised:
			feedback_label.text = "%s needs to be drained from underneath! Raise the car on the lift first." % display_name
			feedback_label.add_theme_color_override("font_color", Color(1.0, 0.68, 0.28))
		elif cleanliness < 0.8:
			feedback_label.text = "Fluid is dirty! Hold Drain to empty it."
			feedback_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.30))
		elif level > TARGET_MAX:
			feedback_label.text = "Too full! Drain back into the green band."
			feedback_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.30))
		else:
			feedback_label.text = "Hold Pour — release slightly early for momentum!"
			feedback_label.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
	elif stage == _cap_on_stage():
		_cap_tightness = 0.0
		_cap_flash = 0.65
		Global.play_sound("part_clunk", 0.05, 1.15)
		feedback_label.text = "Drag the cap CLOCKWISE (↻) to screw it tight!"
		feedback_label.add_theme_color_override("font_color", Color.GOLD)

	_update_controls()
	if is_instance_valid(chamber):
		chamber.queue_redraw()

func _finish_service() -> void:
	if finished:
		return
	finished = true
	_cap_tightness = 1.0
	_cap_flash = 1.0
	cancel_btn.disabled = true
	drain_btn.disabled = true
	pour_btn.disabled = true
	bleed_pump_btn.disabled = true
	bleed_nipple_btn.disabled = true
	bleed_topup_btn.disabled = true
	cap_action_btn.disabled = true
	Global.play_sound("plug_clip", 0.05, 1.08)
	Global.play_sound("chime", 0.03)
	var perfect := (not ever_overfilled) and (bleed_mistakes == 0)
	feedback_label.text = "CAP SEALED — PERFECT SERVICE!" if perfect else "Cap Sealed — Service Complete!"
	feedback_label.add_theme_color_override("font_color", Color.GOLD if perfect else Color(0.45, 1.0, 0.58))
	if is_instance_valid(chamber):
		chamber.queue_redraw()
	await get_tree().create_timer(0.55).timeout
	completed.emit(fluid_name, level, cleanliness, money_spent, perfect)
	queue_free()

func _on_chamber_input(event: InputEvent) -> void:
	if finished:
		return
	var s := chamber.size
	var cap_center := _get_cap_center(s)

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if stage == 0 or stage == _cap_on_stage():
				if mb.position.distance_to(cap_center) <= 46.0:
					_cap_dragging = true
					_ratchet_accum = 0.0
					var v := mb.position - cap_center
					_last_cap_drag_angle = atan2(v.y, v.x)
			elif stage == _tank_stage() and _is_level_and_quality_ok():
				if mb.position.distance_to(cap_center) <= 46.0:
					_enter_stage(_cap_on_stage())
		else:
			_cap_dragging = false
		chamber.queue_redraw()
	elif event is InputEventMouseMotion and _cap_dragging:
		var mm := event as InputEventMouseMotion
		var v := mm.position - cap_center
		if v.length() < 10.0:
			return
		var new_ang := atan2(v.y, v.x)
		var delta_ang := wrapf(new_ang - _last_cap_drag_angle, -PI, PI)
		_last_cap_drag_angle = new_ang

		if stage == 0 and delta_ang < -0.005:
			var turn := -delta_ang
			_cap_angle -= turn
			_cap_tightness = clampf(_cap_tightness - turn / CAP_TURNS_REQUIRED, 0.0, 1.0)
			_ratchet_accum += turn
			if _ratchet_accum >= 0.58:
				_ratchet_accum = 0.0
				Global.play_sound("ratchet", 0.08, lerpf(1.18, 0.86, _cap_tightness))
			if _cap_tightness <= 0.0:
				_enter_stage(1)
		elif stage == _cap_on_stage() and delta_ang > 0.005:
			var turn := delta_ang
			_cap_angle += turn
			_cap_tightness = clampf(_cap_tightness + turn / CAP_TURNS_REQUIRED, 0.0, 1.0)
			_ratchet_accum += turn
			if _ratchet_accum >= 0.58:
				_ratchet_accum = 0.0
				Global.play_sound("ratchet", 0.07, lerpf(0.88, 1.28, _cap_tightness))
			if _cap_tightness >= 1.0:
				_finish_service()
		chamber.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if finished or not (event is InputEventKey) or event.echo:
		return
	var ke := event as InputEventKey
	if _is_bleed_stage():
		if ke.keycode == KEY_SPACE and ke.pressed:
			get_viewport().set_input_as_handled()
			_on_bleed_pump_pressed()
		elif ke.keycode == KEY_E:
			get_viewport().set_input_as_handled()
			if ke.pressed:
				_on_bleed_nipple_down()
			else:
				_on_bleed_nipple_up()
		elif ke.keycode == KEY_R:
			get_viewport().set_input_as_handled()
			_bleed_topping_up = ke.pressed
	elif stage == _tank_stage() and ke.keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		_pour_held = ke.pressed

func _process(delta: float) -> void:
	_wave_phase += delta * 5.0
	_bleed_anim_time += delta
	if _sound_cooldown > 0.0:
		_sound_cooldown -= delta
	if _spill_flash > 0.0:
		_spill_flash = maxf(0.0, _spill_flash - delta * 2.2)
	if _cap_flash > 0.0:
		_cap_flash = maxf(0.0, _cap_flash - delta * 2.5)
	if _bleed_suckback_cd > 0.0:
		_bleed_suckback_cd = maxf(0.0, _bleed_suckback_cd - delta)
	if _bleed_dry_cd > 0.0:
		_bleed_dry_cd = maxf(0.0, _bleed_dry_cd - delta)
	if _bleed_shake > 0.0:
		_bleed_shake = maxf(0.0, _bleed_shake - delta)

	if finished:
		chamber.queue_redraw()
		return

	var changed := false
	if _is_bleed_stage():
		_bleed_pedal_depress = maxf(0.0, _bleed_pedal_depress - delta * 3.8)
		if _bleed_topping_up and _bleed_reservoir_pct < BLEED_RESERVOIR_MAX:
			var add_pct := delta * 42.0
			var step_cost := (add_pct / 100.0) * cost_per_unit
			if Global.player_money >= money_spent + step_cost:
				_bleed_reservoir_pct = minf(BLEED_RESERVOIR_MAX, _bleed_reservoir_pct + add_pct)
				money_spent += step_cost
				changed = true
				if _sound_cooldown <= 0.0:
					_sound_cooldown = 0.18
					Global.play_sound("fluid", 0.06, 1.12)
			else:
				_bleed_topping_up = false
				feedback_label.text = "Not enough money for more DOT4 fluid!"
				feedback_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.35))

		if _bleed_nipple_open and lift_raised:
			changed = true
			if _bleed_pressure > BLEED_PRESSURE_SUCKBACK:
				var pf := clampf((_bleed_pressure - BLEED_PRESSURE_SUCKBACK) / 60.0, 0.25, 1.25)
				_bleed_pressure = maxf(0.0, _bleed_pressure - delta * 38.0)
				_bleed_reservoir_pct = maxf(0.0, _bleed_reservoir_pct - delta * (11.5 * pf))
				_bleed_catch_level = minf(0.88, _bleed_catch_level + delta * 0.09 * pf)
				if _sound_cooldown <= 0.0:
					_sound_cooldown = 0.18
					Global.play_sound("fluid", 0.08, 0.88 + pf * 0.20)
				if _bleed_reservoir_pct < BLEED_RESERVOIR_MIN_SAFE:
					if _bleed_dry_cd <= 0.0:
						bleed_mistakes += 1
						_bleed_air_remaining = minf(_bleed_air_total, _bleed_air_remaining + 22.0)
						_bleed_dry_cd = 1.4
						_spill_flash = 0.75
						_bleed_shake = 0.22
						Global.play_sound("error", 0.05, 0.92)
						feedback_label.text = "RESERVOIR RAN DRY! Air entered the system! Hold Top Up DOT4 [R]!"
						feedback_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.32))
						_bleed_bubbles.append({"t": 0.04, "r": 5.8, "offset": randf_range(-2.2, 2.2)})
				else:
					_bleed_air_remaining = maxf(0.0, _bleed_air_remaining - delta * (27.0 * pf))
					_bleed_fluid_clarity = clampf(1.0 - (_bleed_air_remaining / maxf(1.0, _bleed_air_total)), 0.0, 1.0)
					for i in range(_bleed_bubbles.size() - 1, -1, -1):
						var b: Dictionary = _bleed_bubbles[i]
						b["t"] = float(b["t"]) + delta * 0.72 * pf
						if float(b["t"]) >= 1.0:
							if _bleed_air_remaining > 8.0:
								b["t"] = randf_range(0.01, 0.10)
								b["r"] = randf_range(2.8, 5.8)
								b["offset"] = randf_range(-2.4, 2.4)
							else:
								_bleed_bubbles.remove_at(i)
					if _bleed_air_remaining <= 0.5:
						_bleed_bubbles.clear()
						feedback_label.text = "Clear DOT4 fluid! Release the bleed nipple [E] to continue!"
						feedback_label.add_theme_color_override("font_color", Color(0.40, 0.98, 0.55))
					elif _bleed_pressure < BLEED_PRESSURE_SUCKBACK + 14.0:
						feedback_label.text = "Pressure dropping (%d PSI) — RELEASE nipple now!" % int(_bleed_pressure)
						feedback_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.30))
			else:
				_bleed_pressure = maxf(0.0, _bleed_pressure - delta * 8.0)
				for b in _bleed_bubbles:
					b["t"] = maxf(0.04, float(b["t"]) - delta * 0.25)
				if _bleed_suckback_cd <= 0.0:
					bleed_mistakes += 1
					_bleed_air_remaining = minf(_bleed_air_total, _bleed_air_remaining + 16.0)
					_bleed_suckback_cd = 1.25
					_spill_flash = 0.65
					_bleed_shake = 0.20
					Global.play_sound("error", 0.06, 1.10)
					_bleed_bubbles.append({"t": 0.92, "r": 5.5, "offset": randf_range(-2.0, 2.0)})
					feedback_label.text = "AIR SUCK-BACK! Release nipple before pressure drops below 14 PSI!"
					feedback_label.add_theme_color_override("font_color", Color(1.0, 0.40, 0.35))
		elif _bleed_pressure > 0.0 and _bleed_air_remaining > 0.5:
			_bleed_pressure = maxf(0.0, _bleed_pressure - delta * 2.4)
			changed = true
	elif stage == _tank_stage():
		# Momentum pour velocity
		var target_vel := 0.55 if _pour_held else 0.0
		var accel := 2.6 if _pour_held else 3.55
		_pour_velocity = move_toward(_pour_velocity, target_vel, accel * delta)

		if _pour_velocity > 0.005 and level < 1.38:
			var dl := _pour_velocity * delta
			var step_cost := dl * cost_per_unit
			if Global.player_money >= money_spent + step_cost:
				level = clampf(level + dl, 0.0, 1.40)
				money_spent += step_cost
				changed = true
				if level > OVERFILL_LINE:
					ever_overfilled = true
					_spill_flash = 0.85
					feedback_label.text = "OVERFILLED! Drain a little back!"
					feedback_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.35))
				elif _is_level_and_quality_ok():
					feedback_label.text = "Spot on! Click the cap (or button) to screw it back on!"
					feedback_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.58))
				if _sound_cooldown <= 0.0:
					_sound_cooldown = 0.22
					Global.play_sound("fluid", 0.06, lerpf(0.92, 1.25, clampf(level, 0.0, 1.2)))
			else:
				_pour_held = false
				_pour_velocity = 0.0
				feedback_label.text = "Not enough money for more fluid!"
				feedback_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.35))

		if _drain_held and _can_drain_here() and level > 0.0:
			var dd := 0.92 * delta
			level = maxf(0.0, level - dd)
			changed = true
			if level <= 0.005:
				level = 0.0
				cleanliness = 1.0
				feedback_label.text = "Drained clean! Now pour fresh fluid."
				feedback_label.add_theme_color_override("font_color", Color(0.45, 0.95, 1.0))
			if _sound_cooldown <= 0.0:
				_sound_cooldown = 0.20
				Global.play_sound("fluid", 0.06, 0.78)

	if changed:
		_update_controls()
	chamber.queue_redraw()

func _draw_chamber() -> void:
	var s := chamber.size
	chamber.draw_rect(Rect2(Vector2.ZERO, s), Color(0.08, 0.10, 0.14))

	if _is_bleed_stage():
		_draw_brake_bleed_scene(s)
		return

	var tank := _get_tank_rect(s)
	var neck := Rect2(Vector2(tank.get_center().x - 28.0, 42.0), Vector2(56.0, 28.0))
	chamber.draw_rect(neck, Color(0.16, 0.20, 0.26))
	chamber.draw_rect(neck, Color(0.55, 0.66, 0.80), false, 2.0)
	chamber.draw_rect(tank, Color(0.12, 0.15, 0.20))

	# Liquid colour blended dark brown when dirty
	var pure_col: Color = FLUID_COLORS.get(fluid_name, Color(0.35, 0.72, 0.95))
	var murky_col := Color(0.24, 0.16, 0.10)
	var liq_col := murky_col.lerp(pure_col, clampf(cleanliness, 0.0, 1.0))

	var norm_lvl := clampf(level / 1.40, 0.0, 1.0)
	var liq_h := norm_lvl * tank.size.y
	var liq_top := tank.end.y - liq_h
	if liq_h > 2.0:
		var pts := PackedVector2Array()
		pts.append(Vector2(tank.position.x + 2, tank.end.y - 2))
		for i in range(13):
			var tx := float(i) / 12.0
			var wx := lerpf(tank.position.x + 2, tank.end.x - 2, tx)
			var amp := (3.5 if (_pour_velocity > 0.05 or _drain_held) else 1.2)
			var wy := liq_top + sin(_wave_phase + tx * 6.0) * amp
			pts.append(Vector2(wx, clampf(wy, tank.position.y + 2, tank.end.y - 2)))
		pts.append(Vector2(tank.end.x - 2, tank.end.y - 2))
		chamber.draw_colored_polygon(pts, liq_col)

	# Pour stream animation
	if _pour_velocity > 0.04:
		var sx := tank.get_center().x
		chamber.draw_line(Vector2(sx, 42.0), Vector2(sx, liq_top), pure_col.lightened(0.18), 6.0 + _pour_velocity * 6.0)
	# Drain trickle animation
	if _drain_held and level > 0.01:
		var dx := tank.get_center().x
		chamber.draw_line(Vector2(dx, tank.end.y), Vector2(dx, s.y), liq_col, 6.0)

	# Target MIN-MAX band
	var y_min := tank.end.y - (TARGET_MIN / 1.40) * tank.size.y
	var y_max := tank.end.y - (TARGET_MAX / 1.40) * tank.size.y
	var y_over := tank.end.y - (OVERFILL_LINE / 1.40) * tank.size.y
	chamber.draw_rect(Rect2(Vector2(tank.position.x, y_max), Vector2(tank.size.x, y_min - y_max)), Color(0.24, 0.92, 0.45, 0.22))
	chamber.draw_line(Vector2(tank.position.x - 10, y_min), Vector2(tank.end.x + 10, y_min), Color(0.35, 0.95, 0.50), 2.0)
	chamber.draw_line(Vector2(tank.position.x - 10, y_max), Vector2(tank.end.x + 10, y_max), Color(0.35, 0.95, 0.50), 2.0)
	chamber.draw_line(Vector2(tank.position.x - 10, y_over), Vector2(tank.end.x + 10, y_over), Color(0.95, 0.28, 0.28), 2.0)
	chamber.draw_string(ThemeDB.fallback_font, Vector2(tank.end.x + 14, y_min + 4), "MIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.45, 1.0, 0.58))
	chamber.draw_string(ThemeDB.fallback_font, Vector2(tank.end.x + 14, y_max + 4), "MAX", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.45, 1.0, 0.58))
	chamber.draw_string(ThemeDB.fallback_font, Vector2(tank.end.x + 14, y_over - 2), "OVER", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.42, 0.42))

	# Lift status badge (right side of chamber)
	if _requires_lift_to_drain():
		var badge_col := Color(0.35, 0.95, 0.52) if lift_raised else Color(1.0, 0.65, 0.28)
		var badge_txt := "LIFT: RAISED ✓" if lift_raised else "LIFT: ON GROUND"
		var sub_txt := "Drain OK" if lift_raised else "Raise to drain"
		chamber.draw_string(ThemeDB.fallback_font, Vector2(tank.end.x + 14, tank.end.y - 24), badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, badge_col)
		chamber.draw_string(ThemeDB.fallback_font, Vector2(tank.end.x + 14, tank.end.y - 9), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, badge_col.darkened(0.1))

	# Interactive Cap
	var cap_c := _get_cap_center(s)
	var cap_fill := Color(0.90, 0.72, 0.14) if fluid_name == "engine_oil" else (Color(0.22, 0.52, 0.90) if fluid_name == "washer_fluid" else Color(0.22, 0.26, 0.32))
	var cap_stroke := Color.GOLD if (stage == 0 or stage == _cap_on_stage()) else (Color(0.45, 1.0, 0.58) if _is_level_and_quality_ok() else Color(0.65, 0.72, 0.82))
	var cap_r := 26.0
	chamber.draw_circle(cap_c, cap_r, cap_fill)
	# Rotating grip ridges so players clearly see the cap spinning
	for i in range(8):
		var a := _cap_angle + float(i) * (TAU / 8.0)
		var p1 := cap_c + Vector2(cos(a), sin(a)) * (cap_r - 8.0)
		var p2 := cap_c + Vector2(cos(a), sin(a)) * (cap_r + 2.0)
		chamber.draw_line(p1, p2, cap_stroke, 3.0, true)
	chamber.draw_circle(cap_c, cap_r - 9.0, cap_fill.darkened(0.25))
	chamber.draw_arc(cap_c, cap_r, 0.0, TAU, 28, cap_stroke, 2.5, true)

	if stage == 0:
		var prog := 1.0 - _cap_tightness
		chamber.draw_arc(cap_c, cap_r + 9.0, -PI * 0.5, -PI * 0.5 - maxf(prog, 0.04) * TAU, 32, Color(0.35, 0.92, 1.0), 4.0, true)
		chamber.draw_string(ThemeDB.fallback_font, cap_c + Vector2(cap_r + 16, 4), "↺ DRAG TO UNSCREW", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.55, 0.92, 1.0))
	elif stage == _tank_stage():
		chamber.draw_string(ThemeDB.fallback_font, cap_c + Vector2(-18, cap_r + 16), "CAP OFF", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.80, 0.86, 0.94))
		if _is_level_and_quality_ok():
			chamber.draw_string(ThemeDB.fallback_font, cap_c + Vector2(-30, cap_r + 30), "CLICK TO REFIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.48, 1.0, 0.60))
	elif stage == _cap_on_stage():
		var prog := _cap_tightness
		chamber.draw_arc(cap_c, cap_r + 9.0, -PI * 0.5, -PI * 0.5 + maxf(prog, 0.04) * TAU, 32, Color.GOLD if prog < 1.0 else Color(0.42, 1.0, 0.58), 4.0, true)
		chamber.draw_string(ThemeDB.fallback_font, cap_c + Vector2(cap_r + 16, 4), "↻ DRAG TO TIGHTEN", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.GOLD)

	if _spill_flash > 0.01:
		chamber.draw_rect(Rect2(Vector2.ZERO, s), Color(0.95, 0.2, 0.2, _spill_flash * 0.28))
	if _cap_flash > 0.01:
		chamber.draw_rect(Rect2(Vector2.ZERO, s), Color(0.35, 0.95, 0.58, _cap_flash * 0.16))

	chamber.draw_rect(tank, Color(0.55, 0.66, 0.80), false, 2.5)
	chamber.draw_rect(Rect2(Vector2.ZERO, s), Color(0.35, 0.42, 0.54), false, 2.0)

func _bleed_hose_point(s: Vector2, t: float) -> Vector2:
	var p0 := Vector2(s.x * 0.62, s.y * 0.36)
	var p1 := Vector2(s.x * 0.72, s.y * 0.22)
	var p2 := Vector2(s.x * 0.86, s.y * 0.36)
	var p3 := Vector2(s.x * 0.86, s.y * 0.76)
	var u := 1.0 - t
	return (u * u * u) * p0 + (3.0 * u * u * t) * p1 + (3.0 * u * t * t) * p2 + (t * t * t) * p3

func _bleed_hose_normal(s: Vector2, t: float) -> Vector2:
	var a := _bleed_hose_point(s, maxf(0.0, t - 0.02))
	var b := _bleed_hose_point(s, minf(1.0, t + 0.02))
	var d := (b - a).normalized()
	return Vector2(-d.y, d.x)

func _draw_brake_bleed_scene(s: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var off := Vector2.ZERO
	if _bleed_shake > 0.0:
		off = Vector2(randf_range(-5.0, 5.0), randf_range(-4.0, 4.0))

	# 1. Brake Pedal (left)
	var pedal_box := Rect2(Vector2(18, 18) + off, Vector2(96, 130))
	chamber.draw_rect(pedal_box, Color(0.11, 0.14, 0.19))
	chamber.draw_rect(pedal_box, Color(0.32, 0.40, 0.52), false, 1.5)
	var pivot := pedal_box.position + Vector2(pedal_box.size.x * 0.5, 22)
	var pad_c := pivot + Vector2(lerpf(-10, 14, _bleed_pedal_depress), 74)
	chamber.draw_line(pivot, pad_c, Color(0.60, 0.65, 0.72), 6.0)
	chamber.draw_circle(pivot, 4.5, Color(0.42, 0.46, 0.52))
	var pad := Rect2(pad_c - Vector2(20, 12), Vector2(40, 24))
	chamber.draw_rect(pad, Color(0.22, 0.24, 0.28))
	chamber.draw_rect(pad, Color(0.88, 0.34, 0.28) if _bleed_pedal_depress > 0.2 else Color(0.55, 0.60, 0.68), false, 2.0)
	chamber.draw_string(font, pedal_box.position + Vector2(10, pedal_box.size.y - 8), "BRAKE PEDAL", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.85, 0.90, 0.96))

	# 2. Reservoir bar (bottom left)
	var res_rect := Rect2(Vector2(18, 170) + off, Vector2(96, 82))
	chamber.draw_rect(res_rect, Color(0.12, 0.15, 0.20))
	var rf := clampf(_bleed_reservoir_pct / 100.0, 0.0, 1.0)
	var r_fill := res_rect.size.y * rf
	var res_col := Color(0.95, 0.30, 0.26) if _bleed_reservoir_pct < BLEED_RESERVOIR_MIN_SAFE else Color(0.92, 0.78, 0.24)
	chamber.draw_rect(Rect2(res_rect.position.x + 3, res_rect.end.y - r_fill, res_rect.size.x - 6, maxf(0.0, r_fill - 2)), res_col)
	var min_y := res_rect.end.y - (BLEED_RESERVOIR_MIN_SAFE / 100.0) * res_rect.size.y
	chamber.draw_line(Vector2(res_rect.position.x - 4, min_y), Vector2(res_rect.end.x + 4, min_y), Color(1.0, 0.35, 0.32), 2.0)
	chamber.draw_rect(res_rect, Color(0.50, 0.58, 0.70), false, 1.8)
	chamber.draw_string(font, res_rect.position + Vector2(4, -5), "DOT4: %d%%" % int(round(_bleed_reservoir_pct)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, res_col)

	# 3. Line Pressure Gauge (center-left)
	var gc := Vector2(s.x * 0.31, s.y * 0.44) + off
	var gr := 54.0
	chamber.draw_circle(gc, gr, Color(0.09, 0.11, 0.15))
	chamber.draw_arc(gc, gr, 0.0, TAU, 36, Color(0.42, 0.48, 0.58), 2.5)
	var a_start := deg_to_rad(145.0)
	var a_span := deg_to_rad(250.0)
	chamber.draw_arc(gc, gr - 6.0, a_start, a_start + a_span * (BLEED_PRESSURE_SUCKBACK / 100.0), 16, Color(0.95, 0.26, 0.22), 5.0)
	chamber.draw_arc(gc, gr - 6.0, a_start + a_span * (BLEED_PRESSURE_GREEN_MIN / 100.0), a_start + a_span * (BLEED_PRESSURE_GREEN_MAX / 100.0), 20, Color(0.28, 0.90, 0.46), 5.0)
	var n_ang := a_start + a_span * clampf(_bleed_pressure / 100.0, 0.0, 1.0)
	chamber.draw_line(gc, gc + Vector2(cos(n_ang), sin(n_ang)) * (gr - 10.0), Color(1.0, 0.84, 0.30), 2.6)
	chamber.draw_circle(gc, 4.5, Color(0.85, 0.88, 0.92))
	chamber.draw_string(font, gc + Vector2(-24, 24), "%d PSI" % int(round(_bleed_pressure)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	chamber.draw_string(font, gc + Vector2(-38, -gr - 8), "LINE PRESSURE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.74, 0.82, 0.92))

	# 4. Brake Rotor, Caliper & Bleed Nipple (center-right)
	var cc := Vector2(s.x * 0.56, s.y * 0.56) + off
	chamber.draw_circle(cc, 68.0, Color(0.36, 0.39, 0.44))
	chamber.draw_arc(cc, 68.0, 0.0, TAU, 40, Color(0.56, 0.60, 0.66), 2.2)
	chamber.draw_circle(cc, 24.0, Color(0.22, 0.25, 0.30))
	var cal := Rect2(cc + Vector2(-28, -50), Vector2(72, 98))
	chamber.draw_rect(cal, Color(0.72, 0.22, 0.20))
	chamber.draw_rect(cal, Color(0.92, 0.46, 0.38), false, 2.0)
	chamber.draw_string(font, cal.position + Vector2(8, 52), "CALIPER", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)

	var np := Vector2(s.x * 0.62, s.y * 0.36) + off
	var nip_col := Color(0.35, 0.95, 0.55) if _bleed_nipple_open else Color(0.84, 0.72, 0.32)
	chamber.draw_circle(np, 9.0, nip_col)
	chamber.draw_circle(np, 4.0, Color(0.12, 0.14, 0.18))
	var w_ang := -0.95 if _bleed_nipple_open else -0.35
	chamber.draw_line(np, np + Vector2(cos(w_ang), sin(w_ang)) * 30.0, Color(0.82, 0.86, 0.92), 4.5)
	chamber.draw_string(font, np + Vector2(-34, -15), "NIPPLE: " + ("OPEN" if _bleed_nipple_open else "CLOSED"), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, nip_col)
	if not _bleed_nipple_open and _bleed_pressure >= BLEED_PRESSURE_GREEN_MIN and lift_raised:
		var pulse := 0.5 + 0.5 * sin(_bleed_anim_time * 8.0)
		chamber.draw_arc(np, 15.0 + pulse * 4.0, 0.0, TAU, 24, Color(0.38, 0.98, 0.55, 0.85 * pulse), 2.2)

	# 5. Clear PVC Hose & Catch Jar (right)
	var old_fluid := Color(0.36, 0.24, 0.10, 0.92)
	var clean_fluid := Color(0.92, 0.78, 0.24, 0.92)
	var hose_col := old_fluid.lerp(clean_fluid, _bleed_fluid_clarity)
	var pts := PackedVector2Array()
	for i in range(25):
		pts.append(_bleed_hose_point(s, float(i) / 24.0) + off)
	chamber.draw_polyline(pts, Color(0.75, 0.86, 0.96, 0.42), 13.0, true)
	chamber.draw_polyline(pts, hose_col, 8.5, true)
	for b in _bleed_bubbles:
		var t := clampf(float(b["t"]), 0.02, 0.98)
		var bp := _bleed_hose_point(s, t) + _bleed_hose_normal(s, t) * float(b["offset"]) + off
		var br := float(b["r"])
		chamber.draw_circle(bp, br, Color(0.92, 0.98, 1.0, 0.90))
		chamber.draw_circle(bp + Vector2(-1.0, -1.0), br * 0.35, Color.WHITE)
	chamber.draw_polyline(pts, Color(1.0, 1.0, 1.0, 0.22), 2.0, true)

	var jr := Rect2(Vector2(s.x * 0.79, s.y * 0.70) + off, Vector2(88, 60))
	chamber.draw_rect(jr, Color(0.14, 0.18, 0.22, 0.78))
	var fill_h := jr.size.y * _bleed_catch_level
	chamber.draw_rect(Rect2(jr.position.x + 3, jr.end.y - fill_h, jr.size.x - 6, maxf(0.0, fill_h - 2)), old_fluid.lerp(clean_fluid, _bleed_fluid_clarity * 0.5))
	chamber.draw_rect(jr, Color(0.55, 0.65, 0.76), false, 2.0)
	chamber.draw_string(font, jr.position + Vector2(10, jr.size.y + 14), "CATCH JAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.76, 0.84, 0.92))

	# 6. Air Purged badge (top center-right)
	var purged_pct := int(round(clampf((1.0 - (_bleed_air_remaining / maxf(1.0, _bleed_air_total))) * 100.0, 0.0, 100.0)))
	var br_rect := Rect2(Vector2(s.x - 190, 12) + off, Vector2(174, 42))
	chamber.draw_rect(br_rect, Color(0.08, 0.11, 0.16, 0.92))
	chamber.draw_rect(br_rect, Color(0.32, 0.44, 0.58), false, 1.5)
	chamber.draw_string(font, br_rect.position + Vector2(10, 17), "Air Purged: %d%%" % purged_pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.45, 0.95, 0.62) if purged_pct >= 100 else Color(0.95, 0.84, 0.38))
	var bar_bg := Rect2(br_rect.position + Vector2(10, 24), Vector2(154, 10))
	chamber.draw_rect(bar_bg, Color(0.16, 0.20, 0.26))
	chamber.draw_rect(Rect2(bar_bg.position, Vector2(bar_bg.size.x * (float(purged_pct) / 100.0), bar_bg.size.y)), Color(0.32, 0.90, 0.52))

	if _spill_flash > 0.01:
		chamber.draw_rect(Rect2(Vector2.ZERO, s), Color(0.95, 0.2, 0.2, _spill_flash * 0.28))
	if _cap_flash > 0.01:
		chamber.draw_rect(Rect2(Vector2.ZERO, s), Color(0.35, 0.95, 0.58, _cap_flash * 0.16))
	chamber.draw_rect(Rect2(Vector2.ZERO, s), Color(0.35, 0.42, 0.54), false, 2.0)

func _on_cancel_pressed() -> void:
	if finished:
		return
	finished = true
	cancelled.emit()
	queue_free()
