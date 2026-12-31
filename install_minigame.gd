extends Control

signal completed(misses: int)
signal cancelled()

const WIRE_COLORS = [
	{"name": "Red", "pin": "12V", "pattern": "solid", "color": Color(0.92, 0.26, 0.26)},
	{"name": "Blue", "pin": "GND", "pattern": "dash", "color": Color(0.25, 0.56, 0.96)},
	{"name": "Yellow", "pin": "SIG", "pattern": "dot", "color": Color(0.96, 0.82, 0.20)},
	{"name": "Green", "pin": "CAN", "pattern": "stripe", "color": Color(0.24, 0.84, 0.42)},
	{"name": "Purple", "pin": "REF", "pattern": "double", "color": Color(0.76, 0.36, 0.92)},
]

const ARENA_SIZE := Vector2(580, 290)
const CENTER_POS := Vector2(290, 145)
const SCRAP_BIN_RECT := Rect2(Vector2(18, 92), Vector2(110, 112))
const WORKBENCH_RECT := Rect2(Vector2(452, 92), Vector2(110, 112))
const TRAY_RECT := Rect2(Vector2(418, 226), Vector2(148, 52))

var mode: String = "bolt" # "bolt", "wheel", "wire"
var part_display_name: String = ""
var part_cost: float = 100.0
var part_mileage: int = 60000
var part_source_type: String = "classified"
var has_impact_wrench: bool = false

var misses: int = 0
var finished: bool = false
var stage: int = 0 # 0, 1, 2
var anim_time: float = 0.0

# Root UI refs
var panel: PanelContainer
var panel_base_pos: Vector2 = Vector2.ZERO
var _panel_pos_captured: bool = false
var _shake_time: float = 0.0
var _shake_strength: float = 0.0

var title_label: Label
var subtitle_label: Label
var feedback_label: Label
var cancel_btn: Button
var stepper_badges: Array = []

# Flash FX
var _flash_alpha: float = 0.0
var _flash_color: Color = Color.GREEN

# Bolt & Wheel shared state
var bolts: Array = []
# Each bolt: { "pos": Vector2, "angle": float, "unbolt": float, "tighten": float, "removed": bool, "torqued": bool, "rusty": bool, "rust_hits": int, "rust_hold": float, "status": int }
var bolt_order: Array = []
var torque_step_idx: int = 0
var active_bolt_idx: int = -1
var _last_drag_angle: float = 0.0
var _ratchet_accum: float = 0.0
var _holding_space: bool = false
var _mouse_held_bolt: bool = false
var _wd40_btn: Button = null
var _bolt_arena: Control = null
var _torque_bar: Control = null

# Hand-held WD-40 spray can state
var _spray_mode: bool = false
var _spray_held: bool = false
var _spray_pos: Vector2 = Vector2(300, 150)
var _spray_particles: Array[Dictionary] = []
var _spray_sfx_timer: float = 0.0
var _spray_spawn_timer: float = 0.0

# Stage 2 part swap state
var _swap_substep: int = 0 # 0 = remove old, 1 = place new
var _part_dragging: bool = false
var _part_drag_pos: Vector2 = CENTER_POS
var _old_part_pos: Vector2 = CENTER_POS
var _new_part_pos: Vector2 = Vector2(507, 148)

# Torque thresholds
var _ok_min: float = 0.80
var _ok_max: float = 0.96
var _perf_min: float = 0.86
var _perf_max: float = 0.92

# Wire mode state
var wire_count: int = 3
var _unclip_tabs: Array = [false, false]
var _old_harness_removed: bool = false
var _wire_stage_container: VBoxContainer = null
var _unclip_canvas: Control = null
var _wire_arena: Control = null
var _wire_canvas: Control = null
var _wire_status_label: Label = null
var selected_left_idx: int = -1
var _dragging_wire_left: int = -1
var _drag_wire_pos: Vector2 = Vector2.ZERO
var matched_pairs: Dictionary = {} # left_idx -> right_idx
var left_buttons: Array = []
var right_buttons: Array = []
var right_color_indices: Array = []
var _spark_particles: Array = []
var _continuity_progress: float = 0.0

func setup(p_name: String, p_tool: String, p_cost: float, p_options: Dictionary = {}) -> void:
	part_display_name = p_name.replace("_", " ").capitalize()
	if p_tool == "wheel":
		mode = "wheel"
	elif p_tool == "multimeter":
		mode = "wire"
	else:
		mode = "bolt"
	part_cost = p_cost
	part_mileage = int(p_options.get("mileage", 60000))
	part_source_type = str(p_options.get("source_type", "classified"))

func _ready() -> void:
	has_impact_wrench = Global.has_upgrade("impact_wrench")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.color = Color(0, 0, 0, 0.74)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 500)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	title_label = Label.new()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.add_theme_color_override("font_color", Color.GOLD)
	vbox.add_child(title_label)

	var stepper_hbox := HBoxContainer.new()
	stepper_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	stepper_hbox.add_theme_constant_override("separation", 10)
	vbox.add_child(stepper_hbox)

	var step_names: Array = ["1. Unclip Old", "2. Connect Wires", "3. Test Circuit"] if mode == "wire" else ["1. Undo Bolts", "2. Swap Part", "3. Torque Bolts"]
	stepper_badges.clear()
	for i in range(3):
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

	subtitle_label = Label.new()
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.add_theme_color_override("font_color", Color(0.84, 0.89, 0.96))
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	subtitle_label.add_theme_font_size_override("font_size", 15)
	vbox.add_child(subtitle_label)

	if mode == "wire":
		_build_wire_ui(vbox)
	else:
		_build_bolt_ui(vbox)

	feedback_label = Label.new()
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.add_theme_font_size_override("font_size", 17)
	feedback_label.text = " "
	vbox.add_child(feedback_label)

	cancel_btn = Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(0, 36)
	cancel_btn.pressed.connect(_on_cancel_pressed)
	vbox.add_child(cancel_btn)

	_update_stepper()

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

func _trigger_shake(strength: float = 9.0, duration: float = 0.24) -> void:
	if not _panel_pos_captured and is_instance_valid(panel):
		panel_base_pos = panel.position
		_panel_pos_captured = true
	_shake_strength = strength
	_shake_time = duration

func _set_feedback(txt: String, col: Color = Color.WHITE) -> void:
	if is_instance_valid(feedback_label):
		feedback_label.text = txt
		feedback_label.add_theme_color_override("font_color", col)

# ===========================================================================
# BOLT & WHEEL MODE
# ===========================================================================

