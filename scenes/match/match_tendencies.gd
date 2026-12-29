## What a player has shown in a match so far: where it serves, where it hits to and on which side it
## misses. Unlike OpponentMemory nothing is forgotten: it is the scouting card's record.
class_name MatchTendencies
extends Resource

## Serves or shots seen from which a share of them says something, and the share that does
const MIN_SAMPLES: int = 5
const TELLING_SHARE: float = 0.55
const MIN_ERRORS: int = 3
## Net points from which their share says something
const MIN_NET_POINTS: int = 3

## Serves by OpponentMemory.ServeSpot, from the deuce and from the ad side
@export var deuce_serves: Array[int] = [0, 0, 0]
@export var ad_serves: Array[int] = [0, 0, 0]
## Shots cross court and down the line
@export var forehands: Array[int] = [0, 0]
@export var backhands: Array[int] = [0, 0]
## Rally shots missed with the forehand and with the backhand
@export var errors: Array[int] = [0, 0]


func add_serve(from_deuce_side: bool, spot: OpponentMemory.ServeSpot) -> void:
	(deuce_serves if from_deuce_side else ad_serves)[spot] += 1


func add_shot(is_forehand: bool, is_cross: bool) -> void:
	(forehands if is_forehand else backhands)[0 if is_cross else 1] += 1


func add_error(is_forehand: bool) -> void:
	errors[0 if is_forehand else 1] += 1


## What stands out, a sentence each; empty early in a match.
func findings(statistics: MatchStatistics) -> PackedStringArray:
	var found: PackedStringArray = []
	_find(found, deuce_serves, _serve_texts(tr("%d%% of the serves from the deuce side go %s")))
	_find(found, ad_serves, _serve_texts(tr("%d%% of the serves from the ad side go %s")))
	_find(found, forehands, _lane_texts(tr("%d%% of the forehands go %s")))
	_find(found, backhands, _lane_texts(tr("%d%% of the backhands go %s")))
	var missed: int = errors[0] + errors[1]
	if missed >= MIN_ERRORS and errors[0] != errors[1]:
		var with_forehand: bool = errors[0] > errors[1]
		var text: String = (
			tr("%d of %d mistakes with the forehand")
			if with_forehand
			else tr("%d of %d mistakes with the backhand")
		)
		found.append(text % [maxi(errors[0], errors[1]), missed])
	if statistics.net_points_played >= MIN_NET_POINTS:
		found.append(
			(
				tr("Won %d of %d points at the net")
				% [statistics.net_points_won, statistics.net_points_played]
			)
		)
	return found


## Adds the text of the most frequent of `counts` if it stands out. `texts` take the percentage.
static func _find(found: PackedStringArray, counts: Array[int], texts: Array[String]) -> void:
	var total: int = 0
	for count in counts:
		total += count
	if total < MIN_SAMPLES:
		return
	var most: int = counts.max()
	var share: float = float(most) / total
	if share >= TELLING_SHARE:
		found.append(texts[counts.find(most)] % roundi(share * 100.0))


## `text` takes a percentage and a way; here with the ways filled in.
func _serve_texts(text: String) -> Array[String]:
	return _fill(text, [tr("down the T"), tr("at the body"), tr("wide")])


func _lane_texts(text: String) -> Array[String]:
	return _fill(text, [tr("cross court"), tr("down the line")])


static func _fill(text: String, ways: Array[String]) -> Array[String]:
	var filled: Array[String] = []
	for way in ways:
		filled.append(text.replace("%s", way))
	return filled
