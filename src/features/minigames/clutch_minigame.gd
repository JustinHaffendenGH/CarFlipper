extends Control

signal completed(misses: int)
signal cancelled()

const MODEL_PATH := "res://models/clutch_assembly.glb"
const RUST_TEX_PATH := "res://textures/clutch/bolt_rust_albedo.png"
const VP_SIZE := Vector2(676, 414)
const PEDAL_BOX_RECT := Rect2(Vector2(524, 108), Vector2(132, 196))

const TORQUE_MIN := 22.0
const TORQUE_GOLD_MIN := 24.0
const TORQUE_GOLD_MAX := 26.5
const TORQUE_MAX := 28.5
const TORQUE_OVER := 33.5

const BITE_MIN := 0.35
const BITE_MAX := 0.55
const BITE_HOLD_TARGET := 1.10

enum ToolType { NONE = -1, SPANNER, IMPACT_DRIVER, TORQUE_WRENCH, WD40, GREASE_GUN, RESURFACER }

var part_id: String = "clutch_assembly"
var part_display_name: String = "Clutch Assembly"
var part_cost: float = 0.0
var misses: int = 0
var finished: bool = false
var has_impact_wrench: bool = false
var _mileage: int = 60000
var _source_type: String = "classified"

var _active_tool: int = ToolType.NONE

# 4 stages:
# 0 = Teardown (spray rusty bolts with WD-40 -> unwind 6 bolts CCW / hold Impact Driver -> drag old PP off)
# 1 = Resurface & Pilot (scrub flywheel glazing -> click center to seat Pilot Bearing)
# 2 = Align & Torque (place disc -> center Alignment Tool -> CW Torque Wrench star-pattern -> pull tool)
# 3 = Mate & Bite Test (slide Bellhousing onto dowels -> floor & feather Clutch Pedal)
var stage: int = 0

# Stage 0
var _s0_substep: int = 0 # 0 = unwind bolts, 1 = remove old pressure plate, 2 = remove old worn clutch disc
var _bolt_removed: Array[bool] = [false, false, false, false, false, false]
var _bolt_unbolt: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _bolt_angle: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _bolt_rusty: Array[bool] = [false, false, false, false, false, false]
var _bolt_wd40_soak: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _bolt_oiled: Array[bool] = [false, false, false, false, false, false]
var _bolt_greased: Array[bool] = [false, false, false, false, false, false]
var _greasing_active: bool = false
var _grease_sfx_cd: float = 0.0
var _active_unbolt_idx: int = -1
var _has_drag_angle: bool = false
var _last_drag_angle: float = 0.0
var _tool_2d_angle: float = 0.0
var _ratchet_accum: float = 0.0
var _wrong_dir_cd: float = 0.0
var _dragging_old_clutch: bool = false
var _old_pp_pull: float = 0.0
var _dragging_old_disc: bool = false
var _old_disc_pull: float = 0.0

# WD-40 spray state
var _spraying_wd40: bool = false
var _wd40_sfx_cd: float = 0.0
var _wd40_cursor_pos: Vector2 = Vector2(180, 220)
var _wd40_rest_pos: Vector3 = Vector3(-0.24, -0.02, 0.04)

# Stage 1
var _s1_substep: int = 0
var _resurface_progress: float = 0.0
var _scrubbing: bool = false
var _last_scrub_pos: Vector2 = Vector2.ZERO
var _scrub_sfx_cd: float = 0.0
var _pilot_seated: bool = false

# Stage 2
var _s2_substep: int = 0
var _dragging_new_disc: bool = false
var _disc_place_progress: float = 0.0
var _disc_offset: Vector2 = Vector2(16.0, -12.0)
var _dragging_align: bool = false
var _bolt_torqued: Array[bool] = [false, false, false, false, false, false]
var _last_torqued_idx: int = -1
var _active_torque_idx: int = -1
var _torque_val: float = 0.0

# Stage 3
var _s3_substep: int = 0 # 0 = slide onto dowels, 1 = fasten 4 bellhousing bolts, 2 = pedal bite test
var _bell_slide: float = 1.0 # 1.0 = pulled back, 0.0 = mated onto engine dowels
var _bell_y_offset: float = 0.0
var _bell_bolts_done: Array[bool] = [false, false, false, false]
var _bell_bolts_progress: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _bell_bolts_greased: Array[bool] = [false, false, false, false]
var _active_bell_bolt_idx: int = -1
var _dragging_trans: bool = false
var _trans_drag_start_x: float = 0.0
var _trans_drag_start_y: float = 0.0
var _trans_slide_start: float = 1.0
var _trans_y_start: float = 0.0
var _pedal_travel: float = 0.0
var _pedal_floored_once: bool = false
var _holding_pedal: bool = false
var _dragging_pedal: bool = false
var _bite_hold_progress: float = 0.0

# 3D scene refs
var _vp_container: SubViewportContainer = null
var _sub_vp: SubViewport = null
var _cam: Camera3D = null
var _assembly_pivot: Node3D = null
var _flywheel_node: Node3D = null
var _pilot_node: Node3D = null
var _disc_node: Node3D = null
var _pp_node: Node3D = null
var _align_node: Node3D = null
var _bell_node: Node3D = null
var _bolt_nodes: Array[Node3D] = []
var _bolt_base_pos: Array[Vector3] = []
var _bolt_base_rot: Array[Vector3] = []
var _pp_base_pos: Vector3 = Vector3.ZERO
var _disc_base_pos: Vector3 = Vector3.ZERO
var _pilot_base_pos: Vector3 = Vector3.ZERO
var _align_base_pos: Vector3 = Vector3.ZERO
var _bell_base_pos: Vector3 = Vector3.ZERO
var _tool_spanner_3d: Node3D = null
var _tool_impact_3d: Node3D = null
var _tool_torque_3d: Node3D = null
var _tool_wd40_3d: Node3D = null
var _tool_grease_3d: Node3D = null
var _tool_resurfacer_3d: Node3D = null
var _wd40_nozzle_tip: Marker3D = null
var _flywheel_mat: StandardMaterial3D = null
var _bolt_rusty_mat: StandardMaterial3D = null
var _bolt_clean_mat: StandardMaterial3D = null
var _bolt_oiled_mat: StandardMaterial3D = null
var _old_disc_mat: StandardMaterial3D = null

var _yaw: float = 0.24
var _pitch: float = -0.12
var _cam_dist: float = 0.68
var _cam_target_dist: float = 0.68
var _dragging_view: bool = false
var _hover_bolt_idx: int = -1
var _hover_wd40: bool = false

# FX & particles
var _anim_time: float = 0.0
var _flash_alpha: float = 0.0
var _flash_color: Color = Color.GREEN
var _shake_timer: float = 0.0
var _shake_strength: float = 0.0
var _particles: Array[Dictionary] = []

# UI nodes
var _hud_overlay: Control = null
var _torque_bar: Control = null
var _stepper_labels: Array[Label] = []
var _subtitle_label: Label = null
var _feedback_label: Label = null
var _spanner_btn: Button = null
var _impact_btn: Button = null
var _torque_btn: Button = null
var _wd40_btn: Button = null
var _grease_btn: Button = null
var _resurfacer_btn: Button = null
var _cancel_btn: Button = null

func setup(p_name: String, _p_tool: String, p_cost: float, p_options: Dictionary = {}) -> void:
	part_id = p_name
	part_display_name = p_name.replace("_", " ").capitalize()
	part_cost = p_cost
	_mileage = int(p_options.get("mileage", 60000))
	_source_type = str(p_options.get("source_type", "classified"))

