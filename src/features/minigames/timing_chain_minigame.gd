extends Control

signal completed(misses: int)
signal cancelled()

const MODEL_PATH := "res://models/timing_chain.glb"
const RUST_TEX_PATH := "res://textures/clutch/bolt_rust_albedo.png"
const VP_SIZE := Vector2(676, 414)

const TORQUE_MIN := 18.0
const TORQUE_GOLD_MIN := 20.0
const TORQUE_GOLD_MAX := 22.0
const TORQUE_MAX := 24.0
const TORQUE_OVER := 29.0

const VERIFY_TARGET_RAD := 4.0 * PI # 2 full crank turns (720°) = 1 full cam cycle

enum ToolType { NONE = -1, SPANNER, WD40, GREASE_GUN, IMPACT_DRIVER, TORQUE_WRENCH }

var part_id: String = "timing_chain"
var part_display_name: String = "Timing Chain"
var part_cost: float = 0.0
var misses: int = 0
var finished: bool = false
var has_impact_wrench: bool = false
var _mileage: int = 60000
var _source_type: String = "classified"

var _active_tool: int = ToolType.NONE

# 5 stages:
# 0 = Set Engine to TDC (turn crank bolt CW with Spanner until all 3 marks align)
# 1 = Teardown (WD-40 rusty bolts -> unwind 4 guide/tensioner bolts CCW -> pull old chain off)
# 2 = Fit New Chain (seat new chain -> verify/align cam tooth mark to TDC)
# 3 = Torque & Tension (optional Grease Gun -> torque 4 bolts CW with Torque Wrench -> pull yellow tensioner pin)
# 4 = 720° Hand-Turn Check (turn crank bolt CW 2 full turns with Spanner)
var stage: int = 0

# Timing / sprocket angles (radians; 0 = 12 o'clock TDC)
var _crank_angle: float = 0.0
var _cam_l_angle: float = 0.0
var _cam_r_angle: float = 0.0
var _cam_r_tooth_err: float = 0.0
var _dragging_crank: bool = false
var _dragging_cam_align: bool = false
var _verify_accum_rad: float = 0.0

# Stage 1 & 3 bolts (Bolt_0, Bolt_1 = Tensioner; Bolt_2, Bolt_3 = Guide Rail)
var _s1_substep: int = 0 # 0 = unbolt 4 bolts, 1 = pull off old worn chain
var _bolt_removed: Array[bool] = [false, false, false, false]
var _bolt_unbolt: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _bolt_angle: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _bolt_rusty: Array[bool] = [false, false, false, false]
var _bolt_wd40_soak: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _bolt_oiled: Array[bool] = [false, false, false, false]
var _bolt_greased: Array[bool] = [false, false, false, false]
var _bolt_torqued: Array[bool] = [false, false, false, false]
var _active_bolt_idx: int = -1
var _active_torque_idx: int = -1
var _torque_val: float = 0.0

var _has_drag_angle: bool = false
var _last_drag_angle: float = 0.0
var _tool_2d_angle: float = 0.0
var _ratchet_accum: float = 0.0
var _wrong_dir_cd: float = 0.0

# Chain pull / seat state
var _dragging_old_chain: bool = false
var _old_chain_pull: float = 0.0
var _s2_substep: int = 0 # 0 = seat new chain, 1 = align cam R tooth to master link
var _dragging_new_chain: bool = false
var _new_chain_seat: float = 0.0

# Tensioner & pin state
var _s3_substep: int = 0 # 0 = torque 4 bolts, 1 = pull yellow locking pin
var _tension_amount: float = 1.0 # 1.0 tight, 0.0 slack
var _tensioner_pin_pulled: bool = false

# Active spray / grease state
var _cursor_pos: Vector2 = VP_SIZE * 0.5
var _spraying_wd40: bool = false
var _wd40_sfx_cd: float = 0.0
var _greasing_active: bool = false
var _grease_sfx_cd: float = 0.0

# 3D scene refs
var _vp_container: SubViewportContainer = null
var _sub_vp: SubViewport = null
var _cam: Camera3D = null
var _assembly_pivot: Node3D = null
var _cam_l_node: Node3D = null
var _cam_r_node: Node3D = null
var _crank_node: Node3D = null
var _chain_node: Node3D = null
var _rail_r_node: Node3D = null
var _piston_node: Node3D = null
var _pin_node: Node3D = null
var _bolt_nodes: Array[Node3D] = []
var _bolt_base_pos: Array[Vector3] = []
var _bolt_base_rot: Array[Vector3] = []
var _chain_base_pos: Vector3 = Vector3.ZERO
var _piston_base_pos: Vector3 = Vector3.ZERO
var _rail_r_base_rot: Vector3 = Vector3.ZERO

var _tool_spanner_3d: Node3D = null
var _tool_torque_3d: Node3D = null
var _tool_impact_3d: Node3D = null
var _tool_wd40_3d: Node3D = null
var _tool_grease_3d: Node3D = null
var _wd40_nozzle_tip: Marker3D = null

var _bolt_rusty_mat: StandardMaterial3D = null
var _bolt_oiled_mat: StandardMaterial3D = null
var _bolt_clean_mat: StandardMaterial3D = null
var _old_chain_mat: StandardMaterial3D = null

