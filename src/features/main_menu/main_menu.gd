extends Control

const GARAGE_MODEL_PATH := "res://models/garage_bay.glb"
const BODY_MODEL_PATHS := {
	"coupe": "res://models/coupe.glb",
	"hatchback": "res://models/hatchback.glb",
	"sedan": "res://models/sedan.glb",
	"van": "res://models/van.glb",
}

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

	if ResourceLoader.exists(GARAGE_MODEL_PATH):
		var garage_res := load(GARAGE_MODEL_PATH) as PackedScene
		if garage_res:
			var garage := garage_res.instantiate() as Node3D
			garage.name = "GarageBay"
			world.add_child(garage)
			for i in range(3):
				var deco := garage.find_child("BayStatic_%d" % (i + 1), true, false) as Node3D
				if deco:
					deco.visible = i < Global.garage_capacity and i != 0

	_spawn_showroom_car(world)

	_showroom_camera = Camera3D.new()
	_showroom_camera.name = "ShowroomCamera"
	_showroom_camera.fov = 38.0
	_showroom_camera.near = 0.1
	_showroom_camera.far = 60.0
	world.add_child(_showroom_camera)
	_showroom_camera.position = _showroom_focus + Vector3(3.4, 1.6, 4.5)
	_showroom_camera.look_at(_showroom_focus, Vector3.UP)

func _pick_showroom_body_type() -> String:
	for c in Global.garage_cars:
		if c is Dictionary and not c.is_empty() and c.has("name"):
			return Global._detect_body_type(c)
	return "coupe"

func _spawn_showroom_car(world: Node3D) -> void:
	var body := _pick_showroom_body_type()
	var path: String = BODY_MODEL_PATHS.get(body, BODY_MODEL_PATHS["coupe"])
	if not ResourceLoader.exists(path):
		return
	var car_res := load(path) as PackedScene
	if not car_res:
		return
	_showroom_car_node = car_res.instantiate() as Node3D
	_showroom_car_node.name = "ShowroomCar"
	world.add_child(_showroom_car_node)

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
