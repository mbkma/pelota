## Sounds of a player's strokes, heard from where it plays them: a slice sound, a grunt or a flat
## hit at contact. A groundstroke hit on the run has its own sound (a shoe squeak and then the hit),
## started early enough for its hit to land on the contact.
class_name StrokeSounds
extends AudioStreamPlayer3D

## Seconds into a sound of `running` its racket hit is
const RUNNING_HIT_TIME: float = 0.5
## Seconds a running stroke sound fades out over when the stroke misses the ball
const FADE_OUT_TIME: float = 0.05
const SILENT_DB: float = -60.0

## Strokes without a grunt
@export var flat: Array[AudioStream] = []
## Slices and drop shots
@export var slice: Array[AudioStream] = []
## How a strained hit (see Stroke.strain) sounds at its worst: duller and lower
@export_range(0.5, 1.0, 0.01) var strained_pitch: float = 0.84
@export_range(-20.0, 0.0, 0.5, "suffix:dB") var strained_db: float = -4.0
## Speed (m/s) of the ball off the racket that sounds softest and loudest, and how much softer
@export var soft_and_hard_speed := Vector2(20.0, 38.0)
@export_range(-20.0, 0.0, 0.5, "suffix:dB") var soft_db: float = -6.0
## Volume a slice is quieter by when `slice` is empty and it plays a flat hit
@export_range(-40.0, 0.0, 0.5, "suffix:dB") var slice_fallback_db: float = -8.0
## Groundstrokes hit on the run: a shoe squeak and then the hit, RUNNING_HIT_TIME into the sound
@export var running: Array[AudioStream] = []

## Sound of the stroke being swung on the run; null for other strokes
var _running_sound: AudioStream = null
var _running_sound_started: bool = false
var _fade: Tween
## Volume the hit being played is changed by
var _hit_db: float = 0.0

## Volume the sounds play at, as set in the scene
@onready var _full_volume_db: float = volume_db


## The forward swing of `stroke` starts, hit on the run or not.
func start_swing(stroke: Stroke, on_the_run: bool) -> void:
	_running_sound = null
	_running_sound_started = false
	pitch_scale = 1.0
	var is_groundstroke: bool = (
		stroke.stroke_type != Stroke.StrokeType.SERVE and not stroke.is_volley()
	)
	if on_the_run and is_groundstroke and not _is_slice(stroke):
		_running_sound = running.pick_random()


## Starts the running stroke sound once contact is RUNNING_HIT_TIME away, so that its hit lands
## on the contact (part of the way in for a swing shorter than that).
func update_swing(seconds_to_contact: float) -> void:
	if not _running_sound or _running_sound_started or seconds_to_contact > RUNNING_HIT_TIME:
		return
	_play(_running_sound, RUNNING_HIT_TIME - maxf(seconds_to_contact, 0.0))
	_running_sound_started = true


## The racket hits the ball with `stroke`: with one of `grunts` in a share of `grunt_frequency` of
## the flat strokes, and with the ball leaving at `ball_speed` (m/s): how hard a ball was hit can be
## heard, and whether it was hit cleanly. A stroke on the run already plays its sound, whose hit
## lands now.
func play_hit(stroke: Stroke, grunts: Array, grunt_frequency: float, ball_speed: float) -> void:
	var hardness: float = clampf(
		inverse_lerp(soft_and_hard_speed.x, soft_and_hard_speed.y, ball_speed), 0.0, 1.0
	)
	_hit_db = lerpf(soft_db, 0.0, hardness) + strained_db * stroke.strain
	pitch_scale = lerpf(1.0, strained_pitch, stroke.strain)
	if _running_sound:
		if not _running_sound_started:
			_play(_running_sound, RUNNING_HIT_TIME)
		_running_sound = null
		_running_sound_started = false
	elif _is_slice(stroke) and not slice.is_empty():
		_play(slice.pick_random())
	elif _is_slice(stroke):
		_play(flat.pick_random(), 0.0, slice_fallback_db)
	elif not grunts.is_empty() and randf() < grunt_frequency:
		_play(grunts.pick_random())
	else:
		_play(flat.pick_random())
	_hit_db = 0.0


## The stroke is dropped: the hit of a running stroke sound that already plays must not be heard.
func cancel_swing() -> void:
	if _running_sound_started:
		_fade = create_tween()
		_fade.tween_property(self, ^"volume_db", SILENT_DB, FADE_OUT_TIME)
		_fade.tween_callback(stop)
	_running_sound = null
	_running_sound_started = false


func _play(sound: AudioStream, from_position: float = 0.0, db_offset: float = 0.0) -> void:
	if _fade:
		_fade.kill()
	volume_db = _full_volume_db + db_offset + _hit_db
	stream = sound
	play(from_position)


func _is_slice(stroke: Stroke) -> bool:
	return stroke.is_slice() or stroke.is_drop()
