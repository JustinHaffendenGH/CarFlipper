extends Node

const Workshop3DScript = preload("res://src/features/workshop/workshop_3d.gd")

signal photo_set_ready(cache_key: String, textures: Array)

const CACHE_DIR := "user://market_photos_v3"
const RENDER_SIZE := Vector2i(640, 384)
const SPECIAL_3D_MODELS := ["jimny", "insignia", "ford_ka", "chrysler_300c", "audi_etron", "citroen_c1"]

const SHOT_DEFS: Array = [
	{"id": "front_3q", "label": "Front 3/4 View"},
	{"id": "rear_3q", "label": "Rear 3/4 View"},
	{"id": "side", "label": "Side Profile"},
	{"id": "front", "label": "Front Grille & Headlights"},
	{"id": "wheel", "label": "Wheel & Arch Close-Up"},
	{"id": "rear", "label": "Rear & Tailgate Detail"},
]

var _mem_cache: Dictionary = {} # cache_key -> Array[Texture2D]
var _pending_queue: Array[Dictionary] = []
var _is_rendering: bool = false
var _queued_keys: Dictionary = {}

static func supports_3d_photos(car: Dictionary) -> bool:
	var key := Workshop3DScript.detect_model_key(car)
	return key in SPECIAL_3D_MODELS and Workshop3DScript.BODY_MODEL_PATHS.has(key)

static func get_cache_key(car: Dictionary) -> String:
	var key := Workshop3DScript.detect_model_key(car)
	var paint_idx := clampi(int(car.get("paint_color_idx", absi(str(car.get("id", "0")).hash()) % Workshop3DScript.PAINT_PALETTE.size())), 0, Workshop3DScript.PAINT_PALETTE.size() - 1)
	return "%s_p%d" % [key, paint_idx]

static func get_shot_label(index: int) -> String:
	if index >= 0 and index < SHOT_DEFS.size():
		return str(SHOT_DEFS[index]["label"])
	return "Photo %d" % (index + 1)

static func get_shot_count() -> int:
	return SHOT_DEFS.size()

func get_cached_photos(car: Dictionary) -> Array:
	var ckey := get_cache_key(car)
	if _mem_cache.has(ckey):
		return _mem_cache[ckey]
	# Try loading from disk cache
	var loaded := _load_set_from_disk(ckey)
	if loaded.size() == SHOT_DEFS.size():
		_mem_cache[ckey] = loaded
		return loaded
	return []

func request_photos(car: Dictionary) -> void:
	if not supports_3d_photos(car):
		return
	var ckey := get_cache_key(car)
	if _mem_cache.has(ckey):
		return
	var loaded := _load_set_from_disk(ckey)
	if loaded.size() == SHOT_DEFS.size():
		_mem_cache[ckey] = loaded
		photo_set_ready.emit(ckey, loaded)
		return
	if _queued_keys.has(ckey):
		return
	_queued_keys[ckey] = true
	var model_key := Workshop3DScript.detect_model_key(car)
	var paint_idx := clampi(int(car.get("paint_color_idx", absi(str(car.get("id", "0")).hash()) % Workshop3DScript.PAINT_PALETTE.size())), 0, Workshop3DScript.PAINT_PALETTE.size() - 1)
	var polish := clampf(float(car.get("paint_polish", 0.55)), 0.25, 0.90)
	_pending_queue.append({
		"cache_key": ckey,
		"model_key": model_key,
		"paint_idx": paint_idx,
		"polish": polish,
	})
	if not _is_rendering:
		_process_queue()

func _load_set_from_disk(ckey: String) -> Array:
	var result: Array = []
	for shot in SHOT_DEFS:
		var path := "%s/%s_%s.png" % [CACHE_DIR, ckey, str(shot["id"])]
		if not FileAccess.file_exists(path):
			return []
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if not img or img.is_empty():
			return []
		result.append(ImageTexture.create_from_image(img))
	return result

func _process_queue() -> void:
	_is_rendering = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_DIR))

	while not _pending_queue.is_empty():
		var job: Dictionary = _pending_queue.pop_front()
		var ckey: String = str(job["cache_key"])
		var textures := await _render_photo_set(job)
		if textures.size() == SHOT_DEFS.size():
			_mem_cache[ckey] = textures
			photo_set_ready.emit(ckey, textures)
		_queued_keys.erase(ckey)

	_is_rendering = false

