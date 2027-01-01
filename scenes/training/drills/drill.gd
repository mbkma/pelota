## A training drill: which balls the player gets, what to do with them and the points it takes for
## each medal. Edit the drills in the inspector (scenes/training/drills); DrillRunner plays them.
## Places on the court are given as seen by the player: x to the right of the middle, y the distance
## from the net.
class_name Drill
extends Resource

enum Kind {
	## The ball machine feeds balls
	MACHINE,
	## The player serves, from both sides in turn
	SERVE,
	## A partner serves, from both sides in turn
	RETURN,
	## The ball machine feeds balls and a partner at the net cuts off what it reaches
	PASSING,
	## The ball machine feeds a ball and a partner rallies with the player: see `steps`
	RALLY,
	## The player serves, from both sides in turn, and a partner returns: see `steps`
	SERVE_RALLY,
	## Rallies with a partner that go on as long as the player likes (see PartnerRunner)
	HITTING,
	## A game to `target_points` with a partner, begun by a feed of the player (see PartnerRunner)
	POINTS,
}

## The stroke that counts
enum Shot {
	ANY,
	VOLLEY,
	SMASH,
	LOB,
	SLICE,
	## High and heavy over the net
	HIGH,
	## Any topspin shot but an attack
	RALLY,
	ATTACK,
	DROP,
}

enum Medal { NONE, BRONZE, SILVER, GOLD }

## Name the best result is saved under; keep it when the drill is renamed
@export var id: StringName
@export var title: String
## What to do
@export_multiline var goal: String
## How to do it best
@export_multiline var tip: String
@export var kind: Kind = Kind.MACHINE
@export var shot: Shot = Shot.ANY
## Balls, or rallies of a rally drill
@export_range(1, 30) var balls: int = 10

@export_group("Feed")
## Where the player starts
@export var start: Vector2 = Vector2(0.0, 12.5)
## Where the machine stands on the other side
@export var machine: Vector2 = Vector2(0.0, 13.5)
## Where the machine's balls bounce, in turn
@export var bounces: PackedVector2Array = PackedVector2Array([Vector2(0.0, 8.0)])
## How far (m) around that they scatter
@export_range(0.0, 3.0, 0.05, "suffix:m") var scatter: float = 0.4
## Speed the balls leave the machine with, at least and at most
@export_custom(PROPERTY_HINT_NONE, "suffix:m/s") var speed := Vector2(18.0, 22.0)
## Spin of the balls (x: sidespin, y: topspin (+) / backspin (-)), each in [-1, 1]
@export var spin: Vector3 = Vector3(0.0, 0.5, 0.0)
## Height the balls rise to; 0 for flat balls
@export_range(0.0, 12.0, 0.1, "suffix:m") var lob_height: float = 0.0

@export_group("Zones")
## The mats to hit on the other side, from the corner that is nearest to the net and farthest left.
## Those of a serve or return drill are for the balls from the right side; from the left side they
## lie mirrored.
@export var zones: Array[Rect2] = []
## Whether one zone counts after the other instead of all of them
@export var zones_in_turn: bool = false

@export_group("Rally")
## The strokes of a rally, one after the other, each with a zone of its own; the rally ends with the
## last one or with a mistake
@export var steps: Array[DrillStep] = []
## Points on top for a rally played to its end
@export_range(0, 10) var finish_points: int = 3

@export_group("Partner")
## Points that win the game with a partner
@export_range(1, 30) var target_points: int = 10
## Height the balls played to each other pass the net cord by
@export_range(0.1, 2.0, 0.05, "suffix:m") var feed_clearance: float = 0.7

@export_group("Reading the ball")
## The good answers to the balls; only they bring the points of a zone
@export var choices: Array[DrillChoice] = []
## Why the other answers are none
@export_multiline var wrong_choice: String
## Drills whose balls come mixed up, in place of own ones: where to hit is not shown then
@export var mix: Array[Drill] = []

@export_group("Points")
@export var in_points: int = 1
@export var zone_points: int = 3
## Points on top for a perfectly timed ball that counts
@export var perfect_points: int = 1
## Points for bronze, silver and gold
@export var medals: Vector3i = Vector3i(10, 18, 26)


## The medal for `points`
func medal_for(points: int) -> Medal:
	if is_partner_practice():
		return Medal.NONE
	if points >= medals.z:
		return Medal.GOLD
	if points >= medals.y:
		return Medal.SILVER
	if points >= medals.x:
		return Medal.BRONZE
	return Medal.NONE


## Points `medal` takes
func points_for(medal: Medal) -> int:
	return 0 if medal == Medal.NONE else medals[medal - 1]


## `points` as text
static func points_text(points: int) -> String:
	return (
		TranslationServer.translate("1 point")
		if points == 1
		else TranslationServer.translate("%d points") % points
	)


func max_points() -> int:
	if is_rally():
		return balls * (steps.size() * (zone_points + perfect_points) + finish_points)
	var has_targets: bool = zones or choices or mix
	return balls * ((zone_points if has_targets else in_points) + perfect_points)


## Whether `stroke` is a `shot`
static func is_shot(shot_asked: Shot, stroke: Stroke) -> bool:
	var is_topspin: bool = not (
		stroke.is_volley() or stroke.is_slice() or stroke.is_drop() or stroke.is_lob()
	)
	match shot_asked:
		Shot.VOLLEY:
			return stroke.is_volley()
		Shot.SMASH:
			return stroke.is_smash()
		Shot.LOB:
			return stroke.is_lob()
		Shot.SLICE:
			return stroke.is_slice()
		Shot.DROP:
			return stroke.is_drop()
		Shot.HIGH:
			return is_topspin and stroke.choice == Stroke.Choice.HIGH
		Shot.RALLY:
			return is_topspin and stroke.choice != Stroke.Choice.ATTACK
	return shot_asked == Shot.ANY or (is_topspin and stroke.choice == Stroke.Choice.ATTACK)


## Whether it is played with a partner for no medal (see PartnerRunner)
func is_partner_practice() -> bool:
	return kind == Kind.HITTING or kind == Kind.POINTS


## Whether the player and a partner play rallies
func is_rally() -> bool:
	return kind == Kind.RALLY or kind == Kind.SERVE_RALLY


## Stroke `step_index` of rally `index`
func step(index: int, step_index: int) -> DrillStep:
	var asked: DrillStep = steps[step_index]
	if kind == Kind.SERVE_RALLY and not is_from_right(index):
		return asked.mirrored()
	return asked


## "8 balls" or "8 rallies", and what they can bring
func size_text() -> String:
	if kind == Kind.HITTING:
		return TranslationServer.translate("As long as you like")
	if kind == Kind.POINTS:
		return TranslationServer.translate("The first to %d points wins") % target_points
	var text: String = (
		TranslationServer.translate("%d rallies, at most %d points")
		if is_rally()
		else TranslationServer.translate("%d balls, at most %d points")
	)
	return text % [balls, max_points()]


## Whether ball `index` is played from the right side
func is_from_right(index: int) -> bool:
	return index % 2 == 0


## The zones that count for ball `index`, mirrored for a serve or return from the left side
func active_zones(index: int) -> Array[Rect2]:
	var active: Array[Rect2] = zones.duplicate()
	var has_sides: bool = kind == Kind.SERVE or kind == Kind.RETURN
	if zones_in_turn and not zones.is_empty():
		# Every zone is played from both sides before the next one.
		var turn: int = floori(index / 2.0) if has_sides else index
		active = [zones[turn % zones.size()]]
	if has_sides and not is_from_right(index):
		for i in active.size():
			active[i].position.x = -active[i].end.x
	return active
