## The developer's tools, opened by the main menu's 'Debug' button, which only debug builds show.
## To add a tool, add a button to the scene and connect it here. The texts are not translated.
class_name DebugToolsMenu
extends Control

@export_file("*.tscn") var animation_viewer_scene_path: String

## The buttons of the tools
@onready var entries: VBoxContainer = %VBox
@onready var _animation_viewer_button: Button = %AnimationViewerButton
@onready var _performance_button: Button = %PerformanceButton
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_animation_viewer_button.pressed.connect(
		SceneLoader.load_scene.bind(animation_viewer_scene_path)
	)
	_performance_button.pressed.connect(_show_next_performance_style)
	_back_button.pressed.connect(queue_free)
	_animation_viewer_button.grab_focus()


## Steps the overlay through hidden, compact and detailed, as its key does.
func _show_next_performance_style() -> void:
	DebugMenu.style = wrapi(DebugMenu.style + 1, 0, DebugMenu.Style.MAX) as DebugMenu.Style
