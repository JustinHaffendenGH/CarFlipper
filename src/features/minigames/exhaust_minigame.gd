extends Control

signal completed(misses: int)
signal cancelled()

const BACKBOX_MODEL_PATH := "res://models/exhaust_backbox.glb"

var part_display_name: String = "Exhaust Backbox"
var part_cost: float = 0.0
var misses: int = 0
var finished: bool = false
var has_impact_wrench: bool = false
var _mileage: int = 60000

# 4 stages: 0=Remove (bolts+hangers), 1=Swap, 2=Reinstall (hangers+bolts), 3=Leak Check
var stage: int = 0

var _bolts_removed: Array[bool] = [false, false]
var _bolts_rust: Array[int] = [0, 0]
var _bolts_greased: bool = false
var _hangers_removed: Array[bool] = [false, false]
var _swap_step: int = 0 # 0=old mounted, 1=old dropped, 2=new fitted
var _hangers_fitted: Array[bool] = [false, false]
var _bolts_torqued: Array[bool] = [false, false]

# Stage 3: exhaust backpressure / leak test
var _rev_holding: bool = false
var _pressure: float = 0.0 # 0..100
var _seal_check: float = 0.0 # 0..100
var _overrev_cooldown: float = 0.0
const SWEET_MIN := 52.0
const SWEET_MAX := 82.0
const OVERREV_LIMIT := 92.0

# 3D preview
var _vp_container: SubViewportContainer = null
var _sub_vp: SubViewport = null
var _cam: Camera3D = null
var _cam_dist: float = 1.24
var _cam_target_dist: float = 1.24
var _world_root: Node3D = null
var _bb_pivot: Node3D = null
var _bb_instance: Node3D = null
var _bb_mats: Array[StandardMaterial3D] = []
var _slide_x: float = 0.0
var _target_x: float = 0.0
var _yaw: float = deg_to_rad(52.0)
var _dragging_view: bool = false
var _anim_time: float = 0.0
var _puffs: Array[Dictionary] = []
var _puff_timer: float = 0.0

# UI
var _stepper_labels: Array[Label] = []
var _subtitle_label: Label = null
var _feedback_label: Label = null
var _stage_container: VBoxContainer = null
var _cancel_btn: Button = null
var _pressure_bar: Control = null
var _seal_label: Label = null
var _press_label: Label = null
var _rev_btn: Button = null

func setup(p_name: String, _p_tool: String, p_cost: float, p_options: Dictionary = {}) -> void:
	part_display_name = "Exhaust Backbox" if p_name == "exhaust_backbox" else p_name.replace("_", " ").capitalize()
	part_cost = p_cost
	_mileage = int(p_options.get("mileage", 60000))

func _ready() -> void:
	has_impact_wrench = Global.has_upgrade("impact_wrench")
	var rust_chance := clampf(float(_mileage) / 140000.0, 0.35, 0.90)
	for i in range(2):
		_bolts_rust[i] = 1 if (not has_impact_wrench and randf() < rust_chance) else 0

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.0, 0.0, 0.0, 0.78)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 580)
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(0.09, 0.11, 0.15, 0.98)
	pstyle.border_color = Color(0.86, 0.56, 0.22, 0.88)
	pstyle.set_border_width_all(2)
	pstyle.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", pstyle)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	margin.add_child(root_vbox)

	var title := Label.new()
	title.text = "🔧 %s Replacement" % part_display_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.34))
	root_vbox.add_child(title)

	var stepper := HBoxContainer.new()
	stepper.alignment = BoxContainer.ALIGNMENT_CENTER
	stepper.add_theme_constant_override("separation", 18)
	root_vbox.add_child(stepper)
	for step_name in ["1. Unbolt", "2. Swap", "3. Fit & Torque", "4. Leak Check"]:
		var lbl := Label.new()
		lbl.text = step_name
		lbl.add_theme_font_size_override("font_size", 14)
		stepper.add_child(lbl)
		_stepper_labels.append(lbl)

	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.add_theme_font_size_override("font_size", 15)
	_subtitle_label.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
	root_vbox.add_child(_subtitle_label)

	var vp_frame := PanelContainer.new()
	var vp_style := StyleBoxFlat.new()
	vp_style.bg_color = Color(0.05, 0.06, 0.09)
	vp_style.border_color = Color(0.24, 0.30, 0.40)
	vp_style.set_border_width_all(1)
	vp_style.set_corner_radius_all(6)
	vp_frame.add_theme_stylebox_override("panel", vp_style)
	root_vbox.add_child(vp_frame)

	_vp_container = SubViewportContainer.new()
	_vp_container.custom_minimum_size = Vector2(676, 232)
	_vp_container.stretch = true
	_vp_container.gui_input.connect(_on_vp_gui_input)
	vp_frame.add_child(_vp_container)

	_build_3d_preview()

	_stage_container = VBoxContainer.new()
	_stage_container.custom_minimum_size = Vector2(676, 150)
	_stage_container.add_theme_constant_override("separation", 10)
	_stage_container.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vbox.add_child(_stage_container)

	_feedback_label = Label.new()
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_font_size_override("font_size", 14)
	_feedback_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))
	_feedback_label.text = "Drag the 3D view above to inspect the backbox."
	root_vbox.add_child(_feedback_label)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vbox.add_child(footer)
	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancel"
	_cancel_btn.custom_minimum_size = Vector2(130, 36)
	_cancel_btn.pressed.connect(_on_cancel)
	footer.add_child(_cancel_btn)

	_enter_stage(0)

