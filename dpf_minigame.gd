extends Control

signal completed(misses: int)
signal cancelled()

const DPF_MODEL_PATH := "res://models/dpf_filter.glb"
const ARENA_SIZE := Vector2(696, 264)

# Workbench layout positions (inside ARENA_SIZE)
const DPF_CENTER := Vector2(348, 152)
const SCRAP_RECT := Rect2(Vector2(16, 86), Vector2(118, 134))
const NEW_BENCH_RECT := Rect2(Vector2(562, 86), Vector2(118, 134))
const TRAY_RECT := Rect2(Vector2(266, 214), Vector2(164, 42))

# Torque specification (Nm): target 45 Nm
const TORQUE_MAX_NM := 55.0
const TORQUE_OK_MIN := 0.74 # ~40.7 Nm
const TORQUE_OK_MAX := 0.90 # ~49.5 Nm
const TORQUE_PERF_MIN := 0.79 # ~43.5 Nm
const TORQUE_PERF_MAX := 0.85 # ~46.8 Nm

# Stage 3 Thermal Regen thresholds
const TEMP_MIN := 180.0
const TEMP_MAX := 740.0
const SWEET_LOW := 560.0
const SWEET_HIGH := 660.0
const OVERHEAT_LIMIT := 695.0

var part_display_name: String = "DPF Filter"
var part_cost: float = 0.0
var misses: int = 0
var finished: bool = false
var has_impact_wrench: bool = false
var _mileage: int = 60000

# 4 stages:
# 0 = Unclip Sensors & Spanner-Undo 4 Flange Bolts
# 1 = Drag Old DPF to Scrap & Fit New Stainless DPF
# 2 = Torque Wrench 4 Flange Bolts (Cross Order) & Re-Clip Sensors
# 3 = Forced Thermal Regen & Pressure Check
var stage: int = 0

# Flange bolts (4 bolts: Inlet Top, Inlet Bot, Outlet Top, Outlet Bot)
var _bolts: Array[Dictionary] = []
const BOLT_CROSS_ORDER := [0, 3, 1, 2] # Inlet Top -> Outlet Bot -> Inlet Bot -> Outlet Top
var _torque_step_idx: int = 0
var _active_bolt_idx: int = -1
var _hovered_bolt_idx: int = -1
var _mouse_held_bolt: bool = false
var _has_drag_angle: bool = false
var _last_drag_angle: float = 0.0
var _ratchet_accum: float = 0.0
var _wrong_dir_hint_cd: float = 0.0

# Sensor quick-release clips (2 sensors: Front DP, Rear DP)
# Each sensor:
# { "name", "port_pos", "clip_slide" (0=locked, 1=open), "pull_offset" (0=seated, 1=removed),
#   "clip_open", "removed", "seated", "clip_locked", "side_dir" (-1 left, +1 right), "bounce" }
var _sensors: Array[Dictionary] = []
var _dragging_clip_idx: int = -1
var _dragging_plug_idx: int = -1
var _drag_start_mouse: Vector2 = Vector2.ZERO
var _drag_start_val: float = 0.0

# Hand-held WD-40 spray can state (Stage 0 rusty bolts)
var _spray_mode: bool = false
var _spray_held: bool = false
var _spray_pos: Vector2 = Vector2(348, 132)
var _spray_particles: Array[Dictionary] = []
var _spray_spawn_timer: float = 0.0
var _spray_sfx_timer: float = 0.0

# Stage 1 drag-swap state
var _swap_substep: int = 0 # 0=drag old to scrap, 1=drag new to center
var _dragging_dpf: bool = false
var _old_dpf_pos: Vector2 = DPF_CENTER
var _new_dpf_pos: Vector2 = NEW_BENCH_RECT.get_center()
var _dpf_slide_x: float = 0.0
var _dpf_target_x: float = 0.0

# Stage 3 Forced thermal regen
var _regen_holding: bool = false
var _exhaust_temp: float = 240.0
var _soot_load: float = 100.0
var _overheat_cooldown: float = 0.0

# Visual FX
var _anim_time: float = 0.0
var _flash_alpha: float = 0.0
var _flash_color: Color = Color.GREEN
var _shake_time: float = 0.0
var _shake_strength: float = 0.0
var _panel: PanelContainer = null
var _panel_base_pos: Vector2 = Vector2.ZERO
var _panel_pos_captured: bool = false

# 3D preview nodes
var _vp_container: SubViewportContainer = null
var _sub_vp: SubViewport = null
var _world_root: Node3D = null
var _dpf_pivot: Node3D = null
var _dpf_instance: Node3D = null
var _dpf_mats: Array[StandardMaterial3D] = []
var _dpf_glow_light: OmniLight3D = null
var _yaw: float = deg_to_rad(22.0)
var _dragging_view: bool = false
var _soot_particles: Array[Dictionary] = []
var _soot_spawn_timer: float = 0.0
var _3d_bolt_groups: Array = [[], [], [], []] # maps bolt idx 0..3 -> 3D MeshInstance3Ds
var _3d_sensor_groups: Array = [[], []] # maps sensor idx 0..1 -> 3D MeshInstance3Ds

# UI nodes
var _stepper_badges: Array[Dictionary] = []
var _subtitle_label: Label = null
var _feedback_label: Label = null
var _work_canvas: Control = null
var _tool_bar: HBoxContainer = null
var _tool_badge_lbl: Label = null
var _wd40_btn: Button = null
var _torque_bar: Control = null
var _regen_container: VBoxContainer = null
var _temp_bar: Control = null
var _soot_label: Label = null
var _pressure_label: Label = null
var _temp_label: Label = null
var _regen_btn: Button = null
var _cancel_btn: Button = null

func setup(p_name: String, _p_tool: String, p_cost: float, p_options: Dictionary = {}) -> void:
	part_display_name = "DPF Filter" if p_name == "dpf_filter" else p_name.replace("_", " ").capitalize()
	part_cost = p_cost
	_mileage = int(p_options.get("mileage", 60000))

func _ready() -> void:
	has_impact_wrench = Global.has_upgrade("impact_wrench")
	_init_bolts_and_sensors()

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.0, 0.0, 0.0, 0.78)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(740, 650)
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(0.09, 0.11, 0.15, 0.98)
	pstyle.border_color = Color(0.86, 0.62, 0.16, 0.85)
	pstyle.set_border_width_all(2)
	pstyle.set_corner_radius_all(10)
	_panel.add_theme_stylebox_override("panel", pstyle)
	center.add_child(_panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	_panel.add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 8)
	margin.add_child(root_vbox)

	# Title
	var title := Label.new()
	title.text = "🔥 %s Service" % part_display_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.34))
	root_vbox.add_child(title)

	# Stepper badges
	var stepper := HBoxContainer.new()
	stepper.alignment = BoxContainer.ALIGNMENT_CENTER
	stepper.add_theme_constant_override("separation", 8)
	root_vbox.add_child(stepper)
	for step_name in ["1. Unclip & Spanner", "2. Swap DPF", "3. Torque & Clip", "4. Forced Regen"]:
		var badge := PanelContainer.new()
		var bm := MarginContainer.new()
		bm.add_theme_constant_override("margin_left", 10)
		bm.add_theme_constant_override("margin_right", 10)
		bm.add_theme_constant_override("margin_top", 3)
		bm.add_theme_constant_override("margin_bottom", 3)
		badge.add_child(bm)
		var lbl := Label.new()
		lbl.text = step_name
		lbl.add_theme_font_size_override("font_size", 13)
		bm.add_child(lbl)
		stepper.add_child(badge)
		_stepper_badges.append({"panel": badge, "label": lbl})

	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_subtitle_label.add_theme_font_size_override("font_size", 14)
	_subtitle_label.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
	root_vbox.add_child(_subtitle_label)

	# Compact Live 3D DPF Viewport
	var vp_frame := PanelContainer.new()
	var vp_style := StyleBoxFlat.new()
	vp_style.bg_color = Color(0.05, 0.06, 0.09)
	vp_style.border_color = Color(0.24, 0.30, 0.40)
	vp_style.set_border_width_all(1)
	vp_style.set_corner_radius_all(6)
	vp_frame.add_theme_stylebox_override("panel", vp_style)
	root_vbox.add_child(vp_frame)

	_vp_container = SubViewportContainer.new()
	_vp_container.custom_minimum_size = Vector2(696, 168)
	_vp_container.stretch = true
	_vp_container.gui_input.connect(_on_vp_gui_input)
	vp_frame.add_child(_vp_container)
	_build_3d_preview()

	# Interactive Workbench Canvas (Stages 0, 1, 2)
	_work_canvas = Control.new()
	_work_canvas.custom_minimum_size = ARENA_SIZE
	_work_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_work_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_work_canvas.draw.connect(_draw_work_canvas)
	_work_canvas.gui_input.connect(_on_work_canvas_input)
	root_vbox.add_child(_work_canvas)

	# Tool bar (WD-40 + Active Tool Badge for Stage 0/2)
	_tool_bar = HBoxContainer.new()
	_tool_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_tool_bar.add_theme_constant_override("separation", 14)
	root_vbox.add_child(_tool_bar)

	_tool_badge_lbl = Label.new()
	_tool_badge_lbl.add_theme_font_size_override("font_size", 13)
	_tool_badge_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 1.0))
	_tool_bar.add_child(_tool_badge_lbl)

	_wd40_btn = Button.new()
	_wd40_btn.text = "🧴 Grab WD-40 Spray Can"
	_wd40_btn.custom_minimum_size = Vector2(220, 32)
	_wd40_btn.focus_mode = Control.FOCUS_NONE
	_wd40_btn.pressed.connect(_on_wd40_pressed)
	_tool_bar.add_child(_wd40_btn)

	# Torque Wrench Bar (Stage 2)
	_torque_bar = Control.new()
	_torque_bar.custom_minimum_size = Vector2(620, 32)
	_torque_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_torque_bar.visible = false
	_torque_bar.draw.connect(_draw_torque_bar)
	root_vbox.add_child(_torque_bar)

	# Stage 3 Thermal Regen Panel
	_regen_container = VBoxContainer.new()
	_regen_container.custom_minimum_size = Vector2(696, 175)
	_regen_container.alignment = BoxContainer.ALIGNMENT_CENTER
	_regen_container.add_theme_constant_override("separation", 12)
	_regen_container.visible = false
	root_vbox.add_child(_regen_container)
	_build_regen_ui()

	# Feedback + Cancel
	_feedback_label = Label.new()
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_font_size_override("font_size", 14)
	_feedback_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))
	_feedback_label.text = " "
	root_vbox.add_child(_feedback_label)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vbox.add_child(footer)
	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancel"
	_cancel_btn.custom_minimum_size = Vector2(130, 34)
	_cancel_btn.pressed.connect(_on_cancel)
	footer.add_child(_cancel_btn)

	_enter_stage(0)

