## What the tutorial shows at the top right: the device played with, doing what the player has to do
## (see InputHint), right below it what that is, and how many balls of the lesson are done.
class_name TutorialHud
extends Control

const DONE_COLOR := Palette.AMBER
const RIGHT_COLOR := Palette.TEAL_LIGHT
const WRONG_COLOR := Palette.RED_LIGHT
const OPEN_COLOR := Color(1.0, 1.0, 1.0, 0.25)
## Seconds the card takes to come in
const SLIDE_TIME: float = 0.35
const SLIDE_WAY: float = 60.0

@export var runner: TutorialRunner
@export var dot_texture: Texture2D

var _hint: InputHint

@onready var _card: Control = %Card
@onready var _title: Label = %LessonTitle
@onready var _goal: Label = %LessonGoal
@onready var _pictures: Control = %Pictures
@onready var _gamepad: GamepadPicture = %GamepadPicture
@onready var _keyboard: KeyboardPicture = %KeyboardPicture
@onready var _checks: VBoxContainer = %Checks
@onready var _dots: HBoxContainer = %Dots
@onready var _gamepad_skip: TextureRect = %GamepadSkip
@onready var _keyboard_skip: TextureRect = %KeyboardSkip
@onready var _card_home: float = _card.offset_right


func _ready() -> void:
	_card.hide()
	runner.lesson_started.connect(_show_lesson)
	runner.progressed.connect(_show_progress)
	runner.checked.connect(_show_checks)
	runner.finished.connect(_card.hide)
	GlobalGameData.match_input_devices_changed.connect(_show_device)


func _show_lesson(lesson: TutorialLesson) -> void:
	_hint = lesson.hint
	_title.text = lesson.title
	_goal.text = lesson.goal
	_goal.visible = not lesson.goal.is_empty()
	_show_device()
	_list_checks(lesson)
	var counts: bool = lesson.kind not in [TutorialLesson.Kind.TALK, TutorialLesson.Kind.WATCH]
	_dots.visible = counts
	for dot in _dots.get_children():
		dot.queue_free()
	if counts:
		for i in lesson.successes:
			_dots.add_child(_new_dot())
	_card.show()
	_card.modulate.a = 0.0
	var tween: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(_card, ^"modulate:a", 1.0, SLIDE_TIME)
	var width: float = _card.offset_right - _card.offset_left
	_card.offset_right = _card_home + SLIDE_WAY
	_card.offset_left = _card.offset_right - width
	tween.tween_property(_card, ^"offset_right", _card_home, SLIDE_TIME)
	tween.tween_property(_card, ^"offset_left", _card_home - width, SLIDE_TIME)


## What makes the lesson's balls good, still without a result
func _list_checks(lesson: TutorialLesson) -> void:
	for row in _checks.get_children():
		row.free()
	_checks.visible = not lesson.checks.is_empty()
	for kind in lesson.checks:
		var row := HBoxContainer.new()
		row.name = ShotCheck.Kind.keys()[kind]
		row.add_theme_constant_override(&"separation", 12)
		var text := Label.new()
		text.text = ShotCheck.TEXTS[kind]
		text.add_theme_font_size_override(&"font_size", 22)
		row.add_child(_new_dot())
		row.add_child(text)
		_checks.add_child(row)


## How the last ball was: every line turns to right or wrong.
func _show_checks(results: Dictionary[ShotCheck.Kind, bool]) -> void:
	for kind in results:
		var row: Node = _checks.get_node_or_null(ShotCheck.Kind.keys()[kind] as String)
		if row:
			(row.get_child(0) as TextureRect).modulate = (
				RIGHT_COLOR if results[kind] else WRONG_COLOR
			)


func _new_dot() -> TextureRect:
	var dot := TextureRect.new()
	dot.texture = dot_texture
	dot.custom_minimum_size = Vector2(22.0, 22.0)
	dot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dot.modulate = OPEN_COLOR
	return dot


func _show_progress(done: int) -> void:
	var dots: Array = _dots.get_children().filter(
		func(dot: Node) -> bool: return not dot.is_queued_for_deletion()
	)
	for i in dots.size():
		dots[i].modulate = DONE_COLOR if i < done else OPEN_COLOR


## Shows the lesson's buttons on the device that plays.
func _show_device() -> void:
	var is_keyboard: bool = GlobalGameData.get_match_input_device(0) == KeyboardInput.DEVICE_ID
	_gamepad_skip.visible = not is_keyboard
	_keyboard_skip.visible = is_keyboard
	_pictures.visible = _hint != null
	_gamepad.visible = not is_keyboard
	_keyboard.visible = is_keyboard
	_gamepad.hint = _hint
	_keyboard.hint = _hint
