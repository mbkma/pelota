## What is known about how a player plays: the patterns it repeats and its weak spots. They are
## those its play style names, otherwise those that fit its ratings and play style best. A CPU
## player plays by them (see ShotPlanner and ShotExecutor), and the scouting card shows them.
class_name ScoutingReport
extends RefCounted

const PATTERN_DIR: String = "res://scenes/player/ai/scouting/patterns/"
const WEAK_SPOT_DIR: String = "res://scenes/player/ai/scouting/weak_spots/"
const PATTERN_COUNT: int = 3
const WEAK_SPOT_COUNT: int = 2
## How well (0 to about 1) a pattern has to fit to be a player's third one, and how much (rating
## points) worse than the player's average a weak spot has to be to be the second one
const PATTERN_FIT: float = 0.35
const WEAK_SPOT_DEPTH: float = 2.0

static var _all_patterns: Array[GamePattern] = []
static var _all_weak_spots: Array[WeakSpot] = []
static var _reports: Dictionary[PlayerData, ScoutingReport] = {}

var patterns: Array[GamePattern] = []
var weak_spots: Array[WeakSpot] = []


## The report on `player`, written once.
static func of(player: PlayerData) -> ScoutingReport:
	if not _reports.has(player):
		_reports[player] = ScoutingReport.new(player)
	return _reports[player]


func _init(player: PlayerData) -> void:
	patterns = player.play_style.patterns
	if patterns.is_empty():
		patterns = _fitting_patterns(player)
	weak_spots = player.play_style.weak_spots
	if weak_spots.is_empty():
		weak_spots = _fitting_weak_spots(player)


## How strongly the player follows the pattern `kind`, 0 if it is none of its own.
func strength(kind: GamePattern.Kind) -> float:
	for pattern in patterns:
		if pattern.kind == kind:
			return pattern.strength
	return 0.0


func has_weak_spot(kind: WeakSpot.Kind) -> bool:
	return weak_spots.any(func(spot: WeakSpot) -> bool: return spot.kind == kind)


static func all_patterns() -> Array[GamePattern]:
	if _all_patterns.is_empty():
		for path in _resources_in(PATTERN_DIR):
			_all_patterns.append(load(path))
	return _all_patterns


static func all_weak_spots() -> Array[WeakSpot]:
	if _all_weak_spots.is_empty():
		for path in _resources_in(WEAK_SPOT_DIR):
			_all_weak_spots.append(load(path))
	return _all_weak_spots


static func _resources_in(folder: String) -> PackedStringArray:
	var paths := PackedStringArray()
	for file in ResourceLoader.list_directory(folder):
		if file.get_extension() == "tres":
			paths.append(folder + file)
	return paths


## The best fitting patterns: one for the serve, the others for the rally.
static func _fitting_patterns(player: PlayerData) -> Array[GamePattern]:
	var fits: Dictionary[GamePattern, float] = {}
	for pattern in all_patterns():
		fits[pattern] = _pattern_fit(pattern.kind, player)
	var by_fit: Array[GamePattern] = all_patterns().duplicate()
	by_fit.sort_custom(func(a: GamePattern, b: GamePattern) -> bool: return fits[a] > fits[b])
	var fitting: Array[GamePattern] = []
	var serves: int = 0
	for pattern in by_fit:
		var is_serve: bool = pattern.kind <= GamePattern.Kind.SERVE_AND_VOLLEY
		if is_serve and serves > 0:
			continue
		# The last place is left for a serve.
		if not is_serve and serves == 0 and fitting.size() == PATTERN_COUNT - 1:
			continue
		if fitting.size() == PATTERN_COUNT - 1 and fits[pattern] < PATTERN_FIT and serves > 0:
			break
		fitting.append(pattern)
		serves += int(is_serve)
		if fitting.size() == PATTERN_COUNT:
			break
	return fitting


static func _fitting_weak_spots(player: PlayerData) -> Array[WeakSpot]:
	var depths: Dictionary[WeakSpot, float] = {}
	for spot in all_weak_spots():
		depths[spot] = _weakness(spot.kind, player)
	var by_depth: Array[WeakSpot] = all_weak_spots().duplicate()
	by_depth.sort_custom(func(a: WeakSpot, b: WeakSpot) -> bool: return depths[a] > depths[b])
	var fitting: Array[WeakSpot] = [by_depth[0]]
	for spot in by_depth.slice(1, WEAK_SPOT_COUNT):
		if depths[spot] >= WEAK_SPOT_DEPTH:
			fitting.append(spot)
	return fitting


