extends SubViewportContainer

signal dirt_scrub_progress(spot_index: int, new_health: float, is_completed: bool, screen_pos: Vector2)
signal scrub_blocked(reason: String)
signal polish_progress(new_polish: float, is_completed: bool, screen_pos: Vector2)
signal polish_blocked(reason: String)
signal part_marker_clicked(part_name: String)
signal lift_arms_changed(aligned_count: int, arm_states: Dictionary)
signal lift_damage_occurred(damage_info: Dictionary)
signal lift_setup_required(aligned_count: int)
signal bay_switch_requested(bay_index: int)
signal computer_clicked()

const GARAGE_MODEL_PATH := "res://models/garage_bay.glb"
const COMPUTER_DESK_MODEL_PATH := "res://models/computer_desk.glb"
const COMPUTER_DESK_POS := Vector3(4.05, 0.0, -6.96)
const SPONGE_MODEL_PATH := "res://models/sponge.glb"
const ENGINE_BAY_ICE_MODEL_PATH := "res://models/engine_bay_ice.glb"
const ENGINE_BAY_EV_MODEL_PATH := "res://models/engine_bay_ev.glb"
const OIL_SUMP_MODEL_PATH := "res://models/oil_sump.glb"
const DPF_FILTER_MODEL_PATH := "res://models/dpf_filter.glb"
const EXHAUST_BACKBOX_MODEL_PATH := "res://models/exhaust_backbox.glb"
const EXHAUST_MIDPIPE_MODEL_PATH := "res://models/exhaust_midpipe.glb"
const EXHAUST_FIT_BY_BODY := {
	"hatchback": {"exhaust_y": 0.19, "dpf_z": 0.10, "mp_scale_z": 0.88},
	"coupe": {"exhaust_y": 0.17, "dpf_z": 0.15, "mp_scale_z": 1.00},
	"sedan": {"exhaust_y": 0.19, "dpf_z": 0.16, "mp_scale_z": 1.04},
	"insignia": {"exhaust_y": 0.19, "dpf_z": 0.16, "mp_scale_z": 1.06},
	"jimny": {"exhaust_y": 0.28, "dpf_z": 0.05, "mp_scale_z": 0.84},
	"ford_ka": {"exhaust_y": 0.20, "dpf_z": 0.08, "mp_scale_z": 0.86},
	"chrysler_300c": {"exhaust_y": 0.19, "dpf_z": 0.18, "mp_scale_z": 1.12},
	"audi_etron": {"exhaust_y": 0.17, "dpf_z": 0.16, "mp_scale_z": 1.06},
	"citroen_c1": {"exhaust_y": 0.19, "dpf_z": 0.06, "mp_scale_z": 0.80},
	"van": {"exhaust_y": 0.25, "dpf_z": 0.15, "mp_scale_z": 1.18},
}
const BODY_MODEL_PATHS := {
	"hatchback": "res://models/hatchback.glb",
	"coupe": "res://models/coupe.glb",
	"sedan": "res://models/sedan.glb",
	"insignia": "res://models/vauxhall_insignia.glb",
	"jimny": "res://models/suzuki_jimny.glb",
	"ford_ka": "res://models/ford_ka.glb",
	"chrysler_300c": "res://models/chrysler_300c.glb",
	"audi_etron": "res://models/audi_etron.glb",
	"citroen_c1": "res://models/citroen_c1.glb",
	"van": "res://models/van.glb",
}

const DIRT_VARIANT_COUNT := 6
const DIRT_MASK_SIZE := 128
const DIRT_COMPLETE_THRESHOLD := 0.14
const SPONGE_BRUSH_RADIUS_M := 0.145
const SPONGE_BASE_SURFACE_OFFSET := 0.004

# Visual render layers (bitmasks) for strict decal isolation
const LAYER_DEFAULT := 1 << 0
const LAYER_HOOD := 1 << 1
const LAYER_EXTERIOR_BODY := 1 << 2

# Physics collision layer dedicated to 3D sponge raycasting
const COLLISION_LAYER_CAR_SURFACE := 1 << 4
# Physics collision layer dedicated to interactive workshop computer desk
const COLLISION_LAYER_COMPUTER := 1 << 5

const HINT_DEFAULT := "Drag: Rotate  |  Scroll: Zoom  |  Click Glowing Dot: Repair  |  Set Lift Arms Before Raising"
const HINT_SPONGE := "Left-Drag on Car: Scrub Dirt  |  Right-Drag: Rotate Camera  |  Scroll: Zoom"
const HINT_POLISHER := "Left-Drag on Paint: Buff & Polish  |  Right-Drag: Rotate Camera  |  Scroll: Zoom"
const HINT_LIFT_ARMS := "Left-Drag Lift Pads under the 4 glowing jacking points  |  Right-Drag: Rotate Camera  |  Scroll: Zoom"

const MIN_ARM_LEN := 0.72
const MAX_ARM_LEN := 1.38
const OUTER_SLEEVE_LEN := 0.72
const INNER_BEAM_LEN := 0.70
const ARM_BASE_Y := 0.09
const PAD_REST_TOP_Y := 0.141
const JACK_ALIGN_RADIUS := 0.115
const JACK_SNAP_RADIUS := 0.095
const LIFT_CONTACT_PHASE := 0.16

const ARM_PIVOTS := {
	"FL": {"pos": Vector3(-1.50, ARM_BASE_Y, -0.17), "side": -1, "end": -1, "stowed_yaw": deg_to_rad(78.0), "stowed_len": 0.74, "min_yaw": deg_to_rad(-18.0), "max_yaw": deg_to_rad(82.0), "wrap_right": false, "label": "Front-Left"},
	"RL": {"pos": Vector3(-1.50, ARM_BASE_Y,  0.07), "side": -1, "end":  1, "stowed_yaw": deg_to_rad(-78.0), "stowed_len": 0.74, "min_yaw": deg_to_rad(-82.0), "max_yaw": deg_to_rad(18.0), "wrap_right": false, "label": "Rear-Left"},
	"FR": {"pos": Vector3( 1.50, ARM_BASE_Y, -0.17), "side":  1, "end": -1, "stowed_yaw": deg_to_rad(102.0), "stowed_len": 0.74, "min_yaw": deg_to_rad(98.0), "max_yaw": deg_to_rad(198.0), "wrap_right": true, "label": "Front-Right"},
	"RR": {"pos": Vector3( 1.50, ARM_BASE_Y,  0.07), "side":  1, "end":  1, "stowed_yaw": deg_to_rad(258.0), "stowed_len": 0.74, "min_yaw": deg_to_rad(162.0), "max_yaw": deg_to_rad(262.0), "wrap_right": true, "label": "Rear-Right"},
}

const JACK_POINTS_BY_BODY := {
	"hatchback": {"x": 0.72, "z_front": -0.72, "z_rear": 0.72, "chassis_y": 0.20, "half_w": 0.87, "half_l": 1.95},
	"coupe": {"x": 0.76, "z_front": -0.82, "z_rear": 0.82, "chassis_y": 0.18, "half_w": 0.91, "half_l": 2.15},
	"sedan": {"x": 0.74, "z_front": -0.86, "z_rear": 0.86, "chassis_y": 0.20, "half_w": 0.88, "half_l": 2.21},
	"insignia": {"x": 0.78, "z_front": -0.88, "z_rear": 0.88, "chassis_y": 0.17, "half_w": 0.95, "half_l": 2.42},
	"jimny": {"x": 0.68, "z_front": -0.68, "z_rear": 0.68, "chassis_y": 0.28, "half_w": 0.89, "half_l": 1.84},
	"ford_ka": {"x": 0.70, "z_front": -0.70, "z_rear": 0.70, "chassis_y": 0.20, "half_w": 0.95, "half_l": 1.94},
	"chrysler_300c": {"x": 0.82, "z_front": -0.92, "z_rear": 0.92, "chassis_y": 0.19, "half_w": 1.10, "half_l": 2.52},
	"audi_etron": {"x": 0.80, "z_front": -0.90, "z_rear": 0.90, "chassis_y": 0.16, "half_w": 1.07, "half_l": 2.49},
	"citroen_c1": {"x": 0.68, "z_front": -0.66, "z_rear": 0.66, "chassis_y": 0.18, "half_w": 0.95, "half_l": 1.74},
	"van": {"x": 0.80, "z_front": -0.98, "z_rear": 0.98, "chassis_y": 0.32, "half_w": 0.96, "half_l": 2.36},
}

const BODY_MODEL_OFFSETS := {
	"insignia": Vector3(0.0, -0.025, 0.0),
}

var current_body_type: String = "hatchback"

const PAINT_PALETTE: Array[Color] = [
	Color("#1E5AA8"), # Metallic Blue
	Color("#B82525"), # Racing Red
	Color("#1F5A38"), # British Racing Green
	Color("#C4CBD2"), # Silver
	Color("#E8ECEF"), # Pearl White
	Color("#434A54"), # Gunmetal Grey
	Color("#C85A17"), # Burnt Orange
	Color("#D4A017"), # Mustard Yellow
]

const PAINT_NAMES: Array[String] = [
	"Metallic Blue",
	"Racing Red",
	"British Racing Green",
	"Silver",
	"Pearl White",
	"Gunmetal Grey",
	"Burnt Orange",
	"Mustard Yellow",
]

const WHEEL_STYLES := {
	"stock": {
		"name": "Stock Silver Alloys",
		"rim_color": Color("#C2C8CE"),
		"rim_metallic": 0.78,
		"rim_roughness": 0.28,
		"caliper_color": Color("#7A8087"),
		"scale": 1.0,
	},
	"sport_black": {
		"name": "Gloss Black Sport",
		"rim_color": Color("#1E2228"),
		"rim_metallic": 0.72,
		"rim_roughness": 0.20,
		"caliper_color": Color("#DC2626"),
		"scale": 1.04,
	},
	"bronze_rally": {
		"name": "Matte Bronze Rally",
		"rim_color": Color("#8B6336"),
		"rim_metallic": 0.85,
		"rim_roughness": 0.34,
		"caliper_color": Color("#EAB308"),
		"scale": 1.04,
	},
	"chrome_vip": {
		"name": "Mirror Chrome VIP",
		"rim_color": Color("#E5EAF0"),
		"rim_metallic": 0.96,
		"rim_roughness": 0.08,
		"caliper_color": Color("#2563EB"),
		"scale": 1.05,
	},
}

const PART_ZONE_CONFIG := {
	# Engine bay parts (relative to engine_bay_node local space)
	"water_pump": {"zone": "engine_bay", "offset": Vector3(0.14, 0.16, -0.22)},
	"ignition_coils": {"zone": "engine_bay", "offset": Vector3(0.0, 0.27, 0.02)},
	"timing_chain": {"zone": "engine_bay", "offset": Vector3(0.0, 0.15, -0.22)},
	"map_sensor": {"zone": "engine_bay", "offset": Vector3(-0.24, 0.21, -0.06)},
	"boost_solenoid_wiring": {"zone": "engine_bay", "offset": Vector3(0.24, 0.21, -0.08)},
	"pcv_valve": {"zone": "engine_bay", "offset": Vector3(-0.14, 0.25, 0.10)},
	"spark_plugs": {"zone": "engine_bay", "offset": Vector3(0.08, 0.27, 0.12)},
	"alternator_loom": {"zone": "engine_bay", "offset": Vector3(-0.28, 0.17, -0.16)},
	"egr_valve": {"zone": "engine_bay", "offset": Vector3(-0.18, 0.19, 0.18)},
	"glow_plug_harness": {"zone": "engine_bay", "offset": Vector3(0.16, 0.23, 0.04)},
	"onboard_charger": {"zone": "engine_bay", "offset": Vector3(0.0, 0.25, 0.02)},
	"hv_contactor_relay": {"zone": "engine_bay", "offset": Vector3(-0.34, 0.20, 0.05)},
	# Undercarriage parts (in car_holder local space beneath chassis)
	"exhaust_backbox": {"zone": "undercarriage", "offset": Vector3(0.26, 0.22, 1.48)},
	"dpf_filter": {"zone": "undercarriage", "offset": Vector3(0.0, 0.22, 0.15)},
	"lambda_sensor": {"zone": "undercarriage", "offset": Vector3(-0.14, 0.24, -0.35)},
	"oxygen_sensor_loom": {"zone": "undercarriage", "offset": Vector3(0.14, 0.24, -0.55)},
	"clutch_assembly": {"zone": "undercarriage", "offset": Vector3(0.0, 0.26, -0.78)},
	"haldex_pump": {"zone": "undercarriage", "offset": Vector3(0.0, 0.24, 1.02)},
	"brake_lines": {"zone": "undercarriage", "offset": Vector3(-0.52, 0.24, 0.28)},
	"front_upper_control_arm": {"zone": "undercarriage", "offset": Vector3(-0.66, 0.34, -1.16)},
	"abs_sensor_wiring": {"zone": "undercarriage", "offset": Vector3(0.66, 0.34, -1.16)},
}

static func get_part_zone(part_name: String) -> String:
	if PART_ZONE_CONFIG.has(part_name):
		return str(PART_ZONE_CONFIG[part_name]["zone"])
	return "engine_bay"

var sub_viewport: SubViewport
var world_root: Node3D
var car_holder: Node3D
var garage_instance: Node3D = null
var _other_bay_cars_root: Node3D = null
var computer_desk_node: Node3D = null
var _computer_screen_mat: StandardMaterial3D = null
var _computer_desk_light: OmniLight3D = null
var _computer_hovered: bool = false
var _computer_has_notif: bool = false
var _computer_unread_msgs: int = 0
var _computer_unread_deliveries: int = 0
var car_instance: Node3D = null
var camera: Camera3D
var hint_label: Label
var lift_btn: Button
var lift_arms_btn: Button
var stow_arms_btn: Button
var hood_btn: Button
var reset_cam_btn: Button

# Interactive lift state
var lift_raised: bool = false
var lift_progress: float = 0.0 # 0.0 down -> 1.0 raised
const LIFT_HEIGHT := 1.42
var lift_moving_nodes: Array = [] # Array of { "node": Node3D, "base_y": float }
var lift_arm_mode: bool = false
var lift_arms: Dictionary = {} # corner -> dict
var jack_point_markers: Dictionary = {} # corner -> dict
var _dragging_arm: String = ""
var _hovered_arm: String = ""
var _bad_lift_anim_time: float = 0.0
var _bad_lift_tilt_dir := Vector2.ZERO
var _bad_lift_flash_timer: float = 0.0
var _bad_lift_corners: Array = []
var _lift_arms_root: Node3D = null
var _jack_markers_root: Node3D = null

# Interactive hood + engine/EV bay state
var hood_open: bool = false
var hood_progress: float = 0.0 # 0.0 closed -> 1.0 open
var hood_pivot: Node3D = null
var hood_mi: MeshInstance3D = null
var body_mi: MeshInstance3D = null
var glass_mi: MeshInstance3D = null
var hood_base_rot_x: float = 0.0
var engine_bay_node: Node3D = null
var oil_drain_plug_node: Node3D = null
var dpf_filter_node: Node3D = null
var exhaust_backbox_node: Node3D = null
var exhaust_midpipe_node: Node3D = null
var undercarriage_assembly_node: Node3D = null
var _undercarriage_light: OmniLight3D = null
var _exhaust_backbox_mats: Array[StandardMaterial3D] = []
var current_fuel_type: String = "ice"

# Visual fluid component highlights
var fluid_meshes: Dictionary = {} # key -> { "node": MeshInstance3D, "mat": StandardMaterial3D, "base_color": Color }
var _active_fluid_name: String = ""
var _active_fluid_action: String = ""
var _fluid_fx_cooldown: float = 0.0

# Cached paint, polish & wheel state
var _current_paint_idx: int = 0
var _current_polish: float = 0.40
var _current_wheel_style: String = "stock"
var _last_polish_emit_step: float = 0.0

# Real 3D vehicle lights & exhaust emissions
var _headlight_mats: Array[StandardMaterial3D] = []
var _taillight_mats: Array[StandardMaterial3D] = []
var _headlight_spots: Array[SpotLight3D] = []
var _taillight_omnis: Array[OmniLight3D] = []
var _exhaust_tip_node: Node3D = null
var _lights_stage: int = 0 # 0=OFF, 1=ACC, 2=ON, 3=RUNNING
var _lights_faulty: bool = false
var _exhaust_active: bool = false
var _exhaust_kind: String = "clean"
var _exhaust_intensity: float = 1.0
var _exhaust_spawn_timer: float = 0.0
var _exhaust_pool: Array[Dictionary] = []

# Cached exact surface triangles for deterministic decal placement
# Each entry: { "a": Vector3, "b": Vector3, "c": Vector3, "n": Vector3 }
var hood_tris: Array = []
var body_tris: Array = []
var hood_aabb: AABB = AABB()
var body_aabb: AABB = AABB()
var hood_rest_to_car: Transform3D = Transform3D.IDENTITY

# Click detection (distinguish click vs orbit drag)
var _left_press_pos := Vector2.ZERO
var _left_dragged: bool = false

# Orbit camera state
var orbit_target := Vector3(0.0, 0.85, 0.0)
var target_orbit_offset := Vector3.ZERO
var current_orbit_offset := Vector3.ZERO
var target_yaw: float = deg_to_rad(38.0)
var target_pitch: float = deg_to_rad(22.0)
var target_distance: float = 5.4
var current_yaw: float = deg_to_rad(38.0)
var current_pitch: float = deg_to_rad(22.0)
var current_distance: float = 5.4

const MIN_PITCH := deg_to_rad(8.0)
const MIN_PITCH_LIFTED := deg_to_rad(-24.0)
const MAX_PITCH := deg_to_rad(70.0)
const MIN_DISTANCE := 2.4
const MAX_DISTANCE := 7.2

# Inner wall bounds for all 4 walls, floor, and ceiling
# Camera X limits are shifted per active bay (see _setup_models)
var CAM_MIN_X := -7.25
var CAM_MAX_X :=  7.25
const GARAGE_HALF_WIDTH := 8.0
const BAY_X_OFFSETS := [0.0, 4.6, -4.6]
const CAM_MIN_Z := -6.75
const CAM_MAX_Z :=  6.75
const CAM_MIN_Y :=  0.45
const CAM_MAX_Y :=  4.15

# Sponge / polisher & scrubbing state
var sponge_active: bool = false
var polisher_active: bool = false
var _can_scrub_supplies: bool = true
var _can_scrub_energy: bool = true
var _can_polish_energy: bool = true
var _brush_radius_mult: float = 1.0
var _is_orbiting: bool = false
var _is_scrubbing: bool = false
var _sponge_root: Node3D = null
var _sponge_model: Node3D = null
var _sponge_target_pos: Vector3 = Vector3.ZERO
var _sponge_target_basis: Basis = Basis.IDENTITY
var _sponge_target_scale: Vector3 = Vector3.ONE
var _sponge_visible_target: bool = false
var _sponge_wiggle_phase: float = 0.0
var _last_hit_pos: Vector3 = Vector3.ZERO
var _last_hit_normal: Vector3 = Vector3.UP
var _last_hit_panel: String = ""
var _has_prev_hit: bool = false
var _last_bubble_pos: Vector3 = Vector3.ZERO
var _blocked_notify_cooldown: float = 0.0

# Lightweight 3D foam bubbles & sparkle pools
var _bubble_pool: Array = []
var _bubble_cursor: int = 0
var _sparkle_pool: Array = []
var _sparkle_cursor: int = 0

# Radial tool HUD overlay & buffer sweet spot state
var _tool_hud_overlay: Control = null
var _tool_hud_pos: Vector2 = Vector2.ZERO
var _tool_hud_active: bool = false
var _tool_hud_progress: float = 0.0
var _tool_hud_label: String = ""
var _tool_hud_sweet: bool = false
var _tool_hud_slow: bool = false
var _smoothed_stroke_speed: float = 0.0
var _slow_polish_timer: float = 0.0
var _last_hud_scrub_time: float = 0.0

var _bob_time: float = 0.0

# Cached PBR dirt variant assets
var _dirt_variants: Array = []

var part_markers: Dictionary = {} # part_name -> { "node": MeshInstance3D, "base_pos": Vector3, "mat": StandardMaterial3D, "zone": String, "discovered": bool, "status_text": String }
var _hovered_part: String = ""
var _marker_tooltip: PanelContainer = null
var _marker_tooltip_label: Label = null
var dirt_decals: Array = [] # Array of decal entries

func _ready() -> void:
	stretch = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_exited.connect(_on_viewport_mouse_exited)

	sub_viewport = SubViewport.new()
	sub_viewport.name = "WorkshopSubViewport"
	sub_viewport.msaa_3d = Viewport.MSAA_4X
	sub_viewport.handle_input_locally = false
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub_viewport.own_world_3d = true
	add_child(sub_viewport)

	world_root = Node3D.new()
	world_root.name = "WorldRoot"
	sub_viewport.add_child(world_root)

	_load_dirt_assets()
	_setup_environment()
	_setup_lights()
	_setup_models()
	_setup_sponge_model()
	_setup_fx_pools()
	_setup_camera()
	_setup_toolbar_overlay()
	_setup_bay_switcher_overlay()
	_setup_hint_overlay()
	_setup_marker_tooltip()
	_setup_tool_hud_overlay()
	_apply_camera_transform()