func _init_bolts_and_sensors() -> void:
	var rust_chance := clampf(float(_mileage) / 170000.0, 0.25, 0.80)
	var bolt_defs := [
		{"label": "Inlet Top", "pos": Vector2(156, 114)},
		{"label": "Inlet Bot", "pos": Vector2(156, 190)},
		{"label": "Outlet Top", "pos": Vector2(540, 114)},
		{"label": "Outlet Bot", "pos": Vector2(540, 190)},
	]
	_bolts.clear()
	var any_rust := false
	for i in range(bolt_defs.size()):
		var is_rusty := (not has_impact_wrench) and (randf() < rust_chance)
		if is_rusty:
			any_rust = true
		_bolts.append({
			"label": bolt_defs[i]["label"],
			"pos": bolt_defs[i]["pos"],
			"angle": randf_range(0.0, TAU),
			"unbolt": 0.0,
			"tighten": 0.0,
			"removed": false,
			"torqued": false,
			"status": -1, # -1 pending, 1 ok, 2 perfect, 0 overtorque
			"rusty": is_rusty,
			"rust_hits": 0,
			"spray_prog": 0.0,
		})
	# Ensure at least one rusted bolt on high-mileage cars if player doesn't have impact wrench
	if not any_rust and not has_impact_wrench and _mileage >= 55000:
		_bolts[randi() % _bolts.size()]["rusty"] = true

	_sensors = [
		{
			"name": "Front DP Sensor",
			"port_pos": Vector2(266, 98),
			"side_dir": -1.0,
			"clip_slide": 0.0, # 0 = locked, 1 = open
			"pull_offset": 0.0, # 0 = seated, 1 = pulled off
			"clip_open": false,
			"removed": false,
			"seated": false,
			"clip_locked": false,
			"bounce": 0.0,
		},
		{
			"name": "Rear DP Sensor",
			"port_pos": Vector2(430, 98),
			"side_dir": 1.0,
			"clip_slide": 0.0,
			"pull_offset": 0.0,
			"clip_open": false,
			"removed": false,
			"seated": false,
			"clip_locked": false,
			"bounce": 0.0,
		},
	]

# ===========================================================================
# 3D PREVIEW & LIVE SYNC
# ===========================================================================

func _build_3d_preview() -> void:
	_sub_vp = SubViewport.new()
	_sub_vp.own_world_3d = true
	_sub_vp.size = Vector2i(696, 168)
	_sub_vp.msaa_3d = Viewport.MSAA_4X
	_vp_container.add_child(_sub_vp)

	_world_root = Node3D.new()
	_sub_vp.add_child(_world_root)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.08, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.50, 0.60)
	env.ambient_light_energy = 0.78
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.2
	var we := WorldEnvironment.new()
	we.environment = env
	_world_root.add_child(we)

	var cam := Camera3D.new()
	cam.fov = 32.0
	_world_root.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 0.25, 1.08), Vector3(0.0, 0.055, 0.0), Vector3.UP)

	var key := DirectionalLight3D.new()
	key.light_energy = 1.95
	key.light_color = Color(1.0, 0.96, 0.90)
	key.rotation_degrees = Vector3(-36.0, 28.0, 0.0)
	_world_root.add_child(key)

	var rim := OmniLight3D.new()
	rim.position = Vector3(-0.65, 0.5, -0.55)
	rim.omni_range = 4.0
	rim.light_energy = 1.4
	rim.light_color = Color(0.55, 0.75, 1.0)
	_world_root.add_child(rim)

	_dpf_glow_light = OmniLight3D.new()
	_dpf_glow_light.position = Vector3(0.0, 0.08, 0.28)
	_dpf_glow_light.omni_range = 2.0
	_dpf_glow_light.light_energy = 0.0
	_dpf_glow_light.light_color = Color(1.0, 0.42, 0.12)
	_world_root.add_child(_dpf_glow_light)

	_dpf_pivot = Node3D.new()
	_world_root.add_child(_dpf_pivot)

	if ResourceLoader.exists(DPF_MODEL_PATH):
		var res := load(DPF_MODEL_PATH) as PackedScene
		if res:
			_dpf_instance = res.instantiate() as Node3D
			_dpf_pivot.add_child(_dpf_instance)
			_clone_dpf_materials(_dpf_instance)
			_cache_3d_subparts(_dpf_instance)
			_apply_dpf_visual_state(true, 0.0)
	else:
		push_warning("Missing DPF model: " + DPF_MODEL_PATH)

func _clone_dpf_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var base := mi.get_active_material(s)
				if base is StandardMaterial3D:
					var dup := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.set_meta("base_albedo", dup.albedo_color)
					dup.set_meta("base_roughness", dup.roughness)
					dup.set_meta("mesh_name", mi.name)
					mi.set_surface_override_material(s, dup)
					_dpf_mats.append(dup)
	for child in node.get_children():
		_clone_dpf_materials(child)

func _cache_3d_subparts(node: Node) -> void:
	if node is Node3D:
		var n := node.name
		if n in ["DPFBolt_L_0", "DPFBolt_L_3"]:
			_3d_bolt_groups[0].append(node)
		elif n in ["DPFBolt_L_1", "DPFBolt_L_2"]:
			_3d_bolt_groups[1].append(node)
		elif n in ["DPFBolt_R_0", "DPFBolt_R_3"]:
			_3d_bolt_groups[2].append(node)
		elif n in ["DPFBolt_R_1", "DPFBolt_R_2"]:
			_3d_bolt_groups[3].append(node)
		elif n in ["DPFPressureTube_F", "DPFSensorCap_F"]:
			_3d_sensor_groups[0].append(node)
		elif n in ["DPFPressureTube_R", "DPFSensorCap_R"]:
			_3d_sensor_groups[1].append(node)
	for child in node.get_children():
		_cache_3d_subparts(child)

func _sync_3d_parts_visibility() -> void:
	for i in range(4):
		var show_bolt := true
		if stage == 0:
			show_bolt = not bool(_bolts[i]["removed"])
		elif stage == 1:
			show_bolt = false
		elif stage == 2:
			show_bolt = bool(_bolts[i]["torqued"]) or (i == _get_current_torque_bolt_idx() and float(_bolts[i]["tighten"]) > 0.05)
		for node in _3d_bolt_groups[i]:
			if is_instance_valid(node):
				node.visible = show_bolt

	for s_i in range(2):
		var show_tube := true
		if stage == 0:
			show_tube = not bool(_sensors[s_i]["removed"])
		elif stage == 1:
			show_tube = false
		elif stage == 2:
			show_tube = bool(_sensors[s_i]["seated"])
		for node in _3d_sensor_groups[s_i]:
			if is_instance_valid(node):
				node.visible = show_tube

func _apply_dpf_visual_state(is_sooty: bool, heat_t: float) -> void:
	var h := clampf(heat_t, 0.0, 1.0)
	for mat in _dpf_mats:
		var base_col: Color = mat.get_meta("base_albedo", Color(0.6, 0.6, 0.58))
		var base_r: float = float(mat.get_meta("base_roughness", 0.4))
		var m_name := str(mat.get_meta("mesh_name", ""))
		if is_sooty:
			mat.albedo_color = base_col.lerp(Color(0.16, 0.14, 0.12), 0.58)
			mat.roughness = minf(0.92, base_r + 0.35)
		else:
			mat.albedo_color = base_col
			mat.roughness = base_r

		var is_can := ("DPFBody" in m_name) or ("Cone" in m_name) or ("HeatRib" in m_name) or ("Weld" in m_name) or ("Band" in m_name)
		if is_can and h > 0.02:
			mat.emission_enabled = true
			mat.emission = Color(0.95, 0.28, 0.06).lerp(Color(1.0, 0.62, 0.18), h)
			mat.emission_energy_multiplier = h * 2.1
		else:
			mat.emission_enabled = false
			mat.emission_energy_multiplier = 0.0

	if is_instance_valid(_dpf_glow_light):
		_dpf_glow_light.light_energy = h * 2.2
		_dpf_glow_light.light_color = Color(1.0, 0.34, 0.08).lerp(Color(1.0, 0.66, 0.22), h)

func _on_vp_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging_view = mb.pressed
	elif event is InputEventMouseMotion and _dragging_view:
		var mm := event as InputEventMouseMotion
		_yaw += mm.relative.x * 0.014

# ===========================================================================
# STAGE TRANSITIONS & STEPPER
# ===========================================================================

func _update_stepper() -> void:
	for i in range(_stepper_badges.size()):
		var b: Dictionary = _stepper_badges[i]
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

func _has_rusty_bolt() -> bool:
	for b in _bolts:
		if bool(b["rusty"]) and not bool(b["removed"]):
			return true
	return false

func _enter_stage(new_stage: int) -> void:
	stage = new_stage
	_active_bolt_idx = -1
	_mouse_held_bolt = false
	_dragging_clip_idx = -1
	_dragging_plug_idx = -1
	_dragging_dpf = false
	_set_spray_mode(false)
	_update_stepper()

	_work_canvas.visible = (stage < 3)
	_regen_container.visible = (stage == 3)
	_torque_bar.visible = (stage == 2 and not _all_bolts_torqued())
	_tool_bar.visible = (stage == 0 or stage == 2)

	match stage:
		0:
			if has_impact_wrench:
				_subtitle_label.text = "Slide both yellow sensor clips open & pull plugs up, then hold bolts with Impact Wrench!"
				_tool_badge_lbl.text = "Tool: ⚡ Electric Impact Wrench + Clip Pull"
			else:
				_subtitle_label.text = "Slide yellow sensor clips open & pull plugs off, then turn the Spanner COUNTER-CLOCKWISE (↺) on all 4 bolts!"
				_tool_badge_lbl.text = "Tool: 🔧 14mm Ring Spanner (Drag ↺)"
			_wd40_btn.visible = _has_rusty_bolt() and not has_impact_wrench
			_set_feedback("Start by sliding a yellow locking clip open, or grab the spanner on a flange bolt.", Color(0.75, 0.88, 1.0))
		1:
			_swap_substep = 0
			_old_dpf_pos = DPF_CENTER
			_new_dpf_pos = NEW_BENCH_RECT.get_center()
			_subtitle_label.text = "Drag the clogged DPF canister into the Scrap Bin on the left!"
			_set_feedback("All clips & bolts clear! Pull the old DPF out to scrap.", Color(0.95, 0.84, 0.42))
		2:
			_torque_step_idx = 0
			for b in _bolts:
				b["removed"] = false
				b["tighten"] = 0.0
				b["torqued"] = false
				b["status"] = -1
				b["rusty"] = false
			for s in _sensors:
				s["seated"] = false
				s["clip_locked"] = false
				s["pull_offset"] = 1.0
				s["clip_slide"] = 1.0
			_wd40_btn.visible = false
			_torque_bar.visible = true
			if has_impact_wrench:
				_subtitle_label.text = "Hold Click on the highlighted NEXT bolt & release in the GREEN/GOLD 45 Nm torque zone!"
				_tool_badge_lbl.text = "Tool: 📏 Digital Torque Wrench (Target: 45 Nm)"
			else:
				_subtitle_label.text = "Drag the Torque Wrench CLOCKWISE (↻) on the NEXT bolt — release in the GREEN/GOLD 45 Nm zone!"
				_tool_badge_lbl.text = "Tool: 📏 Click Torque Wrench (Drag ↻ to 45 Nm)"
			_set_feedback("Tighten flange bolts in cross-pattern order, then push sensor plugs down & snap clips shut.", Color(0.75, 0.88, 1.0))
		3:
			_subtitle_label.text = "Hold REGEN THROTTLE (or Space) to hold 560–660 °C until soot clears!"
			_set_feedback("Initiate forced thermal burn-off to clear differential backpressure.", Color(1.0, 0.84, 0.38))
			_update_regen_labels()

	_sync_3d_parts_visibility()
	if is_instance_valid(_work_canvas):
		_work_canvas.queue_redraw()
	if is_instance_valid(_torque_bar):
		_torque_bar.queue_redraw()

