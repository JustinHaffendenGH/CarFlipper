extends Control

signal completed(misses: int)
signal cancelled()

# Sprocket layout inside the 640x320 arena
const ARENA_SIZE := Vector2(640, 320)
const CAM_L_POS := Vector2(228, 92)
const CAM_R_POS := Vector2(412, 92)
const CRANK_POS := Vector2(320, 238)
const CAM_R := 48.0
const CRANK_R := 36.0
const TENSIONER_POS := Vector2(396, 178)
const SCRAP_RECT := Rect2(20, 118, 96, 128)
const NEW_CHAIN_RECT := Rect2(524, 118, 96, 128)

var part_display_name: String = "Timing Chain"
var part_cost: float = 0.0
var misses: int = 0
var finished: bool = false
var has_impact_wrench: bool = false

# 4 steps: 0=Set TDC, 1=Release Tensioner & Swap Chain, 2=Pull Tensioner Pin, 3=Hand-Turn 720° Check
var stage: int = 0
var _swap_substep: int = 0 # 0=release tensioner, 1=remove old chain, 2=fit new chain

# Rotation / timing state (radians; 0 = aligned with TDC marker at -PI/2)
var _crank_angle: float = 0.0
var _cam_l_angle: float = 0.0
var _cam_r_angle: float = 0.0
var _cam_offset_err: float = 0.0 # intentional tooth misalignment if chain installed carelessly
var _chain_phase: float = 0.0
var _tdc_locked: bool = false

# Drag state
var _dragging_crank: bool = false
var _last_drag_angle: float = 0.0
var _ratchet_accum: float = 0.0
var _dragging_chain: bool = false
var _chain_drag_pos: Vector2 = Vector2.ZERO
var _old_chain_removed: bool = false
var _new_chain_installed: bool = false

# Tensioner state
var _tension_amount: float = 1.0 # 1.0 tight, 0.0 slack
var _tensioner_pin_pulled: bool = false
var _holding_tensioner: bool = false

# Step 3: 720° hand-turn verification
var _verify_accum_rad: float = 0.0
const VERIFY_TARGET_RAD := 4.0 * PI # 2 full crank turns = 1 full cam cycle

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
var _cancel_btn: Button = null
var _action_btn: Button = null

func setup(p_name: String, _p_tool: String, p_cost: float, _p_options: Dictionary = {}) -> void:
	part_display_name = p_name.replace("_", " ").capitalize()
	part_cost = p_cost

func _ready() -> void:
	has_impact_wrench = Global.has_upgrade("impact_wrench")
	# Start engine noticeably away from TDC so player actually aligns it
	_crank_angle = deg_to_rad(randf_range(115.0, 245.0))
	_cam_l_angle = _crank_angle * 0.5
	_cam_r_angle = _crank_angle * 0.5

	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.0, 0.0, 0.0, 0.76)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(700, 520)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.10, 0.12, 0.15, 0.98)
	psb.border_color = Color(0.36, 0.46, 0.58, 0.95)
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
	title.text = "⚙️ Replace " + part_display_name + " (DOHC Timing)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color.GOLD)
	vbox.add_child(title)

	# 4-step stepper
	var step_row := HBoxContainer.new()
	step_row.alignment = BoxContainer.ALIGNMENT_CENTER
	step_row.add_theme_constant_override("separation", 8)
	var names := ["1. Set TDC", "2. Swap Chain", "3. Tension", "4. 720° Check"]
	for i in range(names.size()):
		var lbl := Label.new()
		lbl.text = names[i]
		lbl.custom_minimum_size = Vector2(138, 26)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 13)
		step_row.add_child(lbl)
		_stepper_labels.append(lbl)
	vbox.add_child(step_row)

	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_subtitle_label.add_theme_font_size_override("font_size", 15)
	_subtitle_label.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))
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
	_feedback_label.add_theme_color_override("font_color", Color(0.68, 0.78, 0.88))
	_feedback_label.text = ""
	vbox.add_child(_feedback_label)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)

	_action_btn = Button.new()
	_action_btn.custom_minimum_size = Vector2(210, 36)
	_action_btn.focus_mode = Control.FOCUS_NONE
	_action_btn.visible = false
	_action_btn.pressed.connect(_on_action_btn_pressed)
	btn_row.add_child(_action_btn)

	_cancel_btn = Button.new()
	_cancel_btn.custom_minimum_size = Vector2(130, 36)
	_cancel_btn.focus_mode = Control.FOCUS_NONE
	_cancel_btn.text = "Cancel"
	_cancel_btn.pressed.connect(_on_cancel_pressed)
	btn_row.add_child(_cancel_btn)
	vbox.add_child(btn_row)

	_enter_stage(0)

