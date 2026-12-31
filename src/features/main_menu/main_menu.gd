extends Control

const GARAGE_MODEL_PATH := WorkshopCatalog.GARAGE_MODEL_PATH
const BODY_MODEL_PATHS := WorkshopCatalog.BODY_MODEL_PATHS
const BODY_MODEL_OFFSETS := WorkshopCatalog.BODY_MODEL_OFFSETS
const BAY_X_OFFSETS := [0.0, 4.6, -4.6]
const DIRT_VARIANT_COUNT := WorkshopCatalog.DIRT_VARIANT_COUNT
const DIRT_MASK_SIZE := WorkshopCatalog.DIRT_MASK_SIZE
const LAYER_DEFAULT := WorkshopCatalog.LAYER_DEFAULT
const LAYER_HOOD := WorkshopCatalog.LAYER_HOOD
const LAYER_EXTERIOR_BODY := WorkshopCatalog.LAYER_EXTERIOR_BODY

@onready var showroom_viewport: SubViewport = $ShowroomContainer/ShowroomViewport
@onready var gradient_scrim: TextureRect = $GradientScrim
@onready var vignette_scrim: TextureRect = $VignetteScrim
@onready var left_column: VBoxContainer = $MenuMargin/RootVBox/CenterHBox/LeftColumn

@onready var profile_card: PanelContainer = $MenuMargin/RootVBox/CenterHBox/LeftColumn/ProfileCard
@onready var profile_badge: Label = $MenuMargin/RootVBox/CenterHBox/LeftColumn/ProfileCard/ProfileMargin/ProfileVBox/ProfileHeaderRow/ProfileBadge
@onready var day_label: Label = $MenuMargin/RootVBox/CenterHBox/LeftColumn/ProfileCard/ProfileMargin/ProfileVBox/ProfileHeaderRow/DayLabel
@onready var money_label: Label = $MenuMargin/RootVBox/CenterHBox/LeftColumn/ProfileCard/ProfileMargin/ProfileVBox/MoneyLabel
@onready var status_label: Label = $MenuMargin/RootVBox/CenterHBox/LeftColumn/ProfileCard/ProfileMargin/ProfileVBox/StatusLabel
@onready var meta_row: HBoxContainer = $MenuMargin/RootVBox/CenterHBox/LeftColumn/ProfileCard/ProfileMargin/ProfileVBox/MetaRow
@onready var rep_label: Label = $MenuMargin/RootVBox/CenterHBox/LeftColumn/ProfileCard/ProfileMargin/ProfileVBox/MetaRow/RepLabel
@onready var sold_label: Label = $MenuMargin/RootVBox/CenterHBox/LeftColumn/ProfileCard/ProfileMargin/ProfileVBox/MetaRow/SoldLabel
@onready var trend_label: Label = $MenuMargin/RootVBox/CenterHBox/LeftColumn/ProfileCard/ProfileMargin/ProfileVBox/TrendLabel

@onready var primary_button: Button = $MenuMargin/RootVBox/CenterHBox/LeftColumn/ButtonsVBox/PrimaryButton
@onready var new_game_button: Button = $MenuMargin/RootVBox/CenterHBox/LeftColumn/ButtonsVBox/NewGameButton
@onready var save_button: Button = $MenuMargin/RootVBox/CenterHBox/LeftColumn/ButtonsVBox/SecondaryRow/SaveButton
@onready var debug_button: Button = $MenuMargin/RootVBox/CenterHBox/LeftColumn/ButtonsVBox/SecondaryRow/DebugButton
@onready var exit_button: Button = $MenuMargin/RootVBox/CenterHBox/LeftColumn/ButtonsVBox/ExitButton
@onready var sfx_toggle_button: Button = $MenuMargin/RootVBox/FooterRow/SfxToggleButton

@onready var confirm_backdrop: ColorRect = $ConfirmBackdrop
@onready var confirm_modal: PanelContainer = $ConfirmBackdrop/ConfirmCenter/ConfirmModal
@onready var confirm_yes_button: Button = $ConfirmBackdrop/ConfirmCenter/ConfirmModal/ModalMargin/VBoxContainer/HBoxContainer/ConfirmYesButton
@onready var confirm_no_button: Button = $ConfirmBackdrop/ConfirmCenter/ConfirmModal/ModalMargin/VBoxContainer/HBoxContainer/ConfirmNoButton

var _showroom_camera: Camera3D = null
var _showroom_car_node: Node3D = null
var _showroom_time: float = 0.0
var _showroom_focus := Vector3(-1.15, 0.85, 0.0)
var _modal_tween: Tween = null