func _load_dirt_assets() -> void:
	_dirt_variants.clear()
	for i in range(DIRT_VARIANT_COUNT):
		var alb_path := "res://textures/dirt/dirt_%d_albedo.png" % i
		var nrm_path := "res://textures/dirt/dirt_%d_normal.png" % i
		var orm_path := "res://textures/dirt/dirt_%d_orm.png" % i
		if not ResourceLoader.exists(alb_path):
			push_warning("Missing dirt texture: " + alb_path)
			continue
		var alb_tex := load(alb_path) as Texture2D
		var nrm_tex := load(nrm_path) as Texture2D if ResourceLoader.exists(nrm_path) else null
		var orm_tex := load(orm_path) as Texture2D if ResourceLoader.exists(orm_path) else null
		if not alb_tex:
			continue
		var img := alb_tex.get_image()
		if not img:
			continue
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(DIRT_MASK_SIZE, DIRT_MASK_SIZE, Image.INTERPOLATE_BILINEAR)

		var base_bytes := img.get_data()
		var pixel_count := DIRT_MASK_SIZE * DIRT_MASK_SIZE
		var base_alpha := PackedFloat32Array()
		base_alpha.resize(pixel_count)
		var alpha_sum := 0.0
		for p in range(pixel_count):
			var a := float(base_bytes[p * 4 + 3]) / 255.0
			base_alpha[p] = a
			alpha_sum += a

		_dirt_variants.append({
			"base_bytes": base_bytes,
			"base_alpha": base_alpha,
			"initial_alpha_sum": maxf(alpha_sum, 1.0),
			"tex_normal": nrm_tex,
			"tex_orm": orm_tex,
		})

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#161B22")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.80, 0.84, 0.90)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.12

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	world_root.add_child(world_env)

func _setup_lights() -> void:
	var key_light := DirectionalLight3D.new()
	key_light.name = "KeyLight"
	key_light.shadow_enabled = true
	key_light.light_energy = 1.1
	key_light.light_color = Color(1.0, 0.98, 0.95)
	key_light.rotation_degrees = Vector3(-45.0, 35.0, 0.0)
	world_root.add_child(key_light)

	for pos in [Vector3(-1.4, 4.0, 0.0), Vector3(1.4, 4.0, 0.0)]:
		var shop_light := OmniLight3D.new()
		shop_light.position = pos
		shop_light.omni_range = 14.0
		shop_light.light_energy = 2.0
		shop_light.light_color = Color(0.95, 0.97, 1.0)
		world_root.add_child(shop_light)

	var fill_light := OmniLight3D.new()
	fill_light.position = Vector3(3.8, 2.8, 4.2)
	fill_light.omni_range = 15.0
	fill_light.light_energy = 1.1
	fill_light.light_color = Color(1.0, 0.95, 0.88)
	world_root.add_child(fill_light)

	_undercarriage_light = OmniLight3D.new()
	_undercarriage_light.name = "UndercarriageWorkLight"
	_undercarriage_light.position = Vector3(0.0, 0.55, 0.15)
	_undercarriage_light.omni_range = 6.5
	_undercarriage_light.light_energy = 0.0
	_undercarriage_light.light_color = Color(0.90, 0.95, 1.0)
	world_root.add_child(_undercarriage_light)

func _setup_models() -> void:
	if ResourceLoader.exists(GARAGE_MODEL_PATH):
		var garage_res := load(GARAGE_MODEL_PATH) as PackedScene
		if garage_res:
			garage_instance = garage_res.instantiate() as Node3D
			garage_instance.name = "GarageBay"
			world_root.add_child(garage_instance)
			_set_layers_recursive(garage_instance, LAYER_DEFAULT)
			_apply_active_bay_layout()
			_setup_other_bay_cars()
			_setup_computer_desk()
			_cache_lift_nodes(garage_instance)
			_setup_dynamic_lift_arms()
	else:
		push_warning("Missing garage model: " + GARAGE_MODEL_PATH)

	car_holder = Node3D.new()
	car_holder.name = "CarHolder"
	world_root.add_child(car_holder)

	set_vehicle_body_type(current_body_type)

# The garage model holds up to 3 bays side by side. Gameplay always happens at the
# world origin, so the room is slid so the active bay sits there. Bays that are not
# unlocked yet are hidden; the active bay's static decor is hidden because the live
# lift/pad (moved into that slot) replaces it.
func _apply_active_bay_layout() -> void:
	var active := clampi(Global.active_bay_index, 0, BAY_X_OFFSETS.size() - 1)
	var bx: float = BAY_X_OFFSETS[active]
	garage_instance.position.x = -bx
	CAM_MIN_X = -GARAGE_HALF_WIDTH - bx + 0.75
	CAM_MAX_X = GARAGE_HALF_WIDTH - bx - 0.75
	for node_name in ["TwoPostLift", "BayCenterPad", "BayLine_Back", "BayLine_Front", "BayLine_Left", "BayLine_Right"]:
		var n := garage_instance.find_child(node_name, true, false) as Node3D
		if n:
			n.position.x += bx
	for i in range(BAY_X_OFFSETS.size()):
		var deco := garage_instance.find_child("BayStatic_%d" % (i + 1), true, false) as Node3D
		if deco:
			deco.visible = i < Global.garage_capacity and i != active

func _setup_other_bay_cars() -> void:
	if is_instance_valid(_other_bay_cars_root):
		_other_bay_cars_root.queue_free()
		_other_bay_cars_root = null
	if not is_instance_valid(garage_instance):
		return

	_other_bay_cars_root = Node3D.new()
	_other_bay_cars_root.name = "OtherBayCars"
	garage_instance.add_child(_other_bay_cars_root)

	var max_bays := mini(Global.garage_capacity, BAY_X_OFFSETS.size())
	for i in range(max_bays):
		if i == Global.active_bay_index:
			continue
		if i >= Global.garage_cars.size():
			continue
		var car: Dictionary = Global.garage_cars[i]
		if car.is_empty():
			continue

		var bx: float = BAY_X_OFFSETS[i]

		var bay_light := OmniLight3D.new()
		bay_light.position = Vector3(bx, 3.85, 0.0)
		bay_light.omni_range = 10.0
		bay_light.light_energy = 1.25
		bay_light.light_color = Color(0.95, 0.97, 1.0)
		_other_bay_cars_root.add_child(bay_light)

		var body_type := detect_model_key(car)
		var path: String = BODY_MODEL_PATHS.get(body_type, BODY_MODEL_PATHS["hatchback"])
		if not ResourceLoader.exists(path):
			continue
		var car_res := load(path) as PackedScene
		if not car_res:
			continue
		var parked := car_res.instantiate() as Node3D
		parked.name = "ParkedCar_Bay%d" % (i + 1)
		var model_offset: Vector3 = BODY_MODEL_OFFSETS.get(body_type, Vector3.ZERO)
		parked.position = Vector3(bx, 0.0, 0.0) + model_offset
		_other_bay_cars_root.add_child(parked)
		_set_layers_recursive(parked, LAYER_DEFAULT)

		var fallback_idx := absi(str(car.get("id", "0")).hash()) % PAINT_PALETTE.size()
		var color_idx := clampi(int(car.get("paint_color_idx", fallback_idx)), 0, PAINT_PALETTE.size() - 1)
		var polish := clampf(float(car.get("paint_polish", 0.40)), 0.0, 1.0)
		_apply_paint_recursive(parked, PAINT_PALETTE[color_idx], polish)

		var wheel_style := str(car.get("wheel_style", "stock"))
		if not WHEEL_STYLES.has(wheel_style):
			wheel_style = "stock"
		_apply_wheel_style_recursive(parked, WHEEL_STYLES[wheel_style])

func _setup_sponge_model() -> void:
	_sponge_root = Node3D.new()
	_sponge_root.name = "ActiveSponge3D"
	_sponge_root.visible = false
	world_root.add_child(_sponge_root)

	if ResourceLoader.exists(SPONGE_MODEL_PATH):
		var sponge_res := load(SPONGE_MODEL_PATH) as PackedScene
		if sponge_res:
			_sponge_model = sponge_res.instantiate() as Node3D
			_sponge_model.name = "SpongeMesh"
			_set_layers_recursive(_sponge_model, LAYER_DEFAULT)
			_sponge_root.add_child(_sponge_model)
			return

	# Procedural fallback if GLB missing
	var fallback := Node3D.new()
	var foam := BoxMesh.new()
	foam.size = Vector3(0.17, 0.044, 0.10)
	var foam_mat := StandardMaterial3D.new()
	foam_mat.albedo_color = Color("#F0BA1A")
	foam_mat.roughness = 0.94
	foam.material = foam_mat
	var foam_mi := MeshInstance3D.new()
	foam_mi.mesh = foam
	foam_mi.position.y = 0.022
	foam_mi.layers = LAYER_DEFAULT
	fallback.add_child(foam_mi)

	var pad := BoxMesh.new()
	pad.size = Vector3(0.165, 0.018, 0.095)
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color("#14704C")
	pad_mat.roughness = 0.88
	pad.material = pad_mat
	var pad_mi := MeshInstance3D.new()
	pad_mi.mesh = pad
	pad_mi.position.y = 0.053
	pad_mi.layers = LAYER_DEFAULT
	fallback.add_child(pad_mi)
	_sponge_model = fallback
	_sponge_root.add_child(_sponge_model)

func _setup_fx_pools() -> void:
	var fx_root := Node3D.new()
	fx_root.name = "CleaningFXPool"
	world_root.add_child(fx_root)

	var bubble_mesh := SphereMesh.new()
	bubble_mesh.radius = 1.0
	bubble_mesh.height = 2.0
	bubble_mesh.radial_segments = 10
	bubble_mesh.rings = 6

	for i in range(44):
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.95, 0.98, 1.0, 0.66)
		mat.roughness = 0.16
		mat.metallic = 0.0
		var mi := MeshInstance3D.new()
		mi.mesh = bubble_mesh
		mi.material_override = mat
		mi.layers = LAYER_DEFAULT
		mi.visible = false
		fx_root.add_child(mi)
		_bubble_pool.append({
			"node": mi,
			"mat": mat,
			"life": 0.0,
			"max_life": 0.6,
			"vel": Vector3.ZERO,
			"base_scale": 0.015,
		})

	var sparkle_mesh := SphereMesh.new()
	sparkle_mesh.radius = 1.0
	sparkle_mesh.height = 2.0
	sparkle_mesh.radial_segments = 8
	sparkle_mesh.rings = 4

	for i in range(18):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.72, 0.98, 1.0, 0.95)
		var mi := MeshInstance3D.new()
		mi.mesh = sparkle_mesh
		mi.material_override = mat
		mi.layers = LAYER_DEFAULT
		mi.visible = false
		fx_root.add_child(mi)
		_sparkle_pool.append({
			"node": mi,
			"mat": mat,
			"life": 0.0,
			"max_life": 0.5,
			"vel": Vector3.ZERO,
			"base_scale": 0.02,
		})

static func detect_body_type(car: Dictionary) -> String:
	var model_str := str(car.get("model", car.get("name", ""))).to_lower()
	for kw in ["transit", "vivaro", "berlingo", "sprinter", "transporter", "ducato", "van", "hilux", "l200", "ranger"]:
		if model_str.contains(kw):
			return "van"
	for kw in ["coup", "tt", "350z", "370z", "gt86", "brz", "mx-5", "rx-8", "s2000", "mustang", "911", "boxster", "f-type", "corvette", "camaro", "rc f", "slk", "m3", "scirocco"]:
		if model_str.contains(kw):
			return "coupe"
	for kw in ["model 3", "model s", "model y", "model x", "insignia", "c220", "e350", "a4", "passat", "mondeo", "octavia", "superb", "xf", "is250", "giulia", "v70", "range rover", "cayenne", "macan", "discovery", "freelander", "evoque", "defender", "qashqai", "cx-5", "forester", "tucson", "sportage", "duster", "wrangler", "renegade", "300c", "9-3", "e-tron", "xc90", "i-pace", "taycan"]:
		if model_str.contains(kw):
			return "sedan"
	return "hatchback"

static func detect_model_key(car: Dictionary) -> String:
	var model_str := str(car.get("model", car.get("name", ""))).to_lower()
	if model_str.contains("insignia"):
		return "insignia"
	if model_str.contains("jimny"):
		return "jimny"
	if (model_str.contains("ford") and model_str.contains("ka")) or model_str.begins_with("ka ") or model_str.contains(" ka "):
		return "ford_ka"
	if model_str.contains("300c"):
		return "chrysler_300c"
	if model_str.contains("e-tron"):
		return "audi_etron"
	if (model_str.contains("citroen") and model_str.contains("c1")) or model_str.begins_with("c1 ") or model_str.contains(" c1 "):
		return "citroen_c1"
	return detect_body_type(car)

func set_vehicle_body_type(body_type: String) -> void:
	var resolved := body_type if BODY_MODEL_PATHS.has(body_type) else "hatchback"
	if is_instance_valid(car_instance) and resolved == current_body_type:
		return
	current_body_type = resolved
	_clear_dirt_decals()
	if is_instance_valid(car_instance):
		car_instance.queue_free()
		car_instance = null
	hood_mi = null
	body_mi = null
	glass_mi = null
	hood_pivot = null

	var path: String = BODY_MODEL_PATHS[current_body_type]
	if ResourceLoader.exists(path):
		var car_res := load(path) as PackedScene
		if car_res:
			car_instance = car_res.instantiate() as Node3D
			car_instance.name = "VehicleModel"
			car_instance.position = BODY_MODEL_OFFSETS.get(current_body_type, Vector3.ZERO)
			car_holder.add_child(car_instance)
			_setup_hood_pivot()
			_rebuild_engine_bay()
			_setup_car_surface_data()
			_reposition_part_markers()
			_setup_jack_point_markers()
			_refresh_all_lift_arms()
			set_car_paint(_current_paint_idx, _current_polish)
			set_wheel_style(_current_wheel_style)
			_setup_vehicle_lights_and_exhaust()
	else:
		push_warning("Missing vehicle model: " + path)

func set_fuel_type(fuel: String) -> void:
	var resolved := "ev" if fuel == "ev" else "ice"
	if resolved == current_fuel_type and is_instance_valid(engine_bay_node):
		return
	current_fuel_type = resolved
	_rebuild_engine_bay()

func _cache_lift_nodes(root: Node) -> void:
	lift_moving_nodes.clear()
	_collect_lift_nodes_recursive(root)

func _collect_lift_nodes_recursive(node: Node) -> void:
	if node is Node3D:
		var n := node.name
		if n.begins_with("LiftCarriage_"):
			lift_moving_nodes.append({
				"node": node as Node3D,
				"base_y": (node as Node3D).position.y
			})
		elif n.begins_with("LiftArm_") or n.begins_with("LiftPad_"):
			(node as Node3D).visible = false
	for child in node.get_children():
		_collect_lift_nodes_recursive(child)

func get_jack_point_world(corner: String) -> Vector3:
	var jp: Dictionary = JACK_POINTS_BY_BODY.get(current_body_type, JACK_POINTS_BY_BODY["hatchback"])
	var cfg: Dictionary = ARM_PIVOTS[corner]
	var side: float = float(cfg["side"])
	var z_pos: float = float(jp["z_front"]) if int(cfg["end"]) < 0 else float(jp["z_rear"])
	return Vector3(side * float(jp["x"]), float(jp["chassis_y"]), z_pos)

func _setup_dynamic_lift_arms() -> void:
	if is_instance_valid(_lift_arms_root):
		_lift_arms_root.queue_free()
	lift_arms.clear()
	_lift_arms_root = Node3D.new()
	_lift_arms_root.name = "DynamicLiftArms"
	world_root.add_child(_lift_arms_root)

	var steel_dark := StandardMaterial3D.new()
	steel_dark.albedo_color = Color("#2D333B")
	steel_dark.metallic = 0.75
	steel_dark.roughness = 0.38

	var steel_inner := StandardMaterial3D.new()
	steel_inner.albedo_color = Color("#56606C")
	steel_inner.metallic = 0.80
	steel_inner.roughness = 0.30

	var yellow_band := StandardMaterial3D.new()
	yellow_band.albedo_color = Color("#EAB308")
	yellow_band.metallic = 0.25
	yellow_band.roughness = 0.42

	var rubber_mat := StandardMaterial3D.new()
	rubber_mat.albedo_color = Color("#16191D")
	rubber_mat.roughness = 0.92
	rubber_mat.metallic = 0.05

	var hinge_mat := StandardMaterial3D.new()
	hinge_mat.albedo_color = Color("#252A30")
	hinge_mat.metallic = 0.72
	hinge_mat.roughness = 0.40

	for corner in ["FL", "RL", "FR", "RR"]:
		var cfg: Dictionary = ARM_PIVOTS[corner]
		var pivot := Node3D.new()
		pivot.name = "LiftArmPivot_" + corner
		pivot.position = cfg["pos"]
		_lift_arms_root.add_child(pivot)

		var hinge_cyl := CylinderMesh.new()
		hinge_cyl.top_radius = 0.055
		hinge_cyl.bottom_radius = 0.055
		hinge_cyl.height = 0.14
		hinge_cyl.material = hinge_mat
		var hinge_mi := MeshInstance3D.new()
		hinge_mi.mesh = hinge_cyl
		hinge_mi.position = Vector3(0.0, 0.02, 0.0)
		hinge_mi.layers = LAYER_DEFAULT
		pivot.add_child(hinge_mi)

		var outer_bm := BoxMesh.new()
		outer_bm.size = Vector3(OUTER_SLEEVE_LEN, 0.075, 0.095)
		outer_bm.material = steel_dark
		var outer_mi := MeshInstance3D.new()
		outer_mi.name = "OuterSleeve"
		outer_mi.mesh = outer_bm
		outer_mi.position = Vector3(OUTER_SLEEVE_LEN * 0.5, 0.0, 0.0)
		outer_mi.layers = LAYER_DEFAULT
		pivot.add_child(outer_mi)

		var band_bm := BoxMesh.new()
		band_bm.size = Vector3(0.06, 0.080, 0.100)
		band_bm.material = yellow_band
		var band_mi := MeshInstance3D.new()
		band_mi.mesh = band_bm
		band_mi.position = Vector3(OUTER_SLEEVE_LEN - 0.05, 0.0, 0.0)
		band_mi.layers = LAYER_DEFAULT
		pivot.add_child(band_mi)

		var inner_bm := BoxMesh.new()
		inner_bm.size = Vector3(INNER_BEAM_LEN, 0.054, 0.068)
		inner_bm.material = steel_inner
		var inner_mi := MeshInstance3D.new()
		inner_mi.name = "InnerBeam"
		inner_mi.mesh = inner_bm
		inner_mi.layers = LAYER_DEFAULT
		pivot.add_child(inner_mi)

		var pad_holder := Node3D.new()
		pad_holder.name = "PadHolder"
		pivot.add_child(pad_holder)

		var spindle_cyl := CylinderMesh.new()
		spindle_cyl.top_radius = 0.022
		spindle_cyl.bottom_radius = 0.022
		spindle_cyl.height = 0.10
		spindle_cyl.material = steel_inner
		var spindle_mi := MeshInstance3D.new()
		spindle_mi.mesh = spindle_cyl
		spindle_mi.position = Vector3(0.0, 0.02, 0.0)
		spindle_mi.layers = LAYER_DEFAULT
		pad_holder.add_child(spindle_mi)

		var pad_cyl := CylinderMesh.new()
		pad_cyl.top_radius = 0.082
		pad_cyl.bottom_radius = 0.082
		pad_cyl.height = 0.032
		pad_cyl.material = rubber_mat
		var pad_mi := MeshInstance3D.new()
		pad_mi.mesh = pad_cyl
		pad_mi.position = Vector3(0.0, 0.035, 0.0)
		pad_mi.layers = LAYER_DEFAULT
		pad_holder.add_child(pad_mi)

		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = 0.072
		ring_mesh.outer_radius = 0.095
		var ring_mat := StandardMaterial3D.new()
		ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_mat.emission_enabled = true
		ring_mat.emission = Color(0.55, 0.62, 0.72)
		ring_mat.emission_energy_multiplier = 1.4
		ring_mat.albedo_color = Color(0.55, 0.62, 0.72, 0.90)
		ring_mesh.material = ring_mat
		var ring_mi := MeshInstance3D.new()
		ring_mi.mesh = ring_mesh
		ring_mi.position = Vector3(0.0, 0.038, 0.0)
		ring_mi.layers = LAYER_DEFAULT
		pad_holder.add_child(ring_mi)

		lift_arms[corner] = {
			"pivot": pivot,
			"inner_beam": inner_mi,
			"pad_holder": pad_holder,
			"spindle": spindle_mi,
			"pad_mesh": pad_mi,
			"pad_ring": ring_mi,
			"pad_ring_mat": ring_mat,
			"base_pos": cfg["pos"],
			"yaw": float(cfg["stowed_yaw"]),
			"len": float(cfg["stowed_len"]),
			"status": "outside",
			"pad_rise": 0.0,
		}
		_apply_arm_transform(corner)

func _setup_jack_point_markers() -> void:
	if is_instance_valid(_jack_markers_root):
		_jack_markers_root.queue_free()
	jack_point_markers.clear()
	if not is_instance_valid(car_holder):
		return
	_jack_markers_root = Node3D.new()
	_jack_markers_root.name = "JackPointMarkers"
	car_holder.add_child(_jack_markers_root)

	var jp: Dictionary = JACK_POINTS_BY_BODY.get(current_body_type, JACK_POINTS_BY_BODY["hatchback"])
	var chassis_y: float = float(jp["chassis_y"])

	for corner in ["FL", "RL", "FR", "RR"]:
		var pt := get_jack_point_world(corner)
		var holder := Node3D.new()
		holder.name = "JackTarget_" + corner
		holder.position = Vector3(pt.x, 0.015, pt.z)
		holder.visible = false
		_jack_markers_root.add_child(holder)

		var torus := TorusMesh.new()
		torus.inner_radius = 0.085
		torus.outer_radius = 0.118
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.62, 0.12)
		mat.emission_energy_multiplier = 1.8
		mat.albedo_color = Color(1.0, 0.62, 0.12, 0.88)
		torus.material = mat
		var ring_mi := MeshInstance3D.new()
		ring_mi.mesh = torus
		ring_mi.layers = LAYER_DEFAULT
		holder.add_child(ring_mi)

		var tick_cyl := CylinderMesh.new()
		tick_cyl.top_radius = 0.012
		tick_cyl.bottom_radius = 0.012
		tick_cyl.height = maxf(0.08, chassis_y)
		tick_cyl.material = mat
		var tick_mi := MeshInstance3D.new()
		tick_mi.mesh = tick_cyl
		tick_mi.position = Vector3(0.0, maxf(0.08, chassis_y) * 0.5, 0.0)
		tick_mi.layers = LAYER_DEFAULT
		holder.add_child(tick_mi)

		jack_point_markers[corner] = {
			"node": holder,
			"mat": mat,
		}