func _build_3d_preview() -> void:
	_sub_vp = SubViewport.new()
	_sub_vp.own_world_3d = true
	_sub_vp.size = Vector2i(676, 232)
	_sub_vp.msaa_3d = Viewport.MSAA_4X
	_vp_container.add_child(_sub_vp)

	_world_root = Node3D.new()
	_sub_vp.add_child(_world_root)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.08, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.50, 0.58)
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	_world_root.add_child(we)

	_cam = Camera3D.new()
	_cam.fov = 34.0
	_world_root.add_child(_cam)
	_cam.look_at_from_position(Vector3(0.0, 0.34, _cam_dist), Vector3(0.0, 0.01, 0.0), Vector3.UP)

	var key := DirectionalLight3D.new()
	key.light_energy = 2.0
	key.light_color = Color(1.0, 0.96, 0.90)
	key.rotation_degrees = Vector3(-38.0, 26.0, 0.0)
	_world_root.add_child(key)

	var rim := OmniLight3D.new()
	rim.position = Vector3(-0.7, 0.55, -0.65)
	rim.omni_range = 4.5
	rim.light_energy = 1.5
	rim.light_color = Color(0.55, 0.78, 1.0)
	_world_root.add_child(rim)

	_bb_pivot = Node3D.new()
	_world_root.add_child(_bb_pivot)

	if ResourceLoader.exists(BACKBOX_MODEL_PATH):
		var res := load(BACKBOX_MODEL_PATH) as PackedScene
		if res:
			_bb_instance = res.instantiate() as Node3D
			_bb_pivot.add_child(_bb_instance)
			_clone_mats(_bb_instance)
			_apply_rust_state(true)
	else:
		push_warning("Missing exhaust backbox model: " + BACKBOX_MODEL_PATH)

