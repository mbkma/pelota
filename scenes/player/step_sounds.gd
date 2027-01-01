## Sounds of a player's shoes on the court, from where the feet come down: the steps, louder the
## faster the player runs, and the squeak (on clay and grass the scrape) of a foot that brakes,
## turns or slides. The court's surface has the sounds (see CourtSurface).
class_name StepSounds
extends AudioStreamPlayer3D

## Volume (dB) of a step at the slowest speed heard; at the fastest it plays at the full volume.
const SOFT_DB: float = -20.0

@export var footwork: FootworkModifier
## Speeds (m/s) between which the steps get louder
@export var step_speeds: Vector2 = Vector2(0.4, 5.5)
## Shortest time between two steps
@export_range(0.0, 0.5, 0.01, "suffix:s") var step_pause: float = 0.12
@export_group("Squeak")
## Acceleration (m/s²) across which a landing foot squeaks more and more often, up to
## squeak_share of the steps
@export var squeak_accelerations: Vector2 = Vector2(4.0, 9.0)
@export_range(0.0, 1.0, 0.05) var squeak_share: float = 0.4
## Speed a foot has to land with to squeak
@export_range(0.0, 5.0, 0.1, "suffix:m/s") var squeak_min_speed: float = 1.2
## Shortest time between two squeaks
@export_range(0.0, 5.0, 0.1, "suffix:s") var squeak_pause: float = 0.7

var _since_step: float = INF
var _since_squeak: float = INF

## Volume the sounds play at, as set in the scene
@onready var _full_volume_db: float = volume_db


func _ready() -> void:
	footwork.foot_landed.connect(_on_foot_landed)
	footwork.foot_slid.connect(_slide)


func _process(delta: float) -> void:
	_since_step += delta
	_since_squeak += delta


func _on_foot_landed(at: Vector3, speed: float, acceleration: float) -> void:
	if speed < step_speeds.x or _since_step < step_pause:
		return
	_since_step = 0.0
	var loudness: float = clampf(inverse_lerp(step_speeds.x, step_speeds.y, speed), 0.0, 1.0)
	_play(CourtSurface.current.step_sound, at, lerpf(SOFT_DB, 0.0, sqrt(loudness)))
	var share: float = smoothstep(squeak_accelerations.x, squeak_accelerations.y, acceleration)
	if speed >= squeak_min_speed and randf() < share * squeak_share:
		var surface: CourtSurface = CourtSurface.current
		_squeak(surface.scuff_sound if surface.scuff_sound else surface.slide_sound, at)


func _slide(at: Vector3) -> void:
	_squeak(CourtSurface.current.slide_sound, at)


func _squeak(sound: AudioStream, at: Vector3) -> void:
	if _since_squeak < squeak_pause:
		return
	_since_squeak = 0.0
	_play(sound, at, CourtSurface.current.slide_db)


## The sounds of the feet overlap (see max_polyphony).
func _play(sound: AudioStream, at: Vector3, db: float) -> void:
	global_position = at
	volume_db = _full_volume_db + db
	stream = sound
	play()
