extends PanelContainer

signal fill_started(fluid_name)
signal fill_stopped(fluid_name)
signal drain_started(fluid_name)
signal drain_stopped(fluid_name)
signal service_requested(fluid_name)

var fluid_name: String = ""
var service_btn: Button = null
var _status_badge: PanelContainer = null
var _status_lbl: Label = null
var _pct_lbl: Label = null
var _range_marker: ColorRect = null

@onready var name_label = $Margin/VBox/NameLabel
@onready var cleanliness_label = $Margin/VBox/HBoxTop/CleanlinessLabel
@onready var progress_bar = $Margin/VBox/ProgressBar
@onready var fill_btn = $Margin/VBox/HBoxBottom/FillButton
@onready var drain_btn = $Margin/VBox/HBoxBottom/DrainButton

func setup(f_name: String, display_name: String):
	fluid_name = f_name
	add_theme_stylebox_override("panel", UITheme.box(UITheme.CARD_BG, UITheme.BORDER, 10, 1, 10, 8))

	var m := get_node_or_null("Margin") as MarginContainer
	if m:
		for side in ["left", "right", "top", "bottom"]:
			m.add_theme_constant_override("margin_" + side, 2)

	var vbox := $Margin/VBox as VBoxContainer
	vbox.add_theme_constant_override("separation", 6)

	# Hide legacy header label & reuse top row for name + percentage + status pill
	name_label.visible = false
	var top_row := $Margin/VBox/HBoxTop as HBoxContainer
	top_row.add_theme_constant_override("separation", 6)
	cleanliness_label.visible = false

	var title := Label.new()
	title.text = display_name
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	top_row.add_child(title)

	_pct_lbl = Label.new()
	_pct_lbl.text = "0%"
	_pct_lbl.add_theme_font_size_override("font_size", 12)
	_pct_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	top_row.add_child(_pct_lbl)

	_status_badge = UITheme.make_badge("OK", UITheme.SUCCESS, 10)
	_status_lbl = _status_badge.get_child(0) as Label
	top_row.add_child(_status_badge)

	# Styled progress bar with 80%-110% ideal fill zone marker
	progress_bar.custom_minimum_size = Vector2(0, 12)
	progress_bar.show_percentage = false
	progress_bar.min_value = 0.0
	progress_bar.max_value = 150.0
	UITheme.style_progress_bar(progress_bar, UITheme.ACCENT, 5)

	if not is_instance_valid(_range_marker):
		_range_marker = ColorRect.new()
		_range_marker.color = Color(0.95, 0.98, 1.0, 0.24)
		_range_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_range_marker.anchor_left = 80.0 / 150.0
		_range_marker.anchor_right = 110.0 / 150.0
		_range_marker.anchor_top = 0.0
		_range_marker.anchor_bottom = 1.0
		progress_bar.add_child(_range_marker)

	fill_btn.visible = false
	drain_btn.visible = false
	fill_btn.button_down.connect(_on_fill_down)
	fill_btn.button_up.connect(_on_fill_up)
	drain_btn.button_down.connect(_on_drain_down)
	drain_btn.button_up.connect(_on_drain_up)

	if not is_instance_valid(service_btn):
		service_btn = Button.new()
		service_btn.text = "Service Fluid"
		service_btn.custom_minimum_size = Vector2(0, 32)
		service_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		service_btn.add_theme_font_size_override("font_size", 12)
		UITheme.style_button(service_btn, "accent", 7, 10, 5)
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
	var level := float(data.get("level", 0.0))
	var cleanliness := float(data.get("cleanliness", 0.0))
	var pct := int(round(level * 100.0))

	progress_bar.value = clampf(level * 100.0, 0.0, 150.0)
	if is_instance_valid(_pct_lbl):
		_pct_lbl.text = "%d%%" % pct

	var badge_text := "CLEAN"
	var badge_col := UITheme.SUCCESS
	var needs_service := false
	if cleanliness < 0.5:
		badge_text = "DIRTY"
		badge_col = UITheme.DANGER
		needs_service = true
	elif cleanliness < 0.8:
		badge_text = "DEGRADED"
		badge_col = UITheme.WARNING
		needs_service = true

	var fill_col := UITheme.SUCCESS
	if level > 1.1:
		fill_col = UITheme.DANGER
		needs_service = true
	elif level < 0.8:
		fill_col = UITheme.WARNING
		needs_service = true
	elif cleanliness < 0.5:
		fill_col = UITheme.DANGER
	elif cleanliness < 0.8:
		fill_col = UITheme.WARNING

	UITheme.style_progress_bar(progress_bar, fill_col, 5)

	if is_instance_valid(_status_badge) and is_instance_valid(_status_lbl):
		_status_lbl.text = badge_text
		_status_lbl.add_theme_color_override("font_color", badge_col.lerp(Color.WHITE, 0.25))
		_status_badge.add_theme_stylebox_override(
			"panel",
			UITheme.box(Color(badge_col.r, badge_col.g, badge_col.b, 0.18), Color(badge_col.r, badge_col.g, badge_col.b, 0.65), 5, 1, 7, 2)
		)

	if is_instance_valid(service_btn):
		if needs_service:
			service_btn.text = "Service Fluid"
			UITheme.style_button(service_btn, "warning" if badge_col == UITheme.WARNING else ("danger" if badge_col == UITheme.DANGER else "accent"), 7, 10, 5)
		else:
			service_btn.text = "Top Up / Inspect"
			UITheme.style_button(service_btn, "ghost", 7, 10, 5)
