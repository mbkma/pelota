## Plays the warm-up before a match for a player, human or AI: hits every ball back through the
## middle, or serves when asked to (see WarmUp).
class_name WarmUpController
extends AiController

## Seconds the player bounces the ball before a serve
const WARM_UP_SERVE_DELAY: float = 1.4
## Distance (m) behind the baseline the player goes back to after a stroke
const BEHIND_BASELINE: float = 1.2

## Whether the player hits the balls coming in; otherwise it only watches them
var returns_balls: bool = true


func _ready() -> void:
	super()
	_strategy = WarmUpStrategy.new(player)


func request_serve() -> void:
	_current_phase = Phase.SERVING
	var stroke: Stroke = _strategy.compute_stroke(null)
	await get_tree().create_timer(WARM_UP_SERVE_DELAY, false).timeout
	_pending_stroke = stroke


func update(delta: float) -> void:
	if returns_balls:
		super(delta)


## Back to the middle of the baseline after a groundstroke.
func _on_player_ball_hit() -> void:
	_plays_at_net = false
	_recovering = true
	if player.queued_stroke.stroke_type != Stroke.StrokeType.SERVE:
		var depth: float = GameConstants.COURT_LENGTH_HALF + BEHIND_BASELINE
		player.move_to_defensive_position(
			Vector3(0.0, 0.0, depth * signf(player.global_position.z))
		)
	_reset_to_anticipation()