var _yaw: float = 0.24
var _pitch: float = -0.10
var _cam_dist: float = 0.78
var _cam_target_dist: float = 0.78
var _dragging_view: bool = false
var _hover_bolt_idx: int = -1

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
var _wd40_btn: Button = null
var _grease_btn: Button = null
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
	_active_tool = ToolType.NONE

	# Start engine noticeably away from TDC so player aligns it in Stage 0
	_crank_angle = deg_to_rad(randf_range(115.0, 245.0))
	_cam_l_angle = _crank_angle * 0.5
	_cam_r_angle = _crank_angle * 0.5
	_cam_r_tooth_err = deg_to_rad(randf_range(16.0, 26.0)) * (1.0 if randf() > 0.5 else -1.0)

	var rust_chance := clampf(float(_mileage) / 140000.0, 0.30, 0.85)
	if _source_type in ["barn_find", "salvage_auction"]:
		rust_chance = 0.88
	var any_rust := false
	for i in range(4):
		_bolt_rusty[i] = (not has_impact_wrench) and (randf() < rust_chance)
		if _bolt_rusty[i]:
			any_rust = true
	if not any_rust and not has_impact_wrench:
		_bolt_rusty[randi() % 4] = true

	_init_materials()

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
	title.text = "⚙️ Replace %s — DOHC Timing Service" % part_display_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36))
	vbox.add_child(title)

	var step_row := HBoxContainer.new()
	step_row.alignment = BoxContainer.ALIGNMENT_CENTER
	step_row.add_theme_constant_override("separation", 8)
	for step_name in ["1. Set TDC", "2. Teardown", "3. Fit Chain", "4. Torque & Pin", "5. 720° Check"]:
		var lbl := Label.new()
		lbl.text = step_name
		lbl.custom_minimum_size = Vector2(126, 22)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 12)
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

	_hud_overlay = Control.new()
	_hud_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_overlay.draw.connect(_draw_hud_overlay)
	_vp_container.add_child(_hud_overlay)

	_torque_bar = Control.new()
	_torque_bar.custom_minimum_size = Vector2(620, 28)
	_torque_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_torque_bar.visible = false
	_torque_bar.draw.connect(_draw_torque_bar)
	vbox.add_child(_torque_bar)

	# Tool selector bar
	var tool_row := HBoxContainer.new()
	tool_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tool_row.add_theme_constant_override("separation", 8)
	vbox.add_child(tool_row)

	_spanner_btn = Button.new()
	_spanner_btn.text = "🔧 Spanner"
	_spanner_btn.custom_minimum_size = Vector2(124, 30)
	_spanner_btn.focus_mode = Control.FOCUS_NONE
	_spanner_btn.pressed.connect(_select_tool.bind(ToolType.SPANNER))
	tool_row.add_child(_spanner_btn)

	_wd40_btn = Button.new()
	_wd40_btn.text = "🧴 WD-40 Spray"
	_wd40_btn.custom_minimum_size = Vector2(132, 30)
	_wd40_btn.focus_mode = Control.FOCUS_NONE
	_wd40_btn.pressed.connect(_select_tool.bind(ToolType.WD40))
	tool_row.add_child(_wd40_btn)

	_grease_btn = Button.new()
	_grease_btn.text = "🧈 Grease Gun"
	_grease_btn.custom_minimum_size = Vector2(126, 30)
	_grease_btn.focus_mode = Control.FOCUS_NONE
	_grease_btn.pressed.connect(_select_tool.bind(ToolType.GREASE_GUN))
	tool_row.add_child(_grease_btn)

	_impact_btn = Button.new()
	_impact_btn.text = "⚡ Impact" if has_impact_wrench else "🔒 Impact"
	_impact_btn.custom_minimum_size = Vector2(110, 30)
	_impact_btn.focus_mode = Control.FOCUS_NONE
	_impact_btn.disabled = not has_impact_wrench
	_impact_btn.pressed.connect(_select_tool.bind(ToolType.IMPACT_DRIVER))
	tool_row.add_child(_impact_btn)

	_torque_btn = Button.new()
	_torque_btn.text = "📏 Torque"
	_torque_btn.custom_minimum_size = Vector2(114, 30)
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
	_set_feedback("Equip 🔧 Spanner and turn the bottom Crankshaft bolt CW (↻) until all 3 yellow marks align at TDC!", Color(0.72, 0.88, 1.0))

func _init_materials() -> void:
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
	_bolt_clean_mat.albedo_color = Color(0.66, 0.70, 0.76)
	_bolt_clean_mat.metallic = 0.88
	_bolt_clean_mat.roughness = 0.26

	_old_chain_mat = StandardMaterial3D.new()
	_old_chain_mat.albedo_color = Color(0.32, 0.21, 0.13)
	_old_chain_mat.metallic = 0.38
	_old_chain_mat.roughness = 0.78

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
	for i in range(4):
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
	env.ambient_light_energy = 0.68
	var we := WorldEnvironment.new()
	we.environment = env
	world_root.add_child(we)

	_cam = Camera3D.new()
	_cam.fov = 36.0
	world_root.add_child(_cam)
	_cam.look_at_from_position(Vector3(0.0, 0.02, _cam_dist), Vector3(0.0, 0.01, 0.0), Vector3.UP)

	var key := DirectionalLight3D.new()
	key.light_energy = 1.65
	key.light_color = Color(1.0, 0.96, 0.90)
	key.rotation_degrees = Vector3(-30.0, 26.0, 0.0)
	world_root.add_child(key)

	var rim := OmniLight3D.new()
	rim.position = Vector3(-0.55, 0.40, 0.52)
	rim.omni_range = 3.5
	rim.light_energy = 1.15
	rim.light_color = Color(0.55, 0.78, 1.0)
	world_root.add_child(rim)

	_assembly_pivot = Node3D.new()
	world_root.add_child(_assembly_pivot)

	if ResourceLoader.exists(MODEL_PATH):
		var res := load(MODEL_PATH) as PackedScene
		if res:
			var inst := res.instantiate() as Node3D
			_assembly_pivot.add_child(inst)
			_cam_l_node = inst.get_node_or_null("CamSprocket_L") as Node3D
			_cam_r_node = inst.get_node_or_null("CamSprocket_R") as Node3D
			_crank_node = inst.get_node_or_null("CrankSprocket") as Node3D
			_chain_node = inst.get_node_or_null("TimingChain") as Node3D
			_rail_r_node = inst.get_node_or_null("TensionerRail_R") as Node3D
			_piston_node = inst.get_node_or_null("TensionerPiston") as Node3D
			_pin_node = inst.get_node_or_null("TensionerPin") as Node3D
			_tool_spanner_3d = inst.get_node_or_null("Tool_Spanner") as Node3D
			_tool_torque_3d = inst.get_node_or_null("Tool_TorqueWrench") as Node3D
			_tool_impact_3d = inst.get_node_or_null("Tool_ImpactDriver") as Node3D
			_tool_wd40_3d = inst.get_node_or_null("Tool_WD40") as Node3D
			_tool_grease_3d = inst.get_node_or_null("Tool_GreaseGun") as Node3D

			for t in [_tool_spanner_3d, _tool_torque_3d, _tool_impact_3d, _tool_wd40_3d, _tool_grease_3d]:
				if t:
					t.visible = false
			if _tool_wd40_3d:
				_wd40_nozzle_tip = Marker3D.new()
				_wd40_nozzle_tip.position = Vector3(0.0, 0.092, -0.112)
				_tool_wd40_3d.add_child(_wd40_nozzle_tip)
			if _chain_node:
				_chain_base_pos = _chain_node.position
			if _piston_node:
				_piston_base_pos = _piston_node.position
			if _rail_r_node:
				_rail_r_base_rot = _rail_r_node.rotation
			for i in range(4):
				var b := inst.get_node_or_null("Bolt_%d" % i) as Node3D
				if b:
					_bolt_nodes.append(b)
					_bolt_base_pos.append(b.position)
					_bolt_base_rot.append(b.rotation)

func _node_screen_pos(node: Node3D) -> Vector2:
	if not is_instance_valid(node) or not is_instance_valid(_cam):
		return VP_SIZE * 0.5
	return _cam.unproject_position(node.global_position)

func _crank_screen_pos() -> Vector2:
	return _node_screen_pos(_crank_node) if is_instance_valid(_crank_node) else Vector2(VP_SIZE.x * 0.5, VP_SIZE.y * 0.72)

