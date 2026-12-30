## A ball a player of an online match has hit, as its opponent gets to know it (see OnlineLink): the
## stroke, and where, how fast and with which spin the ball left the racket. A serve that begins is
## told the same way, still without a ball.
class_name OnlineHit
extends RefCounted

const SIZE: int = 24

var stroke := Stroke.new()
## Where the ball was hit, its velocity and its spin
var ball_position: Vector3 = Vector3.ZERO
var ball_velocity: Vector3 = Vector3.ZERO
var ball_spin: Vector3 = Vector3.ZERO
var positioning_quality: float = 1.0
## Whether the opponent's shot before forced this one (see ShotPressure)
var was_forced: bool = false


static func of(player: Player, forced: bool) -> OnlineHit:
	var hit := OnlineHit.new()
	hit.stroke = player.queued_stroke
	hit.positioning_quality = player.last_positioning_quality
	hit.was_forced = forced
	if player.ball:
		hit.ball_position = player.ball.global_position
		hit.ball_velocity = player.ball.velocity
		hit.ball_spin = player.ball.spin
	return hit


func to_floats() -> PackedFloat32Array:
	var contact: Vector3 = stroke.step.point if stroke.step else Vector3.ZERO
	var floats := PackedFloat32Array(
		[
			stroke.stroke_type,
			stroke.stroke_power,
			stroke.apex_height,
			stroke.disguise_time,
			stroke.step.bounces if stroke.step else -1,
			positioning_quality,
			was_forced,
		]
	)
	for vector: Vector3 in [stroke.stroke_target, contact, ball_position, ball_velocity, ball_spin]:
		floats.append_array([vector.x, vector.y, vector.z])
	floats.append(stroke.stroke_spin.x)
	floats.append(stroke.stroke_spin.y)
	return floats


## Null if `floats` are no hit.
static func from_floats(floats: PackedFloat32Array) -> OnlineHit:
	if floats.size() != SIZE or not Array(floats).all(is_finite):
		return null
	if not Stroke.StrokeType.values().has(int(floats[0])):
		return null
	var hit := OnlineHit.new()
	hit.stroke.stroke_type = int(floats[0]) as Stroke.StrokeType
	hit.stroke.stroke_power = floats[1]
	hit.stroke.apex_height = floats[2]
	hit.stroke.disguise_time = floats[3]
	hit.positioning_quality = floats[5]
	hit.was_forced = floats[6] > 0.5
	var vectors: Array[Vector3] = []
	for i in range(7, 22, 3):
		vectors.append(Vector3(floats[i], floats[i + 1], floats[i + 2]))
	hit.stroke.stroke_target = vectors[0]
	hit.stroke.intended_stroke_target = vectors[0]
	if floats[4] >= 0.0:
		hit.stroke.step = TrajectoryStep.new(vectors[1], 0.0, int(floats[4]))
	hit.ball_position = vectors[2]
	hit.ball_velocity = vectors[3]
	hit.ball_spin = vectors[4]
	hit.stroke.stroke_spin = Vector3(floats[22], floats[23], 0.0)
	return hit
