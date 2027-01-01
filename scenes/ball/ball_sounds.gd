## Sounds of the ball on the court, heard from where it is: its bounce (see CourtSurface), louder
## the harder it comes down, the net it runs into, the net cord it clips and the wall or fence
## around the court (see VenueAcoustics).
class_name BallSounds
extends AudioStreamPlayer3D

## Volume (dB) of the slowest impact heard; the fastest plays at the full volume.
const SOFT_DB: float = -18.0

@export var ball: Ball
@export var net: AudioStream
@export var net_cord: AudioStream
## Speeds (m/s) between which a bounce gets louder (downward), and a ball into the net
@export var bounce_speeds: Vector2 = Vector2(1.0, 9.0)
@export var net_speeds: Vector2 = Vector2(3.0, 30.0)
@export var wall_speeds: Vector2 = Vector2(2.0, 25.0)

## Volume the sounds play at, as set in the scene
@onready var _full_volume_db: float = volume_db


func _ready() -> void:
	ball.on_ground.connect(_on_ball_on_ground)
	ball.on_net.connect(_on_ball_on_net)
	ball.on_net_cord.connect(_play.bind(net_cord, 1.0))
	ball.on_wall.connect(_on_ball_on_wall)


func _on_ball_on_ground() -> void:
	_play(
		ball.surface.bounce_sound,
		inverse_lerp(bounce_speeds.x, bounce_speeds.y, absf(ball.impact.y))
	)


func _on_ball_on_net() -> void:
	_play(net, inverse_lerp(net_speeds.x, net_speeds.y, ball.impact.length()))


func _on_ball_on_wall(speed: float) -> void:
	var wall: AudioStream = GlobalGameData.venue().acoustics.wall
	_play(wall, inverse_lerp(wall_speeds.x, wall_speeds.y, speed))


## Plays `sound` as loud as the impact was hard (`strength` 0 to 1).
func _play(sound: AudioStream, strength: float) -> void:
	volume_db = _full_volume_db + lerpf(SOFT_DB, 0.0, sqrt(clampf(strength, 0.0, 1.0)))
	stream = sound
	play()
