extends Control

signal completed(misses: int)
signal cancelled()

const MODEL_PATH := "res://models/clutch_assembly.glb"
const VP_SIZE := Vector2(676, 178)
const ARENA_SIZE := Vector2(676, 236)

const FLYWHEEL_CENTER := Vector2(338, 118)
const FLYWHEEL_R := 86.0
const BOLT_RING_R := 68.0
const SCRAP_RECT := Rect2(Vector2(20, 46), Vector2(100, 144))
const NEW_PARTS_RECT := Rect2(Vector2(556, 46), Vector2(100, 144))
const PEDAL_BOX_RECT := Rect2(Vector2(520, 22), Vector2(132, 192))

const TORQUE_MIN := 22.0
const TORQUE_GOLD_MIN := 24.0
const TORQUE_GOLD_MAX := 26.5
const TORQUE_MAX := 28.5
const TORQUE_OVER := 33.5

const BITE_MIN := 0.35
const BITE_MAX := 0.55
const BITE_HOLD_TARGET := 1.10

enum ToolType { SPANNER, IMPACT_DRIVER, TORQUE_WRENCH }

var part_id: String = "clutch_assembly"
var part_display_name: String = "Clutch Assembly"
var part_cost: float = 0.0
var misses: int = 0
var finished: bool = false
var has_impact_wrench: bool = false
var _mileage: int = 60000
var _source_type: String = "classified"

var _active_tool: int = ToolType.SPANNER

# 4 stages:
# 0 = Teardown (unwind 6 bolts CCW with Spanner / hold Impact Driver -> drag old PP to Scrap)
# 1 = Resurface & Pilot (scrub flywheel glazing -> seat Pilot Bearing)
# 2 = Align & Torque (fit disc -> center Alignment Tool -> CW Torque Wrench star-pattern -> pull tool)
# 3 = Mate & Bite Test (slide Bellhousing onto dowels -> floor & feather Clutch Pedal)
var stage: int = 0

# Stage 0
var _s0_substep: int = 0
var _bolt_removed: Array[bool] = [false, false, false, false, false, false]
var _bolt_unbolt: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _bolt_angle: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _bolt_rusty: Array[bool] = [false, false, false, false, false, false]
var _active_unbolt_idx: int = -1
var _has_drag_angle: bool = false
var _last_drag_angle: float = 0.0
var _tool_2d_angle: float = 0.0
var _ratchet_accum: float = 0.0
var _wrong_dir_cd: float = 0.0
var _dragging_old_clutch: bool = false
var _old_clutch_pos: Vector2 = FLYWHEEL_CENTER

# Stage 1
var _s1_substep: int = 0
var _resurface_progress: float = 0.0
var _scrubbing: bool = false
var _last_scrub_pos: Vector2 = Vector2.ZERO
var _scrub_sfx_cd: float = 0.0
var _heat_spots: Array[Dictionary] = []
var _pilot_seated: bool = false

# Stage 2
var _s2_substep: int = 0
var _dragging_new_disc: bool = false
var _new_disc_pos: Vector2 = NEW_PARTS_RECT.get_center()
var _disc_offset: Vector2 = Vector2(16.0, -12.0)
var _dragging_align: bool = false
var _bolt_torqued: Array[bool] = [false, false, false, false, false, false]
var _last_torqued_idx: int = -1
var _active_torque_idx: int = -1
var _torque_val: float = 0.0

# Stage 3
var _s3_substep: int = 0
var _trans_pos: Vector2 = Vector2(450, 118)
var _dragging_trans: bool = false
var _trans_drag_offset: Vector2 = Vector2.ZERO
var _pedal_travel: float = 0.0
var _pedal_floored_once: bool = false
var _holding_pedal: bool = false
var _dragging_pedal: bool = false
var _bite_hold_progress: float = 0.0

# 3D Preview refs (inspection only — clean & reliable like exhaust_minigame)
var _vp_container: SubViewportContainer = null
var _sub_vp: SubViewport = null
var _assembly_pivot: Node3D = null
var _flywheel_node: Node3D = null
var _pilot_node: Node3D = null
var _disc_node: Node3D = null
var _pp_node: Node3D = null
var _align_node: Node3D = null
var _bell_node: Node3D = null
var _bolt_nodes: Array[Node3D] = []
var _flywheel_mat: StandardMaterial3D = null
var _yaw: float = 0.35
var _pitch: float = -0.18
var _dragging_view: bool = false

# FX & particles
var _anim_time: float = 0.0
var _flash_alpha: float = 0.0
var _flash_color: Color = Color.GREEN
var _shake_timer: float = 0.0
var _shake_strength: float = 0.0
var _particles: Array[Dictionary] = []

# UI nodes
var _arena: Control = null
var _torque_bar: Control = null
var _stepper_labels: Array[Label] = []
var _subtitle_label: Label = null
var _feedback_label: Label = null
var _spanner_btn: Button = null
var _impact_btn: Button = null
var _torque_btn: Button = null
var _cancel_btn: Button = null

func setup(p_name: String, _p_tool: String, p_cost: float, p_options: Dictionary = {}) -> void:
	part_id = p_name
	part_display_name = p_name.replace("_", " ").capitalize()
	part_cost = p_cost
	_mileage = int(p_options.get("mileage", 60000))
	_source_type = str(p_options.get("source_type", "classified"))