func _set_spray_mode(active: bool) -> void:
	_spray_mode = active
	_spray_held = false
	if is_instance_valid(_work_canvas):
		_work_canvas.mouse_default_cursor_shape = Control.CURSOR_CROSS if active else Control.CURSOR_ARROW
		_work_canvas.queue_redraw()
	if is_instance_valid(_wd40_btn):
		_wd40_btn.visible = (stage == 0) and _has_rusty_bolt() and not has_impact_wrench
		_wd40_btn.text = "✋ Put Down WD-40" if active else "🧴 Grab WD-40 Spray Can"

func _on_wd40_pressed() -> void:
	if finished or stage != 0 or not _has_rusty_bolt():
		_set_spray_mode(false)
		return
	_set_spray_mode(not _spray_mode)
	if _spray_mode:
		_set_feedback("Aim the red straw over a seized orange bolt & hold Left Click to soak rust!", Color(0.45, 0.92, 1.0))
	else:
		_set_feedback("Switched back to 14mm Spanner.", Color(0.75, 0.85, 0.95))

func _trigger_shake(strength: float = 8.0, duration: float = 0.22) -> void:
	if not _panel_pos_captured and is_instance_valid(_panel):
		_panel_base_pos = _panel.position
		_panel_pos_captured = true
	_shake_strength = strength
	_shake_time = duration

func _set_feedback(text: String, col: Color) -> void:
	if is_instance_valid(_feedback_label):
		_feedback_label.text = text
		_feedback_label.add_theme_color_override("font_color", col)

# ===========================================================================
# HELPERS: GEOMETRY & STATE QUERIES
# ===========================================================================

func _to_arena(p: Vector2) -> Vector2:
	var s := _work_canvas.size
	if s.x <= 1.0 or s.y <= 1.0:
		return p
	return Vector2(p.x * ARENA_SIZE.x / s.x, p.y * ARENA_SIZE.y / s.y)

func _from_arena(p: Vector2) -> Vector2:
	var s := _work_canvas.size
	if s.x <= 1.0 or s.y <= 1.0:
		return p
	return Vector2(p.x * s.x / ARENA_SIZE.x, p.y * s.y / ARENA_SIZE.y)

func _get_sensor_rects(idx: int) -> Dictionary:
	var sd: Dictionary = _sensors[idx]
	var port: Vector2 = sd["port_pos"]
	var pull: float = float(sd["pull_offset"])
	var slide: float = float(sd["clip_slide"])
	var side: float = float(sd["side_dir"])
	var bounce: float = float(sd["bounce"])

	var plug_y := port.y - 24.0 - pull * 44.0 - bounce * 5.0
	var plug_rect := Rect2(Vector2(port.x - 24.0, plug_y - 16.0), Vector2(48.0, 32.0))
	var tab_x := port.x + side * (22.0 + slide * 22.0)
	var tab_rect := Rect2(Vector2(tab_x - 14.0, plug_y - 8.0), Vector2(28.0, 18.0))
	return {"port": port, "plug": plug_rect, "tab": tab_rect}

func _get_current_torque_bolt_idx() -> int:
	if stage != 2 or _torque_step_idx >= BOLT_CROSS_ORDER.size():
		return -1
	return int(BOLT_CROSS_ORDER[_torque_step_idx])

func _all_bolts_removed() -> bool:
	for b in _bolts:
		if not bool(b["removed"]):
			return false
	return true

func _all_sensors_removed() -> bool:
	for s in _sensors:
		if not bool(s["removed"]):
			return false
	return true

func _all_bolts_torqued() -> bool:
	for b in _bolts:
		if not bool(b["torqued"]):
			return false
	return true

func _all_sensors_reclipped() -> bool:
	for s in _sensors:
		if not (bool(s["seated"]) and bool(s["clip_locked"])):
			return false
	return true

func _find_bolt_at(arena_pos: Vector2, only_unremoved: bool) -> int:
	var best := -1
	var best_d := 34.0
	for i in range(_bolts.size()):
		var b: Dictionary = _bolts[i]
		if only_unremoved and bool(b["removed"]):
			continue
		var d := arena_pos.distance_to(b["pos"] as Vector2)
		if d < best_d:
			best_d = d
			best = i
	return best

# ===========================================================================
# WORKBENCH INPUT (CLIPS, SPANNER, DRAG SWAP, TORQUE WRENCH)
# ===========================================================================

func _on_work_canvas_input(event: InputEvent) -> void:
	if finished or stage >= 3:
		return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var ap := _to_arena(mm.position)
		_spray_pos = ap
		if _spray_mode and stage == 0:
			_work_canvas.queue_redraw()
			return
		_handle_arena_motion(ap)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var ap := _to_arena(mb.position)
		_spray_pos = ap
		if _spray_mode and stage == 0:
			if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
				_set_spray_mode(false)
				return
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_spray_held = mb.pressed
				_work_canvas.queue_redraw()
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_handle_arena_press(ap)
		else:
			_handle_arena_release(ap)
		_work_canvas.queue_redraw()

func _handle_arena_press(ap: Vector2) -> void:
	if stage == 0:
		# 1. Check sensor locking clips & plugs first
		for i in range(_sensors.size()):
			var sd: Dictionary = _sensors[i]
			if bool(sd["removed"]):
				continue
			var rs := _get_sensor_rects(i)
			if not bool(sd["clip_open"]) and (rs["tab"] as Rect2).grow(10.0).has_point(ap):
				_dragging_clip_idx = i
				_drag_start_mouse = ap
				_drag_start_val = float(sd["clip_slide"])
				_set_feedback("Slide the yellow clip outward to unlock %s!" % sd["name"], Color(1.0, 0.86, 0.34))
				return
			if (rs["plug"] as Rect2).grow(8.0).has_point(ap):
				if not bool(sd["clip_open"]):
					sd["bounce"] = 1.0
					Global.play_sound("error", 0.06, 0.85)
					_trigger_shake(4.0, 0.12)
					_set_feedback("Locked! Slide the yellow retaining clip outward first!", Color(1.0, 0.62, 0.28))
					return
				_dragging_plug_idx = i
				_drag_start_mouse = ap
				_drag_start_val = float(sd["pull_offset"])
				_set_feedback("Pull %s straight UP off the brass bung!" % sd["name"], Color(0.55, 0.92, 1.0))
				return

		# 2. Check flange bolts (Spanner / Impact Wrench)
		var b_idx := _find_bolt_at(ap, true)
		if b_idx != -1:
			var b: Dictionary = _bolts[b_idx]
			if bool(b["rusty"]) and not has_impact_wrench:
				b["rust_hits"] = int(b["rust_hits"]) + 1
				Global.play_sound("ratchet", 0.1, 0.68)
				if int(b["rust_hits"]) >= 3:
					b["rusty"] = false
					_set_feedback("Rust cracked free on %s! Now turn spanner ↺!" % b["label"], Color(0.45, 0.92, 1.0))
					_wd40_btn.visible = _has_rusty_bolt()
				else:
					_trigger_shake(4.5, 0.12)
					_set_feedback("Seized with rust! Tug %d more time(s) or spray WD-40!" % (3 - int(b["rust_hits"])), Color(1.0, 0.65, 0.28))
				return
			_active_bolt_idx = b_idx
			_mouse_held_bolt = true
			_ratchet_accum = 0.0
			var dv: Vector2 = ap - (b["pos"] as Vector2)
			_has_drag_angle = dv.length() >= 12.0
			if _has_drag_angle:
				_last_drag_angle = atan2(dv.y, dv.x)
			if not has_impact_wrench:
				_set_feedback("Spanner latched on %s — circle COUNTER-CLOCKWISE (↺)!" % b["label"], Color(0.68, 0.90, 1.0))
			return

	elif stage == 1:
		if _swap_substep == 0:
			if ap.distance_to(_old_dpf_pos) <= 92.0:
				_dragging_dpf = true
		else:
			if ap.distance_to(_new_dpf_pos) <= 78.0:
				_dragging_dpf = true

	elif stage == 2:
		if not _all_bolts_torqued():
			var t_idx := _get_current_torque_bolt_idx()
			if t_idx != -1 and ap.distance_to(_bolts[t_idx]["pos"] as Vector2) <= 42.0:
				_active_bolt_idx = t_idx
				_mouse_held_bolt = true
				_ratchet_accum = 0.0
				var dv: Vector2 = ap - (_bolts[t_idx]["pos"] as Vector2)
				_has_drag_angle = dv.length() >= 12.0
				if _has_drag_angle:
					_last_drag_angle = atan2(dv.y, dv.x)
				_set_feedback("Torque Wrench latched on %s — drag CLOCKWISE (↻) & release in 45 Nm GREEN/GOLD!" % _bolts[t_idx]["label"], Color(0.76, 0.92, 1.0))
				return
			else:
				var other := _find_bolt_at(ap, false)
				if other != -1 and other != t_idx and not bool(_bolts[other]["torqued"]):
					_set_feedback("Follow cross-pattern order! Tighten the pulsing NEXT bolt first.", Color(1.0, 0.78, 0.32))
					_trigger_shake(3.0, 0.10)
		else:
			# Re-seat plugs & snap clips locked
			for i in range(_sensors.size()):
				var sd: Dictionary = _sensors[i]
				if bool(sd["seated"]) and bool(sd["clip_locked"]):
					continue
				var rs := _get_sensor_rects(i)
				if not bool(sd["seated"]) and (rs["plug"] as Rect2).grow(12.0).has_point(ap):
					_dragging_plug_idx = i
					_drag_start_mouse = ap
					_drag_start_val = float(sd["pull_offset"])
					_set_feedback("Push %s straight DOWN onto the brass bung!" % sd["name"], Color(0.55, 0.92, 1.0))
					return
				if bool(sd["seated"]) and not bool(sd["clip_locked"]) and (rs["tab"] as Rect2).grow(12.0).has_point(ap):
					_dragging_clip_idx = i
					_drag_start_mouse = ap
					_drag_start_val = float(sd["clip_slide"])
					_set_feedback("Push the yellow retaining clip INWARD until it clicks locked!", Color(1.0, 0.86, 0.34))
					return