func _ready() -> void:
	has_impact_wrench = Global.has_upgrade("impact_wrench")
	_active_tool = ToolType.IMPACT_DRIVER if has_impact_wrench else ToolType.NONE

	var rust_chance := clampf(float(_mileage) / 140000.0, 0.30, 0.85)
	if _source_type in ["barn_find", "salvage_auction"]:
		rust_chance = 0.88
	var any_rust := false
	for i in range(6):
		_bolt_rusty[i] = (not has_impact_wrench) and (randf() < rust_chance)
		if _bolt_rusty[i]:
			any_rust = true
	if not any_rust and not has_impact_wrench:
		_bolt_rusty[randi() % 6] = true

	var ang := randf_range(0.0, TAU)
	var dist := randf_range(14.0, 20.0)
	_disc_offset = Vector2(cos(ang), sin(ang)) * dist

	_init_bolt_materials()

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

	# Full 3D Interactive Viewport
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
	_vp_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_vp_container.gui_input.connect(_on_vp_gui_input)
	vp_frame.add_child(_vp_container)
	_build_3d_scene()

	# Transparent HUD overlay for bolt highlights, sparks, alignment readout, and bite pedal
	_hud_overlay = Control.new()
	_hud_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_overlay.draw.connect(_draw_hud_overlay)
	_vp_container.add_child(_hud_overlay)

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
	_spanner_btn.custom_minimum_size = Vector2(118, 30)
	_spanner_btn.focus_mode = Control.FOCUS_NONE
	_spanner_btn.pressed.connect(_select_tool.bind(ToolType.SPANNER))
	tool_row.add_child(_spanner_btn)

	_wd40_btn = Button.new()
	_wd40_btn.text = "🧴 WD-40 Spray"
	_wd40_btn.custom_minimum_size = Vector2(128, 30)
	_wd40_btn.focus_mode = Control.FOCUS_NONE
	_wd40_btn.pressed.connect(_select_tool.bind(ToolType.WD40))
	tool_row.add_child(_wd40_btn)

	_grease_btn = Button.new()
	_grease_btn.text = "🧈 Grease Gun"
	_grease_btn.custom_minimum_size = Vector2(124, 30)
	_grease_btn.focus_mode = Control.FOCUS_NONE
	_grease_btn.pressed.connect(_select_tool.bind(ToolType.GREASE_GUN))
	tool_row.add_child(_grease_btn)

	_resurfacer_btn = Button.new()
	_resurfacer_btn.text = "⚙ Resurface Tool"
	_resurfacer_btn.custom_minimum_size = Vector2(140, 30)
	_resurfacer_btn.focus_mode = Control.FOCUS_NONE
	_resurfacer_btn.pressed.connect(_select_tool.bind(ToolType.RESURFACER))
	tool_row.add_child(_resurfacer_btn)

	_impact_btn = Button.new()
	_impact_btn.text = "⚡ Impact" if has_impact_wrench else "🔒 Impact"
	_impact_btn.custom_minimum_size = Vector2(108, 30)
	_impact_btn.focus_mode = Control.FOCUS_NONE
	_impact_btn.disabled = not has_impact_wrench
	_impact_btn.pressed.connect(_select_tool.bind(ToolType.IMPACT_DRIVER))
	tool_row.add_child(_impact_btn)

	_torque_btn = Button.new()
	_torque_btn.text = "📏 Torque"
	_torque_btn.custom_minimum_size = Vector2(108, 30)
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

	_sync_3d_scene()
	_update_tool_buttons()
	_update_stage_ui()
	if _has_rusty_bolt():
		_set_feedback("Press the WD-40 Spray button and hold Left Click on rusty bolts to soak them free!", Color(0.98, 0.72, 0.34))
	else:
		_set_feedback("Unwind bolts CCW (↺) directly in 3D! Right-drag (or drag empty space) to orbit.", Color(0.72, 0.86, 0.98))

func _init_bolt_materials() -> void:
	_bolt_rusty_mat = StandardMaterial3D.new()
	_bolt_rusty_mat.albedo_color = Color(0.68, 0.32, 0.12)
	_bolt_rusty_mat.metallic = 0.16
	_bolt_rusty_mat.roughness = 0.90
	var rust_tex := _load_texture_fallback(RUST_TEX_PATH)
	if rust_tex != null:
		_bolt_rusty_mat.albedo_texture = rust_tex
		_bolt_rusty_mat.albedo_color = Color.WHITE

	_bolt_oiled_mat = StandardMaterial3D.new()
	_bolt_oiled_mat.albedo_color = Color(0.32, 0.28, 0.25)
	_bolt_oiled_mat.metallic = 0.65
	_bolt_oiled_mat.roughness = 0.22

	_bolt_clean_mat = StandardMaterial3D.new()
	_bolt_clean_mat.albedo_color = Color(0.64, 0.68, 0.74)
	_bolt_clean_mat.metallic = 0.86
	_bolt_clean_mat.roughness = 0.28

	_old_disc_mat = StandardMaterial3D.new()
	_old_disc_mat.albedo_color = Color(0.32, 0.22, 0.14)
	_old_disc_mat.metallic = 0.08
	_old_disc_mat.roughness = 0.94

