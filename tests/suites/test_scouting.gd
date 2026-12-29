## What makes opponents and careers differ on court: the scouting reports, what a match shows about
## a player, stamina over a match, and what trained skills do to the strokes.
extends TestSuite

const STROKES: HumanStrokes = preload("res://scenes/player/controllers/human_strokes.tres")


func after_each() -> void:
	SaveFiles.delete(Season.FILE_NAME)
	GlobalGameData.season = null
	GlobalGameData.tournament = null


func test_every_player_has_a_scouting_report() -> void:
	var patterns: Dictionary[GamePattern, bool] = {}
	for player in GlobalGameData.get_players():
		var report: ScoutingReport = ScoutingReport.of(player)
		check(not report.patterns.is_empty(), "%s has patterns" % player.last_name)
		check(not report.weak_spots.is_empty(), "%s has a weak spot" % player.last_name)
		for pattern in report.patterns:
			patterns[pattern] = true
			check(not pattern.tip.is_empty(), "there is something to do against it")
	check(patterns.size() >= 12, "the players differ: %d patterns" % patterns.size())


func test_match_shows_tendencies() -> void:
	var seen := MatchTendencies.new()
	var statistics := MatchStatistics.new()
	check(seen.findings(statistics).is_empty(), "nothing to say before the match")
	for i in 6:
		seen.add_serve(true, OpponentMemory.ServeSpot.WIDE)
		seen.add_shot(false, i % 2 == 0)
	seen.add_error(false)
	seen.add_error(false)
	seen.add_error(true)
	check_equal(
		seen.findings(statistics),
		PackedStringArray(
			["100% of the serves from the deuce side go wide", "2 of 3 mistakes with the backhand"]
		),
		"what stands out"
	)


func test_stamina_wears_down() -> void:
	var stats := PlayerRuntimeStats.new(PlayerStatsProfile.new(), _calm_mind())
	var stamina := PlayerStamina.new(stats)
	for point in 150:
		stamina.drain_running(0.7, 9.0)
		stamina.recover(25.0)
	check(
		stamina.freshness > 0.6 and stamina.freshness < 0.92,
		"three sets leave their mark: %.2f" % stamina.freshness
	)
	check_equal(stamina.ratio() <= stamina.freshness + 0.001, true, "no more than that comes back")
	var tired := PlayerStamina.new(stats, 0.55)
	tired.recover(60.0)
	check(tired.ratio() < 0.56, "a tired player does not recover on court")


func test_career_energy_reaches_the_court() -> void:
	GlobalGameData.start_season(GlobalGameData.get_ranked_players()[40])
	var player: PlayerData = GlobalGameData.season.player
	GlobalGameData.season.career.energy = 100.0
	check_equal(GlobalGameData.freshness_of(player), 1.0, "rested")
	GlobalGameData.season.career.energy = 10.0
	check(GlobalGameData.freshness_of(player) < 0.7, "exhausted")
	var other: PlayerData = GlobalGameData.get_ranked_players()[3]
	check_equal(GlobalGameData.freshness_of(other), 1.0, "the opponent is not")


func test_trained_strokes_are_faster() -> void:
	var gain: float = (
		STROKES.full_stroke_speed(false, 0.84) - STROKES.full_stroke_speed(false, 0.78)
	)
	check(gain > 3.0, "six points of forehand give %.1f km/h" % gain)
	check(STROKES.full_serve_speed(0.95) < 235.0, "the best serve stays believable")
	var stats := PlayerRuntimeStats.new(_with_forehand(90.0), _calm_mind())
	check(
		stats.side_precision01(1.0, false, false) > stats.side_precision01(1.0, false, true),
		"the better side is the more precise"
	)


func test_next_surface_is_that_of_the_next_tournament() -> void:
	GlobalGameData.start_season(GlobalGameData.get_ranked_players()[98])
	var season: Season = GlobalGameData.season
	check_equal(season.next_surface(), CourtSurface.Type.HARD, "without a tournament")
	for info in season.events():
		if info.surface == CourtSurface.Type.CLAY and season.entry_refusal(info).is_empty():
			season.enter(info)
			break
	check_equal(season.next_surface(), CourtSurface.Type.CLAY, "before a clay court tournament")


func _with_forehand(rating: float) -> PlayerStatsProfile:
	var profile := PlayerStatsProfile.new()
	profile.forehand = rating
	return profile


func _calm_mind() -> PlayerMentalState:
	return PlayerMentalState.new(PlayerStatsProfile.new())