func _ready() -> void:
	Global.debug_mode = false
	confirm_backdrop.visible = false

	# Load existing save into memory if present so profile card & showroom car match
	if Global.has_save():
		Global.load_game()

	_apply_scrim_gradients()
	_apply_menu_styles()
	_connect_signals()
	_setup_showroom()
	refresh_ui()

	# Subtle entrance animation for the left menu column
	left_column.modulate.a = 0.0
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(left_column, "modulate:a", 1.0, 0.45)

	primary_button.grab_focus()

func _process(delta: float) -> void:
	if not is_instance_valid(_showroom_camera):
		return
	_showroom_time += delta
	# Gentle showroom camera drift framing the car on the right side of the viewport
	var yaw := deg_to_rad(36.0) + sin(_showroom_time * 0.22) * deg_to_rad(14.0)
	var pitch := deg_to_rad(16.0) + sin(_showroom_time * 0.14) * deg_to_rad(2.2)
	var dist := 5.75 + sin(_showroom_time * 0.17) * 0.25
	var offset := Vector3(
		sin(yaw) * cos(pitch),
		sin(pitch),
		cos(yaw) * cos(pitch)
	) * dist
	_showroom_camera.position = _showroom_focus + offset
	_showroom_camera.look_at(_showroom_focus, Vector3.UP)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and confirm_backdrop.visible:
		_close_confirm_modal()
		get_viewport().set_input_as_handled()

func _connect_signals() -> void:
	primary_button.pressed.connect(_on_primary_pressed)
	new_game_button.pressed.connect(_on_new_game_pressed)
	save_button.pressed.connect(_on_save_pressed)
	debug_button.pressed.connect(_on_debug_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	sfx_toggle_button.pressed.connect(_on_toggle_sfx)

	confirm_yes_button.pressed.connect(_on_confirm_new_game)
	confirm_no_button.pressed.connect(_close_confirm_modal)
	confirm_backdrop.gui_input.connect(_on_backdrop_gui_input)

func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_close_confirm_modal()

func _apply_scrim_gradients() -> void:
	# Left-to-right readability scrim over the 3D garage
	var lr_grad := Gradient.new()
	lr_grad.offsets = PackedFloat32Array([0.0, 0.34, 0.62, 1.0])
	lr_grad.colors = PackedColorArray([
		Color(0.04, 0.055, 0.08, 0.96),
		Color(0.045, 0.06, 0.09, 0.84),
		Color(0.045, 0.06, 0.09, 0.34),
		Color(0.03, 0.04, 0.06, 0.16),
	])
	var lr_tex := GradientTexture2D.new()
	lr_tex.gradient = lr_grad
	lr_tex.width = 512
	lr_tex.height = 4
	lr_tex.fill = GradientTexture2D.FILL_LINEAR
	lr_tex.fill_from = Vector2(0.0, 0.5)
	lr_tex.fill_to = Vector2(1.0, 0.5)
	gradient_scrim.texture = lr_tex

	# Subtle top/bottom vignette to frame the title and footer
	var tb_grad := Gradient.new()
	tb_grad.offsets = PackedFloat32Array([0.0, 0.18, 0.82, 1.0])
	tb_grad.colors = PackedColorArray([
		Color(0.02, 0.03, 0.05, 0.45),
		Color(0.02, 0.03, 0.05, 0.0),
		Color(0.02, 0.03, 0.05, 0.0),
		Color(0.02, 0.03, 0.05, 0.58),
	])
	var tb_tex := GradientTexture2D.new()
	tb_tex.gradient = tb_grad
	tb_tex.width = 4
	tb_tex.height = 256
	tb_tex.fill = GradientTexture2D.FILL_LINEAR
	tb_tex.fill_from = Vector2(0.5, 0.0)
	tb_tex.fill_to = Vector2(0.5, 1.0)
	vignette_scrim.texture = tb_tex

func _make_button_style(bg: Color, border: Color, border_w: int = 1, radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

func _apply_button_palette(btn: Button, normal_bg: Color, normal_border: Color, hover_bg: Color, hover_border: Color, pressed_bg: Color, font_col: Color = Color(0.95, 0.97, 0.99)) -> void:
	btn.add_theme_stylebox_override("normal", _make_button_style(normal_bg, normal_border))
	btn.add_theme_stylebox_override("hover", _make_button_style(hover_bg, hover_border))
	btn.add_theme_stylebox_override("focus", _make_button_style(hover_bg, hover_border, 2))
	btn.add_theme_stylebox_override("pressed", _make_button_style(pressed_bg, hover_border))
	btn.add_theme_stylebox_override("disabled", _make_button_style(Color(0.09, 0.11, 0.15, 0.48), Color(0.20, 0.24, 0.30, 0.35)))
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.50, 0.58, 0.65))

