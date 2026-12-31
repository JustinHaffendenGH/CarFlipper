extends Node

var player_money: float = 5000.0
var garage_capacity: int = 1
var garage_cars: Array = [{}]
var active_bay_index: int = 0
var current_car: Dictionary = {}
var market_cars: Array = []
var listed_cars: Array = []
var past_projects: Array = []
var messages: Array = []
var cleaning_supplies: int = 0

var player_energy: float = 100.0
var max_energy: float = 100.0
var current_day: int = 1
var current_time_mins: int = 480 # 8:00 AM

var part_inventory: Dictionary = {}
var pending_orders: Array = []
var unread_deliveries: int = 0
var return_to_workshop_from_market: bool = false

var trader_reputation: float = 2.5
var current_trend_index: int = 0
var debug_mode: bool = false
var upgrades: Dictionary = {
	"impact_wrench": false,
	"pressure_washer": false,
	"pro_scanner": false,
	"trade_account": false,
}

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


const SAVE_PATH = "user://savegame.json"

const MARKET_SIZE: int = 18
const MAX_GARAGE_CAPACITY: int = 3
const GARAGE_UPGRADE_COSTS: Array = [0.0, 5000.0, 10000.0]

const LOCATIONS = ["Eastbourne", "Brighton", "Hastings", "Polegate", "Bexhill", "Hailsham", "London", "Croydon", "Bristol"]

