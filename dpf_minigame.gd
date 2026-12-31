extends Control

signal completed(misses: int)
signal cancelled()

const DPF_MODEL_PATH := "res://models/dpf_filter.glb"
const CLUTCH_TOOLS_MODEL_PATH := "res://models/clutch_assembly.glb"
const RUST_TEX_PATH := "res://textures/clutch/bolt_rust_albedo.png"
const VP_SIZE := Vector2(676, 414)

# Torque specification (Nm): target ~45 Nm
const TORQUE_MIN := 40.0
const TORQUE_GOLD_MIN := 43.5
const TORQUE_GOLD_MAX := 46.8
const TORQUE_MAX := 49.5
const TORQUE_OVER := 55.0

# Stage 3 Thermal Regen thresholds
const TEMP_MIN := 180.0
const TEMP_MAX := 740.0
const SWEET_LOW := 560.0
const SWEET_HIGH := 660.0
const OVERHEAT_LIMIT := 695.0

# Cross-pattern torque order across all 8 flange bolts:
# 0..3 = Inlet (Bot, Rear, Top, Front)  |  4..7 = Outlet (Bot, Rear, Top, Front)
const BOLT_NAMES := [
	"Inlet Bottom", "Inlet Rear", "Inlet Top", "Inlet Front",
	"Outlet Bottom", "Outlet Rear", "Outlet Top", "Outlet Front",
]
const BOLT_NODE_NAMES := [
	"DPFBolt_L_0", "DPFBolt_L_1", "DPFBolt_L_2", "DPFBolt_L_3",
	"DPFBolt_R_0", "DPFBolt_R_1", "DPFBolt_R_2", "DPFBolt_R_3",
]
const BOLT_CROSS_ORDER := [2, 0, 3, 1, 6, 4, 7, 5] # Top -> Bot -> Front -> Rear per flange

enum ToolType { NONE = -1, SPANNER, IMPACT_DRIVER, TORQUE_WRENCH, WD40, GREASE_GUN }

var part_id: String = "dpf_filter"
var part_display_name: String = "DPF Filter"
var part_cost: float = 0.0
var misses: int = 0
var finished: bool = false
var has_impact_wrench: bool = false
var _mileage: int = 60000
var _source_type: String = "classified"

var _active_tool: int = ToolType.NONE

# 4 realistic stages:
# 0 = Teardown (soak rusty sensor nuts & 8 flange bolts -> unscrew 2 sensor nuts & pull tubes -> unwind 8 bolts)
# 1 = Swap DPF (drag clogged 3D DPF left out -> slide new stainless 3D DPF right into gap)
# 2 = Reassemble (anti-seize grease -> cross-pattern CW torque all 8 bolts to 45 Nm -> push tubes down & tighten sensor nuts)
# 3 = Forced Regen (heat stainless DPF to 560-660 °C to clear soot & verify differential backpressure)
var stage: int = 0
var _s1_substep: int = 0 # 0 = pull old DPF out, 1 = fit new DPF in

# 8 individual 3D flange bolts
var _bolt_removed: Array[bool] = []
var _bolt_unbolt: Array[float] = []
var _bolt_angle: Array[float] = []
var _bolt_rusty: Array[bool] = []
var _bolt_wd40_soak: Array[float] = []
var _bolt_oiled: Array[bool] = []
var _bolt_greased: Array[bool] = []
var _bolt_torqued: Array[bool] = []
var _bolt_torque_status: Array[int] = [] # -1 pending, 1 ok, 2 gold, 0 overtorque
var _torque_step_idx: int = 0
var _torque_val: float = 0.0

# 2 individual 3D differential pressure sensors (0 = Front, 1 = Rear)
# Each sensor has: nut_rusty, nut_soak, nut_oiled, nut_greased, nut_loosen (0..1), nut_angle, nut_done_out, nut_tighten (0..1), pulled_out (0..1), removed, seated, locked
var _sensors: Array[Dictionary] = []

# Active interaction state
var _active_bolt_idx: int = -1
var _active_sensor_nut_idx: int = -1
var _active_sensor_pull_idx: int = -1
var _hover_bolt_idx: int = -1
var _hover_sensor_idx: int = -1
var _has_drag_angle: bool = false
var _last_drag_angle: float = 0.0
var _tool_spin_angle: float = 0.0
var _ratchet_accum: float = 0.0
var _wrong_dir_cd: float = 0.0
var _pull_drag_start_y: float = 0.0
var _pull_val_start: float = 0.0

# Spray & grease tool state
var _spraying_wd40: bool = false
var _greasing_active: bool = false
var _wd40_sfx_cd: float = 0.0
var _grease_sfx_cd: float = 0.0
var _cursor_pos: Vector2 = Vector2(338, 207)

# Stage 1 3D swap & shipping box unpack state
# _s1_substep: 0 = pull old clogged DPF left to scrap, 1 = slice packing tape, 2 = open box flaps, 3 = lift new DPF out of box
var _dragging_dpf: bool = false
var _dpf_drag_start_x: float = 0.0
var _dpf_drag_start_y: float = 0.0
var _dpf_slide_start: float = 0.0
var _dpf_slide_x: float = 0.0
var _dpf_target_x: float = 0.0
var _dpf_lift_y: float = 0.0
var _dpf_target_y: float = 0.0
var _swap_progress: float = 0.0
var _dragging_tape: bool = false
var _tape_cut: float = 0.0
var _tape_sfx_cd: float = 0.0
var _tape_last_x: float = 0.0
var _flap_front_open: bool = false
var _flap_back_open: bool = false
var _flap_front_ang: float = 0.0
var _flap_back_ang: float = 0.0
var _box_y: float = -0.85
var _box_target_y: float = -0.85
var _box_visible: bool = false
var _unpack_lift: float = 0.0
var _unpack_lift_start: float = 0.0

# Stage 1 3D shipping box refs
var _shipping_box: Node3D = null
var _box_flap_front: Node3D = null
var _box_flap_back: Node3D = null
var _box_tape_mesh: MeshInstance3D = null

# Stage 3 Forced thermal regen
var _regen_holding: bool = false
var _exhaust_temp: float = 240.0
var _soot_load: float = 100.0
var _overheat_cooldown: float = 0.0
var _soot_spawn_timer: float = 0.0
var _soot_particles: Array[Dictionary] = []

# 3D scene refs
var _vp_container: SubViewportContainer = null
var _sub_vp: SubViewport = null
var _world_root: Node3D = null
var _cam: Camera3D = null
var _dpf_pivot: Node3D = null
var _dpf_instance: Node3D = null
var _dpf_mats: Array[StandardMaterial3D] = []
var _dpf_glow_light: OmniLight3D = null

var _bolt_nodes: Array[Node3D] = []
var _bolt_base_pos: Array[Vector3] = []
var _bolt_base_quat: Array[Quaternion] = []

var _sensor_nut_nodes: Array[Node3D] = []
var _sensor_nut_base_pos: Array[Vector3] = []
var _sensor_nut_base_quat: Array[Quaternion] = []
var _sensor_cap_nodes: Array[Node3D] = []
var _sensor_cap_base_pos: Array[Vector3] = []
var _sensor_stem_nodes: Array[Node3D] = []
var _sensor_stem_base_pos: Array[Vector3] = []
var _sensor_tube_nodes: Array[Node3D] = []
var _sensor_tube_base_pos: Array[Vector3] = []

# Reused 3D tool assets from clutch_assembly.glb
var _tool_pivot: Node3D = null
var _tool_spanner_3d: Node3D = null
var _tool_impact_3d: Node3D = null
var _tool_torque_3d: Node3D = null
var _tool_wd40_3d: Node3D = null
var _tool_grease_3d: Node3D = null
var _wd40_nozzle_tip: Marker3D = null

# Shared bolt/nut PBR materials (same assets as clutch_minigame.gd)
var _bolt_rusty_mat: StandardMaterial3D = null
var _bolt_oiled_mat: StandardMaterial3D = null
var _bolt_greased_mat: StandardMaterial3D = null
var _bolt_clean_mat: StandardMaterial3D = null
var _bolt_gold_mat: StandardMaterial3D = null
var _bolt_torqued_mat: StandardMaterial3D = null
var _bolt_over_mat: StandardMaterial3D = null
var _nut_brass_mat: StandardMaterial3D = null

# Camera orbit state
var _yaw: float = 0.22
var _pitch: float = -0.26
var _cam_dist: float = 1.06
var _target_yaw: float = 0.22
var _target_pitch: float = -0.26
var _cam_target_dist: float = 1.06
var _target_look: Vector3 = Vector3(0.0, 0.04, 0.0)
var _cur_look: Vector3 = Vector3(0.0, 0.04, 0.0)
var _dragging_view: bool = false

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
var _regen_bar_row: VBoxContainer = null
var _temp_bar: Control = null
var _temp_label: Label = null
var _soot_label: Label = null
var _pressure_label: Label = null
var _regen_btn: Button = null
var _stepper_labels: Array[Label] = []
var _subtitle_label: Label = null
var _feedback_label: Label = null
var _tool_row: HBoxContainer = null
var _cam_row: HBoxContainer = null
var _cam_btn_inlet: Button = null
var _cam_btn_full: Button = null
var _cam_btn_top: Button = null
var _cam_btn_outlet: Button = null
var _spanner_btn: Button = null
var _wd40_btn: Button = null
var _grease_btn: Button = null
var _impact_btn: Button = null
var _torque_btn: Button = null
var _cancel_btn: Button = null

func setup(p_name: String, _p_tool: String, p_cost: float, p_options: Dictionary = {}) -> void:
	part_id = p_name
	part_display_name = "DPF Filter" if p_name == "dpf_filter" else p_name.replace("_", " ").capitalize()
	part_cost = p_cost
	_mileage = int(p_options.get("mileage", 60000))
	_source_type = str(p_options.get("source_type", "classified"))

func _ready() -> void:
	has_impact_wrench = Global.has_upgrade("impact_wrench")
	_active_tool = ToolType.IMPACT_DRIVER if has_impact_wrench else ToolType.NONE

	_init_state()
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
	panel.custom_minimum_size = Vector2(736, 668)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.09, 0.11, 0.15, 0.98)
	psb.border_color = Color(0.92, 0.62, 0.24, 0.92)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", psb)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	margin.add_child(vbox)

	# Title
	var title := Label.new()
	title.text = "🔥 Replace %s — Full 3D Exhaust Service" % part_display_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36))
	vbox.add_child(title)

	# Stepper
	var step_row := HBoxContainer.new()
	step_row.alignment = BoxContainer.ALIGNMENT_CENTER
	step_row.add_theme_constant_override("separation", 8)
	for step_name in ["1. Teardown (8 Bolts)", "2. Swap DPF Can", "3. Torque & Re-Fit", "4. Forced Regen"]:
		var lbl := Label.new()
		lbl.text = step_name
		lbl.custom_minimum_size = Vector2(158, 20)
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

	# Transparent HUD Overlay for projected 3D bolt/sensor rings, cues & particles
	_hud_overlay = Control.new()
	_hud_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_overlay.draw.connect(_draw_hud_overlay)
	_vp_container.add_child(_hud_overlay)

	# Camera Quick-Focus Pills (effortless access to Inlet, Rear, Top Sensors & Outlet)
	_cam_row = HBoxContainer.new()
	_cam_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cam_row.add_theme_constant_override("separation", 8)
	vbox.add_child(_cam_row)
	var cam_hint := Label.new()
	cam_hint.text = "View:"
	cam_hint.add_theme_font_size_override("font_size", 12)
	cam_hint.add_theme_color_override("font_color", Color(0.62, 0.70, 0.80))
	_cam_row.add_child(cam_hint)
	for preset in [
		{"id": "inlet", "label": "◀ Inlet Flange", "yaw": 1.08, "pitch": -0.18, "dist": 0.58, "look": Vector3(-0.31, 0.0, 0.0)},
		{"id": "full", "label": "Full DPF", "yaw": 0.22, "pitch": -0.26, "dist": 1.06, "look": Vector3(0.0, 0.04, 0.0)},
		{"id": "top", "label": "▲ Top Sensors", "yaw": 0.14, "pitch": -0.60, "dist": 0.62, "look": Vector3(0.0, 0.14, 0.0)},
		{"id": "outlet", "label": "Outlet Flange ▶", "yaw": -1.08, "pitch": -0.18, "dist": 0.58, "look": Vector3(0.31, 0.0, 0.0)},
	]:
		var cb := Button.new()
		cb.text = str(preset["label"])
		cb.custom_minimum_size = Vector2(108, 24)
		cb.add_theme_font_size_override("font_size", 12)
		cb.focus_mode = Control.FOCUS_NONE
		cb.pressed.connect(_set_camera_preset.bind(float(preset["yaw"]), float(preset["pitch"]), float(preset["dist"]), preset["look"] as Vector3))
		_cam_row.add_child(cb)
		match str(preset["id"]):
			"inlet": _cam_btn_inlet = cb
			"full": _cam_btn_full = cb
			"top": _cam_btn_top = cb
			"outlet": _cam_btn_outlet = cb

	# Dedicated Torque Bar (Stage 2)
	_torque_bar = Control.new()
	_torque_bar.custom_minimum_size = Vector2(620, 26)
	_torque_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_torque_bar.visible = false
	_torque_bar.draw.connect(_draw_torque_bar)
	vbox.add_child(_torque_bar)

	# Dedicated Regen Controls (Stage 3)
	_regen_bar_row = VBoxContainer.new()
	_regen_bar_row.add_theme_constant_override("separation", 6)
	_regen_bar_row.visible = false
	vbox.add_child(_regen_bar_row)
	_build_regen_ui()

	# Tool selector bar (matching clutch_minigame.gd)
	_tool_row = HBoxContainer.new()
	_tool_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_tool_row.add_theme_constant_override("separation", 10)
	vbox.add_child(_tool_row)

	_spanner_btn = Button.new()
	_spanner_btn.text = "🔧 Spanner"
	_spanner_btn.custom_minimum_size = Vector2(124, 30)
	_spanner_btn.focus_mode = Control.FOCUS_NONE
	_spanner_btn.pressed.connect(_select_tool.bind(ToolType.SPANNER))
	_tool_row.add_child(_spanner_btn)

	_wd40_btn = Button.new()
	_wd40_btn.text = "🧴 WD-40 Spray"
	_wd40_btn.custom_minimum_size = Vector2(134, 30)
	_wd40_btn.focus_mode = Control.FOCUS_NONE
	_wd40_btn.pressed.connect(_select_tool.bind(ToolType.WD40))
	_tool_row.add_child(_wd40_btn)

	_grease_btn = Button.new()
	_grease_btn.text = "🧈 Grease Gun"
	_grease_btn.custom_minimum_size = Vector2(130, 30)
	_grease_btn.focus_mode = Control.FOCUS_NONE
	_grease_btn.pressed.connect(_select_tool.bind(ToolType.GREASE_GUN))
	_tool_row.add_child(_grease_btn)

	_impact_btn = Button.new()
	_impact_btn.text = "⚡ Impact" if has_impact_wrench else "🔒 Impact"
	_impact_btn.custom_minimum_size = Vector2(110, 30)
	_impact_btn.focus_mode = Control.FOCUS_NONE
	_impact_btn.disabled = not has_impact_wrench
	_impact_btn.pressed.connect(_select_tool.bind(ToolType.IMPACT_DRIVER))
	_tool_row.add_child(_impact_btn)

	_torque_btn = Button.new()
	_torque_btn.text = "📏 Torque"
	_torque_btn.custom_minimum_size = Vector2(112, 30)
	_torque_btn.focus_mode = Control.FOCUS_NONE
	_torque_btn.pressed.connect(_select_tool.bind(ToolType.TORQUE_WRENCH))
	_tool_row.add_child(_torque_btn)

	_feedback_label = Label.new()
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_feedback_label.add_theme_font_size_override("font_size", 13)
	_feedback_label.add_theme_color_override("font_color", Color(0.72, 0.84, 0.96))
	vbox.add_child(_feedback_label)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(footer)

	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancel"
	_cancel_btn.custom_minimum_size = Vector2(120, 28)
	_cancel_btn.focus_mode = Control.FOCUS_NONE
	_cancel_btn.pressed.connect(_on_cancel_pressed)
	footer.add_child(_cancel_btn)

	_sync_3d_scene()
	_update_tool_buttons()
	_update_stage_ui()
	if _has_any_rust():
		_set_feedback("Seized exhaust hardware! Grab 🧴 WD-40 Spray to soak rusty bolts & sensor nuts first.", Color(0.98, 0.72, 0.34))
	else:
		_set_feedback("Unscrew both DP sensor flare nuts & unwind all 8 flange bolts CCW (↺)! Use View buttons to reach both flanges.", Color(0.72, 0.86, 0.98))

