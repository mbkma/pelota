## AI shot selection: plans the intent and lane of a shot from the situation and the player's
## play style, then builds the stroke.
class_name PointStrategy
extends RefCounted

## Wide of this share of the half width a serve or shot opens the other side for the next
const OPENING_WIDTH: float = 0.62

## What the player has learned about its opponent
var memory := OpponentMemory.new()

var _player: Player
## Side of the opponent's court the last shot opened for the next one (see
## AiPointContext.planned_side)
var _planned_side: float = 0.0
## Shots hit in the rally (see AiPointContext.shots_played)
var _shots_played: int = 0
## Situation the pending stroke was planned in
var _context: AiPointContext


func _init(player: Player) -> void:
	_player = player


## Stroke meeting the ball at `step`, or a serve when `step` is null.
func compute_stroke(step: TrajectoryStep) -> Stroke:
	_context = AiPointContext.new(_player, step, memory)
	_context.planned_side = _planned_side
	if _context.is_serve:
		_shots_played = 0
	_context.shots_played = _shots_played
	ShotPlanner.plan(_context)
	_log("AI", _context)
	return ShotExecutor.build_stroke(_context, ShotExecutor.choose_stroke_type(_context))


## Aims `stroke`, planned by the last compute_stroke, again from where the opponent stands now,
## keeping its stroke type and intent.
func reaim(stroke: Stroke) -> void:
	_context.observe_opponent()
	ShotPlanner.aim(_context)
	_log("AI commits", _context)
	stroke.take_shot_from(ShotExecutor.build_stroke(_context, stroke.stroke_type))


## The stroke planned last was hit to `target`: remembers what it was, and plans to play the next
## one into the court it opened.
func stroke_hit(target: Vector3) -> void:
	if not _context:
		return
	_shots_played += 1
	var side: float = signf(target.x)
	var pattern: StringName = (
		_context.serve_pattern(_context.serve_spot)
		if _context.is_serve
		else _context.lane_pattern(_context.target_lane)
	)
	memory.note_pattern(pattern, _context.opponent_side(side))
	var width: float = absf(target.x) / GameConstants.COURT_WIDTH_HALF
	_planned_side = -side if width >= OPENING_WIDTH and not _context.is_lob else 0.0


func point_played(won: bool) -> void:
	memory.note_point(won)
	_shots_played = 0
	_planned_side = 0.0


func _shot_label(context: AiPointContext) -> String:
	if context.is_drop:
		return " (drop shot)"
	if context.is_lob:
		return " (lob)"
	return " (angle)" if context.is_angle else ""


func _log(label: String, context: AiPointContext) -> void:
	var message: String = (
		(
			"%s | %s lane=%s%s | Stamina: %.2f | Ball: %.2f m/s@%.2fm"
			% [
				label,
				AiPointContext.ShotIntent.keys()[context.intent],
				AiPointContext.TargetLane.keys()[context.target_lane],
				_shot_label(context),
				context.player_stamina_ratio,
				context.incoming_ball_speed,
				context.ball_position.y,
			]
		)
		+ (
			" | Stretch: %.2f | Opponent out of position: %.2f | Chance: %.2f"
			% [
				context.stretch,
				context.opponent_out_of_position,
				context.opportunity,
			]
		)
	)
	DebugLogger.log(_player, message)