func _clone_mats(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var base := mi.get_active_material(s)
				if base is StandardMaterial3D:
					var dup := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.set_meta("base_albedo", dup.albedo_color)
					dup.set_meta("base_roughness", dup.roughness)
					dup.set_meta("base_metallic", dup.metallic)
					dup.set_meta("mesh_name", mi.name)
					mi.set_surface_override_material(s, dup)
					_bb_mats.append(dup)
	for child in node.get_children():
		_clone_mats(child)

func _apply_rust_state(is_rusty: bool) -> void:
	for mat in _bb_mats:
		var base_col: Color = mat.get_meta("base_albedo", Color(0.65, 0.64, 0.62))
		var base_r: float = float(mat.get_meta("base_roughness", 0.35))
		var base_m: float = float(mat.get_meta("base_metallic", 0.90))
		var m_name := str(mat.get_meta("mesh_name", ""))
		if "Rubber" in m_name or "Bore" in m_name:
			continue
		if is_rusty:
			mat.albedo_color = base_col.lerp(Color(0.36, 0.19, 0.10), 0.72)
			mat.roughness = minf(0.92, base_r + 0.45)
			mat.metallic = maxf(0.18, base_m * 0.35)
		else:
			mat.albedo_color = base_col
			mat.roughness = base_r
			mat.metallic = base_m

func _unhandled_input(event: InputEvent) -> void:
	if not finished and event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		if mg.factor > 0.01:
			_cam_target_dist = clampf(_cam_target_dist / mg.factor, 0.62, 2.10)
		get_viewport().set_input_as_handled()
	elif not finished and event is InputEventPanGesture:
		var pg := event as InputEventPanGesture
		_cam_target_dist = clampf(_cam_target_dist + pg.delta.y * 0.07, 0.62, 2.10)
		get_viewport().set_input_as_handled()

func _on_vp_gui_input(event: InputEvent) -> void:
	if event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		if mg.factor > 0.01:
			_cam_target_dist = clampf(_cam_target_dist / mg.factor, 0.62, 2.10)
		accept_event()
		return
	elif event is InputEventPanGesture:
		var pg := event as InputEventPanGesture
		_cam_target_dist = clampf(_cam_target_dist + pg.delta.y * 0.07, 0.62, 2.10)
		accept_event()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_target_dist = clampf(_cam_target_dist - 0.14, 0.62, 2.10)
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_target_dist = clampf(_cam_target_dist + 0.14, 0.62, 2.10)
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging_view = mb.pressed
	elif event is InputEventMouseMotion and _dragging_view:
		var mm := event as InputEventMouseMotion
		_yaw += mm.relative.x * 0.014

func _enter_stage(new_stage: int) -> void:
	stage = new_stage
	for i in range(_stepper_labels.size()):
		var lbl := _stepper_labels[i]
		if i < stage:
			lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55))
		elif i == stage:
			lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.25))
		else:
			lbl.add_theme_color_override("font_color", Color(0.48, 0.54, 0.62))
	_rebuild_stage_ui()

func _rebuild_stage_ui() -> void:
	for c in _stage_container.get_children():
		c.queue_free()
	match stage:
		0:
			_subtitle_label.text = "Remove both flange bolts and pop off the 2 rubber exhaust hangers."
			_build_stage0_ui()
		1:
			_subtitle_label.text = "Drop the rusted backbox to scrap, then lift the new stainless muffler in."
			_build_stage1_ui()
		2:
			_subtitle_label.text = "Hang the new backbox on both isolators and torque the flange bolts."
			_build_stage2_ui()
		3:
			_subtitle_label.text = "Hold REV / LEAK TEST in the green pressure band to verify zero leaks!"
			_build_stage3_ui()

