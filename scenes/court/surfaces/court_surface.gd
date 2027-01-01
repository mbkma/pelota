## What a court is made of: how the ball bounces off it, how players run and slide on it, how it
## looks and sounds, and what it does to the tactics and the simulated matches. The surfaces are
## hard.tres, clay.tres and grass.tres beside this script; a match is played on `current`.
class_name CourtSurface
extends Resource

enum Type { HARD, CLAY, GRASS }

const PATHS: Dictionary[Type, String] = {
	Type.HARD: "res://scenes/court/surfaces/hard.tres",
	Type.CLAY: "res://scenes/court/surfaces/clay.tres",
	Type.GRASS: "res://scenes/court/surfaces/grass.tres",
}
## What a faster court of the same kind does to the tactics, for each share it is faster by: how
## much more the CPU attacks, and how many more points the server wins in simulated matches. How
## much farther (m) back players wait for a serve for each share it bounces higher by. All follow
## from the differences between hard court, clay and grass.
const FAST_ATTACK: float = 1.5
const FAST_SERVE_POINTS: float = 0.16
const HIGH_BOUNCE_DEPTH: float = 5.0
## What courts are called up to a share of the speed kept, and up to a bounce of a fast ball
const SPEED_NAMES: Dictionary[float, String] = {
	0.495: "Slow court",
	0.56: "Medium slow court",
	0.625: "Medium pace court",
	0.68: "Medium fast court",
	1.0: "Fast court",
}
const BOUNCE_NAMES: Dictionary[float, String] = {
	0.575: "Low bounce",
	0.622: "Medium bounce",
	1.0: "High bounce",
}

## The surface being played on, a hard court unless set
static var current: CourtSurface:
	get:
		if not current:
			current = of_type(Type.HARD)
		return current

@export var type: Type = Type.HARD
@export var display_name: String = "Hard Court"
## Color of the surface in the menus
@export var color: Color = Color.WHITE

@export_group("Bounce")
## Share of the vertical speed kept by a bounce: a gentle one, and one of the speed
## Ball.BOUNCE_HARD_IMPACT_SPEED or more. More makes the ball bounce higher.
@export_range(0.3, 1.0, 0.01) var restitution_soft: float = 0.78
@export_range(0.3, 1.0, 0.01) var restitution_hard: float = 0.6
## Share of the speed along the court kept by a bounce. More makes the court faster.
@export_range(0.3, 1.0, 0.01) var speed_retention: float = 0.6
## How much higher full topspin makes the ball bounce, and how much lower full backspin
@export_range(0.0, 0.6, 0.01) var topspin_lift: float = 0.2
@export_range(0.0, 0.6, 0.01) var backspin_drop: float = 0.2
## Speed (m/s) full topspin adds to a fast ball, and full sidespin gives it sideways
@export_range(0.0, 3.0, 0.05, "suffix:m/s") var forward_kick: float = 0.8
@export_range(0.0, 5.0, 0.05, "suffix:m/s") var side_kick: float = 2.0
@export_range(0.5, 5.0, 0.1, "suffix:m/s²") var roll_deceleration: float = 1.5

@export_group("Movement")
## Grip of the shoes: factors of how fast players speed up and brake
@export_range(0.5, 1.2, 0.01) var acceleration_factor: float = 1.0
@export_range(0.3, 1.2, 0.01) var braking_factor: float = 1.0
## Speed from which a player braking for a stroke slides rather than steps
@export_range(0.5, 6.0, 0.1, "suffix:m/s") var slide_speed: float = 2.2
## Seconds before and after contact between which a player may slide
@export var slide_times: Vector2 = Vector2(-0.3, 0.7)

@export_group("Tactics")
## How much farther (m) behind the baseline players wait for a serve
@export_range(-2.0, 3.0, 0.1, "suffix:m") var return_depth: float = 0.0
## Factor of how often the CPU attacks
@export_range(0.3, 2.0, 0.05) var attack_factor: float = 1.0
## Share of the points the server wins between equal players in simulated matches
@export_range(0.5, 0.8, 0.005) var serve_point_chance: float = 0.64
## Stats that count for more on this surface (names of PlayerStatsProfile) in simulated matches,
## and how many stat points a player gains for each point these are above its others
@export var specialist_stats: Array[StringName] = []
@export_range(0.0, 1.0, 0.05) var specialist_weight: float = 0.0