func _init_state() -> void:
	var rust_chance := clampf(float(_mileage) / 135000.0, 0.35, 0.85)
	if _source_type in ["barn_find", "salvage_auction"]:
		rust_chance = 0.90

	_bolt_removed.resize(8)
	_bolt_unbolt.resize(8)
	_bolt_angle.resize(8)
	_bolt_rusty.resize(8)
	_bolt_wd40_soak.resize(8)
	_bolt_oiled.resize(8)
	_bolt_greased.resize(8)
	_bolt_torqued.resize(8)
	_bolt_torque_status.resize(8)

	var any_rust := false
	for i in range(8):
		_bolt_removed[i] = false
		_bolt_unbolt[i] = 0.0
		_bolt_angle[i] = randf_range(0.0, TAU)
		_bolt_rusty[i] = (not has_impact_wrench) and (randf() < rust_chance)
		_bolt_wd40_soak[i] = 0.0
		_bolt_oiled[i] = false
		_bolt_greased[i] = false
		_bolt_torqued[i] = false
		_bolt_torque_status[i] = -1
		if _bolt_rusty[i]:
			any_rust = true
	if not any_rust and not has_impact_wrench:
		_bolt_rusty[randi() % 8] = true

	_sensors = []
	for s_name in ["Front DP Sensor", "Rear DP Sensor"]:
		var n_rusty := (not has_impact_wrench) and (randf() < rust_chance * 0.85)
		_sensors.append({
			"name": s_name,
			"nut_rusty": n_rusty,
			"nut_soak": 0.0,
			"nut_oiled": false,
			"nut_greased": false,
			"nut_loosen": 0.0,   # 0 = tight on bung, 1 = unthreaded
			"nut_tighten": 0.0,  # Stage 2: 0 = loose, 1 = torqued down
			"nut_angle": randf_range(0.0, TAU),
			"nut_unscrewed": false,
			"pull_offset": 0.0,  # 0 = seated on bung, 1 = lifted clear
			"removed": false,
			"seated": false,
			"nut_locked": false,
		})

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

	_bolt_greased_mat = StandardMaterial3D.new()
	_bolt_greased_mat.albedo_color = Color(0.76, 0.48, 0.20)
	_bolt_greased_mat.metallic = 0.72
	_bolt_greased_mat.roughness = 0.26

	_bolt_clean_mat = StandardMaterial3D.new()
	_bolt_clean_mat.albedo_color = Color(0.64, 0.68, 0.74)
	_bolt_clean_mat.metallic = 0.86
	_bolt_clean_mat.roughness = 0.28

	_bolt_torqued_mat = StandardMaterial3D.new()
	_bolt_torqued_mat.albedo_color = Color(0.34, 0.82, 0.46)
	_bolt_torqued_mat.metallic = 0.72
	_bolt_torqued_mat.roughness = 0.26

	_bolt_gold_mat = StandardMaterial3D.new()
	_bolt_gold_mat.albedo_color = Color(0.95, 0.80, 0.24)
	_bolt_gold_mat.metallic = 0.82
	_bolt_gold_mat.roughness = 0.22

	_bolt_over_mat = StandardMaterial3D.new()
	_bolt_over_mat.albedo_color = Color(0.88, 0.24, 0.20)
	_bolt_over_mat.metallic = 0.45
	_bolt_over_mat.roughness = 0.42

	_nut_brass_mat = StandardMaterial3D.new()
	_nut_brass_mat.albedo_color = Color(0.78, 0.60, 0.22)
	_nut_brass_mat.metallic = 0.84
	_nut_brass_mat.roughness = 0.26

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

# ===========================================================================
# 3D SCENE CONSTRUCTION (REUSING CLUTCH ASSEMBLY TOOLS + DPF MODEL)
# ===========================================================================

func _build_3d_scene() -> void:
	_sub_vp = SubViewport.new()
	_sub_vp.own_world_3d = true
	_sub_vp.size = Vector2i(int(VP_SIZE.x), int(VP_SIZE.y))
	_sub_vp.msaa_3d = Viewport.MSAA_4X
	_vp_container.add_child(_sub_vp)

	_world_root = Node3D.new()
	_sub_vp.add_child(_world_root)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.08, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.46, 0.56)
	env.ambient_light_energy = 0.72
	env.glow_enabled = true
	env.glow_intensity = 0.62
	env.glow_bloom = 0.22
	var we := WorldEnvironment.new()
	we.environment = env
	_world_root.add_child(we)

	_cam = Camera3D.new()
	_cam.fov = 34.0
	_world_root.add_child(_cam)
	_update_camera_transform()

	var key := DirectionalLight3D.new()
	key.light_energy = 1.75
	key.light_color = Color(1.0, 0.96, 0.90)
	key.rotation_degrees = Vector3(-36.0, 28.0, 0.0)
	_world_root.add_child(key)

	var fill := OmniLight3D.new()
	fill.position = Vector3(-0.75, 0.48, 0.55)
	fill.omni_range = 4.2
	fill.light_energy = 1.15
	fill.light_color = Color(0.55, 0.78, 1.0)
	_world_root.add_child(fill)

	var back_fill := OmniLight3D.new()
	back_fill.position = Vector3(0.65, 0.35, -0.75)
	back_fill.omni_range = 4.0
	back_fill.light_energy = 0.95
	back_fill.light_color = Color(0.70, 0.82, 1.0)
	_world_root.add_child(back_fill)

	_dpf_glow_light = OmniLight3D.new()
	_dpf_glow_light.position = Vector3(0.0, 0.08, 0.28)
	_dpf_glow_light.omni_range = 2.2
	_dpf_glow_light.light_energy = 0.0
	_dpf_glow_light.light_color = Color(1.0, 0.42, 0.12)
	_world_root.add_child(_dpf_glow_light)

	_dpf_pivot = Node3D.new()
	_world_root.add_child(_dpf_pivot)

	# Load DPF filter model
	if ResourceLoader.exists(DPF_MODEL_PATH):
		var res := load(DPF_MODEL_PATH) as PackedScene
		if res:
			_dpf_instance = res.instantiate() as Node3D
			_dpf_pivot.add_child(_dpf_instance)
			_clone_dpf_materials(_dpf_instance)
			_cache_dpf_parts(_dpf_instance)
			_apply_dpf_visual_state(true, 0.0)
	else:
		push_warning("Missing DPF model: " + DPF_MODEL_PATH)

	# Reuse exact 3D tool meshes from clutch_assembly.glb
	_tool_pivot = Node3D.new()
	_dpf_pivot.add_child(_tool_pivot)
	_load_reused_tools()

	# Build 3D corrugated cardboard shipping box for unpacking the new DPF in Stage 1
	_build_shipping_box()

func _make_cardboard_texture() -> Texture2D:
	var w := 128
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var rib := sin(float(y) * 0.65) * 0.045
		for x in range(w):
			var speck := randf_range(-0.025, 0.025)
			var c := Color(
				clampf(0.62 + rib + speck, 0.0, 1.0),
				clampf(0.46 + rib * 0.8 + speck, 0.0, 1.0),
				clampf(0.28 + rib * 0.6 + speck, 0.0, 1.0),
				1.0
			)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _make_shipping_label_texture() -> Texture2D:
	var w := 256
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.95, 0.94, 0.90, 1.0))
	# Red fragile banner along top
	for y in range(8, 34):
		for x in range(8, w - 8):
			img.set_pixel(x, y, Color(0.84, 0.18, 0.14, 1.0))
	# Dark border
	for x in range(w):
		for t in range(4):
			img.set_pixel(x, t, Color(0.18, 0.16, 0.15, 1.0))
			img.set_pixel(x, h - 1 - t, Color(0.18, 0.16, 0.15, 1.0))
	for y in range(h):
		for t in range(4):
			img.set_pixel(t, y, Color(0.18, 0.16, 0.15, 1.0))
			img.set_pixel(w - 1 - t, y, Color(0.18, 0.16, 0.15, 1.0))
	# Address-line placeholders
	for row_y in [48, 60, 72]:
		var line_w := 160 if row_y == 48 else (128 if row_y == 60 else 182)
		for y in range(row_y, row_y + 5):
			for x in range(18, 18 + line_w):
				img.set_pixel(x, y, Color(0.22, 0.24, 0.28, 1.0))
	# Barcode stripes along bottom
	var bx := 18
	while bx < w - 20:
		var bw := 2 if (bx % 5 == 0) else 4
		for y in range(86, 114):
			for dx in range(bw):
				if bx + dx < w - 20:
					img.set_pixel(bx + dx, y, Color(0.10, 0.10, 0.12, 1.0))
		bx += bw + (3 if (bx % 7 == 0) else 5)
	return ImageTexture.create_from_image(img)