func _apply_menu_styles() -> void:
	# Profile card
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.075, 0.098, 0.137, 0.86)
	card_style.border_color = Color("#2E3D52")
	card_style.set_border_width_all(1)
	card_style.border_width_left = 3
	card_style.set_corner_radius_all(10)
	profile_card.add_theme_stylebox_override("panel", card_style)

	# Modal card
	var modal_style := StyleBoxFlat.new()
	modal_style.bg_color = Color(0.08, 0.10, 0.135, 0.98)
	modal_style.border_color = Color("#3E5068")
	modal_style.set_border_width_all(1)
	modal_style.set_corner_radius_all(12)
	modal_style.shadow_color = Color(0, 0, 0, 0.55)
	modal_style.shadow_size = 24
	confirm_modal.add_theme_stylebox_override("panel", modal_style)

	# Primary hero CTA (workshop blue)
	_apply_button_palette(
		primary_button,
		Color("#256DA1"), Color("#4EA8DE"),
		Color("#2E82BE"), Color("#7CC4F0"),
		Color("#1C547D"), Color(0.98, 0.99, 1.0)
	)
	# Secondary buttons
	_apply_button_palette(
		new_game_button,
		Color("#1D2633"), Color("#3B4D64"),
		Color("#273446"), Color("#5B789E"),
		Color("#151C26")
	)
	_apply_button_palette(
		save_button,
		Color("#1A222E"), Color("#324154"),
		Color("#243040"), Color("#4F6A8C"),
		Color("#131922"), Color(0.84, 0.88, 0.93)
	)
	# Debug pill (amber tint)
	_apply_button_palette(
		debug_button,
		Color(0.18, 0.15, 0.08, 0.9), Color(0.62, 0.48, 0.18, 0.85),
		Color(0.26, 0.21, 0.10, 0.95), Color(0.95, 0.76, 0.31, 1.0),
		Color(0.14, 0.11, 0.06, 0.95), Color(1.0, 0.84, 0.40)
	)
	# Exit (subtle muted button)
	_apply_button_palette(
		exit_button,
		Color(0.09, 0.11, 0.15, 0.55), Color(0.22, 0.27, 0.35, 0.55),
		Color(0.26, 0.12, 0.13, 0.80), Color(0.75, 0.32, 0.32, 0.85),
		Color(0.19, 0.08, 0.09, 0.90), Color(0.72, 0.76, 0.82)
	)
	# SFX footer toggle
	_apply_button_palette(
		sfx_toggle_button,
		Color(0.09, 0.11, 0.15, 0.72), Color(0.26, 0.33, 0.42, 0.75),
		Color(0.16, 0.21, 0.28, 0.90), Color(0.45, 0.60, 0.78, 0.90),
		Color(0.07, 0.09, 0.12, 0.92), Color(0.82, 0.86, 0.92)
	)
	# Confirm modal buttons
	_apply_button_palette(
		confirm_no_button,
		Color("#1D2633"), Color("#3B4D64"),
		Color("#283547"), Color("#5B789E"),
		Color("#151C26")
	)
	_apply_button_palette(
		confirm_yes_button,
		Color("#8E2C2C"), Color("#C94A4A"),
		Color("#B03838"), Color("#E66767"),
		Color("#6E2020"), Color.WHITE
	)