func _build_bolt_ui(parent: VBoxContainer) -> void:
	var count := 3
	if mode == "wheel":
		count = 5
	elif part_cost >= 400.0:
		count = 5
	elif part_cost >= 150.0:
		count = 4

	if has_impact_wrench:
		count = max(2 if mode != "wheel" else 4, count - 1)
		_ok_min = 0.76
		_ok_max = 0.98
		_perf_min = 0.82
		_perf_max = 0.95
	else:
		_ok_min = 0.80
		_ok_max = 0.96
		_perf_min = 0.86
		_perf_max = 0.92

	title_label.text = ("🛞 Swap " if mode == "wheel" else "🔧 Replace ") + part_display_name

	bolts.clear()
	bolt_order.clear()
	var radius := 70.0 if mode == "wheel" else 68.0
	for i in range(count):
		var ang := -PI * 0.5 + (float(i) / float(count)) * TAU
		var pos := CENTER_POS + Vector2(cos(ang), sin(ang)) * radius
		bolts.append({
			"pos": pos,
			"angle": randf_range(0.0, TAU),
			"unbolt": 0.0,
			"tighten": 0.0,
			"removed": false,
			"torqued": false,
			"rusty": false,
			"rust_hits": 0,
			"rust_hold": 0.0,
			"spray_prog": 0.0,
			"status": -1, # -1 pending, 1 ok, 2 perfect, 0 overtorque
		})

	# Star/cross tightening pattern
	if count == 5:
		bolt_order = [0, 2, 4, 1, 3]
	elif count == 4:
		bolt_order = [0, 2, 1, 3]
	elif count == 3:
		bolt_order = [0, 1, 2]
	else:
		bolt_order = range(count)

	# Rusty/seized bolt on bolt-on mechanical parts
	if mode == "bolt" and (part_mileage >= 80000 or part_source_type == "barn_find" or randf() < 0.35):
		var r_idx := randi() % bolts.size()
		bolts[r_idx]["rusty"] = true

	_bolt_arena = Control.new()
	_bolt_arena.custom_minimum_size = ARENA_SIZE
	_bolt_arena.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bolt_arena.mouse_filter = Control.MOUSE_FILTER_STOP
	_bolt_arena.draw.connect(_draw_bolt_arena)
	_bolt_arena.gui_input.connect(_on_bolt_arena_input)
	parent.add_child(_bolt_arena)

	var controls_row := HBoxContainer.new()
	controls_row.alignment = BoxContainer.ALIGNMENT_CENTER
	controls_row.add_theme_constant_override("separation", 12)
	parent.add_child(controls_row)

	_wd40_btn = Button.new()
	_wd40_btn.text = "🧴 Grab WD-40 Spray Can"
	_wd40_btn.custom_minimum_size = Vector2(280, 34)
	_wd40_btn.focus_mode = Control.FOCUS_NONE
	_wd40_btn.visible = _has_rusty_bolt() and not has_impact_wrench
	_wd40_btn.pressed.connect(_on_wd40_pressed)
	controls_row.add_child(_wd40_btn)

	_torque_bar = Control.new()
	_torque_bar.custom_minimum_size = Vector2(540, 34)
	_torque_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_torque_bar.visible = false
	_torque_bar.draw.connect(_draw_torque_bar)
	parent.add_child(_torque_bar)

	_enter_bolt_stage(0)

func _has_rusty_bolt() -> bool:
	for b in bolts:
		if bool(b["rusty"]):
			return true
	return false

func _enter_bolt_stage(new_stage: int) -> void:
	stage = new_stage
	active_bolt_idx = -1
	_mouse_held_bolt = false
	_holding_space = false
	_part_dragging = false
	if new_stage != 0:
		_set_spray_mode(false)
	_update_stepper()

	if stage == 0:
		if has_impact_wrench:
			subtitle_label.text = "⚡ Electric Impact Wrench: Hold Click on each bolt (or hold Space) to zip it off!"
		else:
			subtitle_label.text = "Click & drag COUNTER-CLOCKWISE (↺) in a circle around each bolt to undo it!"
		if is_instance_valid(_wd40_btn):
			_wd40_btn.visible = _has_rusty_bolt() and not has_impact_wrench
		if is_instance_valid(_torque_bar):
			_torque_bar.visible = false
	elif stage == 1:
		_swap_substep = 0
		_old_part_pos = CENTER_POS
		_new_part_pos = WORKBENCH_RECT.get_center()
		subtitle_label.text = "Drag (or click) the OLD part into the Scrap Bin on the left!"
		if is_instance_valid(_wd40_btn):
			_wd40_btn.visible = false
		if is_instance_valid(_torque_bar):
			_torque_bar.visible = false
	elif stage == 2:
		torque_step_idx = 0
		for b in bolts:
			b["removed"] = false
			b["tighten"] = 0.0
			b["torqued"] = false
			b["status"] = -1
		if has_impact_wrench:
			subtitle_label.text = "⚡ Hold Click (or Space) on the highlighted bolt, release in GREEN/GOLD zone!"
		else:
			subtitle_label.text = "Drag CLOCKWISE (↻) around the highlighted bolt (star order), release in GREEN/GOLD!"
		if is_instance_valid(_torque_bar):
			_torque_bar.visible = true
			_torque_bar.queue_redraw()
	if is_instance_valid(_bolt_arena):
		_bolt_arena.queue_redraw()

func _set_spray_mode(active: bool) -> void:
	_spray_mode = active
	_spray_held = false
	if is_instance_valid(_bolt_arena):
		_bolt_arena.mouse_default_cursor_shape = Control.CURSOR_CROSS if active else Control.CURSOR_ARROW
		_bolt_arena.queue_redraw()
	if is_instance_valid(_wd40_btn):
		_wd40_btn.visible = _has_rusty_bolt() and not has_impact_wrench
		_wd40_btn.text = "✋ Put Down Spray Can" if active else "🧴 Grab WD-40 Spray Can"

func _on_wd40_pressed() -> void:
	if finished or stage != 0 or not _has_rusty_bolt():
		_set_spray_mode(false)
		return
	_set_spray_mode(not _spray_mode)
	if _spray_mode:
		_set_feedback("Move the spray straw over the seized bolt & hold click to spray!", Color(0.45, 0.90, 1.0))
	else:
		_set_feedback("Put down WD-40.", Color(0.75, 0.84, 0.92))

func _get_current_torque_bolt_idx() -> int:
	if stage != 2 or torque_step_idx >= bolt_order.size():
		return -1
	return int(bolt_order[torque_step_idx])

func _get_next_unremoved_bolt_idx() -> int:
	for i in range(bolts.size()):
		if not bool(bolts[i]["removed"]):
			return i
	return -1

func _find_bolt_at(pos: Vector2, only_unremoved: bool) -> int:
	var best_idx := -1
	var best_d := 40.0
	for i in range(bolts.size()):
		var b: Dictionary = bolts[i]
		if only_unremoved and bool(b["removed"]):
			continue
		var d := pos.distance_to(b["pos"] as Vector2)
		if d < best_d:
			best_d = d
			best_idx = i
	return best_idx

