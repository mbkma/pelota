## How-to-play screen: one tutorial page at a time with an illustration, the explanation and
## the keyboard (in the layout picked in the input options) and gamepad controls it is about.
## Left and right turn the pages. A page with a drill can be tried out on court right away.
class_name TutorialMenu
extends Control

## The player wants to try out a page
signal drill_requested(drill: Drill)

const DOT_ACTIVE_COLOR := Palette.AMBER
const DOT_INACTIVE_COLOR := Color(Palette.CREAM, 0.3)

@export var tutorial: Tutorial
## Row of one control on a page
@export var control_row_scene: PackedScene
## Dot of one page, under the pages
@export var page_dot_scene: PackedScene

var _page_index: int = 0

@onready var _page_title: Label = %PageTitle
@onready var _page_text: Label = %PageText
@onready var _page_image: TextureRect = %PageImage
@onready var _controls: VBoxContainer = %Controls
@onready var _dots: HBoxContainer = %Dots
@onready var _previous_button: Button = %PreviousButton
@onready var _next_button: Button = %NextButton
@onready var _try_button: Button = %TryButton
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_previous_button.pressed.connect(_turn.bind(-1))
	_next_button.pressed.connect(_on_next_pressed)
	_back_button.pressed.connect(queue_free)
	_try_button.pressed.connect(
		func() -> void: drill_requested.emit(tutorial.pages[_page_index].drill)
	)
	for _page in tutorial.pages:
		_dots.add_child(page_dot_scene.instantiate())
	_show_page(0)
	_next_button.grab_focus()


## Left / right and the shoulder buttons (Page Up / Page Down) turn the pages.
func _unhandled_input(event: InputEvent) -> void:
	var step: int = UiPage.step(event)
	if event.is_action_pressed("ui_left"):
		step = -1
	elif event.is_action_pressed("ui_right"):
		step = 1
	if step != 0:
		_turn(step)
		get_viewport().set_input_as_handled()


func _on_next_pressed() -> void:
	if _page_index == tutorial.pages.size() - 1:
		queue_free()
	else:
		_turn(1)


func _turn(step: int) -> void:
	_show_page(clampi(_page_index + step, 0, tutorial.pages.size() - 1))


func _show_page(index: int) -> void:
	_page_index = index
	var page: TutorialPage = tutorial.pages[index]
	_page_title.text = page.title
	_page_text.text = page.text
	_page_image.texture = page.image
	_try_button.visible = page.drill != null
	if page.drill:
		_try_button.text = tr("Try It: %s") % tr(page.drill.title)
	elif not _next_button.has_focus():
		_next_button.grab_focus()

	for child in _controls.get_children():
		child.queue_free()
	for control in page.controls:
		var row: TutorialControlRow = control_row_scene.instantiate()
		_controls.add_child(row)
		row.show_control(control)

	for i in _dots.get_child_count():
		_dots.get_child(i).modulate = DOT_ACTIVE_COLOR if i == index else DOT_INACTIVE_COLOR
	_previous_button.disabled = index == 0
	_next_button.text = tr("Finish") if index == tutorial.pages.size() - 1 else tr("Next")