## How well the pattern `kind` fits `player`, about 0 to 1.
static func _pattern_fit(kind: GamePattern.Kind, player: PlayerData) -> float:
	var style: AiPlayStyle = player.play_style
	var stats: PlayerStatsProfile = player.stats
	var average: float = stats.average()
	var taste: float = _taste(player, "serve")
	match kind:
		GamePattern.Kind.SERVE_WIDE:
			return 0.35 + 0.5 * taste + (0.3 if player.is_left_handed() else 0.0)
		GamePattern.Kind.SERVE_DOWN_THE_T:
			return 0.35 + 0.5 * (1.0 - taste)
		GamePattern.Kind.KICK_TO_BACKHAND:
			return 0.75 * style.topspin + 0.2 * absf(taste - 0.5)
		GamePattern.Kind.SERVE_AND_VOLLEY:
			return (
				1.6 * _above(stats.net_play, average, 9.0) * _above(stats.serve_power, average, 9.0)
			)
		GamePattern.Kind.RUSH_THE_NET:
			return 0.2 + _above((stats.net_play + stats.volley_skill) * 0.5, average, 9.0)
		GamePattern.Kind.FOREHAND_ATTACK:
			return 0.55 * style.aggression + _above(stats.forehand, stats.backhand, 12.0)
		GamePattern.Kind.BACKHAND_DOWN_THE_LINE:
			return 0.3 * style.aggression + 0.8 * _above(stats.backhand, average, 9.0)
	return _rally_pattern_fit(kind, player)


static func _rally_pattern_fit(kind: GamePattern.Kind, player: PlayerData) -> float:
	var style: AiPlayStyle = player.play_style
	var stats: PlayerStatsProfile = player.stats
	var average: float = stats.average()
	var deep: float = maxf(style.court_position, 0.0)
	match kind:
		GamePattern.Kind.PIN_THE_BACKHAND:
			return (
				0.45 * style.consistency
				+ _above(stats.accuracy, average, 14.0)
				+ 0.25 * _taste(player, "backhand")
			)
		GamePattern.Kind.PATIENT_CROSS_COURT:
			return 1.1 * style.consistency * (1.0 - style.aggression) + 0.3 * deep
		GamePattern.Kind.HEAVY_TOPSPIN:
			return maxf(style.topspin - 0.55, 0.0) * 2.2
		GamePattern.Kind.SLICED_BACKHAND:
			return _above(stats.slice_skill, average, 9.0) + (0.4 if player.backhand == 1 else 0.0)
		GamePattern.Kind.DROP_SHOTS:
			return maxf(style.drop_shots - 0.25, 0.0) * 1.5
		GamePattern.Kind.SHORT_ANGLES:
			return 0.35 * style.topspin + 0.3 * style.aggression + 0.2 * _taste(player, "angles")
		GamePattern.Kind.COUNTERPUNCH:
			return 1.1 * deep * (1.0 - 0.5 * style.aggression)
		GamePattern.Kind.ATTACK_SECOND_SERVES:
			return _above(stats.return_skill, average, 9.0) + 0.25 * style.aggression
	return 0.0


## How much (rating points) worse than usual `player` is in the situation `kind`.
static func _weakness(kind: WeakSpot.Kind, player: PlayerData) -> float:
	var stats: PlayerStatsProfile = player.stats
	var average: float = stats.average()
	match kind:
		WeakSpot.Kind.FOREHAND:
			return stats.backhand - stats.forehand
		WeakSpot.Kind.BACKHAND:
			return stats.forehand - stats.backhand
		WeakSpot.Kind.HIGH_BALLS:
			return 5.5 if player.backhand == 1 else (180.0 - player.height) * 0.6
		WeakSpot.Kind.LOW_BALLS:
			return (player.height - 191.0) * 0.6
		WeakSpot.Kind.ON_THE_RUN:
			return average - (stats.top_speed + stats.agility) * 0.5 + 1.0
	return _nervous_weakness(kind, player, average)


static func _nervous_weakness(kind: WeakSpot.Kind, player: PlayerData, average: float) -> float:
	var stats: PlayerStatsProfile = player.stats
	match kind:
		WeakSpot.Kind.SHORT_BALLS:
			return player.play_style.court_position * 4.0 + (average - stats.net_play) * 0.25
		WeakSpot.Kind.AT_THE_NET:
			return (average - (stats.volley_skill + stats.net_play) * 0.5) * 0.6
		WeakSpot.Kind.SECOND_SERVE:
			return average - stats.serve_accuracy + 1.0
		WeakSpot.Kind.RETURN:
			return average - stats.return_skill
		WeakSpot.Kind.LONG_RALLIES:
			return average - stats.stamina + (0.75 - player.play_style.consistency) * 12.0
		WeakSpot.Kind.BIG_POINTS:
			return average - (stats.composure + stats.clutch) * 0.5 + 1.0
	return 0.0


## A number in [0, 1) that is always the same for `player` and `what`: players who are otherwise
## alike have different habits.
static func _taste(player: PlayerData, what: String) -> float:
	return float((player.last_name + what).hash() % 100) / 100.0


## How much `value` is above `usual`, as a share of `range_of`; not below 0.
static func _above(value: float, usual: float, range_of: float) -> float:
	return clampf((value - usual) / range_of, 0.0, 1.0)