func _clamp_arm_yaw(corner: String, raw_yaw: float) -> float:
	var cfg: Dictionary = ARM_PIVOTS[corner]
	var y := raw_yaw
	if bool(cfg["wrap_right"]) and y < 0.0:
		y += TAU
	return clampf(y, float(cfg["min_yaw"]), float(cfg["max_yaw"]))

func _apply_arm_transform(corner: String) -> void:
	if not lift_arms.has(corner):
		return
	var arm: Dictionary = lift_arms[corner]
	var pivot: Node3D = arm["pivot"]
	var inner_beam: MeshInstance3D = arm["inner_beam"]
	var pad_holder: Node3D = arm["pad_holder"]
	var arm_len: float = float(arm["len"])
	var yaw: float = float(arm["yaw"])

	pivot.rotation.y = yaw
	inner_beam.position.x = arm_len - INNER_BEAM_LEN * 0.5
	pad_holder.position.x = arm_len

	var tip_world := (arm["base_pos"] as Vector3) + Vector3(cos(yaw) * arm_len, 0.0, -sin(yaw) * arm_len)
	var jp_world := get_jack_point_world(corner)
	var dist_to_jack := Vector2(tip_world.x - jp_world.x, tip_world.z - jp_world.z).length()
	var jp_cfg: Dictionary = JACK_POINTS_BY_BODY.get(current_body_type, JACK_POINTS_BY_BODY["hatchback"])

	var status := "outside"
	if dist_to_jack <= JACK_ALIGN_RADIUS:
		status = "aligned"
	elif absf(tip_world.x) <= float(jp_cfg["half_w"]) and absf(tip_world.z) <= float(jp_cfg["half_l"]):
		status = "misaligned"
	arm["status"] = status
	_update_arm_visual_colors(corner)

func _update_arm_visual_colors(corner: String) -> void:
	if not lift_arms.has(corner):
		return
	var arm: Dictionary = lift_arms[corner]
	var ring_mat: StandardMaterial3D = arm["pad_ring_mat"]
	var status: String = str(arm["status"])
	var col := Color(0.55, 0.62, 0.72, 0.88)
	if corner == _dragging_arm or corner == _hovered_arm:
		col = Color(0.28, 0.92, 1.0, 0.98)
	elif status == "aligned":
		col = Color(0.22, 0.92, 0.38, 0.96)
	elif status == "misaligned":
		col = Color(1.0, 0.62, 0.12, 0.95)
	ring_mat.albedo_color = col
	ring_mat.emission = col

	if jack_point_markers.has(corner):
		var jm_mat: StandardMaterial3D = jack_point_markers[corner]["mat"]
		var j_col := Color(1.0, 0.62, 0.12, 0.88)
		if _bad_lift_flash_timer > 0.0 and corner in _bad_lift_corners:
			var flash := 0.5 + 0.5 * sin(_bob_time * 18.0)
			j_col = Color(1.0, 0.18, 0.18, 0.65 + flash * 0.35)
		elif status == "aligned":
			j_col = Color(0.22, 0.92, 0.38, 0.92)
		jm_mat.albedo_color = j_col
		jm_mat.emission = j_col

func _refresh_all_lift_arms() -> void:
	for corner in lift_arms.keys():
		_apply_arm_transform(corner)
	_update_lift_toolbar_buttons()

func _update_lift_toolbar_buttons() -> void:
	var aligned := get_aligned_arm_count()
	if is_instance_valid(lift_btn):
		if lift_raised:
			lift_btn.text = "🔽 Lower Lift"
			lift_btn.modulate = Color.WHITE
		else:
			lift_btn.text = "🔼 Raise Lift (%d/4)" % aligned
			lift_btn.modulate = Color(0.55, 1.0, 0.62) if aligned == 4 else Color(1.0, 0.82, 0.45)
	if is_instance_valid(lift_arms_btn):
		if lift_arm_mode:
			lift_arms_btn.text = "✓ Done Arms (%d/4)" % aligned
			lift_arms_btn.modulate = Color(0.55, 0.92, 1.0)
		else:
			lift_arms_btn.text = "⚙️ Set Lift Arms (%d/4)" % aligned
			lift_arms_btn.modulate = Color.WHITE
	if is_instance_valid(stow_arms_btn):
		stow_arms_btn.visible = lift_arm_mode and not lift_raised and lift_progress <= 0.02

func get_aligned_arm_count() -> int:
	var count := 0
	for corner in lift_arms.keys():
		if str(lift_arms[corner].get("status", "")) == "aligned":
			count += 1
	return count

func are_all_lift_arms_aligned() -> bool:
	return lift_arms.size() == 4 and get_aligned_arm_count() == 4

func get_lift_arms_state() -> Dictionary:
	var state := {}
	for corner in lift_arms.keys():
		var arm: Dictionary = lift_arms[corner]
		state[corner] = {
			"yaw": float(arm["yaw"]),
			"len": float(arm["len"]),
		}
	return state

func apply_lift_arms_state(saved_state: Dictionary) -> void:
	if saved_state.is_empty():
		for corner in lift_arms.keys():
			var cfg: Dictionary = ARM_PIVOTS[corner]
			lift_arms[corner]["yaw"] = float(cfg["stowed_yaw"])
			lift_arms[corner]["len"] = float(cfg["stowed_len"])
			_apply_arm_transform(corner)
	else:
		for corner in lift_arms.keys():
			var cfg: Dictionary = ARM_PIVOTS[corner]
			if saved_state.has(corner) and saved_state[corner] is Dictionary:
				var s: Dictionary = saved_state[corner]
				lift_arms[corner]["yaw"] = _clamp_arm_yaw(corner, float(s.get("yaw", cfg["stowed_yaw"])))
				lift_arms[corner]["len"] = clampf(float(s.get("len", cfg["stowed_len"])), MIN_ARM_LEN, MAX_ARM_LEN)
			else:
				lift_arms[corner]["yaw"] = float(cfg["stowed_yaw"])
				lift_arms[corner]["len"] = float(cfg["stowed_len"])
			_apply_arm_transform(corner)
	_update_lift_toolbar_buttons()

func stow_all_lift_arms() -> void:
	if lift_raised or lift_progress > 0.02 or _bad_lift_anim_time > 0.0:
		return
	for corner in lift_arms.keys():
		var cfg: Dictionary = ARM_PIVOTS[corner]
		lift_arms[corner]["yaw"] = float(cfg["stowed_yaw"])
		lift_arms[corner]["len"] = float(cfg["stowed_len"])
		_apply_arm_transform(corner)
	_update_lift_toolbar_buttons()
	lift_arms_changed.emit(get_aligned_arm_count(), get_lift_arms_state())

func enter_lift_arm_mode() -> void:
	if lift_raised or lift_progress > 0.02:
		return
	sponge_active = false
	polisher_active = false
	_sponge_visible_target = false
	if is_instance_valid(_sponge_root):
		_sponge_root.visible = false
	lift_arm_mode = true
	if is_instance_valid(hint_label):
		hint_label.text = HINT_LIFT_ARMS
	target_pitch = deg_to_rad(14.0)
	target_distance = 4.6
	target_orbit_offset = Vector3(0.0, -0.35, 0.0)
	_update_lift_toolbar_buttons()

func exit_lift_arm_mode() -> void:
	lift_arm_mode = false
	_dragging_arm = ""
	_hovered_arm = ""
	if is_instance_valid(_marker_tooltip):
		_marker_tooltip.visible = false
	if not sponge_active and not polisher_active and is_instance_valid(hint_label):
		hint_label.text = HINT_DEFAULT
	_update_lift_toolbar_buttons()

func _toggle_lift_arm_mode() -> void:
	if lift_arm_mode:
		exit_lift_arm_mode()
	else:
		enter_lift_arm_mode()

func _trigger_bad_lift() -> void:
	var bad_corners := []
	var misaligned_corners := []
	var missing_corners := []
	var tilt_x := 0.0
	var tilt_z := 0.0

	for corner in ["FL", "RL", "FR", "RR"]:
		var arm: Dictionary = lift_arms[corner]
		var status: String = str(arm["status"])
		if status != "aligned":
			bad_corners.append(corner)
			var cfg: Dictionary = ARM_PIVOTS[corner]
			tilt_x += float(cfg["side"])
			tilt_z += float(cfg["end"])
			if status == "misaligned":
				misaligned_corners.append(corner)
				var tip_pos: Vector3 = (arm["pad_mesh"] as MeshInstance3D).global_position
				_spawn_clean_sparkles(tip_pos, Vector3.UP, 10)
			else:
				missing_corners.append(corner)
				var jp_pos := get_jack_point_world(corner)
				_spawn_clean_sparkles(jp_pos, Vector3.UP, 6)

	_bad_lift_corners = bad_corners
	_bad_lift_tilt_dir = Vector2(tilt_x, tilt_z)
	if _bad_lift_tilt_dir.length_squared() < 0.01:
		_bad_lift_tilt_dir = Vector2(1.0, 0.5)
	_bad_lift_tilt_dir = _bad_lift_tilt_dir.normalized()
	_bad_lift_anim_time = 1.15
	_bad_lift_flash_timer = 3.5

	Global.play_sound("error", 0.04)
	enter_lift_arm_mode()

	var is_ev := (current_fuel_type == "ev")
	var per_corner_loss := 200.0 if is_ev else 120.0
	var value_penalty := minf(450.0, float(bad_corners.size()) * per_corner_loss)
	var reason := "Car Slipped Off Unset Lift Arms!"
	if not misaligned_corners.is_empty():
		reason = "EV Battery Undertray Scraped!" if is_ev else "Sill & Floorpan Crushed!"

	lift_damage_occurred.emit({
		"reason": reason,
		"penalty": value_penalty,
		"bad_corners": bad_corners,
		"misaligned_corners": misaligned_corners,
		"missing_corners": missing_corners,
	})

func _update_arm_from_screen_pos(corner: String, screen_pos: Vector2) -> void:
	if not lift_arms.has(corner) or not is_instance_valid(camera):
		return
	var vp_pos := screen_pos
	if size.x > 1.0 and size.y > 1.0:
		var vp_sz := Vector2(sub_viewport.size)
		vp_pos = Vector2(screen_pos.x * vp_sz.x / size.x, screen_pos.y * vp_sz.y / size.y)
	var ray_orig := camera.project_ray_origin(vp_pos)
	var ray_dir := camera.project_ray_normal(vp_pos)
	if absf(ray_dir.y) < 0.001:
		return
	var t := (ARM_BASE_Y - ray_orig.y) / ray_dir.y
	if t <= 0.0:
		return
	var hit_pt := ray_orig + ray_dir * t
	var arm: Dictionary = lift_arms[corner]
	var base_pos: Vector3 = arm["base_pos"]
	var dx := hit_pt.x - base_pos.x
	var dz := hit_pt.z - base_pos.z
	var raw_yaw := atan2(-dz, dx)
	arm["yaw"] = _clamp_arm_yaw(corner, raw_yaw)
	arm["len"] = clampf(Vector2(dx, dz).length(), MIN_ARM_LEN, MAX_ARM_LEN)
	_apply_arm_transform(corner)
	_update_lift_toolbar_buttons()

func _find_lift_pad_at(screen_pos: Vector2, max_dist: float = 38.0) -> String:
	if not is_instance_valid(camera) or lift_progress > 0.02 or _bad_lift_anim_time > 0.0:
		return ""
	var best_corner := ""
	var best_dist := max_dist
	for corner in lift_arms.keys():
		var pad_mesh: MeshInstance3D = lift_arms[corner]["pad_mesh"]
		if not is_instance_valid(pad_mesh) or not pad_mesh.visible:
			continue
		var wp := pad_mesh.global_position
		if camera.is_position_behind(wp):
			continue
		var projected := _to_container_screen_pos(wp)
		var d := projected.distance_to(screen_pos)
		if d < best_dist:
			best_dist = d
			best_corner = corner
	return best_corner

func _update_arm_tooltip(corner: String, screen_pos: Vector2) -> void:
	if not is_instance_valid(_marker_tooltip) or not is_instance_valid(_marker_tooltip_label):
		return
	var cfg: Dictionary = ARM_PIVOTS[corner]
	var status: String = str(lift_arms[corner]["status"])
	var status_line := "Drag under jacking point"
	if status == "aligned":
		status_line = "Aligned ✓ (Ready to Lift)"
	elif status == "misaligned":
		status_line = "Misaligned! Move to glowing ring"
	_marker_tooltip_label.text = "%s Lift Pad\n%s" % [cfg["label"], status_line]
	_marker_tooltip.visible = true
	_marker_tooltip.reset_size()
	var tip_sz := _marker_tooltip.size
	var tx := clampf(screen_pos.x + 16.0, 8.0, maxf(8.0, size.x - tip_sz.x - 8.0))
	var ty := clampf(screen_pos.y - tip_sz.y - 12.0, 8.0, maxf(8.0, size.y - tip_sz.y - 8.0))
	_marker_tooltip.position = Vector2(tx, ty)