func _load_texture_fallback(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded := load(res_path)
		if loaded is Texture2D:
			return loaded
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null

func _has_rusty_bolt() -> bool:
	for i in range(6):
		if _bolt_rusty[i] and not _bolt_removed[i]:
			return true
	return false

func _build_3d_scene() -> void:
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
	env.ambient_light_color = Color(0.42, 0.46, 0.54)
	env.ambient_light_energy = 0.65
	var we := WorldEnvironment.new()
	we.environment = env
	world_root.add_child(we)

	_cam = Camera3D.new()
	_cam.fov = 35.0
	world_root.add_child(_cam)
	_cam.look_at_from_position(Vector3(0.0, 0.03, 0.68), Vector3(-0.02, 0.0, 0.0), Vector3.UP)

	var key := DirectionalLight3D.new()
	key.light_energy = 1.55
	key.light_color = Color(1.0, 0.96, 0.90)
	key.rotation_degrees = Vector3(-34.0, 28.0, 0.0)
	world_root.add_child(key)

	var rim := OmniLight3D.new()
	rim.position = Vector3(-0.55, 0.42, 0.48)
	rim.omni_range = 3.5
	rim.light_energy = 1.05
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
			_tool_spanner_3d = inst.get_node_or_null("Tool_Spanner") as Node3D
			_tool_impact_3d = inst.get_node_or_null("Tool_ImpactDriver") as Node3D
			_tool_torque_3d = inst.get_node_or_null("Tool_TorqueWrench") as Node3D
			_tool_wd40_3d = inst.get_node_or_null("Tool_WD40") as Node3D
			_tool_grease_3d = inst.get_node_or_null("Tool_GreaseGun") as Node3D
			_tool_resurfacer_3d = inst.get_node_or_null("Tool_Resurfacer") as Node3D
			for t in [_tool_spanner_3d, _tool_impact_3d, _tool_torque_3d, _tool_grease_3d, _tool_resurfacer_3d]:
				if t:
					t.visible = false
			if _tool_wd40_3d:
				_wd40_rest_pos = _tool_wd40_3d.position
				_tool_wd40_3d.visible = false
				_tool_wd40_3d.rotation = Vector3(PI, 0.0, 0.0)
				_wd40_nozzle_tip = Marker3D.new()
				_wd40_nozzle_tip.position = Vector3(0.0, 0.13, 0.104)
				_tool_wd40_3d.add_child(_wd40_nozzle_tip)
			if _pilot_node:
				_pilot_base_pos = _pilot_node.position
			if _disc_node:
				_disc_base_pos = _disc_node.position
			if _pp_node:
				_pp_base_pos = _pp_node.position
			if _align_node:
				_align_base_pos = _align_node.position
			if _bell_node:
				_bell_base_pos = _bell_node.position
			for i in range(6):
				var b := inst.get_node_or_null("Bolt_%d" % i) as Node3D
				if b:
					_bolt_nodes.append(b)
					_bolt_base_pos.append(b.position)
					_bolt_base_rot.append(b.rotation)
			if _flywheel_node is MeshInstance3D:
				var mi := _flywheel_node as MeshInstance3D
				var base := mi.get_active_material(0)
				if base is StandardMaterial3D:
					_flywheel_mat = (base as StandardMaterial3D).duplicate() as StandardMaterial3D
					mi.set_surface_override_material(0, _flywheel_mat)

func _node_screen_pos(node: Node3D) -> Vector2:
	if not is_instance_valid(node) or not is_instance_valid(_cam):
		return VP_SIZE * 0.5
	return _cam.unproject_position(node.global_position)

func _bolt_screen_pos(idx: int) -> Vector2:
	if idx >= 0 and idx < _bolt_nodes.size() and is_instance_valid(_bolt_nodes[idx]):
		return _node_screen_pos(_bolt_nodes[idx])
	var a := -PI * 0.5 + float(idx) * (TAU / 6.0)
	return VP_SIZE * 0.5 + Vector2(cos(a), sin(a)) * 110.0

func _center_screen_pos() -> Vector2:
	if is_instance_valid(_flywheel_node):
		return _node_screen_pos(_flywheel_node)
	return VP_SIZE * 0.5

func _wd40_screen_pos() -> Vector2:
	if is_instance_valid(_tool_wd40_3d):
		return _node_screen_pos(_tool_wd40_3d)
	return Vector2(90, 220)

func _wd40_nozzle_screen_pos() -> Vector2:
	if is_instance_valid(_wd40_nozzle_tip):
		return _node_screen_pos(_wd40_nozzle_tip)
	return _wd40_screen_pos() + Vector2(18, -28)

func _bell_bolt_screen_pos(idx: int) -> Vector2:
	var c := _center_screen_pos()
	var a := PI * 0.25 + float(idx) * (TAU / 4.0)
	return c + Vector2(cos(a), sin(a)) * 136.0

func _apply_bolt_material(idx: int) -> void:
	if idx < 0 or idx >= _bolt_nodes.size():
		return
	var b := _bolt_nodes[idx]
	if b is MeshInstance3D:
		var mi := b as MeshInstance3D
		if stage == 0 and _bolt_rusty[idx]:
			mi.set_surface_override_material(0, _bolt_rusty_mat)
		elif stage == 0 and _bolt_oiled[idx]:
			mi.set_surface_override_material(0, _bolt_oiled_mat)
		else:
			mi.set_surface_override_material(0, _bolt_clean_mat)

func _sync_3d_scene() -> void:
	if not is_instance_valid(_assembly_pivot):
		return
	if _flywheel_mat:
		var shine := 1.0 if stage >= 2 else _resurface_progress
		_flywheel_mat.albedo_color = Color(0.20, 0.19, 0.21).lerp(Color(0.46, 0.50, 0.56), shine)
		_flywheel_mat.roughness = lerpf(0.64, 0.28, shine)

	if _pilot_node:
		_pilot_node.visible = (stage >= 2) or (stage == 1 and _pilot_seated)
		_pilot_node.position = _pilot_base_pos

	if _disc_node:
		_disc_node.visible = (stage == 0) or (stage == 2) or (stage == 3)
		if stage == 0 and _s0_substep == 2:
			_disc_node.position = _disc_base_pos + Vector3(0.0, _old_disc_pull * 0.28, 0.0)
		elif stage == 2 and _s2_substep == 0:
			_disc_node.position = _disc_base_pos + Vector3(0.0, lerpf(0.18, 0.0, _disc_place_progress), 0.0)
		elif stage == 2 and _s2_substep == 1:
			_disc_node.position = _disc_base_pos + Vector3(_disc_offset.x * 0.0014, 0.0, _disc_offset.y * 0.0014)
		else:
			_disc_node.position = _disc_base_pos
		if _disc_node is MeshInstance3D:
			var dmi := _disc_node as MeshInstance3D
			if stage == 0:
				dmi.set_surface_override_material(0, _old_disc_mat)
			else:
				dmi.set_surface_override_material(0, null)

	if _pp_node:
		_pp_node.visible = (stage == 0 and _s0_substep <= 1) or (stage == 2 and _s2_substep >= 2) or (stage == 3)
		if stage == 0 and _s0_substep == 1:
			_pp_node.position = _pp_base_pos + Vector3(0.0, _old_pp_pull * 0.26, 0.0)
		else:
			_pp_node.position = _pp_base_pos

	if _align_node:
		_align_node.visible = (stage == 2 and _s2_substep >= 1 and _s2_substep <= 3)
		if stage == 2 and _s2_substep == 1:
			_align_node.position = _align_base_pos + Vector3(_disc_offset.x * 0.0014, 0.0, _disc_offset.y * 0.0014)
		else:
			_align_node.position = _align_base_pos

	if _bell_node:
		_bell_node.visible = (stage == 3)
		if stage == 3:
			_bell_node.position = _bell_base_pos + Vector3(0.0, _bell_slide * 0.24, _bell_y_offset * 0.0012)
			_bell_node.rotation = Vector3(_bell_y_offset * 0.004, 0.0, 0.0)

	for i in range(_bolt_nodes.size()):
		var b := _bolt_nodes[i]
		if not is_instance_valid(b):
			continue
		if stage == 0:
			b.visible = not _bolt_removed[i]
			b.position = _bolt_base_pos[i] + Vector3(0.0, _bolt_unbolt[i] * 0.055, 0.0)
			b.rotation = _bolt_base_rot[i] + Vector3(0.0, _bolt_angle[i], 0.0)
		elif stage == 2 and _s2_substep >= 2:
			b.visible = true
			b.position = _bolt_base_pos[i]
			b.rotation = _bolt_base_rot[i] + Vector3(0.0, _bolt_angle[i], 0.0)
		elif stage == 3:
			b.visible = true
			b.position = _bolt_base_pos[i]
		else:
			b.visible = false
		_apply_bolt_material(i)

	# Show 3D WD-40 can ONLY while actively equipped via the WD-40 button
	if _tool_wd40_3d:
		_tool_wd40_3d.visible = (stage == 0 and _s0_substep == 0 and _active_tool == ToolType.WD40)
		if _tool_wd40_3d.visible:
			var nx := (_wd40_cursor_pos.x / VP_SIZE.x - 0.5) * 0.50
			var ny := (_wd40_cursor_pos.y / VP_SIZE.y - 0.5) * 0.30
			# Position can slightly below/back from the cursor so the red straw tip aims right at the bolt
			var target := Vector3(nx - 0.02, 0.14, ny + 0.11)
			_tool_wd40_3d.position = _tool_wd40_3d.position.lerp(target, 0.28)
			_tool_wd40_3d.rotation = Vector3(PI + (0.28 if _spraying_wd40 else 0.12), 0.0, -0.18)

	# Keep 3D tool helper meshes synced cleanly
	# Spanner hovers with the mouse cursor whenever equipped (even before clicking a bolt!)
	if _tool_spanner_3d:
		var spanner_stage := (stage == 0 and _s0_substep == 0) or (stage == 3 and _s3_substep == 1)
		var spanner_active := spanner_stage and _active_tool == ToolType.SPANNER
		_tool_spanner_3d.visible = spanner_active
		if spanner_active and _active_unbolt_idx == -1 and _active_bell_bolt_idx == -1:
			var snx := (_wd40_cursor_pos.x / VP_SIZE.x - 0.5) * 0.52
			var sny := (_wd40_cursor_pos.y / VP_SIZE.y - 0.5) * 0.34
			var starget := Vector3(snx, 0.085, sny)
			_tool_spanner_3d.position = _tool_spanner_3d.position.lerp(starget, 0.30)
			_tool_spanner_3d.rotation = Vector3(0.0, -0.35, 0.0)
	if _tool_grease_3d:
		var grease_active := (_active_tool == ToolType.GREASE_GUN) and ((stage == 0 and _s0_substep == 0) or (stage == 2 and _s2_substep == 2) or (stage == 3 and _s3_substep == 1))
		_tool_grease_3d.visible = grease_active
		if grease_active:
			var gx := (_wd40_cursor_pos.x / VP_SIZE.x - 0.5) * 0.50
			var gy := (_wd40_cursor_pos.y / VP_SIZE.y - 0.5) * 0.32
			_tool_grease_3d.position = _tool_grease_3d.position.lerp(Vector3(gx - 0.03, 0.14, gy + 0.08), 0.28)
			_tool_grease_3d.rotation = Vector3(-0.35 if _greasing_active else -0.20, 0.0, 0.25)
	if _tool_resurfacer_3d:
		var res_active := (stage == 1 and _s1_substep == 0 and _active_tool == ToolType.RESURFACER)
		_tool_resurfacer_3d.visible = res_active
		if res_active:
			var rx := (_wd40_cursor_pos.x / VP_SIZE.x - 0.5) * 0.44
			var ry := (_wd40_cursor_pos.y / VP_SIZE.y - 0.5) * 0.30
			var vib := Vector3(randf_range(-0.002, 0.002), 0.0, randf_range(-0.002, 0.002)) if _scrubbing else Vector3.ZERO
			_tool_resurfacer_3d.position = _tool_resurfacer_3d.position.lerp(Vector3(rx + 0.055, 0.06, ry), 0.32) + vib
			_tool_resurfacer_3d.rotation = Vector3(0.0, 0.25 + (sin(_anim_time * 42.0) * 0.06 if _scrubbing else 0.0), 0.0)
	if _tool_impact_3d:
		var imp_active := (_active_tool == ToolType.IMPACT_DRIVER) and ((stage == 0 and _s0_substep == 0 and _active_unbolt_idx != -1) or (stage == 3 and _s3_substep == 1 and _active_bell_bolt_idx != -1))
		_tool_impact_3d.visible = imp_active
	if _tool_torque_3d:
		_tool_torque_3d.visible = (stage == 2 and _s2_substep == 2 and _active_torque_idx != -1)

	var active_idx := _active_unbolt_idx if stage == 0 else _active_torque_idx
	if stage == 3 and _s3_substep == 1 and _active_bell_bolt_idx != -1:
		var a := PI * 0.25 + float(_active_bell_bolt_idx) * (TAU / 4.0)
		var bell_pos := Vector3(cos(a) * 0.175, 0.075, sin(a) * 0.175)
		if _tool_spanner_3d and _tool_spanner_3d.visible:
			_tool_spanner_3d.position = bell_pos
			_tool_spanner_3d.rotation = Vector3(0.0, -_tool_2d_angle, 0.0)
		elif _tool_impact_3d and _tool_impact_3d.visible:
			_tool_impact_3d.position = bell_pos
			_tool_impact_3d.rotation = Vector3(0.0, -_tool_2d_angle, 0.0)
	elif active_idx >= 0 and active_idx < _bolt_nodes.size():
		var active_tool_node: Node3D = null
		if _tool_spanner_3d and _tool_spanner_3d.visible:
			active_tool_node = _tool_spanner_3d
		elif _tool_impact_3d and _tool_impact_3d.visible:
			active_tool_node = _tool_impact_3d
		elif _tool_torque_3d and _tool_torque_3d.visible:
			active_tool_node = _tool_torque_3d
		if active_tool_node:
			active_tool_node.position = _bolt_nodes[active_idx].position + Vector3(0.0, 0.025, 0.0)
			active_tool_node.rotation = Vector3(0.0, -_tool_2d_angle, 0.0)

func _select_tool(t: int) -> void:
	if t == ToolType.IMPACT_DRIVER and not has_impact_wrench:
		return
	if t == ToolType.WD40 and _active_tool == ToolType.WD40:
		_spraying_wd40 = false
		_active_tool = ToolType.NONE
		_update_tool_buttons()
		Global.play_sound("plug_clip", 0.05)
		_set_feedback("Put back WD-40.", Color(0.72, 0.86, 0.98))
		return
	if t == ToolType.SPANNER and _active_tool == ToolType.SPANNER:
		_active_unbolt_idx = -1
		_active_bell_bolt_idx = -1
		_has_drag_angle = false
		_active_tool = ToolType.NONE
		_update_tool_buttons()
		Global.play_sound("plug_clip", 0.05)
		_set_feedback("Put back Spanner.", Color(0.72, 0.86, 0.98))
		return
	if t == ToolType.GREASE_GUN and _active_tool == ToolType.GREASE_GUN:
		_greasing_active = false
		_active_tool = ToolType.NONE
		_update_tool_buttons()
		Global.play_sound("plug_clip", 0.05)
		_set_feedback("Put back Grease Gun.", Color(0.72, 0.86, 0.98))
		return
	if t == ToolType.RESURFACER and _active_tool == ToolType.RESURFACER:
		_scrubbing = false
		_active_tool = ToolType.NONE
		_update_tool_buttons()
		Global.play_sound("plug_clip", 0.05)
		_set_feedback("Put back Resurface Tool.", Color(0.72, 0.86, 0.98))
		return
	_spraying_wd40 = false
	_greasing_active = false
	_scrubbing = false
	_active_tool = t
	_update_tool_buttons()
	Global.play_sound("plug_clip", 0.05)
	if t == ToolType.WD40:
		_set_feedback("Aim at a rusty bolt & hold Left Click to physically spray WD-40!", Color(0.45, 0.90, 1.0))
	elif t == ToolType.SPANNER:
		var dir_hint := "CLOCKWISE (↻) to tighten" if stage == 3 else "COUNTER-CLOCKWISE (↺) to unwind"
		_set_feedback("Click & drag %s around each bolt!" % dir_hint, Color(0.72, 0.88, 1.0))
	elif t == ToolType.GREASE_GUN:
		_set_feedback("Hold Left Click on any bolt to apply copper anti-seize grease!", Color(1.0, 0.78, 0.32))
	elif t == ToolType.RESURFACER:
		_set_feedback("Hold Left Click & sweep the surface-conditioning disc across the flywheel!", Color(0.78, 0.90, 1.0))

func _update_tool_buttons() -> void:
	var cols := {
		ToolType.SPANNER: _spanner_btn,
		ToolType.WD40: _wd40_btn,
		ToolType.GREASE_GUN: _grease_btn,
		ToolType.RESURFACER: _resurfacer_btn,
		ToolType.IMPACT_DRIVER: _impact_btn,
		ToolType.TORQUE_WRENCH: _torque_btn,
	}
	for k in cols.keys():
		var btn: Button = cols[k]
		if is_instance_valid(btn):
			btn.modulate = Color(1.0, 0.90, 0.45) if int(k) == _active_tool else Color(0.82, 0.86, 0.92)
	if is_instance_valid(_spanner_btn):
		_spanner_btn.text = "↩ Put Back Spanner" if _active_tool == ToolType.SPANNER else "🔧 Spanner"
	if is_instance_valid(_wd40_btn):
		_wd40_btn.visible = (stage == 0 and _s0_substep == 0)
		_wd40_btn.text = "↩ Put Back WD-40" if _active_tool == ToolType.WD40 else "🧴 WD-40 Spray"
	if is_instance_valid(_grease_btn):
		_grease_btn.visible = (stage == 0 and _s0_substep == 0) or (stage == 2 and _s2_substep == 2) or (stage == 3 and _s3_substep == 1)
		_grease_btn.text = "↩ Put Back Grease" if _active_tool == ToolType.GREASE_GUN else "🧈 Grease Gun"
	if is_instance_valid(_resurfacer_btn):
		_resurfacer_btn.visible = (stage == 1 and _s1_substep == 0)
		_resurfacer_btn.text = "↩ Put Back Grinder" if _active_tool == ToolType.RESURFACER else "⚙ Resurface Tool"

func _process(delta: float) -> void:
	_anim_time += delta
	_scrub_sfx_cd = maxf(0.0, _scrub_sfx_cd - delta)
	_wd40_sfx_cd = maxf(0.0, _wd40_sfx_cd - delta)
	_grease_sfx_cd = maxf(0.0, _grease_sfx_cd - delta)
	_wrong_dir_cd = maxf(0.0, _wrong_dir_cd - delta)

	if is_instance_valid(_assembly_pivot):
		_assembly_pivot.rotation.y = lerpf(_assembly_pivot.rotation.y, _yaw, delta * 10.0)
		_assembly_pivot.rotation.x = lerpf(_assembly_pivot.rotation.x, _pitch, delta * 10.0)
	if is_instance_valid(_cam):
		_cam_dist = lerpf(_cam_dist, _cam_target_dist, delta * 10.0)
		_cam.look_at_from_position(Vector3(0.0, 0.03, _cam_dist), Vector3(-0.02, 0.0, 0.0), Vector3.UP)

	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 2.2)

	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		if is_instance_valid(_hud_overlay):
			var mag := _shake_strength * (_shake_timer / 0.25)
			_hud_overlay.position = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
	elif is_instance_valid(_hud_overlay) and _hud_overlay.position != Vector2.ZERO:
		_hud_overlay.position = Vector2.ZERO

	for i in range(_particles.size() - 1, -1, -1):
		var p: Dictionary = _particles[i]
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			_particles.remove_at(i)
		else:
			p["pos"] = p["pos"] + p["vel"] * delta
			p["vel"] = p["vel"] * 0.93

	# Stage 0: Active WD-40 spray stream from actual 3D nozzle tip & bolt soaking
	if stage == 0 and _s0_substep == 0 and _active_tool == ToolType.WD40 and _spraying_wd40:
		var nozzle_screen := _wd40_nozzle_screen_pos()
		var dir := (_wd40_cursor_pos - nozzle_screen).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector2(0.0, -1.0)
		var spray_dist := clampf(nozzle_screen.distance_to(_wd40_cursor_pos), 28.0, 95.0)
		for k in range(4):
			var spread := Vector2(randf_range(-0.24, 0.24), randf_range(-0.24, 0.24))
			_particles.append({
				"pos": nozzle_screen + Vector2(randf_range(-3, 3), randf_range(-3, 3)),
				"vel": (dir + spread).normalized() * randf_range(spray_dist * 2.2, spray_dist * 3.8),
				"life": randf_range(0.18, 0.32),
				"max_life": 0.32,
				"color": Color(0.62, 0.88, 1.0, 0.85),
				"size": randf_range(2.2, 4.4),
			})
		if _wd40_sfx_cd <= 0.0:
			_wd40_sfx_cd = 0.11
			Global.play_sound("scrub", 0.06, 1.75)

		for i in range(6):
			if _bolt_removed[i] or not _bolt_rusty[i]:
				continue
			if nozzle_screen.distance_to(_bolt_screen_pos(i)) <= 52.0 or _wd40_cursor_pos.distance_to(_bolt_screen_pos(i)) <= 36.0:
				_bolt_wd40_soak[i] = minf(1.0, _bolt_wd40_soak[i] + delta * 1.6)
				if _bolt_wd40_soak[i] >= 1.0:
					_bolt_rusty[i] = false
					_bolt_oiled[i] = true
					Global.play_sound("chime", 0.04, 1.25)
					_spawn_sparks(_bolt_screen_pos(i), Color(0.45, 0.90, 1.0), 10)
					if _has_rusty_bolt():
						_set_feedback("Bolt #%d soaked loose ✓! Spray any remaining rusty bolts." % (i + 1), Color(0.45, 0.94, 1.0))
					else:
						_set_feedback("All rust soaked free ✓! Switch to Spanner to unwind the bolts!", Color(0.45, 0.98, 0.65))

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

	# Grease Gun application (works on Stage 0, Stage 2C, and Stage 4B bolts!)
	if _active_tool == ToolType.GREASE_GUN and _greasing_active:
		if _grease_sfx_cd <= 0.0:
			_grease_sfx_cd = 0.18
			Global.play_sound("plug_clip", 0.05, 0.72)
		_particles.append({
			"pos": _wd40_cursor_pos + Vector2(randf_range(-6, 6), randf_range(-6, 6)),
			"vel": Vector2(randf_range(-18, 18), randf_range(-18, 28)),
			"life": randf_range(0.18, 0.36),
			"max_life": 0.36,
			"color": Color(0.92, 0.56, 0.16, 0.90),
			"size": randf_range(2.6, 4.4),
		})
		if stage == 0 or stage == 2:
			for i in range(6):
				if stage == 0 and _bolt_removed[i]:
					continue
				if not _bolt_greased[i] and _wd40_cursor_pos.distance_to(_bolt_screen_pos(i)) <= 32.0:
					_bolt_greased[i] = true
					_bolt_oiled[i] = true
					Global.play_sound("chime", 0.04, 1.15)
					_spawn_sparks(_bolt_screen_pos(i), Color(0.96, 0.64, 0.22), 8)
					_set_feedback("Copper anti-seize grease applied to Bolt #%d ✓!" % (i + 1), Color(1.0, 0.78, 0.34))
		elif stage == 3 and _s3_substep == 1:
			for i in range(4):
				if not _bell_bolts_greased[i] and _wd40_cursor_pos.distance_to(_bell_bolt_screen_pos(i)) <= 34.0:
					_bell_bolts_greased[i] = true
					Global.play_sound("chime", 0.04, 1.15)
					_spawn_sparks(_bell_bolt_screen_pos(i), Color(0.96, 0.64, 0.22), 8)
					_set_feedback("Anti-seize grease applied to Bellhousing Bolt #%d ✓!" % (i + 1), Color(1.0, 0.78, 0.34))

	# Stage 3B: Impact Driver hold-to-zip bellhousing bolts
	if stage == 3 and _s3_substep == 1 and _active_bell_bolt_idx != -1 and _active_tool == ToolType.IMPACT_DRIVER and has_impact_wrench:
		var bi := _active_bell_bolt_idx
		_bell_bolts_progress[bi] = minf(1.0, _bell_bolts_progress[bi] + delta * 1.65)
		_ratchet_accum += delta
		if _ratchet_accum >= 0.11:
			_ratchet_accum = 0.0
			Global.play_sound("ratchet", 0.05, 1.30)
		if _bell_bolts_progress[bi] >= 1.0:
			_complete_bell_bolt(bi)

	# Stage 3: Pedal physics (only after bellhousing is mated & bolted)
	if stage == 3 and _s3_substep == 2 and not finished:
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

	_sync_3d_scene()
	if is_instance_valid(_hud_overlay):
		_hud_overlay.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_on_cancel_pressed()
		get_viewport().set_input_as_handled()
	elif not finished and event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		if mg.factor > 0.01:
			_cam_target_dist = clampf(_cam_target_dist / mg.factor, 0.36, 1.25)
		get_viewport().set_input_as_handled()
	elif not finished and event is InputEventPanGesture:
		var pg := event as InputEventPanGesture
		_cam_target_dist = clampf(_cam_target_dist + pg.delta.y * 0.05, 0.36, 1.25)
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
	_spawn_sparks(_bolt_screen_pos(idx), Color(0.95, 0.78, 0.35), 10)
	if _all_true(_bolt_removed):
		_s0_substep = 1
		if _active_tool == ToolType.WD40:
			_active_tool = ToolType.SPANNER
		_update_tool_buttons()
		_update_stage_ui()
		_set_feedback("All 6 bolts unwound! Drag the worn Pressure Plate outward to remove it.", Color(0.45, 0.92, 0.62))
	else:
		_set_feedback("Bolt #%d unwound ✓! Unwind the remaining bolts." % (idx + 1), Color(0.75, 0.90, 1.0))