func _add_box_panel(parent: Node3D, p_size: Vector3, p_pos: Vector3, p_mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = p_size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = p_mat
	mi.position = p_pos
	parent.add_child(mi)
	return mi

func _build_shipping_box() -> void:
	_shipping_box = Node3D.new()
	_shipping_box.name = "ShippingBox"
	_shipping_box.visible = false
	_shipping_box.position = Vector3(0.0, _box_y, 0.0)
	_world_root.add_child(_shipping_box)

	var card_mat := StandardMaterial3D.new()
	card_mat.albedo_texture = _make_cardboard_texture()
	card_mat.roughness = 0.88
	card_mat.metallic = 0.0

	var inner_card_mat := card_mat.duplicate() as StandardMaterial3D
	inner_card_mat.albedo_color = Color(0.76, 0.66, 0.56)

	var foam_mat := StandardMaterial3D.new()
	foam_mat.albedo_color = Color(0.12, 0.13, 0.15)
	foam_mat.roughness = 0.96

	var tape_mat := StandardMaterial3D.new()
	tape_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tape_mat.albedo_color = Color(0.78, 0.62, 0.34, 0.82)
	tape_mat.roughness = 0.28
	tape_mat.metallic = 0.05

	var bw := 0.86
	var bd := 0.36
	var bh := 0.37
	var wt := 0.016
	var floor_y := -0.14
	var top_y := floor_y + bh # +0.23 (clears DPFDiffSensor at y = +0.205)
	var mid_y := floor_y + bh * 0.5

	# Hollow cardboard box walls
	_add_box_panel(_shipping_box, Vector3(bw, wt, bd), Vector3(0.0, floor_y, 0.0), card_mat)
	_add_box_panel(_shipping_box, Vector3(bw, bh, wt), Vector3(0.0, mid_y, bd * 0.5), card_mat) # front
	_add_box_panel(_shipping_box, Vector3(bw, bh, wt), Vector3(0.0, mid_y, -bd * 0.5), card_mat) # back
	_add_box_panel(_shipping_box, Vector3(wt, bh, bd), Vector3(-bw * 0.5, mid_y, 0.0), card_mat) # left
	_add_box_panel(_shipping_box, Vector3(wt, bh, bd), Vector3(bw * 0.5, mid_y, 0.0), card_mat) # right

	# Dark protective foam liner & two cradles inside box
	_add_box_panel(_shipping_box, Vector3(bw - 0.04, 0.036, bd - 0.04), Vector3(0.0, floor_y + 0.025, 0.0), foam_mat)
	_add_box_panel(_shipping_box, Vector3(0.09, 0.11, bd - 0.05), Vector3(-0.26, floor_y + 0.075, 0.0), foam_mat)
	_add_box_panel(_shipping_box, Vector3(0.09, 0.11, bd - 0.05), Vector3(0.26, floor_y + 0.075, 0.0), foam_mat)

	# Shipping label decal on front face
	var label_mat := StandardMaterial3D.new()
	label_mat.albedo_texture = _make_shipping_label_texture()
	label_mat.roughness = 0.65
	_add_box_panel(_shipping_box, Vector3(0.26, 0.13, 0.004), Vector3(0.0, mid_y + 0.01, bd * 0.5 + wt * 0.5 + 0.002), label_mat)

	# Small side inner flaps (tucked slightly outward)
	var side_l := _add_box_panel(_shipping_box, Vector3(0.14, wt * 0.7, bd - 0.03), Vector3(-bw * 0.5 + 0.065, top_y - 0.008, 0.0), inner_card_mat)
	side_l.rotation.z = deg_to_rad(-8.0)
	var side_r := _add_box_panel(_shipping_box, Vector3(0.14, wt * 0.7, bd - 0.03), Vector3(bw * 0.5 - 0.065, top_y - 0.008, 0.0), inner_card_mat)
	side_r.rotation.z = deg_to_rad(8.0)

	# Hinged front top flap (pivots at front rim z = +bd/2)
	_box_flap_front = Node3D.new()
	_box_flap_front.position = Vector3(0.0, top_y, bd * 0.5)
	_shipping_box.add_child(_box_flap_front)
	_add_box_panel(_box_flap_front, Vector3(bw, wt * 0.85, bd * 0.50), Vector3(0.0, 0.006, -bd * 0.25), card_mat)

	# Hinged back top flap (pivots at back rim z = -bd/2)
	_box_flap_back = Node3D.new()
	_box_flap_back.position = Vector3(0.0, top_y, -bd * 0.5)
	_shipping_box.add_child(_box_flap_back)
	_add_box_panel(_box_flap_back, Vector3(bw, wt * 0.85, bd * 0.50), Vector3(0.0, 0.006, bd * 0.25), card_mat)

	# Glossy packing tape strip sealing the top center seam
	_box_tape_mesh = _add_box_panel(_shipping_box, Vector3(bw + 0.03, 0.006, 0.068), Vector3(0.0, top_y + 0.015, 0.0), tape_mat)

func _load_reused_tools() -> void:
	if not ResourceLoader.exists(CLUTCH_TOOLS_MODEL_PATH):
		push_warning("Missing clutch assembly model for 3D tools: " + CLUTCH_TOOLS_MODEL_PATH)
		return
	var res := load(CLUTCH_TOOLS_MODEL_PATH) as PackedScene
	if not res:
		return
	var clutch_inst := res.instantiate() as Node3D
	var tool_names := ["Tool_Spanner", "Tool_ImpactDriver", "Tool_TorqueWrench", "Tool_WD40", "Tool_GreaseGun"]
	for tname in tool_names:
		var node := clutch_inst.get_node_or_null(tname) as Node3D
		if not node:
			continue
		clutch_inst.remove_child(node)
		node.owner = null
		node.visible = false
		node.position = Vector3.ZERO
		node.rotation = Vector3.ZERO
		match tname:
			"Tool_Spanner":
				_tool_spanner_3d = node
				_tool_pivot.add_child(node)
			"Tool_ImpactDriver":
				_tool_impact_3d = node
				_tool_pivot.add_child(node)
			"Tool_TorqueWrench":
				_tool_torque_3d = node
				_tool_pivot.add_child(node)
			"Tool_GreaseGun":
				_tool_grease_3d = node
				_tool_pivot.add_child(node)
			"Tool_WD40":
				_tool_wd40_3d = node
				_wd40_nozzle_tip = Marker3D.new()
				# Exact verified straw tip from clutch_assembly.glb: local +Z = cap UP, local +Y = red straw forward
				_wd40_nozzle_tip.position = Vector3(0.0, 0.1305, 0.104)
				_tool_wd40_3d.add_child(_wd40_nozzle_tip)
				# WD-40 follows cursor in camera space so spraying works from any orbit angle!
				_world_root.add_child(_tool_wd40_3d)
	clutch_inst.queue_free()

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

func _cache_dpf_parts(inst: Node3D) -> void:
	_bolt_nodes.clear()
	_bolt_base_pos.clear()
	_bolt_base_quat.clear()
	for bname in BOLT_NODE_NAMES:
		var b := inst.find_child(bname, true, false) as Node3D
		if b == null:
			push_warning("DPF missing bolt node: " + bname)
		_bolt_nodes.append(b)
		_bolt_base_pos.append(b.position if b else Vector3.ZERO)
		_bolt_base_quat.append(b.quaternion if b else Quaternion.IDENTITY)

	_sensor_nut_nodes.clear()
	_sensor_nut_base_pos.clear()
	_sensor_nut_base_quat.clear()
	_sensor_cap_nodes.clear()
	_sensor_cap_base_pos.clear()
	_sensor_stem_nodes.clear()
	_sensor_stem_base_pos.clear()
	_sensor_tube_nodes.clear()
	_sensor_tube_base_pos.clear()
	for suffix in ["F", "R"]:
		var nut := inst.find_child("DPFSensorNut_" + suffix, true, false) as Node3D
		var cap := inst.find_child("DPFSensorCap_" + suffix, true, false) as Node3D
		var stem := inst.find_child("DPFSensorStem_" + suffix, true, false) as Node3D
		var tube := inst.find_child("DPFPressureTube_" + suffix, true, false) as Node3D
		if nut == null or cap == null or stem == null or tube == null:
			push_warning("DPF missing sensor node(s) for suffix: " + suffix)
		_sensor_nut_nodes.append(nut)
		_sensor_nut_base_pos.append(nut.position if nut else Vector3.ZERO)
		_sensor_nut_base_quat.append(nut.quaternion if nut else Quaternion.IDENTITY)
		_sensor_cap_nodes.append(cap)
		_sensor_cap_base_pos.append(cap.position if cap else Vector3.ZERO)
		_sensor_stem_nodes.append(stem)
		_sensor_stem_base_pos.append(stem.position if stem else Vector3.ZERO)
		_sensor_tube_nodes.append(tube)
		_sensor_tube_base_pos.append(tube.position if tube else Vector3.ZERO)

func _apply_dpf_visual_state(is_sooty: bool, heat_t: float) -> void:
	var h := clampf(heat_t, 0.0, 1.0)
	for mat in _dpf_mats:
		var base_col: Color = mat.get_meta("base_albedo", Color(0.6, 0.6, 0.58))
		var base_r: float = float(mat.get_meta("base_roughness", 0.4))
		var m_name := str(mat.get_meta("mesh_name", ""))
		var is_bolt_or_nut := ("DPFBolt" in m_name) or ("DPFSensorNut" in m_name)
		if is_bolt_or_nut:
			continue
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
			mat.emission_energy_multiplier = h * 2.2
		else:
			mat.emission_enabled = false
			mat.emission_energy_multiplier = 0.0

	if is_instance_valid(_dpf_glow_light):
		_dpf_glow_light.light_energy = h * 2.3
		_dpf_glow_light.light_color = Color(1.0, 0.34, 0.08).lerp(Color(1.0, 0.66, 0.22), h)

func _update_camera_transform() -> void:
	if not is_instance_valid(_cam):
		return
	var offset := Vector3(
		sin(_yaw) * cos(_pitch),
		-sin(_pitch),
		cos(_yaw) * cos(_pitch)
	) * _cam_dist
	_cam.look_at_from_position(_cur_look + offset, _cur_look, Vector3.UP)

func _set_camera_preset(yaw: float, pitch: float, dist: float, look: Vector3) -> void:
	_target_yaw = yaw
	_target_pitch = pitch
	_cam_target_dist = dist
	_target_look = look
	Global.play_sound("plug_clip", 0.04, 1.25)

# ===========================================================================
# 3D PROJECTION & STATE SYNC
# ===========================================================================

func _node_screen_pos(node: Node3D) -> Vector2:
	if not is_instance_valid(node) or not is_instance_valid(_cam):
		return VP_SIZE * 0.5
	if _cam.is_position_behind(node.global_position):
		return Vector2(-999, -999)
	return _cam.unproject_position(node.global_position)

func _bolt_screen_pos(idx: int) -> Vector2:
	if idx >= 0 and idx < _bolt_nodes.size() and is_instance_valid(_bolt_nodes[idx]):
		return _node_screen_pos(_bolt_nodes[idx])
	return Vector2(-999, -999)

func _sensor_nut_screen_pos(idx: int) -> Vector2:
	if idx >= 0 and idx < _sensor_nut_nodes.size() and is_instance_valid(_sensor_nut_nodes[idx]):
		return _node_screen_pos(_sensor_nut_nodes[idx])
	return Vector2(-999, -999)

func _sensor_cap_screen_pos(idx: int) -> Vector2:
	if idx >= 0 and idx < _sensor_cap_nodes.size() and is_instance_valid(_sensor_cap_nodes[idx]):
		return _node_screen_pos(_sensor_cap_nodes[idx])
	return Vector2(-999, -999)

func _wd40_nozzle_screen_pos() -> Vector2:
	if is_instance_valid(_wd40_nozzle_tip):
		return _node_screen_pos(_wd40_nozzle_tip)
	return _cursor_pos

func _cursor_world_pos(dist_from_cam: float) -> Vector3:
	if not is_instance_valid(_cam):
		return Vector3.ZERO
	return _cam.project_position(_cursor_pos, dist_from_cam)

func _apply_bolt_material(idx: int) -> void:
	if idx < 0 or idx >= _bolt_nodes.size():
		return
	var b := _bolt_nodes[idx]
	if not (b is MeshInstance3D):
		return
	var mi := b as MeshInstance3D
	if stage == 0 and _bolt_rusty[idx]:
		mi.set_surface_override_material(0, _bolt_rusty_mat)
	elif stage == 2 and _bolt_torqued[idx]:
		var st := _bolt_torque_status[idx]
		if st == 2:
			mi.set_surface_override_material(0, _bolt_gold_mat)
		elif st == 1:
			mi.set_surface_override_material(0, _bolt_torqued_mat)
		else:
			mi.set_surface_override_material(0, _bolt_over_mat)
	elif _bolt_greased[idx]:
		mi.set_surface_override_material(0, _bolt_greased_mat)
	elif _bolt_oiled[idx]:
		mi.set_surface_override_material(0, _bolt_oiled_mat)
	else:
		mi.set_surface_override_material(0, _bolt_clean_mat)

func _apply_sensor_nut_material(idx: int) -> void:
	if idx < 0 or idx >= _sensor_nut_nodes.size():
		return
	var n := _sensor_nut_nodes[idx]
	if not (n is MeshInstance3D):
		return
	var mi := n as MeshInstance3D
	var sd: Dictionary = _sensors[idx]
	if stage == 0 and bool(sd["nut_rusty"]):
		mi.set_surface_override_material(0, _bolt_rusty_mat)
	elif bool(sd["nut_greased"]):
		mi.set_surface_override_material(0, _bolt_greased_mat)
	elif bool(sd["nut_oiled"]):
		mi.set_surface_override_material(0, _bolt_oiled_mat)
	else:
		mi.set_surface_override_material(0, _nut_brass_mat)

func _sync_3d_scene() -> void:
	if not is_instance_valid(_dpf_pivot):
		return

	# Sync 8 flange bolts
	for i in range(_bolt_nodes.size()):
		var b := _bolt_nodes[i]
		if not is_instance_valid(b):
			continue
		var side_dir := -1.0 if i < 4 else 1.0
		if stage == 0:
			b.visible = not _bolt_removed[i]
			b.position = _bolt_base_pos[i] + Vector3(side_dir * _bolt_unbolt[i] * 0.055, 0.0, 0.0)
			b.quaternion = Quaternion(Vector3.RIGHT, _bolt_angle[i]) * _bolt_base_quat[i]
		elif stage == 1:
			b.visible = false
		elif stage == 2:
			b.visible = true
			var back_out := 0.028 * (1.0 - clampf(_get_bolt_tighten_frac(i), 0.0, 1.0))
			b.position = _bolt_base_pos[i] + Vector3(side_dir * back_out, 0.0, 0.0)
			b.quaternion = Quaternion(Vector3.RIGHT, _bolt_angle[i]) * _bolt_base_quat[i]
		else:
			b.visible = true
			b.position = _bolt_base_pos[i]
			b.quaternion = _bolt_base_quat[i]
		_apply_bolt_material(i)

	# Sync 2 sensor assemblies (flare nut + cap + stem + pressure tube)
	for i in range(_sensors.size()):
		var sd: Dictionary = _sensors[i]
		var nut := _sensor_nut_nodes[i] if i < _sensor_nut_nodes.size() else null
		var cap := _sensor_cap_nodes[i] if i < _sensor_cap_nodes.size() else null
		var stem := _sensor_stem_nodes[i] if i < _sensor_stem_nodes.size() else null
		var tube := _sensor_tube_nodes[i] if i < _sensor_tube_nodes.size() else null

		var show_sensor := true
		var lift := 0.0
		var nut_lift := 0.0
		if stage == 0:
			show_sensor = not bool(sd["removed"])
			lift = float(sd["pull_offset"]) * 0.095
			nut_lift = float(sd["nut_loosen"]) * 0.022
		elif stage == 1:
			show_sensor = false
		elif stage == 2:
			show_sensor = _all_true(_bolt_torqued)
			lift = (1.0 - float(sd["pull_offset"])) * 0.085
			nut_lift = (1.0 - float(sd["nut_tighten"])) * 0.020
			if not bool(sd["seated"]):
				nut_lift = 0.020

		if is_instance_valid(nut):
			nut.visible = show_sensor
			nut.position = _sensor_nut_base_pos[i] + Vector3(0.0, maxf(nut_lift, lift * 0.72), 0.0)
			nut.quaternion = Quaternion(Vector3.UP, float(sd["nut_angle"])) * _sensor_nut_base_quat[i]
			_apply_sensor_nut_material(i)
		if is_instance_valid(cap):
			cap.visible = show_sensor
			cap.position = _sensor_cap_base_pos[i] + Vector3(0.0, lift, 0.0)
		if is_instance_valid(stem):
			stem.visible = show_sensor
			stem.position = _sensor_stem_base_pos[i] + Vector3(0.0, lift, 0.0)
		if is_instance_valid(tube):
			tube.visible = show_sensor
			tube.position = _sensor_tube_base_pos[i] + Vector3(0.0, lift, 0.0)

	# Sync reused 3D tools from clutch_assembly.glb
	var show_wd40 := (stage == 0 and _active_tool == ToolType.WD40)
	if is_instance_valid(_tool_wd40_3d):
		_tool_wd40_3d.visible = show_wd40
		if show_wd40 and is_instance_valid(_cam):
			var aim_dist := clampf(_cam_dist * 0.56, 0.30, 0.62)
			var target := _cursor_world_pos(aim_dist)
			var cam_right := _cam.global_transform.basis.x
			var cam_up := _cam.global_transform.basis.y
			var cam_forward := -_cam.global_transform.basis.z
			# Pure right-handed rotation keeping WD-40 straight upright:
			# local +X = right, local +Y (red straw) = forward toward target, local +Z (red cap) = straight UP
			var upright_basis := Basis(cam_right, cam_forward, cam_up)
			var spray_tilt := 0.14 if _spraying_wd40 else 0.0
			var basis_target := upright_basis * Basis(Vector3.RIGHT, -spray_tilt)
			var tip_world_offset := basis_target * Vector3(0.0, 0.1305, 0.104)
			var can_pos := target - tip_world_offset - cam_forward * 0.032
			_tool_wd40_3d.global_position = _tool_wd40_3d.global_position.lerp(can_pos, 0.34)
			_tool_wd40_3d.global_basis = _tool_wd40_3d.global_basis.slerp(basis_target, 0.32)

	var attached_tool: Node3D = null
	var wrench_stage := (stage == 0 or stage == 2)
	var spanner_latched := (_active_bolt_idx != -1) or (_active_sensor_nut_idx != -1)
	if is_instance_valid(_tool_spanner_3d):
		_tool_spanner_3d.visible = wrench_stage and _active_tool == ToolType.SPANNER
		if _tool_spanner_3d.visible:
			if spanner_latched:
				attached_tool = _tool_spanner_3d
			else:
				var s_target := _cursor_world_pos(clampf(_cam_dist * 0.56, 0.30, 0.62))
				_tool_pivot.global_position = _tool_pivot.global_position.lerp(s_target, 0.30)
				_tool_pivot.global_basis = _tool_pivot.global_basis.slerp(_cam.global_transform.basis * Basis(Vector3.RIGHT, PI * 0.35), 0.25)
				_tool_spanner_3d.position = Vector3.ZERO
				_tool_spanner_3d.rotation = Vector3(0.0, -0.35, 0.0)
	if is_instance_valid(_tool_impact_3d):
		_tool_impact_3d.visible = (stage == 0 and _active_tool == ToolType.IMPACT_DRIVER and ((_active_bolt_idx != -1) or (_active_sensor_nut_idx != -1)))
		if _tool_impact_3d.visible:
			attached_tool = _tool_impact_3d
	if is_instance_valid(_tool_torque_3d):
		_tool_torque_3d.visible = (stage == 2 and _active_tool == ToolType.TORQUE_WRENCH)
		if _tool_torque_3d.visible:
			if _active_bolt_idx != -1:
				attached_tool = _tool_torque_3d
			else:
				var t_target := _cursor_world_pos(clampf(_cam_dist * 0.58, 0.32, 0.64))
				_tool_pivot.global_position = _tool_pivot.global_position.lerp(t_target, 0.28)
				_tool_pivot.global_basis = _tool_pivot.global_basis.slerp(_cam.global_transform.basis * Basis(Vector3.RIGHT, PI * 0.35), 0.25)
				_tool_torque_3d.position = Vector3.ZERO
				_tool_torque_3d.rotation = Vector3(0.0, -0.35, 0.0)
	if is_instance_valid(_tool_grease_3d):
		var show_grease := wrench_stage and _active_tool == ToolType.GREASE_GUN
		_tool_grease_3d.visible = show_grease
		if show_grease:
			var g_dist := clampf(_cam_dist * 0.56, 0.30, 0.62)
			var g_target := _cursor_world_pos(g_dist)
			_tool_grease_3d.global_position = _tool_grease_3d.global_position.lerp(g_target + Vector3(0.02, -0.04, 0.04), 0.28)
			_tool_grease_3d.rotation = Vector3(-0.42 if _greasing_active else -0.25, 0.35, 0.18)

	# Snap tool_pivot precisely to the active 3D bolt head or sensor flare nut!
	if attached_tool and is_instance_valid(_tool_pivot):
		if _active_bolt_idx != -1 and _active_bolt_idx < _bolt_nodes.size():
			var b := _bolt_nodes[_active_bolt_idx]
			if is_instance_valid(b):
				var is_left := _active_bolt_idx < 4
				var out_offset := Vector3(-0.018 if is_left else 0.018, 0.0, 0.0)
				_tool_pivot.position = b.position + out_offset
				# Map tool's local +Y socket axis to the flange outward normal (±X)
				_tool_pivot.rotation = Vector3(0.0, 0.0, PI * 0.5 if is_left else -PI * 0.5)
				attached_tool.position = Vector3.ZERO
				attached_tool.rotation = Vector3(0.0, -_tool_spin_angle, 0.0)
		elif _active_sensor_nut_idx != -1 and _active_sensor_nut_idx < _sensor_nut_nodes.size():
			var n := _sensor_nut_nodes[_active_sensor_nut_idx]
			if is_instance_valid(n):
				_tool_pivot.position = n.position + Vector3(0.0, 0.010, 0.0)
				_tool_pivot.rotation = Vector3.ZERO
				attached_tool.position = Vector3.ZERO
				attached_tool.rotation = Vector3(0.0, -_tool_spin_angle, 0.0)

# ===========================================================================
# QUERY HELPERS
# ===========================================================================

func _has_any_rust() -> bool:
	for i in range(8):
		if _bolt_rusty[i] and not _bolt_removed[i]:
			return true
	for sd in _sensors:
		if bool(sd["nut_rusty"]) and not bool(sd["nut_unscrewed"]):
			return true
	return false

func _get_current_torque_bolt_idx() -> int:
	if stage != 2 or _torque_step_idx >= BOLT_CROSS_ORDER.size():
		return -1
	return int(BOLT_CROSS_ORDER[_torque_step_idx])

func _get_bolt_tighten_frac(idx: int) -> float:
	if _bolt_torqued[idx]:
		return 1.0
	if idx == _active_bolt_idx and stage == 2:
		return clampf(_torque_val / TORQUE_OVER, 0.0, 1.0)
	return 0.0

func _all_true(arr: Array[bool]) -> bool:
	for v in arr:
		if not v:
			return false
	return true

func _all_sensors_removed() -> bool:
	for sd in _sensors:
		if not bool(sd["removed"]):
			return false
	return true

func _all_sensors_reinstalled() -> bool:
	for sd in _sensors:
		if not (bool(sd["seated"]) and bool(sd["nut_locked"])):
			return false
	return true

func _find_best_bolt_at(mpos: Vector2, max_dist: float, only_unremoved: bool) -> int:
	var best := -1
	var best_score := 1e9
	for i in range(_bolt_nodes.size()):
		if only_unremoved and _bolt_removed[i]:
			continue
		if stage == 2 and _bolt_torqued[i]:
			continue
		var sp := _bolt_screen_pos(i)
		var d := mpos.distance_to(sp)
		if d > max_dist:
			continue
		var cam_d := _cam.global_position.distance_to(_bolt_nodes[i].global_position)
		# Prefer closer in screen space, tie-break with closer to camera (never pick rear bolt through flange!)
		var score := d + cam_d * 18.0
		if score < best_score:
			best_score = score
			best = i
	return best

func _find_sensor_at(mpos: Vector2, max_dist: float) -> int:
	var best := -1
	var best_d := max_dist
	for i in range(_sensors.size()):
		var sd: Dictionary = _sensors[i]
		if stage == 0 and bool(sd["removed"]):
			continue
		if stage == 2 and (not _all_true(_bolt_torqued) or (bool(sd["seated"]) and bool(sd["nut_locked"]))):
			continue
		var target := _sensor_nut_screen_pos(i) if ((stage == 0 and not bool(sd["nut_unscrewed"])) or (stage == 2 and bool(sd["seated"]))) else _sensor_cap_screen_pos(i)
		var d := mpos.distance_to(target)
		if d < best_d:
			best_d = d
			best = i
	return best

# ===========================================================================
# TOOL SELECTION & STAGE UI
# ===========================================================================

func _select_tool(t: int) -> void:
	if t == ToolType.IMPACT_DRIVER and not has_impact_wrench:
		return
	if _active_tool == t:
		_spraying_wd40 = false
		_greasing_active = false
		_active_bolt_idx = -1
		_active_sensor_nut_idx = -1
		_has_drag_angle = false
		_active_tool = ToolType.NONE
		_update_tool_buttons()
		Global.play_sound("plug_clip", 0.05)
		_set_feedback("Put tool back.", Color(0.72, 0.86, 0.98))
		return
	_spraying_wd40 = false
	_greasing_active = false
	_active_bolt_idx = -1
	_active_sensor_nut_idx = -1
	_has_drag_angle = false
	_active_tool = t
	_update_tool_buttons()
	Global.play_sound("plug_clip", 0.05)
	match t:
		ToolType.WD40:
			_set_feedback("Aim the 3D WD-40 straw at any orange rusted bolt or sensor nut & hold Left Click!", Color(0.45, 0.92, 1.0))
		ToolType.SPANNER:
			var hint := "CW (↻) to tighten sensor nuts" if stage == 2 else "CCW (↺) to loosen bolts & sensor nuts"
			_set_feedback("Click a bolt or brass sensor nut & circle %s!" % hint, Color(0.72, 0.88, 1.0))
		ToolType.GREASE_GUN:
			_set_feedback("Hold Left Click on flange bolts or sensor nuts to apply copper anti-seize!", Color(1.0, 0.78, 0.34))
		ToolType.IMPACT_DRIVER:
			_set_feedback("Hold Left Click on a bolt or nut to zip it free!" if stage == 0 else "Don't torque flange bolts with an Impact Driver — use Torque Wrench!", Color(1.0, 0.88, 0.38))
		ToolType.TORQUE_WRENCH:
			_set_feedback("Click the pulsing NEXT bolt & drag CW (↻) — release in 40–49.5 Nm green/gold zone!", Color(0.55, 0.96, 0.68))

func _update_tool_buttons() -> void:
	var btns := {
		ToolType.SPANNER: _spanner_btn,
		ToolType.WD40: _wd40_btn,
		ToolType.GREASE_GUN: _grease_btn,
		ToolType.IMPACT_DRIVER: _impact_btn,
		ToolType.TORQUE_WRENCH: _torque_btn,
	}
	for k in btns.keys():
		var b: Button = btns[k]
		if is_instance_valid(b):
			b.modulate = Color(1.0, 0.90, 0.45) if int(k) == _active_tool else Color(0.82, 0.86, 0.92)
	if is_instance_valid(_spanner_btn):
		_spanner_btn.text = "↩ Put Back Spanner" if _active_tool == ToolType.SPANNER else "🔧 Spanner"
	if is_instance_valid(_wd40_btn):
		_wd40_btn.visible = (stage == 0) and _has_any_rust()
		_wd40_btn.text = "↩ Put Back WD-40" if _active_tool == ToolType.WD40 else "🧴 WD-40 Spray"
	if is_instance_valid(_grease_btn):
		_grease_btn.visible = (stage == 0 or stage == 2)
		_grease_btn.text = "↩ Put Back Grease" if _active_tool == ToolType.GREASE_GUN else "🧈 Grease Gun"
	if is_instance_valid(_impact_btn):
		_impact_btn.visible = (stage == 0 or stage == 2)
	if is_instance_valid(_torque_btn):
		_torque_btn.visible = (stage == 2)
	if is_instance_valid(_tool_row):
		_tool_row.visible = (stage == 0 or stage == 2)
	if is_instance_valid(_torque_bar):
		_torque_bar.visible = (stage == 2 and not _all_true(_bolt_torqued))
	if is_instance_valid(_regen_bar_row):
		_regen_bar_row.visible = (stage == 3)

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
			var bolts_left := _count_bolts_remaining()
			var sens_left := _count_sensors_remaining()
			_subtitle_label.text = "Stage 1: Soak rust with WD-40, loosen 2 sensor nuts & pull tubes, unwind all 8 bolts (%d bolts, %d sensors left)." % [bolts_left, sens_left]
		1:
			match _s1_substep:
				0:
					_subtitle_label.text = "Stage 2A: Drag the clogged old 3D DPF canister LEFT out of the exhaust bay to scrap it."
				1:
					_subtitle_label.text = "Stage 2B: Slice the packing tape strip across the top of the new DPF shipping box!"
				2:
					_subtitle_label.text = "Stage 2C: Click both cardboard flaps (front & back) to open the box and reveal the new DPF!"
				_:
					_subtitle_label.text = "Stage 2D: Drag the gleaming NEW stainless 3D DPF UP out of the foam cradle to fit it!"
		2:
			if not _all_true(_bolt_torqued):
				var cur := _get_current_torque_bolt_idx()
				var bname: String = str(BOLT_NAMES[cur]) if cur >= 0 else ""
				_subtitle_label.text = "Stage 3A: (Optional Grease) Torque %s bolt CW (↻) to 45 Nm (cross-pattern order: %d/8)." % [bname, _torque_step_idx]
			else:
				_subtitle_label.text = "Stage 3B: Push both 3D sensor tubes DOWN onto the brass bungs & tighten nuts CW (↻) with Spanner."
		3:
			_subtitle_label.text = "Stage 4: Hold REGEN THROTTLE (or Space) to keep 560–660 °C until soot burns off!"

func _count_bolts_remaining() -> int:
	var n := 0
	for v in _bolt_removed:
		if not v:
			n += 1
	return n

func _count_sensors_remaining() -> int:
	var n := 0
	for sd in _sensors:
		if not bool(sd["removed"]):
			n += 1
	return n

func _set_feedback(msg: String, col: Color) -> void:
	if is_instance_valid(_feedback_label):
		_feedback_label.text = msg
		_feedback_label.add_theme_color_override("font_color", col)

func _trigger_flash(col: Color, alpha: float) -> void:
	_flash_color = col
	_flash_alpha = alpha

func _trigger_shake(strength: float) -> void:
	_shake_timer = 0.24
	_shake_strength = strength

func _spawn_sparks(pos: Vector2, col: Color, count: int) -> void:
	for i in range(count):
		var ang := randf_range(0.0, TAU)
		var spd := randf_range(38.0, 125.0)
		_particles.append({
			"pos": pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"life": randf_range(0.18, 0.36),
			"max_life": 0.36,
			"color": col,
			"size": randf_range(2.0, 3.6),
		})

# ===========================================================================
# INPUT HANDLING
# ===========================================================================

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_on_cancel_pressed()
		get_viewport().set_input_as_handled()
	elif not finished and event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		if mg.factor > 0.01:
			_cam_target_dist = clampf(_cam_target_dist / mg.factor, 0.42, 1.55)
		get_viewport().set_input_as_handled()
	elif not finished and event is InputEventPanGesture:
		var pg := event as InputEventPanGesture
		_cam_target_dist = clampf(_cam_target_dist + pg.delta.y * 0.06, 0.42, 1.55)
		get_viewport().set_input_as_handled()

func _on_vp_gui_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		if mg.factor > 0.01:
			_cam_target_dist = clampf(_cam_target_dist / mg.factor, 0.42, 1.55)
		accept_event()
		return
	elif event is InputEventPanGesture:
		var pg := event as InputEventPanGesture
		_cam_target_dist = clampf(_cam_target_dist + pg.delta.y * 0.06, 0.42, 1.55)
		accept_event()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_target_dist = clampf(_cam_target_dist - 0.09, 0.42, 1.55)
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_target_dist = clampf(_cam_target_dist + 0.09, 0.42, 1.55)
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging_view = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_cursor_pos = mb.position
			if mb.pressed:
				var handled := _handle_mouse_down(mb.position)
				if not handled:
					_dragging_view = true
			else:
				_dragging_view = false
				_handle_mouse_up(mb.position)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_cursor_pos = mm.position
		if _dragging_view:
			_target_yaw = wrapf(_target_yaw - mm.relative.x * 0.011, -PI, PI)
			_target_pitch = clampf(_target_pitch - mm.relative.y * 0.009, -1.05, 0.85)
		else:
			_update_hover(mm.position)
			_handle_mouse_move(mm.position, mm.relative)

func _update_hover(mpos: Vector2) -> void:
	_hover_bolt_idx = -1
	_hover_sensor_idx = -1
	if stage == 0:
		_hover_sensor_idx = _find_sensor_at(mpos, 32.0)
		if _hover_sensor_idx == -1:
			_hover_bolt_idx = _find_best_bolt_at(mpos, 32.0, true)
	elif stage == 2:
		if not _all_true(_bolt_torqued):
			_hover_bolt_idx = _find_best_bolt_at(mpos, 32.0, false)
		else:
			_hover_sensor_idx = _find_sensor_at(mpos, 32.0)

func _handle_mouse_down(mpos: Vector2) -> bool:
	if stage == 0:
		if _active_tool == ToolType.WD40:
			var near_clean_b := _find_best_bolt_at(mpos, 32.0, true)
			var near_clean_s := _find_sensor_at(mpos, 32.0)
			if near_clean_b != -1 and not _bolt_rusty[near_clean_b] and not _has_any_rust():
				_set_feedback("All rust is soaked! Switch to 🔧 Spanner (pulsing below) to unwind bolts.", Color(0.45, 0.98, 0.65))
			elif near_clean_s != -1 and not bool(_sensors[near_clean_s]["nut_rusty"]) and not _has_any_rust():
				_set_feedback("All rust is soaked! Switch to 🔧 Spanner (pulsing below) to loosen sensor nuts.", Color(0.45, 0.98, 0.65))
			_spraying_wd40 = true
			return true
		if _active_tool == ToolType.GREASE_GUN:
			_greasing_active = true
			return true

		# Check pressure sensors first (flare nut or tube pull)
		var s_idx := _find_sensor_at(mpos, 32.0)
		if s_idx != -1:
			var sd: Dictionary = _sensors[s_idx]
			if not bool(sd["nut_unscrewed"]):
				if _active_tool == ToolType.NONE:
					Global.play_sound("error", 0.05)
					_set_feedback("Click %s (pulsing below) first to loosen the %s nut!" % [("🧴 WD-40 Spray" if bool(sd["nut_rusty"]) else "🔧 Spanner"), sd["name"]], Color(1.0, 0.78, 0.30))
					return true
				if _active_tool == ToolType.TORQUE_WRENCH:
					Global.play_sound("error", 0.05)
					_set_feedback("Don't loosen flare nuts with a Torque Wrench — use 🔧 Spanner!", Color(1.0, 0.55, 0.30))
					return true
				_active_sensor_nut_idx = s_idx
				_has_drag_angle = false
				_ratchet_accum = 0.0
				_tool_spin_angle = (mpos - _sensor_nut_screen_pos(s_idx)).angle()
				_set_feedback("Drag in a circle COUNTER-CLOCKWISE (↺) around %s nut to unscrew it!" % sd["name"], Color(0.45, 0.94, 1.0))
				return true
			else:
				_active_sensor_pull_idx = s_idx
				_pull_drag_start_y = mpos.y
				_pull_val_start = float(sd["pull_offset"])
				_set_feedback("Pull %s straight UP off the brass bung!" % sd["name"], Color(0.48, 0.94, 1.0))
				return true

		# Check 8 flange bolts
		var b_idx := _find_best_bolt_at(mpos, 32.0, true)
		if b_idx != -1:
			if _active_tool == ToolType.NONE:
				Global.play_sound("error", 0.05)
				_set_feedback("Click %s (pulsing below) first to work on %s!" % [("🧴 WD-40 Spray" if _bolt_rusty[b_idx] else "🔧 Spanner"), BOLT_NAMES[b_idx]], Color(1.0, 0.78, 0.30))
				return true
			if _active_tool == ToolType.TORQUE_WRENCH:
				Global.play_sound("error", 0.05)
				_set_feedback("Don't undo bolts with a Torque Wrench! Use 🔧 Spanner or ⚡ Impact Driver.", Color(1.0, 0.55, 0.30))
				return true
			_active_bolt_idx = b_idx
			_has_drag_angle = false
			_ratchet_accum = 0.0
			_tool_spin_angle = (mpos - _bolt_screen_pos(b_idx)).angle()
			if _bolt_rusty[b_idx] and _active_tool == ToolType.SPANNER:
				_set_feedback("Seized rust on %s! Drag ↺ hard, or grab 🧴 WD-40 first to soak it loose." % BOLT_NAMES[b_idx], Color(1.0, 0.65, 0.28))
			else:
				_set_feedback("Drag in a circle COUNTER-CLOCKWISE (↺) around %s to unwind!" % BOLT_NAMES[b_idx], Color(0.45, 0.94, 1.0))
			return true

	elif stage == 1:
		match _s1_substep:
			0:
				var center_s := _node_screen_pos(_dpf_pivot)
				if mpos.distance_to(center_s) <= 210.0:
					_dragging_dpf = true
					_dpf_drag_start_x = mpos.x
					_dpf_slide_start = _dpf_slide_x
					return true
			1:
				var tape_s := _node_screen_pos(_box_tape_mesh) if is_instance_valid(_box_tape_mesh) else VP_SIZE * 0.5
				if absf(mpos.y - tape_s.y) <= 58.0 and absf(mpos.x - tape_s.x) <= 230.0:
					_dragging_tape = true
					_tape_last_x = mpos.x
					_set_feedback("Slide across the packing tape to cut it open!", Color(1.0, 0.86, 0.34))
					return true
			2:
				var front_s := _node_screen_pos(_box_flap_front) if is_instance_valid(_box_flap_front) else Vector2(-999, -999)
				var back_s := _node_screen_pos(_box_flap_back) if is_instance_valid(_box_flap_back) else Vector2(-999, -999)
				var d_f := mpos.distance_to(front_s) if not _flap_front_open else 1e9
				var d_b := mpos.distance_to(back_s) if not _flap_back_open else 1e9
				var box_center := _node_screen_pos(_shipping_box) if is_instance_valid(_shipping_box) else VP_SIZE * 0.5
				if mpos.distance_to(box_center) <= 220.0:
					if not _flap_front_open and (d_f <= d_b or mpos.y >= box_center.y - 25.0):
						_flap_front_open = true
						Global.play_sound("plug_clip", 0.05, 0.88)
						_spawn_sparks(mpos, Color(0.92, 0.78, 0.52), 8)
					elif not _flap_back_open:
						_flap_back_open = true
						Global.play_sound("plug_clip", 0.05, 0.96)
						_spawn_sparks(mpos, Color(0.92, 0.78, 0.52), 8)
					if _flap_front_open and _flap_back_open:
						_s1_substep = 3
						_unpack_lift = 0.0
						_swap_progress = 0.0
						_set_camera_preset(0.24, -0.34, 1.12, Vector3(0.0, 0.06, 0.0))
						Global.play_sound("chime", 0.04, 1.12)
						_update_stage_ui()
						_set_feedback("Box open ✓! Drag the gleaming NEW stainless DPF UP out of the foam cradle!", Color(0.45, 0.98, 0.65))
					else:
						_set_feedback("One flap open! Click the remaining flap to open the box completely.", Color(1.0, 0.86, 0.34))
					return true
			3:
				var dpf_s := _node_screen_pos(_dpf_pivot)
				if mpos.distance_to(dpf_s) <= 210.0:
					_dragging_dpf = true
					_dpf_drag_start_y = mpos.y
					_unpack_lift_start = _unpack_lift
					return true

	elif stage == 2:
		if _active_tool == ToolType.GREASE_GUN:
			_greasing_active = true
			return true

		if not _all_true(_bolt_torqued):
			var cur := _get_current_torque_bolt_idx()
			var b_idx := _find_best_bolt_at(mpos, 30.0, false)
			if b_idx != -1:
				if _active_tool == ToolType.IMPACT_DRIVER:
					misses += 1
					Global.play_sound("error", 0.05)
					_trigger_shake(6.0)
					_set_feedback("NEVER torque exhaust flange bolts with an Impact Driver! Use 📏 Torque Wrench!", Color(1.0, 0.40, 0.32))
					return true
				if _active_tool != ToolType.TORQUE_WRENCH:
					Global.play_sound("error", 0.05)
					_set_feedback("Equip the 📏 Torque Wrench to tighten bolts to 45 Nm!", Color(1.0, 0.72, 0.32))
					return true
				if b_idx != cur:
					misses += 1
					Global.play_sound("error", 0.05)
					_trigger_flash(Color(0.95, 0.25, 0.25), 0.45)
					_trigger_shake(5.0)
					_set_feedback("Follow cross-pattern order! Tighten %s (pulsing gold ring) first!" % BOLT_NAMES[cur], Color(1.0, 0.46, 0.34))
					return true
				_active_bolt_idx = b_idx
				_torque_val = 0.0
				_has_drag_angle = false
				_ratchet_accum = 0.0
				_tool_spin_angle = (mpos - _bolt_screen_pos(b_idx)).angle()
				_set_feedback("Circle CW (↻) on %s — release in the 40–49.5 Nm green/gold zone!" % BOLT_NAMES[b_idx], Color(0.68, 0.94, 0.78))
				return true
		else:
			var s_idx := _find_sensor_at(mpos, 30.0)
			if s_idx != -1:
				var sd: Dictionary = _sensors[s_idx]
				if not bool(sd["seated"]):
					_active_sensor_pull_idx = s_idx
					_pull_drag_start_y = mpos.y
					_pull_val_start = float(sd["pull_offset"])
					_set_feedback("Push %s straight DOWN onto the brass bung!" % sd["name"], Color(0.48, 0.94, 1.0))
					return true
				elif not bool(sd["nut_locked"]):
					if _active_tool != ToolType.SPANNER:
						Global.play_sound("error", 0.05)
						_set_feedback("Equip 🔧 Spanner to tighten the %s flare nut CW (↻)!" % sd["name"], Color(1.0, 0.72, 0.32))
						return true
					_active_sensor_nut_idx = s_idx
					_has_drag_angle = false
					_ratchet_accum = 0.0
					_tool_spin_angle = (mpos - _sensor_nut_screen_pos(s_idx)).angle()
					_set_feedback("Circle CW (↻) to tighten the %s flare nut!" % sd["name"], Color(0.68, 0.94, 0.78))
					return true

	return false

func _handle_mouse_move(mpos: Vector2, _rel: Vector2) -> void:
	# Stage 0: pull sensor cap & pressure tube upward
	if stage == 0 and _active_sensor_pull_idx != -1:
		var sd: Dictionary = _sensors[_active_sensor_pull_idx]
		var delta_up := _pull_drag_start_y - mpos.y
		sd["pull_offset"] = clampf(_pull_val_start + delta_up / 44.0, 0.0, 1.0)
		if float(sd["pull_offset"]) >= 0.92:
			sd["pull_offset"] = 1.0
			sd["removed"] = true
			Global.play_sound("part_clunk", 0.05, 1.15)
			_spawn_sparks(_sensor_cap_screen_pos(_active_sensor_pull_idx), Color(0.45, 0.95, 0.65), 10)
			_trigger_flash(Color(0.35, 0.95, 0.55), 0.30)
			_set_feedback("%s disconnected ✓!" % sd["name"], Color(0.48, 0.98, 0.65))
			_active_sensor_pull_idx = -1
			_update_stage_ui()
			_check_stage0_complete()
		return

	# Stage 2: push sensor cap & tube downward onto brass bung
	if stage == 2 and _active_sensor_pull_idx != -1:
		var sd: Dictionary = _sensors[_active_sensor_pull_idx]
		var delta_down := mpos.y - _pull_drag_start_y
		sd["pull_offset"] = clampf(_pull_val_start + delta_down / 56.0, 0.0, 1.0)
		if float(sd["pull_offset"]) >= 0.90:
			sd["pull_offset"] = 1.0
			sd["seated"] = true
			Global.play_sound("part_clunk", 0.05, 1.08)
			_spawn_sparks(_sensor_nut_screen_pos(_active_sensor_pull_idx), Color(0.95, 0.84, 0.34), 8)
			_set_feedback("%s seated! Equip 🔧 Spanner & tighten flare nut CW (↻)." % sd["name"], Color(1.0, 0.86, 0.34))
			_active_sensor_pull_idx = -1
		return

	# Stage 1: Slice packing tape across shipping box
	if stage == 1 and _s1_substep == 1 and _dragging_tape:
		var dx_tape := absf(mpos.x - _tape_last_x)
		_tape_last_x = mpos.x
		if dx_tape > 1.0:
			_tape_cut = clampf(_tape_cut + dx_tape / 195.0, 0.0, 1.0)
			_swap_progress = _tape_cut
			_spawn_sparks(mpos, Color(0.95, 0.88, 0.68), 1)
			if _tape_sfx_cd <= 0.0:
				_tape_sfx_cd = 0.12
				Global.play_sound("scrub", 0.08, 1.48)
			if _tape_cut >= 1.0:
				_dragging_tape = false
				_s1_substep = 2
				_swap_progress = 0.0
				Global.play_sound("plug_clip", 0.05, 1.22)
				_trigger_flash(Color(0.95, 0.82, 0.42), 0.25)
				_update_stage_ui()
				_set_feedback("Tape cut ✓! Click both cardboard flaps to fold the shipping box open.", Color(1.0, 0.88, 0.36))
		return

	# Stage 1: drag old DPF left to scrap OR lift new DPF up out of shipping box
	if stage == 1 and _dragging_dpf:
		if _s1_substep == 0:
			var dx := mpos.x - _dpf_drag_start_x
			_dpf_slide_x = clampf(_dpf_slide_start + dx * 0.0068, -1.65, 0.0)
			_dpf_target_x = _dpf_slide_x
			_swap_progress = clampf(-_dpf_slide_x / 1.35, 0.0, 1.0)
			if _swap_progress >= 0.95:
				_dragging_dpf = false
				_s1_substep = 1
				_swap_progress = 0.0
				_tape_cut = 0.0
				_flap_front_open = false
				_flap_back_open = false
				_flap_front_ang = 0.0
				_flap_back_ang = 0.0
				_unpack_lift = 0.0
				# Slide in new DPF inside the closed 3D cardboard shipping box!
				_apply_dpf_visual_state(false, 0.0)
				_dpf_slide_x = 0.0
				_dpf_target_x = 0.0
				_dpf_lift_y = -0.02
				_dpf_target_y = -0.02
				_box_visible = true
				_box_y = -0.78
				_box_target_y = 0.0
				_set_camera_preset(0.26, -0.46, 1.18, Vector3(0.0, 0.05, 0.0))
				Global.play_sound("part_clunk", 0.05, 0.82)
				_trigger_flash(Color(0.35, 0.92, 0.98), 0.28)
				_update_stage_ui()
				_set_feedback("Old clogged DPF scrapped! New DPF arrived in packaging — slice the packing tape across the top!", Color(0.95, 0.86, 0.42))
		elif _s1_substep == 3:
			var dy_up := _dpf_drag_start_y - mpos.y
			_unpack_lift = clampf(_unpack_lift_start + dy_up / 145.0, 0.0, 1.0)
			_swap_progress = _unpack_lift
			_dpf_target_y = lerpf(-0.02, 0.30, _unpack_lift)
			_box_target_y = lerpf(0.0, -0.32, _unpack_lift)
			if _unpack_lift >= 0.95:
				_dragging_dpf = false
				_box_visible = false
				_box_target_y = -0.95
				_dpf_lift_y = 0.08
				_dpf_target_y = 0.0
				_dpf_slide_x = 0.0
				_dpf_target_x = 0.0
				_enter_stage(2)
		return

	# Spanner CCW on sensor flare nut (Stage 0)
	if stage == 0 and _active_sensor_nut_idx != -1 and _active_tool == ToolType.SPANNER:
		var si := _active_sensor_nut_idx
		var sd: Dictionary = _sensors[si]
		var sp := _sensor_nut_screen_pos(si)
		var dv := mpos - sp
		if dv.length() < 8.0:
			return
		var new_ang := dv.angle()
		_tool_spin_angle = new_ang
		if not _has_drag_angle:
			_last_drag_angle = new_ang
			_has_drag_angle = true
			return
		var delta_ang := wrapf(new_ang - _last_drag_angle, -PI, PI)
		_last_drag_angle = new_ang
		if delta_ang < -0.005:
			var turn := -delta_ang
			var total := (3.4 * PI) if bool(sd["nut_rusty"]) else ((1.5 * PI) if bool(sd["nut_oiled"]) else (2.0 * PI))
			sd["nut_angle"] = float(sd["nut_angle"]) - turn
			sd["nut_loosen"] = clampf(float(sd["nut_loosen"]) + turn / total, 0.0, 1.0)
			_ratchet_accum += turn
			if _ratchet_accum >= 0.56:
				_ratchet_accum = 0.0
				Global.play_sound("ratchet", 0.07, lerpf(0.92, 1.24, float(sd["nut_loosen"])))
			if float(sd["nut_loosen"]) >= 1.0:
				_complete_sensor_nut_unscrew(si)
		elif delta_ang > 0.06 and _wrong_dir_cd <= 0.0:
			_wrong_dir_cd = 0.8
			_set_feedback("Turn COUNTER-CLOCKWISE (↺) to loosen the flare nut!", Color(1.0, 0.78, 0.34))
		return

	# Spanner CW on sensor flare nut (Stage 2)
	if stage == 2 and _active_sensor_nut_idx != -1 and _active_tool == ToolType.SPANNER:
		var si := _active_sensor_nut_idx
		var sd: Dictionary = _sensors[si]
		var sp := _sensor_nut_screen_pos(si)
		var dv := mpos - sp
		if dv.length() < 8.0:
			return
		var new_ang := dv.angle()
		_tool_spin_angle = new_ang
		if not _has_drag_angle:
			_last_drag_angle = new_ang
			_has_drag_angle = true
			return
		var delta_ang := wrapf(new_ang - _last_drag_angle, -PI, PI)
		_last_drag_angle = new_ang
		if delta_ang > 0.005:
			var turn := delta_ang
			var total := (1.5 * PI) if bool(sd["nut_greased"]) else (2.0 * PI)
			sd["nut_angle"] = float(sd["nut_angle"]) + turn
			sd["nut_tighten"] = clampf(float(sd["nut_tighten"]) + turn / total, 0.0, 1.0)
			_ratchet_accum += turn
			if _ratchet_accum >= 0.54:
				_ratchet_accum = 0.0
				Global.play_sound("ratchet", 0.06, lerpf(0.88, 1.32, float(sd["nut_tighten"])))
			if float(sd["nut_tighten"]) >= 1.0:
				sd["nut_locked"] = true
				_active_sensor_nut_idx = -1
				_has_drag_angle = false
				Global.play_sound("torque_click", 0.04, 1.15)
				_spawn_sparks(sp, Color(0.38, 0.96, 0.58), 10)
				_set_feedback("%s flare nut tightened ✓!" % sd["name"], Color(0.45, 0.98, 0.65))
				_check_stage2_complete()
		elif delta_ang < -0.06 and _wrong_dir_cd <= 0.0:
			_wrong_dir_cd = 0.8
			_set_feedback("Turn CLOCKWISE (↻) to tighten the flare nut!", Color(1.0, 0.78, 0.34))
		return

	# Spanner CCW on 8 flange bolts (Stage 0)
	if stage == 0 and _active_bolt_idx != -1 and _active_tool == ToolType.SPANNER:
		var bi := _active_bolt_idx
		var bp := _bolt_screen_pos(bi)
		var dv := mpos - bp
		if dv.length() < 8.0:
			return
		var new_ang := dv.angle()
		_tool_spin_angle = new_ang
		if not _has_drag_angle:
			_last_drag_angle = new_ang
			_has_drag_angle = true
			return
		var delta_ang := wrapf(new_ang - _last_drag_angle, -PI, PI)
		_last_drag_angle = new_ang
		if delta_ang < -0.005:
			var turn := -delta_ang
			var total := (3.4 * PI) if _bolt_rusty[bi] else ((1.5 * PI) if _bolt_oiled[bi] else (2.0 * PI))
			_bolt_angle[bi] -= turn
			_bolt_unbolt[bi] = clampf(_bolt_unbolt[bi] + turn / total, 0.0, 1.0)
			_ratchet_accum += turn
			if _ratchet_accum >= 0.54:
				_ratchet_accum = 0.0
				Global.play_sound("ratchet", 0.07, lerpf(0.92, 1.24, _bolt_unbolt[bi]))
			if _bolt_unbolt[bi] >= 1.0:
				_pop_bolt_out(bi)
		elif delta_ang > 0.06 and _wrong_dir_cd <= 0.0:
			_wrong_dir_cd = 0.8
			_set_feedback("Turn COUNTER-CLOCKWISE (↺) with the Spanner to unwind!", Color(1.0, 0.78, 0.34))
		return

	# Torque Wrench CW on 8 flange bolts (Stage 2)
	if stage == 2 and _active_bolt_idx != -1 and _active_tool == ToolType.TORQUE_WRENCH:
		var bi := _active_bolt_idx
		var bp := _bolt_screen_pos(bi)
		var dv := mpos - bp
		if dv.length() < 8.0:
			return
		var new_ang := dv.angle()
		_tool_spin_angle = new_ang
		if not _has_drag_angle:
			_last_drag_angle = new_ang
			_has_drag_angle = true
			return
		var delta_ang := wrapf(new_ang - _last_drag_angle, -PI, PI)
		_last_drag_angle = new_ang
		if delta_ang > 0.005:
			var turn := delta_ang
			var needed_turns := (2.6 * PI) if _bolt_greased[bi] else (3.1 * PI)
			_bolt_angle[bi] += turn
			_torque_val += (turn / needed_turns) * TORQUE_OVER
			_ratchet_accum += turn
			if _ratchet_accum >= 0.54:
				_ratchet_accum = 0.0
				Global.play_sound("ratchet", 0.06, lerpf(0.86, 1.34, clampf(_torque_val / TORQUE_OVER, 0.0, 1.0)))
			if _torque_val >= TORQUE_OVER:
				_overtorque_bolt(bi)
		elif delta_ang < -0.06 and _wrong_dir_cd <= 0.0:
			_wrong_dir_cd = 0.8
			_set_feedback("Turn CLOCKWISE (↻) with the Torque Wrench to tighten!", Color(1.0, 0.78, 0.34))

func _handle_mouse_up(_mpos: Vector2) -> void:
	_spraying_wd40 = false
	_greasing_active = false
	_dragging_dpf = false
	_dragging_tape = false

	if _active_sensor_pull_idx != -1:
		var sd: Dictionary = _sensors[_active_sensor_pull_idx]
		if stage == 0 and not bool(sd["removed"]):
			sd["pull_offset"] = 0.0
		elif stage == 2 and not bool(sd["seated"]):
			sd["pull_offset"] = 0.0
		_active_sensor_pull_idx = -1

	if stage == 2 and _active_bolt_idx != -1:
		var bi := _active_bolt_idx
		_active_bolt_idx = -1
		_has_drag_angle = false
		if _torque_val >= TORQUE_MIN and _torque_val <= TORQUE_MAX:
			var gold := _torque_val >= TORQUE_GOLD_MIN and _torque_val <= TORQUE_GOLD_MAX
			_bolt_torqued[bi] = true
			_bolt_torque_status[bi] = 2 if gold else 1
			_torque_step_idx += 1
			Global.play_sound("torque_click", 0.04, 1.12 if gold else 0.98)
			_spawn_sparks(_bolt_screen_pos(bi), Color.GOLD if gold else Color(0.38, 0.96, 0.58), 12)
			var tag := " (GOLD ★)" if gold else ""
			_set_feedback("%s torqued to %.1f Nm%s!" % [BOLT_NAMES[bi], _torque_val, tag], Color.GOLD if gold else Color(0.55, 0.98, 0.65))
			_torque_val = 0.0
			_update_tool_buttons()
			_update_stage_ui()
			if _torque_step_idx == 4 and not _all_true(_bolt_torqued):
				_set_camera_preset(-1.08, -0.18, 0.62, Vector3(0.30, 0.0, 0.0))
				_set_feedback("Inlet flange torqued ✓! Moving to Outlet flange — torque Outlet Top CW (↻)!", Color(0.45, 0.98, 0.65))
			elif _all_true(_bolt_torqued):
				_active_tool = ToolType.SPANNER
				_update_tool_buttons()
				_set_camera_preset(0.14, -0.62, 0.68, Vector3(0.0, 0.14, 0.0))
				_set_feedback("All 8 flange bolts torqued ✓! Push both DP sensor tubes down & tighten nuts CW (↻).", Color(0.45, 0.98, 0.65))
		else:
			_set_feedback("Released too early (%.1f Nm) — turn CW until 40–49.5 Nm!" % _torque_val, Color(1.0, 0.76, 0.30))
			_torque_val = 0.0
		return

	_active_bolt_idx = -1
	_active_sensor_nut_idx = -1
	_has_drag_angle = false

func _complete_sensor_nut_unscrew(idx: int) -> void:
	var sd: Dictionary = _sensors[idx]
	sd["nut_unscrewed"] = true
	sd["nut_loosen"] = 1.0
	_active_sensor_nut_idx = -1
	_has_drag_angle = false
	Global.play_sound("bolt_pop", 0.06, 1.15)
	_spawn_sparks(_sensor_nut_screen_pos(idx), Color(0.45, 0.92, 1.0), 10)
	_set_feedback("%s flare nut loose ✓! Drag the sensor tube straight UP to disconnect." % sd["name"], Color(0.45, 0.95, 1.0))

func _pop_bolt_out(idx: int) -> void:
	_bolt_removed[idx] = true
	_bolt_unbolt[idx] = 1.0
	_active_bolt_idx = -1
	_has_drag_angle = false
	Global.play_sound("bolt_pop", 0.06)
	_spawn_sparks(_bolt_screen_pos(idx), Color(0.95, 0.78, 0.35), 10)
	_update_tool_buttons()
	_update_stage_ui()
	_set_feedback("%s bolt removed ✓! (%d left)" % [BOLT_NAMES[idx], _count_bolts_remaining()], Color(0.68, 0.92, 1.0))
	_check_stage0_complete()

func _overtorque_bolt(idx: int) -> void:
	misses += 1
	_bolt_torqued[idx] = false
	_torque_val = 0.0
	_active_bolt_idx = -1
	_has_drag_angle = false
	Global.play_sound("error", 0.05)
	_trigger_flash(Color(0.95, 0.25, 0.25), 0.55)
	_trigger_shake(7.0)
	_set_feedback("OVER-TORQUED (>55 Nm)! Backed off — release in 40–49.5 Nm green/gold zone!", Color(1.0, 0.42, 0.36))

func _check_stage0_complete() -> void:
	if _all_true(_bolt_removed) and _all_sensors_removed():
		_enter_stage(1)

func _check_stage2_complete() -> void:
	if _all_true(_bolt_torqued) and _all_sensors_reinstalled():
		_enter_stage(3)

func _enter_stage(new_stage: int) -> void:
	stage = new_stage
	_active_bolt_idx = -1
	_active_sensor_nut_idx = -1
	_active_sensor_pull_idx = -1
	_spraying_wd40 = false
	_greasing_active = false
	_has_drag_angle = false
	_dragging_dpf = false

	match stage:
		1:
			_s1_substep = 0
			_swap_progress = 0.0
			_dpf_slide_x = 0.0
			_dpf_target_x = 0.0
			_dpf_lift_y = 0.0
			_dpf_target_y = 0.0
			_box_visible = false
			_box_target_y = -0.85
			_tape_cut = 0.0
			_flap_front_open = false
			_flap_back_open = false
			_flap_front_ang = 0.0
			_flap_back_ang = 0.0
			_unpack_lift = 0.0
			_active_tool = ToolType.NONE
			_set_camera_preset(0.24, -0.20, 1.24, Vector3(0.0, 0.04, 0.0))
			Global.play_sound("chime", 0.04, 1.08)
			_trigger_flash(Color(0.35, 0.95, 0.55), 0.35)
			_set_feedback("All 8 bolts & both sensors clear ✓! Drag the old clogged DPF LEFT to scrap it.", Color(0.95, 0.84, 0.40))
		2:
			_box_visible = false
			_box_target_y = -0.95
			_dpf_target_y = 0.0
			_torque_step_idx = 0
			_torque_val = 0.0
			for i in range(8):
				_bolt_removed[i] = false
				_bolt_rusty[i] = false
				_bolt_oiled[i] = false
				_bolt_greased[i] = false
				_bolt_torqued[i] = false
				_bolt_torque_status[i] = -1
			for sd in _sensors:
				sd["nut_rusty"] = false
				sd["nut_oiled"] = false
				sd["nut_greased"] = false
				sd["pull_offset"] = 0.0
				sd["nut_tighten"] = 0.0
				sd["seated"] = false
				sd["nut_locked"] = false
			_active_tool = ToolType.TORQUE_WRENCH
			_set_camera_preset(1.04, -0.18, 0.64, Vector3(-0.30, 0.0, 0.0))
			Global.play_sound("part_clunk", 0.04, 1.12)
			_trigger_flash(Color(0.35, 0.95, 0.55), 0.40)
			_set_feedback("New stainless DPF fitted ✓! Coat bolts with Grease Gun or torque Inlet Top CW (↻) to 45 Nm!", Color(0.45, 0.98, 0.65))
		3:
			_active_tool = ToolType.NONE
			_exhaust_temp = 240.0
			_soot_load = 100.0
			_set_camera_preset(0.38, -0.22, 1.06, Vector3(0.06, 0.05, 0.0))
			Global.play_sound("chime", 0.05, 1.15)
			_trigger_flash(Color(0.35, 0.95, 0.55), 0.40)
			_set_feedback("Exhaust reassembled ✓! Hold REGEN THROTTLE (or Space) at 560–660 °C to burn off soot.", Color(1.0, 0.84, 0.36))

	_update_tool_buttons()
	_update_stage_ui()
	_sync_3d_scene()

# ===========================================================================
# MAIN LOOP
# ===========================================================================

func _process(delta: float) -> void:
	_anim_time += delta
	_wd40_sfx_cd = maxf(0.0, _wd40_sfx_cd - delta)
	_grease_sfx_cd = maxf(0.0, _grease_sfx_cd - delta)
	_tape_sfx_cd = maxf(0.0, _tape_sfx_cd - delta)
	_wrong_dir_cd = maxf(0.0, _wrong_dir_cd - delta)

	# Smooth camera orbit & zoom
	_yaw = lerp_angle(_yaw, _target_yaw, clampf(delta * 9.0, 0.0, 1.0))
	_pitch = lerpf(_pitch, _target_pitch, clampf(delta * 9.0, 0.0, 1.0))
	_cam_dist = lerpf(_cam_dist, _cam_target_dist, clampf(delta * 9.0, 0.0, 1.0))
	_cur_look = _cur_look.lerp(_target_look, clampf(delta * 9.0, 0.0, 1.0))
	_update_camera_transform()

	# Smooth DPF slide & vertical lift position
	if is_instance_valid(_dpf_pivot):
		_dpf_slide_x = lerpf(_dpf_slide_x, _dpf_target_x, clampf(delta * 10.0, 0.0, 1.0))
		_dpf_lift_y = lerpf(_dpf_lift_y, _dpf_target_y, clampf(delta * 10.0, 0.0, 1.0))
		var bob := sin(_anim_time * 1.6) * (0.0 if (stage == 1 and _box_visible and _s1_substep < 3) else 0.005)
		_dpf_pivot.position = Vector3(_dpf_slide_x, _dpf_lift_y + bob, 0.0)
		# Hide the new DPF briefly while sealed inside the closed shipping box flaps
		_dpf_pivot.visible = not (stage == 1 and (_s1_substep == 1 or (_s1_substep == 2 and not _flap_front_open and not _flap_back_open)))

	# Smooth 3D cardboard shipping box slide, tape slice & hinged flap swings
	if is_instance_valid(_shipping_box):
		_box_y = lerpf(_box_y, _box_target_y, clampf(delta * 8.5, 0.0, 1.0))
		_shipping_box.position = Vector3(0.0, _box_y, 0.0)
		_shipping_box.visible = _box_visible or _box_y > -0.72
		var target_front := deg_to_rad(132.0) if _flap_front_open else 0.0
		var target_back := deg_to_rad(-132.0) if _flap_back_open else 0.0
		_flap_front_ang = lerpf(_flap_front_ang, target_front, clampf(delta * 8.0, 0.0, 1.0))
		_flap_back_ang = lerpf(_flap_back_ang, target_back, clampf(delta * 8.0, 0.0, 1.0))
		if is_instance_valid(_box_flap_front):
			_box_flap_front.rotation.x = _flap_front_ang
		if is_instance_valid(_box_flap_back):
			_box_flap_back.rotation.x = _flap_back_ang
		if is_instance_valid(_box_tape_mesh):
			_box_tape_mesh.visible = (_s1_substep == 1) and (_tape_cut < 0.99)
			_box_tape_mesh.scale = Vector3(maxf(0.02, 1.0 - _tape_cut), 1.0, 1.0)
			_box_tape_mesh.position.x = _tape_cut * 0.43

	# Flash & shake decay
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 2.2)
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		if is_instance_valid(_hud_overlay):
			var mag := _shake_strength * (_shake_timer / 0.24)
			_hud_overlay.position = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
	elif is_instance_valid(_hud_overlay) and _hud_overlay.position != Vector2.ZERO:
		_hud_overlay.position = Vector2.ZERO

	# 2D HUD particles
	for i in range(_particles.size() - 1, -1, -1):
		var p: Dictionary = _particles[i]
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			_particles.remove_at(i)
		else:
			p["pos"] = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
			p["vel"] = (p["vel"] as Vector2) * 0.92

	# Stage 0: Active 3D WD-40 spray stream from red straw tip
	if stage == 0 and _active_tool == ToolType.WD40 and _spraying_wd40:
		var nozzle_s := _wd40_nozzle_screen_pos()
		var dir := (_cursor_pos - nozzle_s).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector2(0.0, -1.0)
		var spray_dist := clampf(nozzle_s.distance_to(_cursor_pos), 24.0, 88.0)
		for _k in range(4):
			var spread := Vector2(randf_range(-0.24, 0.24), randf_range(-0.24, 0.24))
			_particles.append({
				"pos": nozzle_s + Vector2(randf_range(-2, 2), randf_range(-2, 2)),
				"vel": (dir + spread).normalized() * randf_range(spray_dist * 2.2, spray_dist * 3.8),
				"life": randf_range(0.18, 0.30),
				"max_life": 0.30,
				"color": Color(0.62, 0.90, 1.0, 0.85),
				"size": randf_range(2.2, 4.2),
			})
		if _wd40_sfx_cd <= 0.0:
			_wd40_sfx_cd = 0.11
			Global.play_sound("scrub", 0.06, 1.72)

		for i in range(8):
			if _bolt_removed[i] or not _bolt_rusty[i]:
				continue
			if _cursor_pos.distance_to(_bolt_screen_pos(i)) <= 36.0 or nozzle_s.distance_to(_bolt_screen_pos(i)) <= 48.0:
				_bolt_wd40_soak[i] = minf(1.0, _bolt_wd40_soak[i] + delta * 1.55)
				if _bolt_wd40_soak[i] >= 1.0:
					_bolt_rusty[i] = false
					_bolt_oiled[i] = true
					Global.play_sound("chime", 0.04, 1.25)
					_spawn_sparks(_bolt_screen_pos(i), Color(0.45, 0.92, 1.0), 10)
					_update_tool_buttons()
					if _has_any_rust():
						_set_feedback("%s soaked free ✓! Spray remaining rusted bolts or sensor nuts." % BOLT_NAMES[i], Color(0.45, 0.94, 1.0))
					else:
						_spraying_wd40 = false
						_active_tool = ToolType.SPANNER
						_update_tool_buttons()
						_set_feedback("All rust soaked free ✓! Auto-switched to 🔧 Spanner — drag ↺ around bolts & sensor nuts!", Color(0.45, 0.98, 0.65))
		for i in range(_sensors.size()):
			var sd: Dictionary = _sensors[i]
			if bool(sd["nut_unscrewed"]) or not bool(sd["nut_rusty"]):
				continue
			if _cursor_pos.distance_to(_sensor_nut_screen_pos(i)) <= 36.0 or nozzle_s.distance_to(_sensor_nut_screen_pos(i)) <= 48.0:
				sd["nut_soak"] = minf(1.0, float(sd["nut_soak"]) + delta * 1.55)
				if float(sd["nut_soak"]) >= 1.0:
					sd["nut_rusty"] = false
					sd["nut_oiled"] = true
					Global.play_sound("chime", 0.04, 1.25)
					_spawn_sparks(_sensor_nut_screen_pos(i), Color(0.45, 0.92, 1.0), 10)
					if not _has_any_rust():
						_spraying_wd40 = false
						_active_tool = ToolType.SPANNER
						_set_feedback("All rust soaked free ✓! Auto-switched to 🔧 Spanner — drag ↺ around nuts & bolts!", Color(0.45, 0.98, 0.65))
					else:
						_set_feedback("%s flare nut soaked free ✓!" % sd["name"], Color(0.45, 0.94, 1.0))
					_update_tool_buttons()

	# Impact driver hold-to-zip (Stage 0)
	if stage == 0 and _active_tool == ToolType.IMPACT_DRIVER and has_impact_wrench:
		if _active_bolt_idx != -1:
			var bi := _active_bolt_idx
			_bolt_unbolt[bi] = minf(1.0, _bolt_unbolt[bi] + delta * 2.0)
			_bolt_angle[bi] -= delta * 26.0
			_tool_spin_angle -= delta * 20.0
			_ratchet_accum += delta
			if _ratchet_accum >= 0.10:
				_ratchet_accum = 0.0
				Global.play_sound("ratchet", 0.05, 1.38)
			if _bolt_unbolt[bi] >= 1.0:
				_pop_bolt_out(bi)
		elif _active_sensor_nut_idx != -1:
			var si := _active_sensor_nut_idx
			var sd: Dictionary = _sensors[si]
			sd["nut_loosen"] = minf(1.0, float(sd["nut_loosen"]) + delta * 2.0)
			sd["nut_angle"] = float(sd["nut_angle"]) - delta * 22.0
			_tool_spin_angle -= delta * 18.0
			_ratchet_accum += delta
			if _ratchet_accum >= 0.10:
				_ratchet_accum = 0.0
				Global.play_sound("ratchet", 0.05, 1.38)
			if float(sd["nut_loosen"]) >= 1.0:
				_complete_sensor_nut_unscrew(si)

	# Grease gun anti-seize application (Stages 0 & 2)
	if (stage == 0 or stage == 2) and _active_tool == ToolType.GREASE_GUN and _greasing_active:
		if _grease_sfx_cd <= 0.0:
			_grease_sfx_cd = 0.18
			Global.play_sound("plug_clip", 0.05, 0.72)
		_particles.append({
			"pos": _cursor_pos + Vector2(randf_range(-5, 5), randf_range(-5, 5)),
			"vel": Vector2(randf_range(-18, 18), randf_range(-18, 28)),
			"life": randf_range(0.18, 0.34),
			"max_life": 0.34,
			"color": Color(0.92, 0.56, 0.16, 0.90),
			"size": randf_range(2.6, 4.4),
		})
		for i in range(8):
			if stage == 0 and _bolt_removed[i]:
				continue
			if not _bolt_greased[i] and _cursor_pos.distance_to(_bolt_screen_pos(i)) <= 32.0:
				_bolt_greased[i] = true
				_bolt_oiled[i] = true
				Global.play_sound("chime", 0.04, 1.15)
				_spawn_sparks(_bolt_screen_pos(i), Color(0.96, 0.64, 0.22), 8)
				_set_feedback("Copper anti-seize applied to %s ✓!" % BOLT_NAMES[i], Color(1.0, 0.78, 0.34))
		for i in range(_sensors.size()):
			var sd: Dictionary = _sensors[i]
			if not bool(sd["nut_greased"]) and _cursor_pos.distance_to(_sensor_nut_screen_pos(i)) <= 32.0:
				sd["nut_greased"] = true
				sd["nut_oiled"] = true
				Global.play_sound("chime", 0.04, 1.15)
				_spawn_sparks(_sensor_nut_screen_pos(i), Color(0.96, 0.64, 0.22), 8)
				_set_feedback("Copper anti-seize applied to %s flare nut ✓!" % sd["name"], Color(1.0, 0.78, 0.34))

	# Stage 3 Forced thermal regen loop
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
			_trigger_shake(7.0)
			_trigger_flash(Color(1.0, 0.28, 0.18), 0.40)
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
			_finish_minigame()

	# Animate 3D soot puffs
	for pi in range(_soot_particles.size() - 1, -1, -1):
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
			mi.scale = Vector3.ONE * (1.0 + t * 1.45)
			var c := mat.albedo_color
			c.a = (1.0 - t) * 0.54
			mat.albedo_color = c

	if is_instance_valid(_torque_bar) and _torque_bar.visible:
		_torque_bar.queue_redraw()

	_update_guided_highlights()
	_sync_3d_scene()
	if is_instance_valid(_hud_overlay):
		_hud_overlay.queue_redraw()

