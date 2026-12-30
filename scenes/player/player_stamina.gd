## Stamina of a player: running and strokes use it up, standing still brings it back, but over a
## long match less and less of it (see freshness). Heat makes it all harder (see MatchConditions).
class_name PlayerStamina
extends RefCounted

const STROKE_COST_BASE: float = 5.5
const MOVE_DRAIN_BASE: float = 6.0
## Freshness the player loses with all of its stamina used up once, and the least that is left
const WEAR: float = 0.005
const MIN_FRESHNESS: float = 0.35
## How much faster stamina comes back between the points than in a rally: the breaks are much
## shorter than on the tour
const BREAK_RECOVERY: float = 1.7

## Share in [0, 1] of the stamina that still comes back between the points: it falls with the work
## of the match.
var freshness: float = 1.0

var _stats: PlayerRuntimeStats
var _stamina: float


func _init(stats: PlayerRuntimeStats, start_freshness: float = 1.0) -> void:
	_stats = stats
	freshness = start_freshness
	_stamina = stats.stamina_capacity() * freshness


## Share in [0, 1] of the stamina left.
func ratio() -> float:
	return _stamina / _stats.stamina_capacity()


## Sets the share in [0, 1] of the stamina left.
func set_ratio(share: float) -> void:
	_stamina = _stats.stamina_capacity() * share


## Runs for `delta` seconds at `speed_share` of the player's base top speed.
func drain_running(speed_share: float, delta: float) -> void:
	var drain_rate: float = (
		MOVE_DRAIN_BASE
		* clampf(speed_share, 0.0, 1.4)
		* lerpf(1.25, 0.65, _stats.stamina_preservation())
	)
	_change(-drain_rate * delta)


func recover(delta: float, is_break: bool = false) -> void:
	_change(
		(
			_stats.stamina_recovery_rate()
			* lerpf(0.8, 1.2, ratio())
			* MatchConditions.current.stamina_recovery()
			* (BREAK_RECOVERY if is_break else 1.0)
			* delta
		)
	)


func drain_stroke(stroke: Stroke) -> void:
	var stroke_load: float = clampf(stroke.stroke_power / 36.0, 0.0, 1.4)
	var topspin_load: float = clampf(absf(stroke.stroke_spin.y) / 12.0, 0.0, 1.0)
	_change(
		-(
			STROKE_COST_BASE
			* (0.85 + stroke_load * 0.9 + topspin_load * 0.35)
			* lerpf(1.2, 0.75, _stats.stamina_preservation())
		)
	)


func _change(amount: float) -> void:
	var capacity: float = _stats.stamina_capacity()
	if amount < 0.0:
		amount *= MatchConditions.current.stamina_drain()
		var worn: float = freshness + WEAR * amount / capacity
		freshness = maxf(worn, minf(freshness, MIN_FRESHNESS))
	_stamina = clampf(_stamina + amount, 0.0, capacity * freshness)