func _render_photo_set(job: Dictionary) -> Array:
	var ckey: String = str(job["cache_key"])
	var model_key: String = str(job["model_key"])
	var paint_idx: int = int(job["paint_idx"])
	var polish: float = float(job["polish"])

	var path: String = Workshop3DScript.BODY_MODEL_PATHS.get(model_key, "")
	if path == "" or not ResourceLoader.exists(path):
		return []

	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = RENDER_SIZE
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)

	var root := Node3D.new()
	vp.add_child(root)

	# Realistic bright daylight sky & outdoor forecourt atmosphere
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.56, 0.88)
	sky_mat.sky_horizon_color = Color(0.76, 0.84, 0.92)
	sky_mat.ground_bottom_color = Color(0.18, 0.20, 0.22)
	sky_mat.ground_horizon_color = Color(0.62, 0.66, 0.70)
	sky_mat.sun_angle_max = 28.0
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)

	# Warm sunlight + cool sky fill
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.95
	sun.light_color = Color(1.0, 0.96, 0.89)
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-42.0, -34.0, 0.0)
	root.add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.65
	fill.light_color = Color(0.74, 0.85, 1.0)
	fill.rotation_degrees = Vector3(-22.0, 142.0, 0.0)
	root.add_child(fill)

	# Asphalt driveway / forecourt ground
	var ground := MeshInstance3D.new()
	var gmesh := PlaneMesh.new()
	gmesh.size = Vector2(36.0, 36.0)
	ground.mesh = gmesh
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.22, 0.23, 0.25)
	gmat.roughness = 0.92
	gmat.metallic = 0.0
	ground.material_override = gmat
	root.add_child(ground)

	# Subtle painted parking bay lines for seller-photo realism
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.84, 0.85, 0.82)
	line_mat.roughness = 0.95
	for side_x in [-1.55, 1.55]:
		var line := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.09, 0.004, 5.8)
		line.mesh = lm
		line.position = Vector3(side_x, 0.002, 0.0)
		line.material_override = line_mat
		root.add_child(line)

	# Back curb / low hedge wall in distance for depth
	var curb := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(26.0, 0.22, 0.35)
	curb.mesh = cm
	curb.position = Vector3(0.0, 0.11, -5.2)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.54, 0.54, 0.52)
	cmat.roughness = 0.95
	curb.material_override = cmat
	root.add_child(curb)

	var hedge := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(26.0, 1.45, 1.2)
	hedge.mesh = hm
	hedge.position = Vector3(0.0, 0.88, -6.2)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.16, 0.26, 0.14)
	hmat.roughness = 0.96
	hedge.material_override = hmat
	root.add_child(hedge)

	# Instantiate the actual 3D vehicle model
	var car_res := load(path) as PackedScene
	var car_inst := car_res.instantiate() as Node3D
	car_inst.position = Workshop3DScript.BODY_MODEL_OFFSETS.get(model_key, Vector3.ZERO)
	root.add_child(car_inst)

	# Apply car's paint color & polish
	var paint_color: Color = Workshop3DScript.PAINT_PALETTE[clampi(paint_idx, 0, Workshop3DScript.PAINT_PALETTE.size() - 1)]
	_apply_paint(car_inst, paint_color, polish)

	# Compute bounding metrics so camera frames both tall Jimny & long Insignia nicely
	var bounds := _compute_aabb(car_inst)
	var center := bounds.get_center()
	var half_w := maxf(0.85, bounds.size.x * 0.5)
	var half_l := maxf(1.80, bounds.size.z * 0.5)
	var height := maxf(1.30, bounds.size.y)
	var span := maxf(half_l, half_w * 1.35)

	var cam := Camera3D.new()
	cam.fov = 38.0
	root.add_child(cam)

	var shots_pos_tgt := [
		# 0: Front 3/4 Hero (front is -Z)
		[Vector3(half_w + span * 1.42, height * 0.78, -(half_l + span * 1.18)), center + Vector3(0.0, -0.06, -0.05)],
		# 1: Rear 3/4
		[Vector3(-(half_w + span * 1.40), height * 0.84, (half_l + span * 1.16)), center + Vector3(0.0, -0.04, 0.05)],
		# 2: Side Profile
		[Vector3(span * 2.55, height * 0.60, 0.0), center + Vector3(0.0, -0.04, 0.0)],
		# 3: Front Grille & Headlights Close-Up
		[Vector3(0.28, height * 0.58, -(half_l + 2.35)), Vector3(0.0, height * 0.44, -half_l * 0.58)],
		# 4: Front Wheel & Arch Close-Up
		[Vector3(half_w + 1.55, 0.52, -half_l * 0.16), Vector3(half_w * 0.78, 0.36, -half_l * 0.56)],
		# 5: Rear Detail & Tailgate
		[Vector3(-0.36, height * 0.64, half_l + 2.40), Vector3(0.0, height * 0.48, half_l * 0.55)],
	]

	var result_textures: Array = []
	for i in range(SHOT_DEFS.size()):
		var pair: Array = shots_pos_tgt[i]
		cam.look_at_from_position(pair[0] as Vector3, pair[1] as Vector3, Vector3.UP)
		# Wait 2 frames for viewport to render cleanly with shadows & AA
		await get_tree().process_frame
		await get_tree().process_frame
		var img := vp.get_texture().get_image()
		if img and not img.is_empty():
			var out_path := "%s/%s_%s.png" % [CACHE_DIR, ckey, str(SHOT_DEFS[i]["id"])]
			img.save_png(ProjectSettings.globalize_path(out_path))
			result_textures.append(ImageTexture.create_from_image(img))

	vp.queue_free()
	return result_textures

func _apply_paint(node: Node, paint_color: Color, polish: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s)
				if mat is StandardMaterial3D and (mat.resource_name == "CarPaint" or mat.resource_name == "mat_0004_body"):
					var dup := mat.duplicate() as StandardMaterial3D
					dup.albedo_color = paint_color
					dup.roughness = lerpf(0.28, 0.10, polish)
					dup.metallic = lerpf(0.48, 0.72, polish)
					dup.clearcoat_enabled = true
					dup.clearcoat = 1.0
					dup.clearcoat_roughness = lerpf(0.14, 0.03, polish)
					mi.set_surface_override_material(s, dup)
	for child in node.get_children():
		_apply_paint(child, paint_color, polish)

func _compute_aabb(node: Node) -> AABB:
	var has_any := false
	var combined := AABB()
	var stack: Array = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh:
				var local_aabb := mi.mesh.get_aabb()
				var global_aabb := mi.global_transform * local_aabb
				if not has_any:
					combined = global_aabb
					has_any = true
				else:
					combined = combined.merge(global_aabb)
		for child in cur.get_children():
			stack.append(child)
	if not has_any:
		return AABB(Vector3(-0.9, 0.0, -2.0), Vector3(1.8, 1.5, 4.0))
	return combined