func _count_flange_bolts_remaining(is_left: bool) -> int:
	var n := 0
	var start_i := 0 if is_left else 4
	for i in range(start_i, start_i + 4):
		if not _bolt_removed[i]:
			n += 1
	return n

func _count_bolts_torqued() -> int:
	var n := 0
	for v in _bolt_torqued:
		if v:
			n += 1
	return n

func _count_sensors_reinstalled() -> int:
	var n := 0
	for sd in _sensors:
		if bool(sd["seated"]) and bool(sd["nut_locked"]):
			n += 1
	return n

func _update_guided_highlights() -> void:
	var pulse := 0.5 + 0.5 * sin(_anim_time * 7.0)
	var rec_tool := ToolType.NONE
	var rec_cam := ""
	if stage == 0:
		if _has_any_rust():
			rec_tool = ToolType.WD40
			for sd in _sensors:
				if bool(sd["nut_rusty"]) and not bool(sd["nut_unscrewed"]):
					rec_cam = "top"
					break
			if rec_cam == "":
				for i in range(8):
					if _bolt_rusty[i] and not _bolt_removed[i]:
						rec_cam = "inlet" if i < 4 else "outlet"
						break
		elif _count_sensors_remaining() > 0:
			rec_tool = ToolType.IMPACT_DRIVER if has_impact_wrench else ToolType.SPANNER
			rec_cam = "top"
		elif _count_flange_bolts_remaining(true) > 0:
			rec_tool = ToolType.IMPACT_DRIVER if has_impact_wrench else ToolType.SPANNER
			rec_cam = "inlet"
		elif _count_flange_bolts_remaining(false) > 0:
			rec_tool = ToolType.IMPACT_DRIVER if has_impact_wrench else ToolType.SPANNER
			rec_cam = "outlet"
	elif stage == 1:
		rec_cam = "full"
	elif stage == 2:
		if not _all_true(_bolt_torqued):
			rec_tool = ToolType.TORQUE_WRENCH
			var cur := _get_current_torque_bolt_idx()
			rec_cam = "inlet" if cur < 4 else "outlet"
		else:
			rec_tool = ToolType.SPANNER
			rec_cam = "top"

	# Gently pulse the recommended Tool button when not yet equipped
	var tool_btns := {
		ToolType.SPANNER: _spanner_btn,
		ToolType.WD40: _wd40_btn,
		ToolType.GREASE_GUN: _grease_btn,
		ToolType.IMPACT_DRIVER: _impact_btn,
		ToolType.TORQUE_WRENCH: _torque_btn,
	}
	for k in tool_btns.keys():
		var b: Button = tool_btns[k]
		if not is_instance_valid(b):
			continue
		if int(k) == _active_tool:
			b.modulate = Color(1.0, 0.90, 0.42)
		elif int(k) == rec_tool:
			b.modulate = Color(0.84, 0.90, 0.98).lerp(Color(0.45, 0.98, 1.0), pulse * 0.85)
		else:
			b.modulate = Color(0.80, 0.84, 0.90)

	# Gently pulse the matching View preset button so players can always fan out overlapping bolts
	var cam_btns := {"inlet": _cam_btn_inlet, "full": _cam_btn_full, "top": _cam_btn_top, "outlet": _cam_btn_outlet}
	for cid in cam_btns.keys():
		var cb: Button = cam_btns[cid]
		if not is_instance_valid(cb):
			continue
		if cid == rec_cam:
			cb.modulate = Color(0.85, 0.92, 1.0).lerp(Color(1.0, 0.86, 0.34), pulse * 0.85)
		else:
			cb.modulate = Color(0.80, 0.85, 0.92)