func _ready() -> void:
	has_impact_wrench = Global.has_upgrade("impact_wrench")
	_active_tool = ToolType.IMPACT_DRIVER if has_impact_wrench else ToolType.SPANNER

	var rust_chance := clampf(float(_mileage) / 140000.0, 0.25, 0.80)
	if _source_type in ["barn_find", "salvage_auction"]:
		rust_chance = 0.85
	for i in range(6):
		_bolt_rusty[i] = (not has_impact_wrench) and (randf() < rust_chance)

	var ang := randf_range(0.0, TAU)
	var dist := randf_range(14.0, 20.0)
	_disc_offset = Vector2(cos(ang), sin(ang)) * dist

	for i in range(14):
		var a := randf_range(0.0, TAU)
		var rad := randf_range(34.0, 74.0)
		_heat_spots.append({"offset": Vector2(cos(a), sin(a)) * rad, "r": randf_range(6.0, 12.0)})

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
	panel.custom_minimum_size = Vector2(736, 650)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.09, 0.11, 0.15, 0.98)
	psb.border_color = Color(0.92, 0.62, 0.24, 0.92)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", psb)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "⚙️ Replace %s — Clutch & Flywheel Service" % part_display_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36))
	vbox.add_child(title)

	var step_row := HBoxContainer.new()
	step_row.alignment = BoxContainer.ALIGNMENT_CENTER
	step_row.add_theme_constant_override("separation", 10)
	for step_name in ["1. Teardown", "2. Resurface & Pilot", "3. Align & Torque", "4. Mate & Bite Test"]:
		var lbl := Label.new()
		lbl.text = step_name
		lbl.custom_minimum_size = Vector2(154, 22)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 13)
		step_row.add_child(lbl)
		_stepper_labels.append(lbl)
	vbox.add_child(step_row)

	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_subtitle_label.add_theme_font_size_override("font_size", 13)
	_subtitle_label.add_theme_color_override("font_color", Color(0.86, 0.91, 0.97))
	vbox.add_child(_subtitle_label)

	# 3D Inspection Preview at top (like exhaust_minigame.gd)
	var vp_frame := PanelContainer.new()
	vp_frame.custom_minimum_size = VP_SIZE
	vp_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var vp_style := StyleBoxFlat.new()
	vp_style.bg_color = Color(0.05, 0.06, 0.09)
	vp_style.border_color = Color(0.24, 0.30, 0.40)
	vp_style.set_border_width_all(1)
	vp_style.set_corner_radius_all(6)
	vp_frame.add_theme_stylebox_override("panel", vp_style)
	vbox.add_child(vp_frame)

	_vp_container = SubViewportContainer.new()
	_vp_container.custom_minimum_size = VP_SIZE
	_vp_container.stretch = true
	_vp_container.gui_input.connect(_on_vp_gui_input)
	vp_frame.add_child(_vp_container)
	_build_3d_preview()

	# Interactive 2D Work Arena
	_arena = Control.new()
	_arena.custom_minimum_size = ARENA_SIZE
	_arena.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_arena.mouse_filter = Control.MOUSE_FILTER_STOP
	_arena.draw.connect(_draw_arena)
	_arena.gui_input.connect(_on_arena_input)
	vbox.add_child(_arena)

	# Dedicated Torque Bar
	_torque_bar = Control.new()
	_torque_bar.custom_minimum_size = Vector2(620, 28)
	_torque_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_torque_bar.visible = false
	_torque_bar.draw.connect(_draw_torque_bar)
	vbox.add_child(_torque_bar)

	# Tool selector bar
	var tool_row := HBoxContainer.new()
	tool_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tool_row.add_theme_constant_override("separation", 10)
	vbox.add_child(tool_row)

	_spanner_btn = Button.new()
	_spanner_btn.text = "🔧 Spanner"
	_spanner_btn.custom_minimum_size = Vector2(150, 30)
	_spanner_btn.focus_mode = Control.FOCUS_NONE
	_spanner_btn.pressed.connect(_select_tool.bind(ToolType.SPANNER))
	tool_row.add_child(_spanner_btn)

	_impact_btn = Button.new()
	_impact_btn.text = "⚡ Impact Driver" if has_impact_wrench else "🔒 Impact Driver"
	_impact_btn.custom_minimum_size = Vector2(165, 30)
	_impact_btn.focus_mode = Control.FOCUS_NONE
	_impact_btn.disabled = not has_impact_wrench
	_impact_btn.pressed.connect(_select_tool.bind(ToolType.IMPACT_DRIVER))
	tool_row.add_child(_impact_btn)

	_torque_btn = Button.new()
	_torque_btn.text = "📏 Torque Wrench"
	_torque_btn.custom_minimum_size = Vector2(165, 30)
	_torque_btn.focus_mode = Control.FOCUS_NONE
	_torque_btn.pressed.connect(_select_tool.bind(ToolType.TORQUE_WRENCH))
	tool_row.add_child(_torque_btn)

	_feedback_label = Label.new()
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_font_size_override("font_size", 13)
	_feedback_label.add_theme_color_override("font_color", Color(0.72, 0.84, 0.96))
	vbox.add_child(_feedback_label)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(footer)

	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancel"
	_cancel_btn.custom_minimum_size = Vector2(120, 30)
	_cancel_btn.focus_mode = Control.FOCUS_NONE
	_cancel_btn.pressed.connect(_on_cancel_pressed)
	footer.add_child(_cancel_btn)

	_sync_3d_preview()
	_update_tool_buttons()
	_update_stage_ui()
	_set_feedback("Drag the 3D view above to inspect. Unwind bolts CCW (↺) with your Spanner!", Color(0.72, 0.86, 0.98))

func _build_3d_preview() -> void:
	_sub_vp = SubViewport.new()
	_sub_vp.own_world_3d = true
	_sub_vp.size = Vector2i(int(VP_SIZE.x), int(VP_SIZE.y))
	_sub_vp.msaa_3d = Viewport.MSAA_4X
	_vp_container.add_child(_sub_vp)

	var world_root := Node3D.new()
	_sub_vp.add_child(world_root)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.08, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.48, 0.52, 0.60)
	env.ambient_light_energy = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	world_root.add_child(we)

	var cam := Camera3D.new()
	cam.fov = 32.0
	world_root.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 0.04, 0.58), Vector3(0.0, 0.0, 0.0), Vector3.UP)

	var key := DirectionalLight3D.new()
	key.light_energy = 2.0
	key.light_color = Color(1.0, 0.96, 0.90)
	key.rotation_degrees = Vector3(-36.0, 26.0, 0.0)
	world_root.add_child(key)

	var rim := OmniLight3D.new()
	rim.position = Vector3(-0.5, 0.4, 0.45)
	rim.omni_range = 3.5
	rim.light_energy = 1.5
	rim.light_color = Color(0.55, 0.78, 1.0)
	world_root.add_child(rim)

	_assembly_pivot = Node3D.new()
	world_root.add_child(_assembly_pivot)

	if ResourceLoader.exists(MODEL_PATH):
		var res := load(MODEL_PATH) as PackedScene
		if res:
			var inst := res.instantiate() as Node3D
			inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			_assembly_pivot.add_child(inst)
			_flywheel_node = inst.get_node_or_null("Flywheel") as Node3D
			_pilot_node = inst.get_node_or_null("PilotBearing") as Node3D
			_disc_node = inst.get_node_or_null("ClutchDisc") as Node3D
			_pp_node = inst.get_node_or_null("PressurePlate") as Node3D
			_align_node = inst.get_node_or_null("AlignmentTool") as Node3D
			_bell_node = inst.get_node_or_null("Bellhousing") as Node3D
			for n in ["Tool_Spanner", "Tool_ImpactDriver", "Tool_TorqueWrench"]:
				var t := inst.get_node_or_null(n) as Node3D
				if t:
					t.visible = false
			for i in range(6):
				var b := inst.get_node_or_null("Bolt_%d" % i) as Node3D
				if b:
					_bolt_nodes.append(b)
			if _flywheel_node is MeshInstance3D:
				var mi := _flywheel_node as MeshInstance3D
				var base := mi.get_active_material(0)
				if base is StandardMaterial3D:
					_flywheel_mat = (base as StandardMaterial3D).duplicate() as StandardMaterial3D
					mi.set_surface_override_material(0, _flywheel_mat)

