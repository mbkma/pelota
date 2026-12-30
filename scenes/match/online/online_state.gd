## What the opponent of an online match has to know about a player many times a second (see
## OnlineLink): where it is, how it moves and which stroke it is about to play. Lost ones do not
## matter, the next one comes soon.
class_name OnlineState
extends RefCounted

const NO_STROKE: int = -1
const SIZE: int = 13

## How often the players have been put somewhere in the match and how many balls the player has hit,
## to know a state from before that
var placements: int = 0
var hits: int = 0
var position: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var stamina: float = 1.0
## The Stroke.StrokeType the player goes for, and where it will meet the ball
var stroke_type: int = NO_STROKE
var contact: Vector3 = Vector3.ZERO
var contact_bounces: int = 0


## The state of `player`, which has hit `hit_count` balls and been placed `placement_count` times.
static func of(player: Player, placement_count: int, hit_count: int) -> OnlineState:
	var state := OnlineState.new()
	state.placements = placement_count
	state.hits = hit_count
	state.position = player.global_position
	state.velocity = player.velocity
	state.stamina = player.get_stamina_ratio()
	var stroke: Stroke = player.queued_stroke
	if stroke and stroke.step:
		state.stroke_type = stroke.stroke_type
		state.contact = stroke.step.point
		state.contact_bounces = stroke.step.bounces
	return state


func to_floats() -> PackedFloat32Array:
	return PackedFloat32Array(
		[
			placements,
			hits,
			position.x,
			position.y,
			position.z,
			velocity.x,
			velocity.z,
			stamina,
			stroke_type,
			contact.x,
			contact.y,
			contact.z,
			contact_bounces,
		]
	)


## Null if `floats` are no state.
static func from_floats(floats: PackedFloat32Array) -> OnlineState:
	if floats.size() != SIZE or not Array(floats).all(is_finite):
		return null
	var state := OnlineState.new()
	state.placements = int(floats[0])
	state.hits = int(floats[1])
	state.position = Vector3(floats[2], floats[3], floats[4])
	state.velocity = Vector3(floats[5], 0.0, floats[6])
	state.stamina = clampf(floats[7], 0.0, 1.0)
	state.stroke_type = int(floats[8])
	state.contact = Vector3(floats[9], floats[10], floats[11])
	state.contact_bounces = int(floats[12])
	if state.stroke_type != NO_STROKE and not Stroke.StrokeType.values().has(state.stroke_type):
		return null
	return state


## The stroke the player goes for, null for none.
func create_stroke() -> Stroke:
	if stroke_type == NO_STROKE:
		return null
	var stroke := Stroke.new()
	stroke.stroke_type = stroke_type as Stroke.StrokeType
	stroke.step = TrajectoryStep.new(contact, 0.0, contact_bounces)
	return stroke