func _handle_arena_motion(ap: Vector2) -> void:
	# Stage 0: sliding yellow locking clip outward
	if stage == 0 and _dragging_clip_idx != -1:
		var sd: Dictionary = _sensors[_dragging_clip_idx]
		var delta_out := (ap.x - _drag_start_mouse.x) * float(sd["side_dir"])
		sd["clip_slide"] = clampf(_drag_start_val + delta_out / 26.0, 0.0, 1.0)
		if float(sd["clip_slide"]) >= 0.88:
			sd["clip_slide"] = 1.0
			sd["clip_open"] = true
			_dragging_clip_idx = -1
			Global.play_sound("plug_clip", 0.06, 1.06)
			_flash_color = Color(0.35, 0.95, 0.55)
			_flash_alpha = 0.45
			_set_feedback("%s clip unlocked! Now drag the connector plug UP to remove it." % sd["name"], Color(0.52, 0.98, 0.65))
		_work_canvas.queue_redraw()
		return

	# Stage 0: pulling unlocked sensor plug upward off the DPF bung
	if stage == 0 and _dragging_plug_idx != -1:
		var sd: Dictionary = _sensors[_dragging_plug_idx]
		var delta_up := _drag_start_mouse.y - ap.y
		sd["pull_offset"] = clampf(_drag_start_val + delta_up / 42.0, 0.0, 1.0)
		if float(sd["pull_offset"]) >= 0.90:
			sd["pull_offset"] = 1.0
			sd["removed"] = true
			_dragging_plug_idx = -1
			Global.play_sound("part_clunk", 0.06, 1.15)
			_flash_color = Color(0.35, 0.92, 0.60)
			_flash_alpha = 0.5
			_sync_3d_parts_visibility()
			_set_feedback("%s disconnected!" % sd["name"], Color(0.52, 0.98, 0.65))
			_check_stage0_complete()
		_work_canvas.queue_redraw()
		return

	# Stage 2: pushing sensor plug downward onto brass bung
	if stage == 2 and _dragging_plug_idx != -1:
		var sd: Dictionary = _sensors[_dragging_plug_idx]
		var delta_down := ap.y - _drag_start_mouse.y
		sd["pull_offset"] = clampf(_drag_start_val - delta_down / 42.0, 0.0, 1.0)
		if float(sd["pull_offset"]) <= 0.12:
			sd["pull_offset"] = 0.0
			sd["seated"] = true
			_dragging_plug_idx = -1
			Global.play_sound("part_clunk", 0.05, 1.08)
			_sync_3d_parts_visibility()
			_set_feedback("%s seated! Now slide the yellow clip INWARD to lock it." % sd["name"], Color(1.0, 0.86, 0.34))
		_work_canvas.queue_redraw()
		return

	# Stage 2: sliding yellow locking clip inward until locked
	if stage == 2 and _dragging_clip_idx != -1:
		var sd: Dictionary = _sensors[_dragging_clip_idx]
		var delta_in := (_drag_start_mouse.x - ap.x) * float(sd["side_dir"])
		sd["clip_slide"] = clampf(_drag_start_val - delta_in / 26.0, 0.0, 1.0)
		if float(sd["clip_slide"]) <= 0.14:
			sd["clip_slide"] = 0.0
			sd["clip_locked"] = true
			_dragging_clip_idx = -1
			Global.play_sound("plug_clip", 0.05, 1.18)
			_flash_color = Color(0.35, 0.95, 0.55)
			_flash_alpha = 0.55
			_set_feedback("%s locked!" % sd["name"], Color(0.52, 0.98, 0.65))
			_check_stage2_complete()
		_work_canvas.queue_redraw()
		return

	# Stage 1: dragging DPF canister
	if stage == 1 and _dragging_dpf:
		if _swap_substep == 0:
			_old_dpf_pos = ap
			var t := clampf((DPF_CENTER.x - ap.x) / (DPF_CENTER.x - SCRAP_RECT.get_center().x), 0.0, 1.0)
			_dpf_target_x = -t * 1.4
		else:
			_new_dpf_pos = ap
			var t := clampf((ap.x - DPF_CENTER.x) / (NEW_BENCH_RECT.get_center().x - DPF_CENTER.x), 0.0, 1.0)
			_dpf_target_x = t * 1.4
		_work_canvas.queue_redraw()
		return

	# Stage 0 (Spanner CCW) & Stage 2 (Torque Wrench CW) manual circular turning
	if not has_impact_wrench and _active_bolt_idx != -1 and _mouse_held_bolt:
		var b: Dictionary = _bolts[_active_bolt_idx]
		var v: Vector2 = ap - (b["pos"] as Vector2)
		if v.length() < 12.0:
			return
		var new_ang := atan2(v.y, v.x)
		if not _has_drag_angle:
			_last_drag_angle = new_ang
			_has_drag_angle = true
			return
		var delta_ang := wrapf(new_ang - _last_drag_angle, -PI, PI)
		_last_drag_angle = new_ang

		if stage == 0:
			if delta_ang < -0.005:
				var turn := -delta_ang
				b["angle"] = float(b["angle"]) - turn
				b["unbolt"] = clampf(float(b["unbolt"]) + turn / (3.8 * PI), 0.0, 1.0)
				_ratchet_accum += turn
				if _ratchet_accum >= 0.60:
					_ratchet_accum = 0.0
					Global.play_sound("ratchet", 0.08, lerpf(0.92, 1.24, float(b["unbolt"])))
				if float(b["unbolt"]) >= 1.0:
					_pop_bolt_out(_active_bolt_idx)
			elif delta_ang > 0.06 and _wrong_dir_hint_cd <= 0.0:
				_wrong_dir_hint_cd = 0.8
				_set_feedback("Turn COUNTER-CLOCKWISE (↺) to loosen bolts!", Color(1.0, 0.78, 0.34))
		elif stage == 2:
			if delta_ang > 0.005:
				var turn := delta_ang
				b["angle"] = float(b["angle"]) + turn
				b["tighten"] = clampf(float(b["tighten"]) + turn / (3.4 * PI), 0.0, 1.05)
				_ratchet_accum += turn
				if _ratchet_accum >= 0.56:
					_ratchet_accum = 0.0
					Global.play_sound("ratchet", 0.06, lerpf(0.86, 1.34, clampf(float(b["tighten"]), 0.0, 1.0)))
				_sync_3d_parts_visibility()
				if float(b["tighten"]) > TORQUE_OK_MAX:
					_overtorque_bolt(_active_bolt_idx)
				if is_instance_valid(_torque_bar):
					_torque_bar.queue_redraw()
			elif delta_ang < -0.06 and _wrong_dir_hint_cd <= 0.0:
				_wrong_dir_hint_cd = 0.8
				_set_feedback("Turn CLOCKWISE (↻) with the Torque Wrench to tighten!", Color(1.0, 0.78, 0.34))
		_work_canvas.queue_redraw()
		return

	# Idle hover feedback (cursor + subtle highlight)
	var prev_hover := _hovered_bolt_idx
	_hovered_bolt_idx = -1
	var hovering_interactive := false
	if stage == 0:
		for i in range(_sensors.size()):
			var sd: Dictionary = _sensors[i]
			if bool(sd["removed"]):
				continue
			var rs := _get_sensor_rects(i)
			if (not bool(sd["clip_open"]) and (rs["tab"] as Rect2).grow(8.0).has_point(ap)) or (rs["plug"] as Rect2).grow(6.0).has_point(ap):
				hovering_interactive = true
				break
		if not hovering_interactive:
			_hovered_bolt_idx = _find_bolt_at(ap, true)
			hovering_interactive = (_hovered_bolt_idx != -1)
	elif stage == 1:
		hovering_interactive = (ap.distance_to(_old_dpf_pos) <= 90.0) if _swap_substep == 0 else (ap.distance_to(_new_dpf_pos) <= 75.0)
	elif stage == 2:
		if not _all_bolts_torqued():
			var t_idx := _get_current_torque_bolt_idx()
			if t_idx != -1 and ap.distance_to(_bolts[t_idx]["pos"] as Vector2) <= 42.0:
				_hovered_bolt_idx = t_idx
				hovering_interactive = true
		else:
			for i in range(_sensors.size()):
				var sd: Dictionary = _sensors[i]
				if bool(sd["seated"]) and bool(sd["clip_locked"]):
					continue
				var rs := _get_sensor_rects(i)
				if (not bool(sd["seated"]) and (rs["plug"] as Rect2).grow(10.0).has_point(ap)) or (bool(sd["seated"]) and (rs["tab"] as Rect2).grow(10.0).has_point(ap)):
					hovering_interactive = true
					break
	_work_canvas.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hovering_interactive else Control.CURSOR_ARROW
	if prev_hover != _hovered_bolt_idx:
		_work_canvas.queue_redraw()

func _handle_arena_release(ap: Vector2) -> void:
	if _dragging_clip_idx != -1:
		var sd: Dictionary = _sensors[_dragging_clip_idx]
		if stage == 0 and not bool(sd["clip_open"]):
			sd["clip_slide"] = 0.0
		elif stage == 2 and not bool(sd["clip_locked"]):
			sd["clip_slide"] = 1.0
		_dragging_clip_idx = -1
	if _dragging_plug_idx != -1:
		var sd: Dictionary = _sensors[_dragging_plug_idx]
		if stage == 0 and not bool(sd["removed"]):
			sd["pull_offset"] = 0.0
		elif stage == 2 and not bool(sd["seated"]):
			sd["pull_offset"] = 1.0
		_dragging_plug_idx = -1

	if stage == 0:
		_active_bolt_idx = -1
		_mouse_held_bolt = false
	elif stage == 1 and _dragging_dpf:
		_dragging_dpf = false
		if _swap_substep == 0:
			if SCRAP_RECT.grow(42.0).has_point(ap) or ap.x < 195.0:
				_swap_substep = 1
				_old_dpf_pos = SCRAP_RECT.get_center()
				_dpf_target_x = -1.6
				Global.play_sound("part_clunk", 0.06, 0.88)
				_subtitle_label.text = "Now drag the NEW stainless DPF from the right workbench into the exhaust gap!"
				_set_feedback("Old clogged DPF scrapped! Fit the new unit.", Color(0.55, 0.90, 1.0))
			else:
				_old_dpf_pos = DPF_CENTER
				_dpf_target_x = 0.0
		else:
			if ap.distance_to(DPF_CENTER) <= 105.0 or ap.x < 500.0:
				_swap_substep = 2
				_new_dpf_pos = DPF_CENTER
				_apply_dpf_visual_state(false, 0.0)
				_dpf_slide_x = 1.6
				_dpf_target_x = 0.0
				Global.play_sound("part_clunk", 0.05, 1.12)
				_flash_color = Color(0.35, 0.95, 0.55)
				_flash_alpha = 0.70
				_enter_stage(2)
			else:
				_new_dpf_pos = NEW_BENCH_RECT.get_center()
	elif stage == 2 and _mouse_held_bolt:
		_mouse_held_bolt = false
		_check_torque_release()
		_active_bolt_idx = -1