func _on_vp_gui_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		if mg.factor > 0.01:
			_cam_target_dist = clampf(_cam_target_dist / mg.factor, 0.36, 1.25)
		accept_event()
		return
	elif event is InputEventPanGesture:
		var pg := event as InputEventPanGesture
		_cam_target_dist = clampf(_cam_target_dist + pg.delta.y * 0.05, 0.36, 1.25)
		accept_event()
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_cam_target_dist = clampf(_cam_target_dist - 0.08, 0.36, 1.25)
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_cam_target_dist = clampf(_cam_target_dist + 0.08, 0.36, 1.25)
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_dragging_view = event.pressed
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_wd40_cursor_pos = event.position
				var handled := _handle_mouse_down(event.position)
				if not handled:
					_dragging_view = true
			else:
				_dragging_view = false
				_handle_mouse_up(event.position)
	elif event is InputEventMouseMotion:
		_wd40_cursor_pos = event.position
		if _dragging_view:
			_yaw = wrapf(_yaw + event.relative.x * 0.012, -PI, PI)
			_pitch = clampf(_pitch + event.relative.y * 0.010, -1.0, 1.0)
		else:
			_update_hover(event.position)
			_handle_mouse_move(event.position, event.relative)

func _update_hover(mpos: Vector2) -> void:
	_hover_bolt_idx = -1
	_hover_wd40 = false
	if (stage == 0 and _s0_substep == 0) or (stage == 2 and _s2_substep == 2):
		for i in range(6):
			if stage == 0 and _bolt_removed[i]:
				continue
			if stage == 2 and _bolt_torqued[i]:
				continue
			if mpos.distance_to(_bolt_screen_pos(i)) <= 26.0:
				_hover_bolt_idx = i
				return