func _on_vp_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging_view = event.pressed
	elif event is InputEventMouseMotion and _dragging_view:
		_yaw = wrapf(_yaw + event.relative.x * 0.012, -PI, PI)
		_pitch = clampf(_pitch + event.relative.y * 0.010, -1.0, 1.0)

func _sync_3d_preview() -> void:
	if not is_instance_valid(_assembly_pivot):
		return
	if _flywheel_mat:
		var shine := 1.0 if stage >= 2 else _resurface_progress
		_flywheel_mat.albedo_color = Color(0.28, 0.27, 0.29).lerp(Color(0.68, 0.72, 0.78), shine)
		_flywheel_mat.roughness = lerpf(0.55, 0.20, shine)
	if _pilot_node:
		_pilot_node.visible = (stage >= 2) or (stage == 1 and _pilot_seated)
	if _disc_node:
		_disc_node.visible = (stage == 0) or (stage == 2 and _s2_substep >= 1) or (stage == 3)
	if _pp_node:
		_pp_node.visible = (stage == 0 and _s0_substep == 0) or (stage == 2 and _s2_substep >= 2) or (stage == 3)
	if _align_node:
		_align_node.visible = (stage == 2 and _s2_substep >= 1 and _s2_substep <= 3)
	if _bell_node:
		_bell_node.visible = (stage == 3)
	for i in range(_bolt_nodes.size()):
		if stage == 0:
			_bolt_nodes[i].visible = not _bolt_removed[i]
		elif stage == 2 and _s2_substep >= 2:
			_bolt_nodes[i].visible = true
		elif stage == 3:
			_bolt_nodes[i].visible = true
		else:
			_bolt_nodes[i].visible = false

func _select_tool(t: int) -> void:
	if t == ToolType.IMPACT_DRIVER and not has_impact_wrench:
		return
	_active_tool = t
	_update_tool_buttons()
	Global.play_sound("plug_clip", 0.05)

func _update_tool_buttons() -> void:
	var cols := {
		ToolType.SPANNER: _spanner_btn,
		ToolType.IMPACT_DRIVER: _impact_btn,
		ToolType.TORQUE_WRENCH: _torque_btn,
	}
	for k in cols.keys():
		var btn: Button = cols[k]
		if is_instance_valid(btn):
			btn.modulate = Color(1.0, 0.90, 0.45) if int(k) == _active_tool else Color(0.82, 0.86, 0.92)

func _bolt_pos(idx: int) -> Vector2:
	var a := -PI * 0.5 + float(idx) * (TAU / 6.0)
	return FLYWHEEL_CENTER + Vector2(cos(a), sin(a)) * BOLT_RING_R

func _process(delta: float) -> void:
	_anim_time += delta
	_scrub_sfx_cd = maxf(0.0, _scrub_sfx_cd - delta)
	_wrong_dir_cd = maxf(0.0, _wrong_dir_cd - delta)

	if is_instance_valid(_assembly_pivot):
		_assembly_pivot.rotation.y = lerpf(_assembly_pivot.rotation.y, _yaw, delta * 10.0)
		_assembly_pivot.rotation.x = lerpf(_assembly_pivot.rotation.x, _pitch, delta * 10.0)

	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 2.2)

	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		if is_instance_valid(_arena):
			var mag := _shake_strength * (_shake_timer / 0.25)
			_arena.position = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
	elif is_instance_valid(_arena) and _arena.position != Vector2.ZERO:
		_arena.position = Vector2.ZERO

	for i in range(_particles.size() - 1, -1, -1):
		var p: Dictionary = _particles[i]
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			_particles.remove_at(i)
		else:
			p["pos"] = p["pos"] + p["vel"] * delta
			p["vel"] = p["vel"] * 0.94

	# Stage 0: Impact Driver hold-to-zip
	if stage == 0 and _s0_substep == 0 and _active_unbolt_idx != -1 and _active_tool == ToolType.IMPACT_DRIVER and has_impact_wrench:
		var idx := _active_unbolt_idx
		_bolt_unbolt[idx] = minf(1.0, _bolt_unbolt[idx] + delta * 1.95)
		_bolt_angle[idx] -= delta * 26.0
		_ratchet_accum += delta
		if _ratchet_accum >= 0.11:
			_ratchet_accum = 0.0
			Global.play_sound("ratchet", 0.05, 1.35)
		if _bolt_unbolt[idx] >= 1.0:
			_pop_bolt_out(idx)

	# Stage 3: Pedal physics
	if stage == 3 and _s3_substep == 1 and not finished:
		var space_held := Input.is_key_pressed(KEY_SPACE)
		if _holding_pedal or space_held:
			_pedal_travel = minf(1.0, _pedal_travel + delta * 1.45)
			if _pedal_travel >= 0.90:
				_pedal_floored_once = true
		elif not _dragging_pedal:
			_pedal_travel = maxf(0.0, _pedal_travel - delta * 0.48)

		if _pedal_floored_once and _pedal_travel >= BITE_MIN and _pedal_travel <= BITE_MAX:
			_bite_hold_progress = minf(BITE_HOLD_TARGET, _bite_hold_progress + delta)
			if _bite_hold_progress >= BITE_HOLD_TARGET:
				_finish_minigame()
		else:
			_bite_hold_progress = maxf(0.0, _bite_hold_progress - delta * 0.65)

	if is_instance_valid(_torque_bar):
		_torque_bar.visible = (stage == 2 and _s2_substep == 2)
		if _torque_bar.visible:
			_torque_bar.queue_redraw()

	_sync_3d_preview()
	if is_instance_valid(_arena):
		_arena.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_on_cancel_pressed()
		get_viewport().set_input_as_handled()

func _is_recommended_star_bolt(idx: int) -> bool:
	if _bolt_torqued[idx]:
		return false
	if _last_torqued_idx == -1:
		return true
	var opp := (_last_torqued_idx + 3) % 6
	if not _bolt_torqued[opp]:
		return idx == opp
	var diff := mini(absi(idx - _last_torqued_idx), 6 - absi(idx - _last_torqued_idx))
	if diff >= 2:
		return true
	for j in range(6):
		if not _bolt_torqued[j]:
			var d2 := mini(absi(j - _last_torqued_idx), 6 - absi(j - _last_torqued_idx))
			if d2 >= 2:
				return false
	return true