func _pop_bolt_out(idx: int) -> void:
	var b: Dictionary = _bolts[idx]
	b["removed"] = true
	b["unbolt"] = 1.0
	_active_bolt_idx = -1
	_mouse_held_bolt = false
	Global.play_sound("bolt_pop", 0.06)
	_flash_color = Color(0.35, 0.90, 0.55)
	_flash_alpha = 0.45
	_sync_3d_parts_visibility()
	_wd40_btn.visible = _has_rusty_bolt() and not has_impact_wrench
	_set_feedback("%s bolt removed to Magnetic Tray!" % b["label"], Color(0.52, 0.98, 0.65))
	_check_stage0_complete()

func _check_stage0_complete() -> void:
	if _all_bolts_removed() and _all_sensors_removed():
		_enter_stage(1)

func _check_torque_release() -> void:
	var idx := _get_current_torque_bolt_idx()
	if idx == -1:
		return
	var b: Dictionary = _bolts[idx]
	var t := float(b["tighten"])
	if t < TORQUE_OK_MIN:
		_set_feedback("Keep turning clockwise to reach the 45 Nm GREEN/GOLD zone! (%d Nm)" % int(round(t * TORQUE_MAX_NM)), Color(0.82, 0.88, 0.96))
		return
	var nm := int(round(t * TORQUE_MAX_NM))
	if t >= TORQUE_PERF_MIN and t <= TORQUE_PERF_MAX:
		b["torqued"] = true
		b["status"] = 2
		_flash_color = Color.GOLD
		_flash_alpha = 0.85
		Global.play_sound("torque_click", 0.04, 1.12)
		_set_feedback("PERFECT TORQUE! %d Nm ★" % nm, Color.GOLD)
		_advance_torque_step()
	elif t >= TORQUE_OK_MIN and t <= TORQUE_OK_MAX:
		b["torqued"] = true
		b["status"] = 1
		_flash_color = Color(0.25, 0.95, 0.45)
		_flash_alpha = 0.70
		Global.play_sound("torque_click", 0.05, 0.96)
		_set_feedback("Torqued to spec! (%d Nm)" % nm, Color(0.45, 1.0, 0.58))
		_advance_torque_step()
	else:
		_overtorque_bolt(idx)

func _overtorque_bolt(idx: int) -> void:
	var b: Dictionary = _bolts[idx]
	b["torqued"] = true
	b["status"] = 0
	b["tighten"] = 1.0
	_active_bolt_idx = -1
	_mouse_held_bolt = false
	misses += 1
	_flash_color = Color(0.95, 0.25, 0.25)
	_flash_alpha = 0.95
	_trigger_shake(9.0, 0.26)
	Global.play_sound("error", 0.06)
	_set_feedback("OVER-TORQUED! (+15m, +5 Energy)", Color(1.0, 0.42, 0.42))
	_advance_torque_step()

func _advance_torque_step() -> void:
	_torque_step_idx += 1
	_sync_3d_parts_visibility()
	if is_instance_valid(_torque_bar):
		_torque_bar.queue_redraw()
	if _all_bolts_torqued():
		_torque_bar.visible = false
		_tool_badge_lbl.text = "Action: Push sensor plugs DOWN & slide yellow clips INWARD"
		_subtitle_label.text = "All 4 bolts torqued! Push both DP sensor plugs DOWN and slide the yellow clips IN to lock."
		_set_feedback("Flanges sealed! Reconnect & lock both pressure sensor clips.", Color(0.48, 0.95, 1.0))
	if is_instance_valid(_work_canvas):
		_work_canvas.queue_redraw()

func _check_stage2_complete() -> void:
	if _all_bolts_torqued() and _all_sensors_reclipped():
		_enter_stage(3)

# ===========================================================================
# CUSTOM DRAWING: WORKBENCH, CLIPS, SPANNER, TORQUE WRENCH, WD-40
# ===========================================================================

func _draw_hex(canvas: Control, center: Vector2, radius: float, rot: float, fill: Color, stroke: Color, width: float = 2.0) -> void:
	var pts := PackedVector2Array()
	for i in range(6):
		var a := rot + float(i) * (TAU / 6.0)
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	canvas.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	canvas.draw_polyline(pts, stroke, width, true)

func _draw_dpf_schematic(center: Vector2, is_old: bool, alpha: float) -> void:
	var c := _from_arena(center)
	var body_col := Color(0.28, 0.25, 0.22, alpha) if is_old else Color(0.56, 0.62, 0.68, alpha)
	var border_col := Color(0.54, 0.44, 0.34, alpha) if is_old else Color(0.84, 0.90, 0.96, alpha)
	var weld_col := Color(0.38, 0.28, 0.18, alpha) if is_old else Color(0.52, 0.44, 0.34, alpha)

	# Inlet & outlet pipe stubs
	_work_canvas.draw_rect(Rect2(c + Vector2(-190, -18), Vector2(46, 36)), body_col.darkened(0.15))
	_work_canvas.draw_rect(Rect2(c + Vector2(144, -18), Vector2(46, 36)), body_col.darkened(0.15))

	# Tapered cones
	var l_cone := PackedVector2Array([
		c + Vector2(-148, -22), c + Vector2(-106, -48),
		c + Vector2(-106, 48),  c + Vector2(-148, 22),
	])
	var r_cone := PackedVector2Array([
		c + Vector2(106, -48), c + Vector2(148, -22),
		c + Vector2(148, 22),  c + Vector2(106, 48),
	])
	_work_canvas.draw_colored_polygon(l_cone, body_col)
	_work_canvas.draw_colored_polygon(r_cone, body_col)

	# Main DPF canister
	var can_r := Rect2(c + Vector2(-108, -48), Vector2(216, 96))
	_work_canvas.draw_rect(can_r, body_col)
	_work_canvas.draw_rect(can_r, border_col, false, 2.2)

	# Weld/rib bands
	for rx in [-76.0, -24.0, 24.0, 76.0]:
		_work_canvas.draw_rect(Rect2(c + Vector2(rx - 5, -50), Vector2(10, 100)), weld_col)

	# Flange plates (left & right)
	for fx in [-192.0, 192.0]:
		var fr := Rect2(c + Vector2(fx - 18, -56), Vector2(36, 112))
		_work_canvas.draw_rect(fr, Color(0.24, 0.27, 0.32, alpha))
		_work_canvas.draw_rect(fr, Color(0.50, 0.58, 0.68, alpha), false, 2.0)

	# Label
	var tag := "CLOGGED DPF" if is_old else "NEW STAINLESS DPF"
	var tag_col := Color(1.0, 0.72, 0.45, alpha) if is_old else Color(0.82, 1.0, 0.90, alpha)
	_work_canvas.draw_string(ThemeDB.fallback_font, c + Vector2(-46 if is_old else -68, 6), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tag_col)

func _draw_sensor_clip(idx: int) -> void:
	var sd: Dictionary = _sensors[idx]
	var rs := _get_sensor_rects(idx)
	var port := _from_arena(rs["port"] as Vector2)
	var plug_a: Rect2 = rs["plug"]
	var tab_a: Rect2 = rs["tab"]
	var plug := Rect2(_from_arena(plug_a.position), _from_arena(plug_a.end) - _from_arena(plug_a.position))
	var tab := Rect2(_from_arena(tab_a.position), _from_arena(tab_a.end) - _from_arena(tab_a.position))
	var side: float = float(sd["side_dir"])

	# Brass bung on top of DPF
	_work_canvas.draw_rect(Rect2(port + Vector2(-12, -8), Vector2(24, 16)), Color(0.76, 0.58, 0.22))
	_work_canvas.draw_rect(Rect2(port + Vector2(-12, -8), Vector2(24, 16)), Color(0.95, 0.80, 0.42), false, 1.5)
	# Sensor stem
	_work_canvas.draw_rect(Rect2(port + Vector2(-6, -24), Vector2(12, 18)), Color(0.46, 0.50, 0.56))

	# If completely removed in Stage 0, show ghost outline + checkmark
	if stage == 0 and bool(sd["removed"]):
		_work_canvas.draw_string(ThemeDB.fallback_font, port + Vector2(-38, -42), "✓ UNCLIPPED", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.48, 0.96, 0.58))
		return

	# Pressure hose leading off top of plug
	var plug_top := Vector2(plug.get_center().x, plug.position.y)
	_work_canvas.draw_line(plug_top, Vector2(plug_top.x, 4.0), Color(0.32, 0.36, 0.42), 5.0, true)
	_work_canvas.draw_line(plug_top, Vector2(plug_top.x, 4.0), Color(0.54, 0.60, 0.68), 2.0, true)

	# Connector plug body
	var ready_to_pull := (stage == 0 and bool(sd["clip_open"]) and not bool(sd["removed"]))
	var ready_to_push := (stage == 2 and _all_bolts_torqued() and not bool(sd["seated"]))
	var plug_col := Color(0.18, 0.22, 0.28)
	var plug_border := Color(0.45, 0.95, 0.60) if (stage == 2 and bool(sd["clip_locked"])) else (Color(0.38, 0.88, 1.0) if (ready_to_pull or ready_to_push) else Color(0.55, 0.62, 0.72))
	_work_canvas.draw_rect(plug, plug_col)
	_work_canvas.draw_rect(plug, plug_border, false, 2.2)
	_work_canvas.draw_string(ThemeDB.fallback_font, plug.position + Vector2(8, 20), "DP %d" % (idx + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.92, 0.96, 1.0))

	# Yellow spring locking tab
	var tab_open := (stage == 0 and bool(sd["clip_open"])) or (stage == 2 and not bool(sd["clip_locked"]))
	var tab_col := Color(0.24, 0.78, 0.40) if (stage == 0 and tab_open) or (stage == 2 and bool(sd["clip_locked"])) else Color(0.96, 0.74, 0.14)
	_work_canvas.draw_rect(tab, tab_col)
	_work_canvas.draw_rect(tab, Color.WHITE, false, 1.6)
	var tab_lbl := "OPEN" if (stage == 0 and tab_open) else ("OK" if (stage == 2 and bool(sd["clip_locked"])) else "CLIP")
	_work_canvas.draw_string(ThemeDB.fallback_font, tab.position + Vector2(2, 13), tab_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.08, 0.08, 0.10))

	# Directional drag cues (pulsing arrows!)
	var pulse := 0.5 + 0.5 * sin(_anim_time * 6.5)
	if stage == 0:
		if not bool(sd["clip_open"]):
			var arrow_txt := "← SLIDE" if side < 0.0 else "SLIDE →"
			var ax := tab.position.x - 54.0 if side < 0.0 else tab.end.x + 6.0
			_work_canvas.draw_string(ThemeDB.fallback_font, Vector2(ax, tab.get_center().y + 4.0), arrow_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.86, 0.30, 0.65 + pulse * 0.35))
		elif not bool(sd["removed"]):
			_work_canvas.draw_string(ThemeDB.fallback_font, Vector2(plug.position.x - 10.0, plug.position.y - 6.0 - pulse * 4.0), "↑ PULL UP", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.42, 0.94, 1.0))
	elif stage == 2 and _all_bolts_torqued():
		if not bool(sd["seated"]):
			_work_canvas.draw_string(ThemeDB.fallback_font, Vector2(plug.position.x - 10.0, plug.end.y + 14.0 + pulse * 3.0), "↓ PUSH IN", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.42, 0.94, 1.0))
		elif not bool(sd["clip_locked"]):
			var arrow_txt := "LOCK →" if side < 0.0 else "← LOCK"
			var ax := tab.position.x - 48.0 if side < 0.0 else tab.end.x + 6.0
			_work_canvas.draw_string(ThemeDB.fallback_font, Vector2(ax, tab.get_center().y + 4.0), arrow_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.86, 0.30, 0.65 + pulse * 0.35))

