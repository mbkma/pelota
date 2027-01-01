## Pace and spin of the strokes and serves a human player hits, by its skills and before the load
## changes them (see HumanShot). The ranges go from the weakest to the best stroke.
class_name HumanStrokes
extends Resource

enum ServeType {
	FLAT,
	SLICE,
	KICK,
}

## Share of a stroke's spin a player without and with full spin skill gets on the ball
const SPIN_SKILL_SHARE: Vector2 = Vector2(0.6, 1.1)

## How much more the difference between a skill and that of an average professional counts than the
## skill itself: training shows in the pace of the strokes.
const SKILL_CONTRAST: float = 2.4
const AVERAGE_SKILL: float = 0.78

# Rally speed, before the share of the load: Hawk-Eye tracking of the Australian Open has rally
# balls cross the net ~0.55 m above the cord and peak at ~1.7 m, which takes ~125-130 km/h off the
# racket with moderate topspin. A backhand is slower, ~108 km/h in ATP tracking.
@export_group("Rally speed")
@export_custom(PROPERTY_HINT_NONE, "suffix:m/s") var forehand_speed := Vector2(33.0, 38.0)
@export_custom(PROPERTY_HINT_NONE, "suffix:m/s") var backhand_speed := Vector2(29.0, 33.5)
@export_custom(PROPERTY_HINT_NONE, "suffix:m/s") var slice_speed := Vector2(22.0, 26.0)
@export_custom(PROPERTY_HINT_NONE, "suffix:m/s") var drop_shot_speed := Vector2(9.0, 13.0)

## Counts for the stamina a lob takes: how fast it flies follows from its height.
@export_custom(PROPERTY_HINT_NONE, "suffix:m/s") var lob_speed: float = 16.0

# Attack pace on top, by the load. Touch shots have none.
@export_group("Attack pace")
@export_custom(PROPERTY_HINT_NONE, "suffix:m/s") var forehand_attack := Vector2(7.0, 10.0)
@export_custom(PROPERTY_HINT_NONE, "suffix:m/s") var backhand_attack := Vector2(6.0, 9.0)
@export_custom(PROPERTY_HINT_NONE, "suffix:m/s") var slice_attack: float = 4.0

@export_group("Serve")
## Share of the flat serve speed (GameConstants.SERVE_SPEED) per serve type:
## on average ~187 km/h flat, 168 km/h slice and 153 km/h kick.
@export var serve_speed_share: Dictionary[ServeType, float] = {
	ServeType.FLAT: 1.0,
	ServeType.SLICE: 0.9,
	ServeType.KICK: 0.82,
}
## Spin per serve type for a right-handed player (x: sidespin, y: topspin).
@export var serve_spin: Dictionary[ServeType, Vector3] = {
	ServeType.FLAT: Vector3(0.15, 0.38, 0.0),
	ServeType.SLICE: Vector3(0.58, 0.22, 0.0),
	ServeType.KICK: Vector3(-0.3, 0.8, 0.0),
}
## Speed factor of a second serve
@export_range(0.5, 1.0, 0.01) var second_serve_speed_factor: float = 0.94


## The stroke `player` meets the ball with at `step` after pressing `action`. A ball taken before
## the bounce is volleyed (a drop shot becomes a drop volley).
func create_rally_stroke(
	player: Player, step: TrajectoryStep, action: InputDevice.Action, is_forehand: bool
) -> Stroke:
	var stroke := Stroke.new()
	stroke.step = step
	var is_drop: bool = action == InputDevice.Action.DROP_SHOT
	if step.is_smash_contact():
		_set_smash(stroke, player.stats)
	elif step.is_volley_contact():
		if is_drop:
			_set_drop_volley(stroke, player.stats, is_forehand)
		else:
			_set_volley(stroke, player.stats, is_forehand)
	elif is_drop:
		_set_drop_shot(stroke, player, is_forehand)
	elif action == InputDevice.Action.LOB:
		_set_lob(stroke, is_forehand)
	elif action == InputDevice.Action.SLICE:
		_set_slice(stroke, player.stats, is_forehand)
	elif is_forehand:
		_set_forehand(stroke, player.stats)
	else:
		_set_backhand(stroke, player.stats)
	stroke.stroke_spin.y *= _spin_share(player, stroke.stroke_type)
	return stroke


## Speed (km/h) of a fully loaded rally stroke, forehand or backhand, by `skill01`
func full_stroke_speed(is_backhand: bool, skill01: float) -> float:
	var rally: Vector2 = backhand_speed if is_backhand else forehand_speed
	var attack: Vector2 = backhand_attack if is_backhand else forehand_attack
	var feel: HitFeel = HumanShot.FEEL
	return (
		(
			_pace_by_skill(rally, skill01) * feel.speed.y
			+ _pace_by_skill(attack, skill01) * feel.attack.y
		)
		* 3.6
	)


## Speed (km/h) of a fully loaded flat first serve by `skill01`
func full_serve_speed(skill01: float) -> float:
	return _by_skill(GameConstants.SERVE_SPEED, skill01) * HumanShot.FEEL.serve_speed.y * 3.6


## The serve of `player`; the second serve is slower.
func create_serve(player: Player, type: ServeType) -> Stroke:
	var stroke := Stroke.new()
	stroke.stroke_type = Stroke.StrokeType.SERVE
	stroke.serve_type = type
	stroke.stroke_power = (
		_by_skill(GameConstants.SERVE_SPEED, player.stats.serve_power01()) * serve_speed_share[type]
	)
	if player.session.is_second_serve():
		stroke.stroke_power *= second_serve_speed_factor
	stroke.intended_stroke_power = stroke.stroke_power

	stroke.stroke_spin = serve_spin[type]
	match type:
		ServeType.SLICE:
			stroke.stroke_spin *= _spin_share(player, Stroke.StrokeType.BACKHAND_SLICE)
		ServeType.KICK:
			stroke.stroke_spin *= _spin_share(player, Stroke.StrokeType.FOREHAND)
	if player.player_data.is_left_handed():
		stroke.stroke_spin.x *= -1.0
	return stroke