func _on_bolt_arena_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventMouseMotion:
		_spray_pos = (event as InputEventMouseMotion).position
		if _spray_mode:
			_bolt_arena.queue_redraw()
			return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		_spray_pos = mb.position
		if _spray_mode and stage == 0:
			if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
				_set_spray_mode(false)
				return
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_spray_held = mb.pressed
				_bolt_arena.queue_redraw()
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if stage == 0:
				var idx := _find_bolt_at(mb.position, true)
				if idx != -1:
					var b: Dictionary = bolts[idx]
					if bool(b["rusty"]) and not has_impact_wrench:
						b["rust_hits"] = int(b["rust_hits"]) + 1
						Global.play_sound("ratchet", 0.1, 0.7)
						if int(b["rust_hits"]) >= 3:
							b["rusty"] = false
							_set_feedback("Seized bolt cracked free!", Color(0.45, 0.90, 1.0))
							if is_instance_valid(_wd40_btn):
								_wd40_btn.visible = _has_rusty_bolt()
						else:
							_set_feedback("Seized! Click %d more time(s) or spray WD-40!" % (3 - int(b["rust_hits"])), Color(1.0, 0.65, 0.28))
							_trigger_shake(4.0, 0.12)
						_bolt_arena.queue_redraw()
						return
					active_bolt_idx = idx
					_mouse_held_bolt = true
					_ratchet_accum = 0.0
					var delta_v: Vector2 = mb.position - (b["pos"] as Vector2)
					_last_drag_angle = atan2(delta_v.y, delta_v.x)
			elif stage == 1:
				if _swap_substep == 0:
					if mb.position.distance_to(_old_part_pos) <= 68.0:
						_part_dragging = true
						_part_drag_pos = mb.position
				else:
					if mb.position.distance_to(_new_part_pos) <= 68.0:
						_part_dragging = true
						_part_drag_pos = mb.position
			elif stage == 2:
				var target_idx := _get_current_torque_bolt_idx()
				if target_idx != -1 and mb.position.distance_to(bolts[target_idx]["pos"] as Vector2) <= 44.0:
					active_bolt_idx = target_idx
					_mouse_held_bolt = true
					_ratchet_accum = 0.0
					var delta_v: Vector2 = mb.position - (bolts[target_idx]["pos"] as Vector2)
					_last_drag_angle = atan2(delta_v.y, delta_v.x)
		else:
			if stage == 0:
				active_bolt_idx = -1
				_mouse_held_bolt = false
			elif stage == 1 and _part_dragging:
				_part_dragging = false
				if _swap_substep == 0:
					if SCRAP_BIN_RECT.grow(35.0).has_point(mb.position) or mb.position.distance_to(CENTER_POS) < 75.0:
						_complete_remove_old_part()
					else:
						_old_part_pos = CENTER_POS
				else:
					if mb.position.distance_to(CENTER_POS) <= 78.0 or WORKBENCH_RECT.grow(35.0).has_point(mb.position):
						_complete_place_new_part()
					else:
						_new_part_pos = WORKBENCH_RECT.get_center()
			elif stage == 2 and _mouse_held_bolt:
				_mouse_held_bolt = false
				_check_torque_release()
				active_bolt_idx = -1
		_bolt_arena.queue_redraw()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if stage == 1 and _part_dragging:
			_part_drag_pos = mm.position
			if _swap_substep == 0:
				_old_part_pos = mm.position
			else:
				_new_part_pos = mm.position
			_bolt_arena.queue_redraw()
			return
		if not has_impact_wrench and active_bolt_idx != -1 and _mouse_held_bolt:
			var b: Dictionary = bolts[active_bolt_idx]
			var v: Vector2 = mm.position - (b["pos"] as Vector2)
			if v.length() < 14.0:
				return
			var new_ang := atan2(v.y, v.x)
			var delta_ang := wrapf(new_ang - _last_drag_angle, -PI, PI)
			_last_drag_angle = new_ang
			if stage == 0 and delta_ang < -0.005:
				var turn := -delta_ang
				b["angle"] = float(b["angle"]) - turn
				b["unbolt"] = clampf(float(b["unbolt"]) + turn / (4.4 * PI), 0.0, 1.0)
				_ratchet_accum += turn
				if _ratchet_accum >= 0.65:
					_ratchet_accum = 0.0
					Global.play_sound("ratchet", 0.08, lerpf(0.92, 1.24, float(b["unbolt"])))
				if float(b["unbolt"]) >= 1.0:
					_pop_bolt_out(active_bolt_idx)
			elif stage == 2 and delta_ang > 0.005:
				var turn := delta_ang
				b["angle"] = float(b["angle"]) + turn
				b["tighten"] = clampf(float(b["tighten"]) + turn / (3.6 * PI), 0.0, 1.08)
				_ratchet_accum += turn
				if _ratchet_accum >= 0.62:
					_ratchet_accum = 0.0
					Global.play_sound("ratchet", 0.07, lerpf(0.88, 1.32, clampf(float(b["tighten"]), 0.0, 1.0)))
				if float(b["tighten"]) > _ok_max:
					_overtorque_bolt(active_bolt_idx)
				if is_instance_valid(_torque_bar):
					_torque_bar.queue_redraw()
			_bolt_arena.queue_redraw()

func _pop_bolt_out(idx: int) -> void:
	var b: Dictionary = bolts[idx]
	b["removed"] = true
	b["unbolt"] = 1.0
	active_bolt_idx = -1
	_mouse_held_bolt = false
	_holding_space = false
	Global.play_sound("bolt_pop", 0.06)
	_flash_color = Color(0.35, 0.90, 0.55)
	_flash_alpha = 0.55
	var left_cnt := 0
	for item in bolts:
		if not bool(item["removed"]):
			left_cnt += 1
	if left_cnt == 0:
		_set_feedback("All bolts out! Remove the old part.", Color(0.45, 1.0, 0.58))
		_enter_bolt_stage(1)
	else:
		_set_feedback("Bolt removed! (%d remaining)" % left_cnt, Color(0.55, 0.95, 0.65))

func _complete_remove_old_part() -> void:
	_swap_substep = 1
	_old_part_pos = SCRAP_BIN_RECT.get_center()
	Global.play_sound("part_clunk", 0.06, 0.88)
	subtitle_label.text = "Drag (or click) the NEW part from the Workbench onto the mounting plate!"
	_set_feedback("Old part scrapped! Install the new one.", Color(0.55, 0.88, 1.0))
	if is_instance_valid(_bolt_arena):
		_bolt_arena.queue_redraw()

func _complete_place_new_part() -> void:
	_new_part_pos = CENTER_POS
	Global.play_sound("part_clunk", 0.05, 1.08)
	_flash_color = Color(0.35, 0.95, 0.55)
	_flash_alpha = 0.75
	_set_feedback("New part seated! Now tighten bolts in star order.", Color(0.45, 1.0, 0.58))
	_enter_bolt_stage(2)

func _check_torque_release() -> void:
	var idx := _get_current_torque_bolt_idx()
	if idx == -1:
		return
	var b: Dictionary = bolts[idx]
	var t := float(b["tighten"])
	if t < _ok_min:
		# No penalty for pausing before the torque zone
		return
	if t >= _perf_min and t <= _perf_max:
		b["torqued"] = true
		b["status"] = 2
		_flash_color = Color.GOLD
		_flash_alpha = 0.9
		Global.play_sound("torque_click", 0.04, 1.12)
		_set_feedback("PERFECT TORQUE! ★", Color.GOLD)
		_advance_torque_step()
	elif t >= _ok_min and t <= _ok_max:
		b["torqued"] = true
		b["status"] = 1
		_flash_color = Color(0.25, 0.95, 0.45)
		_flash_alpha = 0.75
		Global.play_sound("torque_click", 0.05, 0.96)
		_set_feedback("Torqued!", Color(0.45, 1.0, 0.58))
		_advance_torque_step()
	else:
		_overtorque_bolt(idx)

func _overtorque_bolt(idx: int) -> void:
	var b: Dictionary = bolts[idx]
	b["torqued"] = true
	b["status"] = 0
	b["tighten"] = 1.0
	active_bolt_idx = -1
	_mouse_held_bolt = false
	_holding_space = false
	misses += 1
	_flash_color = Color(0.95, 0.25, 0.25)
	_flash_alpha = 1.0
	_trigger_shake(10.0, 0.28)
	Global.play_sound("error", 0.06)
	_set_feedback("OVER-TORQUED! (+15m, +5 Energy)", Color(1.0, 0.42, 0.42))
	_advance_torque_step()

func _advance_torque_step() -> void:
	torque_step_idx += 1
	if is_instance_valid(_torque_bar):
		_torque_bar.queue_redraw()
	if torque_step_idx >= bolt_order.size():
		_finish_minigame()
	elif is_instance_valid(_bolt_arena):
		_bolt_arena.queue_redraw()

func _draw_hex(canvas: Control, center: Vector2, radius: float, rot: float, fill: Color, stroke: Color, width: float = 2.0) -> void:
	var pts := PackedVector2Array()
	for i in range(6):
		var a := rot + float(i) * (TAU / 6.0)
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	canvas.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	canvas.draw_polyline(pts, stroke, width, true)

