## The player on the court behind the main menu: every menu entry is a stroke, swung in slow motion
## when the entry is chosen and again and again while it stays chosen. A stroke always starts from
## the ready stance: another entry chosen in the middle of one lets the player get back there first,
## and going through the entries fast lets it wait. The racket's head draws the swing in light
## (Trail3D), and sparks fly where it meets the ball.
class_name MenuStage
extends Node3D

@export var player: PlayerData
## The strokes of the entries from the top; more entries start again with the first
@export var strokes: Array[MenuStroke] = []
## Seconds the player waits ready between two swings
@export var pause_time: float = 1.0
## Seconds an entry has to stay chosen before the player swings for it
@export var choice_time: float = 0.2
## Seconds of a stroke before the light starts: until then the body gets into the first pose
@export var light_delay: float = 0.3

var _stroke: MenuStroke

@onready var _model: Model = $Model
@onready var _trails: Array[Node] = $Trails.get_children()
@onready var _sparks: GPUParticles3D = $Sparks
@onready var _pause: Timer = $Pause
@onready var _light: Timer = $Light


func _ready() -> void:
	# After the player's animation, so the light is at the racket and not a frame behind it
	process_priority = 100
	_model.load_body(player.body)
	_model.load_appearance(player.appearance)
	_model.load_handedness(player.is_left_handed())
	_model.racket.show_design(player.racket, player.grip_color)
	_model.animator.ready_stance = true
	_model.animator.stroke_marker_reached.connect(_on_stroke_marker_reached)
	_model.animator.stroke_finished.connect(_wait.bind(pause_time))
	_pause.timeout.connect(_swing)
	_light.wait_time = light_delay
	_light.timeout.connect(_start_light)
	_set_light(false)


func _process(_delta: float) -> void:
	for trail: Trail3D in _trails:
		trail.global_position = _model.racket.sweet_spot.global_position


## The color of the entry at `index`.
func color_of(index: int) -> Color:
	return strokes[index % strokes.size()].color


## Swings the stroke of the entry at `index`, once the player is ready for it.
func show_entry(index: int) -> void:
	var stroke: MenuStroke = strokes[index % strokes.size()]
	if stroke == _stroke:
		return
	var animator: PlayerAnimator = _model.animator
	var time: float = choice_time
	if animator.get_stroke_share() > 0.0:
		time = maxf(time, animator.stroke_fade_out_time)
	# Also a stroke started in this very frame, which has no share yet
	animator.stop_stroke()
	if _stroke:
		# It fades out in the slow motion it was swung in.
		animator.set_stroke_speed(_stroke.speed)
	_stroke = stroke
	_light.stop()
	_set_light(false)
	_wait(time)


## Lets the player stand ready for `seconds` before it swings.
func _wait(seconds: float) -> void:
	_pause.start(seconds)


func _swing() -> void:
	_set_light(false)
	var clip := StrokeClip.new()
	clip.animation = _stroke.animation
	var blend := StrokeBlend.new(clip, clip, 0.0)
	_model.animator.play_stroke(blend, _stroke.speed, _stroke.start_time)
	_light.start()


func _start_light() -> void:
	for trail: Trail3D in _trails:
		trail.color = _stroke.color
		trail.clear()
	_set_light(true)


func _set_light(is_on: bool) -> void:
	for trail: Trail3D in _trails:
		trail.emitting = is_on


func _on_stroke_marker_reached(marker: StringName) -> void:
	if marker == PlayerAnimator.HIT_MARKER:
		_sparks.global_position = _model.racket.sweet_spot.global_position
		_sparks.restart()
