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
## Volume a slice is quieter by when `slice` is empty and it plays a flat hit
@export_range(-40.0, 0.0, 0.5, "suffix:dB") var slice_fallback_db: float = -8.0
## Groundstrokes hit on the run: a shoe squeak and then the hit, RUNNING_HIT_TIME into the sound
@export var running: Array[AudioStream] = []

## Sound of the stroke being swung on the run; null for other strokes
var _running_sound: AudioStream = null
var _running_sound_started: bool = false
var _fade: Tween

## Volume the sounds play at, as set in the scene
@onready var _full_volume_db: float = volume_db


## The forward swing of `stroke` starts, hit on the run or not.
func start_swing(stroke: Stroke, on_the_run: bool) -> void:
	_running_sound = null
	_running_sound_started = false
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
## the flat strokes. A stroke on the run already plays its sound, whose hit lands now.
func play_hit(stroke: Stroke, grunts: Array, grunt_frequency: float) -> void:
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
	volume_db = _full_volume_db + db_offset
	stream = sound
	play(from_position)


func _is_slice(stroke: Stroke) -> bool:
	return stroke.stroke_type == Stroke.StrokeType.BACKHAND_SLICE or stroke.is_drop()