func _draw_bolt_arena() -> void:
	var s := _bolt_arena.size
	var scale_pt := func(p: Vector2) -> Vector2:
		return Vector2(p.x * s.x / ARENA_SIZE.x, p.y * s.y / ARENA_SIZE.y)
	var center := scale_pt.call(CENTER_POS) as Vector2

	# Workshop backdrop grid
	_bolt_arena.draw_rect(Rect2(Vector2.ZERO, s), Color(0.08, 0.10, 0.14))
	for gx in range(28, int(s.x), 36):
		_bolt_arena.draw_line(Vector2(gx, 0), Vector2(gx, s.y), Color(1, 1, 1, 0.03), 1.0)
	for gy in range(28, int(s.y), 36):
		_bolt_arena.draw_line(Vector2(0, gy), Vector2(s.x, gy), Color(1, 1, 1, 0.03), 1.0)

	# Scrap bin (left) & Workbench (right) during Stage 2
	if stage == 1:
		var scrap_r := Rect2(scale_pt.call(SCRAP_BIN_RECT.position), SCRAP_BIN_RECT.size * Vector2(s.x / ARENA_SIZE.x, s.y / ARENA_SIZE.y))
		var bench_r := Rect2(scale_pt.call(WORKBENCH_RECT.position), WORKBENCH_RECT.size * Vector2(s.x / ARENA_SIZE.x, s.y / ARENA_SIZE.y))
		_bolt_arena.draw_rect(scrap_r, Color(0.24, 0.10, 0.10, 0.85 if _swap_substep == 0 else 0.45))
		_bolt_arena.draw_rect(scrap_r, Color(0.95, 0.35, 0.30) if _swap_substep == 0 else Color(0.45, 0.30, 0.30), false, 2.5 if _swap_substep == 0 else 1.5)
		_bolt_arena.draw_string(ThemeDB.fallback_font, scrap_r.position + Vector2(14, 24), "SCRAP BIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.65, 0.60))

		_bolt_arena.draw_rect(bench_r, Color(0.10, 0.22, 0.32, 0.85 if _swap_substep == 1 else 0.45))
		_bolt_arena.draw_rect(bench_r, Color(0.40, 0.85, 1.0) if _swap_substep == 1 else Color(0.30, 0.42, 0.52), false, 2.5 if _swap_substep == 1 else 1.5)
		_bolt_arena.draw_string(ThemeDB.fallback_font, bench_r.position + Vector2(12, 24), "NEW PART", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.65, 0.92, 1.0))

	# Center mounting flange / wheel hub base
	if mode == "wheel":
		_bolt_arena.draw_circle(center, 96.0, Color(0.16, 0.19, 0.24))
		_bolt_arena.draw_arc(center, 96.0, 0, TAU, 48, Color(0.42, 0.48, 0.58), 3.0, true)
		_bolt_arena.draw_circle(center, 30.0, Color(0.10, 0.12, 0.16))
	else:
		var flange_r := Rect2(center - Vector2(96, 86), Vector2(192, 172))
		_bolt_arena.draw_rect(flange_r, Color(0.17, 0.20, 0.26))
		_bolt_arena.draw_rect(flange_r, Color(0.40, 0.47, 0.58), false, 2.5)
		# Gasket ring
		_bolt_arena.draw_arc(center, 46.0, 0, TAU, 36, Color(0.28, 0.34, 0.42), 8.0, true)

	# Draw old/new part graphics
	if stage == 0:
		_draw_part_disc(center, true, 1.0)
	elif stage == 1:
		var op := scale_pt.call(_old_part_pos) as Vector2
		if _swap_substep == 0:
			_draw_part_disc(op, true, 1.0)
			var pulse := 0.5 + 0.5 * sin(anim_time * 6.0)
			_bolt_arena.draw_arc(center, 66.0 + pulse * 6.0, 0, TAU, 36, Color(1.0, 0.48, 0.32, 0.75), 2.5, true)
		else:
			_draw_part_disc(op, true, 0.45)
			var np := scale_pt.call(_new_part_pos) as Vector2
			_draw_part_disc(np, false, 1.0)
			var pulse := 0.5 + 0.5 * sin(anim_time * 6.0)
			_bolt_arena.draw_arc(center, 66.0 + pulse * 6.0, 0, TAU, 36, Color(0.32, 0.92, 0.58, 0.8), 2.5, true)
	else:
		_draw_part_disc(center, false, 1.0)

	# Magnetic Parts Tray (bottom right)
	var tray_r := Rect2(scale_pt.call(TRAY_RECT.position), TRAY_RECT.size * Vector2(s.x / ARENA_SIZE.x, s.y / ARENA_SIZE.y))
	_bolt_arena.draw_rect(tray_r, Color(0.14, 0.16, 0.21))
	_bolt_arena.draw_rect(tray_r, Color(0.45, 0.52, 0.65), false, 2.0)
	_bolt_arena.draw_string(ThemeDB.fallback_font, tray_r.position + Vector2(8, 16), "MAGNETIC TRAY", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.7, 0.76, 0.86))

	var removed_drawn := 0
	for i in range(bolts.size()):
		var b: Dictionary = bolts[i]
		var bp := scale_pt.call(b["pos"] as Vector2) as Vector2
		if stage == 0 and bool(b["removed"]):
			# Draw empty hole & bolt in tray
			_bolt_arena.draw_circle(bp, 14.0, Color(0.05, 0.06, 0.09))
			_bolt_arena.draw_arc(bp, 14.0, 0, TAU, 16, Color(0.32, 0.36, 0.44), 1.5, true)
			var tp := tray_r.position + Vector2(22 + removed_drawn * 24, 34)
			_draw_hex(_bolt_arena, tp, 8.5, float(b["angle"]), Color(0.68, 0.74, 0.82), Color(0.9, 0.94, 1.0), 1.5)
			removed_drawn += 1
			continue
		if stage == 1:
			_bolt_arena.draw_circle(bp, 12.0, Color(0.06, 0.08, 0.11))
			_bolt_arena.draw_arc(bp, 12.0, 0, TAU, 16, Color(0.35, 0.42, 0.52), 1.5, true)
			var tp := tray_r.position + Vector2(22 + removed_drawn * 24, 34)
			_draw_hex(_bolt_arena, tp, 8.5, float(b["angle"]), Color(0.68, 0.74, 0.82), Color(0.9, 0.94, 1.0), 1.5)
			removed_drawn += 1
			continue

		var is_target := (stage == 2 and i == _get_current_torque_bolt_idx())
		var is_rusty := (stage == 0 and bool(b["rusty"]))
		var fill := Color(0.55, 0.62, 0.72)
		var stroke := Color(0.88, 0.92, 0.98)
		if is_rusty:
			var soak := clampf(float(b.get("spray_prog", 0.0)), 0.0, 1.0)
			fill = Color(0.56, 0.28, 0.14).lerp(Color(0.42, 0.48, 0.50), soak * 0.75)
			stroke = Color(0.95, 0.55, 0.22).lerp(Color(0.40, 0.88, 1.0), soak)
		elif stage == 2 and bool(b["torqued"]):
			var st := int(b["status"])
			if st == 2:
				fill = Color(0.88, 0.72, 0.18)
				stroke = Color(1.0, 0.95, 0.55)
			elif st == 1:
				fill = Color(0.22, 0.72, 0.36)
				stroke = Color(0.58, 1.0, 0.68)
			else:
				fill = Color(0.78, 0.22, 0.22)
				stroke = Color(1.0, 0.52, 0.52)

		_draw_hex(_bolt_arena, bp, 19.0, float(b["angle"]), fill, stroke, 2.5)
		_bolt_arena.draw_circle(bp, 7.0, fill.darkened(0.32))

		if is_rusty:
			var soak := clampf(float(b.get("spray_prog", 0.0)), 0.0, 1.0)
			_bolt_arena.draw_string(ThemeDB.fallback_font, bp + Vector2(-22, -26), "SEIZED" if soak < 0.05 else ("%d%%" % int(round(soak * 100.0))), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.60, 0.25) if soak < 0.05 else Color(0.45, 0.92, 1.0))
			if soak > 0.01:
				_bolt_arena.draw_arc(bp, 25.0, -PI * 0.5, -PI * 0.5 + soak * TAU, 32, Color(0.35, 0.90, 1.0), 4.0, true)
		elif stage == 0:
			var prog := float(b["unbolt"])
			if prog > 0.01:
				_bolt_arena.draw_arc(bp, 25.0, -PI * 0.5, -PI * 0.5 - prog * TAU, 32, Color(0.35, 0.92, 1.0), 4.0, true)
			else:
				_bolt_arena.draw_arc(bp, 26.0, -0.4, -2.0, 12, Color(0.75, 0.88, 1.0, 0.45), 2.0, true)
			if i == active_bolt_idx:
				_draw_wrench_arm(bp, float(b["angle"]))
		elif stage == 2:
			if is_target:
				var pulse := 0.5 + 0.5 * sin(anim_time * 7.0)
				_bolt_arena.draw_arc(bp, 28.0 + pulse * 4.0, 0, TAU, 32, Color(1.0, 0.85, 0.25, 0.85), 2.5, true)
				_bolt_arena.draw_string(ThemeDB.fallback_font, bp + Vector2(-18, -32), "NEXT", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.GOLD)
				var t := float(b["tighten"])
				if t > 0.01:
					var col := Color(0.35, 0.78, 1.0)
					if t >= _perf_min and t <= _perf_max:
						col = Color.GOLD
					elif t >= _ok_min and t <= _ok_max:
						col = Color(0.28, 0.95, 0.45)
					elif t > _ok_max:
						col = Color(0.95, 0.25, 0.25)
					_bolt_arena.draw_arc(bp, 25.0, -PI * 0.5, -PI * 0.5 + clampf(t, 0.0, 1.0) * TAU, 32, col, 4.5, true)
				if i == active_bolt_idx:
					_draw_wrench_arm(bp, float(b["angle"]))

	if _flash_alpha > 0.01:
		_bolt_arena.draw_rect(Rect2(Vector2.ZERO, s), Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha * 0.30))

	# Spray mist droplets
	for p in _spray_particles:
		var t := float(p["age"]) / float(p["life"])
		_bolt_arena.draw_circle(p["pos"], float(p["r"]) * (0.7 + t * 1.4), Color(0.68, 0.94, 1.0, (1.0 - t) * 0.58))

	# Hand-held WD-40 spray can following cursor
	if _spray_mode and stage == 0:
		_draw_spray_can(_spray_pos)
	_bolt_arena.draw_rect(Rect2(Vector2.ZERO, s), Color(0.35, 0.42, 0.54), false, 2.0)