func _draw_turn_guide_ring(center: Vector2, is_ccw: bool, progress: float, label_text: String) -> void:
	var r := 34.0
	var pulse := 0.5 + 0.5 * sin(_anim_time * 8.0)
	_hud_overlay.draw_arc(center, r, 0.0, TAU, 32, Color(0.08, 0.12, 0.18, 0.55), 5.0)
	var start_a := -PI * 0.5
	var end_a := start_a + (-TAU * 0.72 if is_ccw else TAU * 0.72)
	var guide_col := Color(0.40, 0.95, 1.0, 0.65 + 0.35 * pulse)
	_hud_overlay.draw_arc(center, r, start_a, end_a, 28, guide_col, 3.0)
	# Arrowhead at end_a indicating exact drag direction
	var tip := center + Vector2(cos(end_a), sin(end_a)) * r
	var tang := Vector2(sin(end_a), -cos(end_a)) if is_ccw else Vector2(-sin(end_a), cos(end_a))
	var rad := (tip - center).normalized()
	_hud_overlay.draw_colored_polygon(PackedVector2Array([
		tip + tang * 9.0,
		tip - tang * 4.0 + rad * 5.0,
		tip - tang * 4.0 - rad * 5.0,
	]), guide_col)
	if progress > 0.01:
		var prog_end := start_a + (-progress * TAU if is_ccw else progress * TAU)
		_hud_overlay.draw_arc(center, r - 6.0, start_a, prog_end, 28, Color(0.35, 0.98, 0.55), 3.6)
	_hud_overlay.draw_string(ThemeDB.fallback_font, center + Vector2(-46, -r - 8), label_text, HORIZONTAL_ALIGNMENT_CENTER, 92, 11, Color(1.0, 0.95, 0.72))