func _set_layers_recursive(node: Node, layer_mask: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = layer_mask
	for child in node.get_children():
		_set_layers_recursive(child, layer_mask)

func _find_mesh_by_name(root: Node, target_name: String) -> MeshInstance3D:
	if root is MeshInstance3D and (root.name == target_name or root.name.begins_with(target_name)):
		return root as MeshInstance3D
	for child in root.get_children():
		var found := _find_mesh_by_name(child, target_name)
		if found:
			return found
	return null

func _find_body_mesh(root: Node) -> MeshInstance3D:
	if root is MeshInstance3D and (root.name == "CarBody" or root.name.ends_with("_Body") or root.name == "body"):
		return root as MeshInstance3D
	for child in root.get_children():
		var found := _find_body_mesh(child)
		if found:
			return found
	return null

func _is_exterior_trim_mesh(mesh_name: String) -> bool:
	return (
		mesh_name.contains("_Flare_")
		or mesh_name.begins_with("FrontBumper")
		or mesh_name.begins_with("RearBumper")
		or mesh_name.begins_with("SideSkirt")
	)

func _collect_exterior_trim_meshes(root: Node, out_list: Array) -> void:
	if root is MeshInstance3D and _is_exterior_trim_mesh(root.name):
		out_list.append(root as MeshInstance3D)
	for child in root.get_children():
		_collect_exterior_trim_meshes(child, out_list)

func _get_transform_relative_to(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

func _extract_surface_triangles(mi: MeshInstance3D, surface_idx: int, xform: Transform3D, min_ny: float = -2.0) -> Dictionary:
	var tris: Array = []
	var faces := PackedVector3Array()
	var aabb := AABB()
	var has_aabb := false
	if not mi or not mi.mesh or surface_idx >= mi.mesh.get_surface_count():
		return {"tris": tris, "faces": faces, "aabb": aabb, "has_aabb": false}
	var arrays := mi.mesh.surface_get_arrays(surface_idx)
	if arrays.is_empty():
		return {"tris": tris, "faces": faces, "aabb": aabb, "has_aabb": false}
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if verts.is_empty():
		return {"tris": tris, "faces": faces, "aabb": aabb, "has_aabb": false}

	var tri_count := indices.size() / 3 if not indices.is_empty() else verts.size() / 3
	for t in range(tri_count):
		var i0 := indices[t * 3] if not indices.is_empty() else t * 3
		var i1 := indices[t * 3 + 1] if not indices.is_empty() else t * 3 + 1
		var i2 := indices[t * 3 + 2] if not indices.is_empty() else t * 3 + 2
		var a := xform * verts[i0]
		var b := xform * verts[i1]
		var c := xform * verts[i2]
		faces.append(a)
		faces.append(b)
		faces.append(c)

		if not has_aabb:
			aabb = AABB(a, Vector3.ZERO)
			has_aabb = true
		else:
			aabb = aabb.expand(a)
		aabb = aabb.expand(b)
		aabb = aabb.expand(c)

		var n := (c - a).cross(b - a)
		var nlen := n.length()
		if nlen < 1e-6:
			continue
		n /= nlen
		if n.y >= min_ny:
			tris.append({"a": a, "b": b, "c": c, "n": n})

	return {"tris": tris, "faces": faces, "aabb": aabb, "has_aabb": has_aabb}

func _setup_car_surface_data() -> void:
	hood_tris.clear()
	body_tris.clear()
	hood_aabb = AABB()
	body_aabb = AABB()
	hood_rest_to_car = Transform3D.IDENTITY

	if not is_instance_valid(car_instance):
		return

	# Reset all car visuals to LAYER_DEFAULT first (keeps BayLiner, wheels, trim clean)
	_set_layers_recursive(car_instance, LAYER_DEFAULT)

	hood_mi = _find_mesh_by_name(car_instance, "CarHood")
	body_mi = _find_body_mesh(car_instance)
	glass_mi = _find_mesh_by_name(car_instance, "CarGlass")
	if not is_instance_valid(glass_mi):
		glass_mi = _find_mesh_by_name(car_instance, "glass_001")

	var trim_meshes: Array = []
	_collect_exterior_trim_meshes(car_instance, trim_meshes)

	# Assign strict visual isolation layers
	if is_instance_valid(hood_mi):
		hood_mi.layers = LAYER_DEFAULT | LAYER_HOOD
	if is_instance_valid(body_mi):
		body_mi.layers = LAYER_DEFAULT | LAYER_EXTERIOR_BODY
	if is_instance_valid(glass_mi):
		glass_mi.layers = LAYER_DEFAULT | LAYER_EXTERIOR_BODY
	for tm in trim_meshes:
		(tm as MeshInstance3D).layers = LAYER_DEFAULT | LAYER_EXTERIOR_BODY

	# Build Hood surface data & collider (attached to hood_mi so it rotates with hood_pivot!)
	if is_instance_valid(hood_mi) and hood_mi.mesh:
		# Resting transform (before any hood_pivot rotation)
		if is_instance_valid(hood_pivot):
			var pivot_rel := _get_transform_relative_to(hood_pivot, car_instance)
			hood_rest_to_car = Transform3D(Basis.IDENTITY, pivot_rel.origin + hood_mi.position)
		else:
			hood_rest_to_car = _get_transform_relative_to(hood_mi, car_instance)

		var hood_data := _extract_surface_triangles(hood_mi, 0, Transform3D.IDENTITY, 0.25)
		hood_tris = hood_data["tris"]
		hood_aabb = hood_data["aabb"]

		# All hood triangles for reliable raycasting
		var hood_col_data := _extract_surface_triangles(hood_mi, 0, Transform3D.IDENTITY, -2.0)
		var hood_faces: PackedVector3Array = hood_col_data["faces"]
		if hood_faces.size() >= 3:
			var old_hc := hood_mi.get_node_or_null("HoodCollider")
			if old_hc:
				old_hc.queue_free()
			var hood_body := AnimatableBody3D.new()
			hood_body.name = "HoodCollider"
			hood_body.sync_to_physics = false
			hood_body.collision_layer = COLLISION_LAYER_CAR_SURFACE
			hood_body.collision_mask = 0
			hood_body.set_meta("panel", "hood")
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(hood_faces)
			var cs := CollisionShape3D.new()
			cs.shape = shape
			hood_body.add_child(cs)
			hood_mi.add_child(hood_body)

	# Build Body surface data & collider (Surface 0 CarPaint ONLY — excludes Underbody engine bay!)
	var old_bc := car_instance.get_node_or_null("BodyCollider")
	if old_bc:
		old_bc.queue_free()
	var body_col := AnimatableBody3D.new()
	body_col.name = "BodyCollider"
	body_col.sync_to_physics = false
	body_col.collision_layer = COLLISION_LAYER_CAR_SURFACE
	body_col.collision_mask = 0
	body_col.set_meta("panel", "body")
	car_instance.add_child(body_col)

	var has_body_aabb := false
	if is_instance_valid(body_mi) and body_mi.mesh:
		var body_xf := _get_transform_relative_to(body_mi, car_instance)
		var b_data := _extract_surface_triangles(body_mi, 0, body_xf, -2.0)
		body_tris.append_array(b_data["tris"])
		if b_data["has_aabb"]:
			body_aabb = b_data["aabb"] if not has_body_aabb else body_aabb.merge(b_data["aabb"])
			has_body_aabb = true
		var b_faces: PackedVector3Array = b_data["faces"]
		if b_faces.size() >= 3:
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(b_faces)
			var cs := CollisionShape3D.new()
			cs.shape = shape
			body_col.add_child(cs)

	if is_instance_valid(glass_mi) and glass_mi.mesh:
		var glass_xf := _get_transform_relative_to(glass_mi, car_instance)
		var g_data := _extract_surface_triangles(glass_mi, 0, glass_xf, -2.0)
		body_tris.append_array(g_data["tris"])
		if g_data["has_aabb"]:
			body_aabb = g_data["aabb"] if not has_body_aabb else body_aabb.merge(g_data["aabb"])
			has_body_aabb = true
		var g_faces: PackedVector3Array = g_data["faces"]
		if g_faces.size() >= 3:
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(g_faces)
			var cs := CollisionShape3D.new()
			cs.shape = shape
			body_col.add_child(cs)

	for tm in trim_meshes:
		var trim_mi := tm as MeshInstance3D
		if trim_mi and trim_mi.mesh:
			var t_xf := _get_transform_relative_to(trim_mi, car_instance)
			var t_data := _extract_surface_triangles(trim_mi, 0, t_xf, -2.0)
			var t_faces: PackedVector3Array = t_data["faces"]
			if t_faces.size() >= 3:
				var shape := ConcavePolygonShape3D.new()
				shape.backface_collision = true
				shape.set_faces(t_faces)
				var cs := CollisionShape3D.new()
				cs.shape = shape
				body_col.add_child(cs)

func _setup_hood_pivot() -> void:
	hood_pivot = null
	hood_open = false
	hood_progress = 0.0
	if is_instance_valid(hood_btn):
		hood_btn.text = "🔧 Open Hood"
	if not is_instance_valid(car_instance):
		return
	var found_hood := _find_mesh_by_name(car_instance, "CarHood")
	if not found_hood or not found_hood.mesh:
		if not (current_body_type in ["insignia", "jimny", "ford_ka", "chrysler_300c", "audi_etron", "citroen_c1"]):
			push_warning("Hood mesh not found on " + current_body_type)
		return
	var aabb := found_hood.mesh.get_aabb()
	# In Godot (Y-up, -Z forward), the rear hinge edge of the hood is at max Z
	var hinge_local := Vector3(aabb.get_center().x, aabb.end.y, aabb.end.z)
	var old_parent := found_hood.get_parent()
	if not old_parent:
		return
	hood_pivot = Node3D.new()
	hood_pivot.name = "HoodPivot"
	old_parent.add_child(hood_pivot)
	hood_pivot.position = found_hood.position + hinge_local
	hood_base_rot_x = 0.0
	old_parent.remove_child(found_hood)
	hood_pivot.add_child(found_hood)
	found_hood.position = -hinge_local

func _rebuild_engine_bay() -> void:
	if is_instance_valid(engine_bay_node):
		engine_bay_node.queue_free()
		engine_bay_node = null
	if is_instance_valid(oil_drain_plug_node):
		oil_drain_plug_node.queue_free()
		oil_drain_plug_node = null
	if is_instance_valid(dpf_filter_node):
		dpf_filter_node.queue_free()
		dpf_filter_node = null
	if is_instance_valid(exhaust_backbox_node):
		exhaust_backbox_node.queue_free()
		exhaust_backbox_node = null
	if is_instance_valid(exhaust_midpipe_node):
		exhaust_midpipe_node.queue_free()
		exhaust_midpipe_node = null
	if is_instance_valid(undercarriage_assembly_node):
		undercarriage_assembly_node.queue_free()
		undercarriage_assembly_node = null
	_exhaust_backbox_mats.clear()
	fluid_meshes.clear()
	if not is_instance_valid(car_holder):
		return

	engine_bay_node = Node3D.new()
	engine_bay_node.name = "EngineBayDetails"
	engine_bay_node.visible = hood_progress > 0.02

	var bay_z := -1.28
	var bay_y := 0.56
	var bay_scale := Vector3.ONE
	match current_body_type:
		"coupe":
			bay_z = -1.35
			bay_y = 0.50
			bay_scale = Vector3(1.02, 1.0, 1.08)
		"sedan":
			bay_z = -1.44
			bay_y = 0.54
			bay_scale = Vector3(1.02, 1.0, 1.05)
		"insignia":
			bay_z = -1.56
			bay_y = 0.60
			bay_scale = Vector3(1.04, 1.06, 1.10)
		"jimny":
			bay_z = -1.16
			bay_y = 0.68
			bay_scale = Vector3(0.92, 1.0, 0.82)
		"ford_ka":
			bay_z = -1.24
			bay_y = 0.56
			bay_scale = Vector3(0.95, 1.0, 0.88)
		"chrysler_300c":
			bay_z = -1.62
			bay_y = 0.60
			bay_scale = Vector3(1.08, 1.04, 1.12)
		"audi_etron":
			bay_z = -1.58
			bay_y = 0.54
			bay_scale = Vector3(1.06, 1.02, 1.08)
		"citroen_c1":
			bay_z = -1.10
			bay_y = 0.54
			bay_scale = Vector3(0.92, 1.0, 0.78)
		"van":
			bay_z = -1.89
			bay_y = 0.72
			bay_scale = Vector3(1.08, 1.0, 0.62)

	engine_bay_node.position = Vector3(0.0, bay_y, bay_z)
	engine_bay_node.scale = bay_scale
	car_holder.add_child(engine_bay_node)

	var bay_model_path := ENGINE_BAY_EV_MODEL_PATH if current_fuel_type == "ev" else ENGINE_BAY_ICE_MODEL_PATH
	var loaded_bay := false
	if ResourceLoader.exists(bay_model_path):
		var bay_res := load(bay_model_path) as PackedScene
		if bay_res:
			var bay_inst := bay_res.instantiate() as Node3D
			bay_inst.name = "EngineBayModel"
			engine_bay_node.add_child(bay_inst)
			loaded_bay = true

			var oil_cap := _find_bay_fluid_mesh(bay_inst, "OilCap")
			if oil_cap:
				_register_fluid_mesh("engine_oil_fill", oil_cap)
			var coolant_tank := _find_bay_fluid_mesh(bay_inst, "CoolantTank")
			if coolant_tank:
				_register_fluid_mesh("coolant", coolant_tank)
			var brake_res := _find_bay_fluid_mesh(bay_inst, "BrakeFluidReservoir")
			if brake_res:
				_register_fluid_mesh("brake_fluid", brake_res)
			var washer_cap := _find_bay_fluid_mesh(bay_inst, "WasherFluidCap")
			if washer_cap:
				_register_fluid_mesh("washer_fluid", washer_cap)

	if current_fuel_type != "ev":
		var fit: Dictionary = EXHAUST_FIT_BY_BODY.get(current_body_type, EXHAUST_FIT_BY_BODY["hatchback"])
		var ex_y: float = float(fit["exhaust_y"])
		var dpf_z: float = float(fit["dpf_z"])
		var mp_scale_z: float = float(fit["mp_scale_z"])
		var dpf_in_z := dpf_z - 0.365
		var dpf_out_z := dpf_z + 0.365
		var mp_end_x := 0.24
		var mp_end_z := dpf_out_z + 0.58 * mp_scale_z
		var bb_pos := Vector3(mp_end_x + 0.02, ex_y - 0.01, mp_end_z + 0.42)

		if ResourceLoader.exists(OIL_SUMP_MODEL_PATH):
			var sump_res := load(OIL_SUMP_MODEL_PATH) as PackedScene
			if sump_res:
				oil_drain_plug_node = sump_res.instantiate() as Node3D
				oil_drain_plug_node.name = "OilSumpModel"
				oil_drain_plug_node.position = Vector3(0.0, ex_y + 0.02, bay_z + 0.08)
				_set_layers_recursive(oil_drain_plug_node, LAYER_DEFAULT)
				car_holder.add_child(oil_drain_plug_node)
				var drain_plug := _find_bay_fluid_mesh(oil_drain_plug_node, "OilDrainPlug")
				if drain_plug:
					_register_fluid_mesh("engine_oil_drain", drain_plug)

		if ResourceLoader.exists(DPF_FILTER_MODEL_PATH):
			var dpf_res := load(DPF_FILTER_MODEL_PATH) as PackedScene
			if dpf_res:
				dpf_filter_node = dpf_res.instantiate() as Node3D
				dpf_filter_node.name = "DPFFilterModel"
				dpf_filter_node.position = Vector3(0.0, ex_y, dpf_z)
				dpf_filter_node.rotation_degrees = Vector3(0.0, 90.0, 0.0)
				_set_layers_recursive(dpf_filter_node, LAYER_DEFAULT)
				car_holder.add_child(dpf_filter_node)

		if ResourceLoader.exists(EXHAUST_MIDPIPE_MODEL_PATH):
			var mp_res := load(EXHAUST_MIDPIPE_MODEL_PATH) as PackedScene
			if mp_res:
				exhaust_midpipe_node = mp_res.instantiate() as Node3D
				exhaust_midpipe_node.name = "ExhaustMidpipeModel"
				exhaust_midpipe_node.position = Vector3(0.0, ex_y, dpf_out_z)
				exhaust_midpipe_node.scale = Vector3(1.0, 1.0, mp_scale_z)
				_set_layers_recursive(exhaust_midpipe_node, LAYER_DEFAULT)
				car_holder.add_child(exhaust_midpipe_node)

		if ResourceLoader.exists(EXHAUST_BACKBOX_MODEL_PATH):
			var bb_res := load(EXHAUST_BACKBOX_MODEL_PATH) as PackedScene
			if bb_res:
				exhaust_backbox_node = bb_res.instantiate() as Node3D
				exhaust_backbox_node.name = "ExhaustBackboxModel"
				exhaust_backbox_node.position = bb_pos
				_set_layers_recursive(exhaust_backbox_node, LAYER_DEFAULT)
				car_holder.add_child(exhaust_backbox_node)
				_cache_exhaust_backbox_materials(exhaust_backbox_node)
				refresh_exhaust_condition()

		_build_undercarriage_assembly(bay_z, ex_y, dpf_in_z, dpf_out_z, mp_end_x, mp_end_z, bb_pos)

	if not loaded_bay:
		# Fallback procedural boxes if GLB assets are unavailable
		_add_bay_box("BayFloor", Vector3(0.0, -0.02, 0.0), Vector3(1.12, 0.08, 0.78), Color("#111418"), 0.85, 0.2)
		_add_bay_box("Radiator", Vector3(0.0, 0.08, -0.34), Vector3(0.86, 0.16, 0.07), Color("#6D747C"), 0.45, 0.75)

		if current_fuel_type == "ev":
			_add_bay_box("InverterBox", Vector3(0.0, 0.10, 0.02), Vector3(0.62, 0.16, 0.46), Color("#B8C0C8"), 0.30, 0.82)
			_add_bay_box("EVTopBadge", Vector3(0.0, 0.185, 0.02), Vector3(0.32, 0.02, 0.18), Color("#2563EB"), 0.35, 0.30)
			_add_bay_box("HVCable_L", Vector3(-0.36, 0.09, 0.04), Vector3(0.05, 0.05, 0.56), Color("#F97316"), 0.40, 0.10)
			_add_bay_box("HVCable_R", Vector3( 0.36, 0.09, 0.04), Vector3(0.05, 0.05, 0.56), Color("#F97316"), 0.40, 0.10)
			_register_fluid_mesh("coolant", _add_bay_box("CoolantTank", Vector3(0.42, 0.10, -0.18), Vector3(0.16, 0.14, 0.16), Color("#DCEAF7"), 0.25, 0.0))
		else:
			_add_bay_box("EngineBlock", Vector3(0.0, 0.08, 0.02), Vector3(0.46, 0.18, 0.48), Color("#586069"), 0.45, 0.75)
			_add_bay_box("ValveCover", Vector3(0.0, 0.18, 0.02), Vector3(0.34, 0.06, 0.42), Color("#22262B"), 0.40, 0.35)
			_register_fluid_mesh("engine_oil_fill", _add_bay_box("OilCap", Vector3(0.08, 0.22, -0.08), Vector3(0.08, 0.03, 0.08), Color("#EAB308"), 0.40, 0.0))
			_add_bay_box("Airbox", Vector3(-0.38, 0.09, -0.08), Vector3(0.24, 0.16, 0.28), Color("#1C2024"), 0.65, 0.1)
			_add_bay_box("Battery", Vector3(0.38, 0.09, 0.14), Vector3(0.22, 0.16, 0.24), Color("#1E2226"), 0.60, 0.05)
			_add_bay_box("BatteryPos", Vector3(0.32, 0.18, 0.10), Vector3(0.05, 0.03, 0.05), Color("#DC2626"), 0.4, 0.0)
			_register_fluid_mesh("coolant", _add_bay_box("CoolantTank", Vector3(0.38, 0.09, -0.18), Vector3(0.16, 0.14, 0.16), Color("#F0D9C8"), 0.30, 0.0))

		_register_fluid_mesh("brake_fluid", _add_bay_box("BrakeFluidReservoir", Vector3(-0.34, 0.14, 0.24), Vector3(0.12, 0.12, 0.12), Color("#EDE7D3"), 0.30, 0.0))
		_add_bay_box("BrakeFluidCap", Vector3(-0.34, 0.21, 0.24), Vector3(0.07, 0.025, 0.07), Color("#111827"), 0.50, 0.1)
		_register_fluid_mesh("washer_fluid", _add_bay_box("WasherFluidCap", Vector3(0.40, 0.12, -0.30), Vector3(0.09, 0.04, 0.09), Color("#3B82F6"), 0.32, 0.05))

	if current_fuel_type != "ev" and not is_instance_valid(oil_drain_plug_node):
		var sump_bm := BoxMesh.new()
		sump_bm.size = Vector3(0.36, 0.08, 0.34)
		var sump_mat := StandardMaterial3D.new()
		sump_mat.albedo_color = Color("#4B5563")
		sump_mat.roughness = 0.45
		sump_mat.metallic = 0.72
		sump_bm.material = sump_mat
		var sump_mi := MeshInstance3D.new()
		sump_mi.name = "OilDrainPlug"
		sump_mi.mesh = sump_bm
		sump_mi.position = Vector3(0.0, 0.24, bay_z + 0.08)
		sump_mi.layers = LAYER_DEFAULT
		car_holder.add_child(sump_mi)
		oil_drain_plug_node = sump_mi
		_register_fluid_mesh("engine_oil_drain", sump_mi)

	# Engine bay strictly stays on LAYER_DEFAULT so exterior decals NEVER bleed onto it
	_set_layers_recursive(engine_bay_node, LAYER_DEFAULT)
	_reposition_part_markers()

func _build_undercarriage_assembly(bay_z: float, ex_y: float, dpf_in_z: float, _dpf_out_z: float, mp_end_x: float, mp_end_z: float, bb_pos: Vector3) -> void:
	undercarriage_assembly_node = Node3D.new()
	undercarriage_assembly_node.name = "UndercarriageAssembly"
	car_holder.add_child(undercarriage_assembly_node)

	var mat_alu := StandardMaterial3D.new()
	mat_alu.albedo_color = Color("#8D939B")
	mat_alu.roughness = 0.42
	mat_alu.metallic = 0.80

	var mat_dark_iron := StandardMaterial3D.new()
	mat_dark_iron.albedo_color = Color("#2C3036")
	mat_dark_iron.roughness = 0.62
	mat_dark_iron.metallic = 0.65

	var mat_pipe := StandardMaterial3D.new()
	mat_pipe.albedo_color = Color("#9B958C")
	mat_pipe.roughness = 0.38
	mat_pipe.metallic = 0.86

	var mat_flex := StandardMaterial3D.new()
	mat_flex.albedo_color = Color("#6E6960")
	mat_flex.roughness = 0.58
	mat_flex.metallic = 0.82

	var mat_filter := StandardMaterial3D.new()
	mat_filter.albedo_color = Color("#2257A7")
	mat_filter.roughness = 0.36
	mat_filter.metallic = 0.25

	# 1. Underside of Engine & Transmission (surrounding OilSumpModel)
	var block_y := ex_y + 0.14
	_add_uc_box("EngineLowerBlock", Vector3(0.0, block_y, bay_z + 0.08), Vector3(0.46, 0.18, 0.44), mat_dark_iron)
	# Aluminum gearbox bellhousing & transmission pan behind the sump
	_add_uc_box("Bellhousing", Vector3(-0.08, ex_y + 0.13, bay_z + 0.42), Vector3(0.36, 0.20, 0.28), mat_alu)
	_add_uc_box("GearboxPan", Vector3(-0.08, ex_y + 0.04, bay_z + 0.62), Vector3(0.28, 0.10, 0.34), mat_alu)
	# Oil filter canister & starter motor cylinders for authentic underside detail
	_add_uc_cyl_between("OilFilterCan", Vector3(0.24, ex_y + 0.10, bay_z + 0.02), Vector3(0.24, ex_y - 0.02, bay_z + 0.02), 0.042, mat_filter)
	_add_uc_cyl_between("StarterMotor", Vector3(0.18, ex_y + 0.12, bay_z + 0.28), Vector3(0.18, ex_y + 0.12, bay_z + 0.46), 0.044, mat_dark_iron)
	# Front steel subframe crossmember bar
	_add_uc_box("FrontSubframe", Vector3(0.0, ex_y + 0.04, bay_z + 0.26), Vector3(1.18, 0.055, 0.12), mat_dark_iron)
	_add_uc_box("SubframeSide_L", Vector3(-0.52, ex_y + 0.04, bay_z + 0.06), Vector3(0.08, 0.05, 0.50), mat_dark_iron)
	_add_uc_box("SubframeSide_R", Vector3( 0.52, ex_y + 0.04, bay_z + 0.06), Vector3(0.08, 0.05, 0.50), mat_dark_iron)

	# 2. Front Downpipe connecting Engine Bay manifold underside straight to DPF inlet flange
	var dp_pts := [
		Vector3(0.0, ex_y + 0.22, bay_z + 0.24), # tucked up behind engine block
		Vector3(0.0, ex_y + 0.06, bay_z + 0.38), # drops below subframe
		Vector3(0.0, ex_y,        bay_z + 0.56), # levels along floor tunnel
		Vector3(0.0, ex_y,        dpf_in_z),     # exact mate with DPF inlet flange
	]
	for i in range(dp_pts.size() - 1):
		_add_uc_cyl_between("DownpipeSeg_%d" % i, dp_pts[i], dp_pts[i + 1], 0.029, mat_pipe)
	# Braided flex section on the horizontal lead-in to DPF
	var flex_a := Vector3(0.0, ex_y, minf(bay_z + 0.62, dpf_in_z - 0.14))
	var flex_b := Vector3(0.0, ex_y, minf(bay_z + 0.78, dpf_in_z - 0.04))
	if flex_b.z > flex_a.z + 0.02:
		_add_uc_cyl_between("DownpipeFlex", flex_a, flex_b, 0.042, mat_flex)

	# 3. Seamless flange collar joining Midpipe exit to Backbox inlet
	_add_uc_cyl_between("MidpipeBackboxJoin", Vector3(mp_end_x, ex_y, mp_end_z - 0.02), Vector3(bb_pos.x - 0.02, bb_pos.y + 0.01, bb_pos.z - 0.41), 0.033, mat_pipe)

	# 4. Floorpan hanger straps connecting exhaust up into chassis floor
	var strap_top_y := ex_y + 0.16
	_add_uc_cyl_between("HangerStrap_DPF_F", Vector3(0.0, ex_y + 0.08, dpf_in_z + 0.18), Vector3(0.0, strap_top_y, dpf_in_z + 0.18), 0.009, mat_dark_iron)
	_add_uc_cyl_between("HangerStrap_BB_L", Vector3(bb_pos.x - 0.19, bb_pos.y + 0.08, bb_pos.z - 0.10), Vector3(bb_pos.x - 0.19, strap_top_y, bb_pos.z - 0.10), 0.009, mat_dark_iron)
	_add_uc_cyl_between("HangerStrap_BB_R", Vector3(bb_pos.x + 0.19, bb_pos.y + 0.08, bb_pos.z + 0.14), Vector3(bb_pos.x + 0.19, strap_top_y, bb_pos.z + 0.14), 0.009, mat_dark_iron)

	_set_layers_recursive(undercarriage_assembly_node, LAYER_DEFAULT)

func _add_uc_box(bname: String, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.name = bname
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	undercarriage_assembly_node.add_child(mi)
	return mi

func _add_uc_cyl_between(cname: String, p1: Vector3, p2: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var diff := p2 - p1
	var len := diff.length()
	if len < 0.005:
		return null
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = len
	cm.radial_segments = 16
	var mi := MeshInstance3D.new()
	mi.name = cname
	mi.mesh = cm
	mi.material_override = mat
	var up := diff.normalized()
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.UP)) > 0.96 else Vector3.UP
	var x_axis := ref.cross(up).normalized()
	var z_axis := x_axis.cross(up).normalized()
	mi.transform = Transform3D(Basis(x_axis, up, z_axis), (p1 + p2) * 0.5)
	undercarriage_assembly_node.add_child(mi)
	return mi

func _cache_exhaust_backbox_materials(node: Node) -> void:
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
					_exhaust_backbox_mats.append(dup)
	for child in node.get_children():
		_cache_exhaust_backbox_materials(child)

func refresh_exhaust_condition() -> void:
	if _exhaust_backbox_mats.is_empty():
		return
	var is_rusty := false
	if not Global.current_car.is_empty():
		var parts: Dictionary = Global.current_car.get("parts", {})
		if parts.has("exhaust_backbox"):
			is_rusty = float(parts["exhaust_backbox"].get("health", 100.0)) < 100.0
	for mat in _exhaust_backbox_mats:
		var base_col: Color = mat.get_meta("base_albedo", Color(0.65, 0.64, 0.62))
		var base_r: float = float(mat.get_meta("base_roughness", 0.35))
		var base_m: float = float(mat.get_meta("base_metallic", 0.9))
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

func _find_bay_fluid_mesh(root: Node, target_name: String) -> MeshInstance3D:
	if root is MeshInstance3D:
		var n := root.name
		if n == target_name or n.begins_with(target_name + ".") or n.begins_with(target_name + "_"):
			return root as MeshInstance3D
	for child in root.get_children():
		var found := _find_bay_fluid_mesh(child, target_name)
		if found:
			return found
	return null

func _register_fluid_mesh(key: String, mi: MeshInstance3D) -> void:
	if not is_instance_valid(mi) or not mi.mesh:
		return
	var mat: StandardMaterial3D = null
	if mi.get_surface_override_material(0) is StandardMaterial3D:
		mat = mi.get_surface_override_material(0) as StandardMaterial3D
	elif mi.mesh.surface_get_material(0) is StandardMaterial3D:
		mat = mi.mesh.surface_get_material(0) as StandardMaterial3D
	elif mi.mesh is PrimitiveMesh and (mi.mesh as PrimitiveMesh).material is StandardMaterial3D:
		mat = (mi.mesh as PrimitiveMesh).material as StandardMaterial3D
	if not mat:
		return
	var dup := mat.duplicate() as StandardMaterial3D
	mi.set_surface_override_material(0, dup)
	fluid_meshes[key] = {
		"node": mi,
		"mat": dup,
		"base_color": dup.albedo_color,
	}

func _add_bay_box(bname: String, pos: Vector3, sz: Vector3, col: Color, rough: float, metal: float) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	bm.material = mat
	var mi := MeshInstance3D.new()
	mi.name = bname
	mi.mesh = bm
	mi.position = pos
	mi.layers = LAYER_DEFAULT
	engine_bay_node.add_child(mi)
	return mi

func _setup_toolbar_overlay() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 12)
	add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	margin.add_child(hbox)

	lift_btn = Button.new()
	lift_btn.text = "🔼 Raise Lift (0/4)"
	lift_btn.custom_minimum_size = Vector2(158, 36)
	lift_btn.pressed.connect(toggle_lift)
	hbox.add_child(lift_btn)

	lift_arms_btn = Button.new()
	lift_arms_btn.text = "⚙️ Set Lift Arms (0/4)"
	lift_arms_btn.custom_minimum_size = Vector2(168, 36)
	lift_arms_btn.pressed.connect(_toggle_lift_arm_mode)
	hbox.add_child(lift_arms_btn)

	stow_arms_btn = Button.new()
	stow_arms_btn.text = "↩ Stow Arms"
	stow_arms_btn.custom_minimum_size = Vector2(118, 36)
	stow_arms_btn.visible = false
	stow_arms_btn.pressed.connect(stow_all_lift_arms)
	hbox.add_child(stow_arms_btn)

	hood_btn = Button.new()
	hood_btn.text = "🔧 Open Hood"
	hood_btn.custom_minimum_size = Vector2(138, 36)
	hood_btn.pressed.connect(toggle_hood)
	hbox.add_child(hood_btn)

	reset_cam_btn = Button.new()
	reset_cam_btn.text = "🎥 Reset View"
	reset_cam_btn.custom_minimum_size = Vector2(132, 36)
	reset_cam_btn.pressed.connect(reset_camera_view)
	hbox.add_child(reset_cam_btn)

func _setup_bay_switcher_overlay() -> void:
	if Global.garage_capacity <= 1:
		return

	var margin := MarginContainer.new()
	margin.name = "BaySwitcherOverlay"
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	margin.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	margin.add_child(hbox)

	var max_bays := mini(Global.garage_capacity, BAY_X_OFFSETS.size())
	for i in range(max_bays):
		var car: Dictionary = Global.garage_cars[i] if i < Global.garage_cars.size() else {}
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(88, 36)
		if i == Global.active_bay_index:
			btn.text = "● Bay %d" % (i + 1)
			btn.disabled = true
			btn.modulate = Color(0.65, 1.0, 0.72)
			btn.tooltip_text = "Currently viewing Bay %d" % (i + 1)
		elif car.is_empty():
			btn.text = "Bay %d (Empty)" % (i + 1)
			btn.disabled = true
			btn.modulate = Color(0.75, 0.75, 0.75, 0.8)
			btn.tooltip_text = "No car in Bay %d" % (i + 1)
		else:
			btn.text = "Bay %d" % (i + 1)
			btn.tooltip_text = "Switch to %s" % str(car.get("name", "Vehicle"))
			btn.pressed.connect(_on_bay_switch_pressed.bind(i))
		hbox.add_child(btn)

func _on_bay_switch_pressed(bay_index: int) -> void:
	bay_switch_requested.emit(bay_index)

func _setup_marker_tooltip() -> void:
	_marker_tooltip = PanelContainer.new()
	_marker_tooltip.visible = false
	_marker_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.12, 0.92)
	style.border_color = Color(0.35, 0.65, 0.95, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	_marker_tooltip.add_theme_stylebox_override("panel", style)
	add_child(_marker_tooltip)

	_marker_tooltip_label = Label.new()
	_marker_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker_tooltip_label.add_theme_font_size_override("font_size", 14)
	_marker_tooltip_label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	_marker_tooltip.add_child(_marker_tooltip_label)

func _setup_tool_hud_overlay() -> void:
	_tool_hud_overlay = Control.new()
	_tool_hud_overlay.name = "ToolHUDOverlay"
	_tool_hud_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tool_hud_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tool_hud_overlay.draw.connect(_draw_tool_hud)
	add_child(_tool_hud_overlay)

func _draw_tool_hud() -> void:
	if not _tool_hud_active or not (sponge_active or polisher_active):
		return
	var r := 28.0
	var p := _tool_hud_pos
	var bg_col := Color(0.06, 0.09, 0.14, 0.65)
	_tool_hud_overlay.draw_arc(p, r, 0.0, TAU, 32, bg_col, 6.0, true)
	var arc_col := Color(0.32, 0.88, 1.0)
	if polisher_active:
		arc_col = Color.GOLD if _tool_hud_sweet else Color(0.45, 0.82, 1.0)
	elif _tool_hud_progress >= 0.85:
		arc_col = Color(0.35, 1.0, 0.55)
	_tool_hud_overlay.draw_arc(p, r, -PI * 0.5, -PI * 0.5 + clampf(_tool_hud_progress, 0.0, 1.0) * TAU, 32, arc_col, 5.0, true)
	if _tool_hud_label != "":
		_tool_hud_overlay.draw_string(ThemeDB.fallback_font, p + Vector2(-18, 5), _tool_hud_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	if polisher_active and _tool_hud_slow:
		_tool_hud_overlay.draw_string(ThemeDB.fallback_font, p + Vector2(-42, r + 18), "Keep moving!", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.78, 0.32))
	elif polisher_active and _tool_hud_sweet:
		_tool_hud_overlay.draw_string(ThemeDB.fallback_font, p + Vector2(-40, r + 18), "SWEET SPOT!", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.GOLD)

func toggle_lift() -> void:
	if _bad_lift_anim_time > 0.0:
		return
	if lift_raised:
		lift_raised = false
		if target_pitch < MIN_PITCH:
			target_pitch = MIN_PITCH
		Global.play_sound("lift", 0.04)
		_update_lift_toolbar_buttons()
	else:
		if are_all_lift_arms_aligned():
			exit_lift_arm_mode()
			lift_raised = true
			Global.play_sound("lift", 0.04)
			_update_lift_toolbar_buttons()
		else:
			_trigger_bad_lift()

func toggle_hood() -> void:
	hood_open = not hood_open
	Global.play_sound("hood", 0.05)
	if is_instance_valid(hood_btn):
		hood_btn.text = "🔧 Close Hood" if hood_open else "🔧 Open Hood"

func is_zone_accessible(zone: String) -> bool:
	if zone == "engine_bay":
		return hood_open and hood_progress > 0.4
	if zone == "undercarriage":
		return lift_raised and lift_progress > 0.4
	return true

func focus_engine_bay() -> void:
	hood_open = true
	if is_instance_valid(hood_btn):
		hood_btn.text = "🔧 Close Hood"
	var bay_z := engine_bay_node.position.z if is_instance_valid(engine_bay_node) else -1.28
	target_yaw = deg_to_rad(18.0)
	target_pitch = deg_to_rad(48.0)
	target_distance = 3.0
	target_orbit_offset = Vector3(0.0, 0.0, bay_z * 0.72)

func focus_undercarriage() -> void:
	if not lift_raised and not are_all_lift_arms_aligned():
		enter_lift_arm_mode()
		lift_setup_required.emit(get_aligned_arm_count())
		return
	exit_lift_arm_mode()
	lift_raised = true
	_update_lift_toolbar_buttons()
	target_yaw = deg_to_rad(48.0)
	target_pitch = deg_to_rad(-14.0)
	target_distance = 3.8
	target_orbit_offset = Vector3(0.0, -0.35, 0.0)

func reset_camera_view() -> void:
	target_yaw = deg_to_rad(38.0)
	target_pitch = deg_to_rad(22.0)
	target_distance = 5.4
	target_orbit_offset = Vector3.ZERO

func highlight_fluid(fluid_name: String, action: String = "") -> void:
	_active_fluid_name = fluid_name
	_active_fluid_action = action
	if action == "fill" and fluid_name != "":
		if not hood_open:
			toggle_hood()
	elif action == "drain" and fluid_name != "":
		if fluid_name == "engine_oil":
			if not lift_raised:
				if are_all_lift_arms_aligned():
					toggle_lift()
				else:
					enter_lift_arm_mode()
					lift_setup_required.emit(get_aligned_arm_count())
		elif not hood_open:
			toggle_hood()

func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.name = "OrbitCamera"
	camera.fov = 42.0
	camera.near = 0.1
	camera.far = 80.0
	world_root.add_child(camera)

func _setup_hint_overlay() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.11, 0.72)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", style)
	margin.add_child(panel)

	hint_label = Label.new()
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_label.add_theme_font_size_override("font_size", 14)
	hint_label.add_theme_color_override("font_color", Color(0.85, 0.89, 0.94, 0.92))
	hint_label.text = HINT_DEFAULT
	panel.add_child(hint_label)