const CAR_TEMPLATES = [
	{"make": "BMW", "model": "325i Coupé (E92)", "base_value": 5500.0, "type": "ice"},
	{"make": "Vauxhall", "model": "Insignia VXR 2.8T", "base_value": 7500.0, "type": "ice"},
	{"make": "Renault", "model": "Clio 1.2", "base_value": 2500.0, "type": "ice"},
	{"make": "Ford", "model": "Fiesta ST-2", "base_value": 6800.0, "type": "ice"},
	{"make": "VW", "model": "Golf GTI Mk5", "base_value": 4800.0, "type": "ice"},
	{"make": "Tesla", "model": "Model 3 Performance", "base_value": 32000.0, "type": "ev"},
	{"make": "Ford", "model": "Transit Custom", "base_value": 12000.0, "type": "ice"},
	{"make": "Audi", "model": "A3 S-Line", "base_value": 6500.0, "type": "ice"},
	{"make": "Honda", "model": "Civic Type-R", "base_value": 9000.0, "type": "ice"},
	{"make": "Nissan", "model": "Leaf", "base_value": 8500.0, "type": "ev"},
	{"make": "Toyota", "model": "Yaris 1.3", "base_value": 4000.0, "type": "ice"},
	{"make": "Mercedes-Benz", "model": "C220d AMG Line", "base_value": 13500.0, "type": "ice"},
	{"make": "Peugeot", "model": "208 Active", "base_value": 5000.0, "type": "ice"},
	{"make": "Land Rover", "model": "Range Rover Sport 3.0 SDV6", "base_value": 18000.0, "type": "ice"},
	{"make": "Hyundai", "model": "i10", "base_value": 3500.0, "type": "ice"},
	{"make": "Mini", "model": "Cooper S", "base_value": 6000.0, "type": "ice"},
	{"make": "Porsche", "model": "Cayenne", "base_value": 11000.0, "type": "ice"},
	{"make": "BMW", "model": "M3 (E46)", "base_value": 14000.0, "type": "ice"},
	{"make": "BMW", "model": "320d M Sport", "base_value": 8500.0, "type": "ice"},
	{"make": "BMW", "model": "i3 Range Extender", "base_value": 9500.0, "type": "ev"},
	{"make": "Audi", "model": "TT 2.0 TFSI", "base_value": 6000.0, "type": "ice"},
	{"make": "Audi", "model": "S3 Sportback", "base_value": 10500.0, "type": "ice"},
	{"make": "Audi", "model": "A4 Avant TDI", "base_value": 5500.0, "type": "ice"},
	{"make": "Audi", "model": "e-tron 55", "base_value": 28000.0, "type": "ev"},
	{"make": "Mercedes-Benz", "model": "A45 AMG", "base_value": 24000.0, "type": "ice"},
	{"make": "Mercedes-Benz", "model": "E350 CDI", "base_value": 7000.0, "type": "ice"},
	{"make": "Mercedes-Benz", "model": "SLK 350", "base_value": 8000.0, "type": "ice"},
	{"make": "VW", "model": "Golf R Mk7", "base_value": 17500.0, "type": "ice"},
	{"make": "VW", "model": "Polo 1.2 TSI", "base_value": 4500.0, "type": "ice"},
	{"make": "VW", "model": "Passat 2.0 TDI", "base_value": 4000.0, "type": "ice"},
	{"make": "VW", "model": "Scirocco R", "base_value": 9000.0, "type": "ice"},
	{"make": "VW", "model": "ID.3 Pro", "base_value": 17000.0, "type": "ev"},
	{"make": "Ford", "model": "Focus RS Mk2", "base_value": 19000.0, "type": "ice"},
	{"make": "Ford", "model": "Focus ST-3", "base_value": 8500.0, "type": "ice"},
	{"make": "Ford", "model": "Mustang 5.0 GT", "base_value": 22000.0, "type": "ice"},
	{"make": "Ford", "model": "Ranger Wildtrak", "base_value": 15000.0, "type": "ice"},
	{"make": "Ford", "model": "Mondeo ST-Line", "base_value": 4500.0, "type": "ice"},
	{"make": "Ford", "model": "Ka 1.2", "base_value": 1800.0, "type": "ice"},
	{"make": "Vauxhall", "model": "Corsa VXR", "base_value": 6500.0, "type": "ice"},
	{"make": "Vauxhall", "model": "Astra GTC Sport", "base_value": 4200.0, "type": "ice"},
	{"make": "Vauxhall", "model": "Vivaro Van", "base_value": 7500.0, "type": "ice"},
	{"make": "Vauxhall", "model": "Mokka-e", "base_value": 14000.0, "type": "ev"},
	{"make": "Renault", "model": "Clio RS 200", "base_value": 7500.0, "type": "ice"},
	{"make": "Renault", "model": "Megane RS 250", "base_value": 9000.0, "type": "ice"},
	{"make": "Renault", "model": "Zoe Dynamique", "base_value": 7500.0, "type": "ev"},
	{"make": "Renault", "model": "Captur 0.9 TCe", "base_value": 5500.0, "type": "ice"},
	{"make": "Peugeot", "model": "206 GTi", "base_value": 3500.0, "type": "ice"},
	{"make": "Peugeot", "model": "308 GT", "base_value": 8000.0, "type": "ice"},
	{"make": "Peugeot", "model": "e-208", "base_value": 15000.0, "type": "ev"},
	{"make": "Citroen", "model": "C1 VTR", "base_value": 2500.0, "type": "ice"},
	{"make": "Citroen", "model": "DS3 Racing", "base_value": 6000.0, "type": "ice"},
	{"make": "Citroen", "model": "Berlingo Van", "base_value": 5000.0, "type": "ice"},
	{"make": "Toyota", "model": "GT86", "base_value": 13500.0, "type": "ice"},
	{"make": "Toyota", "model": "Corolla Hybrid", "base_value": 11000.0, "type": "ice"},
	{"make": "Toyota", "model": "Hilux Invincible", "base_value": 16000.0, "type": "ice"},
	{"make": "Toyota", "model": "Aygo 1.0", "base_value": 2800.0, "type": "ice"},
	{"make": "Honda", "model": "Civic Type-R FK2", "base_value": 21000.0, "type": "ice"},
	{"make": "Honda", "model": "Jazz 1.4", "base_value": 3000.0, "type": "ice"},
	{"make": "Honda", "model": "S2000", "base_value": 17000.0, "type": "ice"},
	{"make": "Honda", "model": "e Advance", "base_value": 16000.0, "type": "ev"},
	{"make": "Nissan", "model": "350Z", "base_value": 8500.0, "type": "ice"},
	{"make": "Nissan", "model": "370Z", "base_value": 13000.0, "type": "ice"},
	{"make": "Nissan", "model": "Qashqai Tekna", "base_value": 7000.0, "type": "ice"},
	{"make": "Nissan", "model": "Juke Nismo RS", "base_value": 6500.0, "type": "ice"},
	{"make": "Mazda", "model": "MX-5 NC", "base_value": 5500.0, "type": "ice"},
	{"make": "Mazda", "model": "RX-8", "base_value": 4000.0, "type": "ice"},
	{"make": "Mazda", "model": "3 MPS", "base_value": 4500.0, "type": "ice"},
	{"make": "Mazda", "model": "CX-5 Sport", "base_value": 11000.0, "type": "ice"},
	{"make": "Subaru", "model": "Impreza WRX STI", "base_value": 13000.0, "type": "ice"},
	{"make": "Subaru", "model": "Forester XT", "base_value": 5000.0, "type": "ice"},
	{"make": "Subaru", "model": "BRZ", "base_value": 14000.0, "type": "ice"},
	{"make": "Mitsubishi", "model": "Lancer Evo X", "base_value": 21000.0, "type": "ice"},
	{"make": "Mitsubishi", "model": "L200 Warrior", "base_value": 9500.0, "type": "ice"},
	{"make": "Mitsubishi", "model": "Outlander PHEV", "base_value": 10500.0, "type": "ev"},
	{"make": "Hyundai", "model": "i30 N", "base_value": 17000.0, "type": "ice"},
	{"make": "Hyundai", "model": "Ioniq Electric", "base_value": 12000.0, "type": "ev"},
	{"make": "Hyundai", "model": "Tucson SE", "base_value": 8000.0, "type": "ice"},
	{"make": "Kia", "model": "Ceed GT", "base_value": 9500.0, "type": "ice"},
	{"make": "Kia", "model": "Sportage 2", "base_value": 9000.0, "type": "ice"},
	{"make": "Kia", "model": "e-Niro", "base_value": 17000.0, "type": "ev"},
	{"make": "Kia", "model": "Picanto 1.0", "base_value": 2800.0, "type": "ice"},
	{"make": "Skoda", "model": "Octavia vRS", "base_value": 8500.0, "type": "ice"},
	{"make": "Skoda", "model": "Fabia Monte Carlo", "base_value": 4500.0, "type": "ice"},
	{"make": "Skoda", "model": "Superb Estate", "base_value": 6500.0, "type": "ice"},
	{"make": "Seat", "model": "Leon Cupra 280", "base_value": 14500.0, "type": "ice"},
	{"make": "Seat", "model": "Ibiza FR", "base_value": 4200.0, "type": "ice"},
	{"make": "Fiat", "model": "500 Abarth", "base_value": 6500.0, "type": "ice"},
	{"make": "Fiat", "model": "Panda 1.2", "base_value": 2500.0, "type": "ice"},
	{"make": "Fiat", "model": "Ducato Camper", "base_value": 13000.0, "type": "ice"},
	{"make": "Alfa Romeo", "model": "Giulietta QV", "base_value": 9000.0, "type": "ice"},
	{"make": "Alfa Romeo", "model": "159 JTDM", "base_value": 3500.0, "type": "ice"},
	{"make": "Alfa Romeo", "model": "Giulia Veloce", "base_value": 19000.0, "type": "ice"},
	{"make": "Volvo", "model": "V70 D5", "base_value": 3500.0, "type": "ice"},
	{"make": "Volvo", "model": "XC90 T8", "base_value": 24000.0, "type": "ev"},
	{"make": "Volvo", "model": "C30 T5", "base_value": 5000.0, "type": "ice"},
	{"make": "Jaguar", "model": "XF 3.0D S", "base_value": 9000.0, "type": "ice"},
	{"make": "Jaguar", "model": "F-Type V6", "base_value": 28000.0, "type": "ice"},
	{"make": "Jaguar", "model": "I-Pace EV400", "base_value": 27000.0, "type": "ev"},
	{"make": "Land Rover", "model": "Defender 110", "base_value": 25000.0, "type": "ice"},
	{"make": "Land Rover", "model": "Discovery 4 SDV6", "base_value": 12000.0, "type": "ice"},
	{"make": "Land Rover", "model": "Freelander 2", "base_value": 3500.0, "type": "ice"},
	{"make": "Land Rover", "model": "Range Rover Evoque", "base_value": 11000.0, "type": "ice"},
	{"make": "Mini", "model": "John Cooper Works", "base_value": 9500.0, "type": "ice"},
	{"make": "Mini", "model": "Countryman SD", "base_value": 8500.0, "type": "ice"},
	{"make": "Mini", "model": "Cooper SE", "base_value": 17000.0, "type": "ev"},
	{"make": "Porsche", "model": "Boxster 987", "base_value": 14000.0, "type": "ice"},
	{"make": "Porsche", "model": "Macan S", "base_value": 22000.0, "type": "ice"},
	{"make": "Porsche", "model": "911 Carrera 997", "base_value": 30000.0, "type": "ice"},
	{"make": "Porsche", "model": "Taycan 4S", "base_value": 55000.0, "type": "ev"},
	{"make": "Tesla", "model": "Model S 75D", "base_value": 28000.0, "type": "ev"},
	{"make": "Tesla", "model": "Model Y Long Range", "base_value": 38000.0, "type": "ev"},
	{"make": "Tesla", "model": "Model X 100D", "base_value": 40000.0, "type": "ev"},
	{"make": "Lexus", "model": "IS250 F-Sport", "base_value": 5500.0, "type": "ice"},
	{"make": "Lexus", "model": "RC F", "base_value": 32000.0, "type": "ice"},
	{"make": "Lexus", "model": "CT200h", "base_value": 6500.0, "type": "ice"},
	{"make": "Dacia", "model": "Duster Prestige", "base_value": 7500.0, "type": "ice"},
	{"make": "Dacia", "model": "Sandero Stepway", "base_value": 5500.0, "type": "ice"},
	{"make": "Suzuki", "model": "Swift Sport", "base_value": 6500.0, "type": "ice"},
	{"make": "Suzuki", "model": "Jimny", "base_value": 10500.0, "type": "ice"},
	{"make": "Jeep", "model": "Wrangler Rubicon", "base_value": 24000.0, "type": "ice"},
	{"make": "Jeep", "model": "Renegade Limited", "base_value": 9500.0, "type": "ice"},
	{"make": "Chevrolet", "model": "Corvette C6", "base_value": 28000.0, "type": "ice"},
	{"make": "Chevrolet", "model": "Camaro SS", "base_value": 24000.0, "type": "ice"},
	{"make": "Chrysler", "model": "300C CRD", "base_value": 5500.0, "type": "ice"},
	{"make": "Saab", "model": "9-3 Aero", "base_value": 3000.0, "type": "ice"},
	{"make": "Smart", "model": "Fortwo Brabus", "base_value": 4500.0, "type": "ice"},
	{"make": "Mercedes-Benz", "model": "Sprinter 314", "base_value": 11000.0, "type": "ice"},
	{"make": "VW", "model": "Transporter T6", "base_value": 17000.0, "type": "ice"},
	{"make": "Ford", "model": "Transit Connect", "base_value": 6000.0, "type": "ice"}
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

func _ready() -> void:
	_ensure_garage_size()
	current_car = garage_cars[active_bay_index]
	apply_global_theme()
	setup_audio()
	setup_button_animations()

func _ensure_garage_size() -> void:
	garage_capacity = clampi(garage_capacity, 1, MAX_GARAGE_CAPACITY)
	while garage_cars.size() < garage_capacity:
		garage_cars.append({})
	if garage_cars.size() > garage_capacity:
		garage_cars.resize(garage_capacity)
	active_bay_index = clampi(active_bay_index, 0, garage_capacity - 1)

func get_next_upgrade_cost() -> float:
	if garage_capacity < MAX_GARAGE_CAPACITY:
		return GARAGE_UPGRADE_COSTS[garage_capacity]
	return -1.0

func can_upgrade_garage() -> bool:
	var cost = get_next_upgrade_cost()
	return cost > 0.0 and player_money >= cost

func upgrade_garage() -> bool:
	if not can_upgrade_garage():
		return false
	var cost = get_next_upgrade_cost()
	player_money -= cost
	garage_capacity += 1
	garage_cars.append({})
	play_sound("buy")
	save_game()
	return true

func get_first_empty_bay() -> int:
	_ensure_garage_size()
	for i in range(garage_capacity):
		if garage_cars[i].is_empty():
			return i
	return -1

func has_empty_bay() -> bool:
	return get_first_empty_bay() != -1

func get_occupied_bay_count() -> int:
	_ensure_garage_size()
	var count = 0
	for car in garage_cars:
		if not car.is_empty():
			count += 1
	return count

func select_bay(index: int) -> void:
	_ensure_garage_size()
	if index >= 0 and index < garage_capacity:
		active_bay_index = index
		current_car = garage_cars[index]

func add_car_to_garage(car: Dictionary) -> int:
	var idx = get_first_empty_bay()
	if idx == -1:
		return -1
	garage_cars[idx] = car
	select_bay(idx)
	return idx

func _normalize_car(car: Dictionary) -> void:
	if not car.has("name"):
		car.clear()
		return
	if not car.has("fluids"):
		var fluid_data = {}
		var car_type = "ice"
		for t in CAR_TEMPLATES:
			if car.has("name") and car["name"].ends_with(t["model"]):
				car_type = t["type"]
				break
		for f_id in FLUID_POOL.keys():
			var f_info = FLUID_POOL[f_id]
			if f_info["type"] == "both" or f_info["type"] == car_type:
				fluid_data[f_id] = {"level": 1.0, "cleanliness": 1.0}
		car["fluids"] = fluid_data
	if not car.has("dirt_spots"):
		car["dirt_spots"] = []
	if not car.has("paint_color_idx"):
		car["paint_color_idx"] = absi(str(car.get("id", "0")).hash()) % 8
	if not car.has("paint_polish"):
		car["paint_polish"] = 0.40
	if not car.has("wheel_style"):
		car["wheel_style"] = "stock"
	if not car.has("cosmetics_spent"):
		car["cosmetics_spent"] = 0.0
	if not car.has("resprayed"):
		car["resprayed"] = false
	if not car.has("wheels_upgraded"):
		car["wheels_upgraded"] = false
	if not car.has("polish_bonus_awarded"):
		car["polish_bonus_awarded"] = false
	if not car.has("before_snapshot"):
		car["before_snapshot"] = ""
	if not car.has("after_snapshot"):
		car["after_snapshot"] = ""
	if not car.has("lift_arms"):
		car["lift_arms"] = {}
	if not car.has("lift_damage_penalty"):
		car["lift_damage_penalty"] = 0.0
	if not car.has("base_resale_value"):
		car["base_resale_value"] = float(car.get("resale_value", 2000.0))
	if not car.has("showroom_bonus_awarded"):
		car["showroom_bonus_awarded"] = false
	if not car.has("inspected"):
		car["inspected"] = false
	if not car.has("used_parts_installed"):
		car["used_parts_installed"] = 0
	if not car.has("source_type"):
		car["source_type"] = "classified"
	if not car.has("is_shady"):
		car["is_shady"] = false
	if not car.has("roadworthy_verified"):
		car["roadworthy_verified"] = false
	if not car.has("roadworthy_bonus_awarded"):
		car["roadworthy_bonus_awarded"] = false

func _detect_body_type(car: Dictionary) -> String:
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

func has_upgrade(id: String) -> bool:
	return bool(upgrades.get(id, false))

func can_buy_upgrade(id: String) -> bool:
	if not UPGRADE_CATALOG.has(id) or has_upgrade(id):
		return false
	return player_money >= float(UPGRADE_CATALOG[id]["cost"])

func buy_upgrade(id: String) -> bool:
	if not can_buy_upgrade(id):
		return false
	var cost := float(UPGRADE_CATALOG[id]["cost"])
	player_money -= cost
	upgrades[id] = true
	play_sound("buy")
	save_game()
	return true

func get_active_trend() -> Dictionary:
	if MARKET_TRENDS.is_empty():
		return {"id": "steady", "name": "Balanced Market", "desc": "Standard demand", "fuel": "", "body": "", "mult": 1.0}
	return MARKET_TRENDS[posmod(current_trend_index, MARKET_TRENDS.size())]

func get_trend_multiplier(car: Dictionary) -> float:
	var trend := get_active_trend()
	var t_fuel := str(trend.get("fuel", ""))
	var t_body := str(trend.get("body", ""))
	if t_fuel != "" and str(car.get("fuel", "ice")) == t_fuel:
		return float(trend.get("mult", 1.0))
	if t_body != "" and _detect_body_type(car) == t_body:
		return float(trend.get("mult", 1.0))
	return 1.0

func get_reputation_offer_multiplier() -> float:
	return lerpf(0.88, 1.14, (clampf(trader_reputation, 1.0, 5.0) - 1.0) / 4.0)

func get_dirt_spot_value(car: Dictionary) -> float:
	var base := float(car.get("base_resale_value", car.get("resale_value", 2000.0)))
	return maxf(15.0, snappedf(base * 0.012, 5.0))

func get_showroom_clean_bonus(car: Dictionary) -> float:
	var base := float(car.get("base_resale_value", car.get("resale_value", 2000.0)))
	return maxf(75.0, snappedf(base * 0.03, 10.0))

func get_discounted_part_cost(base_cost: float) -> float:
	if has_upgrade("trade_account"):
		return snappedf(base_cost * 0.85, 5.0)
	return base_cost


func apply_global_theme() -> void:
	var theme = Theme.new()
	
	var style_normal = StyleBoxFlat.new()
	style_normal.bg_color = Color("#212936")
	style_normal.border_color = Color("#3B495E")
	style_normal.set_border_width_all(1)
	style_normal.set_corner_radius_all(7)
	style_normal.content_margin_left = 12
	style_normal.content_margin_right = 12
	style_normal.content_margin_top = 8
	style_normal.content_margin_bottom = 8
	theme.set_stylebox("normal", "Button", style_normal)
	
	var style_hover = style_normal.duplicate()
	style_hover.bg_color = Color("#2D3849")
	style_hover.border_color = Color("#547096")
	theme.set_stylebox("hover", "Button", style_hover)
	
	var style_pressed = style_normal.duplicate()
	style_pressed.bg_color = Color("#171D26")
	style_pressed.border_color = Color("#4EA8DE")
	theme.set_stylebox("pressed", "Button", style_pressed)
	
	var style_disabled = style_normal.duplicate()
	style_disabled.bg_color = Color(0.09, 0.11, 0.14, 0.55)
	style_disabled.border_color = Color(0.20, 0.24, 0.30, 0.45)
	theme.set_stylebox("disabled", "Button", style_disabled)
	
	var style_panel = StyleBoxFlat.new()
	style_panel.bg_color = Color(0.09, 0.11, 0.14, 0.96)
	style_panel.border_color = Color("#2D3746")
	style_panel.set_border_width_all(1)
	style_panel.set_corner_radius_all(8)
	theme.set_stylebox("panel", "PanelContainer", style_panel)

	var style_input = StyleBoxFlat.new()
	style_input.bg_color = Color("#0D1015")
	style_input.border_color = Color("#364254")
	style_input.set_border_width_all(1)
	style_input.set_corner_radius_all(6)
	style_input.content_margin_left = 10
	style_input.content_margin_right = 10
	style_input.content_margin_top = 6
	style_input.content_margin_bottom = 6
	theme.set_stylebox("normal", "LineEdit", style_input)

	var style_input_focus = style_input.duplicate()
	style_input_focus.border_color = Color("#4EA8DE")
	theme.set_stylebox("focus", "LineEdit", style_input_focus)

	var style_pb_bg = StyleBoxFlat.new()
	style_pb_bg.bg_color = Color("#12161C")
	style_pb_bg.border_color = Color("#2D3746")
	style_pb_bg.set_border_width_all(1)
	style_pb_bg.set_corner_radius_all(4)
	theme.set_stylebox("background", "ProgressBar", style_pb_bg)

	var style_pb_fill = StyleBoxFlat.new()
	style_pb_fill.bg_color = Color("#2E9E68")
	style_pb_fill.set_corner_radius_all(4)
	theme.set_stylebox("fill", "ProgressBar", style_pb_fill)
	
	get_tree().root.theme = theme


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func new_game() -> void:
	player_money = 5000.0
	cleaning_supplies = 0
	player_energy = 100.0
	current_day = 1
	current_time_mins = 480
	garage_capacity = 1
	garage_cars = [{}]
	active_bay_index = 0
	current_car = garage_cars[0]
	market_cars.clear()
	listed_cars.clear()
	past_projects.clear()
	messages.clear()
	part_inventory.clear()
	pending_orders.clear()
	unread_deliveries = 0
	trader_reputation = 2.5
	current_trend_index = 0
	upgrades = {
		"impact_wrench": false,
		"pressure_washer": false,
		"pro_scanner": false,
		"trade_account": false,
	}
	for i in range(MARKET_SIZE):
		market_cars.append(generate_car())
	save_game()

func launch_gameplay() -> void:
	debug_mode = false
	get_tree().change_scene_to_file("res://garage_hub.tscn")

func enter_debug_mode() -> void:
	debug_mode = true
	player_money = 999999.0
	player_energy = max_energy
	current_day = 1
	current_time_mins = 540 # 9:00 AM
	garage_capacity = MAX_GARAGE_CAPACITY
	if garage_cars.size() < garage_capacity:
		_ensure_garage_size()
	get_tree().change_scene_to_file("res://debug_mode.tscn")

func exit_debug_mode() -> void:
	debug_mode = false
	if has_save():
		load_game()
	else:
		player_money = 5000.0
		garage_capacity = 1
		garage_cars = [{}]
		active_bay_index = 0
		current_car = garage_cars[0]
		market_cars.clear()
		listed_cars.clear()
		past_projects.clear()
		messages.clear()
		part_inventory.clear()
		pending_orders.clear()
	get_tree().change_scene_to_file("res://main_menu.tscn")

func create_debug_car(template: Dictionary, opts: Dictionary = {}) -> Dictionary:
	var year: int = int(opts.get("year", 2018))
	var mileage: int = int(opts.get("mileage", 65000))
	var source_type: String = str(opts.get("source_type", "classified"))
	var paint_color_idx: int = int(opts.get("paint_color_idx", 0))
	var paint_polish: float = clampf(float(opts.get("paint_polish", 0.50)), 0.0, 1.0)
	var wheel_style: String = str(opts.get("wheel_style", "stock"))
	var dirt_count: int = clampi(int(opts.get("dirt_count", 0)), 0, 14)
	var fluid_preset: String = str(opts.get("fluid_preset", "ok"))
	var selected_faults: Array = opts.get("faults", [])

	var mileage_factor: float = clampf(1.0 - ((mileage - 10000.0) / 220000.0), 0.25, 0.95)
	var base_resale: float = float(template.get("base_value", 5000.0)) * mileage_factor

	var faults: Dictionary = {}
	var total_repair_cost: float = 0.0
	for p_key in selected_faults:
		var part_name: String = str(p_key)
		if PART_POOL.has(part_name):
			var part_data: Dictionary = PART_POOL[part_name].duplicate()
			part_data["health"] = 0.0
			faults[part_name] = part_data
			total_repair_cost += float(part_data["cost"])

	var fluid_data: Dictionary = {}
	var car_type: String = str(template.get("type", "ice"))
	for f_id in FLUID_POOL.keys():
		var f_info: Dictionary = FLUID_POOL[f_id]
		if f_info["type"] == "both" or f_info["type"] == car_type:
			var level := 1.0
			var cleanliness := 1.0
			match fluid_preset:
				"low":
					level = 0.25
					cleanliness = 0.90
				"dirty":
					level = 0.55
					cleanliness = 0.15
				"empty_dirty":
					level = 0.15
					cleanliness = 0.10
				"random":
					level = randf_range(0.15, 0.95)
					cleanliness = randf_range(0.10, 0.95)
			fluid_data[f_id] = {"level": level, "cleanliness": cleanliness}

	var pre_dirt_resale: float = snappedf(base_resale, 50.0)
	var spot_value: float = maxf(15.0, snappedf(pre_dirt_resale * 0.012, 5.0))
	var dirt_spots: Array = []
	var zone_cycle := ["hood", "left_side", "right_side", "roof", "rear", "left_side", "right_side", "hood", "roof", "rear"]
	var side_variants := [0, 1, 2, 3, 5]
	var top_variants := [0, 1, 2, 4, 5]
	for i in range(dirt_count):
		var zone: String = zone_cycle[i % zone_cycle.size()]
		var pool: Array = side_variants if zone in ["left_side", "right_side", "rear"] else top_variants
		dirt_spots.append({
			"x": randf_range(0.18, 0.82),
			"y": randf_range(0.18, 0.82),
			"health": 1.0,
			"zone": zone,
			"variant": pool[randi() % pool.size()]
		})
		base_resale -= spot_value
	base_resale = maxf(500.0, base_resale)

	var asking_price: float = maxf(450.0, snappedf(base_resale - total_repair_cost * 0.6, 10.0))
	var car_id := "dbg_" + str(Time.get_ticks_msec()) + "_" + str(randi() % 9999)
	var car_name := "%d %s %s" % [year, str(template.get("make", "")), str(template.get("model", ""))]
	var car := {
		"id": car_id,
		"title": car_name + " [DEBUG]",
		"name": car_name,
		"make": str(template.get("make", "")),
		"model": str(template.get("model", "")),
		"fuel": car_type,
		"year": year,
		"price": asking_price,
		"base_resale_value": pre_dirt_resale,
		"resale_value": snappedf(base_resale, 50.0),
		"mileage": mileage,
		"location": "Debug Garage",
		"seller_notes": "Spawned in Debug Mode with custom faults and configuration.",
		"parts": faults,
		"parts_repaired": [],
		"parts_spent": 0.0,
		"fluids_spent": 0.0,
		"cleaning_spent": 0.0,
		"dirt_spots": dirt_spots,
		"fluids": fluid_data,
		"paint_color_idx": paint_color_idx,
		"paint_polish": paint_polish,
		"wheel_style": wheel_style,
		"cosmetics_spent": 0.0,
		"resprayed": false,
		"wheels_upgraded": wheel_style != "stock",
		"polish_bonus_awarded": false,
		"showroom_bonus_awarded": false,
		"before_snapshot": "",
		"after_snapshot": "",
		"lift_arms": {},
		"lift_damage_penalty": 0.0,
		"inspected": true,
		"used_parts_installed": 0,
		"source_type": source_type,
		"is_shady": false,
		"scanner_used": bool(opts.get("pre_scanned", false)),
		"multimeter_used": bool(opts.get("pre_scanned", false)),
		"is_fully_repaired": faults.is_empty(),
	}
	return car

func generate_car() -> Dictionary:
	randomize()
	var pool_candidates := []
	for t in CAR_TEMPLATES:
		if trader_reputation >= 3.5 or float(t["base_value"]) < 24000.0:
			pool_candidates.append(t)
	if pool_candidates.is_empty():
		pool_candidates = CAR_TEMPLATES.duplicate()

	var template = pool_candidates[randi() % pool_candidates.size()]
	# Avoid showing the same model twice in the market where possible
	for attempt in range(12):
		var clash = false
		for mc in market_cars:
			if mc.get("model", "") == template["model"]:
				clash = true
				break
		if not clash:
			break
		template = pool_candidates[randi() % pool_candidates.size()]
	var year = randi_range(2005, 2022)
	var mileage = randi_range(20000, 180000)

	# Sourcing channel (classified vs salvage auction vs barn find)
	var src_roll := randf()
	var source_type := "classified"
	if src_roll < 0.16:
		source_type = "salvage_auction"
	elif src_roll < 0.28:
		source_type = "barn_find"
	
	# Percentage depreciation based on mileage
	var mileage_factor = clamp(1.0 - ((mileage - 10000) / 220000.0), 0.25, 0.95)
	var base_resale = template["base_value"] * mileage_factor
	
	# Filter parts so EVs don't get engine faults
	var valid_parts = []
	for p in PART_POOL.keys():
		if template["type"] == "ev":
			if p in ["onboard_charger", "hv_contactor_relay", "abs_sensor_wiring", "brake_lines", "front_upper_control_arm"]:
				valid_parts.append(p)
		else:
			if p not in ["onboard_charger", "hv_contactor_relay"]:
				valid_parts.append(p)
				
	valid_parts.shuffle()
	
	var faults = {}
	var total_repair_cost = 0.0
	
	var num_faults := randi_range(1, 3)
	if source_type == "salvage_auction":
		num_faults = randi_range(2, 4)
	elif source_type == "barn_find":
		num_faults = randi_range(2, 3)
	for i in range(min(num_faults, valid_parts.size())):
		var part_name = valid_parts[i]
		var part_data = PART_POOL[part_name].duplicate()
		part_data["health"] = 0.0
		faults[part_name] = part_data
		total_repair_cost += part_data["cost"]
		
	# Scaled profit margin (deeper discount on salvage & barn finds)
	var profit_margin: float = base_resale * randf_range(0.10, 0.30)
	if source_type == "salvage_auction":
		profit_margin = base_resale * randf_range(0.18, 0.36)
	elif source_type == "barn_find":
		profit_margin = base_resale * randf_range(0.20, 0.38)
	var asking_price = max(450.0, base_resale - total_repair_cost - profit_margin)
	
	# Generate Fluids
	var fluid_data = {}
	for f_id in FLUID_POOL.keys():
		var f_info = FLUID_POOL[f_id]
		if f_info["type"] == "both" or f_info["type"] == template["type"]:
			var state = randi() % 3
			var level = 1.0
			var cleanliness = 1.0
			
			if state == 0: # OK
				level = randf_range(0.8, 1.0)
				cleanliness = randf_range(0.8, 1.0)
			elif state == 1: # Needs top up
				level = randf_range(0.2, 0.6)
				cleanliness = randf_range(0.8, 1.0)
			else: # Dirty
				level = randf_range(0.4, 1.0)
				cleanliness = randf_range(0.0, 0.4)
				
			fluid_data[f_id] = {
				"level": level,
				"cleanliness": cleanliness
			}
			
	# Save pre-dirt base value so cleaning payouts scale with car price
	var pre_dirt_resale: float = snapped(base_resale, 50.0)
	var spot_value: float = maxf(15.0, snappedf(pre_dirt_resale * 0.012, 5.0))

	# Generate Dirt Spots distributed realistically across exterior zones
	var dirt_spots = []
	var num_dirt = randi_range(8, 12) if source_type == "barn_find" else randi_range(4, 10)
	var zone_cycle = ["hood", "left_side", "right_side", "roof", "rear", "left_side", "right_side", "hood", "roof", "rear"]
	var side_variants = [0, 1, 2, 3, 5]
	var top_variants = [0, 1, 2, 4, 5]
	for i in range(num_dirt):
		var zone: String = zone_cycle[i % zone_cycle.size()]
		var pool: Array = side_variants if zone in ["left_side", "right_side", "rear"] else top_variants
		var variant: int = pool[randi() % pool.size()]
		dirt_spots.append({
			"x": randf_range(0.18, 0.82),
			"y": randf_range(0.18, 0.82),
			"health": 1.0,
			"zone": zone,
			"variant": variant
		})
		base_resale -= spot_value # Scale value deduction with vehicle price
	base_resale = maxf(500.0, base_resale)
	
	var car_name = str(year) + " " + template["make"] + " " + template["model"]
	var statuses = ["Spares or Repair", "Project", "Needs TLC", "Non Runner", "MOT Failure"]
	var title = car_name + " - " + statuses[randi() % statuses.size()]
	if source_type == "salvage_auction":
		title = car_name + " - Salvage Auction Lot"
	elif source_type == "barn_find":
		title = car_name + " - Dry-Stored Barn Find"

	
	var base_notes = []
	if template["make"] in ["Renault", "Peugeot", "Hyundai", "Toyota", "Mini", "Citroen", "Fiat", "Kia", "Dacia", "Suzuki", "Seat", "Skoda", "Smart"]:
		base_notes = [
			"Great little learner car, but I've outgrown it. Few issues as expected.",
			"Cheap runner, selling due to upgrading. Needs a bit of TLC.",
			"Wife's old car, bought her a new one. Has some faults."
		]
	elif template["model"] in ["Transit Custom", "Transit Connect", "Vivaro Van", "Berlingo Van", "Sprinter 314", "Transporter T6", "Ducato Camper"]:
		base_notes = [
			"Old work van. Surplus to requirements. Starts and drives but needs sorting.",
			"Used for courier work, high mileage but engine is sweet. Dash lights on though.",
			"Selling my van as I'm retiring. Priced to sell, no tyre kickers."
		]
	elif template["type"] == "ev":
		base_notes = [
			"Upgrading to a newer EV. Selling this cheap as it needs some work.",
			"Changed jobs, no longer have a charger at work. Warning light on.",
			"Love the car but needs repairs I can't afford right now."
		]
	elif template["make"] in ["BMW", "Audi", "Mercedes-Benz", "Porsche", "Land Rover", "Jaguar", "Lexus", "Alfa Romeo", "Volvo"]:
		base_notes = [
			"Reluctant sale. Too expensive for me to maintain now. Selling as seen.",
			"Fast car but needs someone with the time and money to fix it properly.",
			"Selling due to needing a more practical family car. Needs TLC."
		]
	else:
		base_notes = [
			"Starts and drives but has issues. Selling as seen. Don't have time to fix it.",
			"Selling due to needing the space. Spares or repair.",
			"Lost interest in fixing it. Bring a trailer or drive it away at your own risk."
		]
		
	var notes = base_notes[randi() % base_notes.size()]
	
	var is_shady := false
	if source_type == "barn_find":
		notes = "Pulled straight out of a dry barn after sitting for years. Thick dust, oxidized paint, sold strictly as seen."
	elif source_type == "salvage_auction":
		notes = "Insurance salvage auction lot. No mechanical warranty — inspect carefully before bidding."
	elif total_repair_cost >= 400.0 and randf() < 0.25:
		is_shady = true
		var shady_notes = [
			"Probably just needs a cheap sensor or fuse, easy weekend fix! No time to check.",
			"Ran fine last month, just a tiny warning light now. Easy £20 job for someone handy.",
			"My mate says it's nothing major, just don't need two cars anymore. Quick sale!"
		]
		notes = shady_notes[randi() % shady_notes.size()]
	elif "water_pump" in faults or "timing_chain" in faults:
		var major_engine_notes = [
			"Engine light on, rattling/overheating. Needs trailering away.",
			"Suspected timing chain or water pump. Do NOT drive it away, bring a trailer.",
			"Engine sounds like a tractor. Mechanic said it's a big job. Selling as spares/repairs."
		]
		notes = major_engine_notes[randi() % major_engine_notes.size()]
	elif total_repair_cost > 1000:
		var major_project_notes = [
			"Major project. Lots of warning lights on the dash. Ideal for mechanic.",
			"Failed MOT on multiple things. Don't have the cash to fix it.",
			"Mechanic quoted me silly money to fix it. Best for someone who can do the work themselves."
		]
		notes = major_project_notes[randi() % major_project_notes.size()]
		
	var car_id := str(randi())
	var initial_polish := snappedf(randf_range(0.05, 0.20), 0.01) if source_type == "barn_find" else snappedf(randf_range(0.15, 0.55), 0.01)
	var car := {
		"id": car_id,
		"title": title,
		"name": car_name,
		"make": template["make"],
		"model": template["model"],
		"fuel": template["type"],
		"year": year,
		"price": snapped(asking_price, 10.0),
		"base_resale_value": pre_dirt_resale,
		"resale_value": snapped(base_resale, 50.0),
		"mileage": mileage,
		"location": LOCATIONS[randi() % LOCATIONS.size()],
		"seller_notes": notes,
		"parts": faults,
		"dirt_spots": dirt_spots,
		"fluids": fluid_data,
		"paint_color_idx": absi(car_id.hash()) % 8,
		"paint_polish": initial_polish,
		"wheel_style": "stock",
		"cosmetics_spent": 0.0,
		"resprayed": false,
		"wheels_upgraded": false,
		"polish_bonus_awarded": false,
		"showroom_bonus_awarded": false,
		"before_snapshot": "",
		"after_snapshot": "",
		"lift_arms": {},
		"lift_damage_penalty": 0.0,
		"inspected": false,
		"used_parts_installed": 0,
		"source_type": source_type,
		"is_shady": is_shady,
		"scanner_used": false,
		"multimeter_used": false,
		"is_fully_repaired": false
	}
	ensure_market_site_metadata(car)
	return car

func _pick_balanced_site(source_type: String) -> String:
	if source_type == "salvage_auction":
		return "ebanger"
	if source_type == "barn_find":
		return "facebarge"
	var counts := {"autobarter": 0, "ebanger": 0, "facebarge": 0}
	for mc in market_cars:
		var s := str(mc.get("site", ""))
		if counts.has(s):
			counts[s] += 1
	var best_site := "autobarter"
	var min_count := 999
	for s in ["autobarter", "facebarge", "ebanger"]:
		if int(counts[s]) < min_count:
			min_count = int(counts[s])
			best_site = s
	return best_site

func ensure_market_site_metadata(car: Dictionary) -> void:
	if car.is_empty():
		return
	var source_type := str(car.get("source_type", "classified"))
	if not car.has("site") or not (str(car["site"]) in ["autobarter", "ebanger", "facebarge"]):
		car["site"] = _pick_balanced_site(source_type)
	var site := str(car["site"])
	if not car.has("seller_handle"):
		var handles: Array = []
		if site == "autobarter":
			handles = [
				"Sussex Honest-ish Motors", "Brighton Trade Clearance", "Coastline Car Barn Ltd",
				"Verified Private Seller", "South Coast Auto Hub", "Bexhill Approved Bargains"
			]
		elif site == "ebanger":
			handles = [
				"spares_king_uk (98.4%)", "turbo_kev_92 (91.2%)", "mot_fail_depot (96.7%)",
				"shed_built_motors (89.1%)", "bring_a_trailer_ltd (99.1%)", "project_hoarder77 (94.5%)"
			]
		else:
			handles = [
				"Big Bazza", "Deano (NO TIMEWASTERS)", "Karen from Hailsham",
				"Jayden's Whipz", "Uncle Trev", "Mikey • Cash Today Only"
			]
		car["seller_handle"] = handles[absi(str(car.get("id", "0")).hash()) % handles.size()]
	if not car.has("bids"):
		car["bids"] = randi_range(2, 19)
	if not car.has("watchers"):
		car["watchers"] = randi_range(7, 48)
	if not car.has("time_left"):
		var times := ["1h 18m left", "3h 42m left", "6h 05m left", "14h 20m left", "1d 4h left", "44m left"]
		car["time_left"] = times[absi((str(car.get("id", "0")) + "t").hash()) % times.size()]
	if not car.has("listed_ago"):
		var agos := ["Listed 12 mins ago", "Listed 47 mins ago", "Listed 2 hours ago", "Listed 5 hours ago", "Listed yesterday", "Listed 2 days ago"]
		car["listed_ago"] = agos[absi((str(car.get("id", "0")) + "a").hash()) % agos.size()]
	if not car.has("mot_status"):
		var mots := ["MOT Expired", "1 Month MOT", "3 Months MOT", "Failed MOT", "6 Months MOT"]
		car["mot_status"] = mots[absi((str(car.get("id", "0")) + "m").hash()) % mots.size()]
	if not car.has("price_rating"):
		var ratio := float(car.get("price", 1000.0)) / maxf(500.0, float(car.get("base_resale_value", 2000.0)))
		if ratio < 0.58:
			car["price_rating"] = "GREAT PRICE"
		elif ratio < 0.72:
			car["price_rating"] = "GOOD PRICE"
		elif ratio < 0.86:
			car["price_rating"] = "FAIR PRICE"
		else:
			car["price_rating"] = "OPTIMISTIC"
	# Add a touch of site flavor to FaceBarge notes on newly generated classifieds
	if site == "facebarge" and not bool(car.get("_fb_flavored", false)) and source_type == "classified":
		car["_fb_flavored"] = true
		var fb_tags := [
			" NO TYRE KICKERS, I KNOW WHAT I HAVE.",
			" Cash on collection, no swaps for an Xbox.",
			" First to see will buy (if they bring jump leads).",
			" Sold as seen, messages asking 'still available?' will be ignored."
		]
		car["seller_notes"] = str(car.get("seller_notes", "")) + fb_tags[absi((str(car.get("id", "0")) + "fb").hash()) % fb_tags.size()]

func save_game() -> bool:
	if debug_mode:
		return false
	_ensure_garage_size()
	var clean_market := []
	for mc in market_cars:
		if mc is Dictionary and mc.has("_hero_photo_tex"):
			var copy: Dictionary = mc.duplicate()
			copy.erase("_hero_photo_tex")
			clean_market.append(copy)
		else:
			clean_market.append(mc)
	var save_data = {
		"money": player_money,
		"cleaning_supplies": cleaning_supplies,
		"energy": player_energy,
		"day": current_day,
		"time": current_time_mins,
		"garage_capacity": garage_capacity,
		"garage_cars": garage_cars,
		"active_bay_index": active_bay_index,
		"car": current_car,
		"market": clean_market,
		"listed_cars": listed_cars,
		"past_projects": past_projects,
		"messages": messages,
		"part_inventory": part_inventory,
		"pending_orders": pending_orders,
		"unread_deliveries": unread_deliveries,
		"trader_reputation": trader_reputation,
		"current_trend_index": current_trend_index,
		"upgrades": upgrades,
		"mute_sfx": mute_sfx,
	}
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		print("Failed to open save file for writing: ", FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(save_data, "\t")) 
	print("Game Saved!")
	return true

func show_save_popup(text: String = "Game Saved!") -> void:
	var layer = CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var panel = PanelContainer.new()
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.35, 0.15, 0.95)
	style.set_corner_radius_all(8)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	var label = Label.new()
	label.text = "💾 " + text
	label.add_theme_font_size_override("font_size", 22)
	panel.add_child(label)
	layer.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.position.y = 20
	panel.modulate.a = 0.0
	var tween = create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, 0.2)
	tween.tween_interval(1.5)
	tween.tween_property(panel, "modulate:a", 0.0, 0.4)
	tween.tween_callback(layer.queue_free)

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		print("No save found, starting fresh.")
		return false

	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		print("Failed to open save file for reading.")
		return false
	var json_string = file.get_as_text()
	var json = JSON.new()
	var error = json.parse(json_string)
	
	if error == OK:
		var data = json.get_data()
		if data is Dictionary:
			if data.has("money"):
				player_money = float(data["money"])
			if data.has("cleaning_supplies"):
				cleaning_supplies = int(data["cleaning_supplies"])
			if data.has("energy"):
				player_energy = float(data["energy"])
			if data.has("day"):
				current_day = int(data["day"])
			if data.has("time"):
				current_time_mins = int(data["time"])
			if data.has("garage_cars") and data["garage_cars"] is Array:
				garage_capacity = clampi(int(data.get("garage_capacity", data["garage_cars"].size())), 1, MAX_GARAGE_CAPACITY)
				garage_cars = []
				for c in data["garage_cars"]:
					if c is Dictionary:
						_normalize_car(c)
						garage_cars.append(c)
					else:
						garage_cars.append({})
				_ensure_garage_size()
				active_bay_index = clampi(int(data.get("active_bay_index", 0)), 0, garage_capacity - 1)
				current_car = garage_cars[active_bay_index]
			else:
				garage_capacity = 1
				garage_cars = [{}]
				active_bay_index = 0
				if data.has("car") and data["car"] is Dictionary:
					var legacy_car: Dictionary = data["car"]
					_normalize_car(legacy_car)
					garage_cars[0] = legacy_car
				current_car = garage_cars[0]
			if data.has("market") and data["market"] is Array:
				market_cars = data["market"]
			else:
				# If old save doesn't have market, generate one
				market_cars.clear()
				listed_cars.clear()
				past_projects.clear()
				messages.clear()
				part_inventory.clear()
				pending_orders.clear()
				for i in range(MARKET_SIZE):
					market_cars.append(generate_car())
					
			
			if data.has("listed_cars") and data["listed_cars"] is Array:
				listed_cars = data["listed_cars"]
			if data.has("past_projects") and data["past_projects"] is Array:
				past_projects = data["past_projects"]
			if data.has("messages") and data["messages"] is Array:
				messages = data["messages"]
			if data.has("part_inventory") and data["part_inventory"] is Dictionary:
				part_inventory = data["part_inventory"]
			if data.has("pending_orders") and data["pending_orders"] is Array:
				pending_orders = data["pending_orders"]
			if data.has("unread_deliveries"):
				unread_deliveries = int(data["unread_deliveries"])
			else:
				unread_deliveries = 0
			if data.has("trader_reputation"):
				trader_reputation = clampf(float(data["trader_reputation"]), 1.0, 5.0)
			if data.has("current_trend_index"):
				current_trend_index = posmod(int(data["current_trend_index"]), MARKET_TRENDS.size())
			if data.has("upgrades") and data["upgrades"] is Dictionary:
				for k in upgrades.keys():
					upgrades[k] = bool(data["upgrades"].get(k, false))
			if data.has("mute_sfx"):
				mute_sfx = bool(data["mute_sfx"])
			print("Save loaded successfully!")
			return true
	print("Failed to parse save data.")
	return false