func _setup_showroom() -> void:
	if not is_instance_valid(showroom_viewport):
		return
	for child in showroom_viewport.get_children():
		child.queue_free()

	var world := Node3D.new()
	world.name = "ShowroomWorld"
	showroom_viewport.add_child(world)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0D1117")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.68, 0.75, 0.86)
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.32
	env.glow_bloom = 0.10
	env.fog_enabled = true
	env.fog_light_color = Color("#0D1117")
	env.fog_density = 0.032

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	world.add_child(world_env)

	# Dramatic workshop lighting: warm key + cool overhead + subtle amber rim
	var key_light := DirectionalLight3D.new()
	key_light.shadow_enabled = true
	key_light.light_energy = 1.25
	key_light.light_color = Color(1.0, 0.96, 0.90)
	key_light.rotation_degrees = Vector3(-42.0, 32.0, 0.0)
	world.add_child(key_light)

	for pos in [Vector3(-1.2, 4.1, 0.2), Vector3(1.5, 4.1, -0.3)]:
		var shop_light := OmniLight3D.new()
		shop_light.position = pos
		shop_light.omni_range = 13.0
		shop_light.light_energy = 2.1
		shop_light.light_color = Color(0.88, 0.94, 1.0)
		world.add_child(shop_light)

	var rim_light := OmniLight3D.new()
	rim_light.position = Vector3(-3.2, 2.2, -3.5)
	rim_light.omni_range = 12.0
	rim_light.light_energy = 1.65
	rim_light.light_color = Color(1.0, 0.78, 0.45)
	world.add_child(rim_light)

	var showroom_bay := _pick_showroom_bay_index()
	var showroom_car: Dictionary = Global.garage_cars[showroom_bay] if showroom_bay >= 0 and showroom_bay < Global.garage_cars.size() and Global.garage_cars[showroom_bay] is Dictionary else {}
	var active_bay := showroom_bay if showroom_bay >= 0 else 0

	if ResourceLoader.exists(GARAGE_MODEL_PATH):
		var garage_res := load(GARAGE_MODEL_PATH) as PackedScene
		if garage_res:
			var garage := garage_res.instantiate() as Node3D
			garage.name = "GarageBay"
			world.add_child(garage)
			WorkshopMeshUtils.set_layers_recursive(garage, LAYER_DEFAULT)
			var bx: float = BAY_X_OFFSETS[clampi(active_bay, 0, BAY_X_OFFSETS.size() - 1)]
			garage.position.x = -bx
			for node_name in ["TwoPostLift", "BayCenterPad", "BayLine_Back", "BayLine_Front", "BayLine_Left", "BayLine_Right"]:
				var n := garage.find_child(node_name, true, false) as Node3D
				if n:
					n.position.x += bx
			for i in range(BAY_X_OFFSETS.size()):
				var deco := garage.find_child("BayStatic_%d" % (i + 1), true, false) as Node3D
				if deco:
					deco.visible = i < Global.garage_capacity and i != active_bay
			_spawn_other_bay_cars(garage, active_bay)

	_spawn_showroom_car(world, showroom_car)

	_showroom_camera = Camera3D.new()
	_showroom_camera.name = "ShowroomCamera"
	_showroom_camera.fov = 38.0
	_showroom_camera.near = 0.1
	_showroom_camera.far = 60.0
	world.add_child(_showroom_camera)
	_showroom_camera.position = _showroom_focus + Vector3(3.4, 1.6, 4.5)
	_showroom_camera.look_at(_showroom_focus, Vector3.UP)

func _pick_showroom_bay_index() -> int:
	var active_idx := clampi(Global.active_bay_index, 0, maxi(0, Global.garage_cars.size() - 1))
	if active_idx < Global.garage_cars.size():
		var active_car = Global.garage_cars[active_idx]
		if active_car is Dictionary and not active_car.is_empty() and active_car.has("name"):
			return active_idx
	for i in range(Global.garage_cars.size()):
		var c = Global.garage_cars[i]
		if c is Dictionary and not c.is_empty() and c.has("name"):
			return i
	return -1

func _apply_car_appearance(car_node: Node3D, car: Dictionary, body_type: String, include_dirt: bool) -> void:
	WorkshopMeshUtils.set_layers_recursive(car_node, LAYER_DEFAULT)
	if car.is_empty():
		return

	var palette := WorkshopCatalog.PAINT_PALETTE
	var fallback_idx := absi(str(car.get("id", "0")).hash()) % palette.size()
	var color_idx := clampi(int(car.get("paint_color_idx", fallback_idx)), 0, palette.size() - 1)
	var polish := clampf(float(car.get("paint_polish", 0.40)), 0.0, 1.0)
	WorkshopMeshUtils.apply_paint_recursive(car_node, palette[color_idx], polish)

	var wheel_style := str(car.get("wheel_style", "stock"))
	if not WorkshopCatalog.WHEEL_STYLES.has(wheel_style):
		wheel_style = "stock"
	WorkshopMeshUtils.apply_wheel_style_recursive(car_node, WorkshopCatalog.WHEEL_STYLES[wheel_style])

	if include_dirt:
		var dirt_spots = car.get("dirt_spots", [])
		if dirt_spots is Array and not dirt_spots.is_empty():
			_apply_dirt_decals_to_car(car_node, body_type, dirt_spots)