func _draw_spray_can(nozzle_tip: Vector2) -> void:
	# Straw tip sits at cursor so aiming onto the seized bolt feels exact
	var dir := Vector2(0.86, 0.50).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var straw_base := nozzle_tip + dir * 24.0
	var cap_center := straw_base + dir * 8.0
	var can_top := cap_center + dir * 8.0
	var can_bot := can_top + dir * 56.0

	# Thin red nozzle straw
	_bolt_arena.draw_line(nozzle_tip, straw_base, Color(0.95, 0.22, 0.18), 2.5, true)
	# Crosshair hint ring around straw tip
	var tip_col := Color(0.35, 0.95, 1.0, 0.95) if _spray_held else Color(1.0, 1.0, 1.0, 0.55)
	_bolt_arena.draw_arc(nozzle_tip, 9.0, 0.0, TAU, 16, tip_col, 1.5, true)

	# Red spray cap
	var cap_pts := PackedVector2Array([
		straw_base - perp * 7.0,
		can_top - perp * 11.0,
		can_top + perp * 11.0,
		straw_base + perp * 7.0,
	])
	_bolt_arena.draw_colored_polygon(cap_pts, Color(0.88, 0.18, 0.16))

	# Blue WD-40 can body
	var body_pts := PackedVector2Array([
		can_top - perp * 14.0,
		can_bot - perp * 14.0,
		can_bot + perp * 14.0,
		can_top + perp * 14.0,
	])
	_bolt_arena.draw_colored_polygon(body_pts, Color(0.08, 0.28, 0.72))
	_bolt_arena.draw_polyline(PackedVector2Array([body_pts[0], body_pts[1], body_pts[2], body_pts[3], body_pts[0]]), Color(0.75, 0.85, 1.0), 1.5, true)

	# Yellow band
	var b0 := can_top + dir * 14.0
	var b1 := can_top + dir * 32.0
	var band_pts := PackedVector2Array([
		b0 - perp * 13.5,
		b1 - perp * 13.5,
		b1 + perp * 13.5,
		b0 + perp * 13.5,
	])
	_bolt_arena.draw_colored_polygon(band_pts, Color(0.98, 0.82, 0.12))

func _draw_part_disc(center: Vector2, is_old: bool, alpha: float) -> void:
	var fill := Color(0.36, 0.30, 0.25, alpha) if is_old else Color(0.28, 0.54, 0.68, alpha)
	var border := Color(0.62, 0.48, 0.35, alpha) if is_old else Color(0.65, 0.92, 1.0, alpha)
	if mode == "wheel":
		_bolt_arena.draw_circle(center, 52.0, fill)
		_bolt_arena.draw_arc(center, 52.0, 0, TAU, 32, border, 3.0, true)
		_bolt_arena.draw_circle(center, 18.0, Color(0.10, 0.12, 0.16, alpha))
	else:
		var r := Rect2(center - Vector2(54, 46), Vector2(108, 92))
		_bolt_arena.draw_rect(r, fill)
		_bolt_arena.draw_rect(r, border, false, 2.5)
	if is_old:
		_bolt_arena.draw_line(center + Vector2(-24, -18), center + Vector2(6, 4), Color(0.18, 0.10, 0.08, alpha), 3.0)
		_bolt_arena.draw_line(center + Vector2(6, 4), center + Vector2(26, 22), Color(0.18, 0.10, 0.08, alpha), 2.5)
		_bolt_arena.draw_string(ThemeDB.fallback_font, center + Vector2(-18, 6), "OLD", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.78, 0.62, alpha))
	else:
		_bolt_arena.draw_string(ThemeDB.fallback_font, center + Vector2(-18, 6), "NEW", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.88, 1.0, 0.95, alpha))

func _draw_wrench_arm(bolt_pos: Vector2, angle: float) -> void:
	var dir := Vector2(cos(angle), sin(angle))
	var handle_end := bolt_pos + dir * 68.0
	var col := Color(0.95, 0.78, 0.18) if has_impact_wrench else Color(0.80, 0.85, 0.92)
	_bolt_arena.draw_line(bolt_pos, handle_end, Color(0, 0, 0, 0.45), 11.0, true)
	_bolt_arena.draw_line(bolt_pos, handle_end, col, 7.0, true)
	_bolt_arena.draw_circle(handle_end, 6.0, col.darkened(0.25))