var sfx_pool: Array[AudioStreamPlayer] = []
var sfx_cursor: int = 0
var mute_sfx: bool = false
var buy_sound: AudioStream
var repair_sound: AudioStream
var scrub_sound: AudioStream
var lift_sound: AudioStreamWAV
var hood_sound: AudioStreamWAV
var chime_sound: AudioStreamWAV
var fluid_sound: AudioStreamWAV
var error_sound: AudioStreamWAV
var ratchet_sound: AudioStreamWAV
var bolt_pop_sound: AudioStreamWAV
var part_clunk_sound: AudioStreamWAV
var torque_click_sound: AudioStreamWAV
var plug_clip_sound: AudioStreamWAV
var spark_sound: AudioStreamWAV
var starter_sound: AudioStreamWAV
var engine_idle_sound: AudioStreamWAV
var engine_rough_sound: AudioStreamWAV
var ev_ready_sound: AudioStreamWAV

func setup_audio() -> void:
	sfx_pool.clear()
	for i in range(6):
		var p := AudioStreamPlayer.new()
		add_child(p)
		sfx_pool.append(p)
	buy_sound = load("res://sounds/buy.wav")
	repair_sound = load("res://sounds/repair.wav")
	scrub_sound = load("res://sounds/scrub.wav")
	_build_procedural_sfx()