func _spawn_other_bay_cars(garage: Node3D, active_bay: int) -> void:
	var other_root := Node3D.new()
	other_root.name = "OtherBayCars"
	garage.add_child(other_root)

	var max_bays := mini(Global.garage_capacity, BAY_X_OFFSETS.size())
	for i in range(max_bays):
		if i == active_bay or i >= Global.garage_cars.size():
			continue
		var car = Global.garage_cars[i]
		if not (car is Dictionary) or car.is_empty() or not car.has("name"):
			continue

		var bx: float = BAY_X_OFFSETS[i]
		var bay_light := OmniLight3D.new()
		bay_light.position = Vector3(bx, 3.85, 0.0)
		bay_light.omni_range = 10.0
		bay_light.light_energy = 1.25
		bay_light.light_color = Color(0.95, 0.97, 1.0)
		other_root.add_child(bay_light)

		var body_type := WorkshopCatalog.detect_model_key(car)
		var path: String = BODY_MODEL_PATHS.get(body_type, BODY_MODEL_PATHS["hatchback"])
		if not ResourceLoader.exists(path):
			continue
		var car_res := load(path) as PackedScene
		if not car_res:
			continue
		var parked := car_res.instantiate() as Node3D
		parked.name = "ParkedCar_Bay%d" % (i + 1)
		parked.position = Vector3(bx, 0.0, 0.0) + BODY_MODEL_OFFSETS.get(body_type, Vector3.ZERO)
		other_root.add_child(parked)
		_apply_car_appearance(parked, car, body_type, false)

func _spawn_showroom_car(world: Node3D, car: Dictionary) -> void:
	var body := WorkshopCatalog.detect_model_key(car) if not car.is_empty() else "coupe"
	var path: String = BODY_MODEL_PATHS.get(body, BODY_MODEL_PATHS["coupe"])
	if not ResourceLoader.exists(path):
		return
	var car_res := load(path) as PackedScene
	if not car_res:
		return
	_showroom_car_node = car_res.instantiate() as Node3D
	_showroom_car_node.name = "ShowroomCar"
	_showroom_car_node.position = BODY_MODEL_OFFSETS.get(body, Vector3.ZERO)
	world.add_child(_showroom_car_node)
	_apply_car_appearance(_showroom_car_node, car, body, true)

func _load_showroom_dirt_variants() -> Array:
	var variants: Array = []
	for i in range(DIRT_VARIANT_COUNT):
		var alb_path := "res://textures/dirt/dirt_%d_albedo.png" % i
		var nrm_path := "res://textures/dirt/dirt_%d_normal.png" % i
		var orm_path := "res://textures/dirt/dirt_%d_orm.png" % i
		if not ResourceLoader.exists(alb_path):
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
		for p in range(pixel_count):
			base_alpha[p] = float(base_bytes[p * 4 + 3]) / 255.0
		variants.append({
			"base_bytes": base_bytes,
			"base_alpha": base_alpha,
			"tex_normal": nrm_tex,
			"tex_orm": orm_tex,
		})
	return variants