func _cam_r_screen_pos() -> Vector2:
	return _node_screen_pos(_cam_r_node) if is_instance_valid(_cam_r_node) else Vector2(VP_SIZE.x * 0.65, VP_SIZE.y * 0.30)

func _pin_screen_pos() -> Vector2:
	return _node_screen_pos(_pin_node) if is_instance_valid(_pin_node) else Vector2(VP_SIZE.x * 0.72, VP_SIZE.y * 0.55)

func _bolt_screen_pos(idx: int) -> Vector2:
	if idx >= 0 and idx < _bolt_nodes.size() and is_instance_valid(_bolt_nodes[idx]):
		return _node_screen_pos(_bolt_nodes[idx])
	return VP_SIZE * 0.5

func _wd40_nozzle_screen_pos() -> Vector2:
	if is_instance_valid(_wd40_nozzle_tip):
		return _node_screen_pos(_wd40_nozzle_tip)
	return _cursor_pos

func _apply_bolt_material(idx: int) -> void:
	if idx < 0 or idx >= _bolt_nodes.size():
		return
	var b := _bolt_nodes[idx]
	if b is MeshInstance3D:
		var mi := b as MeshInstance3D
		if stage == 1 and _bolt_rusty[idx]:
			mi.set_surface_override_material(0, _bolt_rusty_mat)
		elif _bolt_oiled[idx] or _bolt_greased[idx]:
			mi.set_surface_override_material(0, _bolt_oiled_mat)
		else:
			mi.set_surface_override_material(0, _bolt_clean_mat)

func _sync_3d_scene() -> void:
	if not is_instance_valid(_assembly_pivot):
		return

	# Rotate sprockets (CW in screen XY = negative Z rotation in Godot right-handed coords)
	if _crank_node:
		_crank_node.rotation = Vector3(0.0, 0.0, -_crank_angle)
	if _cam_l_node:
		_cam_l_node.rotation = Vector3(0.0, 0.0, -_cam_l_angle)
	if _cam_r_node:
		var err := _cam_r_tooth_err if (stage == 2 and _s2_substep == 1) else 0.0
		_cam_r_node.rotation = Vector3(0.0, 0.0, -(_cam_r_angle + err))

	# Chain visibility, pull/seat animation, and worn vs brand-new material
	if _chain_node:
		_chain_node.visible = (stage == 0) or (stage == 1) or (stage >= 2)
		if stage == 1 and _s1_substep == 1:
			_chain_node.position = _chain_base_pos + Vector3(0.0, 0.0, _old_chain_pull * 0.24)
		elif stage == 2 and _s2_substep == 0:
			_chain_node.position = _chain_base_pos + Vector3(0.0, 0.0, lerpf(0.22, 0.0, _new_chain_seat))
		else:
			_chain_node.position = _chain_base_pos
		if _chain_node is MeshInstance3D:
			var cmi := _chain_node as MeshInstance3D
			if stage <= 1:
				cmi.set_surface_override_material(0, _old_chain_mat)
			else:
				cmi.set_surface_override_material(0, null)

	# Tensioner piston & locking pin
	if _piston_node:
		var ext := 1.0 if (stage == 0 or (stage == 3 and _tensioner_pin_pulled) or stage == 4) else 0.0
		_tension_amount = lerpf(_tension_amount, ext, 0.18)
		_piston_node.position = _piston_base_pos + Vector3((1.0 - _tension_amount) * 0.020, 0.0, 0.0)
	if _rail_r_node:
		_rail_r_node.rotation = _rail_r_base_rot + Vector3(0.0, 0.0, -(1.0 - _tension_amount) * 0.08)
	if _pin_node:
		_pin_node.visible = (stage == 3 and not _tensioner_pin_pulled)

	# Bolts
	for i in range(_bolt_nodes.size()):
		var b := _bolt_nodes[i]
		if not is_instance_valid(b):
			continue
		if stage == 0:
			b.visible = true
			b.position = _bolt_base_pos[i]
		elif stage == 1:
			b.visible = not _bolt_removed[i]
			b.position = _bolt_base_pos[i] + Vector3(0.0, 0.0, _bolt_unbolt[i] * 0.055)
			b.rotation = _bolt_base_rot[i] + Vector3(0.0, 0.0, _bolt_angle[i])
		elif stage == 2:
			b.visible = false
		else:
			b.visible = true
			b.position = _bolt_base_pos[i]
			b.rotation = _bolt_base_rot[i] + Vector3(0.0, 0.0, _bolt_angle[i])
		_apply_bolt_material(i)

	# 3D Hovering Tools
	var cx := (_cursor_pos.x / VP_SIZE.x - 0.5) * 0.46
	var cy := -(_cursor_pos.y / VP_SIZE.y - 0.5) * 0.30

	if _tool_spanner_3d:
		var sp_active := (_active_tool == ToolType.SPANNER)
		_tool_spanner_3d.visible = sp_active
		if sp_active:
			if _dragging_crank and is_instance_valid(_crank_node):
				_tool_spanner_3d.position = _crank_node.position + Vector3(0.0, 0.0, 0.032)
				_tool_spanner_3d.rotation = Vector3(0.0, 0.0, -_tool_2d_angle)
			elif _active_bolt_idx >= 0 and _active_bolt_idx < _bolt_nodes.size():
				_tool_spanner_3d.position = _bolt_nodes[_active_bolt_idx].position + Vector3(0.0, 0.0, 0.024)
				_tool_spanner_3d.rotation = Vector3(0.0, 0.0, -_tool_2d_angle)
			else:
				_tool_spanner_3d.position = _tool_spanner_3d.position.lerp(Vector3(cx, cy, 0.075), 0.30)
				_tool_spanner_3d.rotation = Vector3(0.0, 0.0, -0.35)

	if _tool_wd40_3d:
		var wd_active := (stage == 1 and _s1_substep == 0 and _active_tool == ToolType.WD40)
		_tool_wd40_3d.visible = wd_active
		if wd_active:
			var target := Vector3(cx - 0.01, cy - 0.085, 0.14)
			_tool_wd40_3d.position = _tool_wd40_3d.position.lerp(target, 0.28)
			_tool_wd40_3d.rotation = Vector3(-0.22 if _spraying_wd40 else -0.08, 0.0, -0.10)

	if _tool_grease_3d:
		var gr_active := (_active_tool == ToolType.GREASE_GUN) and ((stage == 1 and _s1_substep == 0) or (stage == 3 and _s3_substep == 0))
		_tool_grease_3d.visible = gr_active
		if gr_active:
			_tool_grease_3d.position = _tool_grease_3d.position.lerp(Vector3(cx, cy - 0.02, 0.12), 0.28)
			_tool_grease_3d.rotation = Vector3(-0.28 if _greasing_active else -0.14, 0.0, 0.18)

	if _tool_impact_3d:
		var im_active := (stage == 1 and _s1_substep == 0 and _active_tool == ToolType.IMPACT_DRIVER and _active_bolt_idx != -1)
		_tool_impact_3d.visible = im_active
		if im_active and _active_bolt_idx < _bolt_nodes.size():
			_tool_impact_3d.position = _bolt_nodes[_active_bolt_idx].position + Vector3(0.0, 0.0, 0.045)

	if _tool_torque_3d:
		var tq_active := (stage == 3 and _s3_substep == 0 and _active_tool == ToolType.TORQUE_WRENCH)
		_tool_torque_3d.visible = tq_active
		if tq_active:
			if _active_torque_idx >= 0 and _active_torque_idx < _bolt_nodes.size():
				_tool_torque_3d.position = _bolt_nodes[_active_torque_idx].position + Vector3(0.0, 0.0, 0.028)
				_tool_torque_3d.rotation = Vector3(0.0, 0.0, -_tool_2d_angle)
			else:
				_tool_torque_3d.position = _tool_torque_3d.position.lerp(Vector3(cx, cy, 0.08), 0.30)
				_tool_torque_3d.rotation = Vector3(0.0, 0.0, -0.30)