func _process(delta: float) -> void:
	# Bad-lift tilt & emergency hydraulic stop sequence
	if _bad_lift_anim_time > 0.0:
		_bad_lift_anim_time = maxf(0.0, _bad_lift_anim_time - delta)
		var t := 1.0 - (_bad_lift_anim_time / 1.15)
		var curve := smoothstep(0.0, 0.40, t) if t < 0.40 else (1.0 - smoothstep(0.40, 1.0, t))
		var jitter := sin(t * 52.0) * 0.015 * curve
		if is_instance_valid(car_holder):
			car_holder.position.y = curve * 0.22
			car_holder.rotation = Vector3(
				deg_to_rad(3.5) * _bad_lift_tilt_dir.y * curve + jitter,
				0.0,
				deg_to_rad(-6.0) * _bad_lift_tilt_dir.x * curve + jitter
			)
		if _bad_lift_anim_time <= 0.0:
			if is_instance_valid(car_holder):
				car_holder.position.y = 0.0
				car_holder.rotation = Vector3.ZERO
			lift_progress = 0.0
	else:
		# Animate two-stage 2-post lift (pads contact chassis first, then raise together)
		var target_lift := 1.0 if lift_raised else 0.0
		if not is_equal_approx(lift_progress, target_lift):
			lift_progress = move_toward(lift_progress, target_lift, delta * 0.95)
			var eased_lift := smoothstep(0.0, 1.0, lift_progress)
			var jp: Dictionary = JACK_POINTS_BY_BODY.get(current_body_type, JACK_POINTS_BY_BODY["hatchback"])
			var pad_gap := maxf(0.0, float(jp["chassis_y"]) - PAD_REST_TOP_Y)
			var car_y := 0.0
			var carriage_y_off := 0.0
			var pad_rise := 0.0
			if eased_lift <= LIFT_CONTACT_PHASE:
				var p := eased_lift / LIFT_CONTACT_PHASE
				pad_rise = p * pad_gap
			else:
				var p := (eased_lift - LIFT_CONTACT_PHASE) / (1.0 - LIFT_CONTACT_PHASE)
				pad_rise = pad_gap
				carriage_y_off = p * LIFT_HEIGHT
				car_y = p * LIFT_HEIGHT

			if is_instance_valid(car_holder):
				car_holder.position.y = car_y
			if is_instance_valid(_undercarriage_light):
				_undercarriage_light.light_energy = smoothstep(0.15, 0.95, eased_lift) * 1.85
			for entry in lift_moving_nodes:
				var n: Node3D = entry["node"]
				if is_instance_valid(n):
					n.position.y = float(entry["base_y"]) + carriage_y_off
			for corner in lift_arms.keys():
				var arm: Dictionary = lift_arms[corner]
				var pivot: Node3D = arm["pivot"]
				var spindle: MeshInstance3D = arm["spindle"]
				var pad_mesh: MeshInstance3D = arm["pad_mesh"]
				var pad_ring: MeshInstance3D = arm["pad_ring"]
				pivot.position.y = ARM_BASE_Y + carriage_y_off
				arm["pad_rise"] = pad_rise
				spindle.scale.y = 1.0 + pad_rise * 10.0
				spindle.position.y = 0.02 + pad_rise * 0.5
				pad_mesh.position.y = 0.035 + pad_rise
				pad_ring.position.y = 0.038 + pad_rise
			orbit_target.y = lerpf(0.85, 0.85 + LIFT_HEIGHT * 0.72, maxf(0.0, (eased_lift - LIFT_CONTACT_PHASE) / (1.0 - LIFT_CONTACT_PHASE)))
			_update_lift_toolbar_buttons()

	if _bad_lift_flash_timer > 0.0:
		_bad_lift_flash_timer = maxf(0.0, _bad_lift_flash_timer - delta)

	var show_jack_targets := (lift_arm_mode or _dragging_arm != "" or _bad_lift_flash_timer > 0.0) and not lift_raised and lift_progress <= 0.02
	for corner in jack_point_markers.keys():
		var jm: Node3D = jack_point_markers[corner]["node"]
		jm.visible = show_jack_targets
		if show_jack_targets:
			_update_arm_visual_colors(corner)

	# Animate hood pivot smoothly
	var target_hood := 1.0 if hood_open else 0.0
	if not is_equal_approx(hood_progress, target_hood):
		hood_progress = move_toward(hood_progress, target_hood, delta * 2.4)
		var eased_hood := smoothstep(0.0, 1.0, hood_progress)
		if is_instance_valid(hood_pivot):
			hood_pivot.rotation.x = hood_base_rot_x + deg_to_rad(55.0) * eased_hood
		if is_instance_valid(engine_bay_node):
			engine_bay_node.visible = hood_progress > 0.02

	var smooth := clampf(delta * 10.0, 0.0, 1.0)
	current_yaw = lerpf(current_yaw, target_yaw, smooth)
	current_pitch = lerpf(current_pitch, target_pitch, smooth)
	current_distance = lerpf(current_distance, target_distance, smooth)
	current_orbit_offset = current_orbit_offset.lerp(target_orbit_offset, smooth)
	_apply_camera_transform()

	_bob_time += delta
	if is_instance_valid(_computer_screen_mat):
		var base_e := 1.85 if _computer_hovered else 1.25
		if _computer_has_notif:
			var pulse := 0.5 + 0.5 * sin(_bob_time * 3.8)
			_computer_screen_mat.emission_energy_multiplier = base_e + pulse * 0.85
			if is_instance_valid(_computer_desk_light):
				_computer_desk_light.light_color = Color(0.55, 0.78, 1.0).lerp(Color(1.0, 0.72, 0.25), pulse * 0.65)
				_computer_desk_light.light_energy = 0.65 + pulse * 0.45
		else:
			_computer_screen_mat.emission_energy_multiplier = base_e
			if is_instance_valid(_computer_desk_light):
				_computer_desk_light.light_color = Color(0.52, 0.78, 1.0)
				_computer_desk_light.light_energy = 0.85 if _computer_hovered else 0.55
	if _blocked_notify_cooldown > 0.0:
		_blocked_notify_cooldown -= delta
	if _fluid_fx_cooldown > 0.0:
		_fluid_fx_cooldown -= delta

	# Update zone-gated part markers & hover scale pulse
	var idx := 0
	for p_name in part_markers.keys():
		var entry: Dictionary = part_markers[p_name]
		var marker: MeshInstance3D = entry["node"]
		var discovered: bool = entry.get("discovered", false)
		var zone: String = entry.get("zone", "engine_bay")
		var zone_vis := false
		if zone == "engine_bay":
			zone_vis = hood_progress > 0.25
		elif zone == "undercarriage":
			zone_vis = lift_progress > 0.35
		else:
			zone_vis = true
		var show := discovered and zone_vis
		marker.visible = show
		if show:
			var base_pos: Vector3 = entry["base_pos"]
			marker.position = base_pos + Vector3(0.0, sin(_bob_time * 3.5 + float(idx) * 0.8) * 0.025, 0.0)
			var target_sc := 1.32 if p_name == _hovered_part else 1.0
			marker.scale = marker.scale.lerp(Vector3(target_sc, target_sc, target_sc), clampf(delta * 14.0, 0.0, 1.0))
		idx += 1

	if _hovered_part != "" and (not part_markers.has(_hovered_part) or not (part_markers[_hovered_part]["node"] as MeshInstance3D).visible):
		_hovered_part = ""
		if is_instance_valid(_marker_tooltip):
			_marker_tooltip.visible = false

	# Update fluid component highlight glow & servicing particles
	_update_fluid_highlights()

	# Smoothly animate active 3D sponge / polisher
	if is_instance_valid(_sponge_root):
		_sponge_root.visible = (sponge_active or polisher_active) and _sponge_visible_target
		if _sponge_root.visible:
			var sp_smooth := clampf(delta * 24.0, 0.0, 1.0)
			var anim_basis := _sponge_target_basis
			var anim_pos := _sponge_target_pos
			var can_work := (_can_scrub_supplies and _can_scrub_energy) if sponge_active else _can_polish_energy
			if _is_scrubbing and can_work:
				_sponge_wiggle_phase += delta * (34.0 if polisher_active else 26.0)
				var wiggle_rot := sin(_sponge_wiggle_phase) * (0.28 if polisher_active else 0.14)
				var wiggle_shift := anim_basis.x * (sin(_sponge_wiggle_phase * 1.1) * (0.018 if polisher_active else 0.012))
				anim_basis = anim_basis * Basis(Vector3.UP, wiggle_rot)
				anim_pos += wiggle_shift
			_sponge_root.global_position = _sponge_root.global_position.lerp(anim_pos, sp_smooth)
			var cur_q := _sponge_root.global_transform.basis.orthonormalized().get_rotation_quaternion()
			var tgt_q := anim_basis.orthonormalized().get_rotation_quaternion()
			_sponge_root.global_transform = Transform3D(Basis(cur_q.slerp(tgt_q, sp_smooth)), _sponge_root.global_position)
			_sponge_root.scale = _sponge_root.scale.lerp(_sponge_target_scale, clampf(delta * 18.0, 0.0, 1.0))

	# Flush any dirty decal alpha masks (at most once per frame)
	for entry in dirt_decals:
		if entry["dirty_upload"]:
			entry["dirty_upload"] = false
			var img: Image = entry["work_img"]
			var tex: ImageTexture = entry["work_tex"]
			if img and tex:
				img.set_data(DIRT_MASK_SIZE, DIRT_MASK_SIZE, false, Image.FORMAT_RGBA8, entry["work_bytes"])
				tex.update(img)

	_update_fx_pools(delta)
	_last_hud_scrub_time += delta
	if _is_scrubbing and polisher_active and _tool_hud_active:
		if _last_hud_scrub_time > 0.12:
			_smoothed_stroke_speed = lerpf(_smoothed_stroke_speed, 0.0, clampf(delta * 5.0, 0.0, 1.0))
		if _smoothed_stroke_speed < 0.12:
			_slow_polish_timer += delta
			_tool_hud_slow = (_slow_polish_timer > 0.4)
			_tool_hud_sweet = false
		else:
			_slow_polish_timer = 0.0
			_tool_hud_slow = false
	elif not _is_scrubbing:
		_tool_hud_active = false
		_tool_hud_slow = false
		_tool_hud_sweet = false
		_slow_polish_timer = 0.0
		_smoothed_stroke_speed = 0.0
	if is_instance_valid(_tool_hud_overlay):
		_tool_hud_overlay.queue_redraw()

func _update_fx_pools(delta: float) -> void:
	# 3D exhaust smoke emissions from tailpipe
	if _exhaust_active and _exhaust_kind != "ev" and is_instance_valid(_exhaust_tip_node):
		var rate := 0.22
		var base_col := Color(0.84, 0.88, 0.92, 0.24)
		var base_sc := 0.14
		match _exhaust_kind:
			"blue":
				rate = 0.075
				base_col = Color(0.42, 0.58, 0.90, 0.60)
				base_sc = 0.22
			"white":
				rate = 0.065
				base_col = Color(0.92, 0.95, 1.0, 0.66)
				base_sc = 0.26
			"black":
				rate = 0.07
				base_col = Color(0.18, 0.19, 0.22, 0.72)
				base_sc = 0.24
			"rich":
				rate = 0.11
				base_col = Color(0.54, 0.56, 0.60, 0.46)
				base_sc = 0.19
		_exhaust_spawn_timer -= delta * clampf(_exhaust_intensity, 0.6, 3.0)
		if _exhaust_spawn_timer <= 0.0:
			_exhaust_spawn_timer = rate
			for sm in _exhaust_pool:
				if float(sm["life"]) <= 0.0:
					var node: MeshInstance3D = sm["node"]
					var mat: StandardMaterial3D = sm["mat"]
					node.global_position = _exhaust_tip_node.global_position + Vector3(randf_range(-0.03, 0.03), randf_range(-0.02, 0.02), 0.06)
					sm["vel"] = Vector3(randf_range(-0.14, 0.14), randf_range(0.18, 0.36), randf_range(0.85, 1.45) * clampf(_exhaust_intensity, 0.7, 2.2))
					sm["max_life"] = randf_range(1.1, 1.75)
					sm["life"] = sm["max_life"]
					sm["base_scale"] = base_sc * randf_range(0.75, 1.15)
					sm["base_alpha"] = base_col.a
					mat.albedo_color = base_col
					node.scale = Vector3.ONE * float(sm["base_scale"]) * 0.55
					node.visible = true
					break

	for sm in _exhaust_pool:
		var s_life := float(sm["life"])
		if s_life <= 0.0:
			continue
		s_life -= delta
		sm["life"] = s_life
		var s_node: MeshInstance3D = sm["node"]
		if s_life <= 0.0:
			s_node.visible = false
			continue
		var s_t := 1.0 - (s_life / float(sm["max_life"]))
		s_node.global_position += (sm["vel"] as Vector3) * delta
		sm["vel"] = (sm["vel"] as Vector3) * (1.0 - clampf(delta * 1.4, 0.0, 1.0)) + Vector3(0.0, 0.35 * delta, 0.0)
		var sc := float(sm["base_scale"]) * (0.55 + s_t * 2.1)
		s_node.scale = Vector3(sc, sc, sc)
		var s_mat: StandardMaterial3D = sm["mat"]
		s_mat.albedo_color.a = float(sm["base_alpha"]) * (1.0 - s_t * s_t)

	for b in _bubble_pool:
		var life := float(b["life"])
		if life <= 0.0:
			continue
		life -= delta
		b["life"] = life
		var node: MeshInstance3D = b["node"]
		if life <= 0.0:
			node.visible = false
			continue
		var max_life := float(b["max_life"])
		var t := 1.0 - (life / max_life)
		node.global_position += (b["vel"] as Vector3) * delta
		b["vel"] = (b["vel"] as Vector3) * (1.0 - clampf(delta * 2.2, 0.0, 1.0)) + Vector3(0.0, 0.25 * delta, 0.0)
		var sc := float(b["base_scale"]) * (0.65 + t * 0.75)
		node.scale = Vector3(sc, sc, sc)
		var mat: StandardMaterial3D = b["mat"]
		mat.albedo_color.a = (1.0 - t * t) * 0.72

	for sp in _sparkle_pool:
		var life := float(sp["life"])
		if life <= 0.0:
			continue
		life -= delta
		sp["life"] = life
		var node: MeshInstance3D = sp["node"]
		if life <= 0.0:
			node.visible = false
			continue
		var max_life := float(sp["max_life"])
		var t := 1.0 - (life / max_life)
		node.global_position += (sp["vel"] as Vector3) * delta
		var sc := float(sp["base_scale"]) * sin(t * PI) * 1.45
		node.scale = Vector3(sc, sc, sc)
		var mat: StandardMaterial3D = sp["mat"]
		mat.albedo_color.a = (1.0 - t) * 0.95