func _make_wav(samples: PackedFloat32Array, mix_rate: int = 22050) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampi(int(round(clampf(samples[i], -1.0, 1.0) * 32767.0)), -32768, 32767)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav

func _build_procedural_sfx() -> void:
	var sr := 22050
	# Lift hydraulic whir/hum (0.40s)
	var lift_s := PackedFloat32Array()
	lift_s.resize(int(sr * 0.40))
	for i in range(lift_s.size()):
		var t := float(i) / float(sr)
		var env := minf(1.0, t / 0.04) * minf(1.0, (0.40 - t) / 0.08)
		lift_s[i] = (sin(TAU * (105.0 + t * 22.0) * t) * 0.30 + sin(TAU * 210.0 * t) * 0.14) * env
	lift_sound = _make_wav(lift_s, sr)

	# Hood metallic latch clunk (0.16s)
	var hood_s := PackedFloat32Array()
	hood_s.resize(int(sr * 0.16))
	for i in range(hood_s.size()):
		var t := float(i) / float(sr)
		var freq := lerpf(185.0, 72.0, minf(1.0, t / 0.12))
		var env := exp(-t * 24.0)
		hood_s[i] = sin(TAU * freq * t) * 0.45 * env
	hood_sound = _make_wav(hood_s, sr)

	# Two-tone notification chime (0.24s)
	var chime_s := PackedFloat32Array()
	chime_s.resize(int(sr * 0.24))
	for i in range(chime_s.size()):
		var t := float(i) / float(sr)
		var freq := 1046.5 if t < 0.10 else 1318.5
		var local_t := t if t < 0.10 else (t - 0.10)
		var env := minf(1.0, local_t / 0.01) * exp(-local_t * 14.0)
		chime_s[i] = sin(TAU * freq * t) * 0.28 * env
	chime_sound = _make_wav(chime_s, sr)

	# Soft liquid trickle tick (0.16s)
	var fluid_s := PackedFloat32Array()
	fluid_s.resize(int(sr * 0.16))
	var prev_n := 0.0
	for i in range(fluid_s.size()):
		var t := float(i) / float(sr)
		var raw_n := sin(float(i) * 1.91) * cos(float(i) * 0.73)
		prev_n = lerpf(prev_n, raw_n, 0.22)
		var env := sin((t / 0.16) * PI)
		fluid_s[i] = (prev_n * 0.26 + sin(TAU * (420.0 + sin(t * 48.0) * 110.0) * t) * 0.12) * env
	fluid_sound = _make_wav(fluid_s, sr)

	# Short buzz/scrape error (0.18s)
	var err_s := PackedFloat32Array()
	err_s.resize(int(sr * 0.18))
	for i in range(err_s.size()):
		var t := float(i) / float(sr)
		var env := exp(-t * 12.0)
		err_s[i] = (sin(TAU * 155.0 * t) * 0.28 + sin(TAU * 218.0 * t) * 0.22) * env
	error_sound = _make_wav(err_s, sr)

	# Crisp ratchet click (0.045s)
	var rat_s := PackedFloat32Array()
	rat_s.resize(int(sr * 0.045))
	for i in range(rat_s.size()):
		var t := float(i) / float(sr)
		var env := exp(-t * 95.0)
		var click := (1.0 if i < 6 else 0.0) * 0.35
		rat_s[i] = (click + sin(TAU * 2400.0 * t) * 0.28 + sin(TAU * 3800.0 * t) * 0.18) * env
	ratchet_sound = _make_wav(rat_s, sr)

	# Metallic bolt pop into magnetic tray (0.11s)
	var pop_s := PackedFloat32Array()
	pop_s.resize(int(sr * 0.11))
	for i in range(pop_s.size()):
		var t := float(i) / float(sr)
		var freq := lerpf(520.0, 980.0, minf(1.0, t / 0.09))
		var env := minf(1.0, t / 0.005) * exp(-t * 28.0)
		pop_s[i] = (sin(TAU * freq * t) * 0.35 + sin(TAU * freq * 1.9 * t) * 0.14) * env
	bolt_pop_sound = _make_wav(pop_s, sr)

	# Damped metallic part clunk (0.15s)
	var clunk_s := PackedFloat32Array()
	clunk_s.resize(int(sr * 0.15))
	for i in range(clunk_s.size()):
		var t := float(i) / float(sr)
		var freq := lerpf(140.0, 58.0, minf(1.0, t / 0.12))
		var env := exp(-t * 22.0)
		clunk_s[i] = (sin(TAU * freq * t) * 0.52 + sin(TAU * (freq * 2.4) * t) * 0.18) * env
	part_clunk_sound = _make_wav(clunk_s, sr)

	# Torque wrench double metallic click-click (0.14s)
	var tq_s := PackedFloat32Array()
	tq_s.resize(int(sr * 0.14))
	for i in range(tq_s.size()):
		var t := float(i) / float(sr)
		var e1 := exp(-t * 85.0)
		var e2 := exp(-maxf(0.0, t - 0.055) * 90.0) if t >= 0.055 else 0.0
		tq_s[i] = (sin(TAU * 1950.0 * t) * 0.32 + sin(TAU * 3100.0 * t) * 0.22) * (e1 + e2 * 0.85)
	torque_click_sound = _make_wav(tq_s, sr)

	# Plastic connector clip snap (0.08s)
	var clip_s := PackedFloat32Array()
	clip_s.resize(int(sr * 0.08))
	for i in range(clip_s.size()):
		var t := float(i) / float(sr)
		var freq := lerpf(1600.0, 900.0, minf(1.0, t / 0.06))
		var env := exp(-t * 52.0)
		clip_s[i] = (sin(TAU * freq * t) * 0.34 + sin(TAU * freq * 0.5 * t) * 0.16) * env
	plug_clip_sound = _make_wav(clip_s, sr)

	# Electrical spark crackle + buzz (0.16s)
	var spk_s := PackedFloat32Array()
	spk_s.resize(int(sr * 0.16))
	for i in range(spk_s.size()):
		var t := float(i) / float(sr)
		var env := exp(-t * 16.0)
		var noise := sin(float(i) * 12.9898) * cos(float(i) * 78.233)
		spk_s[i] = (noise * 0.34 + sin(TAU * 180.0 * t) * 0.22) * env
	spark_sound = _make_wav(spk_s, sr)

	# Starter motor cranking (0.72s)
	var st_s := PackedFloat32Array()
	st_s.resize(int(sr * 0.72))
	for i in range(st_s.size()):
		var t := float(i) / float(sr)
		var pulse := pow(maxf(0.0, sin(TAU * 4.2 * t)), 2.2)
		var env := minf(1.0, t / 0.04) * minf(1.0, (0.72 - t) / 0.08)
		st_s[i] = (sin(TAU * (92.0 + pulse * 48.0) * t) * 0.36 + sin(TAU * 230.0 * t) * 0.16) * (0.28 + pulse * 0.72) * env
	starter_sound = _make_wav(st_s, sr)

	# Smooth engine idle purr (0.58s)
	var idl_s := PackedFloat32Array()
	idl_s.resize(int(sr * 0.58))
	for i in range(idl_s.size()):
		var t := float(i) / float(sr)
		var env := minf(1.0, t / 0.05) * minf(1.0, (0.58 - t) / 0.08)
		var chug := 0.72 + 0.28 * sin(TAU * 14.0 * t)
		idl_s[i] = (sin(TAU * 62.0 * t) * 0.34 + sin(TAU * 124.0 * t) * 0.18 + sin(TAU * 186.0 * t) * 0.06) * chug * env
	engine_idle_sound = _make_wav(idl_s, sr)

	# Rough/misfiring engine idle (0.56s)
	var rgh_s := PackedFloat32Array()
	rgh_s.resize(int(sr * 0.56))
	for i in range(rgh_s.size()):
		var t := float(i) / float(sr)
		var env := minf(1.0, t / 0.04) * minf(1.0, (0.56 - t) / 0.08)
		var stumble := 0.25 if (t > 0.16 and t < 0.26) else (0.78 + 0.22 * sin(TAU * 11.0 * t))
		rgh_s[i] = (sin(TAU * (52.0 + sin(t * 23.0) * 10.0) * t) * 0.36 + sin(TAU * 145.0 * t) * 0.16) * stumble * env
	engine_rough_sound = _make_wav(rgh_s, sr)

	# EV READY modern chime + soft inverter tone (0.48s)
	var ev_s := PackedFloat32Array()
	ev_s.resize(int(sr * 0.48))
	for i in range(ev_s.size()):
		var t := float(i) / float(sr)
		var freq := 587.3 if t < 0.14 else 880.0
		var local_t := t if t < 0.14 else (t - 0.14)
		var chime_env := minf(1.0, local_t / 0.01) * exp(-local_t * 9.0)
		var inv_env := minf(1.0, t / 0.06) * minf(1.0, (0.48 - t) / 0.12)
		ev_s[i] = sin(TAU * freq * t) * 0.20 * chime_env + sin(TAU * (320.0 + t * 180.0) * t) * 0.10 * inv_env
	ev_ready_sound = _make_wav(ev_s, sr)