func _update_stepper() -> void:
	for i in range(_stepper_labels.size()):
		var lbl := _stepper_labels[i]
		if i < stage:
			lbl.add_theme_color_override("font_color", Color(0.35, 0.95, 0.50))
			lbl.text = "✓ " + lbl.text.trim_prefix("✓ ")
		elif i == stage:
			lbl.add_theme_color_override("font_color", Color.GOLD)
		else:
			lbl.add_theme_color_override("font_color", Color(0.45, 0.50, 0.58))

func _enter_stage(new_stage: int) -> void:
	stage = new_stage
	_dragging_crank = false
	_dragging_chain = false
	_holding_tensioner = false
	_action_btn.visible = false
	_update_stepper()

	if stage == 0:
		_subtitle_label.text = "Drag the bottom CRANKSHAFT pulley clockwise until all 3 notches align with the TDC arrows!"
		_set_feedback("Tip: Watch the painted notches snap gold at top dead center.", Color(0.70, 0.80, 0.92))
	elif stage == 1:
		_swap_substep = 0
		_subtitle_label.text = "Hold the orange TENSIONER to slacken the old stretched chain!"
		_set_feedback("Slackening tension lets you safely lift the worn chain off the sprockets.", Color(0.95, 0.78, 0.42))
	elif stage == 2:
		_subtitle_label.text = "Click & pull the yellow LOCKING PIN on the new tensioner to tighten the chain!"
		_action_btn.text = "Pull Tensioner Pin"
		_action_btn.visible = true
		_set_feedback("Check colored master links sit right on the sprocket marks.", Color(0.45, 0.90, 1.0))
	elif stage == 3:
		_verify_accum_rad = 0.0
		_subtitle_label.text = "Hand-turn the CRANKSHAFT 2 full turns clockwise (720°) to verify zero valve binding!"
		_set_feedback("Turns completed: 0 / 2", Color(0.80, 0.88, 0.96))

	if is_instance_valid(_arena):
		_arena.queue_redraw()

func _set_feedback(msg: String, col: Color) -> void:
	if is_instance_valid(_feedback_label):
		_feedback_label.text = msg
		_feedback_label.add_theme_color_override("font_color", col)

func _trigger_flash(col: Color, alpha: float = 0.65) -> void:
	_flash_color = col
	_flash_alpha = alpha

func _trigger_shake(strength: float = 5.0, dur: float = 0.16) -> void:
	_shake_strength = strength
	_shake_timer = dur

func _is_at_tdc(angle: float, tol_deg: float = 7.0) -> bool:
	var diff := absf(wrapf(angle, -PI, PI))
	return diff <= deg_to_rad(tol_deg)

func _on_action_btn_pressed() -> void:
	if finished:
		return
	if stage == 2 and not _tensioner_pin_pulled:
		_pull_tensioner_pin()

func _pull_tensioner_pin() -> void:
	_tensioner_pin_pulled = true
	Global.play_sound("torque_click", 0.05, 1.05)
	_trigger_flash(Color(0.35, 0.95, 0.55), 0.55)
	_set_feedback("Tensioner snapped tight! Ready for 720° hand-turn check.", Color(0.45, 0.95, 0.58))
	_enter_stage(3)