func _handle_mouse_down(mpos: Vector2) -> bool:
	var cpos := _center_screen_pos()
	if stage == 0:
		if _s0_substep == 0:
			# When holding WD-40 or Grease Gun, holding/pressing left mouse applies immediately!
			if _active_tool == ToolType.WD40:
				_spraying_wd40 = true
				return true
			if _active_tool == ToolType.GREASE_GUN:
				_greasing_active = true
				return true
			for i in range(6):
				if _bolt_removed[i]:
					continue
				if mpos.distance_to(_bolt_screen_pos(i)) <= 26.0:
					if _active_tool == ToolType.NONE:
						Global.play_sound("error", 0.05)
						_set_feedback("Grab the Spanner (or WD-40 / Impact Driver) first!", Color(1.0, 0.72, 0.32))
						return true
					if _active_tool == ToolType.TORQUE_WRENCH:
						Global.play_sound("error", 0.05)
						_set_feedback("Don't undo bolts with a Torque Wrench! Use Spanner, WD-40, or Impact Driver.", Color(1.0, 0.55, 0.30))
						return true
					_active_unbolt_idx = i
					_has_drag_angle = false
					_ratchet_accum = 0.0
					_tool_2d_angle = (mpos - _bolt_screen_pos(i)).angle()
					return true
		elif _s0_substep == 1:
			if mpos.distance_to(cpos) <= 135.0:
				_dragging_old_clutch = true
				return true
		elif _s0_substep == 2:
			if mpos.distance_to(cpos) <= 135.0:
				_dragging_old_disc = true
				return true

	elif stage == 1:
		if _s1_substep == 0:
			if mpos.distance_to(cpos) <= 145.0:
				if _active_tool != ToolType.RESURFACER:
					Global.play_sound("error", 0.05)
					_set_feedback("Grab the ⚙ Resurface Tool (die grinder) first to buff the flywheel!", Color(1.0, 0.72, 0.32))
					return true
				_scrubbing = true
				_last_scrub_pos = mpos
				return true
		elif _s1_substep == 1:
			if mpos.distance_to(cpos) <= 44.0:
				_pilot_seated = true
				Global.play_sound("part_clunk", 0.05)
				_trigger_flash(Color(0.35, 0.95, 0.55), 0.35)
				stage = 2
				_s2_substep = 0
				_disc_place_progress = 0.0
				_active_tool = ToolType.TORQUE_WRENCH
				_update_tool_buttons()
				_update_stage_ui()
				_set_feedback("Pilot bearing seated! Drag across the new Friction Disc onto the flywheel.", Color(0.45, 0.95, 0.65))
				return true

	elif stage == 2:
		if _s2_substep == 0:
			if mpos.distance_to(cpos) <= 150.0:
				_dragging_new_disc = true
				return true
		elif _s2_substep == 1:
			if mpos.distance_to(cpos + _disc_offset) <= 92.0:
				_dragging_align = true
				return true
		elif _s2_substep == 2:
			if _active_tool == ToolType.GREASE_GUN:
				_greasing_active = true
				return true
			for i in range(6):
				if _bolt_torqued[i]:
					continue
				if mpos.distance_to(_bolt_screen_pos(i)) <= 26.0:
					if _active_tool == ToolType.IMPACT_DRIVER:
						misses += 1
						Global.play_sound("error", 0.05)
						_trigger_shake(5.0)
						_set_feedback("NEVER tighten pressure plate bolts with an Impact Driver! Use Torque Wrench!", Color(1.0, 0.40, 0.32))
						return true
					if _active_tool != ToolType.TORQUE_WRENCH:
						Global.play_sound("error", 0.05)
						_set_feedback("Select the Torque Wrench (📏) to torque bolts to 22–28 Nm!", Color(1.0, 0.72, 0.32))
						return true
					if not _is_recommended_star_bolt(i):
						misses += 1
						Global.play_sound("error", 0.05)
						_trigger_flash(Color(0.95, 0.25, 0.25), 0.50)
						_trigger_shake(6.0)
						_set_feedback("Warping pressure plate! Torque the opposite bolt (star pattern)!", Color(1.0, 0.42, 0.36))
						return true
					_active_torque_idx = i
					_torque_val = 0.0
					_has_drag_angle = false
					_ratchet_accum = 0.0
					_tool_2d_angle = (mpos - _bolt_screen_pos(i)).angle()
					return true
		elif _s2_substep == 3:
			if mpos.distance_to(cpos) <= 46.0:
				Global.play_sound("plug_clip", 0.05)
				_trigger_flash(Color(0.35, 0.95, 0.55), 0.35)
				stage = 3
				_s3_substep = 0
				_bell_slide = 1.0
				_yaw = -0.82
				_pitch = -0.10
				_update_tool_buttons()
				_update_stage_ui()
				_set_feedback("Alignment tool removed! Drag the Bellhousing left onto the engine dowel pins.", Color(0.45, 0.95, 0.65))
				return true

	elif stage == 3:
		if _s3_substep == 0:
			if mpos.distance_to(_node_screen_pos(_bell_node) if is_instance_valid(_bell_node) else cpos) <= 170.0:
				_dragging_trans = true
				_trans_drag_start_x = mpos.x
				_trans_drag_start_y = mpos.y
				_trans_slide_start = _bell_slide
				_trans_y_start = _bell_y_offset
				return true
		elif _s3_substep == 1:
			if _active_tool == ToolType.GREASE_GUN:
				_greasing_active = true
				return true
			for i in range(4):
				if _bell_bolts_done[i]:
					continue
				if mpos.distance_to(_bell_bolt_screen_pos(i)) <= 28.0:
					if _active_tool != ToolType.SPANNER and _active_tool != ToolType.IMPACT_DRIVER:
						Global.play_sound("error", 0.05)
						_set_feedback("Grab the 🔧 Spanner (drag CW ↻) or ⚡ Impact Driver to tighten bellhousing bolts!", Color(1.0, 0.72, 0.32))
						return true
					_active_bell_bolt_idx = i
					_has_drag_angle = false
					_ratchet_accum = 0.0
					_tool_2d_angle = (mpos - _bell_bolt_screen_pos(i)).angle()
					return true
		elif _s3_substep == 2:
			if PEDAL_BOX_RECT.has_point(mpos):
				if _pedal_floored_once:
					_dragging_pedal = true
					_update_pedal_from_mouse(mpos.y)
				else:
					_holding_pedal = true
				return true
	return false