func play_sound(type: String, pitch_jitter: float = 0.06, base_pitch: float = 1.0) -> void:
	if mute_sfx or sfx_pool.is_empty():
		return
	var stream: AudioStream = null
	match type:
		"buy": stream = buy_sound
		"repair": stream = repair_sound
		"scrub": stream = scrub_sound
		"lift": stream = lift_sound
		"hood": stream = hood_sound
		"chime": stream = chime_sound
		"fluid": stream = fluid_sound
		"error": stream = error_sound
		"ratchet": stream = ratchet_sound
		"bolt_pop": stream = bolt_pop_sound
		"part_clunk": stream = part_clunk_sound
		"torque_click": stream = torque_click_sound
		"plug_clip": stream = plug_clip_sound
		"spark": stream = spark_sound
		"starter": stream = starter_sound
		"engine_idle": stream = engine_idle_sound
		"engine_rough": stream = engine_rough_sound
		"ev_ready": stream = ev_ready_sound
	if not stream:
		return
	var player: AudioStreamPlayer = sfx_pool[sfx_cursor]
	sfx_cursor = (sfx_cursor + 1) % sfx_pool.size()
	player.stream = stream
	var jitter := randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	player.pitch_scale = maxf(0.25, base_pitch * jitter)
	player.play()