func _pop_bolt_out(idx: int) -> void:
	_bolt_removed[idx] = true
	_active_unbolt_idx = -1
	_has_drag_angle = false
	Global.play_sound("bolt_pop", 0.08)
	_spawn_sparks(_bolt_pos(idx), Color(0.95, 0.78, 0.35), 8)
	if _all_true(_bolt_removed):
		_s0_substep = 1
		_update_stage_ui()
		_set_feedback("All 6 bolts unwound! Drag the worn Pressure Plate into the Scrap Tray.", Color(0.45, 0.92, 0.62))
	else:
		_set_feedback("Bolt #%d unwound ✓! Unwind the remaining bolts." % (idx + 1), Color(0.75, 0.90, 1.0))

func _on_arena_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_handle_mouse_down(event.position)
		else:
			_handle_mouse_up(event.position)
	elif event is InputEventMouseMotion:
		_handle_mouse_move(event.position)

func _handle_mouse_down(mpos: Vector2) -> void:
	if stage == 0:
		if _s0_substep == 0:
			for i in range(6):
				if _bolt_removed[i]:
					continue
				if mpos.distance_to(_bolt_pos(i)) <= 20.0:
					if _active_tool == ToolType.TORQUE_WRENCH:
						Global.play_sound("error", 0.05)
						_set_feedback("Don't undo bolts with a Torque Wrench! Use the Spanner or Impact Driver.", Color(1.0, 0.55, 0.30))
						return
					_active_unbolt_idx = i
					_has_drag_angle = false
					_ratchet_accum = 0.0
					_tool_2d_angle = (mpos - _bolt_pos(i)).angle()
					return
		elif _s0_substep == 1:
			if mpos.distance_to(_old_clutch_pos) <= 85.0:
				_dragging_old_clutch = true

	elif stage == 1:
		if _s1_substep == 0:
			if mpos.distance_to(FLYWHEEL_CENTER) <= FLYWHEEL_R + 6.0:
				_scrubbing = true
				_last_scrub_pos = mpos
		elif _s1_substep == 1:
			if mpos.distance_to(FLYWHEEL_CENTER) <= 30.0:
				_pilot_seated = true
				Global.play_sound("part_clunk", 0.05)
				_trigger_flash(Color(0.35, 0.95, 0.55), 0.35)
				stage = 2
				_s2_substep = 0
				_active_tool = ToolType.TORQUE_WRENCH
				_update_tool_buttons()
				_update_stage_ui()
				_set_feedback("Pilot bearing seated! Drag the new Friction Disc onto the flywheel.", Color(0.45, 0.95, 0.65))

	elif stage == 2:
		if _s2_substep == 0:
			if NEW_PARTS_RECT.grow(10.0).has_point(mpos) or mpos.distance_to(_new_disc_pos) <= 50.0:
				_dragging_new_disc = true
		elif _s2_substep == 1:
			if mpos.distance_to(FLYWHEEL_CENTER + _disc_offset) <= 68.0:
				_dragging_align = true
		elif _s2_substep == 2:
			for i in range(6):
				if _bolt_torqued[i]:
					continue
				if mpos.distance_to(_bolt_pos(i)) <= 20.0:
					if _active_tool == ToolType.IMPACT_DRIVER:
						misses += 1
						Global.play_sound("error", 0.05)
						_trigger_shake(5.0)
						_set_feedback("NEVER tighten pressure plate bolts with an Impact Driver! Use Torque Wrench!", Color(1.0, 0.40, 0.32))
						return
					if _active_tool != ToolType.TORQUE_WRENCH:
						Global.play_sound("error", 0.05)
						_set_feedback("Select the Torque Wrench (📏) to torque bolts to 22–28 Nm!", Color(1.0, 0.72, 0.32))
						return
					if not _is_recommended_star_bolt(i):
						misses += 1
						Global.play_sound("error", 0.05)
						_trigger_flash(Color(0.95, 0.25, 0.25), 0.50)
						_trigger_shake(6.0)
						_set_feedback("Warping pressure plate! Torque the opposite bolt (star pattern)!", Color(1.0, 0.42, 0.36))
						return
					_active_torque_idx = i
					_torque_val = 0.0
					_has_drag_angle = false
					_ratchet_accum = 0.0
					_tool_2d_angle = (mpos - _bolt_pos(i)).angle()
					return
		elif _s2_substep == 3:
			if mpos.distance_to(FLYWHEEL_CENTER) <= 34.0:
				Global.play_sound("plug_clip", 0.05)
				_trigger_flash(Color(0.35, 0.95, 0.55), 0.35)
				stage = 3
				_s3_substep = 0
				_yaw = -0.75
				_pitch = -0.10
				_update_stage_ui()
				_set_feedback("Alignment tool removed! Slide the Gearbox left onto the engine dowel pins.", Color(0.45, 0.95, 0.65))

	elif stage == 3:
		if _s3_substep == 0:
			var trans_rect := Rect2(_trans_pos - Vector2(72, 50), Vector2(144, 100))
			if trans_rect.has_point(mpos):
				_dragging_trans = true
				_trans_drag_offset = _trans_pos - mpos
		elif _s3_substep == 1:
			if PEDAL_BOX_RECT.has_point(mpos):
				if _pedal_floored_once:
					_dragging_pedal = true
					_update_pedal_from_mouse(mpos.y)
				else:
					_holding_pedal = true