func _on_arena_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if stage == 0 or stage == 3:
				if mb.position.distance_to(CRANK_POS) <= CRANK_R + 28.0:
					_dragging_crank = true
					var v := mb.position - CRANK_POS
					_last_drag_angle = atan2(v.y, v.x)
			elif stage == 1:
				if _swap_substep == 0:
					if mb.position.distance_to(TENSIONER_POS) <= 34.0:
						_holding_tensioner = true
						Global.play_sound("ratchet", 0.08, 0.85)
				elif _swap_substep == 1:
					if mb.position.distance_to(Vector2(320, 152)) <= 105.0:
						_dragging_chain = true
						_chain_drag_pos = mb.position
				elif _swap_substep == 2:
					if NEW_CHAIN_RECT.grow(24.0).has_point(mb.position):
						_dragging_chain = true
						_chain_drag_pos = mb.position
			elif stage == 2:
				if mb.position.distance_to(TENSIONER_POS) <= 38.0 and not _tensioner_pin_pulled:
					_pull_tensioner_pin()
		else:
			if _dragging_crank:
				_dragging_crank = false
			if _holding_tensioner:
				_holding_tensioner = false
			if _dragging_chain:
				_dragging_chain = false
				if stage == 1 and _swap_substep == 1:
					if SCRAP_RECT.grow(36.0).has_point(mb.position):
						_old_chain_removed = true
						_swap_substep = 2
						Global.play_sound("part_clunk", 0.06, 0.9)
						_subtitle_label.text = "Drag the shiny NEW CHAIN from the rack onto the 3 sprockets!"
						_set_feedback("Old stretched chain scrapped. Match the gold master links!", Color(0.45, 0.90, 1.0))
				elif stage == 1 and _swap_substep == 2:
					if mb.position.distance_to(Vector2(320, 152)) <= 135.0:
						_new_chain_installed = true
						_cam_l_angle = 0.0
						_cam_r_angle = 0.0
						_crank_angle = 0.0
						Global.play_sound("plug_clip", 0.05, 1.0)
						_trigger_flash(Color(0.35, 0.88, 1.0), 0.5)
						_enter_stage(2)
				_arena.queue_redraw()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging_chain:
			_chain_drag_pos = mm.position
			_arena.queue_redraw()
			return
		if _dragging_crank and (stage == 0 or stage == 3):
			var v := mm.position - CRANK_POS
			if v.length() < 12.0:
				return
			var ang := atan2(v.y, v.x)
			var delta_ang := wrapf(ang - _last_drag_angle, -PI, PI)
			_last_drag_angle = ang
			if delta_ang > 0.002:
				var speed_mult := 1.25 if has_impact_wrench else 1.0
				var step := delta_ang * speed_mult
				_crank_angle += step
				_cam_l_angle += step * 0.5
				_cam_r_angle += step * 0.5
				_chain_phase += step * 36.0
				_ratchet_accum += step
				if _ratchet_accum >= 0.48:
					_ratchet_accum = 0.0
					Global.play_sound("ratchet", 0.06, 0.95 + (0.18 if stage == 3 else 0.0))

				if stage == 0:
					var tol := 12.0 if has_impact_wrench else 8.0
					if _is_at_tdc(_crank_angle, tol) and _is_at_tdc(_cam_l_angle, tol + 4.0) and _is_at_tdc(_cam_r_angle, tol + 4.0):
						_crank_angle = 0.0
						_cam_l_angle = 0.0
						_cam_r_angle = 0.0
						_tdc_locked = true
						_dragging_crank = false
						Global.play_sound("chime", 0.04, 1.08)
						_trigger_flash(Color(0.35, 0.95, 0.52), 0.55)
						_enter_stage(1)
				elif stage == 3:
					_verify_accum_rad += step
					var turns := minf(2.0, _verify_accum_rad / (2.0 * PI))
					_set_feedback("Hand-turning smoothly... %.1f / 2.0 turns (zero binding)" % turns, Color(0.45, 0.92, 1.0))
					if _verify_accum_rad >= VERIFY_TARGET_RAD:
						_dragging_crank = false
						_crank_angle = 0.0
						_cam_l_angle = 0.0
						_cam_r_angle = 0.0
						_finish_minigame()
				_arena.queue_redraw()
			elif delta_ang < -0.02 and stage == 3:
				_trigger_shake(3.0, 0.1)
				_set_feedback("Rotate CLOCKWISE (↻) only so the tensioner doesn't slacken!", Color(1.0, 0.65, 0.25))