# ===========================================================================
# REGEN UI & 3D SOOT PARTICLES
# ===========================================================================

func _build_regen_ui() -> void:
	var stats_row := HBoxContainer.new()
	stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_row.add_theme_constant_override("separation", 34)
	_regen_bar_row.add_child(stats_row)

	_temp_label = Label.new()
	_temp_label.add_theme_font_size_override("font_size", 14)
	stats_row.add_child(_temp_label)

	_soot_label = Label.new()
	_soot_label.add_theme_font_size_override("font_size", 14)
	stats_row.add_child(_soot_label)

	_pressure_label = Label.new()
	_pressure_label.add_theme_font_size_override("font_size", 14)
	stats_row.add_child(_pressure_label)

	_temp_bar = Control.new()
	_temp_bar.custom_minimum_size = Vector2(580, 26)
	_temp_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_temp_bar.draw.connect(_draw_temp_bar)
	_regen_bar_row.add_child(_temp_bar)

	_regen_btn = Button.new()
	_regen_btn.custom_minimum_size = Vector2(300, 34)
	_regen_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_regen_btn.focus_mode = Control.FOCUS_NONE
	_regen_btn.text = "HOLD: REGEN THROTTLE (or Space)"
	_regen_btn.button_down.connect(func(): _regen_holding = true)
	_regen_btn.button_up.connect(func(): _regen_holding = false)
	_regen_bar_row.add_child(_regen_btn)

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
# DRAWING: TORQUE BAR & PROJECTED 3D HUD OVERLAY
# ===========================================================================