func _draw_spanner(bolt_pos: Vector2, angle: float) -> void:
	# Detailed Chrome 14mm Open-End / Ring Spanner (or Yellow Impact Wrench if upgraded)
	var dir := Vector2(cos(angle), sin(angle))
	var perp := Vector2(-dir.y, dir.x)
	if has_impact_wrench:
		var body_end := bolt_pos + dir * 56.0
		_work_canvas.draw_line(bolt_pos, body_end, Color(0, 0, 0, 0.45), 18.0, true)
		_work_canvas.draw_line(bolt_pos, body_end, Color(0.95, 0.74, 0.12), 14.0, true)
		_work_canvas.draw_line(bolt_pos + dir * 32.0, bolt_pos + dir * 52.0, Color(0.14, 0.16, 0.20), 12.0, true)
		_work_canvas.draw_circle(bolt_pos, 16.0, Color(0.24, 0.28, 0.34))
		return

	var shaft_start := bolt_pos + dir * 18.0
	var shaft_end := bolt_pos + dir * 82.0
	var tail_end := bolt_pos + dir * 94.0

	# Drop shadow
	_work_canvas.draw_line(shaft_start + Vector2(2, 3), tail_end + Vector2(2, 3), Color(0, 0, 0, 0.42), 13.0, true)
	# Ring jaw wrapped around hex head
	_work_canvas.draw_arc(bolt_pos, 22.0, angle + 0.55, angle + TAU - 0.55, 22, Color(0.78, 0.84, 0.90), 6.5, true)
	_work_canvas.draw_arc(bolt_pos, 22.0, angle + 0.55, angle + TAU - 0.55, 22, Color(0.96, 0.98, 1.0, 0.7), 2.0, true)
	# Tapered forged chrome beam
	var beam := PackedVector2Array([
		shaft_start - perp * 6.0,
		shaft_end - perp * 5.0,
		shaft_end + perp * 5.0,
		shaft_start + perp * 6.0,
	])
	_work_canvas.draw_colored_polygon(beam, Color(0.76, 0.82, 0.88))
	# Recessed center ridge
	_work_canvas.draw_line(shaft_start + dir * 8.0, shaft_end - dir * 8.0, Color(0.50, 0.56, 0.64), 3.0, true)
	# Open-end jaw at far end of spanner
	_work_canvas.draw_arc(tail_end, 11.0, angle + 0.85, angle + TAU - 0.85, 16, Color(0.80, 0.86, 0.92), 5.0, true)

func _draw_torque_wrench(bolt_pos: Vector2, angle: float, torque_t: float) -> void:
	# Precision Click Torque Wrench: long chrome shaft + gold micrometer collar + red knurled grip
	var dir := Vector2(cos(angle), sin(angle))
	var perp := Vector2(-dir.y, dir.x)
	var head_r := 23.0
	var collar_pos := bolt_pos + dir * 68.0
	var grip_end := bolt_pos + dir * 112.0

	# Shadow
	_work_canvas.draw_line(bolt_pos + Vector2(2, 4), grip_end + Vector2(2, 4), Color(0, 0, 0, 0.45), 14.0, true)
	# Ratchet head housing
	_work_canvas.draw_circle(bolt_pos, head_r, Color(0.74, 0.80, 0.88))
	_work_canvas.draw_arc(bolt_pos, head_r, 0.0, TAU, 24, Color(0.95, 0.98, 1.0), 2.0, true)
	_work_canvas.draw_circle(bolt_pos, 10.0, Color(0.18, 0.22, 0.28))

	# Long polished chrome torque tube
	_work_canvas.draw_line(bolt_pos + dir * 18.0, collar_pos, Color(0.84, 0.88, 0.94), 9.0, true)
	_work_canvas.draw_line(bolt_pos + dir * 20.0, collar_pos, Color(1.0, 1.0, 1.0, 0.6), 2.5, true)

	# Gold/amber micrometer scale collar (glows green/gold when in target torque band!)
	var collar_col := Color(0.95, 0.76, 0.20)
	if torque_t >= TORQUE_PERF_MIN and torque_t <= TORQUE_PERF_MAX:
		collar_col = Color.GOLD
	elif torque_t >= TORQUE_OK_MIN and torque_t <= TORQUE_OK_MAX:
		collar_col = Color(0.28, 0.96, 0.48)
	elif torque_t > TORQUE_OK_MAX:
		collar_col = Color(0.98, 0.26, 0.22)
	var collar := PackedVector2Array([
		collar_pos - dir * 5.0 - perp * 7.5,
		collar_pos + dir * 7.0 - perp * 7.5,
		collar_pos + dir * 7.0 + perp * 7.5,
		collar_pos - dir * 5.0 + perp * 7.5,
	])
	_work_canvas.draw_colored_polygon(collar, collar_col)

	# Red ergonomic knurled handle
	var grip := PackedVector2Array([
		collar_pos + dir * 7.0 - perp * 7.0,
		grip_end - perp * 8.0,
		grip_end + perp * 8.0,
		collar_pos + dir * 7.0 + perp * 7.0,
	])
	_work_canvas.draw_colored_polygon(grip, Color(0.78, 0.16, 0.16))
	_work_canvas.draw_polyline(PackedVector2Array([grip[0], grip[1], grip[2], grip[3], grip[0]]), Color(0.98, 0.45, 0.42), 1.4, true)
	# Live Nm readout right beside the torque collar
	var nm := int(round(clampf(torque_t, 0.0, 1.05) * TORQUE_MAX_NM))
	_work_canvas.draw_string(ThemeDB.fallback_font, collar_pos + Vector2(-18, -16), "%d Nm" % nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, collar_col.lightened(0.2))

func _draw_spray_can(nozzle_tip: Vector2) -> void:
	var dir := Vector2(0.86, 0.50).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var straw_base := nozzle_tip + dir * 24.0
	var can_top := straw_base + dir * 14.0
	var can_bot := can_top + dir * 52.0
	_work_canvas.draw_line(nozzle_tip, straw_base, Color(0.95, 0.22, 0.18), 2.5, true)
	_work_canvas.draw_arc(nozzle_tip, 9.0, 0.0, TAU, 16, Color(0.35, 0.95, 1.0, 0.95) if _spray_held else Color(1, 1, 1, 0.55), 1.5, true)
	var cap_pts := PackedVector2Array([straw_base - perp * 7.0, can_top - perp * 11.0, can_top + perp * 11.0, straw_base + perp * 7.0])
	_work_canvas.draw_colored_polygon(cap_pts, Color(0.88, 0.18, 0.16))
	var body_pts := PackedVector2Array([can_top - perp * 13.0, can_bot - perp * 13.0, can_bot + perp * 13.0, can_top + perp * 13.0])
	_work_canvas.draw_colored_polygon(body_pts, Color(0.08, 0.28, 0.72))
	var b0 := can_top + dir * 12.0
	var b1 := can_top + dir * 28.0
	_work_canvas.draw_colored_polygon(PackedVector2Array([b0 - perp * 12.5, b1 - perp * 12.5, b1 + perp * 12.5, b0 + perp * 12.5]), Color(0.98, 0.82, 0.12))