func _build_stage0_ui() -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	_stage_container.add_child(grid)

	var bolt_names := ["Flange Bolt (L)", "Flange Bolt (R)"]
	for i in range(2):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(220, 42)
		if _bolts_removed[i]:
			btn.text = "✓ %s" % bolt_names[i]
			btn.disabled = true
			btn.modulate = Color(0.55, 1.0, 0.60)
		elif _bolts_rust[i] > 0:
			btn.text = "🔩 %s (Rusty!)" % bolt_names[i]
			btn.modulate = Color(1.0, 0.68, 0.42)
		else:
			btn.text = "Unbolt %s" % bolt_names[i]
		btn.pressed.connect(func():
			if _bolts_rust[i] > 0:
				_bolts_rust[i] -= 1
				Global.play_sound("ratchet", 0.06, 0.84)
				_set_feedback("Broke rust loose on %s! Click again to remove." % bolt_names[i], Color(1.0, 0.78, 0.32))
				_rebuild_stage_ui()
			else:
				_bolts_removed[i] = true
				Global.play_sound("bolt_pop", 0.06, 1.04)
				_set_feedback("Removed %s." % bolt_names[i], Color(0.55, 0.95, 0.65))
				_check_stage0_done()
		)
		grid.add_child(btn)

	var hanger_names := ["Front Rubber Hanger", "Rear Rubber Hanger"]
	for i in range(2):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(220, 42)
		btn.text = ("✓ %s" % hanger_names[i]) if _hangers_removed[i] else ("Unhook %s" % hanger_names[i])
		btn.disabled = _hangers_removed[i]
		if _hangers_removed[i]:
			btn.modulate = Color(0.55, 1.0, 0.60)
		btn.pressed.connect(func():
			_hangers_removed[i] = true
			Global.play_sound("plug_clip", 0.06, 0.88)
			_set_feedback("Popped %s off its rubber mount." % hanger_names[i], Color(0.55, 0.95, 0.65))
			_check_stage0_done()
		)
		grid.add_child(btn)

	if (_bolts_rust[0] > 0 and not _bolts_removed[0]) or (_bolts_rust[1] > 0 and not _bolts_removed[1]):
		var wd_btn := Button.new()
		wd_btn.custom_minimum_size = Vector2(220, 36)
		wd_btn.text = "🧴 Spray WD-40 on Bolts"
		wd_btn.modulate = Color(0.55, 0.92, 1.0)
		wd_btn.pressed.connect(func():
			_bolts_rust[0] = 0
			_bolts_rust[1] = 0
			Global.play_sound("spray_can", 0.05, 1.0)
			_set_feedback("Sprayed WD-40! Rust soaked loose on both flange bolts ✓.", Color(0.45, 0.94, 1.0))
			_rebuild_stage_ui()
		)
		grid.add_child(wd_btn)

func _check_stage0_done() -> void:
	if not _bolts_removed.has(false) and not _hangers_removed.has(false):
		_enter_stage(1)
	else:
		_rebuild_stage_ui()

func _build_stage1_ui() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	_stage_container.add_child(row)

	var drop_btn := Button.new()
	drop_btn.custom_minimum_size = Vector2(250, 56)
	drop_btn.text = "✓ Rusted Backbox Scrapped" if _swap_step >= 1 else "↓ Drop Rusted Backbox"
	drop_btn.disabled = _swap_step >= 1
	drop_btn.pressed.connect(func():
		_swap_step = 1
		_target_x = -1.8
		Global.play_sound("part_clunk", 0.05, 0.88)
		_set_feedback("Old rusted muffler lowered! Lift the new stainless unit in.", Color(0.95, 0.82, 0.40))
		_rebuild_stage_ui()
	)
	row.add_child(drop_btn)

	var fit_btn := Button.new()
	fit_btn.custom_minimum_size = Vector2(250, 56)
	fit_btn.text = "↑ Fit New Stainless Backbox"
	fit_btn.disabled = _swap_step != 1
	fit_btn.pressed.connect(func():
		_swap_step = 2
		_apply_rust_state(false)
		_slide_x = 1.8
		_target_x = 0.0
		Global.play_sound("chime", 0.05)
		_set_feedback("New stainless backbox aligned to the midpipe flange!", Color(0.55, 0.95, 0.65))
		_enter_stage(2)
	)
	row.add_child(fit_btn)

