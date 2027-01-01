## How hitting the ball feels to a human player (editable in the inspector, see HumanShot): how long
## the button loads the pace, when to let it go, and what comes of both.
class_name HitFeel
extends Resource

@export_group("Load")
## Seconds the button is held for the full pace
@export_range(0.2, 2.0, 0.01, "suffix:s") var load_time: float = 0.8
## The same for a volley: a short punch, for which there is less time
@export_range(0.1, 2.0, 0.01, "suffix:s") var volley_load_time: float = 0.4
## Load from which on a shot goes for the point (see Stroke.Choice)
@export_range(0.0, 1.0, 0.01) var attack_load: float = 0.7

@export_group("Timing")
## Seconds before contact at which the button is best let go: the racket comes forward
@export_range(0.0, 0.3, 0.005, "suffix:s") var release_time: float = 0.12
## Seconds around it that are still clean, for a player with average timing (see
## ShotRisk.timing_window_curve)
@export_range(0.0, 0.2, 0.005, "suffix:s") var clean_time: float = 0.08
## Seconds too early and too late, beyond the clean ones, at which the timing is worst
@export_range(0.01, 1.0, 0.01, "suffix:s") var early_span: float = 0.3
@export_range(0.01, 0.3, 0.005, "suffix:s") var late_span: float = 0.035
## How far the worst timing turns a groundstroke off its aim: too early pulls it across the body,
## too late pushes it out. A volley, a smash or a drop shot turns by `touch_pull_share` of it.
@export_range(0.0, 30.0, 0.5, "suffix:°") var pull_degrees: float = 4.0
@export_range(0.0, 1.0, 0.01) var touch_pull_share: float = 0.5
## What clean timing (x) and the worst one (y) add to what a shot asks for, which decides how much
## it scatters (see BallLimits)
@export var timing_demand := Vector2(-0.1, 0.22)
## Added to what the ball allows by clean timing: with it a normal ball can be hit with full pace
@export_range(0.0, 1.0, 0.01) var clean_bonus: float = 0.5
## Timing quality a volley has at least, for which there is hardly time (not a drop volley)
@export_range(0.0, 1.0, 0.01) var volley_least: float = 0.7
## Error of the timing from which on it is what made a shot go wrong
@export_range(0.0, 1.0, 0.01) var mistimed: float = 0.4

# From no load (x) to the full one (y)
@export_group("Groundstroke by load")
## Share of the stroke's rally speed and attack pace (see HumanStrokes)
@export var speed := Vector2(0.62, 0.97)
@export var attack := Vector2(0.0, 0.75)
@export var spin := Vector2(1.0, 0.9)
## Height over the net cord
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var net_clearance := Vector2(0.75, 0.1)

@export_group("Groundstroke aim")
## Distance the aim keeps from the lines, however hard the ball is hit: the load does not move it
@export_range(0.0, 3.0, 0.05, "suffix:m") var line_margin: float = 0.7
## Kept from the baseline on top of it: tracked ATP groundstrokes land ~3.7 to 4.1 m inside it
@export_range(0.0, 3.0, 0.05, "suffix:m") var depth_margin: float = 0.6
## Depth of a shot without an aim (see ShotAim): ~8 m from the net
@export_range(-1.0, 1.0, 0.01) var neutral_depth: float = 0.08

@export_group("Played high")
## Share of the speed a ball played high keeps, its spin and its height over the net cord
@export_range(0.0, 1.0, 0.01) var high_speed: float = 0.95
@export_range(0.0, 2.0, 0.01) var high_spin: float = 1.15
@export_range(0.0, 4.0, 0.05, "suffix:m") var high_clearance: float = 1.3

@export_group("Volley, smash and drop shot by load")
## Share of the pace the player adds to a volley, and of what a ball above the net cord allows on
## top (see ContactQuality): the pace of the incoming ball comes back either way.
@export var volley_speed := Vector2(0.6, 1.3)
@export var volley_attack := Vector2(0.3, 1.7)
@export var smash_speed := Vector2(0.78, 1.1)
@export var smash_attack := Vector2(0.3, 1.4)
## A drop shot hit harder flies flatter and lands farther from the net, by this.
@export var drop_speed := Vector2(0.85, 1.3)
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var drop_deeper := Vector2(-0.6, 1.6)
## A drop shot or drop volley needs feel, which comes from the timing: the worst one sits up by this
## much over the net, goes this much longer and keeps this share of its backspin.
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var drop_mistimed_height: float = 2.2
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var drop_mistimed_longer: float = 6.0
@export_range(0.0, 1.0, 0.01) var drop_mistimed_spin: float = 0.0
## Share of the spin they get
@export_range(0.0, 2.0, 0.01) var touch_spin: float = 1.25
## Load a volley takes that is met below the net cord (x) and high above it (y), and a smash from
## deep in the court (x) and close to the net (y)
@export var volley_allows := Vector2(0.45, 1.0)
@export var smash_allows := Vector2(0.55, 1.0)
## How far beyond that one is fully overhit, and how much wider it spreads then
@export_range(0.05, 1.0, 0.01) var overhit_span: float = 0.6
@export_range(1.0, 5.0, 0.1) var overhit_spread: float = 2.6

# From no load (x) to the full one (y)
@export_group("Serve by load")
## Share of the full speed
@export var serve_speed := Vector2(0.86, 1.07)
## Radius it lands within and its chance to end in the net, served cleanly by an average server
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var serve_radius := Vector2(0.7, 2.3)
@export var serve_net_chance := Vector2(0.02, 0.3)
## What the least (x) and the most precise server (y) make of both
@export var serve_precision := Vector2(1.45, 0.75)
## How far below the cord a serve hits the net at most
@export_range(0.0, 1.0, 0.01, "suffix:m") var serve_net_miss: float = 0.3
## Share of both a cleanly timed serve has
@export_range(0.0, 1.0, 0.01) var serve_clean_risk: float = 0.6
## The button pressed too early sends a serve long by up to this, too late into the net with this
## chance more; both widen its radius by this share.
@export_range(0.0, 5.0, 0.1, "suffix:m") var serve_long: float = 1.5
@export_range(0.0, 1.0, 0.01) var serve_late_net_chance: float = 0.4
@export_range(0.0, 2.0, 0.01) var serve_mistimed_spread: float = 0.4
## Share of its speed, its radius and its chance to end in the net a serve played high keeps
@export_range(0.0, 1.0, 0.01) var serve_high_speed: float = 0.95
@export_range(0.0, 1.0, 0.01) var serve_high_risk: float = 0.45
## A serve landing this close to where it was aimed is perfect.
@export_range(0.0, 2.0, 0.05, "suffix:m") var perfect_serve: float = 0.5


## How the button let go (for a serve: pressed) `seconds` before contact is timed by a player whose
## clean time is `skill_scale` of the average: 0 is clean, -1 much too early, 1 much too late.
func timing(seconds: float, skill_scale: float) -> float:
	var late_by: float = release_time - seconds
	var beyond: float = maxf(absf(late_by) - clean_time * skill_scale, 0.0)
	if late_by < 0.0:
		return -minf(beyond / early_span, 1.0)
	return minf(beyond / late_span, 1.0)


## The value of `by_load` at `load` in [0, 1]
static func at(by_load: Vector2, load01: float) -> float:
	return lerpf(by_load.x, by_load.y, load01)