func _apply_dirt_decals_to_car(car_node: Node3D, body_type: String, dirt_spots: Array) -> void:
	var variants := _load_showroom_dirt_variants()
	if variants.is_empty():
		return

	var hood_mi := WorkshopMeshUtils.find_mesh_by_name(car_node, "CarHood")
	var body_mi := WorkshopMeshUtils.find_body_mesh(car_node)
	var glass_mi := WorkshopMeshUtils.find_mesh_by_name(car_node, "CarGlass")
	if not is_instance_valid(glass_mi):
		glass_mi = WorkshopMeshUtils.find_mesh_by_name(car_node, "glass_001")
	var trim_meshes: Array = []
	WorkshopMeshUtils.collect_exterior_trim_meshes(car_node, trim_meshes)

	if is_instance_valid(hood_mi):
		hood_mi.layers = LAYER_DEFAULT | LAYER_HOOD
	if is_instance_valid(body_mi):
		body_mi.layers = LAYER_DEFAULT | LAYER_EXTERIOR_BODY
	if is_instance_valid(glass_mi):
		glass_mi.layers = LAYER_DEFAULT | LAYER_EXTERIOR_BODY
	for tm in trim_meshes:
		(tm as MeshInstance3D).layers = LAYER_DEFAULT | LAYER_EXTERIOR_BODY

	var hood_tris: Array = []
	var hood_aabb := AABB()
	var hood_rest_to_car := Transform3D.IDENTITY
	if is_instance_valid(hood_mi) and hood_mi.mesh:
		hood_rest_to_car = WorkshopMeshUtils.get_transform_relative_to(hood_mi, car_node)
		var hood_data := WorkshopMeshUtils.extract_surface_triangles(hood_mi, 0, Transform3D.IDENTITY, 0.25)
		hood_tris = hood_data["tris"]
		hood_aabb = hood_data["aabb"]

	var body_tris: Array = []
	var body_aabb := AABB()
	var has_body_aabb := false
	if is_instance_valid(body_mi) and body_mi.mesh:
		var body_xform := WorkshopMeshUtils.get_transform_relative_to(body_mi, car_node)
		for s in range(body_mi.mesh.get_surface_count()):
			var bdata := WorkshopMeshUtils.extract_surface_triangles(body_mi, s, body_xform, -2.0)
			body_tris.append_array(bdata["tris"])
			if bdata["has_aabb"]:
				body_aabb = bdata["aabb"] if not has_body_aabb else body_aabb.merge(bdata["aabb"])
				has_body_aabb = true
	for tm in trim_meshes:
		var tmi := tm as MeshInstance3D
		if tmi.mesh:
			var t_xform := WorkshopMeshUtils.get_transform_relative_to(tmi, car_node)
			for s in range(tmi.mesh.get_surface_count()):
				var tdata := WorkshopMeshUtils.extract_surface_triangles(tmi, s, t_xform, -2.0)
				body_tris.append_array(tdata["tris"])
				if tdata["has_aabb"]:
					body_aabb = tdata["aabb"] if not has_body_aabb else body_aabb.merge(tdata["aabb"])
					has_body_aabb = true

	var placed_positions: Array = []
	var zone_cycle := ["hood", "left_side", "right_side", "roof", "rear", "left_side", "right_side", "hood", "roof", "rear"]
	var hood_rear_z := body_aabb.position.z + 1.15
	if is_instance_valid(hood_mi) and hood_aabb.size.length() > 0.05:
		hood_rear_z = (hood_rest_to_car * Vector3(0.0, 0.0, hood_aabb.end.z)).z

	for i in range(dirt_spots.size()):
		var spot = dirt_spots[i]
		if not (spot is Dictionary):
			continue
		var health := clampf(float(spot.get("health", 0.0)), 0.0, 1.0)
		if health <= 0.0:
			continue

		var zone := str(spot.get("zone", ""))
		if not (zone in ["hood", "left_side", "right_side", "roof", "rear"]):
			zone = zone_cycle[i % zone_cycle.size()]
		var sx := clampf(float(spot.get("x", 0.5)), 0.1, 0.9)
		var sy := clampf(float(spot.get("y", 0.5)), 0.1, 0.9)
		var u := clampf((sx - 0.15) / 0.70, 0.05, 0.95)
		var v := clampf((sy - 0.15) / 0.70, 0.05, 0.95)

		var hit := _find_showroom_decal_hit(zone, u, v, hood_mi, hood_tris, hood_aabb, hood_rest_to_car, body_tris, body_aabb, hood_rear_z, placed_positions, 0.32)
		if hit.is_empty():
			hit = _find_showroom_decal_hit("roof" if zone != "roof" else "hood", u, v, hood_mi, hood_tris, hood_aabb, hood_rest_to_car, body_tris, body_aabb, hood_rear_z, placed_positions, 0.15)
		if hit.is_empty():
			continue

		var panel: String = hit["panel"]
		var hit_pos: Vector3 = hit["pos"]
		var hit_n: Vector3 = hit["normal"]
		placed_positions.append(hit["pos_car"])

		var var_idx := int(spot.get("variant", -1))
		if var_idx < 0 or var_idx >= variants.size():
			var h := absi(int(round(sx * 997.0 + sy * 613.0)) + i * 17)
			var pool := WorkshopCatalog.DIRT_SIDE_VARIANTS if zone in ["left_side", "right_side", "rear"] else WorkshopCatalog.DIRT_TOP_VARIANTS
			var_idx = pool[h % pool.size()] % variants.size()

		var vdata: Dictionary = variants[var_idx]
		var work_bytes: PackedByteArray = (vdata["base_bytes"] as PackedByteArray).duplicate()
		if health < 0.99:
			var base_alpha: PackedFloat32Array = vdata["base_alpha"]
			for p in range(base_alpha.size()):
				work_bytes[p * 4 + 3] = clampi(int(round(base_alpha[p] * health * 255.0)), 0, 255)
		var work_img := Image.create_from_data(DIRT_MASK_SIZE, DIRT_MASK_SIZE, false, Image.FORMAT_RGBA8, work_bytes)
		var work_tex := ImageTexture.create_from_image(work_img)

		var decal := Decal.new()
		decal.name = "DirtDecal_%d_%s" % [i, zone]
		decal.texture_albedo = work_tex
		if vdata["tex_normal"]:
			decal.texture_normal = vdata["tex_normal"]
		if vdata["tex_orm"]:
			decal.texture_orm = vdata["tex_orm"]
		var style_info: Dictionary = WorkshopCatalog.DIRT_STYLES[var_idx] if var_idx >= 0 and var_idx < WorkshopCatalog.DIRT_STYLES.size() else {"scale": 1.0, "mix": 0.92, "align": "free"}
		decal.albedo_mix = float(style_info.get("mix", 0.92))
		decal.upper_fade = 0.25
		decal.lower_fade = 0.25
		decal.normal_fade = 0.55

		var size_scale := float(style_info.get("scale", 1.0))
		if body_type == "van":
			size_scale *= 1.15 if zone in ["left_side", "right_side", "rear"] else 0.92
		elif body_type == "coupe" and panel == "hood":
			size_scale *= 0.88
		var w := lerpf(0.54, 0.78, fmod(absf(sx * 3.7 + float(i) * 0.41), 1.0)) * size_scale
		var l := lerpf(0.50, 0.74, fmod(absf(sy * 2.9 + float(i) * 0.63), 1.0)) * size_scale
		var depth := 0.14 if panel == "hood" else 0.18
		decal.size = Vector3(w, depth, l)

		var align_mode := str(style_info.get("align", "free"))
		var preferred_fwd := Vector3.FORWARD
		if align_mode == "vertical" and absf(hit_n.y) < 0.65:
			preferred_fwd = Vector3.UP
		elif absf(hit_n.x) > 0.5:
			preferred_fwd = Vector3.BACK if hit_n.x < 0.0 else Vector3.FORWARD
		var decal_basis := WorkshopMeshUtils.build_aligned_basis(hit_n, preferred_fwd)
		var spin := fmod(float(i) * 1.15 + sx * 2.4, TAU)
		if align_mode == "vertical" and absf(hit_n.y) < 0.65:
			spin = lerpf(-0.08, 0.08, fmod(float(i) * 0.37 + sy, 1.0))
		elif align_mode == "horizontal" or absf(hit_n.x) > 0.5:
			spin = lerpf(-0.22, 0.22, fmod(float(i) * 0.37 + sy, 1.0))
		decal_basis = decal_basis * Basis(Vector3.UP, spin)

		decal.position = hit_pos + hit_n * 0.012
		decal.basis = decal_basis
		if panel == "hood" and is_instance_valid(hood_mi):
			decal.cull_mask = LAYER_HOOD
			hood_mi.add_child(decal)
		else:
			decal.cull_mask = LAYER_EXTERIOR_BODY
			car_node.add_child(decal)

