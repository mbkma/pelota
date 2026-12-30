## Plays the warm-up before a match for a player, human or AI: hits every ball back through the
## middle (see WarmUp). The partner in a rally drill plays the same way, only that the drill says
## where to (see DrillRunner).
class_name WarmUpController
extends AiController

## Distance (m) behind the baseline the player goes back to after a stroke
const BEHIND_BASELINE: float = 1.2

## Whether the player hits the balls coming in; otherwise it only watches them
var returns_balls: bool = true
## Where (m, along x) the player goes back to after a stroke
var home_x: float = 0.0


func _ready() -> void:
	super()
	_strategy = WarmUpStrategy.new(player)


## Plays the next ball to `target`, `speed` (m/s) fast and `net_clearance` (m) over the net cord.
func aim_next(target: Vector3, speed: float, net_clearance: float) -> void:
	var plan := _strategy as WarmUpStrategy
	plan.target = target
	plan.speed = speed
	plan.net_clearance = net_clearance


func update(delta: float) -> void:
	if returns_balls:
		super(delta)


## Back to the middle of the baseline after a stroke.
func _on_player_ball_hit() -> void:
	_plays_at_net = false
	_recovering = true
	var depth: float = GameConstants.COURT_LENGTH_HALF + BEHIND_BASELINE
	player.move_to_defensive_position(Vector3(home_x, 0.0, depth * signf(player.global_position.z)))
	_reset_to_anticipation()