@export_group("Look")
@export var court_material: Material
@export var line_material: Material
## Around the court
@export var surround_material: Material
## Whether the slogan painted beside the court shows
@export var shows_paint: bool = true
## Color of the marks balls, sliding shoes and steps leave; transparent for none
@export var mark_color: Color = Color.TRANSPARENT
@export var slide_mark_color: Color = Color.TRANSPARENT
@export var step_mark_color: Color = Color.TRANSPARENT
## Color of the clay all of them leave on the white lines; transparent if they look the same there
@export var line_mark_color: Color = Color.TRANSPARENT
## How much lighter than the mark (times its color) the loose ground is that it pushes up
@export_range(0.0, 8.0, 0.1) var loose_lightness: float = 0.9
## Color of the dust they kick up; transparent for none
@export var dust_color: Color = Color.TRANSPARENT
## Materials that change as the court is worn down in a match, and how worn (0 to 1) it is at the
## start and in the end
@export var worn_materials: Array[ShaderMaterial] = []
@export var wear: Vector2 = Vector2(0.4, 1.0)
## Color of the dirt on the players' clothes and legs, and how dirty (0 to 1) they get at most
@export var dirt_color: Color = Color(0.3, 0.28, 0.26)
@export_range(0.0, 1.0, 0.05) var dirtiness: float = 0.0

@export_group("Sound")
@export var bounce_sound: AudioStream
@export var step_sound: AudioStream
## A foot that slides, and one that brakes or turns (none: sounds like one that slides)
@export var slide_sound: AudioStream
@export var scuff_sound: AudioStream
@export_range(-30.0, 10.0, 0.5, "suffix:dB") var slide_db: float = -7.0


static func of_type(surface_type: Type) -> CourtSurface:
	return load(PATHS[surface_type])


static func all() -> Array[CourtSurface]:
	var surfaces: Array[CourtSurface] = []
	for surface_type in PATHS:
		surfaces.append(of_type(surface_type))
	return surfaces


## A court of this surface that is `speed` times as fast and bounces `bounce` times as high (see
## Venue).
func tuned(speed: float, bounce: float) -> CourtSurface:
	var court: CourtSurface = duplicate()
	court.speed_retention *= speed
	court.restitution_soft *= bounce
	court.restitution_hard *= bounce
	court.attack_factor *= 1.0 + FAST_ATTACK * (speed - 1.0)
	court.serve_point_chance += FAST_SERVE_POINTS * (speed - 1.0)
	court.return_depth += HIGH_BOUNCE_DEPTH * (bounce - 1.0)
	return court


## How fast it is and how high it bounces, in words ("Slow court  |  High bounce")
func play_text() -> String:
	return (
		"%s  |  %s"
		% [_name_of(speed_retention, SPEED_NAMES), _name_of(restitution_hard, BOUNCE_NAMES)]
	)


static func _name_of(value: float, names: Dictionary[float, String]) -> String:
	for limit in names:
		if value <= limit:
			return TranslationServer.translate(names[limit])
	return ""


## Share of the vertical speed kept by a bounce at `impact_speed` (m/s, downward) with the vertical
## spin `topspin` in [-1, 1].
func restitution(impact_speed: float, topspin: float) -> float:
	var kept: float = lerpf(
		restitution_soft,
		restitution_hard,
		clampf(impact_speed / Ball.BOUNCE_HARD_IMPACT_SPEED, 0.0, 1.0)
	)
	return kept * (1.0 + topspin * (topspin_lift if topspin > 0.0 else backspin_drop))


## How many stat points a player with `stats` plays better on this surface than its stats say,
## below 0 for worse.
func specialist_bonus(stats: PlayerStatsProfile) -> float:
	if specialist_stats.is_empty():
		return 0.0
	var special: float = 0.0
	for stat in specialist_stats:
		special += stats.get(stat)
	return (special / specialist_stats.size() - stats.average()) * specialist_weight
