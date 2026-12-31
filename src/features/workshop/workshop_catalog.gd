class_name WorkshopCatalog
extends RefCounted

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