func setup_button_animations() -> void:
	get_tree().node_added.connect(_on_node_added)
	# Connect existing nodes
	_connect_buttons_recursive(get_tree().root)

func _connect_buttons_recursive(node: Node) -> void:
	if node is Button:
		_hook_button(node)
	for child in node.get_children():
		_connect_buttons_recursive(child)

func _on_node_added(node: Node) -> void:
	if node is Button:
		_hook_button(node)

func _hook_button(btn: Button) -> void:
	if not btn.is_connected("mouse_entered", _on_button_hover):
		btn.mouse_entered.connect(_on_button_hover.bind(btn, true))
		btn.mouse_exited.connect(_on_button_hover.bind(btn, false))

func _on_button_hover(btn: Button, hovered: bool) -> void:
	if not is_instance_valid(btn): return
	if btn.disabled: return
	btn.pivot_offset = btn.size / 2
	var target_scale = Vector2(1.02, 1.02) if hovered else Vector2.ONE
	var tween = btn.create_tween()
	tween.tween_property(btn, "scale", target_scale, 0.1).set_trans(Tween.TRANS_SINE)

func format_time(mins: int) -> String:
	var h = (mins / 60) % 24
	var m = mins % 60
	return "%02d:%02d" % [h, m]

func _advance_day_world_state() -> void:
	current_day += 1
	var rent_cost = 20.0
	player_money -= rent_cost
	if player_money < 0:
		player_money = 0
	if (current_day - 1) % 7 == 0 and MARKET_TRENDS.size() > 1:
		current_trend_index = (current_trend_index + 1 + randi() % (MARKET_TRENDS.size() - 1)) % MARKET_TRENDS.size()
		
	# Refresh the market slightly each day
	var to_remove = randi_range(1, 3)
	for i in range(min(to_remove, market_cars.size())):
		market_cars.pop_front() # Remove oldest
	while market_cars.size() < MARKET_SIZE:
		market_cars.append(generate_car())
		
	_generate_daily_messages()