func _build_stage2_ui() -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	_stage_container.add_child(grid)

	var hanger_names := ["Front Rubber Hanger", "Rear Rubber Hanger"]
	for i in range(2):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(220, 42)
		btn.text = ("✓ %s" % hanger_names[i]) if _hangers_fitted[i] else ("Hook %s" % hanger_names[i])
		btn.disabled = _hangers_fitted[i]
		if _hangers_fitted[i]:
			btn.modulate = Color(0.55, 1.0, 0.60)
		btn.pressed.connect(func():
			_hangers_fitted[i] = true
			Global.play_sound("plug_clip", 0.05, 1.04)
			_set_feedback("Seated %s." % hanger_names[i], Color(0.55, 0.95, 0.65))
			_check_stage2_done()
		)
		grid.add_child(btn)

	var hangers_done := not _hangers_fitted.has(false)
	var bolt_names := ["Flange Bolt (L)", "Flange Bolt (R)"]
	for i in range(2):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(220, 42)
		btn.text = ("✓ %s" % bolt_names[i]) if _bolts_torqued[i] else ("Torque %s" % bolt_names[i])
		btn.disabled = _bolts_torqued[i] or not hangers_done
		if _bolts_torqued[i]:
			btn.modulate = Color(0.55, 1.0, 0.60)
		btn.pressed.connect(func():
			_bolts_torqued[i] = true
			Global.play_sound("torque_click", 0.04, 1.05)
			_set_feedback("%s torqued to 40 Nm." % bolt_names[i], Color(0.55, 0.95, 0.65))
			_check_stage2_done()
		)
		grid.add_child(btn)

	var grease_btn := Button.new()
	grease_btn.custom_minimum_size = Vector2(220, 36)
	grease_btn.text = "✓ Anti-Seize Applied" if _bolts_greased else "🧈 Grease Bolts (Anti-Seize)"
	grease_btn.disabled = _bolts_greased
	grease_btn.modulate = Color(0.60, 1.0, 0.65) if _bolts_greased else Color(1.0, 0.80, 0.36)
	grease_btn.pressed.connect(func():
		_bolts_greased = true
		Global.play_sound("chime", 0.04, 1.15)
		_set_feedback("Applied copper anti-seize grease to flange bolts ✓!", Color(1.0, 0.78, 0.34))
		_rebuild_stage_ui()
	)
	grid.add_child(grease_btn)

func _check_stage2_done() -> void:
	if not _hangers_fitted.has(false) and not _bolts_torqued.has(false):
		_enter_stage(3)
	else:
		_rebuild_stage_ui()

func _build_stage3_ui() -> void:
	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 40)
	_stage_container.add_child(stats)

	_press_label = Label.new()
	_press_label.add_theme_font_size_override("font_size", 16)
	stats.add_child(_press_label)

	_seal_label = Label.new()
	_seal_label.add_theme_font_size_override("font_size", 16)
	stats.add_child(_seal_label)

	_pressure_bar = Control.new()
	_pressure_bar.custom_minimum_size = Vector2(560, 34)
	_pressure_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pressure_bar.draw.connect(_draw_pressure_bar)
	_stage_container.add_child(_pressure_bar)

	_rev_btn = Button.new()
	_rev_btn.custom_minimum_size = Vector2(280, 48)
	_rev_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_rev_btn.text = "HOLD: REV / LEAK TEST (or Space)"
	_rev_btn.button_down.connect(func(): _rev_holding = true)
	_rev_btn.button_up.connect(func(): _rev_holding = false)
	_stage_container.add_child(_rev_btn)
	_update_leak_labels()

func _draw_pressure_bar() -> void:
	if not is_instance_valid(_pressure_bar):
		return
	var sz := _pressure_bar.size
	_pressure_bar.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.12, 0.14, 0.18), true)
	var sw0 := (SWEET_MIN / 100.0) * sz.x
	var sw1 := (SWEET_MAX / 100.0) * sz.x
	_pressure_bar.draw_rect(Rect2(sw0, 2, sw1 - sw0, sz.y - 4), Color(0.18, 0.65, 0.34, 0.85), true)
	var lim := (OVERREV_LIMIT / 100.0) * sz.x
	_pressure_bar.draw_rect(Rect2(lim, 2, sz.x - lim, sz.y - 4), Color(0.86, 0.22, 0.18, 0.80), true)
	var cur := clampf((_pressure / 100.0) * sz.x, 4.0, sz.x - 4.0)
	_pressure_bar.draw_rect(Rect2(cur - 4, -2, 8, sz.y + 4), Color(1.0, 0.96, 0.84), true)
	_pressure_bar.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.45, 0.52, 0.62), false, 1.5)

func _update_leak_labels() -> void:
	if not is_instance_valid(_press_label):
		return
	var ok := _pressure >= SWEET_MIN and _pressure <= SWEET_MAX
	_press_label.text = "Backpressure: %d%%" % int(round(_pressure))
	_press_label.add_theme_color_override(
		"font_color",
		Color(0.38, 0.95, 0.52) if ok else (Color(1.0, 0.36, 0.28) if _pressure >= OVERREV_LIMIT else Color(0.95, 0.82, 0.42))
	)
	_seal_label.text = "Seal Verified: %d%%" % int(round(_seal_check))

