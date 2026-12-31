extends PanelContainer

signal fill_started(fluid_name)
signal fill_stopped(fluid_name)
signal drain_started(fluid_name)
signal drain_stopped(fluid_name)
signal service_requested(fluid_name)

var fluid_name: String = ""
var service_btn: Button = null

@onready var name_label = $Margin/VBox/NameLabel
@onready var cleanliness_label = $Margin/VBox/HBoxTop/CleanlinessLabel
@onready var progress_bar = $Margin/VBox/ProgressBar
@onready var fill_btn = $Margin/VBox/HBoxBottom/FillButton
@onready var drain_btn = $Margin/VBox/HBoxBottom/DrainButton

func setup(f_name: String, display_name: String):
	fluid_name = f_name
	name_label.text = display_name

	fill_btn.visible = false
	drain_btn.visible = false
	fill_btn.button_down.connect(_on_fill_down)
	fill_btn.button_up.connect(_on_fill_up)
	drain_btn.button_down.connect(_on_drain_down)
	drain_btn.button_up.connect(_on_drain_up)

	if not is_instance_valid(service_btn):
		service_btn = Button.new()
		service_btn.text = "🔧 Service Fluid"
		service_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		service_btn.pressed.connect(func(): service_requested.emit(fluid_name))
		$Margin/VBox/HBoxBottom.add_child(service_btn)

func _on_fill_down():
	fill_started.emit(fluid_name)

func _on_fill_up():
	fill_stopped.emit(fluid_name)

func _on_drain_down():
	drain_started.emit(fluid_name)

func _on_drain_up():
	drain_stopped.emit(fluid_name)

func update_visuals(data: Dictionary):
	var level = data["level"]
	var cleanliness = data["cleanliness"]

	progress_bar.value = level * 100.0

	if cleanliness < 0.5:
		cleanliness_label.text = "DIRTY"
		cleanliness_label.add_theme_color_override("font_color", Color.RED)
	elif cleanliness < 0.8:
		cleanliness_label.text = "DEGRADED"
		cleanliness_label.add_theme_color_override("font_color", Color.YELLOW)
	else:
		cleanliness_label.text = "CLEAN"
		cleanliness_label.add_theme_color_override("font_color", Color.GREEN)

	if level > 1.1:
		progress_bar.modulate = Color.RED
	elif level >= 0.9:
		progress_bar.modulate = Color.GREEN
	else:
		progress_bar.modulate = Color.WHITE