func _handle_mouse_move(mpos: Vector2) -> void:
	if stage == 0:
		if _s0_substep == 0 and _active_unbolt_idx != -1 and _active_tool == ToolType.SPANNER:
			var idx := _active_unbolt_idx
			var bp := _bolt_pos(idx)
			var new_ang := (mpos - bp).angle()
			_tool_2d_angle = new_ang
			if not _has_drag_angle:
				_last_drag_angle = new_ang
				_has_drag_angle = true
				return
			var delta_ang := wrapf(new_ang - _last_drag_angle, -PI, PI)
			_last_drag_angle = new_ang
			if delta_ang < -0.005:
				var turn := -delta_ang
				var total_needed := (4.6 * PI) if _bolt_rusty[idx] else (3.0 * PI)
				_bolt_angle[idx] -= turn
				_bolt_unbolt[idx] = clampf(_bolt_unbolt[idx] + turn / total_needed, 0.0, 1.0)
				_ratchet_accum += turn
				if _ratchet_accum >= 0.60:
					_ratchet_accum = 0.0
					Global.play_sound("ratchet", 0.08, lerpf(0.92, 1.24, _bolt_unbolt[idx]))
				if _bolt_unbolt[idx] >= 1.0:
					_pop_bolt_out(idx)
			elif delta_ang > 0.06 and _wrong_dir_cd <= 0.0:
				_wrong_dir_cd = 0.8
				_set_feedback("Turn COUNTER-CLOCKWISE (↺) with the Spanner to unwind bolts!", Color(1.0, 0.78, 0.34))
			return
		elif _s0_substep == 1 and _dragging_old_clutch:
			_old_clutch_pos = mpos.clamp(Vector2(30, 30), ARENA_SIZE - Vector2(30, 30))

	elif stage == 1 and _s1_substep == 0 and _scrubbing:
		if mpos.distance_to(FLYWHEEL_CENTER) <= FLYWHEEL_R + 8.0:
			var move_dist := mpos.distance_to(_last_scrub_pos)
			if move_dist > 2.0:
				_resurface_progress = minf(1.0, _resurface_progress + move_dist * 0.00145)
				_spawn_sparks(mpos, Color(0.85, 0.90, 0.98), 2)
				if _scrub_sfx_cd <= 0.0:
					Global.play_sound("scrub", 0.10)
					_scrub_sfx_cd = 0.14
				if _resurface_progress >= 1.0:
					_scrubbing = false
					_s1_substep = 1
					Global.play_sound("chime", 0.04)
					_trigger_flash(Color(0.35, 0.95, 0.55), 0.35)
					_update_stage_ui()
					_set_feedback("Flywheel resurfaced! Click the center crankshaft recess to seat Pilot Bearing.", Color(0.45, 0.95, 0.65))
		_last_scrub_pos = mpos

	elif stage == 2:
		if _s2_substep == 0 and _dragging_new_disc:
			_new_disc_pos = mpos.clamp(Vector2(30, 30), ARENA_SIZE - Vector2(30, 30))
		elif _s2_substep == 1 and _dragging_align:
			_disc_offset = (mpos - FLYWHEEL_CENTER).limit_length(36.0)
		elif _s2_substep == 2 and _active_torque_idx != -1:
			var idx := _active_torque_idx
			var bp := _bolt_pos(idx)
			var new_ang := (mpos - bp).angle()
			_tool_2d_angle = new_ang
			if not _has_drag_angle:
				_last_drag_angle = new_ang
				_has_drag_angle = true
				return
			var delta_ang := wrapf(new_ang - _last_drag_angle, -PI, PI)
			_last_drag_angle = new_ang
			if delta_ang > 0.005:
				var turn := delta_ang
				_bolt_angle[idx] += turn
				_torque_val += (turn / (3.2 * PI)) * TORQUE_OVER
				_ratchet_accum += turn
				if _ratchet_accum >= 0.56:
					_ratchet_accum = 0.0
					Global.play_sound("ratchet", 0.06, lerpf(0.86, 1.34, clampf(_torque_val / TORQUE_OVER, 0.0, 1.0)))
				if _torque_val >= TORQUE_OVER:
					misses += 1
					Global.play_sound("error", 0.05)
					_trigger_flash(Color(0.95, 0.25, 0.25), 0.55)
					_trigger_shake(6.0)
					_set_feedback("OVER-TORQUED (>33 Nm)! Backed off — release inside the 22–28 Nm zone!", Color(1.0, 0.42, 0.36))
					_active_torque_idx = -1
					_torque_val = 0.0
					_has_drag_angle = false
			elif delta_ang < -0.06 and _wrong_dir_cd <= 0.0:
				_wrong_dir_cd = 0.8
				_set_feedback("Turn CLOCKWISE (↻) with the Torque Wrench to tighten!", Color(1.0, 0.78, 0.34))

	elif stage == 3:
		if _s3_substep == 0 and _dragging_trans:
			var desired := mpos + _trans_drag_offset
			_trans_pos.x = clampf(desired.x, 250.0, 500.0)
			_trans_pos.y = clampf(desired.y, 84.0, 152.0)
			if _trans_pos.x <= 258.0 and absf(_trans_pos.y - FLYWHEEL_CENTER.y) <= 12.0:
				_dragging_trans = false
				_trans_pos = Vector2(250.0, FLYWHEEL_CENTER.y)
				_s3_substep = 1
				Global.play_sound("part_clunk", 0.04)
				_trigger_flash(Color(0.35, 0.95, 0.55), 0.40)
				_update_stage_ui()
				_set_feedback("Bellhousing mated! Floor pedal (Space/Click), then feather in the Green Bite Zone.", Color(0.45, 0.95, 0.65))
		elif _s3_substep == 1 and _dragging_pedal:
			_update_pedal_from_mouse(mpos.y)

func _handle_mouse_up(mpos: Vector2) -> void:
	if stage == 0:
		_active_unbolt_idx = -1
		_has_drag_angle = false
		if _s0_substep == 1 and _dragging_old_clutch:
			_dragging_old_clutch = false
			if SCRAP_RECT.grow(18.0).has_point(mpos):
				Global.play_sound("part_clunk", 0.06)
				_trigger_flash(Color(0.35, 0.95, 0.55), 0.35)
				stage = 1
				_s1_substep = 0
				_update_stage_ui()
				_set_feedback("Old clutch scrapped! Scrub back & forth on the flywheel to buff heat spots.", Color(0.75, 0.90, 1.0))
			else:
				_old_clutch_pos = FLYWHEEL_CENTER

	elif stage == 1:
		_scrubbing = false

	elif stage == 2:
		if _s2_substep == 0 and _dragging_new_disc:
			_dragging_new_disc = false
			if mpos.distance_to(FLYWHEEL_CENTER) <= 84.0:
				Global.play_sound("part_clunk", 0.05)
				_s2_substep = 1
				_update_stage_ui()
				_set_feedback("Friction disc placed! Drag the orange Alignment Tool to center splines.", Color(1.0, 0.84, 0.36))
			else:
				_new_disc_pos = NEW_PARTS_RECT.get_center()

		elif _s2_substep == 1 and _dragging_align:
			_dragging_align = false
			if _disc_offset.length() <= 4.5:
				_disc_offset = Vector2.ZERO
				_s2_substep = 2
				Global.play_sound("plug_clip", 0.05)
				_trigger_flash(Color(0.35, 0.95, 0.55), 0.35)
				_update_stage_ui()
				_set_feedback("Splines centered ✓! Drag CW (↻) on star-pattern bolts to torque (22–28 Nm).", Color(0.45, 0.95, 0.65))
			else:
				_set_feedback("Still off-center (%.1f mm) — keep nudging toward center!" % (_disc_offset.length() * 0.22), Color(1.0, 0.78, 0.32))

		elif _s2_substep == 2 and _active_torque_idx != -1:
			var idx := _active_torque_idx
			_active_torque_idx = -1
			_has_drag_angle = false
			if _torque_val >= TORQUE_MIN and _torque_val <= TORQUE_MAX:
				_bolt_torqued[idx] = true
				_last_torqued_idx = idx
				Global.play_sound("torque_click", 0.04)
				_spawn_sparks(_bolt_pos(idx), Color(0.38, 0.96, 0.58), 8)
				if _all_true(_bolt_torqued):
					_s2_substep = 3
					_update_stage_ui()
					_set_feedback("All 6 bolts torqued to spec ✓! Click the orange Alignment Tool to pull it out.", Color(0.45, 0.95, 0.65))
				else:
					_set_feedback("Bolt #%d torqued ✓ (%.1f Nm) — now torque the opposite star-pattern bolt!" % [idx + 1, _torque_val], Color(0.75, 0.92, 1.0))
			else:
				_set_feedback("Released too early (%.1f Nm) — turn CW until 22–28 Nm!" % _torque_val, Color(1.0, 0.76, 0.30))
			_torque_val = 0.0

	elif stage == 3:
		_dragging_trans = false
		_holding_pedal = false
		_dragging_pedal = false