func _find_showroom_decal_hit(zone: String, u: float, v: float, hood_mi: MeshInstance3D, hood_tris: Array, hood_aabb: AABB, hood_rest_to_car: Transform3D, body_tris: Array, body_aabb: AABB, hood_rear_z: float, placed_positions: Array, min_spacing: float) -> Dictionary:
	var md2 := min_spacing * min_spacing
	if zone == "hood":
		if hood_tris.is_empty() or not is_instance_valid(hood_mi):
			return {}
		var pad_x := minf(0.18, hood_aabb.size.x * 0.22)
		var pad_z := minf(0.18, hood_aabb.size.z * 0.24)
		var offsets := [Vector2.ZERO, Vector2(0.18, 0.0), Vector2(-0.18, 0.0), Vector2(0.0, 0.14), Vector2(0.0, -0.14), Vector2(0.16, 0.12)]
		var best_fallback := {}
		for off in offsets:
			var px := clampf(lerpf(hood_aabb.position.x + pad_x, hood_aabb.end.x - pad_x, u) + off.x, hood_aabb.position.x + pad_x * 0.5, hood_aabb.end.x - pad_x * 0.5)
			var pz := clampf(lerpf(hood_aabb.position.z + pad_z, hood_aabb.end.z - pad_z, v) + off.y, hood_aabb.position.z + pad_z * 0.5, hood_aabb.end.z - pad_z * 0.5)
			var hit := WorkshopMeshUtils.raycast_triangles(hood_tris, Vector3(px, hood_aabb.end.y + 1.0, pz), Vector3.DOWN, 0.35)
			if hit.is_empty():
				continue
			var pos_car := hood_rest_to_car * (hit["pos"] as Vector3)
			var clear := true
			for p in placed_positions:
				if pos_car.distance_squared_to(p as Vector3) < md2:
					clear = false
					break
			if clear:
				return {"pos": hit["pos"], "normal": hit["normal"], "pos_car": pos_car, "panel": "hood"}
			if best_fallback.is_empty():
				best_fallback = {"pos": hit["pos"], "normal": hit["normal"], "pos_car": pos_car, "panel": "hood"}
		return best_fallback

	if body_tris.is_empty():
		return {}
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
		var hit := WorkshopMeshUtils.raycast_triangles(body_tris, orig, dir, 0.45)
		if hit.is_empty():
			continue
		var pos: Vector3 = hit["pos"]
		var clear := true
		for p in placed_positions:
			if pos.distance_squared_to(p as Vector3) < md2:
				clear = false
				break
		if clear:
			return {"pos": pos, "normal": hit["normal"], "pos_car": pos, "panel": "body"}
		if best_fallback.is_empty():
			best_fallback = {"pos": pos, "normal": hit["normal"], "pos_car": pos, "panel": "body"}
	return best_fallback

