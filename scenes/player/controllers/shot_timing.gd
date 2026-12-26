## How well a human player times the stroke button against the moment the racket meets the ball,
## for shots and serves (see HumanController).
class_name ShotTiming
extends RefCounted


## Timing quality in [0, 1] of `seconds_to_contact`: 1 within the perfect window before contact,
## falling to 0 at `earliest` seconds before contact. The timing stat of `player` scales the
## `perfect_window` (see ShotRisk.timing_window_curve).
static func quality(
	player: Player, seconds_to_contact: float, perfect_window: float, earliest: float
) -> float:
	var skill: float = player.stats.timing01(player.get_stamina_ratio())
	var window: float = perfect_window * HumanController.SHOT_RISK.timing_window_curve.sample(skill)
	window *= GameplaySettings.get_timing_window_scale()
	var early_by: float = seconds_to_contact - window
	return 1.0 - clampf(early_by / (earliest - window), 0.0, 1.0)


## Effect of the timing `timing_quality`: `perfect` for perfect timing, otherwise from
## `below_perfect.x` at the worst timing to `below_perfect.y` just outside the perfect window.
static func effect(timing_quality: float, below_perfect: Vector2, perfect: float) -> float:
	if timing_quality >= 1.0:
		return perfect
	return lerpf(below_perfect.x, below_perfect.y, timing_quality)
