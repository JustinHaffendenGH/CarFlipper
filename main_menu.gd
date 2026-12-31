extends Control

@onready var status_label: Label = $CenterContainer/VBoxContainer/StatusLabel
@onready var start_button: Button = $CenterContainer/VBoxContainer/ButtonsVBox/StartButton
@onready var load_button: Button = $CenterContainer/VBoxContainer/ButtonsVBox/LoadButton
@onready var save_button: Button = $CenterContainer/VBoxContainer/ButtonsVBox/SaveButton
@onready var debug_button: Button = $CenterContainer/VBoxContainer/ButtonsVBox/DebugButton
@onready var exit_button: Button = $CenterContainer/VBoxContainer/ButtonsVBox/ExitButton

@onready var confirm_modal: PanelContainer = $ConfirmModal
@onready var confirm_yes_button: Button = $ConfirmModal/VBoxContainer/HBoxContainer/ConfirmYesButton
@onready var confirm_no_button: Button = $ConfirmModal/VBoxContainer/HBoxContainer/ConfirmNoButton

func _ready() -> void:
	Global.debug_mode = false
	confirm_modal.visible = false
	
	start_button.pressed.connect(_on_start_pressed)
	load_button.pressed.connect(_on_load_pressed)
	save_button.pressed.connect(_on_save_pressed)
	debug_button.pressed.connect(_on_debug_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	
	confirm_yes_button.pressed.connect(_on_confirm_new_game)
	confirm_no_button.pressed.connect(func(): confirm_modal.visible = false)
	
	# Load existing save into memory if present so status displays accurately
	if Global.has_save():
		Global.load_game()
		
	refresh_ui()

func refresh_ui() -> void:
	var has_save = Global.has_save()
	load_button.disabled = not has_save
	
	if has_save:
		start_button.text = "New Game"
		var occupied = Global.get_occupied_bay_count()
		var car_text = "No vehicles"
		if occupied == 1:
			for c in Global.garage_cars:
				if not c.is_empty() and c.has("name"):
					car_text = c["name"]
					break
		elif occupied > 1:
			car_text = "%d/%d Vehicles in Garage" % [occupied, Global.garage_capacity]
		status_label.text = "Active Profile: £" + str(int(Global.player_money)) + " | " + car_text
	else:
		start_button.text = "Start Game"
		status_label.text = "Welcome to Car Flipper. Start a new game to begin!"

func _on_start_pressed() -> void:
	if Global.has_save():
		# Ask for confirmation before overwriting existing save
		confirm_modal.visible = true
	else:
		Global.new_game()
		Global.launch_gameplay()

func _on_confirm_new_game() -> void:
	confirm_modal.visible = false
	Global.new_game()
	Global.launch_gameplay()

func _on_load_pressed() -> void:
	if Global.load_game():
		status_label.text = "Save loaded! Entering game..."
		Global.launch_gameplay()
	else:
		status_label.text = "Could not load save file."
		refresh_ui()

func _on_save_pressed() -> void:
	if Global.save_game():
		Global.show_save_popup()
		status_label.text = "Game saved successfully! (£" + str(Global.player_money) + ")"
		refresh_ui()
	else:
		status_label.text = "Failed to save game."

func _on_debug_pressed() -> void:
	Global.enter_debug_mode()

func _on_exit_pressed() -> void:
	get_tree().quit()