func _draw_torque_bar() -> void:
	var s := _torque_bar.size
	_torque_bar.draw_rect(Rect2(Vector2.ZERO, s), Color(0.10, 0.12, 0.16))
	var ok_r := Rect2(Vector2(_ok_min * s.x, 3), Vector2((_ok_max - _ok_min) * s.x, s.y - 6))
	var pf_r := Rect2(Vector2(_perf_min * s.x, 3), Vector2((_perf_max - _perf_min) * s.x, s.y - 6))
	var ov_r := Rect2(Vector2(_ok_max * s.x, 3), Vector2((1.0 - _ok_max) * s.x, s.y - 6))
	_torque_bar.draw_rect(ok_r, Color(0.18, 0.76, 0.36, 0.85))
	_torque_bar.draw_rect(pf_r, Color(0.98, 0.82, 0.18, 0.95))
	_torque_bar.draw_rect(ov_r, Color(0.88, 0.22, 0.22, 0.75))

	var idx := _get_current_torque_bolt_idx()
	var t := clampf(float(bolts[idx]["tighten"]), 0.0, 1.0) if idx != -1 else 0.0
	var fill_w := t * s.x
	_torque_bar.draw_rect(Rect2(Vector2(fill_w - 3, 0), Vector2(6, s.y)), Color.WHITE)
	_torque_bar.draw_rect(Rect2(Vector2.ZERO, s), Color(0.45, 0.54, 0.66), false, 2.0)
	_torque_bar.draw_string(ThemeDB.fallback_font, Vector2(12, s.y * 0.68), "TORQUE: %d%%" % int(round(t * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

# ===========================================================================
# WIRE MODE
# ===========================================================================

func _build_wire_ui(parent: VBoxContainer) -> void:
	if part_cost >= 300.0:
		wire_count = 5
	elif part_cost >= 150.0:
		wire_count = 4
	else:
		wire_count = 3

	title_label.text = "⚡ Rewire " + part_display_name

	_wire_stage_container = VBoxContainer.new()
	_wire_stage_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wire_stage_container.add_theme_constant_override("separation", 10)
	parent.add_child(_wire_stage_container)

	_enter_wire_stage(0)

func _clear_wire_container() -> void:
	for c in _wire_stage_container.get_children():
		c.queue_free()

func _enter_wire_stage(new_stage: int) -> void:
	stage = new_stage
	_update_stepper()
	_clear_wire_container()

	if stage == 0:
		_unclip_tabs = [false, false]
		_old_harness_removed = false
		subtitle_label.text = "Click both yellow locking tabs to release the old harness, then pull it out!"
		_unclip_canvas = Control.new()
		_unclip_canvas.custom_minimum_size = Vector2(540, 260)
		_unclip_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_unclip_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
		_unclip_canvas.draw.connect(_draw_unclip_canvas)
		_unclip_canvas.gui_input.connect(_on_unclip_input)
		_wire_stage_container.add_child(_unclip_canvas)
	elif stage == 1:
		subtitle_label.text = "Drag (or click) each left pin to its matching colour & pin label on the right!"
		_wire_status_label = Label.new()
		_wire_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_wire_status_label.text = "Connected: 0 / %d" % wire_count
		_wire_stage_container.add_child(_wire_status_label)

		_wire_arena = Control.new()
		_wire_arena.custom_minimum_size = Vector2(520, wire_count * 48 + 20)
		_wire_arena.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_wire_arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_wire_stage_container.add_child(_wire_arena)

		_wire_canvas = Control.new()
		_wire_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
		_wire_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_wire_canvas.draw.connect(_draw_wires)
		_wire_arena.add_child(_wire_canvas)

		var hbox := HBoxContainer.new()
		hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
		hbox.add_theme_constant_override("separation", 190)
		hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		_wire_arena.add_child(hbox)

		var left_col := VBoxContainer.new()
		left_col.add_theme_constant_override("separation", 10)
		left_col.alignment = BoxContainer.ALIGNMENT_CENTER
		hbox.add_child(left_col)

		var right_col := VBoxContainer.new()
		right_col.add_theme_constant_override("separation", 10)
		right_col.alignment = BoxContainer.ALIGNMENT_CENTER
		hbox.add_child(right_col)

		right_color_indices.clear()
		for i in range(wire_count):
			right_color_indices.append(i)
		right_color_indices.shuffle()

		left_buttons.clear()
		right_buttons.clear()
		matched_pairs.clear()
		selected_left_idx = -1
		_dragging_wire_left = -1

		for i in range(wire_count):
			var c_info: Dictionary = WIRE_COLORS[i]
			var lbtn := Button.new()
			lbtn.text = "%s [%s] ●" % [c_info["name"], c_info["pin"]]
			lbtn.custom_minimum_size = Vector2(150, 38)
			lbtn.modulate = (c_info["color"] as Color).lightened(0.25)
			lbtn.pressed.connect(_on_left_wire_pressed.bind(i))
			lbtn.gui_input.connect(_on_left_wire_gui_input.bind(i))
			left_col.add_child(lbtn)
			left_buttons.append(lbtn)

			var rc_info: Dictionary = WIRE_COLORS[int(right_color_indices[i])]
			var rbtn := Button.new()
			rbtn.text = "● [%s] %s" % [rc_info["pin"], rc_info["name"]]
			rbtn.custom_minimum_size = Vector2(150, 38)
			rbtn.modulate = (rc_info["color"] as Color).lightened(0.25)
			rbtn.pressed.connect(_on_right_wire_pressed.bind(i))
			right_col.add_child(rbtn)
			right_buttons.append(rbtn)
	elif stage == 2:
		_continuity_progress = 0.0
		subtitle_label.text = "Testing circuit continuity & voltage..."
		_set_feedback("Running 12.4V sweep...", Color(0.50, 0.90, 1.0))
		_wire_arena = Control.new()
		_wire_arena.custom_minimum_size = Vector2(520, wire_count * 48 + 20)
		_wire_arena.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_wire_arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_wire_stage_container.add_child(_wire_arena)

		_wire_canvas = Control.new()
		_wire_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
		_wire_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_wire_canvas.draw.connect(_draw_continuity_sweep)
		_wire_arena.add_child(_wire_canvas)

func _get_unclip_rects(s: Vector2) -> Dictionary:
	var c := s * 0.5
	return {
		"socket": Rect2(c + Vector2(-120, -34), Vector2(110, 68)),
		"plug": Rect2(c + Vector2(-8, -32), Vector2(118, 64)),
		"tab_top": Rect2(c + Vector2(-28, -56), Vector2(46, 22)),
		"tab_bot": Rect2(c + Vector2(-28, 34), Vector2(46, 22)),
	}

func _draw_unclip_canvas() -> void:
	var s := _unclip_canvas.size
	_unclip_canvas.draw_rect(Rect2(Vector2.ZERO, s), Color(0.08, 0.10, 0.14))
	var rs := _get_unclip_rects(s)
	var sock: Rect2 = rs["socket"]
	var plug: Rect2 = rs["plug"]
	var tt: Rect2 = rs["tab_top"]
	var tb: Rect2 = rs["tab_bot"]

	_unclip_canvas.draw_rect(sock, Color(0.20, 0.24, 0.30))
	_unclip_canvas.draw_rect(sock, Color(0.48, 0.56, 0.68), false, 2.0)
	_unclip_canvas.draw_string(ThemeDB.fallback_font, sock.position + Vector2(16, 40), "ECU SOCKET", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.90, 0.96))

	var shift := 58.0 if _old_harness_removed else 0.0
	var plug_r := Rect2(plug.position + Vector2(shift, 0), plug.size)
	_unclip_canvas.draw_rect(plug_r, Color(0.32, 0.26, 0.22))
	_unclip_canvas.draw_rect(plug_r, Color(0.85, 0.55, 0.32) if (bool(_unclip_tabs[0]) and bool(_unclip_tabs[1])) else Color(0.55, 0.48, 0.40), false, 2.5)
	_unclip_canvas.draw_string(ThemeDB.fallback_font, plug_r.position + Vector2(16, 38), "OLD LOOM", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.85, 0.68))

	for i in range(2):
		var tr: Rect2 = tt if i == 0 else tb
		var open := bool(_unclip_tabs[i])
		_unclip_canvas.draw_rect(tr, Color(0.18, 0.68, 0.34) if open else Color(0.92, 0.72, 0.16))
		_unclip_canvas.draw_rect(tr, Color.WHITE if not open else Color(0.55, 1.0, 0.65), false, 2.0)
		_unclip_canvas.draw_string(ThemeDB.fallback_font, tr.position + Vector2(6, 15), "OPEN" if open else "CLIP", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.08, 0.08, 0.10))

	if bool(_unclip_tabs[0]) and bool(_unclip_tabs[1]) and not _old_harness_removed:
		_unclip_canvas.draw_string(ThemeDB.fallback_font, plug_r.position + Vector2(8, -12), "CLICK TO PULL OUT →", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.GOLD)

