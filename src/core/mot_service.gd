class_name MOTService
extends RefCounted

## Pure static helpers for MOT state normalization, failure syncing, and test evaluation.
## Kept separate from Global autoload to keep economy/save state modular and testable.

static func make_default_mot() -> Dictionary:
	return {
		"status": "none",
		"due_day": 0,
		"due_time_mins": 0,
		"failures": [],
		"passed_day": 0,
		"tests_count": 0,
		"bonus_awarded": false,
	}

static func ensure_car_mot(car: Dictionary) -> void:
	if car.is_empty():
		return
	if not car.has("mot") or not (car["mot"] is Dictionary):
		car["mot"] = make_default_mot()
		return
	var m: Dictionary = car["mot"]
	if not m.has("status"):
		m["status"] = "none"
	if not m.has("due_day"):
		m["due_day"] = 0
	if not m.has("due_time_mins"):
		m["due_time_mins"] = 0
	if not m.has("failures") or not (m["failures"] is Array):
		m["failures"] = []
	if not m.has("passed_day"):
		m["passed_day"] = 0
	if not m.has("tests_count"):
		m["tests_count"] = 0
	if not m.has("bonus_awarded"):
		m["bonus_awarded"] = false

static func get_car_mot(car: Dictionary) -> Dictionary:
	if car.is_empty():
		return make_default_mot()
	ensure_car_mot(car)
	return car["mot"]

static func sync_part_failures(car: Dictionary) -> void:
	var mot := get_car_mot(car)
	var failures: Array = mot.get("failures", [])
	var parts: Dictionary = car.get("parts", {})
	for f in failures:
		if f is Dictionary and str(f.get("source", "")) == "part":
			var pid := str(f.get("id", ""))
			if parts.has(pid):
				f["fixed"] = float(parts[pid].get("health", 0.0)) >= 100.0
			else:
				f["fixed"] = true

static func get_unfixed_count(car: Dictionary) -> int:
	sync_part_failures(car)
	var mot := get_car_mot(car)
	var count := 0
	for f in mot.get("failures", []):
		if f is Dictionary and not bool(f.get("fixed", false)):
			count += 1
	return count

static func are_all_failures_fixed(car: Dictionary) -> bool:
	return get_unfixed_count(car) == 0

static func evaluate_due_mot(car: Dictionary, current_day: int, current_time_mins: int) -> Dictionary:
	var mot := get_car_mot(car)
	if str(mot.get("status", "none")) != "pending":
		return {"resolved": false}
	var due_day := int(mot.get("due_day", 0))
	var due_mins := int(mot.get("due_time_mins", 0))
	var is_due := current_day > due_day or (current_day == due_day and current_time_mins >= due_mins)
	if not is_due:
		return {"resolved": false}

	var new_failures: Array = []
	var existing_mot_ids: Dictionary = {}
	for f in mot.get("failures", []):
		if f is Dictionary and str(f.get("source", "mot_item")) == "mot_item":
			if not bool(f.get("fixed", false)):
				new_failures.append(f)
				existing_mot_ids[str(f.get("id", ""))] = true

	var parts: Dictionary = car.get("parts", {})
	for p_id in GameCatalogs.MOT_CRITICAL_PARTS:
		if parts.has(p_id) and float(parts[p_id].get("health", 100.0)) < 100.0:
			new_failures.append({
				"id": p_id,
				"name": str(p_id).replace("_", " ").capitalize(),
				"cost": 0.0,
				"energy": 0,
				"mins": 0,
				"category": "Mechanical",
				"fixed": false,
				"source": "part",
			})

	if int(mot.get("tests_count", 1)) == 1:
		var pool_keys: Array = GameCatalogs.MOT_FAIL_ITEMS.keys()
		pool_keys.shuffle()
		var src_type := str(car.get("source_type", "classified"))
		var max_items := 3 if src_type in ["barn_find", "salvage"] else 2
		var fail_count := randi_range(1, max_items)
		if new_failures.is_empty() and src_type == "classified" and randf() < 0.25:
			fail_count = 0
		for i in range(min(fail_count, pool_keys.size())):
			var k := str(pool_keys[i])
			if existing_mot_ids.has(k):
				continue
			var item: Dictionary = GameCatalogs.MOT_FAIL_ITEMS[k]
			new_failures.append({
				"id": k,
				"name": str(item["name"]),
				"cost": float(item["cost"]),
				"energy": int(item["energy"]),
				"mins": int(item["mins"]),
				"category": str(item["category"]),
				"fixed": false,
				"source": "mot_item",
			})

	mot["failures"] = new_failures
	var bonus_awarded := 0.0
	if new_failures.is_empty():
		mot["status"] = "pass"
		mot["passed_day"] = current_day
		if not bool(mot.get("bonus_awarded", false)):
			var base_val := float(car.get("base_resale_value", car.get("resale_value", 2000.0)))
			bonus_awarded = roundf(base_val * GameCatalogs.MOT_VALUE_BONUS_PCT)
			car["resale_value"] = float(car.get("resale_value", base_val)) + bonus_awarded
			mot["bonus_awarded"] = true
	else:
		mot["status"] = "fail"

	return {
		"resolved": true,
		"car_name": str(car.get("name", "Vehicle")),
		"status": str(mot["status"]),
		"failure_count": new_failures.size(),
		"bonus_awarded": bonus_awarded,
	}