func _process(delta: float) -> void:
	_anim_time += delta
	_flash_alpha = maxf(0.0, _flash_alpha - delta * 2.4)
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)

	if stage == 1 and _swap_substep == 0 and _holding_tensioner:
		_tension_amount = maxf(0.0, _tension_amount - delta * 1.15)
		if _tension_amount <= 0.0:
			_holding_tensioner = false
			_swap_substep = 1
			Global.play_sound("bolt_pop", 0.06, 0.9)
			_subtitle_label.text = "Tension released! Drag the OLD worn chain off into the Scrap Bin!"
			_set_feedback("Chain is slack — pull it off the sprockets.", Color(0.95, 0.80, 0.42))
		_arena.queue_redraw()
	elif stage == 2 or stage == 3:
		_tension_amount = lerpf(_tension_amount, 1.0 if _tensioner_pin_pulled else 0.15, minf(1.0, delta * 9.0))

	if is_instance_valid(_arena):
		_arena.queue_redraw()

func _draw_arena() -> void:
	var shake_off := Vector2.ZERO
	if _shake_timer > 0.0:
		shake_off = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake_strength

	var bg := Rect2(Vector2.ZERO, ARENA_SIZE)
	_arena.draw_rect(bg, Color(0.07, 0.09, 0.12, 1.0), true)

	# Engine block silhouette
	var block_pts := PackedVector2Array([
		Vector2(158, 38) + shake_off,
		Vector2(482, 38) + shake_off,
		Vector2(458, 178) + shake_off,
		Vector2(382, 294) + shake_off,
		Vector2(258, 294) + shake_off,
		Vector2(182, 178) + shake_off,
	])
	_arena.draw_colored_polygon(block_pts, Color(0.13, 0.15, 0.19, 1.0))
	_arena.draw_polyline(PackedVector2Array([block_pts[0], block_pts[1], block_pts[2], block_pts[3], block_pts[4], block_pts[5], block_pts[0]]), Color(0.28, 0.34, 0.42), 2.5, true)

	# Scrap bin (left) & New chain rack (right)
	_draw_side_bin(SCRAP_RECT, "SCRAP", Color(0.42, 0.20, 0.16), stage == 1 and _swap_substep == 1)
	_draw_side_bin(NEW_CHAIN_RECT, "NEW\nCHAIN", Color(0.16, 0.34, 0.46), stage == 1 and _swap_substep == 2)

	# Draw sprockets
	_draw_sprocket(CAM_L_POS + shake_off, CAM_R, _cam_l_angle, "INTAKE", _is_at_tdc(_cam_l_angle, 9.0), 16)
	_draw_sprocket(CAM_R_POS + shake_off, CAM_R, _cam_r_angle, "EXHAUST", _is_at_tdc(_cam_r_angle, 9.0), 16)
	_draw_sprocket(CRANK_POS + shake_off, CRANK_R, _crank_angle, "CRANK", _is_at_tdc(_crank_angle, 9.0), 12)

	# Draw timing chain loop if installed
	var show_old := (stage == 0) or (stage == 1 and _swap_substep < 2 and not _old_chain_removed)
	var show_new := _new_chain_installed or (stage >= 2)
	if show_old:
		var old_col := Color(0.48, 0.36, 0.24)
		if _dragging_chain and _swap_substep == 1:
			_draw_chain_loop(_chain_drag_pos + shake_off, 0.55, old_col, true, 0.65)
		else:
			_draw_chain_loop(Vector2.ZERO + shake_off, 1.0 - _tension_amount, old_col, false, 1.0)
	elif show_new:
		_draw_chain_loop(Vector2.ZERO + shake_off, 1.0 - _tension_amount, Color(0.76, 0.82, 0.90), true, 1.0)
	elif stage == 1 and _swap_substep == 2 and not _new_chain_installed:
		var preview_center := _chain_drag_pos if _dragging_chain else NEW_CHAIN_RECT.get_center()
		_draw_chain_loop(preview_center - Vector2(320, 152), 0.3, Color(0.76, 0.82, 0.90), true, 0.9 if _dragging_chain else 0.7)

	# Tensioner assembly
	_draw_tensioner(TENSIONER_POS + shake_off)

	# Highlight active crank prompt ring
	if stage == 0 or stage == 3:
		var pulse := 0.5 + 0.5 * sin(_anim_time * 6.0)
		_arena.draw_arc(CRANK_POS + shake_off, CRANK_R + 12.0 + pulse * 4.0, 0.0, TAU, 36, Color(1.0, 0.84, 0.25, 0.75), 2.5, true)
		_arena.draw_arc(CRANK_POS + shake_off, CRANK_R + 22.0, -0.8, 0.6, 12, Color(0.45, 0.92, 1.0, 0.7), 2.0, true)

	if _flash_alpha > 0.01:
		_arena.draw_rect(bg, Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha * 0.28), true)
	_arena.draw_rect(bg, Color(0.32, 0.42, 0.54), false, 2.0)