func _on_unclip_input(event: InputEvent) -> void:
	if finished or stage != 0:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var rs := _get_unclip_rects(_unclip_canvas.size)
		if not bool(_unclip_tabs[0]) and (rs["tab_top"] as Rect2).grow(8.0).has_point(event.position):
			_unclip_tabs[0] = true
			Global.play_sound("plug_clip", 0.07)
			_set_feedback("Top locking tab released!", Color(0.55, 0.95, 0.65))
		elif not bool(_unclip_tabs[1]) and (rs["tab_bot"] as Rect2).grow(8.0).has_point(event.position):
			_unclip_tabs[1] = true
			Global.play_sound("plug_clip", 0.07, 1.08)
			_set_feedback("Bottom locking tab released!", Color(0.55, 0.95, 0.65))
		elif bool(_unclip_tabs[0]) and bool(_unclip_tabs[1]) and (rs["plug"] as Rect2).grow(12.0).has_point(event.position):
			_old_harness_removed = true
			Global.play_sound("part_clunk", 0.05)
			_set_feedback("Old harness removed! Match the new wires.", Color(0.45, 0.92, 1.0))
			_enter_wire_stage(1)
			return
		_unclip_canvas.queue_redraw()

func _on_left_wire_pressed(left_idx: int) -> void:
	if finished or stage != 1 or matched_pairs.has(left_idx):
		return
	selected_left_idx = left_idx
	for i in range(left_buttons.size()):
		if matched_pairs.has(i):
			continue
		var ci: Dictionary = WIRE_COLORS[i]
		left_buttons[i].text = ("> %s [%s] ●" if i == left_idx else "%s [%s] ●") % [ci["name"], ci["pin"]]

func _on_left_wire_gui_input(event: InputEvent, left_idx: int) -> void:
	if finished or stage != 1 or matched_pairs.has(left_idx):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging_wire_left = left_idx
			selected_left_idx = left_idx
			_drag_wire_pos = get_global_mouse_position()
			_wire_canvas.queue_redraw()

func _input(event: InputEvent) -> void:
	if finished or mode != "wire" or stage != 1 or _dragging_wire_left == -1:
		return
	if event is InputEventMouseMotion:
		_drag_wire_pos = event.global_position
		if is_instance_valid(_wire_canvas):
			_wire_canvas.queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var drop_pos: Vector2 = event.global_position
		var released_left := _dragging_wire_left
		_dragging_wire_left = -1
		for r_idx in range(right_buttons.size()):
			var rbtn: Button = right_buttons[r_idx]
			if rbtn.get_global_rect().grow(10.0).has_point(drop_pos):
				selected_left_idx = released_left
				_on_right_wire_pressed(r_idx)
				break
		if is_instance_valid(_wire_canvas):
			_wire_canvas.queue_redraw()

func _on_right_wire_pressed(right_idx: int) -> void:
	if finished or stage != 1 or selected_left_idx == -1:
		return
	for l_idx in matched_pairs.keys():
		if matched_pairs[l_idx] == right_idx:
			return

	var expected_color := selected_left_idx
	var actual_color := int(right_color_indices[right_idx])
	if expected_color == actual_color:
		matched_pairs[selected_left_idx] = right_idx
		left_buttons[selected_left_idx].disabled = true
		right_buttons[right_idx].disabled = true
		var ci: Dictionary = WIRE_COLORS[expected_color]
		left_buttons[selected_left_idx].text = "%s [%s] ✓" % [ci["name"], ci["pin"]]
		selected_left_idx = -1
		Global.play_sound("plug_clip", 0.06, 1.1)
		_set_feedback("Wire Connected!", Color(0.42, 1.0, 0.55))
		_wire_status_label.text = "Connected: %d / %d" % [matched_pairs.size(), wire_count]
		_wire_canvas.queue_redraw()
		if matched_pairs.size() >= wire_count:
			_enter_wire_stage(2)
	else:
		misses += 1
		selected_left_idx = -1
		Global.play_sound("spark", 0.08)
		_trigger_shake(8.0, 0.24)
		var rbtn: Button = right_buttons[right_idx]
		var spark_pt := (rbtn.global_position + Vector2(0, rbtn.size.y * 0.5)) - _wire_canvas.global_position
		for _s in range(10):
			var ang := randf() * TAU
			var spd := randf_range(50.0, 140.0)
			_spark_particles.append({"pos": spark_pt, "vel": Vector2(cos(ang), sin(ang)) * spd, "life": 0.35})
		for i in range(left_buttons.size()):
			if not matched_pairs.has(i):
				var ci: Dictionary = WIRE_COLORS[i]
				left_buttons[i].text = "%s [%s] ●" % [ci["name"], ci["pin"]]
		_set_feedback("SHORT! Wrong Pin (+15m, +5 Energy)", Color(1.0, 0.42, 0.42))

func _draw_bezier_wire(canvas: Control, start_pt: Vector2, end_pt: Vector2, col: Color, width: float = 6.5) -> void:
	var ctrl_off := maxf(48.0, absf(end_pt.x - start_pt.x) * 0.42)
	var c1 := start_pt + Vector2(ctrl_off, 14.0)
	var c2 := end_pt + Vector2(-ctrl_off, 14.0)
	var pts := PackedVector2Array()
	var steps := 24
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var u := 1.0 - t
		var p := u * u * u * start_pt + 3.0 * u * u * t * c1 + 3.0 * u * t * t * c2 + t * t * t * end_pt
		pts.append(p)
	canvas.draw_polyline(pts, col, width, true)
	canvas.draw_polyline(pts, col.lightened(0.45), width * 0.32, true)
	canvas.draw_circle(start_pt, 6.0, col.lightened(0.2))
	canvas.draw_circle(end_pt, 6.0, col.lightened(0.2))

func _draw_wires() -> void:
	var origin := _wire_canvas.global_position
	for l_idx in matched_pairs.keys():
		var r_idx := int(matched_pairs[l_idx])
		var lbtn: Button = left_buttons[l_idx]
		var rbtn: Button = right_buttons[r_idx]
		var s_pt := (lbtn.global_position + Vector2(lbtn.size.x, lbtn.size.y * 0.5)) - origin
		var e_pt := (rbtn.global_position + Vector2(0, rbtn.size.y * 0.5)) - origin
		_draw_bezier_wire(_wire_canvas, s_pt, e_pt, WIRE_COLORS[int(l_idx)]["color"])

	if _dragging_wire_left != -1 and _dragging_wire_left < left_buttons.size():
		var lbtn: Button = left_buttons[_dragging_wire_left]
		var s_pt := (lbtn.global_position + Vector2(lbtn.size.x, lbtn.size.y * 0.5)) - origin
		var e_pt := _drag_wire_pos - origin
		_draw_bezier_wire(_wire_canvas, s_pt, e_pt, WIRE_COLORS[_dragging_wire_left]["color"], 5.5)

	for sp in _spark_particles:
		var life := clampf(float(sp["life"]) / 0.35, 0.0, 1.0)
		_wire_canvas.draw_circle(sp["pos"] as Vector2, 3.5 * life, Color(1.0, 0.92, 0.35, life))

func _draw_continuity_sweep() -> void:
	var s := _wire_canvas.size
	_wire_canvas.draw_rect(Rect2(Vector2.ZERO, s), Color(0.08, 0.11, 0.15))
	for i in range(wire_count):
		var y := (float(i) + 1.0) * s.y / float(wire_count + 1)
		var start_pt := Vector2(40, y)
		var end_pt := Vector2(s.x - 40, y)
		var col: Color = WIRE_COLORS[i]["color"]
		_wire_canvas.draw_line(start_pt, end_pt, col.darkened(0.35), 6.0, true)
		var pulse_x := lerpf(start_pt.x, end_pt.x, clampf(_continuity_progress, 0.0, 1.0))
		_wire_canvas.draw_line(start_pt, Vector2(pulse_x, y), col.lightened(0.35), 6.0, true)
		_wire_canvas.draw_circle(Vector2(pulse_x, y), 9.0, Color(0.85, 1.0, 0.95))
	var badge := "CONTINUITY: 12.4V OK ✓" if _continuity_progress >= 0.98 else "CHECKING %d%%..." % int(round(_continuity_progress * 100.0))
	_wire_canvas.draw_string(ThemeDB.fallback_font, Vector2(s.x * 0.5 - 88, 28), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.42, 1.0, 0.58))