func _draw_torque_bar() -> void:
	var w := _torque_bar.size.x
	var h := _torque_bar.size.y
	_torque_bar.draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), Color(0.10, 0.12, 0.16), true)
	var g_x := (TORQUE_MIN / TORQUE_OVER) * w
	var g_w := ((TORQUE_MAX - TORQUE_MIN) / TORQUE_OVER) * w
	_torque_bar.draw_rect(Rect2(Vector2(g_x, 2), Vector2(g_w, h - 4)), Color(0.22, 0.68, 0.38, 0.78), true)
	var gold_x := (TORQUE_GOLD_MIN / TORQUE_OVER) * w
	var gold_w := ((TORQUE_GOLD_MAX - TORQUE_GOLD_MIN) / TORQUE_OVER) * w
	_torque_bar.draw_rect(Rect2(Vector2(gold_x, 2), Vector2(gold_w, h - 4)), Color(1.0, 0.84, 0.22, 0.90), true)
	var fill_w := clampf(_torque_val / TORQUE_OVER, 0.0, 1.0) * w
	_torque_bar.draw_rect(Rect2(Vector2(0, 4), Vector2(fill_w, h - 8)), Color(0.35, 0.82, 1.0, 0.85), true)
	_torque_bar.draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), Color(0.45, 0.56, 0.72), false, 1.5)
	_torque_bar.draw_string(ThemeDB.fallback_font, Vector2(10, 18), "TORQUE: %.1f Nm (Target: 40–49.5 Nm  |  Gold: 43.5–46.8 Nm)" % _torque_val, HORIZONTAL_ALIGNMENT_LEFT, 460, 12, Color.WHITE)

