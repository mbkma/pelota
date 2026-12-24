@tool
extends Control

signal end_reached

@export var auto_scroll_speed: float = 60.0
@export var input_scroll_speed: float = 400.0
@export var scroll_paused: bool = false

var _current_scroll_position: float = 0.0

@onready var header_space: Control = %HeaderSpace
@onready var footer_space: Control = %FooterSpace
@onready var credits_label: Control = %CreditsLabel
@onready var scroll_container: ScrollContainer = %ScrollContainer
## Goes on with the scrolling after the player scrolled
@onready var _restart_timer: Timer = %RestartTimer


func set_header_and_footer() -> void:
	header_space.custom_minimum_size.y = size.y
	footer_space.custom_minimum_size.y = size.y
	credits_label.custom_minimum_size.x = size.x


func _on_resized() -> void:
	set_header_and_footer()
	_current_scroll_position = scroll_container.scroll_vertical


func _end_reached() -> void:
	scroll_paused = true
	end_reached.emit()


func is_end_reached() -> bool:
	var end_of_credits_vertical = credits_label.size.y + header_space.size.y
	return scroll_container.scroll_vertical > end_of_credits_vertical


func _check_end_reached() -> void:
	if not is_end_reached():
		return
	_end_reached()


func _scroll_container(amount: float) -> void:
	if not visible or scroll_paused:
		return
	_current_scroll_position += amount
	scroll_container.scroll_vertical = round(_current_scroll_position)
	_check_end_reached()


func _on_gui_input(event: InputEvent) -> void:
	# Captures the mouse scroll wheel input event
	if event is InputEventMouseButton:
		scroll_paused = true
		_restart_timer.start()
	_check_end_reached()


func _on_scroll_started() -> void:
	# Captures the touch input event
	scroll_paused = true
	_restart_timer.start()


func _on_scroll_restart_timer_timeout() -> void:
	_current_scroll_position = scroll_container.scroll_vertical
	scroll_paused = false


func _on_visibility_changed() -> void:
	if visible:
		scroll_container.scroll_vertical = 0
		_current_scroll_position = scroll_container.scroll_vertical
		scroll_paused = false


func _ready() -> void:
	# Not connected in the scene: both are also emitted before the nodes above are ready.
	resized.connect(_on_resized)
	visibility_changed.connect(_on_visibility_changed)
	set_header_and_footer()
	scroll_paused = false


func _process(delta: float) -> void:
	var input_axis = Input.get_axis("ui_up", "ui_down")
	if input_axis != 0:
		_scroll_container(input_axis * input_scroll_speed * delta)
	else:
		_scroll_container(auto_scroll_speed * delta)


func _exit_tree() -> void:
	_current_scroll_position = scroll_container.scroll_vertical