func _spawn_soap_bubbles(world_pos: Vector3, world_normal: Vector3, count: int) -> void:
	if _bubble_pool.is_empty():
		return
	var tangent := world_normal.cross(Vector3.UP)
	if tangent.length_squared() < 0.01:
		tangent = world_normal.cross(Vector3.RIGHT)
	tangent = tangent.normalized()
	var bitangent := world_normal.cross(tangent).normalized()

	for _i in range(count):
		var b: Dictionary = _bubble_pool[_bubble_cursor]
		_bubble_cursor = (_bubble_cursor + 1) % _bubble_pool.size()
		var node: MeshInstance3D = b["node"]
		var ang := randf() * TAU
		var rad := randf_range(0.04, 0.115)
		var offset := (tangent * cos(ang) + bitangent * sin(ang)) * rad + world_normal * randf_range(0.012, 0.045)
		node.global_position = world_pos + offset
		var bs := randf_range(0.010, 0.028)
		b["base_scale"] = bs
		node.scale = Vector3(bs, bs, bs)
		b["vel"] = world_normal * randf_range(0.18, 0.42) + (tangent * cos(ang) + bitangent * sin(ang)) * randf_range(0.08, 0.25)
		var ml := randf_range(0.35, 0.72)
		b["max_life"] = ml
		b["life"] = ml
		(b["mat"] as StandardMaterial3D).albedo_color.a = 0.66
		node.visible = true

func _spawn_clean_sparkles(world_pos: Vector3, world_normal: Vector3, count: int) -> void:
	if _sparkle_pool.is_empty():
		return
	var tangent := world_normal.cross(Vector3.UP)
	if tangent.length_squared() < 0.01:
		tangent = world_normal.cross(Vector3.RIGHT)
	tangent = tangent.normalized()
	var bitangent := world_normal.cross(tangent).normalized()

	for i in range(count):
		var sp: Dictionary = _sparkle_pool[_sparkle_cursor]
		_sparkle_cursor = (_sparkle_cursor + 1) % _sparkle_pool.size()
		var node: MeshInstance3D = sp["node"]
		var ang := (float(i) / float(max(count, 1))) * TAU + randf_range(-0.2, 0.2)
		var offset := (tangent * cos(ang) + bitangent * sin(ang)) * randf_range(0.04, 0.16) + world_normal * 0.05
		node.global_position = world_pos + offset
		var bs := randf_range(0.016, 0.032)
		sp["base_scale"] = bs
		node.scale = Vector3(bs, bs, bs)
		sp["vel"] = world_normal * randf_range(0.28, 0.60) + (tangent * cos(ang) + bitangent * sin(ang)) * randf_range(0.25, 0.55)
		var ml := randf_range(0.38, 0.62)
		sp["max_life"] = ml
		sp["life"] = ml
		node.visible = true

func _update_fluid_highlights() -> void:
	var pulse := 0.55 + 0.45 * sin(_bob_time * 6.0)
	var target_key := ""
	if _active_fluid_name == "engine_oil":
		target_key = "engine_oil_drain" if _active_fluid_action == "drain" else "engine_oil_fill"
	elif _active_fluid_name != "":
		target_key = _active_fluid_name

	for key in fluid_meshes.keys():
		var info: Dictionary = fluid_meshes[key]
		var mat: StandardMaterial3D = info["mat"]
		var node: MeshInstance3D = info["node"]
		if not is_instance_valid(node) or not mat:
			continue
		if key == target_key:
			mat.emission_enabled = true
			if _active_fluid_action == "fill":
				mat.emission = Color(0.18, 0.92, 0.55)
				mat.emission_energy_multiplier = 1.1 + pulse * 1.3
			elif _active_fluid_action == "drain":
				mat.emission = Color(0.98, 0.58, 0.14)
				mat.emission_energy_multiplier = 1.1 + pulse * 1.3
			else:
				mat.emission = Color(0.32, 0.72, 1.0)
				mat.emission_energy_multiplier = 0.6 + pulse * 0.7

			if _active_fluid_action != "" and _fluid_fx_cooldown <= 0.0:
				_fluid_fx_cooldown = 0.18
				var fx_dir := Vector3.DOWN if _active_fluid_action == "drain" else Vector3.UP
				_spawn_clean_sparkles(node.global_position, fx_dir, 2)
		else:
			mat.emission_enabled = false

func _apply_camera_transform() -> void:
	if not is_instance_valid(camera):
		return
	var focus_pt := orbit_target + current_orbit_offset
	var offset := Vector3(
		sin(current_yaw) * cos(current_pitch),
		sin(current_pitch),
		cos(current_yaw) * cos(current_pitch)
	) * current_distance
	var pos := focus_pt + offset
	pos.x = clampf(pos.x, CAM_MIN_X, CAM_MAX_X)
	pos.z = clampf(pos.z, CAM_MIN_Z, CAM_MAX_Z)
	pos.y = clampf(pos.y, CAM_MIN_Y, CAM_MAX_Y)
	camera.position = pos
	camera.look_at(focus_pt, Vector3.UP)

func _on_viewport_mouse_exited() -> void:
	if not _is_scrubbing:
		_sponge_visible_target = false
		_has_prev_hit = false
	_hovered_part = ""
	if is_instance_valid(_marker_tooltip):
		_marker_tooltip.visible = false

func _gui_input(event: InputEvent) -> void:
	var tool_active := sponge_active or polisher_active
	if event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		if mg.factor > 0.01:
			target_distance = clampf(target_distance / mg.factor, MIN_DISTANCE, MAX_DISTANCE)
		accept_event()
		return
	elif event is InputEventPanGesture:
		var pg := event as InputEventPanGesture
		target_distance = clampf(target_distance + pg.delta.y * 0.14, MIN_DISTANCE, MAX_DISTANCE)
		accept_event()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			target_distance = clampf(target_distance - 0.45, MIN_DISTANCE, MAX_DISTANCE)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			target_distance = clampf(target_distance + 0.45, MIN_DISTANCE, MAX_DISTANCE)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_is_orbiting = mb.pressed
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if tool_active:
				_is_orbiting = false
				if mb.pressed:
					_is_scrubbing = true
					_has_prev_hit = false
					_update_sponge_hover_or_scrub(mb.position, true, true)
				else:
					_is_scrubbing = false
					_has_prev_hit = false
					_sponge_target_scale = Vector3.ONE
			else:
				if mb.pressed:
					var pad_hit := _find_lift_pad_at(mb.position)
					if pad_hit != "":
						_dragging_arm = pad_hit
						_hovered_arm = pad_hit
						_is_orbiting = false
						_update_arm_visual_colors(pad_hit)
						_update_arm_tooltip(pad_hit, mb.position)
					else:
						_left_press_pos = mb.position
						_left_dragged = false
						_is_orbiting = true
				else:
					if _dragging_arm != "":
						var done_corner := _dragging_arm
						_dragging_arm = ""
						var arm: Dictionary = lift_arms[done_corner]
						var jp_world := get_jack_point_world(done_corner)
						var yaw: float = float(arm["yaw"])
						var arm_len: float = float(arm["len"])
						var tip_w := (arm["base_pos"] as Vector3) + Vector3(cos(yaw) * arm_len, 0.0, -sin(yaw) * arm_len)
						if Vector2(tip_w.x - jp_world.x, tip_w.z - jp_world.z).length() <= JACK_SNAP_RADIUS:
							var dx := jp_world.x - (arm["base_pos"] as Vector3).x
							var dz := jp_world.z - (arm["base_pos"] as Vector3).z
							arm["yaw"] = _clamp_arm_yaw(done_corner, atan2(-dz, dx))
							arm["len"] = clampf(Vector2(dx, dz).length(), MIN_ARM_LEN, MAX_ARM_LEN)
							_apply_arm_transform(done_corner)
							Global.play_sound("repair")
							_spawn_clean_sparkles(jp_world, Vector3.UP, 6)
						else:
							_update_arm_visual_colors(done_corner)
						_update_lift_toolbar_buttons()
						lift_arms_changed.emit(get_aligned_arm_count(), get_lift_arms_state())
					else:
						_is_orbiting = false
						if not _left_dragged:
							_try_click_marker_at(mb.position)
			accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging_arm != "":
			_update_arm_from_screen_pos(_dragging_arm, mm.position)
			_update_arm_tooltip(_dragging_arm, mm.position)
			accept_event()
		elif _is_orbiting:
			if mm.position.distance_to(_left_press_pos) > 5.0:
				_left_dragged = true
			var min_p := MIN_PITCH_LIFTED if lift_progress > 0.45 else MIN_PITCH
			target_yaw -= mm.relative.x * 0.0075
			target_pitch = clampf(target_pitch + mm.relative.y * 0.0065, min_p, MAX_PITCH)
			_hovered_part = ""
			_hovered_arm = ""
			_computer_hovered = false
			if is_instance_valid(_marker_tooltip):
				_marker_tooltip.visible = false
			accept_event()
		elif tool_active:
			var dragging := (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
			_is_scrubbing = dragging
			_update_sponge_hover_or_scrub(mm.position, dragging, false)
			accept_event()
		else:
			var pad_hover := _find_lift_pad_at(mm.position)
			if pad_hover != "":
				var prev_h := _hovered_arm
				_hovered_arm = pad_hover
				_hovered_part = ""
				if prev_h != "" and prev_h != pad_hover:
					_update_arm_visual_colors(prev_h)
				_update_arm_visual_colors(pad_hover)
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				_update_arm_tooltip(pad_hover, mm.position)
			else:
				if _hovered_arm != "":
					var old_h := _hovered_arm
					_hovered_arm = ""
					_update_arm_visual_colors(old_h)
				_update_marker_hover(mm.position)

func _to_container_screen_pos(world_pos: Vector3) -> Vector2:
	var projected := camera.unproject_position(world_pos)
	var vp_sz := Vector2(sub_viewport.size)
	if vp_sz.x > 1.0 and vp_sz.y > 1.0 and size.x > 1.0 and size.y > 1.0:
		return Vector2(projected.x * size.x / vp_sz.x, projected.y * size.y / vp_sz.y)
	return projected

func _find_marker_at(screen_pos: Vector2, max_dist: float = 30.0) -> String:
	if not is_instance_valid(camera):
		return ""
	var best_part := ""
	var best_dist := max_dist
	for p_name in part_markers.keys():
		var marker: MeshInstance3D = part_markers[p_name]["node"]
		if not is_instance_valid(marker) or not marker.visible:
			continue
		var world_pos := marker.global_position
		if camera.is_position_behind(world_pos):
			continue
		var projected := _to_container_screen_pos(world_pos)
		var d := projected.distance_to(screen_pos)
		if d < best_dist:
			best_dist = d
			best_part = p_name
	return best_part

func _update_marker_hover(screen_pos: Vector2) -> void:
	var hit_part := _find_marker_at(screen_pos, 30.0)
	_hovered_part = hit_part
	if not is_instance_valid(_marker_tooltip) or not is_instance_valid(_marker_tooltip_label):
		return
	if hit_part == "":
		if _update_computer_hover(screen_pos):
			return
		_marker_tooltip.visible = false
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		return
	_computer_hovered = false
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var entry: Dictionary = part_markers[hit_part]
	var pretty_name := hit_part.replace("_", " ").capitalize()
	var zone_label := "Engine Bay" if entry.get("zone", "") == "engine_bay" else "Undercarriage"
	var status_txt := str(entry.get("status_text", ""))
	if status_txt != "":
		_marker_tooltip_label.text = "%s\n%s • %s" % [pretty_name, status_txt, zone_label]
	else:
		_marker_tooltip_label.text = "%s\n%s" % [pretty_name, zone_label]
	_marker_tooltip.visible = true
	_marker_tooltip.reset_size()
	var tip_sz := _marker_tooltip.size
	var tx := clampf(screen_pos.x + 16.0, 8.0, maxf(8.0, size.x - tip_sz.x - 8.0))
	var ty := clampf(screen_pos.y - tip_sz.y - 12.0, 8.0, maxf(8.0, size.y - tip_sz.y - 8.0))
	_marker_tooltip.position = Vector2(tx, ty)

func _try_click_marker_at(screen_pos: Vector2) -> void:
	var best_part := _find_marker_at(screen_pos, 32.0)
	if best_part != "":
		part_marker_clicked.emit(best_part)
		return
	if _raycast_computer(screen_pos):
		computer_clicked.emit()

func _setup_computer_desk() -> void:
	if is_instance_valid(computer_desk_node):
		computer_desk_node.queue_free()
		computer_desk_node = null
	if not is_instance_valid(garage_instance):
		return
	if not ResourceLoader.exists(COMPUTER_DESK_MODEL_PATH):
		push_warning("Missing computer desk model: " + COMPUTER_DESK_MODEL_PATH)
		return
	var desk_res := load(COMPUTER_DESK_MODEL_PATH) as PackedScene
	if not desk_res:
		return

	computer_desk_node = desk_res.instantiate() as Node3D
	computer_desk_node.name = "ComputerDesk"
	computer_desk_node.position = COMPUTER_DESK_POS
	garage_instance.add_child(computer_desk_node)
	_set_layers_recursive(computer_desk_node, LAYER_DEFAULT)

	# Local soft glow lighting the desk surface & wall beneath the job board
	_computer_desk_light = OmniLight3D.new()
	_computer_desk_light.position = Vector3(-0.06, 1.18, 0.36)
	_computer_desk_light.omni_range = 3.2
	_computer_desk_light.light_energy = 0.55
	_computer_desk_light.light_color = Color(0.52, 0.78, 1.0)
	computer_desk_node.add_child(_computer_desk_light)

	# Dedicated clickable collider wrapping desk, monitor, PC tower & chair footprint
	var hit_body := StaticBody3D.new()
	hit_body.name = "ComputerClickBody"
	hit_body.collision_layer = COLLISION_LAYER_COMPUTER
	hit_body.collision_mask = 0
	var col_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.66, 1.32, 0.88)
	col_shape.shape = box
	col_shape.position = Vector3(0.0, 0.66, -0.02)
	hit_body.add_child(col_shape)
	computer_desk_node.add_child(hit_body)

	# Locate monitor screen mesh and apply crisp emissive dashboard texture
	var scr_mi := _find_mesh_by_name(computer_desk_node, "ComputerScreen")
	if scr_mi:
		_computer_screen_mat = StandardMaterial3D.new()
		_computer_screen_mat.roughness = 0.18
		_computer_screen_mat.metallic = 0.05
		_computer_screen_mat.emission_enabled = true
		_computer_screen_mat.emission_energy_multiplier = 1.25
		scr_mi.material_override = _computer_screen_mat
		refresh_computer_notifications()

func refresh_computer_notifications() -> void:
	if not is_instance_valid(_computer_screen_mat):
		return
	var unread_msgs := 0
	for m in Global.messages:
		if not m.get("read", true):
			unread_msgs += 1
	var unread_deliv := int(Global.unread_deliveries)
	_computer_unread_msgs = unread_msgs
	_computer_unread_deliveries = unread_deliv
	_computer_has_notif = (unread_msgs > 0 or unread_deliv > 0)

	var tex := _build_computer_screen_texture(unread_msgs, unread_deliv)
	_computer_screen_mat.albedo_texture = tex
	_computer_screen_mat.emission_texture = tex
	_computer_screen_mat.emission = Color(1.0, 1.0, 1.0)

func _build_computer_screen_texture(unread_msgs: int, unread_deliv: int) -> ImageTexture:
	var w := 256
	var h := 152
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.05, 0.09, 0.15))

	# Top taskbar / header bar
	img.fill_rect(Rect2i(0, 0, w, 20), Color(0.09, 0.17, 0.28))
	img.fill_rect(Rect2i(8, 6, 46, 8), Color(0.92, 0.72, 0.16)) # Garage logo bar
	img.fill_rect(Rect2i(62, 7, 36, 6), Color(0.45, 0.65, 0.85))
	img.fill_rect(Rect2i(104, 7, 36, 6), Color(0.32, 0.48, 0.65))

	# Left sidebar (Marketplace / Orders / Offers)
	img.fill_rect(Rect2i(8, 28, 56, 110), Color(0.08, 0.13, 0.21))
	img.fill_rect(Rect2i(14, 36, 44, 10), Color(0.18, 0.46, 0.78))
	img.fill_rect(Rect2i(14, 52, 40, 8), Color(0.24, 0.34, 0.46))
	img.fill_rect(Rect2i(14, 66, 44, 8), Color(0.24, 0.34, 0.46))
	img.fill_rect(Rect2i(14, 80, 36, 8), Color(0.24, 0.34, 0.46))

	# Listing cards grid (2x2)
	var card_colors := [Color(0.12, 0.20, 0.30), Color(0.11, 0.18, 0.28)]
	for row in range(2):
		for col in range(2):
			var cx := 74 + col * 86
			var cy := 28 + row * 56
			img.fill_rect(Rect2i(cx, cy, 80, 48), card_colors[(row + col) % 2])
			# Thumbnail block
			img.fill_rect(Rect2i(cx + 5, cy + 5, 70, 22), Color(0.18, 0.34, 0.50))
			# Accent car bar inside thumbnail
			var bar_col := Color(0.82, 0.24, 0.22) if (row == 0 and col == 0) else (Color(0.25, 0.58, 0.88) if (row == 0) else Color(0.32, 0.70, 0.44))
			img.fill_rect(Rect2i(cx + 18, cy + 12, 44, 9), bar_col)
			# Title + price lines
			img.fill_rect(Rect2i(cx + 5, cy + 31, 48, 5), Color(0.75, 0.82, 0.90))
			img.fill_rect(Rect2i(cx + 5, cy + 39, 30, 5), Color(0.95, 0.78, 0.22))

	# Notification badges (top-right) when unread messages or deliveries exist
	if unread_msgs > 0 or unread_deliv > 0:
		var badge_col := Color(1.0, 0.36, 0.22) if unread_msgs > 0 else Color(1.0, 0.74, 0.16)
		img.fill_rect(Rect2i(w - 58, 2, 54, 16), badge_col)
		img.fill_rect(Rect2i(w - 50, 6, 12, 8), Color(1.0, 0.98, 0.92))
		img.fill_rect(Rect2i(w - 32, 8, 20, 4), Color(1.0, 0.98, 0.92))
		# Outer alert border glow on header bottom
		img.fill_rect(Rect2i(0, 19, w, 2), badge_col)
		if unread_msgs > 0 and unread_deliv > 0:
			# Second badge pill for deliveries
			img.fill_rect(Rect2i(w - 86, 2, 24, 16), Color(1.0, 0.74, 0.16))
			img.fill_rect(Rect2i(w - 80, 6, 12, 8), Color(0.12, 0.10, 0.06))

	return ImageTexture.create_from_image(img)

func _raycast_computer(screen_pos: Vector2) -> bool:
	if not is_instance_valid(camera) or not is_instance_valid(world_root) or not is_instance_valid(computer_desk_node):
		return false
	var vp_pos := screen_pos
	if size.x > 1.0 and size.y > 1.0 and is_instance_valid(sub_viewport):
		var vp_sz := Vector2(sub_viewport.size)
		vp_pos = Vector2(screen_pos.x * vp_sz.x / size.x, screen_pos.y * vp_sz.y / size.y)
	var origin := camera.project_ray_origin(vp_pos)
	var dir := camera.project_ray_normal(vp_pos)
	var space := world_root.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 32.0, COLLISION_LAYER_COMPUTER)
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var res := space.intersect_ray(q)
	return not res.is_empty()

func _update_computer_hover(screen_pos: Vector2) -> bool:
	var hit := _raycast_computer(screen_pos)
	_computer_hovered = hit
	if not hit:
		return false
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if is_instance_valid(_marker_tooltip) and is_instance_valid(_marker_tooltip_label):
		var parts: Array[String] = []
		if _computer_unread_msgs > 0:
			parts.append("%d new message%s" % [_computer_unread_msgs, "s" if _computer_unread_msgs > 1 else ""])
		if _computer_unread_deliveries > 0:
			parts.append("%d deliver%s" % [_computer_unread_deliveries, "ies" if _computer_unread_deliveries > 1 else "y"])
		var detail := " • ".join(parts) + "\nClick to open Marketplace" if not parts.is_empty() else "Click to open Marketplace & Orders"
		_marker_tooltip_label.text = "Workshop Computer\n" + detail
		_marker_tooltip.visible = true
		_marker_tooltip.reset_size()
		var tip_sz := _marker_tooltip.size
		var tx := clampf(screen_pos.x + 16.0, 8.0, maxf(8.0, size.x - tip_sz.x - 8.0))
		var ty := clampf(screen_pos.y - tip_sz.y - 12.0, 8.0, maxf(8.0, size.y - tip_sz.y - 8.0))
		_marker_tooltip.position = Vector2(tx, ty)
	return true