func _update_pedal_from_mouse(my: float) -> void:
	var top_y := PEDAL_BOX_RECT.position.y + 20.0
	var bot_y := PEDAL_BOX_RECT.end.y - 20.0
	_pedal_travel = clampf((my - top_y) / (bot_y - top_y), 0.0, 1.0)

func _all_true(arr: Array[bool]) -> bool:
	for v in arr:
		if not v:
			return false
	return true

func _update_stage_ui() -> void:
	for i in range(_stepper_labels.size()):
		var lbl := _stepper_labels[i]
		if i < stage:
			lbl.add_theme_color_override("font_color", Color(0.38, 0.95, 0.58))
		elif i == stage:
			lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.28))
		else:
			lbl.add_theme_color_override("font_color", Color(0.48, 0.54, 0.62))

	match stage:
		0:
			if _s0_substep == 0:
				_subtitle_label.text = "Step 1A: Unwind all 6 bolts CCW (↺) with Spanner (or hold Impact Driver if upgraded)."
			else:
				_subtitle_label.text = "Step 1B: Drag the worn Pressure Plate into the Scrap Tray."
		1:
			if _s1_substep == 0:
				_subtitle_label.text = "Step 2A: Scrub back & forth on the Flywheel to buff away heat spots."
			else:
				_subtitle_label.text = "Step 2B: Click the center crankshaft recess to seat the Pilot Bearing."
		2:
			match _s2_substep:
				0: _subtitle_label.text = "Step 3A: Drag the new Clutch Disc onto the flywheel."
				1: _subtitle_label.text = "Step 3B: Drag the orange Alignment Tool to center the disc splines."
				2: _subtitle_label.text = "Step 3C: Drag CW (↻) with Torque Wrench in Star Pattern — release in 22–28 Nm zone!"
				3: _subtitle_label.text = "Step 3D: Click the orange Alignment Tool to remove it."
		3:
			if _s3_substep == 0:
				_subtitle_label.text = "Step 4A: Slide the Gearbox left onto the engine dowel pins."
			else:
				_subtitle_label.text = "Step 4B: Floor Clutch Pedal (Space/Click), then feather in the Green Bite Zone!"

func _set_feedback(msg: String, col: Color) -> void:
	if is_instance_valid(_feedback_label):
		_feedback_label.text = msg
		_feedback_label.add_theme_color_override("font_color", col)

func _trigger_flash(col: Color, alpha: float) -> void:
	_flash_color = col
	_flash_alpha = alpha

func _trigger_shake(strength: float) -> void:
	_shake_timer = 0.25
	_shake_strength = strength

func _spawn_sparks(pos: Vector2, col: Color, count: int) -> void:
	for i in range(count):
		var ang := randf_range(0.0, TAU)
		var spd := randf_range(35.0, 115.0)
		_particles.append({
			"pos": pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"life": randf_range(0.18, 0.38),
			"max_life": 0.38,
			"color": col,
			"size": randf_range(1.8, 3.4),
		})

func _draw_torque_bar() -> void:
	var w := _torque_bar.size.x
	var h := _torque_bar.size.y
	_torque_bar.draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), Color(0.10, 0.12, 0.16), true)
	var g_x := (TORQUE_MIN / TORQUE_OVER) * w
	var g_w := ((TORQUE_MAX - TORQUE_MIN) / TORQUE_OVER) * w
	_torque_bar.draw_rect(Rect2(Vector2(g_x, 2), Vector2(g_w, h - 4)), Color(0.22, 0.68, 0.38, 0.72), true)
	var gold_x := (TORQUE_GOLD_MIN / TORQUE_OVER) * w
	var gold_w := ((TORQUE_GOLD_MAX - TORQUE_GOLD_MIN) / TORQUE_OVER) * w
	_torque_bar.draw_rect(Rect2(Vector2(gold_x, 2), Vector2(gold_w, h - 4)), Color(1.0, 0.84, 0.22, 0.85), true)
	var fill_w := clampf(_torque_val / TORQUE_OVER, 0.0, 1.0) * w
	_torque_bar.draw_rect(Rect2(Vector2(0, 4), Vector2(fill_w, h - 8)), Color(0.35, 0.82, 1.0, 0.85), true)
	_torque_bar.draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), Color(0.45, 0.56, 0.72), false, 1.5)
	_torque_bar.draw_string(ThemeDB.fallback_font, Vector2(10, 19), "TORQUE: %.1f Nm (Target: 22–28 Nm)" % _torque_val, HORIZONTAL_ALIGNMENT_LEFT, 320, 12, Color.WHITE)

func _draw_2d_spanner(bolt_pos: Vector2, ang: float, is_torque: bool) -> void:
	var dir := Vector2(cos(ang), sin(ang))
	var perp := Vector2(-dir.y, dir.x)
	var col := Color(0.84, 0.88, 0.94)
	var handle_len := 76.0 if is_torque else 58.0
	var end_pos := bolt_pos + dir * handle_len
	# Ring around bolt
	_arena.draw_circle(bolt_pos, 14.0, col)
	_arena.draw_circle(bolt_pos, 7.5, Color(0.18, 0.22, 0.28))
	# Shaft
	_arena.draw_line(bolt_pos + dir * 12.0, end_pos, col, 8.0)
	if is_torque:
		_arena.draw_line(end_pos - dir * 24.0, end_pos, Color(0.14, 0.16, 0.20), 11.0)
	else:
		# Open-end U-jaw at far end
		_arena.draw_arc(end_pos + dir * 6.0, 11.0, ang + 0.55, ang + TAU - 0.55, 14, col, 5.0)