func _format_money(amount: float) -> String:
	var n := int(round(amount))
	var neg := n < 0
	var s := str(abs(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return ("-£" if neg else "£") + out

func refresh_ui() -> void:
	var has_save: bool = Global.has_save()
	new_game_button.visible = has_save
	save_button.disabled = not has_save

	if has_save:
		primary_button.text = "Continue Career"
		profile_badge.text = "ACTIVE CAREER"
		day_label.visible = true
		day_label.text = "DAY %d" % Global.current_day
		money_label.visible = true
		money_label.text = _format_money(Global.player_money)
		meta_row.visible = true
		rep_label.text = "★ %.1f Rep" % Global.trader_reputation
		sold_label.text = "Sold: %d" % Global.past_projects.size()

		var trend: Dictionary = Global.get_active_trend()
		if not trend.is_empty():
			trend_label.visible = true
			trend_label.text = "%s (%s)" % [str(trend.get("name", "Market")), str(trend.get("desc", ""))]
		else:
			trend_label.visible = false

		var occupied: int = Global.get_occupied_bay_count()
		if occupied == 0:
			status_label.text = "Garage empty — check the marketplace for your next flip."
		elif occupied == 1:
			var car_name := "1 Vehicle in Garage"
			for c in Global.garage_cars:
				if c is Dictionary and not c.is_empty() and c.has("name"):
					car_name = str(c["name"])
					break
			status_label.text = "In Bay: " + car_name
		else:
			status_label.text = "Garage: %d/%d bays occupied" % [occupied, Global.garage_capacity]
	else:
		primary_button.text = "Start Career"
		profile_badge.text = "NEW CAREER"
		day_label.visible = false
		money_label.visible = true
		money_label.text = "£5,000 Starting Budget"
		status_label.text = "No saved career found yet. Start fresh to claim your first workshop bay."
		meta_row.visible = false
		trend_label.visible = false

	sfx_toggle_button.text = "🔇 SFX: OFF" if Global.mute_sfx else "🔊 SFX: ON"

func _open_confirm_modal() -> void:
	confirm_backdrop.visible = true
	confirm_backdrop.modulate.a = 0.0
	confirm_modal.scale = Vector2(0.95, 0.95)
	confirm_modal.pivot_offset = confirm_modal.size * 0.5
	if _modal_tween:
		_modal_tween.kill()
	_modal_tween = create_tween()
	_modal_tween.set_parallel(true)
	_modal_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_modal_tween.tween_property(confirm_backdrop, "modulate:a", 1.0, 0.18)
	_modal_tween.tween_property(confirm_modal, "scale", Vector2.ONE, 0.20)
	confirm_no_button.grab_focus()

func _close_confirm_modal() -> void:
	Global.play_sound("plug_clip", 0.04, 0.9)
	if _modal_tween:
		_modal_tween.kill()
	confirm_backdrop.visible = false
	new_game_button.grab_focus()

func _on_primary_pressed() -> void:
	Global.play_sound("plug_clip")
	if Global.has_save():
		if Global.load_game():
			status_label.text = "Entering workshop..."
			Global.launch_gameplay()
		else:
			status_label.text = "Could not load save file."
			refresh_ui()
	else:
		Global.new_game()
		Global.launch_gameplay()

func _on_new_game_pressed() -> void:
	Global.play_sound("plug_clip")
	_open_confirm_modal()

func _on_confirm_new_game() -> void:
	Global.play_sound("chime", 0.03, 1.0)
	confirm_backdrop.visible = false
	Global.new_game()
	Global.launch_gameplay()

func _on_save_pressed() -> void:
	if Global.save_game():
		Global.play_sound("chime")
		Global.show_save_popup()
		refresh_ui()
		status_label.text = "Game saved! (%s)" % _format_money(Global.player_money)
	else:
		Global.play_sound("error")
		status_label.text = "Failed to save game."

func _on_debug_pressed() -> void:
	Global.play_sound("plug_clip")
	Global.enter_debug_mode()

func _on_toggle_sfx() -> void:
	Global.mute_sfx = not Global.mute_sfx
	if not Global.mute_sfx:
		Global.play_sound("plug_clip")
	if Global.has_save():
		Global.save_game()
	refresh_ui()

func _on_exit_pressed() -> void:
	get_tree().quit()