func _draw_work_canvas() -> void:
	var s := _work_canvas.size
	_work_canvas.draw_rect(Rect2(Vector2.ZERO, s), Color(0.075, 0.095, 0.135))
	for gx in range(32, int(s.x), 40):
		_work_canvas.draw_line(Vector2(gx, 0), Vector2(gx, s.y), Color(1, 1, 1, 0.028), 1.0)
	for gy in range(32, int(s.y), 40):
		_work_canvas.draw_line(Vector2(0, gy), Vector2(s.x, gy), Color(1, 1, 1, 0.028), 1.0)

	# Stage 1: Scrap Bin & New Workbench drop zones
	if stage == 1:
		var sr := Rect2(_from_arena(SCRAP_RECT.position), _from_arena(SCRAP_RECT.end) - _from_arena(SCRAP_RECT.position))
		var nr := Rect2(_from_arena(NEW_BENCH_RECT.position), _from_arena(NEW_BENCH_RECT.end) - _from_arena(NEW_BENCH_RECT.position))
		_work_canvas.draw_rect(sr, Color(0.24, 0.10, 0.10, 0.88 if _swap_substep == 0 else 0.45))
		_work_canvas.draw_rect(sr, Color(0.96, 0.36, 0.30) if _swap_substep == 0 else Color(0.45, 0.30, 0.30), false, 2.5)
		_work_canvas.draw_string(ThemeDB.fallback_font, sr.position + Vector2(18, 26), "SCRAP BIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.68, 0.62))

		_work_canvas.draw_rect(nr, Color(0.10, 0.22, 0.32, 0.88 if _swap_substep == 1 else 0.45))
		_work_canvas.draw_rect(nr, Color(0.40, 0.88, 1.0) if _swap_substep == 1 else Color(0.30, 0.42, 0.52), false, 2.5)
		_work_canvas.draw_string(ThemeDB.fallback_font, nr.position + Vector2(16, 26), "NEW DPF", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.68, 0.94, 1.0))

		# Dashed target cradle in center
		var c := _from_arena(DPF_CENTER)
		_work_canvas.draw_rect(Rect2(c - Vector2(114, 52), Vector2(228, 104)), Color(0.12, 0.16, 0.22, 0.55))
		_work_canvas.draw_rect(Rect2(c - Vector2(114, 52), Vector2(228, 104)), Color(0.35, 0.85, 0.60, 0.65) if _swap_substep == 1 else Color(0.45, 0.52, 0.62, 0.45), false, 2.0)

		if _swap_substep == 0:
			_draw_dpf_schematic(_old_dpf_pos, true, 1.0)
			_work_canvas.draw_string(ThemeDB.fallback_font, _from_arena(_old_dpf_pos) + Vector2(-72, -62), "← DRAG OLD DPF TO SCRAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.72, 0.42))
		else:
			_draw_dpf_schematic(_old_dpf_pos, true, 0.35)
			# Compact badge for new DPF until dragged in
			var np := _from_arena(_new_dpf_pos)
			if _new_dpf_pos.distance_to(NEW_BENCH_RECT.get_center()) < 30.0 and not _dragging_dpf:
				_work_canvas.draw_rect(Rect2(np - Vector2(44, 24), Vector2(88, 48)), Color(0.45, 0.56, 0.64))
				_work_canvas.draw_rect(Rect2(np - Vector2(44, 24), Vector2(88, 48)), Color(0.85, 0.96, 1.0), false, 2.0)
				_work_canvas.draw_string(ThemeDB.fallback_font, np + Vector2(-32, 5), "NEW DPF", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
				_work_canvas.draw_string(ThemeDB.fallback_font, np + Vector2(-56, -34), "← DRAG TO FIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.45, 0.94, 1.0))
			else:
				_draw_dpf_schematic(_new_dpf_pos, false, 1.0)
		_work_canvas.draw_rect(Rect2(Vector2.ZERO, s), Color(0.32, 0.39, 0.50), false, 2.0)
		return

	# Stage 0 & Stage 2: Full DPF schematic + sensor clips + 4 flange bolts
	_draw_dpf_schematic(DPF_CENTER, stage == 0, 1.0)

	# Sensor quick-release clips (top of DPF)
	for i in range(_sensors.size()):
		_draw_sensor_clip(i)

	# Magnetic Parts Tray (bottom center)
	var tr := Rect2(_from_arena(TRAY_RECT.position), _from_arena(TRAY_RECT.end) - _from_arena(TRAY_RECT.position))
	_work_canvas.draw_rect(tr, Color(0.13, 0.16, 0.21))
	_work_canvas.draw_rect(tr, Color(0.44, 0.52, 0.64), false, 1.6)
	_work_canvas.draw_string(ThemeDB.fallback_font, tr.position + Vector2(8, 14), "MAGNETIC TRAY", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.70, 0.76, 0.86))

	# Draw 4 flange bolts
	var removed_count := 0
	for i in range(_bolts.size()):
		var b: Dictionary = _bolts[i]
		var bp := _from_arena(b["pos"] as Vector2)

		if stage == 0 and bool(b["removed"]):
			_work_canvas.draw_circle(bp, 13.0, Color(0.05, 0.06, 0.09))
			_work_canvas.draw_arc(bp, 13.0, 0.0, TAU, 16, Color(0.34, 0.40, 0.48), 1.5, true)
			var tp := tr.position + Vector2(26 + removed_count * 34, 28)
			_draw_hex(_work_canvas, tp, 8.5, float(b["angle"]), Color(0.68, 0.74, 0.82), Color(0.92, 0.96, 1.0), 1.4)
			removed_count += 1
			continue

		var is_target := (stage == 2 and i == _get_current_torque_bolt_idx())
		var is_rusty := (stage == 0 and bool(b["rusty"]))
		var fill := Color(0.56, 0.64, 0.74)
		var stroke := Color(0.90, 0.94, 1.0)
		if is_rusty:
			var soak := clampf(float(b["spray_prog"]), 0.0, 1.0)
			fill = Color(0.58, 0.28, 0.14).lerp(Color(0.45, 0.54, 0.60), soak * 0.78)
			stroke = Color(0.96, 0.56, 0.22).lerp(Color(0.40, 0.90, 1.0), soak)
		elif stage == 2 and bool(b["torqued"]):
			var st := int(b["status"])
			if st == 2:
				fill = Color(0.90, 0.74, 0.18)
				stroke = Color(1.0, 0.95, 0.58)
			elif st == 1:
				fill = Color(0.22, 0.74, 0.36)
				stroke = Color(0.58, 1.0, 0.68)
			else:
				fill = Color(0.80, 0.22, 0.22)
				stroke = Color(1.0, 0.54, 0.54)

		_draw_hex(_work_canvas, bp, 18.0, float(b["angle"]), fill, stroke, 2.4)
		_work_canvas.draw_circle(bp, 6.5, fill.darkened(0.32))

		# Flange bolt status cues
		if is_rusty:
			var soak := clampf(float(b["spray_prog"]), 0.0, 1.0)
			_work_canvas.draw_string(ThemeDB.fallback_font, bp + Vector2(-24, -24), "SEIZED" if soak < 0.05 else ("%d%%" % int(round(soak * 100.0))), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.60, 0.24) if soak < 0.05 else Color(0.45, 0.94, 1.0))
			if soak > 0.01:
				_work_canvas.draw_arc(bp, 24.0, -PI * 0.5, -PI * 0.5 + soak * TAU, 28, Color(0.35, 0.92, 1.0), 3.5, true)
		elif stage == 0:
			var prog := float(b["unbolt"])
			if prog > 0.01:
				_work_canvas.draw_arc(bp, 24.0, -PI * 0.5, -PI * 0.5 - prog * TAU, 28, Color(0.35, 0.92, 1.0), 4.0, true)
			else:
				# Subtle CCW arrow arc cue
				_work_canvas.draw_arc(bp, 24.0, -0.4, -2.0, 12, Color(0.75, 0.88, 1.0, 0.45), 2.0, true)
			if i == _hovered_bolt_idx and _active_bolt_idx == -1:
				_work_canvas.draw_arc(bp, 26.0, 0.0, TAU, 24, Color(0.45, 0.92, 1.0, 0.70), 2.0, true)
			if i == _active_bolt_idx:
				_draw_spanner(bp, float(b["angle"]))
		elif stage == 2:
			if is_target:
				var pulse := 0.5 + 0.5 * sin(_anim_time * 7.0)
				_work_canvas.draw_arc(bp, 26.0 + pulse * 4.0, 0.0, TAU, 28, Color(1.0, 0.86, 0.24, 0.88), 2.5, true)
				_work_canvas.draw_string(ThemeDB.fallback_font, bp + Vector2(-17, -30), "NEXT", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.GOLD)
				var t := float(b["tighten"])
				if t > 0.01:
					var col := Color(0.35, 0.78, 1.0)
					if t >= TORQUE_PERF_MIN and t <= TORQUE_PERF_MAX:
						col = Color.GOLD
					elif t >= TORQUE_OK_MIN and t <= TORQUE_OK_MAX:
						col = Color(0.28, 0.95, 0.45)
					elif t > TORQUE_OK_MAX:
						col = Color(0.95, 0.25, 0.25)
					_work_canvas.draw_arc(bp, 24.0, -PI * 0.5, -PI * 0.5 + clampf(t, 0.0, 1.0) * TAU, 28, col, 4.2, true)
				if i == _active_bolt_idx:
					_draw_torque_wrench(bp, float(b["angle"]), t)

	# Flash feedback tint
	if _flash_alpha > 0.01:
		_work_canvas.draw_rect(Rect2(Vector2.ZERO, s), Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha * 0.26))

	# WD-40 mist droplets + spray can
	for p in _spray_particles:
		var t := float(p["age"]) / float(p["life"])
		_work_canvas.draw_circle(_from_arena(p["pos"] as Vector2), float(p["r"]) * (0.7 + t * 1.4), Color(0.68, 0.94, 1.0, (1.0 - t) * 0.58))
	if _spray_mode and stage == 0:
		_draw_spray_can(_from_arena(_spray_pos))

	_work_canvas.draw_rect(Rect2(Vector2.ZERO, s), Color(0.32, 0.39, 0.50), false, 2.0)

func _draw_torque_bar() -> void:
	var s := _torque_bar.size
	_torque_bar.draw_rect(Rect2(Vector2.ZERO, s), Color(0.10, 0.12, 0.16))
	var ok_r := Rect2(Vector2(TORQUE_OK_MIN * s.x, 3), Vector2((TORQUE_OK_MAX - TORQUE_OK_MIN) * s.x, s.y - 6))
	var pf_r := Rect2(Vector2(TORQUE_PERF_MIN * s.x, 3), Vector2((TORQUE_PERF_MAX - TORQUE_PERF_MIN) * s.x, s.y - 6))
	var ov_r := Rect2(Vector2(TORQUE_OK_MAX * s.x, 3), Vector2((1.0 - TORQUE_OK_MAX) * s.x, s.y - 6))
	_torque_bar.draw_rect(ok_r, Color(0.18, 0.76, 0.36, 0.85))
	_torque_bar.draw_rect(pf_r, Color(0.98, 0.82, 0.18, 0.95))
	_torque_bar.draw_rect(ov_r, Color(0.88, 0.22, 0.22, 0.75))

	var idx := _get_current_torque_bolt_idx()
	var t := clampf(float(_bolts[idx]["tighten"]), 0.0, 1.0) if idx != -1 else 0.0
	var fill_w := t * s.x
	_torque_bar.draw_rect(Rect2(Vector2(fill_w - 3, 0), Vector2(6, s.y)), Color.WHITE)
	_torque_bar.draw_rect(Rect2(Vector2.ZERO, s), Color(0.45, 0.54, 0.66), false, 2.0)
	_torque_bar.draw_string(ThemeDB.fallback_font, Vector2(12, s.y * 0.68), "TORQUE WRENCH: %d / 45 Nm" % int(round(t * TORQUE_MAX_NM)), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

# ===========================================================================
# STAGE 3: FORCED THERMAL REGEN
# ===========================================================================

func _build_regen_ui() -> void:
	var stats_row := HBoxContainer.new()
	stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_row.add_theme_constant_override("separation", 36)
	_regen_container.add_child(stats_row)

	_temp_label = Label.new()
	_temp_label.add_theme_font_size_override("font_size", 16)
	stats_row.add_child(_temp_label)

	_soot_label = Label.new()
	_soot_label.add_theme_font_size_override("font_size", 16)
	stats_row.add_child(_soot_label)

	_pressure_label = Label.new()
	_pressure_label.add_theme_font_size_override("font_size", 16)
	stats_row.add_child(_pressure_label)

	_temp_bar = Control.new()
	_temp_bar.custom_minimum_size = Vector2(580, 36)
	_temp_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_temp_bar.draw.connect(_draw_temp_bar)
	_regen_container.add_child(_temp_bar)

	_regen_btn = Button.new()
	_regen_btn.custom_minimum_size = Vector2(300, 48)
	_regen_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_regen_btn.text = "HOLD: REGEN THROTTLE (or Space)"
	_regen_btn.button_down.connect(func(): _regen_holding = true)
	_regen_btn.button_up.connect(func(): _regen_holding = false)
	_regen_container.add_child(_regen_btn)

func _draw_temp_bar() -> void:
	if not is_instance_valid(_temp_bar):
		return
	var sz := _temp_bar.size
	_temp_bar.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.12, 0.14, 0.18), true)
	var sw_x0 := ((SWEET_LOW - TEMP_MIN) / (TEMP_MAX - TEMP_MIN)) * sz.x
	var sw_x1 := ((SWEET_HIGH - TEMP_MIN) / (TEMP_MAX - TEMP_MIN)) * sz.x
	_temp_bar.draw_rect(Rect2(sw_x0, 2, sw_x1 - sw_x0, sz.y - 4), Color(0.18, 0.65, 0.34, 0.85), true)
	var hot_x := ((OVERHEAT_LIMIT - TEMP_MIN) / (TEMP_MAX - TEMP_MIN)) * sz.x
	_temp_bar.draw_rect(Rect2(hot_x, 2, sz.x - hot_x, sz.y - 4), Color(0.86, 0.22, 0.18, 0.80), true)
	var cur_x := clampf(((_exhaust_temp - TEMP_MIN) / (TEMP_MAX - TEMP_MIN)) * sz.x, 4.0, sz.x - 4.0)
	_temp_bar.draw_rect(Rect2(cur_x - 4, -2, 8, sz.y + 4), Color(1.0, 0.96, 0.84), true)
	_temp_bar.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.45, 0.52, 0.62), false, 1.5)