func _build_aligned_basis(normal: Vector3, preferred_forward: Vector3) -> Basis:
	var up := normal.normalized()
	var x_axis := preferred_forward - up * preferred_forward.dot(up)
	if x_axis.length_squared() < 1e-5:
		x_axis = Vector3.RIGHT - up * Vector3.RIGHT.dot(up)
	if x_axis.length_squared() < 1e-5:
		x_axis = Vector3.FORWARD - up * Vector3.FORWARD.dot(up)
	x_axis = x_axis.normalized()
	var z_axis := x_axis.cross(up).normalized()
	return Basis(x_axis, up, z_axis).orthonormalized()

func _raycast_car_surface(screen_pos: Vector2) -> Dictionary:
	if not is_instance_valid(camera) or not is_instance_valid(world_root):
		return {}
	var vp := camera.get_viewport()
	if not vp:
		return {}
	# Map SubViewportContainer local mouse pos into SubViewport coordinates
	var vp_pos := screen_pos
	if size.x > 1.0 and size.y > 1.0:
		var vp_sz := Vector2(sub_viewport.size)
		vp_pos = Vector2(screen_pos.x * vp_sz.x / size.x, screen_pos.y * vp_sz.y / size.y)

	var ray_orig := camera.project_ray_origin(vp_pos)
	var ray_dir := camera.project_ray_normal(vp_pos)
	var space_state := world_root.get_world_3d().direct_space_state
	if not space_state:
		return {}
	var query := PhysicsRayQueryParameters3D.create(ray_orig, ray_orig + ray_dir * 25.0, COLLISION_LAYER_CAR_SURFACE)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hit := space_state.intersect_ray(query)
	if hit.is_empty():
		return {}
	var hit_normal: Vector3 = hit["normal"]
	if hit_normal.dot(ray_dir) > 0.0:
		hit_normal = -hit_normal
	var collider: Object = hit["collider"]
	var panel := str(collider.get_meta("panel", "body")) if collider else "body"
	return {
		"position": hit["position"],
		"normal": hit_normal.normalized(),
		"panel": panel,
		"ray_dir": ray_dir,
	}

func _update_sponge_hover_or_scrub(screen_pos: Vector2, is_scrubbing: bool, is_click: bool) -> void:
	var hit := _raycast_car_surface(screen_pos)
	if hit.is_empty():
		_sponge_visible_target = false
		_has_prev_hit = false
		_sponge_target_scale = Vector3.ONE
		return

	var hit_pos: Vector3 = hit["position"]
	var hit_normal: Vector3 = hit["normal"]
	var hit_panel: String = hit["panel"]

	var move_fwd := Vector3.FORWARD
	if _has_prev_hit and hit_panel == _last_hit_panel:
		var delta_vec := hit_pos - _last_hit_pos
		if delta_vec.length_squared() > 0.0001:
			move_fwd = delta_vec.normalized()
	elif absf(hit_normal.x) > 0.5:
		move_fwd = car_holder.global_transform.basis.z if is_instance_valid(car_holder) else Vector3.BACK

	_sponge_visible_target = true
	_sponge_target_pos = hit_pos + hit_normal * (SPONGE_BASE_SURFACE_OFFSET if not is_scrubbing else 0.002)
	_sponge_target_basis = _build_aligned_basis(hit_normal, move_fwd)
	_sponge_target_scale = Vector3(1.06, 0.76, 1.06) if is_scrubbing else Vector3.ONE

	# Snap immediately on first reveal so sponge never flies in from origin
	if is_instance_valid(_sponge_root) and not _sponge_root.visible:
		_sponge_root.global_position = _sponge_target_pos
		_sponge_root.global_transform = Transform3D(_sponge_target_basis, _sponge_target_pos)
		_sponge_root.scale = _sponge_target_scale

	if is_scrubbing:
		if polisher_active:
			if not _can_polish_energy:
				if _blocked_notify_cooldown <= 0.0:
					_blocked_notify_cooldown = 0.75
					polish_blocked.emit("energy")
				return
			var stroke_dist := 0.08 if is_click else (hit_pos.distance_to(_last_hit_pos) if _has_prev_hit else 0.04)
			var dt := maxf(_last_hud_scrub_time, 0.016)
			_last_hud_scrub_time = 0.0
			var inst_speed := stroke_dist / dt
			_smoothed_stroke_speed = lerpf(_smoothed_stroke_speed, inst_speed, 0.35)
			var in_sweet := (_smoothed_stroke_speed >= 0.35 and _smoothed_stroke_speed <= 2.4)
			_tool_hud_active = true
			_tool_hud_pos = screen_pos
			_tool_hud_progress = _current_polish
			_tool_hud_label = "%d%%" % int(round(_current_polish * 100.0))
			_tool_hud_sweet = in_sweet
			if _current_polish < 1.0 and stroke_dist > 0.002:
				var gain_mult := 1.45 if in_sweet else 1.0
				var next_polish := clampf(_current_polish + stroke_dist * 0.16 * _brush_radius_mult * gain_mult, 0.0, 1.0)
				var completed := (next_polish >= 1.0)
				_current_polish = next_polish
				_tool_hud_progress = _current_polish
				_tool_hud_label = "%d%%" % int(round(_current_polish * 100.0))
				set_car_paint(_current_paint_idx, _current_polish)
				if hit_pos.distance_to(_last_bubble_pos) >= 0.06 or is_click or completed:
					_last_bubble_pos = hit_pos
					_spawn_clean_sparkles(hit_pos, hit_normal, 6 if completed else (4 if in_sweet else 2))
				if completed or absf(_current_polish - _last_polish_emit_step) >= 0.04:
					_last_polish_emit_step = _current_polish
					polish_progress.emit(_current_polish, completed, screen_pos)
		else:
			if not _can_scrub_energy:
				if _blocked_notify_cooldown <= 0.0:
					_blocked_notify_cooldown = 0.75
					scrub_blocked.emit("energy")
				return
			if not _can_scrub_supplies:
				if _blocked_notify_cooldown <= 0.0:
					_blocked_notify_cooldown = 0.75
					scrub_blocked.emit("supplies")
				return

			var prev_pos := _last_hit_pos if (_has_prev_hit and hit_panel == _last_hit_panel) else hit_pos
			var wiped := apply_scrub_stroke_world(hit_pos, prev_pos, hit_normal, hit_panel, screen_pos, is_click)
			if is_click or hit_pos.distance_to(_last_bubble_pos) >= 0.028 or wiped:
				_last_bubble_pos = hit_pos
				_spawn_soap_bubbles(hit_pos, hit_normal, 3 if wiped else 2)

	_last_hit_pos = hit_pos
	_last_hit_normal = hit_normal
	_last_hit_panel = hit_panel
	_has_prev_hit = true

func apply_scrub_stroke_world(hit_pos: Vector3, prev_pos: Vector3, hit_normal: Vector3, hit_panel: String, screen_pos: Vector2, is_click: bool) -> bool:
	var any_wiped := false
	for i in range(dirt_decals.size()):
		var entry: Dictionary = dirt_decals[i]
		if float(entry["health"]) <= 0.0:
			continue
		if entry["panel"] != hit_panel:
			continue
		var decal: Decal = entry["decal"]
		if not is_instance_valid(decal) or not decal.visible:
			continue
		var decal_n := decal.global_transform.basis.y.normalized()
		if decal_n.dot(hit_normal) < 0.25:
			continue
		var eff_radius := SPONGE_BRUSH_RADIUS_M * _brush_radius_mult
		var max_rad := maxf(decal.size.x, decal.size.z) * 0.55 + eff_radius
		if decal.global_position.distance_to(hit_pos) > max_rad and decal.global_position.distance_to(prev_pos) > max_rad:
			continue

		var local_curr := decal.to_local(hit_pos)
		var local_prev := decal.to_local(prev_pos)
		var u0 := local_prev.x / decal.size.x + 0.5
		var v0 := local_prev.z / decal.size.z + 0.5
		var u1 := local_curr.x / decal.size.x + 0.5
		var v1 := local_curr.z / decal.size.z + 0.5
		var rad_u := eff_radius / maxf(decal.size.x, 0.05)
		var rad_v := eff_radius / maxf(decal.size.z, 0.05)
		var strength := 0.52 if is_click else 0.42

		var removed := _erase_decal_segment(entry, u0, v0, u1, v1, rad_u, rad_v, strength)
		if removed > 0.001:
			any_wiped = true
			var new_health := clampf(float(entry["current_alpha_sum"]) / float(entry["initial_alpha_sum"]), 0.0, 1.0)
			var is_completed := false
			if new_health < DIRT_COMPLETE_THRESHOLD:
				new_health = 0.0
				is_completed = true
				entry["health"] = 0.0
				decal.visible = false
				_spawn_clean_sparkles(decal.global_position, decal_n, 10)
			else:
				entry["health"] = new_health
			_tool_hud_active = true
			_tool_hud_pos = screen_pos
			_tool_hud_progress = 1.0 - new_health
			_tool_hud_label = "%d%%" % int(round((1.0 - new_health) * 100.0))
			_tool_hud_sweet = false
			dirt_scrub_progress.emit(i, new_health, is_completed, screen_pos)
	return any_wiped

func _erase_decal_segment(entry: Dictionary, u0: float, v0: float, u1: float, v1: float, rad_u: float, rad_v: float, strength: float) -> float:
	var min_u := clampi(int(floor((minf(u0, u1) - rad_u) * DIRT_MASK_SIZE)), 0, DIRT_MASK_SIZE - 1)
	var max_u := clampi(int(ceil((maxf(u0, u1) + rad_u) * DIRT_MASK_SIZE)), 0, DIRT_MASK_SIZE - 1)
	var min_v := clampi(int(floor((minf(v0, v1) - rad_v) * DIRT_MASK_SIZE)), 0, DIRT_MASK_SIZE - 1)
	var max_v := clampi(int(ceil((maxf(v0, v1) + rad_v) * DIRT_MASK_SIZE)), 0, DIRT_MASK_SIZE - 1)
	if min_u > max_u or min_v > max_v:
		return 0.0

	var seg_dx := u1 - u0
	var seg_dy := v1 - v0
	var seg_len2 := seg_dx * seg_dx + seg_dy * seg_dy
	var inv_ru := 1.0 / maxf(rad_u, 0.001)
	var inv_rv := 1.0 / maxf(rad_v, 0.001)

	var work_alpha: PackedFloat32Array = entry["work_alpha"]
	var work_bytes: PackedByteArray = entry["work_bytes"]
	var removed_total := 0.0
	var alpha_sum := float(entry["current_alpha_sum"])
	var inv_sz := 1.0 / float(DIRT_MASK_SIZE)

	for py in range(min_v, max_v + 1):
		var v := (float(py) + 0.5) * inv_sz
		var row_off := py * DIRT_MASK_SIZE
		for px in range(min_u, max_u + 1):
			var idx := row_off + px
			var cur_a := work_alpha[idx]
			if cur_a <= 0.001:
				continue
			var u := (float(px) + 0.5) * inv_sz
			var t := 0.0
			if seg_len2 > 1e-7:
				t = clampf(((u - u0) * seg_dx + (v - v0) * seg_dy) / seg_len2, 0.0, 1.0)
			var du := (u - (u0 + seg_dx * t)) * inv_ru
			var dv := (v - (v0 + seg_dy * t)) * inv_rv
			var d2 := du * du + dv * dv
			if d2 >= 1.0:
				continue
			var falloff := 1.0 - d2
			falloff *= falloff
			# Subtle porous sponge texture modulation
			var pore := 0.72 + 0.28 * absf(sin(float(px) * 0.73 + float(py) * 0.41))
			var erase := strength * falloff * pore
			var new_a := maxf(0.0, cur_a - erase)
			var delta_a := cur_a - new_a
			if delta_a > 0.0:
				work_alpha[idx] = new_a
				work_bytes[idx * 4 + 3] = clampi(int(round(new_a * 255.0)), 0, 255)
				alpha_sum -= delta_a
				removed_total += delta_a

	if removed_total > 0.0:
		entry["current_alpha_sum"] = maxf(0.0, alpha_sum)
		entry["dirty_upload"] = true
	return removed_total

func _setup_vehicle_lights_and_exhaust() -> void:
	_headlight_mats.clear()
	_taillight_mats.clear()
	for sp in _headlight_spots:
		if is_instance_valid(sp):
			sp.queue_free()
	_headlight_spots.clear()
	for om in _taillight_omnis:
		if is_instance_valid(om):
			om.queue_free()
	_taillight_omnis.clear()
	_exhaust_tip_node = null

	if not is_instance_valid(car_instance):
		return

	# Ensure 3D exhaust smoke pool exists on world_root
	if _exhaust_pool.is_empty():
		var puff_mesh := SphereMesh.new()
		puff_mesh.radius = 0.45
		puff_mesh.height = 0.90
		puff_mesh.radial_segments = 10
		puff_mesh.rings = 6
		for _i in range(28):
			var mi := MeshInstance3D.new()
			mi.mesh = puff_mesh
			mi.visible = false
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mat := StandardMaterial3D.new()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Color(0.84, 0.88, 0.92, 0.0)
			mi.material_override = mat
			world_root.add_child(mi)
			_exhaust_pool.append({"node": mi, "mat": mat, "life": 0.0, "max_life": 1.0, "vel": Vector3.ZERO, "base_scale": 0.2, "base_alpha": 0.5})

	for h_name in ["Headlight_L", "Headlight_R"]:
		var hmi := _find_mesh_by_name(car_instance, h_name)
		if is_instance_valid(hmi):
			var hmat := StandardMaterial3D.new()
			hmat.albedo_color = Color(0.82, 0.85, 0.90)
			hmat.roughness = 0.15
			hmat.metallic = 0.1
			hmi.material_override = hmat
			_headlight_mats.append(hmat)

			var spot := SpotLight3D.new()
			spot.light_color = Color(1.0, 0.95, 0.84)
			spot.light_energy = 5.5
			spot.spot_range = 9.0
			spot.spot_angle = 36.0
			spot.visible = false
			spot.position = hmi.position + Vector3(0.0, 0.0, -0.06)
			spot.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
			car_instance.add_child(spot)
			_headlight_spots.append(spot)

	for t_name in ["Taillight_L", "Taillight_R"]:
		var tmi := _find_mesh_by_name(car_instance, t_name)
		if is_instance_valid(tmi):
			var tmat := StandardMaterial3D.new()
			tmat.albedo_color = Color(0.45, 0.06, 0.06)
			tmat.roughness = 0.22
			tmi.material_override = tmat
			_taillight_mats.append(tmat)

			var omni := OmniLight3D.new()
			omni.light_color = Color(1.0, 0.14, 0.10)
			omni.light_energy = 1.6
			omni.omni_range = 2.6
			omni.visible = false
			omni.position = tmi.position + Vector3(0.0, 0.0, 0.08)
			car_instance.add_child(omni)
			_taillight_omnis.append(omni)

	_exhaust_tip_node = _find_mesh_by_name(car_instance, "ExhaustTip")
	if current_body_type == "insignia":
		if _headlight_spots.is_empty():
			for side in [-1.0, 1.0]:
				var spot := SpotLight3D.new()
				spot.light_color = Color(1.0, 0.95, 0.84)
				spot.light_energy = 5.5
				spot.spot_range = 9.0
				spot.spot_angle = 36.0
				spot.visible = false
				spot.position = Vector3(side * 0.66, 0.72, -2.22)
				spot.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
				car_instance.add_child(spot)
				_headlight_spots.append(spot)
		if _taillight_omnis.is_empty():
			for side in [-1.0, 1.0]:
				var omni := OmniLight3D.new()
				omni.light_color = Color(1.0, 0.14, 0.10)
				omni.light_energy = 1.6
				omni.omni_range = 2.6
				omni.visible = false
				omni.position = Vector3(side * 0.62, 0.92, 2.36)
				car_instance.add_child(omni)
				_taillight_omnis.append(omni)
		if not is_instance_valid(_exhaust_tip_node):
			var ex_marker := Node3D.new()
			ex_marker.name = "ExhaustTip"
			ex_marker.position = Vector3(0.48, 0.24, 2.38)
			car_instance.add_child(ex_marker)
			_exhaust_tip_node = ex_marker
	set_vehicle_lights(0, false)
	set_vehicle_exhaust(false, "clean", 1.0)

func set_vehicle_lights(stage: int, faulty_electric: bool = false) -> void:
	_lights_stage = clampi(stage, 0, 3)
	_lights_faulty = faulty_electric
	var head_on := (_lights_stage >= 1)
	var head_bright := 0.7 if _lights_stage == 1 else (2.4 if _lights_stage == 2 else 3.2)
	var spot_energy := 0.0 if _lights_stage <= 1 else (4.0 if _lights_stage == 2 else 6.2)
	var tail_on := (_lights_stage >= 1)
	var tail_bright := 0.6 if _lights_stage == 1 else 2.2

	for i in range(_headlight_mats.size()):
		var hmat := _headlight_mats[i]
		# Simulate one faulty/dead headlight when electrical fault exists on ACC/ON
		var dead_side := _lights_faulty and i == 1 and _lights_stage == 1
		if head_on and not dead_side:
			hmat.emission_enabled = true
			hmat.emission = Color(1.0, 0.94, 0.80)
			hmat.emission_energy_multiplier = head_bright
		else:
			hmat.emission_enabled = false
	for i in range(_headlight_spots.size()):
		var dead_side := _lights_faulty and i == 1 and _lights_stage == 1
		var sp := _headlight_spots[i]
		sp.visible = head_on and (not dead_side) and spot_energy > 0.0
		sp.light_energy = spot_energy

	for i in range(_taillight_mats.size()):
		var tmat := _taillight_mats[i]
		if tail_on:
			tmat.emission_enabled = true
			tmat.emission = Color(1.0, 0.12, 0.08)
			tmat.emission_energy_multiplier = tail_bright
		else:
			tmat.emission_enabled = false
	for i in range(_taillight_omnis.size()):
		var om := _taillight_omnis[i]
		om.visible = tail_on and _lights_stage >= 2
		om.light_energy = 1.4 if _lights_stage == 2 else 2.0

func set_vehicle_exhaust(active: bool, smoke_kind: String = "clean", intensity: float = 1.0) -> void:
	_exhaust_active = active
	_exhaust_kind = smoke_kind
	_exhaust_intensity = intensity

func set_car_paint_from_id(car_id: String) -> void:
	var color_idx := absi(car_id.hash()) % PAINT_PALETTE.size()
	set_car_paint(color_idx, _current_polish)

func set_car_paint(color_idx: int, polish: float) -> void:
	_current_paint_idx = clampi(color_idx, 0, PAINT_PALETTE.size() - 1)
	_current_polish = clampf(polish, 0.0, 1.0)
	if not is_instance_valid(car_instance):
		return
	var paint_color: Color = PAINT_PALETTE[_current_paint_idx]
	_apply_paint_recursive(car_instance, paint_color, _current_polish)

func _apply_paint_recursive(node: Node, paint_color: Color, polish: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s)
				if mat is StandardMaterial3D and (mat.resource_name == "CarPaint" or mat.resource_name == "mat_0004_body"):
					var dup := mat.duplicate() as StandardMaterial3D
					dup.albedo_color = paint_color
					dup.roughness = lerpf(0.38, 0.10, polish)
					dup.metallic = lerpf(0.38, 0.68, polish)
					dup.clearcoat_enabled = true
					dup.clearcoat = lerpf(0.45, 1.0, polish)
					dup.clearcoat_roughness = lerpf(0.24, 0.03, polish)
					mi.set_surface_override_material(s, dup)
	for child in node.get_children():
		_apply_paint_recursive(child, paint_color, polish)

func set_wheel_style(style_id: String) -> void:
	var resolved := style_id if WHEEL_STYLES.has(style_id) else "stock"
	_current_wheel_style = resolved
	if not is_instance_valid(car_instance):
		return
	var cfg: Dictionary = WHEEL_STYLES[resolved]
	_apply_wheel_style_recursive(car_instance, cfg)

func _apply_wheel_style_recursive(node: Node, cfg: Dictionary) -> void:
	if node is Node3D:
		var n := node.name
		if (n.begins_with("Wheel_FL") or n.begins_with("Wheel_FR") or n.begins_with("Wheel_RL") or n.begins_with("Wheel_RR")) and not n.contains("_"):
			var sc := float(cfg["scale"])
			(node as Node3D).scale = Vector3(sc, sc, sc)
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s)
				if mat is StandardMaterial3D:
					if mat.resource_name == "AlloyRim":
						var dup := mat.duplicate() as StandardMaterial3D
						dup.albedo_color = cfg["rim_color"]
						dup.metallic = float(cfg["rim_metallic"])
						dup.roughness = float(cfg["rim_roughness"])
						mi.set_surface_override_material(s, dup)
					elif mat.resource_name == "BrakeCaliper":
						var dup := mat.duplicate() as StandardMaterial3D
						dup.albedo_color = cfg["caliper_color"]
						dup.roughness = 0.25
						dup.metallic = 0.35
						mi.set_surface_override_material(s, dup)
	for child in node.get_children():
		_apply_wheel_style_recursive(child, cfg)

func _compute_marker_base_pos(part_name: String, fallback_coord: Vector2 = Vector2(0.5, 0.5)) -> Vector3:
	if PART_ZONE_CONFIG.has(part_name):
		var cfg: Dictionary = PART_ZONE_CONFIG[part_name]
		var zone: String = cfg["zone"]
		var offset: Vector3 = cfg["offset"]
		if zone == "engine_bay":
			var bay_pos := engine_bay_node.position if is_instance_valid(engine_bay_node) else Vector3(0.0, 0.56, -1.28)
			var bay_scale := engine_bay_node.scale if is_instance_valid(engine_bay_node) else Vector3.ONE
			return bay_pos + offset * bay_scale
		else:
			var z_scale := 1.12 if current_body_type == "van" else 1.0
			return Vector3(offset.x, offset.y, offset.z * z_scale)
	var world_x := (fallback_coord.x - 0.5) * 1.45
	var world_z := (fallback_coord.y - 0.5) * 3.4
	return Vector3(world_x, 0.72, world_z)

