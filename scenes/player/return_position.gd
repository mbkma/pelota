## Where a player waits for the opponent's serve, as far behind the baseline as it likes to (see
## PlayerData), and its step in as the opponent serves (see ReturnStyle).
class_name ReturnPosition
extends RefCounted

## A returner stands this much (m) wider for every meter it stands back: the angles of the serve
## open up behind the baseline.
const WIDENING: float = 0.12
## Depth (m) behind the baseline the marked return positions are meant for
const MARKED_DEPTH: float = 1.1
## A returner at most this far (m) from where it is to return walks there; from farther away it is
## put there.
const WALK_DISTANCE: float = 3.0
## The returner steps in this long (s) before the opponent hits the serve.
const STEP_IN_LEAD: float = 0.5

var _player: Player
## Where the player waits for the serve (null: it does not)
var _spot: Variant = null


func _init(player: Player) -> void:
	_player = player


## Where the player waits for a first or second serve on the side of the marked position `marker`.
func spot_for(marker: Vector3, is_second_serve: bool) -> Vector3:
	var data: PlayerData = _player.player_data
	var depth: float = data.second_return_depth if is_second_serve else data.first_return_depth
	depth += CourtSurface.current.return_depth
	var aside: float = absf(marker.x) + (depth - MARKED_DEPTH) * WIDENING
	return Vector3(
		aside * signf(marker.x) + _player.controller.get_return_lean(marker),
		marker.y,
		(GameConstants.COURT_LENGTH_HALF + depth) * signf(marker.z)
	)


## Sends the player to `spot`; from far away it is put there.
func take(spot: Vector3) -> void:
	if _player.global_position.distance_to(spot) > WALK_DISTANCE:
		_player.place_at(spot)
	else:
		_player.request_move_to(spot)
	_spot = spot


## The player waits for the serve where it has been moved to.
func leave() -> void:
	_spot = null


## Waiting for the serve on its own, the player steps in as the opponent swings.
func step_in() -> void:
	if _spot == null or not _player.is_awaiting_serve() or not is_stepping_in():
		return
	var style: ReturnStyle = _player.player_data.return_style
	var spot: Vector3 = _spot
	var ahead := Vector3(0.0, 0.0, -signf(spot.z))
	_player.request_move_to(spot + ahead * style.step_in)


## Whether the opponent is about to hit the serve.
func is_stepping_in() -> bool:
	return _player.opponent.get_seconds_to_contact() < STEP_IN_LEAD
