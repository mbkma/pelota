## Plays a match between two players without showing it, by the rules of Score: game by game with
## the chance that follows from that of a point, and the tiebreaks point by point.
## The server wins a point with the tour's average chance (ATP: ~64% of service points), more
## the better the server's serve is than the returner's return, and the better the server plays
## from the baseline than the returner. Each player has a form of the day, so a match can go
## either way. The surface changes how much the serve is worth and whom it suits.
class_name MatchSimulator
extends RefCounted

## Change of the server's share of service points (see CourtSurface.serve_point_chance) per stat
## point the serve is better than the return, and per stat point the server plays better from the
## baseline
const SERVE_WEIGHT: float = 0.003
const BASELINE_WEIGHT: float = 0.003
## Lowest and highest share of service points a server wins
const SERVE_POINT_CHANCE_RANGE: Vector2 = Vector2(0.45, 0.85)
## Spread (stat points, standard deviation) of a player's form on the day
const FORM_SPREAD: float = 3.0


## The final score of a match of `best_of_sets` between `players` (index 0 and 1 in the score) on
## `surface` (null: hard). `forms` are the stat points the players currently play better or worse
## than usual, `stats` the ratings they play with if they are not those of their data.
static func play(
	players: Array[PlayerData],
	best_of_sets: int,
	surface: CourtSurface = null,
	forms: Array[float] = [0.0, 0.0],
	stats: Array[PlayerStatsProfile] = []
) -> Score:
	if stats.is_empty():
		stats = [players[0].stats, players[1].stats]
	if not surface:
		surface = CourtSurface.of_type(CourtSurface.Type.HARD)
	var score := Score.new()
	score.best_of_sets = best_of_sets
	score.current_server = randi() % 2
	var chances: Array[float] = serve_chances(surface, forms, stats)
	var hold_chances: Array[float] = [hold_chance(chances[0]), hold_chance(chances[1])]
	while not score.is_match_over():
		var server: int = score.current_server
		if score.is_tiebreak:
			score.add_point(server if randf() < chances[server] else 1 - server)
		else:
			score.add_game(server if randf() < hold_chances[server] else 1 - server)
	return score


## Chance of each player to win a point on their own serve, with the form of the day drawn at
## random.
static func serve_chances(
	surface: CourtSurface, forms: Array[float], stats: Array[PlayerStatsProfile]
) -> Array[float]:
	var form: Array[float] = []
	for i in 2:
		form.append(randfn(0.0, FORM_SPREAD) + forms[i] + surface.specialist_bonus(stats[i]))
	var chances: Array[float] = [0.0, 0.0]
	for server in 2:
		var returner: int = 1 - server
		var serve_edge: float = serve_rating(stats[server]) - return_rating(stats[returner])
		var baseline_edge: float = (
			baseline_rating(stats[server])
			+ form[server]
			- baseline_rating(stats[returner])
			- form[returner]
		)
		chances[server] = clampf(
			(
				surface.serve_point_chance
				+ SERVE_WEIGHT * serve_edge
				+ BASELINE_WEIGHT * baseline_edge
			),
			SERVE_POINT_CHANCE_RANGE.x,
			SERVE_POINT_CHANCE_RANGE.y
		)
	return chances


## Chance that the server wins a game in which each point is won with `point_chance`: to love, 15 or
## 30, or from deuce.
static func hold_chance(point_chance: float) -> float:
	var p: float = point_chance
	var q: float = 1.0 - p
	var deuce: float = p * p / (p * p + q * q)
	return pow(p, 4) * (1.0 + 4.0 * q + 10.0 * q * q) + 20.0 * pow(p * q, 3) * deuce


## Share of `runs` simulated matches of `best_of_sets` that `player` wins against `opponent`.
static func win_chance(
	player: PlayerData,
	opponent: PlayerData,
	best_of_sets: int,
	runs: int = 200,
	surface: CourtSurface = null,
	forms: Array[float] = [0.0, 0.0],
	stats: Array[PlayerStatsProfile] = []
) -> float:
	# Kept, as loading it for every match takes longer than the match
	if not surface:
		surface = CourtSurface.of_type(CourtSurface.Type.HARD)
	var players: Array[PlayerData] = [player, opponent]
	var wins: int = 0
	for run in runs:
		var score: Score = play(players, best_of_sets, surface, forms, stats)
		if score.sets[0] > score.sets[1]:
			wins += 1
	return float(wins) / runs


static func serve_rating(stats: PlayerStatsProfile) -> float:
	return 0.55 * stats.serve_power + 0.45 * stats.serve_accuracy


static func return_rating(stats: PlayerStatsProfile) -> float:
	return 0.6 * stats.return_skill + 0.2 * stats.top_speed + 0.2 * stats.timing


## How well a player plays the rally: groundstrokes, movement and nerve.
static func baseline_rating(stats: PlayerStatsProfile) -> float:
	return (
		(
			stats.forehand
			+ stats.backhand
			+ stats.consistency
			+ stats.accuracy
			+ stats.top_speed
			+ stats.agility
			+ stats.focus
			+ stats.clutch
		)
		/ 8.0
	)