func _reposition_part_markers() -> void:
	for p_name in part_markers.keys():
		var entry: Dictionary = part_markers[p_name]
		var fallback: Vector2 = entry.get("coord", Vector2(0.5, 0.5))
		var new_pos := _compute_marker_base_pos(p_name, fallback)
		entry["base_pos"] = new_pos
		var marker: MeshInstance3D = entry["node"]
		if is_instance_valid(marker):
			marker.position = new_pos

func setup_part_markers(part_coords: Dictionary) -> void:
	for p_name in part_markers.keys():
		var old_node: MeshInstance3D = part_markers[p_name]["node"]
		if is_instance_valid(old_node):
			old_node.queue_free()
	part_markers.clear()

	for p_name in part_coords.keys():
		var coord: Vector2 = part_coords[p_name]
		var sphere := SphereMesh.new()
		sphere.radius = 0.075
		sphere.height = 0.15
		sphere.radial_segments = 16
		sphere.rings = 10

		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.no_depth_test = false
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = Color(0.95, 0.25, 0.25)
		mat.emission_energy_multiplier = 1.6
		mat.albedo_color = Color(0.95, 0.25, 0.25, 0.94)
		sphere.material = mat

		var marker := MeshInstance3D.new()
		marker.name = "Marker_" + p_name
		marker.mesh = sphere
		marker.layers = LAYER_DEFAULT
		marker.visible = false
		var zone := get_part_zone(p_name)
		var base_pos := _compute_marker_base_pos(p_name, coord)
		marker.position = base_pos
		car_holder.add_child(marker)

		part_markers[p_name] = {
			"node": marker,
			"base_pos": base_pos,
			"coord": coord,
			"mat": mat,
			"zone": zone,
			"discovered": false,
			"status_text": "",
		}

func update_part_marker(part_name: String, is_discovered: bool, color: Color, status_text: String = "") -> void:
	if not part_markers.has(part_name):
		return
	var entry: Dictionary = part_markers[part_name]
	var marker: MeshInstance3D = entry["node"]
	var mat: StandardMaterial3D = entry["mat"]
	entry["discovered"] = is_discovered
	if status_text != "":
		entry["status_text"] = status_text
	mat.albedo_color = Color(color.r, color.g, color.b, 0.94)
	mat.emission = color
	var zone: String = entry.get("zone", "engine_bay")
	var zone_vis := (hood_progress > 0.25) if zone == "engine_bay" else (lift_progress > 0.35 if zone == "undercarriage" else true)
	marker.visible = is_discovered and zone_vis

func set_sponge_active(active: bool) -> void:
	sponge_active = active
	if active:
		polisher_active = false
		_is_orbiting = false
		_hovered_part = ""
		if is_instance_valid(_marker_tooltip):
			_marker_tooltip.visible = false
		mouse_default_cursor_shape = Control.CURSOR_CROSS
		if is_instance_valid(hint_label):
			hint_label.text = HINT_SPONGE
	elif not polisher_active:
		_is_scrubbing = false
		_sponge_visible_target = false
		_has_prev_hit = false
		if is_instance_valid(_sponge_root):
			_sponge_root.visible = false
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		if is_instance_valid(hint_label):
			hint_label.text = HINT_DEFAULT

func set_polisher_active(active: bool) -> void:
	polisher_active = active
	if active:
		sponge_active = false
		_is_orbiting = false
		_last_polish_emit_step = _current_polish
		_hovered_part = ""
		if is_instance_valid(_marker_tooltip):
			_marker_tooltip.visible = false
		mouse_default_cursor_shape = Control.CURSOR_CROSS
		if is_instance_valid(hint_label):
			hint_label.text = HINT_POLISHER
	elif not sponge_active:
		_is_scrubbing = false
		_sponge_visible_target = false
		_has_prev_hit = false
		if is_instance_valid(_sponge_root):
			_sponge_root.visible = false
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		if is_instance_valid(hint_label):
			hint_label.text = HINT_DEFAULT

func set_scrub_availability(has_supplies: bool, has_energy: bool) -> void:
	_can_scrub_supplies = has_supplies
	_can_scrub_energy = has_energy

func set_polish_availability(has_energy: bool) -> void:
	_can_polish_energy = has_energy

func set_pressure_washer_upgrade(enabled: bool) -> void:
	_brush_radius_mult = 1.45 if enabled else 1.0

func capture_snapshot_async(save_path: String, use_hero_angle: bool = true) -> bool:
	if not is_instance_valid(sub_viewport) or not is_instance_valid(camera):
		return false

	# Save current presentation state
	var prev_yaw := current_yaw
	var prev_pitch := current_pitch
	var prev_dist := current_distance
	var prev_orbit_off := current_orbit_offset
	var prev_car_y := car_holder.position.y if is_instance_valid(car_holder) else 0.0
	var prev_car_rot := car_holder.rotation if is_instance_valid(car_holder) else Vector3.ZERO
	var prev_hood_rot := hood_pivot.rotation.x if is_instance_valid(hood_pivot) else 0.0
	var prev_bay_vis := engine_bay_node.visible if is_instance_valid(engine_bay_node) else false
	var prev_sponge_vis := _sponge_root.visible if is_instance_valid(_sponge_root) else false
	var prev_tip_vis := _marker_tooltip.visible if is_instance_valid(_marker_tooltip) else false

	var prev_jack_vis: Dictionary = {}
	for corner in jack_point_markers.keys():
		var jm: Node3D = jack_point_markers[corner]["node"]
		if is_instance_valid(jm):
			prev_jack_vis[corner] = jm.visible
			jm.visible = false

	var prev_marker_vis: Dictionary = {}
	for p_name in part_markers.keys():
		var m: MeshInstance3D = part_markers[p_name]["node"]
		if is_instance_valid(m):
			prev_marker_vis[p_name] = m.visible
			m.visible = false

	if is_instance_valid(_sponge_root):
		_sponge_root.visible = false
	if is_instance_valid(_marker_tooltip):
		_marker_tooltip.visible = false

	if use_hero_angle:
		if is_instance_valid(car_holder):
			car_holder.position.y = 0.0
			car_holder.rotation = Vector3.ZERO
		if is_instance_valid(hood_pivot):
			hood_pivot.rotation.x = hood_base_rot_x
		if is_instance_valid(engine_bay_node):
			engine_bay_node.visible = false
		current_yaw = deg_to_rad(36.0)
		current_pitch = deg_to_rad(20.0)
		current_distance = 5.1
		current_orbit_offset = Vector3.ZERO
		_apply_camera_transform()

	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if not is_instance_valid(sub_viewport):
		return false

	var img := sub_viewport.get_texture().get_image()

	# Restore exact presentation state
	current_yaw = prev_yaw
	current_pitch = prev_pitch
	current_distance = prev_dist
	current_orbit_offset = prev_orbit_off
	if is_instance_valid(car_holder):
		car_holder.position.y = prev_car_y
		car_holder.rotation = prev_car_rot
	if is_instance_valid(hood_pivot):
		hood_pivot.rotation.x = prev_hood_rot
	if is_instance_valid(engine_bay_node):
		engine_bay_node.visible = prev_bay_vis
	if is_instance_valid(_sponge_root):
		_sponge_root.visible = prev_sponge_vis
	if is_instance_valid(_marker_tooltip):
		_marker_tooltip.visible = prev_tip_vis
	for corner in prev_jack_vis.keys():
		if jack_point_markers.has(corner):
			var jm: Node3D = jack_point_markers[corner]["node"]
			if is_instance_valid(jm):
				jm.visible = bool(prev_jack_vis[corner])
	for p_name in prev_marker_vis.keys():
		if part_markers.has(p_name):
			var m: MeshInstance3D = part_markers[p_name]["node"]
			if is_instance_valid(m):
				m.visible = bool(prev_marker_vis[p_name])
	_apply_camera_transform()

	if not img or img.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://snapshots"))
	img.resize(320, 180, Image.INTERPOLATE_LANCZOS)
	var err := img.save_png(ProjectSettings.globalize_path(save_path))
	return err == OK

# ---------------------------------------------------------------------------
# Möller–Trumbore ray-triangle intersection against exact car mesh triangles
# ---------------------------------------------------------------------------

func _raycast_triangles(tris: Array, origin: Vector3, dir: Vector3, min_normal_dot: float) -> Dictionary:
	var best_t := INF
	var best_pos := Vector3.ZERO
	var best_n := Vector3.UP
	var found := false
	var neg_dir := -dir

	for tri in tris:
		var a: Vector3 = tri["a"]
		var b: Vector3 = tri["b"]
		var c: Vector3 = tri["c"]
		var n: Vector3 = tri["n"]
		if n.dot(neg_dir) < min_normal_dot:
			continue

		var e1 := b - a
		var e2 := c - a
		var h := dir.cross(e2)
		var det := e1.dot(h)
		if absf(det) < 1e-6:
			continue
		var inv_det := 1.0 / det
		var s := origin - a
		var u := inv_det * s.dot(h)
		if u < -0.001 or u > 1.001:
			continue
		var q := s.cross(e1)
		var v := inv_det * dir.dot(q)
		if v < -0.001 or u + v > 1.001:
			continue
		var t := inv_det * e2.dot(q)
		if t > 0.001 and t < best_t:
			best_t = t
			best_pos = origin + dir * t
			best_n = n
			found = true

	if not found:
		return {}
	return {"pos": best_pos, "normal": best_n.normalized()}

func _clear_dirt_decals() -> void:
	for entry in dirt_decals:
		var d: Decal = entry["decal"]
		if is_instance_valid(d):
			d.queue_free()
	dirt_decals.clear()

func _pick_zone_for_spot(spot: Dictionary, idx: int) -> String:
	var z := str(spot.get("zone", ""))
	if z in ["hood", "left_side", "right_side", "roof", "rear"]:
		return z
	# Legacy save fallback: distribute deterministically across all exterior zones
	var cycle := ["hood", "left_side", "right_side", "roof", "rear", "left_side", "right_side", "hood", "roof", "rear"]
	return cycle[idx % cycle.size()]

func _pick_variant_for_spot(spot: Dictionary, idx: int, zone: String, sx: float, sy: float) -> int:
	if _dirt_variants.is_empty():
		return 0
	var v := int(spot.get("variant", -1))
	if v >= 0 and v < _dirt_variants.size():
		return v
	var h := absi(int(round(sx * 997.0 + sy * 613.0)) + idx * 17)
	match zone:
		"left_side", "right_side", "rear":
			var side_pool := [0, 1, 2, 3, 5]
			return side_pool[h % side_pool.size()] % _dirt_variants.size()
		_:
			var top_pool := [0, 1, 2, 4, 5]
			return top_pool[h % top_pool.size()] % _dirt_variants.size()

func _find_decal_surface_hit(zone: String, u: float, v: float, placed_positions: Array, min_spacing: float) -> Dictionary:
	# Hood probes happen directly in hood_mi local space so decals attach cleanly to hood_mi
	if zone == "hood":
		if hood_tris.is_empty() or not is_instance_valid(hood_mi):
			return {}
		var pad_x := minf(0.18, hood_aabb.size.x * 0.22)
		var pad_z := minf(0.18, hood_aabb.size.z * 0.24)
		var offsets := [Vector2.ZERO, Vector2(0.18, 0.0), Vector2(-0.18, 0.0), Vector2(0.0, 0.14), Vector2(0.0, -0.14), Vector2(0.16, 0.12)]
		var best_fallback := {}
		for oi in range(offsets.size()):
			var off: Vector2 = offsets[oi]
			var px := clampf(lerpf(hood_aabb.position.x + pad_x, hood_aabb.end.x - pad_x, u) + off.x, hood_aabb.position.x + pad_x * 0.5, hood_aabb.end.x - pad_x * 0.5)
			var pz := clampf(lerpf(hood_aabb.position.z + pad_z, hood_aabb.end.z - pad_z, v) + off.y, hood_aabb.position.z + pad_z * 0.5, hood_aabb.end.z - pad_z * 0.5)
			var orig := Vector3(px, hood_aabb.end.y + 1.0, pz)
			var hit := _raycast_triangles(hood_tris, orig, Vector3.DOWN, 0.35)
			if hit.is_empty():
				continue
			var pos_car := hood_rest_to_car * (hit["pos"] as Vector3)
			if _has_spacing(pos_car, placed_positions, min_spacing):
				return {"pos": hit["pos"], "normal": hit["normal"], "pos_car": pos_car, "panel": "hood"}
			if best_fallback.is_empty():
				best_fallback = {"pos": hit["pos"], "normal": hit["normal"], "pos_car": pos_car, "panel": "hood"}
		return best_fallback

	if body_tris.is_empty():
		return {}

	var hood_rear_z := body_aabb.position.z + 1.15
	if is_instance_valid(hood_mi) and hood_aabb.size.length() > 0.05:
		hood_rear_z = (hood_rest_to_car * Vector3(0.0, 0.0, hood_aabb.end.z)).z

	var offsets := [Vector2.ZERO, Vector2(0.0, 0.25), Vector2(0.0, -0.25), Vector2(0.22, 0.0), Vector2(-0.22, 0.0), Vector2(0.0, 0.45), Vector2(0.0, -0.45)]
	var best_fallback := {}

	for off in offsets:
		var orig := Vector3.ZERO
		var dir := Vector3.DOWN
		match zone:
			"roof":
				var px := clampf(lerpf(body_aabb.position.x + 0.32, body_aabb.end.x - 0.32, u) + off.x, body_aabb.position.x + 0.25, body_aabb.end.x - 0.25)
				var z_start := minf(body_aabb.end.z - 0.45, hood_rear_z + 0.42)
				var z_end := body_aabb.end.z - 0.36
				var pz := clampf(lerpf(z_start, z_end, v) + off.y, z_start, z_end)
				orig = Vector3(px, body_aabb.end.y + 1.0, pz)
				dir = Vector3.DOWN
			"left_side":
				var pz := clampf(lerpf(body_aabb.position.z + 0.55, body_aabb.end.z - 0.55, u) + off.y, body_aabb.position.z + 0.48, body_aabb.end.z - 0.48)
				var y_min := body_aabb.position.y + 0.24
				var y_max := body_aabb.position.y + body_aabb.size.y * 0.56
				var py := clampf(lerpf(y_min, y_max, v) + off.x * 0.35, y_min, y_max)
				orig = Vector3(body_aabb.position.x - 1.0, py, pz)
				dir = Vector3.RIGHT
			"right_side":
				var pz := clampf(lerpf(body_aabb.position.z + 0.55, body_aabb.end.z - 0.55, u) + off.y, body_aabb.position.z + 0.48, body_aabb.end.z - 0.48)
				var y_min := body_aabb.position.y + 0.24
				var y_max := body_aabb.position.y + body_aabb.size.y * 0.56
				var py := clampf(lerpf(y_min, y_max, v) + off.x * 0.35, y_min, y_max)
				orig = Vector3(body_aabb.end.x + 1.0, py, pz)
				dir = Vector3.LEFT
			"rear":
				var px := clampf(lerpf(body_aabb.position.x + 0.30, body_aabb.end.x - 0.30, u) + off.x, body_aabb.position.x + 0.25, body_aabb.end.x - 0.25)
				var y_min := body_aabb.position.y + 0.30
				var y_max := body_aabb.position.y + body_aabb.size.y * 0.72
				var py := clampf(lerpf(y_min, y_max, v) + off.y * 0.35, y_min, y_max)
				orig = Vector3(px, py, body_aabb.end.z + 1.0)
				dir = Vector3.FORWARD

		var hit := _raycast_triangles(body_tris, orig, dir, 0.45)
		if hit.is_empty():
			continue
		var pos: Vector3 = hit["pos"]
		if _has_spacing(pos, placed_positions, min_spacing):
			return {"pos": pos, "normal": hit["normal"], "pos_car": pos, "panel": "body"}
		if best_fallback.is_empty():
			best_fallback = {"pos": pos, "normal": hit["normal"], "pos_car": pos, "panel": "body"}

	return best_fallback

func _has_spacing(candidate: Vector3, existing: Array, min_dist: float) -> bool:
	var md2 := min_dist * min_dist
	for p in existing:
		if candidate.distance_squared_to(p as Vector3) < md2:
			return false
	return true

func setup_dirt_spots(dirt_spots: Array) -> void:
	_clear_dirt_decals()
	if _dirt_variants.is_empty() or not is_instance_valid(car_instance):
		return

	var placed_positions: Array = []

	for i in range(dirt_spots.size()):
		var spot: Dictionary = dirt_spots[i]
		var health := clampf(float(spot.get("health", 0.0)), 0.0, 1.0)
		var zone := _pick_zone_for_spot(spot, i)
		var sx := clampf(float(spot.get("x", 0.5)), 0.1, 0.9)
		var sy := clampf(float(spot.get("y", 0.5)), 0.1, 0.9)
		var u := clampf((sx - 0.15) / 0.70, 0.05, 0.95)
		var v := clampf((sy - 0.15) / 0.70, 0.05, 0.95)

		var hit := _find_decal_surface_hit(zone, u, v, placed_positions, 0.32)
		if hit.is_empty():
			# Emergency fallback to roof or hood so no spot is silently dropped
			hit = _find_decal_surface_hit("roof" if zone != "roof" else "hood", u, v, placed_positions, 0.15)
		if hit.is_empty():
			push_warning("Could not place dirt spot %d (zone=%s) on %s" % [i, zone, current_body_type])
			continue

		var panel: String = hit["panel"]
		var hit_pos: Vector3 = hit["pos"]
		var hit_n: Vector3 = hit["normal"]
		placed_positions.append(hit["pos_car"])

		var var_idx := _pick_variant_for_spot(spot, i, zone, sx, sy)
		var vdata: Dictionary = _dirt_variants[var_idx]
		var work_bytes: PackedByteArray = (vdata["base_bytes"] as PackedByteArray).duplicate()
		var work_alpha: PackedFloat32Array = (vdata["base_alpha"] as PackedFloat32Array).duplicate()
		var init_sum := float(vdata["initial_alpha_sum"])
		var cur_sum := init_sum

		# Pre-erode partial saved health cleanly so progress persists
		if health > 0.0 and health < 0.99:
			cur_sum = 0.0
			for p in range(work_alpha.size()):
				var na := work_alpha[p] * health
				work_alpha[p] = na
				work_bytes[p * 4 + 3] = clampi(int(round(na * 255.0)), 0, 255)
				cur_sum += na

		var work_img := Image.create_from_data(DIRT_MASK_SIZE, DIRT_MASK_SIZE, false, Image.FORMAT_RGBA8, work_bytes)
		var work_tex := ImageTexture.create_from_image(work_img)

		var decal := Decal.new()
		decal.name = "DirtDecal_%d_%s" % [i, zone]
		decal.texture_albedo = work_tex
		if vdata["tex_normal"]:
			decal.texture_normal = vdata["tex_normal"]
		if vdata["tex_orm"]:
			decal.texture_orm = vdata["tex_orm"]
		decal.albedo_mix = 1.0
		decal.upper_fade = 0.25
		decal.lower_fade = 0.25
		decal.normal_fade = 0.55

		# Size tuned per body type and zone for natural realistic proportions
		var size_scale := 1.0
		if current_body_type == "van":
			size_scale = 1.15 if zone in ["left_side", "right_side", "rear"] else 0.92
		elif current_body_type == "coupe" and panel == "hood":
			size_scale = 0.88
		var w := lerpf(0.50, 0.72, fmod(absf(sx * 3.7 + float(i) * 0.41), 1.0)) * size_scale
		var l := lerpf(0.46, 0.68, fmod(absf(sy * 2.9 + float(i) * 0.63), 1.0)) * size_scale
		var depth := 0.14 if panel == "hood" else 0.18
		decal.size = Vector3(w, depth, l)

		# Orientation: +Y aligned with outward surface normal
		var preferred_fwd := Vector3.FORWARD
		if absf(hit_n.x) > 0.5:
			# Side mud splatters streak naturally along vehicle length
			preferred_fwd = Vector3.BACK if hit_n.x < 0.0 else Vector3.FORWARD
		var decal_basis := _build_aligned_basis(hit_n, preferred_fwd)
		var spin := fmod(float(i) * 1.15 + sx * 2.4, TAU)
		if absf(hit_n.x) > 0.5:
			# Keep side splatters mostly horizontal/slightly tilted backward
			spin = lerpf(-0.28, 0.28, fmod(float(i) * 0.37 + sy, 1.0))
		decal_basis = decal_basis * Basis(Vector3.UP, spin)

		decal.position = hit_pos + hit_n * 0.012
		decal.basis = decal_basis
		decal.visible = health > 0.0

		if panel == "hood" and is_instance_valid(hood_mi):
			decal.cull_mask = LAYER_HOOD
			hood_mi.add_child(decal)
		else:
			decal.cull_mask = LAYER_EXTERIOR_BODY
			car_instance.add_child(decal)

		dirt_decals.append({
			"decal": decal,
			"panel": panel,
			"zone": zone,
			"variant": var_idx,
			"health": health,
			"work_bytes": work_bytes,
			"work_alpha": work_alpha,
			"initial_alpha_sum": init_sum,
			"current_alpha_sum": cur_sum,
			"work_img": work_img,
			"work_tex": work_tex,
			"dirty_upload": false,
		})

func update_dirt_spot(spot_index: int, health: float) -> void:
	if spot_index < 0 or spot_index >= dirt_decals.size():
		return
	var entry: Dictionary = dirt_decals[spot_index]
	var h := clampf(health, 0.0, 1.0)
	entry["health"] = h
	var decal: Decal = entry["decal"]
	if not is_instance_valid(decal):
		return
	if h <= 0.0:
		decal.visible = false
	else:
		decal.visible = true
