## Sounds of a player's strokes, heard from where it plays them: the racket swishing through the
## air, the player's grunt and the hit. Every kind of stroke has its own hits (a serve cracks, a
## slice brushes, a drop shot is only a touch of the strings), and a groundstroke sounds the harder
## the faster the ball leaves the racket. The sounds are randomizers, made by
## pelota-files/sounds/effects.
class_name StrokeSounds
extends AudioStreamPlayer3D

@export_group("Groundstrokes")
## Groundstrokes and lobs by how hard they are hit
@export var soft: AudioStream
@export var firm: AudioStream
@export var hard: AudioStream
## Speeds (m/s) of the ball off the racket from which a groundstroke is a firm and a hard one
@export var firm_and_hard_speed := Vector2(23.0, 31.0)
@export_group("Other Strokes")
## Serves and smashes
@export var serve: AudioStream
@export var slice: AudioStream
@export var volley: AudioStream
## Drop shots and drop volleys
@export var touch: AudioStream
@export_group("Loudness")
## Speed (m/s) of the ball off the racket that sounds softest and loudest, and how much softer
@export var soft_and_hard_speed := Vector2(16.0, 42.0)
@export_range(-20.0, 0.0, 0.5, "suffix:dB") var soft_db: float = -4.0
@export_group("Strained Hits")
## How a strained or mistimed hit (see Stroke) sounds at its worst: duller and lower
@export_range(0.5, 1.0, 0.01) var strained_pitch: float = 0.9
@export_range(-20.0, 0.0, 0.5, "suffix:dB") var strained_db: float = -3.0
## The ball off the frame of the racket, heard from this strain on
@export var frame: AudioStream
@export_range(0.0, 1.0, 0.05) var frame_strain: float = 0.9
@export_group("Swing")
## Plays the swish of the racket, which is loudest `swing_lead` seconds into its sounds
@export var swing_player: AudioStreamPlayer3D
@export_range(0.0, 0.5, 0.01, "suffix:s") var swing_lead: float = 0.2
## How much softer the swish of the slowest swing is than that of a serve
@export_range(-30.0, 0.0, 0.5, "suffix:dB") var slow_swing_db: float = -12.0

@export_group("Grunt")
## Plays the player's grunts, which start `grunt_lead` seconds before the contact
@export var grunt_player: AudioStreamPlayer3D
@export_range(0.0, 0.3, 0.01, "suffix:s") var grunt_lead: float = 0.05
## How much softer than a serve's the grunt at a softly played ball is
@export_range(-20.0, 0.0, 0.5, "suffix:dB") var soft_grunt_db: float = -5.0

## How the player grunts; null for not at all
var grunt: PlayerGrunt

## Stroke whose swish is still to come; null for none
var _swung: Stroke
## Stroke whose grunt is still to come; null for none
var _grunted: Stroke
## Its own, so that grunts do not change what else is random in a match
var _random := RandomNumberGenerator.new()

## Volume the sounds play at, as set in the scene
@onready var _full_volume_db: float = volume_db
@onready var _full_swing_db: float = swing_player.volume_db
@onready var _full_grunt_db: float = grunt_player.volume_db


## The forward swing of `stroke` starts. A volley is punched and a drop shot caught: no swish and
## no grunt.
func start_swing(stroke: Stroke) -> void:
	_swung = null if stroke.is_drop() or (stroke.is_volley() and not stroke.is_smash()) else stroke
	_grunted = null
	if (
		_swung
		and grunt
		and grunt.sounds
		and _random.randf() < grunt.chance(_is_overhead(stroke), _effort(stroke))
	):
		_grunted = stroke


## Starts the grunt, and the swish in time for it to be loudest right before the contact.
func update_swing(seconds_to_contact: float) -> void:
	if _grunted and seconds_to_contact <= grunt_lead:
		_play_grunt()
	if not _swung or seconds_to_contact > swing_lead:
		return
	swing_player.volume_db = _full_swing_db + lerpf(slow_swing_db, 0.0, _effort(_swung))
	swing_player.play(clampf(swing_lead - seconds_to_contact, 0.0, swing_lead))
	_swung = null


## The racket hits the ball with `stroke`, the ball leaving at `ball_speed` (m/s): how hard a ball
## was hit can be heard, and whether it was hit cleanly.
func play_hit(stroke: Stroke, ball_speed: float) -> void:
	if _grunted:
		_play_grunt()
	var dullness: float = maxf(stroke.strain, absf(stroke.timing))
	volume_db = (
		_full_volume_db + lerpf(soft_db, 0.0, _hardness(ball_speed)) + strained_db * dullness
	)
	pitch_scale = lerpf(1.0, strained_pitch, dullness)
	stream = sound_of(stroke, ball_speed)
	play()


## The stroke is dropped before its swing was heard.
func cancel_swing() -> void:
	_swung = null
	_grunted = null


## The hits `stroke` sounds like with the ball leaving at `ball_speed` (m/s).
func sound_of(stroke: Stroke, ball_speed: float) -> AudioStream:
	var hits := hard
	if stroke.strain >= frame_strain:
		hits = frame
	elif stroke.is_drop():
		hits = touch
	elif _is_overhead(stroke):
		hits = serve
	elif stroke.is_volley():
		hits = volley
	elif stroke.is_slice():
		hits = slice
	elif stroke.is_lob() or ball_speed < firm_and_hard_speed.x:
		hits = soft
	elif ball_speed < firm_and_hard_speed.y:
		hits = firm
	return hits


func _play_grunt() -> void:
	grunt_player.stream = grunt.sounds
	grunt_player.pitch_scale = grunt.pitch
	grunt_player.volume_db = (
		_full_grunt_db + grunt.volume_db + lerpf(soft_grunt_db, 0.0, _effort(_grunted))
	)
	grunt_player.play()
	_grunted = null


## How hard (0 to 1) the player swings for `stroke`.
func _effort(stroke: Stroke) -> float:
	return 1.0 if _is_overhead(stroke) else _hardness(stroke.stroke_power)


func _is_overhead(stroke: Stroke) -> bool:
	return stroke.stroke_type == Stroke.StrokeType.SERVE or stroke.is_smash()


## How hard (0 to 1) a ball leaving at `speed` (m/s) was hit.
func _hardness(speed: float) -> float:
	return clampf(inverse_lerp(soft_and_hard_speed.x, soft_and_hard_speed.y, speed), 0.0, 1.0)