func _draw_hud_overlay() -> void:
	var pulse := 0.5 + 0.5 * sin(_anim_time * 6.5)

	if stage == 0:
		# Projected rings for all 8 flange bolts
		for i in range(_bolt_nodes.size()):
			if _bolt_removed[i]:
				continue
			var bp := _bolt_screen_pos(i)
			if bp.x < -100.0:
				continue
			var is_active := (i == _active_bolt_idx) or (i == _hover_bolt_idx)
			var rcol := Color(0.95, 0.48, 0.20) if _bolt_rusty[i] else (Color(0.96, 0.64, 0.22) if _bolt_greased[i] else (Color(0.45, 0.88, 1.0) if _bolt_oiled[i] else Color(0.76, 0.86, 0.96)))
			_hud_overlay.draw_arc(bp, 17.0 if is_active else 12.0, 0.0, TAU, 22, Color(1.0, 0.86, 0.30, 0.92) if is_active else Color(rcol.r, rcol.g, rcol.b, 0.72), 2.4 if is_active else 1.8)
			if _bolt_rusty[i] and _bolt_wd40_soak[i] > 0.01:
				_hud_overlay.draw_arc(bp, 21.0, -PI * 0.5, -PI * 0.5 + _bolt_wd40_soak[i] * TAU, 24, Color(0.40, 0.88, 1.0), 2.8)
			if _bolt_unbolt[i] > 0.01:
				_hud_overlay.draw_arc(bp, 20.0, -PI * 0.5, -PI * 0.5 - _bolt_unbolt[i] * TAU, 24, Color(0.38, 0.96, 0.58), 2.8)

		# Projected rings for both DP sensor nuts / pull tubes
		for i in range(_sensors.size()):
			var sd: Dictionary = _sensors[i]
			if bool(sd["removed"]):
				continue
			if not bool(sd["nut_unscrewed"]):
				var np := _sensor_nut_screen_pos(i)
				if np.x < -100.0:
					continue
				var is_act := (i == _active_sensor_nut_idx) or (i == _hover_sensor_idx)
				var ncol := Color(0.95, 0.48, 0.20) if bool(sd["nut_rusty"]) else Color(1.0, 0.84, 0.32)
				_hud_overlay.draw_arc(np, 18.0 if is_act else 13.0, 0.0, TAU, 22, ncol, 2.5 if is_act else 1.9)
				if bool(sd["nut_rusty"]) and float(sd["nut_soak"]) > 0.01:
					_hud_overlay.draw_arc(np, 22.0, -PI * 0.5, -PI * 0.5 + float(sd["nut_soak"]) * TAU, 22, Color(0.40, 0.88, 1.0), 2.8)
				if float(sd["nut_loosen"]) > 0.01:
					_hud_overlay.draw_arc(np, 21.0, -PI * 0.5, -PI * 0.5 - float(sd["nut_loosen"]) * TAU, 22, Color(0.38, 0.96, 0.58), 2.8)
			else:
				var cp := _sensor_cap_screen_pos(i)
				if cp.x < -100.0:
					continue
				_hud_overlay.draw_arc(cp, 17.0, 0.0, TAU, 22, Color(0.42, 0.94, 1.0, 0.65 + 0.35 * pulse), 2.5)
				_hud_overlay.draw_string(ThemeDB.fallback_font, cp + Vector2(-34, -22 - pulse * 4.0), "↑ PULL UP", HORIZONTAL_ALIGNMENT_LEFT, 90, 11, Color(0.42, 0.94, 1.0))

		# Compact top-left real-life tutorial checklist
		var has_rust := _has_any_rust()
		var rows: Array[Dictionary] = []
		if has_rust:
			rows.append({"done": false, "txt": "1. Spray orange rust (WD-40)", "col": Color(1.0, 0.68, 0.28)})
		var sens_done := 2 - _count_sensors_remaining()
		rows.append({"done": sens_done >= 2, "txt": "Sensors: %d/2 (nut ↺, pull ↑)" % sens_done, "col": Color(0.45, 0.94, 1.0)})
		var l_done := 4 - _count_flange_bolts_remaining(true)
		rows.append({"done": l_done >= 4, "txt": "Inlet Flange: %d/4 bolts ↺" % l_done, "col": Color(0.92, 0.96, 1.0)})
		var r_done := 4 - _count_flange_bolts_remaining(false)
		rows.append({"done": r_done >= 4, "txt": "Outlet Flange: %d/4 bolts ↺" % r_done, "col": Color(0.92, 0.96, 1.0)})
		var box_h := 14.0 + float(rows.size()) * 17.0
		_hud_overlay.draw_rect(Rect2(Vector2(12, 12), Vector2(226, box_h)), Color(0.07, 0.10, 0.15, 0.88), true)
		_hud_overlay.draw_rect(Rect2(Vector2(12, 12), Vector2(226, box_h)), Color(0.42, 0.56, 0.72), false, 1.3)
		for ri in range(rows.size()):
			var rd: Dictionary = rows[ri]
			var prefix := "✓ " if bool(rd["done"]) else "→ "
			var col: Color = Color(0.42, 0.96, 0.58) if bool(rd["done"]) else (rd["col"] as Color)
			_hud_overlay.draw_string(ThemeDB.fallback_font, Vector2(20, 29 + ri * 17), prefix + str(rd["txt"]), HORIZONTAL_ALIGNMENT_LEFT, 212, 11, col)

		# Live CCW turn guide ring around whichever bolt or sensor nut is being unwound
		if _active_bolt_idx != -1 and _active_bolt_idx < _bolt_nodes.size() and not _bolt_removed[_active_bolt_idx]:
			var abp := _bolt_screen_pos(_active_bolt_idx)
			if abp.x > -100.0:
				var pct := int(round(_bolt_unbolt[_active_bolt_idx] * 100.0))
				_draw_turn_guide_ring(abp, true, _bolt_unbolt[_active_bolt_idx], "↺ %d%%" % pct)
		elif _active_sensor_nut_idx != -1 and _active_sensor_nut_idx < _sensors.size():
			var anp := _sensor_nut_screen_pos(_active_sensor_nut_idx)
			if anp.x > -100.0:
				var spct := int(round(float(_sensors[_active_sensor_nut_idx]["nut_loosen"]) * 100.0))
				_draw_turn_guide_ring(anp, true, float(_sensors[_active_sensor_nut_idx]["nut_loosen"]), "↺ %d%%" % spct)

	elif stage == 1:
		var lbl := "REMOVE OLD DPF"
		var bcol := Color(0.96, 0.56, 0.24)
		var hint := "← DRAG LEFT TO SCRAP"
		var prog := _swap_progress
		match _s1_substep:
			1:
				lbl = "SLICE PACKING TAPE"
				bcol = Color(1.0, 0.84, 0.30)
				hint = "⟷ DRAG ACROSS TAPE TO CUT OPEN"
				prog = _tape_cut
				if is_instance_valid(_box_tape_mesh):
					var ts := _node_screen_pos(_box_tape_mesh)
					if ts.x > -100.0:
						_hud_overlay.draw_line(ts - Vector2(125, 0), ts + Vector2(125, 0), Color(1.0, 0.88, 0.30, 0.60 + 0.40 * pulse), 3.0)
			2:
				lbl = "OPEN BOX FLAPS"
				bcol = Color(0.96, 0.78, 0.36)
				var opened_cnt := (1 if _flap_front_open else 0) + (1 if _flap_back_open else 0)
				hint = "CLICK FRONT & BACK FLAPS (%d/2)" % opened_cnt
				prog = float(opened_cnt) / 2.0
				if not _flap_front_open and is_instance_valid(_box_flap_front):
					var fs := _node_screen_pos(_box_flap_front)
					if fs.x > -100.0:
						_hud_overlay.draw_arc(fs, 18.0 + pulse * 4.0, 0.0, TAU, 24, Color(1.0, 0.86, 0.30, 0.92), 2.8)
				if not _flap_back_open and is_instance_valid(_box_flap_back):
					var bs := _node_screen_pos(_box_flap_back)
					if bs.x > -100.0:
						_hud_overlay.draw_arc(bs, 18.0 + pulse * 4.0, 0.0, TAU, 24, Color(1.0, 0.86, 0.30, 0.92), 2.8)
			3:
				lbl = "UNPACK NEW DPF"
				bcol = Color(0.38, 0.92, 0.62)
				hint = "↑ DRAG NEW DPF UP OUT OF BOX"
				prog = _unpack_lift
		var bar := Rect2(Vector2(18, 18), Vector2(226, 26))
		_hud_overlay.draw_rect(bar, Color(0.09, 0.12, 0.17, 0.90), true)
		_hud_overlay.draw_rect(Rect2(bar.position, Vector2(bar.size.x * prog, bar.size.y)), bcol, true)
		_hud_overlay.draw_rect(bar, Color(0.62, 0.72, 0.84), false, 1.5)
		_hud_overlay.draw_string(ThemeDB.fallback_font, bar.position + Vector2(10, 17), "%s: %d%%" % [lbl, int(prog * 100.0)], HORIZONTAL_ALIGNMENT_LEFT, 210, 11, Color.WHITE)
		_hud_overlay.draw_string(ThemeDB.fallback_font, Vector2(VP_SIZE.x * 0.5 - 140, VP_SIZE.y - 42), hint, HORIZONTAL_ALIGNMENT_CENTER, 280, 13, bcol)

	elif stage == 2:
		# Compact top-left Stage 2 checklist
		var b_done := _count_bolts_torqued()
		var s_done := _count_sensors_reinstalled()
		_hud_overlay.draw_rect(Rect2(Vector2(12, 12), Vector2(226, 48)), Color(0.07, 0.10, 0.15, 0.88), true)
		_hud_overlay.draw_rect(Rect2(Vector2(12, 12), Vector2(226, 48)), Color(0.42, 0.56, 0.72), false, 1.3)
		_hud_overlay.draw_string(ThemeDB.fallback_font, Vector2(20, 29), ("%s Bolts Torqued: %d/8 ↻" % [("✓" if b_done >= 8 else "→"), b_done]), HORIZONTAL_ALIGNMENT_LEFT, 212, 11, Color(0.42, 0.96, 0.58) if b_done >= 8 else Color(1.0, 0.86, 0.34))
		_hud_overlay.draw_string(ThemeDB.fallback_font, Vector2(20, 46), ("%s Sensors Refit: %d/2 (↓ & ↻)" % [("✓" if s_done >= 2 else "→"), s_done]), HORIZONTAL_ALIGNMENT_LEFT, 212, 11, Color(0.42, 0.96, 0.58) if s_done >= 2 else Color(0.45, 0.94, 1.0))

		if _active_bolt_idx != -1 and _active_bolt_idx < _bolt_nodes.size():
			var abp := _bolt_screen_pos(_active_bolt_idx)
			if abp.x > -100.0:
				_draw_turn_guide_ring(abp, false, clampf(_torque_val / TORQUE_OVER, 0.0, 1.0), "↻ %.1f Nm" % _torque_val)
		elif _active_sensor_nut_idx != -1 and _active_sensor_nut_idx < _sensors.size():
			var anp := _sensor_nut_screen_pos(_active_sensor_nut_idx)
			if anp.x > -100.0:
				var spct := int(round(float(_sensors[_active_sensor_nut_idx]["nut_tighten"]) * 100.0))
				_draw_turn_guide_ring(anp, false, float(_sensors[_active_sensor_nut_idx]["nut_tighten"]), "↻ %d%%" % spct)

		if not _all_true(_bolt_torqued):
			var cur := _get_current_torque_bolt_idx()
			for i in range(_bolt_nodes.size()):
				var bp := _bolt_screen_pos(i)
				if bp.x < -100.0:
					continue
				if _bolt_torqued[i]:
					var col := Color.GOLD if _bolt_torque_status[i] == 2 else Color(0.32, 0.96, 0.54)
					_hud_overlay.draw_arc(bp, 13.0, 0.0, TAU, 20, col, 2.5)
				elif i == cur:
					_hud_overlay.draw_arc(bp, 18.0 + pulse * 3.0, 0.0, TAU, 24, Color(1.0, 0.86, 0.24, 0.92), 2.8)
					_hud_overlay.draw_string(ThemeDB.fallback_font, bp + Vector2(-17, -24), "NEXT", HORIZONTAL_ALIGNMENT_LEFT, 50, 11, Color.GOLD)
		else:
			for i in range(_sensors.size()):
				var sd: Dictionary = _sensors[i]
				if bool(sd["nut_locked"]):
					continue
				if not bool(sd["seated"]):
					var cp := _sensor_cap_screen_pos(i)
					if cp.x < -100.0:
						continue
					_hud_overlay.draw_arc(cp, 17.0, 0.0, TAU, 22, Color(0.42, 0.94, 1.0, 0.65 + 0.35 * pulse), 2.5)
					_hud_overlay.draw_string(ThemeDB.fallback_font, cp + Vector2(-36, 28 + pulse * 3.0), "↓ PUSH DOWN", HORIZONTAL_ALIGNMENT_LEFT, 96, 11, Color(0.42, 0.94, 1.0))
				else:
					var np := _sensor_nut_screen_pos(i)
					if np.x < -100.0:
						continue
					_hud_overlay.draw_arc(np, 17.0, 0.0, TAU, 22, Color(1.0, 0.84, 0.25, 0.65 + 0.35 * pulse), 2.6)
					if float(sd["nut_tighten"]) > 0.01:
						_hud_overlay.draw_arc(np, 22.0, -PI * 0.5, -PI * 0.5 + float(sd["nut_tighten"]) * TAU, 22, Color(0.38, 0.96, 0.58), 2.8)
					_hud_overlay.draw_string(ThemeDB.fallback_font, np + Vector2(-28, -22), "TIGHTEN ↻", HORIZONTAL_ALIGNMENT_LEFT, 82, 11, Color.GOLD)

	# Sparks, WD-40 mist & copper grease particles
	for p in _particles:
		var a := clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
		var c: Color = p["color"]
		c.a *= a
		_hud_overlay.draw_circle(p["pos"] as Vector2, float(p["size"]), c)

	if _flash_alpha > 0.01:
		var fc := _flash_color
		fc.a = _flash_alpha * 0.30
		_hud_overlay.draw_rect(Rect2(Vector2.ZERO, VP_SIZE), fc, true)

	_hud_overlay.draw_string(ThemeDB.fallback_font, Vector2(VP_SIZE.x - 270, VP_SIZE.y - 10), "Pinch / scroll to zoom • Right-drag to orbit", HORIZONTAL_ALIGNMENT_RIGHT, 262, 11, Color(0.70, 0.78, 0.88, 0.68))

# ===========================================================================
# COMPLETION & CANCEL
# ===========================================================================

func _finish_minigame() -> void:
	if finished:
		return
	finished = true
	_apply_dpf_visual_state(false, 0.0)
	_cancel_btn.disabled = true
	Global.play_sound("chime", 0.05)
	_trigger_flash(Color(0.32, 0.96, 0.52), 0.70)
	_set_feedback("DPF Regen complete ✓! Differential backpressure clean at 11 mbar.", Color.GOLD)
	await get_tree().create_timer(0.65).timeout
	completed.emit(misses)
	queue_free()

func _on_cancel_pressed() -> void:
	if finished:
		return
	finished = true
	cancelled.emit()
	queue_free()
