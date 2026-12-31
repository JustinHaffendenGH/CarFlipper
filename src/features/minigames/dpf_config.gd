class_name DPFConfig
extends RefCounted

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