func _handle_mouse_move(mpos: Vector2, rel: Vector2) -> void:
	var cpos := _center_screen_pos()
	if stage == 0:
		if _s0_substep == 0 and _active_unbolt_idx != -1 and _active_tool == ToolType.SPANNER:
			var idx := _active_unbolt_idx
			var bp := _bolt_screen_pos(idx)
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
				var total_needed := (5.2 * PI) if _bolt_rusty[idx] else (2.8 * PI)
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
			_old_pp_pull = clampf(_old_pp_pull + rel.length() * 0.008, 0.0, 1.0)
			if _old_pp_pull >= 0.92:
				_dragging_old_clutch = false
				_s0_substep = 2
				Global.play_sound("part_clunk", 0.06)
				_trigger_flash(Color(0.35, 0.95, 0.55), 0.30)
				_update_stage_ui()
				_set_feedback("Pressure plate removed! Now drag the worn old Clutch Disc off the flywheel.", Color(0.98, 0.78, 0.36))
		elif _s0_substep == 2 and _dragging_old_disc:
			_old_disc_pull = clampf(_old_disc_pull + rel.length() * 0.008, 0.0, 1.0)
			if _old_disc_pull >= 0.92:
				_dragging_old_disc = false
				Global.play_sound("part_clunk", 0.06)
				_trigger_flash(Color(0.35, 0.95, 0.55), 0.35)
				stage = 1
				_s1_substep = 0
				_update_tool_buttons()
				_update_stage_ui()
				_set_feedback("Old worn clutch disc removed! Grab the ⚙ Resurface Tool to buff the flywheel.", Color(0.75, 0.90, 1.0))

	elif stage == 1 and _s1_substep == 0 and _scrubbing:
		if mpos.distance_to(cpos) <= 150.0:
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
			_disc_place_progress = clampf(_disc_place_progress + rel.length() * 0.012, 0.0, 1.0)
			if _disc_place_progress >= 0.95:
				_dragging_new_disc = false
				_disc_place_progress = 1.0
				Global.play_sound("part_clunk", 0.05)
				_s2_substep = 1
				_update_stage_ui()
				_set_feedback("Friction disc placed! Drag the orange Alignment Tool to center splines.", Color(1.0, 0.84, 0.36))
		elif _s2_substep == 1 and _dragging_align:
			_disc_offset = (mpos - cpos).limit_length(36.0)
		elif _s2_substep == 2 and _active_torque_idx != -1:
			var idx := _active_torque_idx
			var bp := _bolt_screen_pos(idx)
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
			var dx := mpos.x - _trans_drag_start_x
			var dy := mpos.y - _trans_drag_start_y
			_bell_slide = clampf(_trans_slide_start + dx / 180.0, 0.0, 1.0)
			_bell_y_offset = clampf(_trans_y_start + dy * 0.6, -24.0, 24.0)
			if _bell_slide <= 0.06 and absf(_bell_y_offset) <= 10.0:
				_dragging_trans = false
				_bell_slide = 0.0
				_bell_y_offset = 0.0
				_s3_substep = 1
				_yaw = -0.35
				_pitch = -0.08
				Global.play_sound("part_clunk", 0.04)
				_trigger_flash(Color(0.35, 0.95, 0.55), 0.40)
				_update_tool_buttons()
				_update_stage_ui()
				_set_feedback("Bellhousing seated on dowels ✓! Tighten all 4 bolts with Spanner (CW ↻) or Impact Driver.", Color(0.45, 0.95, 0.65))
		elif _s3_substep == 1 and _active_bell_bolt_idx != -1 and _active_tool == ToolType.SPANNER:
			var bi := _active_bell_bolt_idx
			var bp := _bell_bolt_screen_pos(bi)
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
				var total_needed := (2.2 * PI) if _bell_bolts_greased[bi] else (3.0 * PI)
				_bell_bolts_progress[bi] = minf(1.0, _bell_bolts_progress[bi] + turn / total_needed)
				_ratchet_accum += turn
				if _ratchet_accum >= 0.56:
					_ratchet_accum = 0.0
					Global.play_sound("ratchet", 0.07, lerpf(0.88, 1.32, _bell_bolts_progress[bi]))
				if _bell_bolts_progress[bi] >= 1.0:
					_complete_bell_bolt(bi)
			elif delta_ang < -0.06 and _wrong_dir_cd <= 0.0:
				_wrong_dir_cd = 0.8
				_set_feedback("Turn CLOCKWISE (↻) with the Spanner to tighten bellhousing bolts!", Color(1.0, 0.78, 0.34))
		elif _s3_substep == 2 and _dragging_pedal:
			_update_pedal_from_mouse(mpos.y)