# ===========================================================================
# PROCESS & INPUT
# ===========================================================================

func _process(delta: float) -> void:
	anim_time += delta
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 2.8)
		if is_instance_valid(_bolt_arena):
			_bolt_arena.queue_redraw()

	if _shake_time > 0.0 and is_instance_valid(panel):
		_shake_time = maxf(0.0, _shake_time - delta)
		if _shake_time > 0.0:
			panel.position = panel_base_pos + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake_strength * (_shake_time / 0.25)
		else:
			panel.position = panel_base_pos

	if finished:
		return

	if mode == "wire":
		if not _spark_particles.is_empty():
			var alive := []
			for sp in _spark_particles:
				sp["life"] = float(sp["life"]) - delta
				if float(sp["life"]) > 0.0:
					sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * delta
					alive.append(sp)
			_spark_particles = alive
			if is_instance_valid(_wire_canvas):
				_wire_canvas.queue_redraw()
		if stage == 2:
			_continuity_progress = minf(1.0, _continuity_progress + delta * 1.45)
			if is_instance_valid(_wire_canvas):
				_wire_canvas.queue_redraw()
			if _continuity_progress >= 1.0:
				_set_feedback("CONTINUITY: 12.4V OK ✓", Color(0.42, 1.0, 0.58))
				Global.play_sound("chime", 0.03)
				_finish_minigame()
		return

	# Hand-held WD-40 spray stream & bolt soaking loop
	if _spray_mode and stage == 0:
		if _spray_held:
			_spray_spawn_timer -= delta
			_spray_sfx_timer -= delta
			if _spray_sfx_timer <= 0.0:
				_spray_sfx_timer = 0.11
				Global.play_sound("fluid", 0.09, 1.85)
			if _spray_spawn_timer <= 0.0:
				_spray_spawn_timer = 0.018
				var base_dir := Vector2(-0.86, -0.50).normalized()
				for _i in range(2):
					var spread := randf_range(-0.32, 0.32)
					var v := base_dir.rotated(spread) * randf_range(95.0, 185.0)
					_spray_particles.append({"pos": _spray_pos, "vel": v, "r": randf_range(2.5, 5.0), "age": 0.0, "life": randf_range(0.18, 0.34)})
			# Check if spraying over any seized bolt
			var hit_any := false
			for b in bolts:
				if bool(b["rusty"]):
					var bp: Vector2 = b["pos"]
					if _spray_pos.distance_to(bp) <= 48.0:
						hit_any = true
						b["spray_prog"] = minf(1.0, float(b.get("spray_prog", 0.0)) + delta * 0.80)
						if float(b["spray_prog"]) >= 1.0:
							b["rusty"] = false
							b["rust_hits"] = 0
							Global.play_sound("plug_clip", 0.06, 0.92)
							_flash_color = Color(0.35, 0.88, 1.0)
							_flash_alpha = 0.65
							_set_feedback("Rust soaked loose! Ready to undo the bolt.", Color(0.45, 0.94, 1.0))
							if not _has_rusty_bolt():
								_set_spray_mode(false)
							break
			if hit_any and is_instance_valid(_bolt_arena):
				_bolt_arena.queue_redraw()

	if not _spray_particles.is_empty():
		for i in range(_spray_particles.size() - 1, -1, -1):
			var p: Dictionary = _spray_particles[i]
			p["age"] = float(p["age"]) + delta
			if float(p["age"]) >= float(p["life"]):
				_spray_particles.remove_at(i)
			else:
				p["pos"] = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
				p["vel"] = (p["vel"] as Vector2) * (1.0 - clampf(delta * 3.5, 0.0, 1.0))
				_spray_particles[i] = p
		if is_instance_valid(_bolt_arena):
			_bolt_arena.queue_redraw()

	# Electric Impact Wrench hold-to-zip loop
	if has_impact_wrench:
		if stage == 0:
			var idx := active_bolt_idx if _mouse_held_bolt else (_get_next_unremoved_bolt_idx() if _holding_space else -1)
			if idx != -1 and not bool(bolts[idx]["removed"]):
				var b: Dictionary = bolts[idx]
				active_bolt_idx = idx
				if bool(b["rusty"]):
					b["rust_hold"] = float(b["rust_hold"]) + delta
					b["angle"] = float(b["angle"]) + sin(anim_time * 80.0) * 0.08
					_ratchet_accum += delta
					if _ratchet_accum >= 0.08:
						_ratchet_accum = 0.0
						Global.play_sound("ratchet", 0.1, 0.72)
					if float(b["rust_hold"]) >= 0.35:
						b["rusty"] = false
						_set_feedback("Impact wrench broke rust free!", Color(0.45, 0.90, 1.0))
				else:
					b["angle"] = float(b["angle"]) - delta * 18.0
					b["unbolt"] = clampf(float(b["unbolt"]) + delta * 1.8, 0.0, 1.0)
					_ratchet_accum += delta
					if _ratchet_accum >= 0.075:
						_ratchet_accum = 0.0
						Global.play_sound("ratchet", 0.08, lerpf(1.0, 1.38, float(b["unbolt"])))
					if float(b["unbolt"]) >= 1.0:
						_pop_bolt_out(idx)
				if is_instance_valid(_bolt_arena):
					_bolt_arena.queue_redraw()
		elif stage == 2:
			var idx := _get_current_torque_bolt_idx()
			if idx != -1 and (_mouse_held_bolt or _holding_space):
				var b: Dictionary = bolts[idx]
				active_bolt_idx = idx
				b["angle"] = float(b["angle"]) + delta * 16.0
				b["tighten"] = clampf(float(b["tighten"]) + delta * 0.95, 0.0, 1.08)
				_ratchet_accum += delta
				if _ratchet_accum >= 0.085:
					_ratchet_accum = 0.0
					Global.play_sound("ratchet", 0.06, lerpf(0.95, 1.42, clampf(float(b["tighten"]), 0.0, 1.0)))
				if float(b["tighten"]) > _ok_max:
					_overtorque_bolt(idx)
				if is_instance_valid(_bolt_arena):
					_bolt_arena.queue_redraw()
				if is_instance_valid(_torque_bar):
					_torque_bar.queue_redraw()
	elif stage == 1 or stage == 2:
		if is_instance_valid(_bolt_arena):
			_bolt_arena.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if finished or mode == "wire":
		return
	if event is InputEventKey and not event.echo and event.keycode == KEY_SPACE:
		if has_impact_wrench:
			get_viewport().set_input_as_handled()
			if event.pressed:
				_holding_space = true
			else:
				_holding_space = false
				if stage == 2:
					_check_torque_release()
				active_bolt_idx = -1

func _finish_minigame() -> void:
	if finished:
		return
	finished = true
	cancel_btn.disabled = true
	if misses == 0:
		_set_feedback("PERFECT! (-20m, -5 Energy)", Color.GOLD)
		Global.play_sound("chime", 0.03)
	else:
		_set_feedback("Done (%d miss%s)" % [misses, "" if misses == 1 else "es"], Color(1.0, 0.80, 0.45))
	await get_tree().create_timer(0.6).timeout
	completed.emit(misses)
	queue_free()

func _on_cancel_pressed() -> void:
	if finished:
		return
	finished = true
	cancelled.emit()
	queue_free()
