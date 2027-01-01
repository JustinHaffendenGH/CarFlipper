class_name GameCatalogs
extends RefCounted

const MARKET_TRENDS: Array = [
	{"id": "ev_boom", "name": "⚡ Fuel Crisis: EV Boom", "desc": "EV offers +20%", "fuel": "ev", "body": "", "mult": 1.20},
	{"id": "summer_coupes", "name": "☀️ Track Season: Coupes Hot", "desc": "Coupe offers +18%", "fuel": "", "body": "coupe", "mult": 1.18},
	{"id": "courier_boom", "name": "📦 Delivery Boom: Vans Up", "desc": "Van offers +18%", "fuel": "", "body": "van", "mult": 1.18},
	{"id": "commuter_rush", "name": "🚗 Commuter Crunch: Hatchbacks", "desc": "Hatchback offers +15%", "fuel": "", "body": "hatchback", "mult": 1.15},
	{"id": "exec_saloon", "name": "💼 Fleet Refresh: Sedans Up", "desc": "Sedan offers +15%", "fuel": "", "body": "sedan", "mult": 1.15},
	{"id": "steady", "name": "📊 Balanced Market", "desc": "Standard demand across all cars", "fuel": "", "body": "", "mult": 1.00},
]

const UPGRADE_CATALOG: Dictionary = {
	"impact_wrench": {
		"name": "Electric Impact Wrench",
		"cost": 1200.0,
		"desc": "Hold-to-zip bolts (no manual dragging), auto-breaks rusty bolts, wider torque zone, and 1 fewer bolt.",
	},
	"pressure_washer": {
		"name": "Pressure Washer & Buffer",
		"cost": 900.0,
		"desc": "Larger 3D cleaning brush (+45%) and scrub energy cost drops from 5 to 2.",
	},
	"pro_scanner": {
		"name": "Pro Diagnostic Tablet",
		"cost": 1500.0,
		"desc": "Combines OBD Scanner & Multimeter into one fast Pro Full Scan (10 Energy, 15m).",
	},
	"trade_account": {
		"name": "Trade Parts Account",
		"cost": 2000.0,
		"desc": "15% off all parts, free Next-Day delivery, and half-price (£25) Same-Day delivery.",
	},
}

const LOCATIONS = ["Eastbourne", "Brighton", "Hastings", "Polegate", "Bexhill", "Hailsham", "London", "Croydon", "Bristol"]

const CAR_TEMPLATES = [
	{"make": "", "model": "Hatchback", "base_value": 4500.0, "type": "ice"},
	{"make": "", "model": "Coupe", "base_value": 8500.0, "type": "ice"},
	{"make": "", "model": "Sedan", "base_value": 7000.0, "type": "ice"},
	{"make": "", "model": "Van", "base_value": 9000.0, "type": "ice"},
]

const PART_POOL = {
	"water_pump": {"cost": 300.0, "tool": "scanner"},
	"ignition_coils": {"cost": 150.0, "tool": "scanner"},
	"abs_sensor_wiring": {"cost": 90.0, "tool": "multimeter"},
	"timing_chain": {"cost": 800.0, "tool": "scanner"},
	"haldex_pump": {"cost": 450.0, "tool": "scanner"},
	"oxygen_sensor_loom": {"cost": 200.0, "tool": "multimeter"},
	"brake_lines": {"cost": 120.0, "tool": "scanner"},
	"lambda_sensor": {"cost": 80.0, "tool": "multimeter"},
	"exhaust_backbox": {"cost": 110.0, "tool": "scanner"},
	"clutch_assembly": {"cost": 450.0, "tool": "scanner"},
	"map_sensor": {"cost": 65.0, "tool": "scanner"},
	"boost_solenoid_wiring": {"cost": 40.0, "tool": "multimeter"},
	"pcv_valve": {"cost": 85.0, "tool": "scanner"},
	"spark_plugs": {"cost": 45.0, "tool": "scanner"},
	"alternator_loom": {"cost": 120.0, "tool": "multimeter"},
	"onboard_charger": {"cost": 1200.0, "tool": "scanner"},
	"front_upper_control_arm": {"cost": 180.0, "tool": "scanner"},
	"hv_contactor_relay": {"cost": 350.0, "tool": "multimeter"},
	"dpf_filter": {"cost": 550.0, "tool": "scanner"},
	"egr_valve": {"cost": 190.0, "tool": "scanner"},
	"glow_plug_harness": {"cost": 75.0, "tool": "multimeter"}
}

const FLUID_POOL = {
	"engine_oil": {"name": "Engine Oil", "cost_per_unit": 20.0, "type": "ice"},
	"coolant": {"name": "Engine Coolant", "cost_per_unit": 10.0, "type": "both"},
	"brake_fluid": {"name": "Brake Fluid", "cost_per_unit": 15.0, "type": "both"},
	"washer_fluid": {"name": "Washer Fluid", "cost_per_unit": 5.0, "type": "both"}
}

const MOT_OFFSITE_FEE: float = 55.0
const MOT_RETEST_FEE: float = 20.0
const MOT_DURATION_MINS: int = 120
const MOT_VALUE_BONUS_PCT: float = 0.08

const MOT_CRITICAL_PARTS: Array[String] = [
	"brake_lines",
	"exhaust_backbox",
	"dpf_filter",
	"lambda_sensor",
	"abs_sensor_wiring",
	"front_upper_control_arm",
	"oxygen_sensor_loom",
	"egr_valve",
]

const MOT_FAIL_ITEMS: Dictionary = {
	"headlight_bulb": {"name": "Headlight Bulb (Dipped Beam)", "cost": 18.0, "energy": 5, "mins": 15, "category": "Lighting"},
	"brake_light_bulb": {"name": "Brake Light Bulb", "cost": 12.0, "energy": 4, "mins": 10, "category": "Lighting"},
	"indicator_bulb": {"name": "Indicator Bulb", "cost": 10.0, "energy": 4, "mins": 10, "category": "Lighting"},
	"number_plate_bulb": {"name": "Number Plate Bulb", "cost": 8.0, "energy": 3, "mins": 10, "category": "Lighting"},
	"wiper_blades": {"name": "Front Wiper Blades", "cost": 28.0, "energy": 5, "mins": 10, "category": "Visibility"},
	"tyre_tread": {"name": "Worn Tyre (Below 1.6mm)", "cost": 85.0, "energy": 10, "mins": 30, "category": "Tyres"},
	"headlight_alignment": {"name": "Headlight Beam Aim", "cost": 0.0, "energy": 8, "mins": 20, "category": "Lighting"},
	"brake_pad_wear": {"name": "Front Brake Pads", "cost": 65.0, "energy": 12, "mins": 35, "category": "Brakes"},
	"track_rod_end": {"name": "Track Rod End (Play)", "cost": 55.0, "energy": 12, "mins": 30, "category": "Suspension"},
	"horn_fault": {"name": "Horn Not Working", "cost": 22.0, "energy": 6, "mins": 20, "category": "Electrical"},
}

const QUALIFICATION_CATALOG: Dictionary = {
	"mot_tester": {
		"name": "DVSA MOT Tester Certificate",
		"cost": 2500.0,
		"min_rep": 3.5,
		"desc": "Future unlock: perform MOT inspections in your own garage bay with no offsite fee or 2-hour wait.",
	},
}