func _draw_side_bin(rect: Rect2, label_txt: String, col: Color, highlight: bool) -> void:
	var pulse := 0.5 + 0.5 * sin(_anim_time * 6.0)
	_arena.draw_rect(rect, col.darkened(0.35), true)
	_arena.draw_rect(rect, Color.GOLD if highlight else col.lightened(0.25), false, 3.0 if highlight else 1.5)
	if highlight:
		_arena.draw_rect(rect.grow(3.0), Color(1.0, 0.85, 0.25, pulse * 0.55), false, 2.0)
	_arena.draw_string(ThemeDB.fallback_font, rect.position + Vector2(6, rect.size.y * 0.45), label_txt, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 12, 13, Color(0.88, 0.92, 0.98))

func _draw_sprocket(center: Vector2, rad: float, angle: float, label_txt: String, aligned: bool, teeth: int) -> void:
	# Fixed TDC pointer arrow directly above sprocket
	var tip := center + Vector2(0, -rad - 4.0)
	var arrow_col := Color(0.32, 0.96, 0.50) if aligned else Color(0.96, 0.76, 0.22)
	_arena.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-7, -11), tip + Vector2(7, -11)]), arrow_col)

	# Gear teeth
	for i in range(teeth):
		var a := angle + (float(i) / float(teeth)) * TAU
		var p0 := center + Vector2(cos(a), sin(a)) * (rad - 3.0)
		var p1 := center + Vector2(cos(a), sin(a)) * (rad + 5.0)
		_arena.draw_line(p0, p1, Color(0.62, 0.68, 0.76), 5.0)

	# Sprocket disc
	_arena.draw_circle(center, rad - 1.0, Color(0.24, 0.28, 0.34))
	_arena.draw_arc(center, rad - 1.0, 0.0, TAU, 36, Color(0.58, 0.64, 0.74), 2.0, true)
	# Spokes
	for s_i in range(3):
		var sa := angle + float(s_i) * (TAU / 3.0)
		_arena.draw_line(center, center + Vector2(cos(sa), sin(sa)) * (rad - 12.0), Color(0.14, 0.17, 0.22), 7.0)
	_arena.draw_circle(center, 11.0, Color(0.48, 0.54, 0.62))
	_arena.draw_circle(center, 5.0, Color(0.12, 0.14, 0.18))

	# Painted timing notch rotating with sprocket
	var n_ang := angle - PI * 0.5
	var n_pos := center + Vector2(cos(n_ang), sin(n_ang)) * (rad - 9.0)
	_arena.draw_circle(n_pos, 5.5, Color(0.32, 0.98, 0.52) if aligned else Color(1.0, 0.55, 0.18))

	_arena.draw_string(ThemeDB.fallback_font, center + Vector2(-36, rad + 18), label_txt, HORIZONTAL_ALIGNMENT_CENTER, 72, 11, Color(0.70, 0.78, 0.88))