func _select_tool(t: int) -> void:
	if t == ToolType.IMPACT_DRIVER and not has_impact_wrench:
		return
	if _active_tool == t:
		_spraying_wd40 = false
		_greasing_active = false
		_active_bolt_idx = -1
		_active_torque_idx = -1
		_dragging_crank = false
		_active_tool = ToolType.NONE
		_update_tool_buttons()
		Global.play_sound("plug_clip", 0.05)
		_set_feedback("Put back tool.", Color(0.72, 0.86, 0.98))
		return
	_spraying_wd40 = false
	_greasing_active = false
	_active_tool = t
	_update_tool_buttons()
	Global.play_sound("plug_clip", 0.05)
	match t:
		ToolType.SPANNER:
			if stage == 0 or stage == 4:
				_set_feedback("Drag CLOCKWISE (↻) around the bottom Crankshaft bolt!", Color(0.72, 0.88, 1.0))
			else:
				_set_feedback("Drag COUNTER-CLOCKWISE (↺) around each guide/tensioner bolt to unwind!", Color(0.72, 0.88, 1.0))
		ToolType.WD40:
			_set_feedback("Aim the red straw at a rusty bolt & hold Left Click to spray WD-40!", Color(0.45, 0.90, 1.0))
		ToolType.GREASE_GUN:
			_set_feedback("Hold Left Click on any bolt to apply copper anti-seize grease!", Color(1.0, 0.78, 0.32))
		ToolType.TORQUE_WRENCH:
			_set_feedback("Drag CLOCKWISE (↻) on each bolt — release inside 18–24 Nm!", Color(0.72, 0.90, 1.0))