func _update_regen_labels() -> void:
	if not is_instance_valid(_temp_label):
		return
	var in_sweet := _exhaust_temp >= SWEET_LOW and _exhaust_temp <= SWEET_HIGH
	_temp_label.text = "Temp: %d °C" % int(round(_exhaust_temp))
	_temp_label.add_theme_color_override(
		"font_color",
		Color(0.38, 0.95, 0.52) if in_sweet else (Color(1.0, 0.36, 0.28) if _exhaust_temp >= OVERHEAT_LIMIT else Color(0.95, 0.82, 0.42))
	)
	_soot_label.text = "Soot: %d%%" % int(round(_soot_load))
	var mbar := lerpf(11.0, 86.0, clampf(_soot_load / 100.0, 0.0, 1.0))
	_pressure_label.text = "Diff Pressure: %d mbar" % int(round(mbar))

func _spawn_soot_puff() -> void:
	if not is_instance_valid(_world_root):
		return
	var mesh := SphereMesh.new()
	mesh.radius = randf_range(0.025, 0.052)
	mesh.height = mesh.radius * 2.0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var grey := randf_range(0.18, 0.36) if _soot_load > 35.0 else randf_range(0.62, 0.85)
	mat.albedo_color = Color(grey, grey * 0.96, grey * 0.92, 0.55)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.position = Vector3(0.37, randf_range(-0.02, 0.04), randf_range(-0.02, 0.02))
	_world_root.add_child(mi)
	_soot_particles.append({
		"node": mi,
		"mat": mat,
		"vel": Vector3(randf_range(0.28, 0.52), randf_range(0.08, 0.22), randf_range(-0.08, 0.08)),
		"age": 0.0,
		"life": randf_range(0.55, 0.95),
	})

# ===========================================================================
# MAIN LOOP
# ===========================================================================

func _process(delta: float) -> void:
	_anim_time += delta
	if _wrong_dir_hint_cd > 0.0:
		_wrong_dir_hint_cd -= delta

	var needs_canvas_redraw := (stage == 0 or stage == 2) # pulsing cues on clips & NEXT bolt
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 2.6)
		needs_canvas_redraw = true

	# Decay sensor locked bounce
	for sd in _sensors:
		if float(sd["bounce"]) > 0.0:
			sd["bounce"] = maxf(0.0, float(sd["bounce"]) - delta * 5.0)
			needs_canvas_redraw = true

	# Shake feedback
	if _shake_time > 0.0 and is_instance_valid(_panel):
		_shake_time = maxf(0.0, _shake_time - delta)
		if _shake_time > 0.0:
			_panel.position = _panel_base_pos + Vector2(randf_range(-_shake_strength, _shake_strength), randf_range(-_shake_strength * 0.5, _shake_strength * 0.5))
		else:
			_panel.position = _panel_base_pos

	# 3D DPF turntable + slide
	if is_instance_valid(_dpf_pivot):
		if not _dragging_view:
			_yaw += delta * 0.22
		_dpf_slide_x = lerpf(_dpf_slide_x, _dpf_target_x, clampf(delta * 8.0, 0.0, 1.0))
		_dpf_pivot.position = Vector3(_dpf_slide_x, sin(_anim_time * 1.8) * 0.007, 0.0)
		_dpf_pivot.rotation = Vector3(0.0, _yaw, 0.0)

	# Impact wrench hold-to-zip support (Stage 0 & Stage 2)
	if has_impact_wrench and _mouse_held_bolt and _active_bolt_idx != -1:
		var b: Dictionary = _bolts[_active_bolt_idx]
		if stage == 0:
			b["angle"] = float(b["angle"]) - delta * 18.0
			b["unbolt"] = clampf(float(b["unbolt"]) + delta * 1.65, 0.0, 1.0)
			_ratchet_accum += delta
			if _ratchet_accum >= 0.09:
				_ratchet_accum = 0.0
				Global.play_sound("ratchet", 0.06, lerpf(1.05, 1.45, float(b["unbolt"])))
			if float(b["unbolt"]) >= 1.0:
				_pop_bolt_out(_active_bolt_idx)
			needs_canvas_redraw = true
		elif stage == 2:
			b["angle"] = float(b["angle"]) + delta * 14.0
			b["tighten"] = clampf(float(b["tighten"]) + delta * 0.92, 0.0, 1.05)
			_ratchet_accum += delta
			if _ratchet_accum >= 0.10:
				_ratchet_accum = 0.0
				Global.play_sound("ratchet", 0.05, lerpf(0.95, 1.38, clampf(float(b["tighten"]), 0.0, 1.0)))
			_sync_3d_parts_visibility()
			if float(b["tighten"]) > TORQUE_OK_MAX:
				_overtorque_bolt(_active_bolt_idx)
			if is_instance_valid(_torque_bar):
				_torque_bar.queue_redraw()
			needs_canvas_redraw = true

	# WD-40 spray simulation (Stage 0)
	if _spray_mode and _spray_held and stage == 0:
		_spray_spawn_timer -= delta
		_spray_sfx_timer -= delta
		if _spray_sfx_timer <= 0.0:
			_spray_sfx_timer = 0.18
			Global.play_sound("scrub", 0.10, 1.35)
		if _spray_spawn_timer <= 0.0:
			_spray_spawn_timer = 0.025
			_spray_particles.append({
				"pos": _spray_pos + Vector2(randf_range(-4, 4), randf_range(-4, 4)),
				"vel": Vector2(randf_range(-34, 34), randf_range(-34, 34)),
				"r": randf_range(3.0, 6.0),
				"age": 0.0,
				"life": randf_range(0.22, 0.38),
			})
		for b in _bolts:
			if bool(b["rusty"]) and not bool(b["removed"]):
				if _spray_pos.distance_to(b["pos"] as Vector2) <= 34.0:
					b["spray_prog"] = clampf(float(b["spray_prog"]) + delta * 1.05, 0.0, 1.0)
					if float(b["spray_prog"]) >= 1.0:
						b["rusty"] = false
						Global.play_sound("chime", 0.05, 1.15)
						_flash_color = Color(0.35, 0.92, 1.0)
						_flash_alpha = 0.45
						_set_feedback("Rust dissolved on %s! Ready for the spanner!" % b["label"], Color(0.45, 0.95, 1.0))
						if not _has_rusty_bolt():
							_set_spray_mode(false)
		needs_canvas_redraw = true

	# Update spray mist particles
	var si := _spray_particles.size() - 1
	while si >= 0:
		var sp: Dictionary = _spray_particles[si]
		sp["age"] = float(sp["age"]) + delta
		if float(sp["age"]) >= float(sp["life"]):
			_spray_particles.remove_at(si)
		else:
			sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * delta
		needs_canvas_redraw = true
		si -= 1

	if needs_canvas_redraw and is_instance_valid(_work_canvas) and _work_canvas.visible:
		_work_canvas.queue_redraw()

	# Stage 3 Thermal Regen loop
	if stage == 3 and not finished:
		var holding := _regen_holding or Input.is_key_pressed(KEY_SPACE)
		if _overheat_cooldown > 0.0:
			_overheat_cooldown -= delta
		_exhaust_temp = clampf(_exhaust_temp + delta * (210.0 if holding else -145.0), TEMP_MIN, TEMP_MAX)

		var heat_t := clampf((_exhaust_temp - 320.0) / 380.0, 0.0, 1.0)
		_apply_dpf_visual_state(false, heat_t)

		if _exhaust_temp >= OVERHEAT_LIMIT and _overheat_cooldown <= 0.0:
			misses += 1
			_overheat_cooldown = 1.1
			_trigger_shake(7.0, 0.20)
			_set_feedback("OVERHEAT! Release throttle briefly to protect the ceramic core.", Color(1.0, 0.36, 0.28))
			Global.play_sound("error")
		elif _exhaust_temp >= SWEET_LOW and _exhaust_temp <= SWEET_HIGH:
			_soot_load = maxf(0.0, _soot_load - delta * 34.0)
			_set_feedback("Sweet spot! Burning off trapped soot...", Color(0.42, 0.96, 0.56))
			_soot_spawn_timer -= delta
			if _soot_spawn_timer <= 0.0:
				_soot_spawn_timer = 0.09
				_spawn_soot_puff()
		elif _exhaust_temp > 420.0 and _exhaust_temp < SWEET_LOW:
			_soot_load = maxf(0.0, _soot_load - delta * 8.0)

		_update_regen_labels()
		if is_instance_valid(_temp_bar):
			_temp_bar.queue_redraw()

		if _soot_load <= 0.0:
			finished = true
			_apply_dpf_visual_state(false, 0.0)
			Global.play_sound("chime", 0.08)
			_set_feedback("DPF Regen complete! Diff pressure clean at 11 mbar.", Color(0.38, 1.0, 0.52))
			await get_tree().create_timer(0.65).timeout
			completed.emit(misses)
			queue_free()

	# Animate 3D soot puffs
	var pi := _soot_particles.size() - 1
	while pi >= 0:
		var p: Dictionary = _soot_particles[pi]
		p["age"] = float(p["age"]) + delta
		var mi: MeshInstance3D = p["node"]
		var mat: StandardMaterial3D = p["mat"]
		var t := float(p["age"]) / float(p["life"])
		if t >= 1.0 or not is_instance_valid(mi):
			if is_instance_valid(mi):
				mi.queue_free()
			_soot_particles.remove_at(pi)
		else:
			mi.position += (p["vel"] as Vector3) * delta
			mi.scale = Vector3.ONE * (1.0 + t * 1.4)
			var c := mat.albedo_color
			c.a = (1.0 - t) * 0.52
			mat.albedo_color = c
		pi -= 1

func _on_cancel() -> void:
	if not finished:
		cancelled.emit()
		queue_free()
