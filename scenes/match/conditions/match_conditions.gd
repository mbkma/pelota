## The weather a match is played in: the wind, which carries the ball away, the heat, which tires
## the players, and the height above the sea, where the thin air slows the ball less. It is drawn
## for the venue (see Venue) before a match and saved with it. The wind blows a little differently
## in every point, but evenly through it, so that the players can judge the flight of the ball.
class_name MatchConditions
extends Resource

## Share of the wind the players allow for when they aim; the rest carries the ball off its target.
const JUDGED_SHARE: float = 0.65
## Strongest wind (m/s) down on the court, gusts included
const MAX_WIND: float = 7.0
## Wind of a day and of a point: factors of the usual wind, and how far (rad) it turns by the point
const DAY_WIND: Vector2 = Vector2(0.4, 1.5)
const POINT_WIND: Vector2 = Vector2(0.7, 1.3)
const POINT_TURN: float = 0.2
const INDOOR_TEMPERATURE: float = 20.0
## Spread (°C, standard deviation) of the temperature from day to day
const TEMPERATURE_SPREAD: float = 2.5
## At night it is cooler (°C) and calmer
const NIGHT_COOLING: float = 6.0
const NIGHT_WIND: float = 0.6
## Temperature (°C) at sea level of the air the ball flies through as measured (see Ball.AIR_DRAG)
const USUAL_TEMPERATURE: float = 20.0
const ABSOLUTE_ZERO: float = -273.15
## The air is thinner by the factor e this far (m) up.
const AIR_SCALE_HEIGHT: float = 8400.0
## Temperatures (°C) from which heat tires the players, and at which it does so fully: then
## running and strokes take more stamina, less comes back, and they sweat sooner.
const HEAT: Vector2 = Vector2(25.0, 40.0)
const HEAT_DRAIN: float = 1.4
const HEAT_RECOVERY: float = 0.75
const HEAT_SWEAT: float = 2.0
## Wind (m/s) too weak to be shown or to blame
const CALM_WIND: float = 0.6

## The conditions being played in, a calm and mild day at the sea unless set
static var current: MatchConditions:
	get:
		if not current:
			current = MatchConditions.new()
		return current

## Usual wind of the match (m/s), toward +x and +z of the court
@export var wind: Vector2 = Vector2.ZERO
@export var temperature: float = USUAL_TEMPERATURE
## Height above the sea (m)
@export var altitude: float = 0.0

## Factor and turn (rad) of the wind in this point
var _gust: float = 1.0
var _turn: float = 0.0


## The conditions of a match at `venue`; always the usual ones if the player wants no weather.
static func drawn_for(venue: Venue, at_night: bool) -> MatchConditions:
	var drawn := MatchConditions.new()
	if not GameplaySettings.has_weather():
		return drawn
	drawn.altitude = venue.altitude
	if venue.is_indoor:
		drawn.temperature = INDOOR_TEMPERATURE
		return drawn
	drawn.temperature = randfn(venue.temperature, TEMPERATURE_SPREAD)
	var speed: float = venue.wind * randf_range(DAY_WIND.x, DAY_WIND.y)
	if at_night:
		drawn.temperature -= NIGHT_COOLING
		speed *= NIGHT_WIND
	drawn.wind = Vector2.from_angle(randf() * TAU) * minf(speed, MAX_WIND)
	return drawn


## The wind blows anew, for the next point; with `gusts` as they say (the same on both computers of
## an online match).
func blow(gusts: RandomNumberGenerator = null) -> void:
	if gusts:
		_gust = gusts.randf_range(POINT_WIND.x, POINT_WIND.y)
		_turn = gusts.randfn(0.0, POINT_TURN)
	else:
		_gust = randf_range(POINT_WIND.x, POINT_WIND.y)
		_turn = randfn(0.0, POINT_TURN)
	emit_changed()


## The wind (m/s) the ball flies through in this point
func wind_now() -> Vector3:
	var blowing: Vector2 = (wind * _gust).rotated(_turn).limit_length(MAX_WIND)
	return Vector3(blowing.x, 0.0, blowing.y)


## The wind (m/s) the players aim for
func judged_wind() -> Vector3:
	return wind_now() * JUDGED_SHARE


func is_calm() -> bool:
	return wind_now().length() < CALM_WIND


## Density of the air as a share of the usual one: thinner high up and in the heat
func air_density() -> float:
	var usual: float = USUAL_TEMPERATURE - ABSOLUTE_ZERO
	return exp(-altitude / AIR_SCALE_HEIGHT) * usual / (temperature - ABSOLUTE_ZERO)


## Factors of the stamina the players use up, of what comes back, and of how fast they sweat
func stamina_drain() -> float:
	return lerpf(1.0, HEAT_DRAIN, _heat())


func stamina_recovery() -> float:
	return lerpf(1.0, HEAT_RECOVERY, _heat())


func sweating() -> float:
	return lerpf(1.0, HEAT_SWEAT, _heat())


## How hot it is, in [0, 1] (see HEAT)
func _heat() -> float:
	return clampf(inverse_lerp(HEAT.x, HEAT.y, temperature), 0.0, 1.0)