func _update_tool_buttons() -> void:
	var cols := {
		ToolType.SPANNER: _spanner_btn,
		ToolType.WD40: _wd40_btn,
		ToolType.GREASE_GUN: _grease_btn,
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
		_wd40_btn.visible = (stage == 1 and _s1_substep == 0)
		_wd40_btn.text = "↩ Put Back WD-40" if _active_tool == ToolType.WD40 else "🧴 WD-40 Spray"
	if is_instance_valid(_grease_btn):
		_grease_btn.visible = (stage == 1 and _s1_substep == 0) or (stage == 3 and _s3_substep == 0)
		_grease_btn.text = "↩ Put Back Grease" if _active_tool == ToolType.GREASE_GUN else "🧈 Grease Gun"
	if is_instance_valid(_torque_btn):
		_torque_btn.text = "↩ Put Back Torque" if _active_tool == ToolType.TORQUE_WRENCH else "📏 Torque"

func _is_at_tdc(angle: float, tol_deg: float = 8.0) -> bool:
	return absf(wrapf(angle, -PI, PI)) <= deg_to_rad(tol_deg)

func _process(delta: float) -> void:
	_anim_time += delta
	_wd40_sfx_cd = maxf(0.0, _wd40_sfx_cd - delta)
	_grease_sfx_cd = maxf(0.0, _grease_sfx_cd - delta)
	_wrong_dir_cd = maxf(0.0, _wrong_dir_cd - delta)

	if is_instance_valid(_assembly_pivot):
		_assembly_pivot.rotation.y = lerpf(_assembly_pivot.rotation.y, _yaw, delta * 10.0)
		_assembly_pivot.rotation.x = lerpf(_assembly_pivot.rotation.x, _pitch, delta * 10.0)
	if is_instance_valid(_cam):
		_cam_dist = lerpf(_cam_dist, _cam_target_dist, delta * 10.0)
		_cam.look_at_from_position(Vector3(0.0, 0.02, _cam_dist), Vector3(0.0, 0.01, 0.0), Vector3.UP)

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

	# WD-40 spray stream from 3D nozzle tip
	if stage == 1 and _s1_substep == 0 and _active_tool == ToolType.WD40 and _spraying_wd40:
		var nozzle := _wd40_nozzle_screen_pos()
		var dir := (_cursor_pos - nozzle).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector2(0.0, -1.0)
		var dist := clampf(nozzle.distance_to(_cursor_pos), 24.0, 90.0)
		for k in range(4):
			var spread := Vector2(randf_range(-0.22, 0.22), randf_range(-0.22, 0.22))
			_particles.append({
				"pos": nozzle + Vector2(randf_range(-3, 3), randf_range(-3, 3)),
				"vel": (dir + spread).normalized() * randf_range(dist * 2.2, dist * 3.6),
				"life": randf_range(0.16, 0.30),
				"max_life": 0.30,
				"color": Color(0.62, 0.88, 1.0, 0.85),
				"size": randf_range(2.2, 4.2),
			})
		if _wd40_sfx_cd <= 0.0:
			_wd40_sfx_cd = 0.11
			Global.play_sound("scrub", 0.06, 1.75)
		for i in range(4):
			if _bolt_removed[i] or not _bolt_rusty[i]:
				continue
			if nozzle.distance_to(_bolt_screen_pos(i)) <= 50.0 or _cursor_pos.distance_to(_bolt_screen_pos(i)) <= 36.0:
				_bolt_wd40_soak[i] = minf(1.0, _bolt_wd40_soak[i] + delta * 1.65)
				if _bolt_wd40_soak[i] >= 1.0:
					_bolt_rusty[i] = false
					_bolt_oiled[i] = true
					Global.play_sound("chime", 0.04, 1.25)
					_spawn_sparks(_bolt_screen_pos(i), Color(0.45, 0.90, 1.0), 10)
					_set_feedback("Bolt #%d soaked loose ✓!" % (i + 1), Color(0.45, 0.94, 1.0))

	# Grease Gun application
	if _active_tool == ToolType.GREASE_GUN and _greasing_active:
		if _grease_sfx_cd <= 0.0:
			_grease_sfx_cd = 0.18
			Global.play_sound("plug_clip", 0.05, 0.72)
		_particles.append({
			"pos": _cursor_pos + Vector2(randf_range(-5, 5), randf_range(-5, 5)),
			"vel": Vector2(randf_range(-16, 16), randf_range(-16, 26)),
			"life": randf_range(0.18, 0.34),
			"max_life": 0.34,
			"color": Color(0.92, 0.56, 0.16, 0.90),
			"size": randf_range(2.6, 4.2),
		})
		for i in range(4):
			if stage == 1 and _bolt_removed[i]:
				continue
			if not _bolt_greased[i] and _cursor_pos.distance_to(_bolt_screen_pos(i)) <= 34.0:
				_bolt_greased[i] = true
				_bolt_oiled[i] = true
				Global.play_sound("chime", 0.04, 1.15)
				_spawn_sparks(_bolt_screen_pos(i), Color(0.96, 0.64, 0.22), 8)
				_set_feedback("Copper anti-seize grease applied to Bolt #%d ✓!" % (i + 1), Color(1.0, 0.78, 0.34))

	# Impact Driver hold-to-zip (Stage 1A)
	if stage == 1 and _s1_substep == 0 and _active_bolt_idx != -1 and _active_tool == ToolType.IMPACT_DRIVER and has_impact_wrench:
		var idx := _active_bolt_idx
		_bolt_unbolt[idx] = minf(1.0, _bolt_unbolt[idx] + delta * 1.95)
		_bolt_angle[idx] -= delta * 26.0
		_ratchet_accum += delta
		if _ratchet_accum >= 0.11:
			_ratchet_accum = 0.0
			Global.play_sound("ratchet", 0.05, 1.35)
		if _bolt_unbolt[idx] >= 1.0:
			_pop_bolt_out(idx)

	if is_instance_valid(_torque_bar):
		_torque_bar.visible = (stage == 3 and _s3_substep == 0)
		if _torque_bar.visible:
			_torque_bar.queue_redraw()

	_sync_3d_scene()
	if is_instance_valid(_hud_overlay):
		_hud_overlay.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_on_cancel_pressed()
		get_viewport().set_input_as_handled()

func _pop_bolt_out(idx: int) -> void:
	_bolt_removed[idx] = true
	_active_bolt_idx = -1
	_has_drag_angle = false
	Global.play_sound("bolt_pop", 0.08)
	_spawn_sparks(_bolt_screen_pos(idx), Color(0.95, 0.78, 0.35), 10)
	if _all_true(_bolt_removed):
		_s1_substep = 1
		_active_tool = ToolType.NONE
		_update_tool_buttons()
		_update_stage_ui()
		_set_feedback("All 4 bolts removed! Drag across the old stretched Timing Chain to pull it off.", Color(0.45, 0.92, 0.62))
	else:
		_set_feedback("Bolt #%d removed ✓! Unwind remaining guide & tensioner bolts." % (idx + 1), Color(0.75, 0.90, 1.0))

func _on_vp_gui_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_cam_target_dist = clampf(_cam_target_dist - 0.08, 0.34, 1.15)
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_cam_target_dist = clampf(_cam_target_dist + 0.08, 0.34, 1.15)
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_dragging_view = event.pressed
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_cursor_pos = event.position
				var handled := _handle_mouse_down(event.position)
				if not handled:
					_dragging_view = true
			else:
				_dragging_view = false
				_handle_mouse_up(event.position)
	elif event is InputEventMouseMotion:
		_cursor_pos = event.position
		if _dragging_view:
			_yaw = wrapf(_yaw + event.relative.x * 0.012, -PI, PI)
			_pitch = clampf(_pitch + event.relative.y * 0.010, -0.9, 0.9)
		else:
			_update_hover(event.position)
			_handle_mouse_move(event.position, event.relative)

func _update_hover(mpos: Vector2) -> void:
	_hover_bolt_idx = -1
	if (stage == 1 and _s1_substep == 0) or (stage == 3 and _s3_substep == 0):
		for i in range(4):
			if stage == 1 and _bolt_removed[i]:
				continue
			if stage == 3 and _bolt_torqued[i]:
				continue
			if mpos.distance_to(_bolt_screen_pos(i)) <= 28.0:
				_hover_bolt_idx = i
				return

func _handle_mouse_down(mpos: Vector2) -> bool:
	if stage == 0 or stage == 4:
		if mpos.distance_to(_crank_screen_pos()) <= 52.0:
			if _active_tool != ToolType.SPANNER:
				Global.play_sound("error", 0.05)
				_set_feedback("Equip the 🔧 Spanner to hand-turn the Crankshaft bolt CW (↻)!", Color(1.0, 0.72, 0.32))
				return true
			_dragging_crank = true
			_has_drag_angle = false
			_ratchet_accum = 0.0
			_tool_2d_angle = (mpos - _crank_screen_pos()).angle()
			return true

	elif stage == 1:
		if _s1_substep == 0:
			if _active_tool == ToolType.WD40:
				_spraying_wd40 = true
				return true
			if _active_tool == ToolType.GREASE_GUN:
				_greasing_active = true
				return true
			for i in range(4):
				if _bolt_removed[i]:
					continue
				if mpos.distance_to(_bolt_screen_pos(i)) <= 28.0:
					if _active_tool != ToolType.SPANNER and _active_tool != ToolType.IMPACT_DRIVER:
						Global.play_sound("error", 0.05)
						_set_feedback("Equip 🔧 Spanner (or ⚡ Impact Driver) to unwind bolts!", Color(1.0, 0.72, 0.32))
						return true
					_active_bolt_idx = i
					_has_drag_angle = false
					_ratchet_accum = 0.0
					_tool_2d_angle = (mpos - _bolt_screen_pos(i)).angle()
					return true
		elif _s1_substep == 1:
			if mpos.distance_to(VP_SIZE * 0.5) <= 170.0:
				_dragging_old_chain = true
				return true

	elif stage == 2:
		if _s2_substep == 0:
			if mpos.distance_to(VP_SIZE * 0.5) <= 170.0:
				_dragging_new_chain = true
				return true
		elif _s2_substep == 1:
			if mpos.distance_to(_cam_r_screen_pos()) <= 68.0:
				_dragging_cam_align = true
				_has_drag_angle = false
				return true

	elif stage == 3:
		if _s3_substep == 0:
			if _active_tool == ToolType.GREASE_GUN:
				_greasing_active = true
				return true
			for i in range(4):
				if _bolt_torqued[i]:
					continue
				if mpos.distance_to(_bolt_screen_pos(i)) <= 28.0:
					if _active_tool != ToolType.TORQUE_WRENCH:
						Global.play_sound("error", 0.05)
						_set_feedback("Select 📏 Torque Wrench to torque tensioner & guide bolts to 18–24 Nm!", Color(1.0, 0.72, 0.32))
						return true
					_active_torque_idx = i
					_torque_val = 0.0
					_has_drag_angle = false
					_ratchet_accum = 0.0
					_tool_2d_angle = (mpos - _bolt_screen_pos(i)).angle()
					return true
		elif _s3_substep == 1:
			if mpos.distance_to(_pin_screen_pos()) <= 44.0:
				_tensioner_pin_pulled = true
				Global.play_sound("torque_click", 0.05, 1.05)
				_spawn_sparks(_pin_screen_pos(), Color(1.0, 0.85, 0.25), 12)
				_trigger_flash(Color(0.35, 0.95, 0.55), 0.45)
				stage = 4
				_verify_accum_rad = 0.0
				_active_tool = ToolType.SPANNER
				_update_tool_buttons()
				_update_stage_ui()
				_set_feedback("Tensioner snapped tight ✓! Hand-turn Crankshaft 2 full turns CW (720°) to verify.", Color(0.45, 0.95, 0.65))
				return true
	return false

func _handle_mouse_move(mpos: Vector2, rel: Vector2) -> void:
	if (stage == 0 or stage == 4) and _dragging_crank:
		var cp := _crank_screen_pos()
		var new_ang := (mpos - cp).angle()
		_tool_2d_angle = new_ang
		if not _has_drag_angle:
			_last_drag_angle = new_ang
			_has_drag_angle = true
			return
		var delta_ang := wrapf(new_ang - _last_drag_angle, -PI, PI)
		_last_drag_angle = new_ang
		if delta_ang > 0.005:
			_crank_angle += delta_ang
			_cam_l_angle += delta_ang * 0.5
			_cam_r_angle += delta_ang * 0.5
			_ratchet_accum += delta_ang
			if _ratchet_accum >= 0.55:
				_ratchet_accum = 0.0
				Global.play_sound("ratchet", 0.06, 0.95)
			if stage == 0:
				if _is_at_tdc(_crank_angle) and _is_at_tdc(_cam_l_angle) and _is_at_tdc(_cam_r_angle):
					_crank_angle = 0.0
					_cam_l_angle = 0.0
					_cam_r_angle = 0.0
					_dragging_crank = false
					Global.play_sound("chime", 0.04)
					_trigger_flash(Color(0.35, 0.95, 0.55), 0.40)
					stage = 1
					_s1_substep = 0
					_active_tool = ToolType.NONE
					_update_tool_buttons()
					_update_stage_ui()
					if _has_rusty_bolt():
						_set_feedback("Engine locked at TDC ✓! Spray WD-40 on rusty bolts, then unwind all 4 bolts CCW (↺).", Color(0.98, 0.76, 0.34))
					else:
						_set_feedback("Engine locked at TDC ✓! Unwind all 4 guide & tensioner bolts CCW (↺).", Color(0.45, 0.95, 0.65))
			elif stage == 4:
				_verify_accum_rad += delta_ang
				var pct := clampf(_verify_accum_rad / VERIFY_TARGET_RAD, 0.0, 1.0)
				_set_feedback("720° Hand-Turn Check: %d° / 720° — smooth, zero valve binding!" % int(pct * 720.0), Color(0.45, 0.94, 1.0))
				if _verify_accum_rad >= VERIFY_TARGET_RAD:
					_crank_angle = 0.0
					_cam_l_angle = 0.0
					_cam_r_angle = 0.0
					_dragging_crank = false
					_finish_minigame()
		elif delta_ang < -0.06 and _wrong_dir_cd <= 0.0:
			_wrong_dir_cd = 0.8
			_set_feedback("Always turn the Crankshaft CLOCKWISE (↻)!", Color(1.0, 0.78, 0.34))

	elif stage == 1:
		if _s1_substep == 0 and _active_bolt_idx != -1 and _active_tool == ToolType.SPANNER:
			var idx := _active_bolt_idx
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
				var total_needed := (5.0 * PI) if _bolt_rusty[idx] else (2.6 * PI)
				_bolt_angle[idx] -= turn
				_bolt_unbolt[idx] = clampf(_bolt_unbolt[idx] + turn / total_needed, 0.0, 1.0)
				_ratchet_accum += turn
				if _ratchet_accum >= 0.58:
					_ratchet_accum = 0.0
					Global.play_sound("ratchet", 0.07, lerpf(0.92, 1.24, _bolt_unbolt[idx]))
				if _bolt_unbolt[idx] >= 1.0:
					_pop_bolt_out(idx)
			elif delta_ang > 0.06 and _wrong_dir_cd <= 0.0:
				_wrong_dir_cd = 0.8
				_set_feedback("Turn COUNTER-CLOCKWISE (↺) to unwind bolts!", Color(1.0, 0.78, 0.34))
		elif _s1_substep == 1 and _dragging_old_chain:
			_old_chain_pull = clampf(_old_chain_pull + rel.length() * 0.008, 0.0, 1.0)
			if _old_chain_pull >= 0.92:
				_dragging_old_chain = false
				Global.play_sound("part_clunk", 0.06)
				_trigger_flash(Color(0.35, 0.95, 0.55), 0.35)
				stage = 2
				_s2_substep = 0
				_new_chain_seat = 0.0
				_update_tool_buttons()
				_update_stage_ui()
				_set_feedback("Old worn chain removed! Drag across the sprockets to seat the new Timing Chain.", Color(0.45, 0.95, 0.65))

	elif stage == 2:
		if _s2_substep == 0 and _dragging_new_chain:
			_new_chain_seat = clampf(_new_chain_seat + rel.length() * 0.010, 0.0, 1.0)
			if _new_chain_seat >= 0.95:
				_dragging_new_chain = false
				_new_chain_seat = 1.0
				_s2_substep = 1
				Global.play_sound("part_clunk", 0.05)
				_update_stage_ui()
				_set_feedback("New chain fitted! Right Cam is off by 1 tooth — nudge it to align with the gold link!", Color(1.0, 0.82, 0.34))
		elif _s2_substep == 1 and _dragging_cam_align:
			var cp := _cam_r_screen_pos()
			var new_ang := (mpos - cp).angle()
			if not _has_drag_angle:
				_last_drag_angle = new_ang
				_has_drag_angle = true
				return
			var delta_ang := wrapf(new_ang - _last_drag_angle, -PI, PI)
			_last_drag_angle = new_ang
			_cam_r_tooth_err = clampf(_cam_r_tooth_err + delta_ang, -0.7, 0.7)
			if absf(_cam_r_tooth_err) <= deg_to_rad(4.5):
				_cam_r_tooth_err = 0.0
				_dragging_cam_align = false
				Global.play_sound("chime", 0.04)
				_trigger_flash(Color(0.35, 0.95, 0.55), 0.40)
				stage = 3
				_s3_substep = 0
				_active_tool = ToolType.TORQUE_WRENCH
				_update_tool_buttons()
				_update_stage_ui()
				_set_feedback("All 3 master links aligned ✓! Torque the 4 bolts CW (18–24 Nm) with 📏 Torque Wrench.", Color(0.45, 0.95, 0.65))

	elif stage == 3 and _s3_substep == 0 and _active_torque_idx != -1:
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
			var speed := 2.4 if _bolt_greased[idx] else 3.0
			_bolt_angle[idx] += delta_ang
			_torque_val += (delta_ang / (speed * PI)) * TORQUE_OVER
			_ratchet_accum += delta_ang
			if _ratchet_accum >= 0.56:
				_ratchet_accum = 0.0
				Global.play_sound("ratchet", 0.06, lerpf(0.86, 1.34, clampf(_torque_val / TORQUE_OVER, 0.0, 1.0)))
			if _torque_val >= TORQUE_OVER:
				misses += 1
				Global.play_sound("error", 0.05)
				_trigger_flash(Color(0.95, 0.25, 0.25), 0.55)
				_trigger_shake(6.0)
				_set_feedback("OVER-TORQUED (>29 Nm)! Backed off — release inside 18–24 Nm!", Color(1.0, 0.42, 0.36))
				_active_torque_idx = -1
				_torque_val = 0.0
				_has_drag_angle = false
		elif delta_ang < -0.06 and _wrong_dir_cd <= 0.0:
			_wrong_dir_cd = 0.8
			_set_feedback("Turn CLOCKWISE (↻) with the Torque Wrench to tighten!", Color(1.0, 0.78, 0.34))

func _handle_mouse_up(_mpos: Vector2) -> void:
	_spraying_wd40 = false
	_greasing_active = false
	_dragging_crank = false
	_dragging_cam_align = false
	_active_bolt_idx = -1
	_has_drag_angle = false
	if stage == 1 and _s1_substep == 1 and _dragging_old_chain:
		_dragging_old_chain = false
	elif stage == 2 and _s2_substep == 0 and _dragging_new_chain:
		_dragging_new_chain = false
	elif stage == 3 and _s3_substep == 0 and _active_torque_idx != -1:
		var idx := _active_torque_idx
		_active_torque_idx = -1
		if _torque_val >= TORQUE_MIN and _torque_val <= TORQUE_MAX:
			_bolt_torqued[idx] = true
			Global.play_sound("torque_click", 0.04)
			_spawn_sparks(_bolt_screen_pos(idx), Color(0.38, 0.96, 0.58), 10)
			if _all_true(_bolt_torqued):
				_s3_substep = 1
				_active_tool = ToolType.NONE
				_update_tool_buttons()
				_update_stage_ui()
				_set_feedback("All 4 bolts torqued ✓! Click the yellow Tensioner Pin to snap the chain tight.", Color(0.45, 0.95, 0.65))
			else:
				var gold := _torque_val >= TORQUE_GOLD_MIN and _torque_val <= TORQUE_GOLD_MAX
				var tag := " (GOLD ✓)" if gold else ""
				_set_feedback("Bolt #%d torqued ✓ (%.1f Nm)%s — torque the remaining bolts!" % [idx + 1, _torque_val, tag], Color(0.75, 0.92, 1.0))
		else:
			_set_feedback("Released too early (%.1f Nm) — turn CW until 18–24 Nm!" % _torque_val, Color(1.0, 0.76, 0.30))
		_torque_val = 0.0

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
		0: _subtitle_label.text = "Step 1: Equip 🔧 Spanner & turn bottom Crankshaft bolt CW (↻) until all 3 marks align at TDC."
		1:
			if _s1_substep == 0:
				_subtitle_label.text = "Step 2A: Spray WD-40 on rusty bolts, then unwind all 4 guide & tensioner bolts CCW (↺)."
			else:
				_subtitle_label.text = "Step 2B: Drag across the old stretched Timing Chain to pull it off the sprockets."
		2:
			if _s2_substep == 0:
				_subtitle_label.text = "Step 3A: Drag across the sprockets to seat the new Timing Chain."
			else:
				_subtitle_label.text = "Step 3B: Drag the right Cam Sprocket slightly to align its yellow mark with the gold master link."
		3:
			if _s3_substep == 0:
				_subtitle_label.text = "Step 4A: Torque all 4 bolts CW (↻) with 📏 Torque Wrench to 18–24 Nm (optional 🧈 Grease)."
			else:
				_subtitle_label.text = "Step 4B: Click & pull the yellow Tensioner Locking Pin to tension the chain!"
		4: _subtitle_label.text = "Step 5: Hand-turn the Crankshaft bolt CW (↻) 2 full turns (720°) with 🔧 Spanner to verify timing."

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
		var spd := randf_range(40.0, 120.0)
		_particles.append({
			"pos": pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"life": randf_range(0.18, 0.36),
			"max_life": 0.36,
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
	_torque_bar.draw_string(ThemeDB.fallback_font, Vector2(10, 19), "TORQUE: %.1f Nm (Target: 18–24 Nm)" % _torque_val, HORIZONTAL_ALIGNMENT_LEFT, 320, 12, Color.WHITE)

func _draw_hud_overlay() -> void:
	var pulse := 0.5 + 0.5 * sin(_anim_time * 6.0)

	if stage == 0:
		var cp := _crank_screen_pos()
		_hud_overlay.draw_arc(cp, 36.0, 0.0, TAU, 28, Color(1.0, 0.84, 0.25, 0.55 + 0.45 * pulse), 2.6)
		_hud_overlay.draw_string(ThemeDB.fallback_font, cp + Vector2(-46, 50), "TURN CRANK ↻", HORIZONTAL_ALIGNMENT_CENTER, 92, 11, Color(1.0, 0.86, 0.32))
	elif stage == 1:
		if _s1_substep == 0:
			for i in range(4):
				if _bolt_removed[i]:
					continue
				var bp := _bolt_screen_pos(i)
				var is_active := (i == _active_bolt_idx) or (i == _hover_bolt_idx)
				var rcol := Color(0.88, 0.44, 0.20) if _bolt_rusty[i] else (Color(0.45, 0.88, 1.0) if _bolt_oiled[i] else Color(0.76, 0.86, 0.96))
				_hud_overlay.draw_arc(bp, 17.0 if is_active else 13.0, 0.0, TAU, 22, Color(1.0, 0.86, 0.30, 0.9) if is_active else Color(rcol.r, rcol.g, rcol.b, 0.72), 2.4 if is_active else 1.8)
				if _bolt_rusty[i] and _bolt_wd40_soak[i] > 0.01:
					_hud_overlay.draw_arc(bp, 22.0, -PI * 0.5, -PI * 0.5 + _bolt_wd40_soak[i] * TAU, 24, Color(0.40, 0.88, 1.0), 2.8)
				if _bolt_unbolt[i] > 0.01:
					_hud_overlay.draw_arc(bp, 21.0, -PI * 0.5, -PI * 0.5 + _bolt_unbolt[i] * TAU, 24, Color(0.38, 0.96, 0.58), 2.8)
		else:
			var bar := Rect2(Vector2(18, 18), Vector2(188, 24))
			_hud_overlay.draw_rect(bar, Color(0.10, 0.13, 0.18, 0.88), true)
			_hud_overlay.draw_rect(Rect2(bar.position, Vector2(bar.size.x * _old_chain_pull, bar.size.y)), Color(0.95, 0.62, 0.28), true)
			_hud_overlay.draw_rect(bar, Color(0.65, 0.72, 0.82), false, 1.5)
			_hud_overlay.draw_string(ThemeDB.fallback_font, bar.position + Vector2(8, 16), "REMOVE CHAIN: %d%%" % int(_old_chain_pull * 100.0), HORIZONTAL_ALIGNMENT_LEFT, 174, 11, Color.WHITE)
	elif stage == 2:
		if _s2_substep == 0:
			var bar := Rect2(Vector2(18, 18), Vector2(188, 24))
			_hud_overlay.draw_rect(bar, Color(0.10, 0.13, 0.18, 0.88), true)
			_hud_overlay.draw_rect(Rect2(bar.position, Vector2(bar.size.x * _new_chain_seat, bar.size.y)), Color(0.38, 0.92, 0.58), true)
			_hud_overlay.draw_rect(bar, Color(0.55, 0.75, 0.65), false, 1.5)
			_hud_overlay.draw_string(ThemeDB.fallback_font, bar.position + Vector2(8, 16), "SEAT NEW CHAIN: %d%%" % int(_new_chain_seat * 100.0), HORIZONTAL_ALIGNMENT_LEFT, 174, 11, Color.WHITE)
		else:
			var cp := _cam_r_screen_pos()
			var aligned := absf(_cam_r_tooth_err) <= deg_to_rad(4.5)
			var col := Color(0.32, 0.96, 0.52) if aligned else Color(1.0, 0.68, 0.25)
			_hud_overlay.draw_arc(cp, 46.0, 0.0, TAU, 28, col, 2.8)
			_hud_overlay.draw_rect(Rect2(Vector2(18, 18), Vector2(188, 52)), Color(0.10, 0.13, 0.18, 0.90), true)
			_hud_overlay.draw_rect(Rect2(Vector2(18, 18), Vector2(188, 52)), col, false, 1.5)
			_hud_overlay.draw_string(ThemeDB.fallback_font, Vector2(26, 40), "CAM R TIMING MARK", HORIZONTAL_ALIGNMENT_LEFT, 170, 11, Color(0.80, 0.86, 0.94))
			_hud_overlay.draw_string(ThemeDB.fallback_font, Vector2(26, 58), "ALIGNED ✓" if aligned else "OFF BY %.1f°" % rad_to_deg(absf(_cam_r_tooth_err)), HORIZONTAL_ALIGNMENT_LEFT, 170, 13, col)
	elif stage == 3:
		if _s3_substep == 0:
			for i in range(4):
				var bp := _bolt_screen_pos(i)
				if _bolt_torqued[i]:
					_hud_overlay.draw_arc(bp, 14.0, 0.0, TAU, 20, Color(0.32, 0.96, 0.54, 0.90), 2.6)
				else:
					var bcol := Color(0.96, 0.62, 0.22, 0.85) if _bolt_greased[i] else Color(1.0, 0.84, 0.25, 0.55 + 0.45 * pulse)
					_hud_overlay.draw_arc(bp, 17.0, 0.0, TAU, 24, bcol, 2.6)
		else:
			var pp := _pin_screen_pos()
			_hud_overlay.draw_arc(pp, 28.0, 0.0, TAU, 26, Color(1.0, 0.86, 0.22, 0.55 + 0.45 * pulse), 3.0)
			_hud_overlay.draw_string(ThemeDB.fallback_font, pp + Vector2(-42, 42), "PULL PIN", HORIZONTAL_ALIGNMENT_CENTER, 84, 11, Color.GOLD)
	elif stage == 4:
		var pct := clampf(_verify_accum_rad / VERIFY_TARGET_RAD, 0.0, 1.0)
		var cp := _crank_screen_pos()
		_hud_overlay.draw_arc(cp, 38.0, -PI * 0.5, -PI * 0.5 + pct * TAU, 32, Color(0.38, 0.96, 0.58), 3.2)
		var bar := Rect2(Vector2(18, 18), Vector2(188, 24))
		_hud_overlay.draw_rect(bar, Color(0.10, 0.13, 0.18, 0.88), true)
		_hud_overlay.draw_rect(Rect2(bar.position, Vector2(bar.size.x * pct, bar.size.y)), Color(0.38, 0.92, 0.58), true)
		_hud_overlay.draw_rect(bar, Color(0.55, 0.75, 0.65), false, 1.5)
		_hud_overlay.draw_string(ThemeDB.fallback_font, bar.position + Vector2(8, 16), "720° CHECK: %d°" % int(pct * 720.0), HORIZONTAL_ALIGNMENT_LEFT, 174, 11, Color.WHITE)

	for p in _particles:
		var a := clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
		var c: Color = p["color"]
		c.a *= a
		_hud_overlay.draw_circle(p["pos"], float(p["size"]), c)

	if _flash_alpha > 0.01:
		var fc := _flash_color
		fc.a = _flash_alpha * 0.30
		_hud_overlay.draw_rect(Rect2(Vector2.ZERO, VP_SIZE), fc, true)

	_hud_overlay.draw_string(ThemeDB.fallback_font, Vector2(VP_SIZE.x - 240, VP_SIZE.y - 10), "Scroll to zoom • Right-drag to orbit", HORIZONTAL_ALIGNMENT_RIGHT, 232, 11, Color(0.70, 0.78, 0.88, 0.65))

func _finish_minigame() -> void:
	if finished:
		return
	finished = true
	_cancel_btn.disabled = true
	Global.play_sound("chime", 0.03)
	_trigger_flash(Color(0.32, 0.96, 0.52), 0.75)
	_set_feedback("DOHC TIMING DEAD-ON ✓ — 720° smooth, zero valve clash!", Color.GOLD)
	await get_tree().create_timer(0.65).timeout
	completed.emit(misses)
	queue_free()

func _on_cancel_pressed() -> void:
	if finished:
		return
	finished = true
	cancelled.emit()
	queue_free()