func _handle_mouse_up(_mpos: Vector2) -> void:
	_spraying_wd40 = false
	_greasing_active = false
	if stage == 0:
		_active_unbolt_idx = -1
		_has_drag_angle = false
		if _s0_substep == 1 and _dragging_old_clutch:
			_dragging_old_clutch = false
			if _old_pp_pull < 0.92:
				_old_pp_pull = maxf(0.0, _old_pp_pull - 0.1)
		elif _s0_substep == 2 and _dragging_old_disc:
			_dragging_old_disc = false
			if _old_disc_pull < 0.92:
				_old_disc_pull = maxf(0.0, _old_disc_pull - 0.1)

	elif stage == 1:
		_scrubbing = false

	elif stage == 2:
		if _s2_substep == 0 and _dragging_new_disc:
			_dragging_new_disc = false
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
				_spawn_sparks(_bolt_screen_pos(idx), Color(0.38, 0.96, 0.58), 10)
				if _all_true(_bolt_torqued):
					_s2_substep = 3
					_update_stage_ui()
					_set_feedback("All 6 bolts torqued to spec ✓! Click the orange Alignment Tool to pull it out.", Color(0.45, 0.95, 0.65))
				else:
					var gold := _torque_val >= TORQUE_GOLD_MIN and _torque_val <= TORQUE_GOLD_MAX
					var tag := " (GOLD ✓)" if gold else ""
					_set_feedback("Bolt #%d torqued ✓ (%.1f Nm)%s — now torque the opposite star-pattern bolt!" % [idx + 1, _torque_val, tag], Color(0.75, 0.92, 1.0))
			else:
				_set_feedback("Released too early (%.1f Nm) — turn CW until 22–28 Nm!" % _torque_val, Color(1.0, 0.76, 0.30))
			_torque_val = 0.0

	elif stage == 3:
		_active_bell_bolt_idx = -1
		_has_drag_angle = false
		_dragging_trans = false
		_holding_pedal = false
		_dragging_pedal = false

func _update_pedal_from_mouse(my: float) -> void:
	var top_y := PEDAL_BOX_RECT.position.y + 20.0
	var bot_y := PEDAL_BOX_RECT.end.y - 20.0
	_pedal_travel = clampf((my - top_y) / (bot_y - top_y), 0.0, 1.0)