func advance_time(mins: int) -> Array:
	current_time_mins += mins
	while current_time_mins >= 1440:
		current_time_mins -= 1440
		_advance_day_world_state()
	return process_deliveries()

func end_day() -> Dictionary:
	var money_before := player_money
	var msgs_before := messages.size()
	var trend_before := current_trend_index
	current_time_mins = 480 # 8:00 AM
	player_energy = max_energy
	_advance_day_world_state()
	var arrived := process_deliveries()
	save_game()
	return {
		"day": current_day,
		"rent_paid": maxf(0.0, money_before - player_money),
		"arrived_parts": arrived,
		"new_offers": max(0, messages.size() - msgs_before),
		"trend_changed": current_trend_index != trend_before,
		"active_trend": get_active_trend(),
		"bank": player_money,
		"reputation": trader_reputation,
	}

func show_day_summary_modal(summary: Dictionary) -> void:
	var arrived: Array = summary.get("arrived_parts", [])
	var new_offers := int(summary.get("new_offers", 0))
	if not arrived.is_empty() or new_offers > 0:
		play_sound("chime", 0.03)

	var layer := CanvasLayer.new()
	layer.layer = 110
	add_child(layer)

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.0, 0.0, 0.0, 0.62)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	margin.add_child(v)

	var title := Label.new()
	title.text = "🌙 Day %d Summary" % int(summary.get("day", current_day))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color.GOLD)
	v.add_child(title)

	var part_names := []
	for p in arrived:
		part_names.append(str(p).replace("_", " ").capitalize())
	var trend: Dictionary = summary.get("active_trend", get_active_trend())
	var trend_line := "%s (%s)" % [str(trend.get("name", "")), str(trend.get("desc", ""))]
	if bool(summary.get("trend_changed", false)):
		trend_line = "NEW! " + trend_line

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_theme_font_size_override("font_size", 17)
	body.text = "• Rent Paid: -£%d\n• Energy Restored: %d/%d\n• Parts Delivered: %s\n• New Buyer Messages: %d\n• Market Trend: %s\n• Bank Balance: £%d  |  ⭐ %.1f/5.0" % [
		int(summary.get("rent_paid", 20.0)),
		int(player_energy), int(max_energy),
		", ".join(part_names) if not part_names.is_empty() else "None",
		new_offers,
		trend_line,
		int(summary.get("bank", player_money)),
		float(summary.get("reputation", trader_reputation)),
	]
	v.add_child(body)

	var ok_btn := Button.new()
	ok_btn.text = "Start Day %d" % int(summary.get("day", current_day))
	ok_btn.custom_minimum_size = Vector2(0, 42)
	ok_btn.pressed.connect(func(): layer.queue_free())
	v.add_child(ok_btn)