func _set_feedback(text: String, col: Color) -> void:
	if is_instance_valid(_feedback_label):
		_feedback_label.text = text
		_feedback_label.add_theme_color_override("font_color", col)

func _spawn_puff() -> void:
	if not is_instance_valid(_world_root) or not is_instance_valid(_bb_pivot):
		return
	var mesh := SphereMesh.new()
	mesh.radius = randf_range(0.022, 0.042)
	mesh.height = mesh.radius * 2.0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.84, 0.88, 0.92, 0.48)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	# Emit cleanly from the chrome ExhaustTip end
	mi.position = _bb_pivot.to_global(Vector3(0.03, -0.005, 0.53))
	_world_root.add_child(mi)
	_puffs.append({
		"node": mi,
		"mat": mat,
		"vel": _bb_pivot.global_transform.basis * Vector3(randf_range(-0.04, 0.04), randf_range(0.06, 0.14), 0.36),
		"age": 0.0,
		"life": randf_range(0.45, 0.80),
	})

func _process(delta: float) -> void:
	_anim_time += delta
	if is_instance_valid(_cam):
		_cam_dist = lerpf(_cam_dist, _cam_target_dist, clampf(delta * 10.0, 0.0, 1.0))
		_cam.look_at_from_position(Vector3(0.0, 0.34, _cam_dist), Vector3(0.0, 0.01, 0.0), Vector3.UP)
	if is_instance_valid(_bb_pivot):
		if not _dragging_view:
			_yaw += delta * 0.24
		_slide_x = lerpf(_slide_x, _target_x, clampf(delta * 8.0, 0.0, 1.0))
		_bb_pivot.position = Vector3(_slide_x, sin(_anim_time * 1.8) * 0.007, 0.0)
		_bb_pivot.rotation = Vector3(0.0, _yaw, 0.0)

	if stage == 3 and not finished:
		var holding := _rev_holding or Input.is_key_pressed(KEY_SPACE)
		if _overrev_cooldown > 0.0:
			_overrev_cooldown -= delta
		_pressure = clampf(_pressure + delta * (72.0 if holding else -52.0), 0.0, 100.0)

		if holding:
			_puff_timer -= delta
			if _puff_timer <= 0.0:
				_puff_timer = 0.08
				_spawn_puff()

		if _pressure >= OVERREV_LIMIT and _overrev_cooldown <= 0.0:
			misses += 1
			_overrev_cooldown = 1.0
			_set_feedback("Too much pressure! Ease off the throttle slightly.", Color(1.0, 0.36, 0.28))
			Global.play_sound("error")
		elif _pressure >= SWEET_MIN and _pressure <= SWEET_MAX:
			_seal_check = minf(100.0, _seal_check + delta * 42.0)
			_set_feedback("Clean flow — zero flange leaks detected!", Color(0.42, 0.96, 0.56))

		_update_leak_labels()
		if is_instance_valid(_pressure_bar):
			_pressure_bar.queue_redraw()

		if _seal_check >= 100.0:
			finished = true
			Global.play_sound("chime", 0.08)
			_set_feedback("Exhaust sealed & leak-free!", Color(0.38, 1.0, 0.52))
			await get_tree().create_timer(0.6).timeout
			completed.emit(misses)
			queue_free()

	var i := _puffs.size() - 1
	while i >= 0:
		var p: Dictionary = _puffs[i]
		p["age"] = float(p["age"]) + delta
		var mi: MeshInstance3D = p["node"]
		var mat: StandardMaterial3D = p["mat"]
		var t := float(p["age"]) / float(p["life"])
		if t >= 1.0 or not is_instance_valid(mi):
			if is_instance_valid(mi):
				mi.queue_free()
			_puffs.remove_at(i)
		else:
			mi.position += (p["vel"] as Vector3) * delta
			mi.scale = Vector3.ONE * (1.0 + t * 1.4)
			var c := mat.albedo_color
			c.a = (1.0 - t) * 0.45
			mat.albedo_color = c
		i -= 1

func _on_cancel() -> void:
	if not finished:
		cancelled.emit()
		queue_free()