func _complete_bell_bolt(idx: int) -> void:
	_bell_bolts_done[idx] = true
	_bell_bolts_progress[idx] = 1.0
	_active_bell_bolt_idx = -1
	_has_drag_angle = false
	Global.play_sound("torque_click", 0.05, 1.05)
	_spawn_sparks(_bell_bolt_screen_pos(idx), Color(0.38, 0.96, 0.58), 10)
	if _all_true(_bell_bolts_done):
		_s3_substep = 2
		_active_tool = ToolType.NONE
		_trigger_flash(Color(0.35, 0.95, 0.55), 0.40)
		_update_tool_buttons()
		_update_stage_ui()
		_set_feedback("Bellhousing bolted tight ✓! Floor Clutch Pedal (Space/Click), then feather in Green Bite Zone.", Color(0.45, 0.95, 0.65))
	else:
		_set_feedback("Bellhousing bolt #%d tightened ✓! Tighten the remaining perimeter bolts." % (idx + 1), Color(0.75, 0.92, 1.0))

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
				_subtitle_label.text = "Step 1A: Press WD-40 Spray to soak rusty bolts, then unwind all 6 bolts CCW (↺) in 3D."
			elif _s0_substep == 1:
				_subtitle_label.text = "Step 1B: Drag across the worn Pressure Plate to pull it off the flywheel."
			else:
				_subtitle_label.text = "Step 1C: Drag across the old worn Clutch Disc to remove it."
		1:
			if _s1_substep == 0:
				_subtitle_label.text = "Step 2A: Equip ⚙ Resurface Tool & sweep across the 3D Flywheel to buff away glazing."
			else:
				_subtitle_label.text = "Step 2B: Click the center crankshaft recess to seat the Pilot Bearing."
		2:
			match _s2_substep:
				0: _subtitle_label.text = "Step 3A: Drag across the new Clutch Disc to seat it onto the flywheel."
				1: _subtitle_label.text = "Step 3B: Drag the orange Alignment Tool to center the disc splines."
				2: _subtitle_label.text = "Step 3C: Drag CW (↻) with Torque Wrench in Star Pattern — release in 22–28 Nm zone!"
				3: _subtitle_label.text = "Step 3D: Click the orange Alignment Tool to remove it."
		3:
			if _s3_substep == 0:
				_subtitle_label.text = "Step 4A: Align input shaft & slide the Bellhousing left onto the steel dowel pins."
			elif _s3_substep == 1:
				_subtitle_label.text = "Step 4B: Tighten all 4 Bellhousing bolts CW (↻) with Spanner or hold Impact Driver."
			else:
				_subtitle_label.text = "Step 4C: Floor Clutch Pedal (Space/Click), then feather in the Green Bite Zone!"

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
		var spd := randf_range(40.0, 125.0)
		_particles.append({
			"pos": pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"life": randf_range(0.18, 0.38),
			"max_life": 0.38,
			"color": col,
			"size": randf_range(2.0, 3.6),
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

func _draw_hud_overlay() -> void:
	var cpos := _center_screen_pos()
	var pulse := 0.5 + 0.5 * sin(_anim_time * 6.0)

	# Projected 3D bolt rings for crisp visual feedback
	if stage == 0 and _s0_substep == 0:
		for i in range(6):
			if _bolt_removed[i]:
				continue
			var bp := _bolt_screen_pos(i)
			var is_active := (i == _active_unbolt_idx) or (i == _hover_bolt_idx)
			var rcol := Color(0.88, 0.44, 0.20) if _bolt_rusty[i] else (Color(0.45, 0.88, 1.0) if _bolt_oiled[i] else Color(0.76, 0.86, 0.96))
			if is_active:
				_hud_overlay.draw_arc(bp, 18.0, 0.0, TAU, 24, Color(1.0, 0.86, 0.30, 0.88), 2.5)
			else:
				_hud_overlay.draw_arc(bp, 13.0, 0.0, TAU, 20, Color(rcol.r, rcol.g, rcol.b, 0.65), 1.8)
			if _bolt_rusty[i] and _bolt_wd40_soak[i] > 0.01:
				_hud_overlay.draw_arc(bp, 22.0, -PI * 0.5, -PI * 0.5 + _bolt_wd40_soak[i] * TAU, 24, Color(0.40, 0.88, 1.0), 2.8)
			if _bolt_unbolt[i] > 0.01:
				_hud_overlay.draw_arc(bp, 21.0, -PI * 0.5, -PI * 0.5 + _bolt_unbolt[i] * TAU, 24, Color(0.38, 0.96, 0.58), 2.8)

	elif stage == 0 and _s0_substep == 1:
		var bar := Rect2(Vector2(18, 18), Vector2(168, 24))
		_hud_overlay.draw_rect(bar, Color(0.10, 0.13, 0.18, 0.88), true)
		_hud_overlay.draw_rect(Rect2(bar.position, Vector2(bar.size.x * _old_pp_pull, bar.size.y)), Color(0.95, 0.62, 0.28), true)
		_hud_overlay.draw_rect(bar, Color(0.65, 0.72, 0.82), false, 1.5)
		_hud_overlay.draw_string(ThemeDB.fallback_font, bar.position + Vector2(8, 16), "REMOVE PLATE: %d%%" % int(_old_pp_pull * 100.0), HORIZONTAL_ALIGNMENT_LEFT, 156, 11, Color.WHITE)

	elif stage == 0 and _s0_substep == 2:
		var bar := Rect2(Vector2(18, 18), Vector2(188, 24))
		_hud_overlay.draw_rect(bar, Color(0.10, 0.13, 0.18, 0.88), true)
		_hud_overlay.draw_rect(Rect2(bar.position, Vector2(bar.size.x * _old_disc_pull, bar.size.y)), Color(0.86, 0.48, 0.24), true)
		_hud_overlay.draw_rect(bar, Color(0.65, 0.72, 0.82), false, 1.5)
		_hud_overlay.draw_string(ThemeDB.fallback_font, bar.position + Vector2(8, 16), "REMOVE OLD DISC: %d%%" % int(_old_disc_pull * 100.0), HORIZONTAL_ALIGNMENT_LEFT, 174, 11, Color.WHITE)

	elif stage == 1:
		if _s1_substep == 0:
			var bar := Rect2(Vector2(18, 18), Vector2(168, 24))
			_hud_overlay.draw_rect(bar, Color(0.10, 0.13, 0.18, 0.88), true)
			_hud_overlay.draw_rect(Rect2(bar.position, Vector2(bar.size.x * _resurface_progress, bar.size.y)), Color(0.38, 0.84, 0.98), true)
			_hud_overlay.draw_rect(bar, Color(0.55, 0.70, 0.85), false, 1.5)
			_hud_overlay.draw_string(ThemeDB.fallback_font, bar.position + Vector2(8, 16), "RESURFACE: %d%%" % int(_resurface_progress * 100.0), HORIZONTAL_ALIGNMENT_LEFT, 156, 11, Color.WHITE)
		else:
			_hud_overlay.draw_arc(cpos, 28.0, 0.0, TAU, 28, Color(1.0, 0.84, 0.28, 0.55 + 0.45 * pulse), 3.0)

	elif stage == 2:
		if _s2_substep == 0:
			var bar := Rect2(Vector2(18, 18), Vector2(168, 24))
			_hud_overlay.draw_rect(bar, Color(0.10, 0.13, 0.18, 0.88), true)
			_hud_overlay.draw_rect(Rect2(bar.position, Vector2(bar.size.x * _disc_place_progress, bar.size.y)), Color(0.38, 0.92, 0.58), true)
			_hud_overlay.draw_rect(bar, Color(0.55, 0.75, 0.65), false, 1.5)
			_hud_overlay.draw_string(ThemeDB.fallback_font, bar.position + Vector2(8, 16), "SEAT DISC: %d%%" % int(_disc_place_progress * 100.0), HORIZONTAL_ALIGNMENT_LEFT, 156, 11, Color.WHITE)
		elif _s2_substep == 1:
			var aligned := _disc_offset.length() <= 4.5
			var col := Color(0.32, 0.96, 0.52) if aligned else Color(1.0, 0.68, 0.25)
			_hud_overlay.draw_line(cpos - Vector2(18, 0), cpos + Vector2(18, 0), Color(0.45, 0.95, 0.65, 0.85), 1.8)
			_hud_overlay.draw_line(cpos - Vector2(0, 18), cpos + Vector2(0, 18), Color(0.45, 0.95, 0.65, 0.85), 1.8)
			_hud_overlay.draw_arc(cpos + _disc_offset, 18.0, 0.0, TAU, 24, col, 2.6)
			_hud_overlay.draw_rect(Rect2(Vector2(18, 18), Vector2(178, 52)), Color(0.10, 0.13, 0.18, 0.90), true)
			_hud_overlay.draw_rect(Rect2(Vector2(18, 18), Vector2(178, 52)), col, false, 1.5)
			_hud_overlay.draw_string(ThemeDB.fallback_font, Vector2(26, 40), "SPLINE ALIGNMENT", HORIZONTAL_ALIGNMENT_LEFT, 162, 11, Color(0.80, 0.86, 0.94))
			_hud_overlay.draw_string(ThemeDB.fallback_font, Vector2(26, 58), "CENTERED ✓" if aligned else "OFFSET: %.1f mm" % (_disc_offset.length() * 0.22), HORIZONTAL_ALIGNMENT_LEFT, 162, 13, col)
		elif _s2_substep == 2:
			for i in range(6):
				var bp := _bolt_screen_pos(i)
				if _bolt_torqued[i]:
					_hud_overlay.draw_arc(bp, 14.0, 0.0, TAU, 20, Color(0.32, 0.96, 0.54, 0.85), 2.5)
				elif _is_recommended_star_bolt(i):
					_hud_overlay.draw_arc(bp, 17.0, 0.0, TAU, 24, Color(1.0, 0.84, 0.25, 0.65 + 0.35 * pulse), 2.8)
		elif _s2_substep == 3:
			_hud_overlay.draw_arc(cpos, 28.0, 0.0, TAU, 28, Color(1.0, 0.84, 0.28, 0.55 + 0.45 * pulse), 3.0)

	elif stage == 3:
		if _s3_substep == 0:
			var aligned := absf(_bell_y_offset) <= 10.0
			var acol := Color(0.38, 0.92, 0.58) if aligned else Color(1.0, 0.68, 0.25)
			var bar := Rect2(Vector2(18, 18), Vector2(188, 24))
			_hud_overlay.draw_rect(bar, Color(0.10, 0.13, 0.18, 0.88), true)
			_hud_overlay.draw_rect(Rect2(bar.position, Vector2(bar.size.x * (1.0 - _bell_slide), bar.size.y)), acol, true)
			_hud_overlay.draw_rect(bar, Color(0.55, 0.70, 0.85), false, 1.5)
			_hud_overlay.draw_string(ThemeDB.fallback_font, bar.position + Vector2(8, 16), "MATE TO DOWELS: %d%%" % int((1.0 - _bell_slide) * 100.0), HORIZONTAL_ALIGNMENT_LEFT, 174, 11, Color.WHITE)
		elif _s3_substep == 1:
			for i in range(4):
				var bp := _bell_bolt_screen_pos(i)
				if _bell_bolts_done[i]:
					_hud_overlay.draw_arc(bp, 14.0, 0.0, TAU, 20, Color(0.32, 0.96, 0.54, 0.90), 2.8)
				else:
					var bcol := Color(0.96, 0.62, 0.22, 0.85) if _bell_bolts_greased[i] else Color(1.0, 0.84, 0.25, 0.55 + 0.45 * pulse)
					_hud_overlay.draw_arc(bp, 17.0, 0.0, TAU, 24, bcol, 2.8)
					if _bell_bolts_progress[i] > 0.01:
						_hud_overlay.draw_arc(bp, 22.0, -PI * 0.5, -PI * 0.5 + _bell_bolts_progress[i] * TAU, 24, Color(0.38, 0.96, 0.58), 2.8)
					_hud_overlay.draw_string(ThemeDB.fallback_font, bp + Vector2(-6, 5), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 12, 11, Color.WHITE)
		elif _s3_substep == 2:
			_hud_overlay.draw_rect(PEDAL_BOX_RECT, Color(0.10, 0.13, 0.18, 0.90), true)
			_hud_overlay.draw_rect(PEDAL_BOX_RECT, Color(0.42, 0.56, 0.74), false, 2.0)
			var top_y := PEDAL_BOX_RECT.position.y + 20.0
			var bot_y := PEDAL_BOX_RECT.end.y - 20.0
			var track_x := PEDAL_BOX_RECT.position.x + 36.0
			var track_h := bot_y - top_y
			_hud_overlay.draw_rect(Rect2(Vector2(track_x - 8, top_y), Vector2(16, track_h)), Color(0.18, 0.22, 0.28), true)
			_hud_overlay.draw_rect(Rect2(Vector2(track_x - 10, top_y + BITE_MIN * track_h), Vector2(20, (BITE_MAX - BITE_MIN) * track_h)), Color(0.24, 0.78, 0.44, 0.78), true)
			var py := top_y + _pedal_travel * track_h
			var in_bite := _pedal_floored_once and _pedal_travel >= BITE_MIN and _pedal_travel <= BITE_MAX
			_hud_overlay.draw_rect(Rect2(Vector2(track_x - 20, py - 9), Vector2(40, 18)), Color(0.35, 0.98, 0.55) if in_bite else Color(0.92, 0.76, 0.34), true)
			_hud_overlay.draw_string(ThemeDB.fallback_font, PEDAL_BOX_RECT.position + Vector2(66, 40), "BITE\nZONE", HORIZONTAL_ALIGNMENT_LEFT, 60, 11, Color(0.45, 0.95, 0.62))
			var status := "FLOOR FIRST" if not _pedal_floored_once else ("HOLDING %.0f%%" % ((_bite_hold_progress / BITE_HOLD_TARGET) * 100.0))
			_hud_overlay.draw_string(ThemeDB.fallback_font, PEDAL_BOX_RECT.position + Vector2(8, 184), status, HORIZONTAL_ALIGNMENT_CENTER, 116, 11, Color.GOLD)

	# Sparks / particles / WD-40 mist
	for p in _particles:
		var a := clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
		var c: Color = p["color"]
		c.a *= a
		_hud_overlay.draw_circle(p["pos"], float(p["size"]), c)

	# Flash overlay
	if _flash_alpha > 0.01:
		var fc := _flash_color
		fc.a = _flash_alpha * 0.30
		_hud_overlay.draw_rect(Rect2(Vector2.ZERO, VP_SIZE), fc, true)

	# Subtle zoom + orbit hint
	_hud_overlay.draw_string(ThemeDB.fallback_font, Vector2(VP_SIZE.x - 270, VP_SIZE.y - 10), "Pinch / scroll to zoom • Right-drag to orbit", HORIZONTAL_ALIGNMENT_RIGHT, 262, 11, Color(0.70, 0.78, 0.88, 0.65))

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