func accept_offer(msg: Dictionary) -> bool:
	var amount := float(msg.get("amount", 0.0))
	if amount <= 0.0:
		return false
	var car_id := str(msg.get("car_id", ""))
	var found_idx := -1
	for i in range(listed_cars.size()):
		if str(listed_cars[i].get("id", "")) == car_id:
			found_idx = i
			break
	if found_idx == -1:
		return false
	
	player_money += amount
	var sold_car: Dictionary = listed_cars[found_idx].duplicate(true)
	sold_car["sold_price"] = amount

	# Reputation update based on restoration quality
	var dirty_spots := 0
	for sp in sold_car.get("dirt_spots", []):
		if float(sp.get("health", 0.0)) > 0.0:
			dirty_spots += 1
	var used_parts := int(sold_car.get("used_parts_installed", 0))
	var lift_damage := float(sold_car.get("lift_damage_penalty", 0.0))
	var polish := float(sold_car.get("paint_polish", 0.4))
	var rep_delta := 0.30 if (used_parts == 0 and dirty_spots == 0 and lift_damage <= 0.0) else 0.10
	if polish >= 0.95:
		rep_delta += 0.10
	rep_delta -= 0.04 * float(dirty_spots)
	rep_delta -= 0.12 * float(used_parts)
	if lift_damage > 0.0:
		rep_delta -= 0.20
	trader_reputation = clampf(snappedf(trader_reputation + rep_delta, 0.05), 1.0, 5.0)
	sold_car["rep_delta"] = snappedf(rep_delta, 0.05)

	past_projects.push_front(sold_car)
	listed_cars.remove_at(found_idx)
	
	var new_msgs := []
	for m in messages:
		if str(m.get("car_id", "")) != car_id:
			new_msgs.append(m)
	messages = new_msgs
	
	play_sound("buy")
	save_game()
	return true

func counter_offer(msg: Dictionary, counter_amount: float) -> Dictionary:
	var msg_id := str(msg.get("id", ""))
	if counter_amount <= 0.0:
		return {"status": "invalid", "message": "Enter a valid counter offer.", "new_amount": 0.0}
	var target_idx := -1
	for i in range(messages.size()):
		if str(messages[i].get("id", "")) == msg_id:
			target_idx = i
			break
	if target_idx == -1:
		return {"status": "invalid", "message": "Offer no longer available.", "new_amount": 0.0}
	var live_msg: Dictionary = messages[target_idx]
	if bool(live_msg.get("countered", false)):
		return {"status": "invalid", "message": "Already countered this buyer.", "new_amount": float(live_msg.get("amount", 0.0))}
	var buyer_max := float(live_msg.get("buyer_max", float(live_msg.get("amount", 0.0)) * 1.08))
	if counter_amount <= buyer_max:
		live_msg["amount"] = snapped(counter_amount, 10.0)
		live_msg["countered"] = true
		accept_offer(live_msg)
		return {"status": "accepted", "message": "Deal! Sold for £%d!" % int(live_msg["amount"]), "new_amount": float(live_msg["amount"])}
	elif counter_amount <= buyer_max * 1.08:
		var raised: float = snappedf(buyer_max, 50.0)
		live_msg["amount"] = raised
		live_msg["countered"] = true
		live_msg["message"] = "Best I can stretch to is £%d. Final offer." % int(raised)
		save_game()
		return {"status": "raised", "message": "Buyer countered at £%d!" % int(raised), "new_amount": raised}
	else:
		decline_offer(live_msg)
		return {"status": "walked", "message": "Buyer walked away — counter was too high.", "new_amount": 0.0}

func decline_offer(msg: Dictionary) -> bool:
	var msg_id := str(msg.get("id", ""))
	for i in range(messages.size()):
		if str(messages[i].get("id", "")) == msg_id:
			messages.remove_at(i)
			save_game()
			return true
	return false

func update_listed_price(car_id: String, new_price: float) -> bool:
	for car in listed_cars:
		if str(car.get("id", "")) == car_id:
			car["asking_price"] = maxf(50.0, snapped(new_price, 10.0))
			save_game()
			return true
	return false

func delist_car(car_id: String) -> int:
	if not has_empty_bay():
		return -1
	var found_idx := -1
	for i in range(listed_cars.size()):
		if str(listed_cars[i].get("id", "")) == car_id:
			found_idx = i
			break
	if found_idx == -1:
		return -1
	
	var car: Dictionary = listed_cars[found_idx]
	listed_cars.remove_at(found_idx)
	car.erase("asking_price")
	
	var new_msgs := []
	for m in messages:
		if str(m.get("car_id", "")) != car_id:
			new_msgs.append(m)
	messages = new_msgs
	
	var bay := add_car_to_garage(car)
	save_game()
	return bay

func _generate_daily_messages() -> void:
	# Keep a maximum of 20 messages so it doesn't clutter
	if messages.size() > 20:
		messages.resize(20)
		
	var names = ["Dave", "Sarah", "Mike", "John", "Emma", "Paul", "Chloe", "Rob", "Baz", "Tracey"]
	
	# Go backwards in case we remove a sold car (though we only remove on accept)
	for car in listed_cars:
		var asking = car.get("asking_price", 0.0)
		var base_real = float(car.get("resale_value", 0.0))
		var real = base_real * get_trend_multiplier(car) * get_reputation_offer_multiplier()
		var ratio = asking / real if real > 0 else 1.0
		
		# Generate offers per car per day depending on price ratio & reputation
		var num_offers = randi_range(1, 3)
		if ratio > 1.3:
			num_offers = randi_range(0, 1)
		elif ratio < 0.9:
			num_offers = randi_range(2, 4)
		if trader_reputation >= 4.0 and randf() < 0.55:
			num_offers += 1
			
		for i in range(num_offers):
			var buyer_type = randf()
			var buyer_name = names[randi() % names.size()]
			var amount = 0.0
			var msg = ""
			
			if ratio > 1.3 and buyer_type < 0.5:
				var messages_texts = ["Tell him he's dreaming.", "Is this a typo?", "I'll give you £50 and a packet of crisps.", "Is this still available?"]
				msg = messages_texts[randi() % messages_texts.size()]
			elif buyer_type < 0.3:
				amount = snapped(real * randf_range(0.4, 0.65), 50.0)
				var messages_texts = ["Cash tonight mate. £" + str(int(amount)), "Will you take £" + str(int(amount)) + "?", "I can come now for £" + str(int(amount))]
				msg = messages_texts[randi() % messages_texts.size()]
			elif buyer_type < 0.8:
				amount = snapped(real * randf_range(0.85, 0.98), 50.0)
				if amount > asking: amount = asking
				msg = "Looks decent. Would you take £" + str(int(amount)) + "?"
			else:
				if asking <= real * 1.1:
					amount = asking
					msg = "I'll pay the full asking price of £" + str(int(amount)) + ". When can I view?"
				else:
					amount = snapped(real * 1.05, 50.0)
					msg = "Max I can do is £" + str(int(amount)) + "."
			
			var buyer_max := 0.0
			if amount > 0.0:
				buyer_max = snapped(minf(real * 1.12, maxf(amount, amount * randf_range(1.05, 1.16))), 50.0)
					
			messages.push_front({
				"id": str(randi()),
				"car_id": car["id"],
				"car_name": car["name"],
				"name": buyer_name,
				"message": msg,
				"amount": amount,
				"buyer_max": buyer_max,
				"countered": false,
				"read": false
			})

func process_deliveries() -> Array:
	var arrived_parts = []
	var remaining_orders = []
	
	for order in pending_orders:
		var arrives_today = current_day > order["arrival_day"] or (current_day == order["arrival_day"] and current_time_mins >= order["arrival_time_mins"])
		if arrives_today:
			var part_name = order["part_name"]
			if order.get("is_used", false):
				part_name += "_used"
			if not part_inventory.has(part_name):
				part_inventory[part_name] = 0
			part_inventory[part_name] += 1
			arrived_parts.append(part_name)
			unread_deliveries += 1
		else:
			remaining_orders.append(order)
			
	pending_orders = remaining_orders
	return arrived_parts