func _draw_flywheel_2d(heat_alpha: float, shine_alpha: float) -> void:
	for t in range(32):
		var a := float(t) * (TAU / 32.0)
		_arena.draw_line(FLYWHEEL_CENTER + Vector2(cos(a), sin(a)) * (FLYWHEEL_R - 2.0), FLYWHEEL_CENTER + Vector2(cos(a), sin(a)) * (FLYWHEEL_R + 5.0), Color(0.45, 0.48, 0.54), 2.5)
	var base_col := Color(0.28, 0.30, 0.34).lerp(Color(0.64, 0.68, 0.75), shine_alpha)
	_arena.draw_circle(FLYWHEEL_CENTER, FLYWHEEL_R, base_col)
	_arena.draw_arc(FLYWHEEL_CENTER, FLYWHEEL_R, 0.0, TAU, 40, Color(0.50, 0.55, 0.62), 2.0)
	var band_col := Color(0.36, 0.34, 0.32).lerp(Color(0.74, 0.78, 0.84), shine_alpha)
	_arena.draw_arc(FLYWHEEL_CENTER, 56.0, 0.0, TAU, 40, band_col, 36.0)
	if heat_alpha > 0.02:
		for hs in _heat_spots:
			_arena.draw_circle(FLYWHEEL_CENTER + hs["offset"], float(hs["r"]), Color(0.24, 0.16, 0.30, heat_alpha * 0.78))
	_arena.draw_circle(FLYWHEEL_CENTER, 20.0, Color(0.14, 0.16, 0.20))