## A volley is a short punch with backspin; volley skill sets its own pace, the incoming pace and
## the contact height do the rest (see ContactQuality).
func _set_volley(stroke: Stroke, stats: PlayerRuntimeStats, is_forehand: bool) -> void:
	stroke.stroke_type = (
		Stroke.StrokeType.FOREHAND_VOLLEY if is_forehand else Stroke.StrokeType.BACKHAND_VOLLEY
	)
	stroke.stroke_power = _pace_by_skill(GameConstants.VOLLEY_PUNCH_SPEED, stats.volley01())
	stroke.attack_power = GameConstants.VOLLEY_PUT_AWAY_PACE
	stroke.stroke_spin = GameConstants.VOLLEY_SPIN


## A smash is hit like a serve; how well the ball is met decides what comes of its pace.
func _set_smash(stroke: Stroke, stats: PlayerRuntimeStats) -> void:
	stroke.stroke_type = Stroke.StrokeType.SMASH
	stroke.stroke_power = _pace_by_skill(GameConstants.SMASH_SPEED, stats.volley01())
	stroke.attack_power = _pace_by_skill(GameConstants.SMASH_ATTACK, stats.serve_power01())
	stroke.stroke_spin = GameConstants.SMASH_SPIN


## A lob starts as a high defensive one; loading it makes it lower, with topspin (see
## HumanShot).
func _set_lob(stroke: Stroke, is_forehand: bool) -> void:
	stroke.stroke_type = (
		Stroke.StrokeType.FOREHAND_LOB if is_forehand else Stroke.StrokeType.BACKHAND_LOB
	)
	stroke.stroke_power = lob_speed
	stroke.apex_height = GameConstants.LOB_APEX.x
	stroke.stroke_spin = Vector3(0.0, GameConstants.LOB_SPIN.x, 0.0)


func _set_drop_volley(stroke: Stroke, stats: PlayerRuntimeStats, is_forehand: bool) -> void:
	stroke.stroke_type = (
		Stroke.StrokeType.FOREHAND_DROP_VOLLEY
		if is_forehand
		else Stroke.StrokeType.BACKHAND_DROP_VOLLEY
	)
	stroke.stroke_power = _by_skill(GameConstants.DROP_VOLLEY_SPEED, stats.volley01())
	stroke.stroke_spin = GameConstants.DROP_VOLLEY_SPIN


func _set_drop_shot(stroke: Stroke, player: Player, is_forehand: bool) -> void:
	stroke.stroke_type = (
		Stroke.StrokeType.FOREHAND_DROP_SHOT
		if is_forehand
		else Stroke.StrokeType.BACKHAND_DROP_SHOT
	)
	var touch: float = player.stats.spin_control01(stroke.stroke_type, player.get_stamina_ratio())
	stroke.stroke_power = _by_skill(drop_shot_speed, touch)
	stroke.stroke_spin = GameConstants.DROP_SHOT_SPIN


func _set_forehand(stroke: Stroke, stats: PlayerRuntimeStats) -> void:
	var skill: float = stats.shot_side_skill01(false)
	stroke.stroke_type = Stroke.StrokeType.FOREHAND
	stroke.stroke_power = _pace_by_skill(forehand_speed, skill)
	stroke.attack_power = _pace_by_skill(forehand_attack, skill)
	stroke.stroke_spin = GameConstants.FOREHAND_SPIN


func _set_backhand(stroke: Stroke, stats: PlayerRuntimeStats) -> void:
	var skill: float = stats.shot_side_skill01(true)
	stroke.stroke_type = Stroke.StrokeType.BACKHAND
	stroke.stroke_power = _pace_by_skill(backhand_speed, skill)
	stroke.attack_power = _pace_by_skill(backhand_attack, skill)
	stroke.stroke_spin = GameConstants.BACKHAND_SPIN


## A slice stays low and flies slowly, which wins time; on the forehand it is the shot for a ball
## barely reached, or for blocking back a hard serve.
func _set_slice(stroke: Stroke, stats: PlayerRuntimeStats, is_forehand: bool) -> void:
	stroke.stroke_type = (
		Stroke.StrokeType.FOREHAND_SLICE if is_forehand else Stroke.StrokeType.BACKHAND_SLICE
	)
	stroke.stroke_power = _pace_by_skill(slice_speed, stats.shot_side_skill01(not is_forehand))
	stroke.attack_power = slice_attack
	stroke.stroke_spin = (
		GameConstants.FOREHAND_SLICE_SPIN if is_forehand else GameConstants.BACKHAND_SLICE_SPIN
	)


## Share of the spin of a stroke of `stroke_type` `player` gets on the ball by its spin skill.
static func _spin_share(player: Player, stroke_type: Stroke.StrokeType) -> float:
	return _by_skill(
		SPIN_SKILL_SHARE, player.stats.spin_control01(stroke_type, player.get_stamina_ratio())
	)


static func _by_skill(speed_range: Vector2, skill: float) -> float:
	return lerpf(speed_range.x, speed_range.y, skill)


## The pace of `speed_range` a stroke of `skill` has (see SKILL_CONTRAST).
static func _pace_by_skill(speed_range: Vector2, skill: float) -> float:
	var contrast: float = AVERAGE_SKILL + (skill - AVERAGE_SKILL) * SKILL_CONTRAST
	return _by_skill(speed_range, clampf(contrast, 0.0, 1.15))