func _draw_chain_loop(offset: Vector2, slack: float, col: Color, show_gold_links: bool, alpha: float) -> void:
	var c_l := CAM_L_POS + Vector2(-26, -34) + offset
	var c_r := CAM_R_POS + Vector2(26, -34) + offset
	var b_l := CRANK_POS + Vector2(-34, 4) + offset
	var b_r := CRANK_POS + Vector2(34, 4) + offset
	var sag_r := slack * 22.0
	var mid_r := (c_r + b_r) * 0.5 + Vector2(sag_r, 0.0)
	var mid_l := (c_l + b_l) * 0.5 + Vector2(-sag_r * 0.45, 0.0)

	var path := PackedVector2Array([c_l, c_r, mid_r, b_r, b_l, mid_l, c_l])
	var draw_col := Color(col.r, col.g, col.b, alpha)
	_arena.draw_polyline(path, draw_col, 6.0, true)

	# Individual animated chain links
	for i in range(path.size() - 1):
		var a := path[i]
		var b := path[i + 1]
		var seg_len := a.distance_to(b)
		var count := maxi(2, int(seg_len / 14.0))
		for k in range(count):
			var t := fmod((float(k) / float(count)) + (_chain_phase * 0.004), 1.0)
			var p := a.lerp(b, t)
			_arena.draw_circle(p, 2.3, draw_col.lightened(0.25))

	if show_gold_links:
		_arena.draw_circle(CAM_L_POS + Vector2(0, -CAM_R) + offset, 5.0, Color(1.0, 0.88, 0.22, alpha))
		_arena.draw_circle(CAM_R_POS + Vector2(0, -CAM_R) + offset, 5.0, Color(1.0, 0.88, 0.22, alpha))
		_arena.draw_circle(CRANK_POS + Vector2(0, CRANK_R) + offset, 5.0, Color(1.0, 0.88, 0.22, alpha))

func _draw_tensioner(pos: Vector2) -> void:
	var active_rel := (stage == 1 and _swap_substep == 0)
	var active_pin := (stage == 2 and not _tensioner_pin_pulled)
	var col := Color(0.96, 0.58, 0.18) if active_rel else (Color(1.0, 0.88, 0.25) if active_pin else Color(0.45, 0.52, 0.62))
	_arena.draw_rect(Rect2(pos - Vector2(18, 12), Vector2(36, 24)), col.darkened(0.28), true)
	_arena.draw_rect(Rect2(pos - Vector2(18, 12), Vector2(36, 24)), col, false, 2.5 if (active_rel or active_pin) else 1.5)
	if active_rel:
		_arena.draw_string(ThemeDB.fallback_font, pos + Vector2(-42, 26), "HOLD", HORIZONTAL_ALIGNMENT_CENTER, 84, 11, Color(1.0, 0.72, 0.30))
	elif active_pin:
		_arena.draw_line(pos + Vector2(10, -4), pos + Vector2(28, -16), Color(1.0, 0.90, 0.25), 3.0)
		_arena.draw_string(ThemeDB.fallback_font, pos + Vector2(-42, 26), "PULL PIN", HORIZONTAL_ALIGNMENT_CENTER, 84, 11, Color.GOLD)

func _finish_minigame() -> void:
	if finished:
		return
	finished = true
	_cancel_btn.disabled = true
	Global.play_sound("chime", 0.03)
	_trigger_flash(Color(0.32, 0.96, 0.52), 0.75)
	_set_feedback("TIMING OK ✓ — Zero valve binding! (-20m, -5 Energy)", Color.GOLD)
	await get_tree().create_timer(0.65).timeout
	completed.emit(misses)
	queue_free()

func _on_cancel_pressed() -> void:
	if finished:
		return
	finished = true
	cancelled.emit()
	queue_free()