func _draw_arena() -> void:
	_arena.draw_rect(Rect2(Vector2.ZERO, ARENA_SIZE), Color(0.07, 0.08, 0.11), true)
	_arena.draw_rect(Rect2(Vector2.ZERO, ARENA_SIZE), Color(0.24, 0.30, 0.38), false, 1.5)

	if stage == 0:
		var hl := _dragging_old_clutch and SCRAP_RECT.grow(18.0).has_point(_old_clutch_pos)
		_arena.draw_rect(SCRAP_RECT, Color(0.22, 0.12, 0.12, 0.9) if hl else Color(0.14, 0.12, 0.14, 0.85), true)
		_arena.draw_rect(SCRAP_RECT, Color(0.95, 0.45, 0.35) if hl else Color(0.45, 0.32, 0.34), false, 2.0)
		_arena.draw_string(ThemeDB.fallback_font, SCRAP_RECT.position + Vector2(6, 76), "SCRAP\nTRAY", HORIZONTAL_ALIGNMENT_CENTER, 88, 13, Color(0.86, 0.65, 0.62))
		_draw_flywheel_2d(1.0, 0.0)
		_arena.draw_circle(_old_clutch_pos, 76.0, Color(0.28, 0.24, 0.22, 0.94))
		_arena.draw_arc(_old_clutch_pos, 76.0, 0.0, TAU, 36, Color(0.55, 0.42, 0.34), 2.5)
		for f in range(12):
			var a := float(f) * (TAU / 12.0)
			_arena.draw_line(_old_clutch_pos + Vector2(cos(a), sin(a)) * 22.0, _old_clutch_pos + Vector2(cos(a), sin(a)) * 56.0, Color(0.42, 0.36, 0.32), 3.5)
		_arena.draw_circle(_old_clutch_pos, 20.0, Color(0.12, 0.14, 0.18))
		if _s0_substep == 0:
			for i in range(6):
				var bp := _bolt_pos(i)
				if _bolt_removed[i]:
					_arena.draw_circle(bp, 6.0, Color(0.10, 0.12, 0.15))
					continue
				var bcol := Color(0.88, 0.44, 0.20) if _bolt_rusty[i] else Color(0.76, 0.82, 0.90)
				_arena.draw_circle(bp, 8.5, bcol)
				if _bolt_unbolt[i] > 0.01:
					_arena.draw_arc(bp, 13.0, -PI * 0.5, -PI * 0.5 + _bolt_unbolt[i] * TAU, 20, Color(0.40, 0.95, 0.62), 2.2)
			if _active_unbolt_idx != -1 and _active_tool == ToolType.SPANNER:
				_draw_2d_spanner(_bolt_pos(_active_unbolt_idx), _tool_2d_angle, false)

	elif stage == 1:
		_draw_flywheel_2d(1.0 - _resurface_progress, _resurface_progress)
		if _s1_substep == 0:
			var bar := Rect2(Vector2(24, 102), Vector2(148, 22))
			_arena.draw_rect(bar, Color(0.14, 0.17, 0.22), true)
			_arena.draw_rect(Rect2(bar.position, Vector2(bar.size.x * _resurface_progress, bar.size.y)), Color(0.38, 0.84, 0.98), true)
			_arena.draw_rect(bar, Color(0.55, 0.70, 0.85), false, 1.5)
			_arena.draw_string(ThemeDB.fallback_font, bar.position + Vector2(0, -8), "RESURFACE: %d%%" % int(_resurface_progress * 100.0), HORIZONTAL_ALIGNMENT_LEFT, 160, 12, Color.WHITE)
		else:
			var pulse := 0.5 + 0.5 * sin(_anim_time * 6.0)
			_arena.draw_arc(FLYWHEEL_CENTER, 20.0, 0.0, TAU, 24, Color(1.0, 0.84, 0.28, 0.60 + 0.40 * pulse), 3.0)

	elif stage == 2:
		_draw_flywheel_2d(0.0, 1.0)
		_arena.draw_circle(FLYWHEEL_CENTER, 14.0, Color(0.55, 0.62, 0.70))
		if _s2_substep == 0:
			_arena.draw_rect(NEW_PARTS_RECT, Color(0.12, 0.18, 0.16, 0.9), true)
			_arena.draw_rect(NEW_PARTS_RECT, Color(0.38, 0.86, 0.58), false, 2.0)
			_arena.draw_string(ThemeDB.fallback_font, NEW_PARTS_RECT.position + Vector2(4, 20), "NEW DISC", HORIZONTAL_ALIGNMENT_CENTER, 92, 12, Color(0.60, 0.95, 0.72))
			_arena.draw_circle(_new_disc_pos, 34.0, Color(0.24, 0.22, 0.20))
			_arena.draw_arc(_new_disc_pos, 34.0, 0.0, TAU, 24, Color(0.56, 0.52, 0.46), 2.5)
		else:
			var dpos := FLYWHEEL_CENTER + _disc_offset
			_arena.draw_circle(dpos, 58.0, Color(0.24, 0.22, 0.20))
			_arena.draw_arc(dpos, 58.0, 0.0, TAU, 30, Color(0.56, 0.52, 0.46), 2.5)
			_arena.draw_circle(dpos, 16.0, Color(0.38, 0.42, 0.48))
		if _s2_substep == 1:
			var dpos := FLYWHEEL_CENTER + _disc_offset
			var aligned := _disc_offset.length() <= 4.5
			var col := Color(0.32, 0.96, 0.52) if aligned else Color(1.0, 0.68, 0.25)
			_arena.draw_line(FLYWHEEL_CENTER - Vector2(14, 0), FLYWHEEL_CENTER + Vector2(14, 0), Color(0.45, 0.95, 0.65), 1.5)
			_arena.draw_line(FLYWHEEL_CENTER - Vector2(0, 14), FLYWHEEL_CENTER + Vector2(0, 14), Color(0.45, 0.95, 0.65), 1.5)
			_arena.draw_circle(dpos, 12.0, col)
			_arena.draw_rect(Rect2(Vector2(18, 22), Vector2(174, 52)), Color(0.10, 0.13, 0.18, 0.92), true)
			_arena.draw_rect(Rect2(Vector2(18, 22), Vector2(174, 52)), col, false, 1.5)
			_arena.draw_string(ThemeDB.fallback_font, Vector2(26, 44), "SPLINE ALIGNMENT", HORIZONTAL_ALIGNMENT_LEFT, 158, 11, Color(0.80, 0.86, 0.94))
			_arena.draw_string(ThemeDB.fallback_font, Vector2(26, 62), "CENTERED ✓" if aligned else "OFFSET: %.1f mm" % (_disc_offset.length() * 0.22), HORIZONTAL_ALIGNMENT_LEFT, 158, 13, col)
		elif _s2_substep >= 2:
			_arena.draw_circle(FLYWHEEL_CENTER, 76.0, Color(0.44, 0.48, 0.56, 0.86))
			_arena.draw_arc(FLYWHEEL_CENTER, 76.0, 0.0, TAU, 36, Color(0.74, 0.80, 0.90), 2.5)
			_arena.draw_circle(FLYWHEEL_CENTER, 12.0, Color(0.95, 0.65, 0.20) if _s2_substep == 2 else Color.GOLD)
			for i in range(6):
				var bp := _bolt_pos(i)
				if _bolt_torqued[i]:
					_arena.draw_circle(bp, 8.5, Color(0.32, 0.92, 0.52))
				else:
					_arena.draw_circle(bp, 8.5, Color(0.76, 0.82, 0.90))
					if _s2_substep == 2 and _is_recommended_star_bolt(i):
						_arena.draw_arc(bp, 13.0, 0.0, TAU, 16, Color(1.0, 0.84, 0.25), 2.2)
			if _active_torque_idx != -1:
				_draw_2d_spanner(_bolt_pos(_active_torque_idx), _tool_2d_angle, true)

	elif stage == 3:
		_arena.draw_rect(Rect2(Vector2(68, 54), Vector2(116, 128)), Color(0.28, 0.32, 0.38), true)
		_arena.draw_string(ThemeDB.fallback_font, Vector2(78, 118), "ENGINE\nBLOCK", HORIZONTAL_ALIGNMENT_CENTER, 96, 12, Color.WHITE)
		_arena.draw_rect(Rect2(Vector2(184, 84), Vector2(22, 6)), Color(0.75, 0.80, 0.88), true)
		_arena.draw_rect(Rect2(Vector2(184, 146), Vector2(22, 6)), Color(0.75, 0.80, 0.88), true)
		var trans_rect := Rect2(_trans_pos - Vector2(72, 48), Vector2(144, 96))
		_arena.draw_rect(trans_rect, Color(0.36, 0.40, 0.46), true)
		_arena.draw_rect(trans_rect, Color(0.66, 0.72, 0.80), false, 2.0)
		_arena.draw_string(ThemeDB.fallback_font, trans_rect.position + Vector2(10, 52), "GEARBOX", HORIZONTAL_ALIGNMENT_CENTER, 124, 13, Color.WHITE)
		if _s3_substep == 1:
			_arena.draw_rect(PEDAL_BOX_RECT, Color(0.11, 0.14, 0.19, 0.94), true)
			_arena.draw_rect(PEDAL_BOX_RECT, Color(0.42, 0.56, 0.74), false, 2.0)
			var top_y := PEDAL_BOX_RECT.position.y + 20.0
			var bot_y := PEDAL_BOX_RECT.end.y - 20.0
			var track_x := PEDAL_BOX_RECT.position.x + 36.0
			var track_h := bot_y - top_y
			_arena.draw_rect(Rect2(Vector2(track_x - 8, top_y), Vector2(16, track_h)), Color(0.18, 0.22, 0.28), true)
			_arena.draw_rect(Rect2(Vector2(track_x - 10, top_y + BITE_MIN * track_h), Vector2(20, (BITE_MAX - BITE_MIN) * track_h)), Color(0.24, 0.78, 0.44, 0.78), true)
			var py := top_y + _pedal_travel * track_h
			var in_bite := _pedal_floored_once and _pedal_travel >= BITE_MIN and _pedal_travel <= BITE_MAX
			_arena.draw_rect(Rect2(Vector2(track_x - 20, py - 9), Vector2(40, 18)), Color(0.35, 0.98, 0.55) if in_bite else Color(0.92, 0.76, 0.34), true)
			_arena.draw_string(ThemeDB.fallback_font, PEDAL_BOX_RECT.position + Vector2(66, 40), "BITE\nZONE", HORIZONTAL_ALIGNMENT_LEFT, 60, 11, Color(0.45, 0.95, 0.62))
			var status := "FLOOR FIRST" if not _pedal_floored_once else ("HOLDING %.0f%%" % ((_bite_hold_progress / BITE_HOLD_TARGET) * 100.0))
			_arena.draw_string(ThemeDB.fallback_font, PEDAL_BOX_RECT.position + Vector2(8, 184), status, HORIZONTAL_ALIGNMENT_CENTER, 116, 11, Color.GOLD)

	for p in _particles:
		var a := clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
		var c: Color = p["color"]
		c.a = a
		_arena.draw_circle(p["pos"], float(p["size"]), c)

	if _flash_alpha > 0.01:
		var fc := _flash_color
		fc.a = _flash_alpha * 0.32
		_arena.draw_rect(Rect2(Vector2.ZERO, ARENA_SIZE), fc, true)

func _finish_minigame() -> void:
	if finished:
		return
	finished = true
	_cancel_btn.disabled = true
	Global.play_sound("chime", 0.03)
	_trigger_flash(Color(0.32, 0.96, 0.52), 0.75)
	_set_feedback("CLUTCH ENGAGEMENT SMOOTH ✓ — Zero slip or chatter!", Color.GOLD)
	await get_tree().create_timer(0.65).timeout
	completed.emit(misses)
	queue_free()

func _on_cancel_pressed() -> void:
	if finished:
		return
	finished = true
	cancelled.emit()
	queue_free()
