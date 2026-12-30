## The TV commentary: two commentators react to the points, and between them, when nothing is at
## stake, tell each other stories about the players and the tournament. They follow the match like
## on television: excited after a great point, calm when play is about to go on. They leave the
## score to the umpire and are silent while the ball is in play: the match waits for them to finish
## (see is_busy). Stories are for the warm-up, the end of a game and the set breaks; a longer one
## is told over several of them. Their voices have their own audio bus (Commentary, with a volume
## in the audio options), under which the crowd is turned down.
class_name Commentary
extends Node

## Volume of the audio bus at which the commentators are turned off
const SILENT_DB: float = -60.0

## Exchanges said last, by event, so that they are not said again right away; and stories told
## since the game was started. Shared by all matches.
static var _last_said: Dictionary[StringName, CommentaryExchange] = {}
static var _told_stories: Array[CommentaryExchange] = []

## What the commentators say, and who says it how
@export var library: CommentaryLibrary
@export var match_manager: MatchManager
@export var umpire: Umpire

@export_group("Points")
## Seconds after a point before the commentators react to it
@export_range(0.0, 3.0, 0.05, "suffix:s") var reaction_delay: float = 0.5
## Chance that they say something about a point without anything special about it
@export_range(0.0, 1.0, 0.05) var ordinary_reaction_chance: float = 0.45
## Rally length (shots, serve included) that is always worth a remark
@export_range(4, 40) var long_rally_shots: int = 9
## Chance to remark on a break, set or match point or a deuce about to be played
@export_range(0.0, 1.0, 0.05) var preview_chance: float = 0.75
## Chance to remark on a second serve
@export_range(0.0, 1.0, 0.05) var second_serve_chance: float = 0.15

@export_group("Stories")
## Seconds after a point in which a sentence of a story may begin; the next point waits until it is
## said. 0 for no stories between the points of a game.
@export_range(0.0, 40.0, 0.5, "suffix:s") var talk_time: float = 0.0
## The same after a point that ended a game
@export_range(0.0, 40.0, 0.5, "suffix:s") var talk_time_after_game: float = 8.0
## The same from the start of the warm-up
@export_range(0.0, 120.0, 0.5, "suffix:s") var talk_time_in_warm_up: float = 38.0
## Points at least between the end of a story and the next one
@export_range(0, 20) var points_between_stories: int = 3
## Chance to begin a story after a point, once enough points have been played
@export_range(0.0, 1.0, 0.05) var story_chance: float = 0.5
## Chance that a story is about one of the players, if there is one left
@export_range(0.0, 1.0, 0.05) var player_story_chance: float = 0.6
## Points a story rests for before the commentators come back to it with a word ("Anyway")
@export_range(1, 10) var points_until_resume_word: int = 2

@export_group("Delivery")
## Seconds between a player's name and what is said about the player
@export_range(0.0, 1.0, 0.01, "suffix:s") var name_pause: float = 0.06
## Seconds between two sentences (shortest, longest)
@export var sentence_pause: Vector2 = Vector2(0.25, 0.6)
## Volume of each delivery
@export_range(-24.0, 12.0, 0.5, "suffix:dB") var normal_volume: float = 0.0
@export_range(-24.0, 12.0, 0.5, "suffix:dB") var excited_volume: float = 1.0

## Counts up whenever the commentators turn to something else: what they were saying before stops
var _topic: int = 0
## Whether they are talking or about to
var _is_busy: bool = false
## Whether they end with the sentence they are in, as play goes on
var _is_finishing: bool = false
## Seconds since the last point, and for how many of them a sentence of a story may begin
var _break_seconds: float = 0.0
var _talk_time: float = 0.0
## The last point played; null before the first
var _point: PointReport
## The story being told (null for none) and its next line
var _story: CommentaryExchange
var _story_line: int = 0
var _points_since_story: int = 0
var _is_telling_story: bool = false
## Points played since the story's last line
var _story_rest: int = 0

## By CommentaryLine.Speaker
@onready var _voices: Array[AudioStreamPlayer] = [$Lead, $Analyst]


func _ready() -> void:
	match_manager.match_started.connect(_on_match_started)
	match_manager.warm_up_ended.connect(_on_warm_up_ended)
	match_manager.point_played.connect(_on_point_played)
	match_manager.serve_missed.connect(_on_serve_missed)
	match_manager.set_break_started.connect(_on_set_break_started.unbind(1))
	match_manager.set_break_ended.connect(_fall_silent)


func _process(delta: float) -> void:
	_break_seconds += delta


## Whether the commentators have more to say before play should go on; not when nobody hears them.
func is_busy() -> bool:
	return _is_busy and _is_heard()


## Whether a story is being told, by commentators who are heard.
func is_telling_story() -> bool:
	return _is_telling_story and is_busy()


## Ends what the commentators are saying, also a story: they do not come back to it.
func skip() -> void:
	_fall_silent()
	_story = null
	_points_since_story = 0


## Play goes on: they say no more than the sentence they are in.
func finish_sentence() -> void:
	_is_finishing = true


func _on_match_started() -> void:
	var topic: int = _change_topic()
	_break_seconds = 0.0
	_talk_time = talk_time_in_warm_up
	await _say_event(&"opening", topic)
	while topic == _topic and _break_seconds < _talk_time:
		await _wait(sentence_pause.y)
		if not _story:
			_begin_story()
		await _tell_story(topic)
	_end_topic(topic)


func _on_warm_up_ended() -> void:
	var topic: int = _change_topic()
	await _say_event(&"warm_up_over", topic)
	_end_topic(topic)


func _on_point_played(report: PointReport) -> void:
	_point = report
	_points_since_story += 1
	_story_rest += 1
	_break_seconds = 0.0
	_talk_time = talk_time_after_game if report.game_ended else talk_time
	var topic: int = _change_topic()
	await _talk_after_point(report, topic)
	_end_topic(topic)


## Reacts to the point, then has a word on the next one or goes on with a story.
func _talk_after_point(report: PointReport, topic: int) -> void:
	var event: StringName = _reaction(report)
	if not event.is_empty():
		await _wait(reaction_delay)
		await _say_event(event, topic)
	# The end of a set has its own time (see _on_set_break_started).
	if topic != _topic or report.match_ended or report.set_ended:
		return
	while topic == _topic and umpire.is_calling():
		await get_tree().process_frame
	await _wait(sentence_pause.x)
	if topic != _topic:
		return
	var preview: StringName = _preview(match_manager.match_data.score)
	if preview.is_empty():
		await _tell_story(topic)
	elif randf() < preview_chance:
		await _say_event(preview, topic)


func _on_serve_missed() -> void:
	if randf() >= second_serve_chance:
		return
	var topic: int = _change_topic()
	await _wait(reaction_delay)
	await _say_event(&"second_serve", topic)
	_end_topic(topic)


## The set is over and the players sit down: there is time to talk until play goes on.
func _on_set_break_started() -> void:
	var topic: int = _topic
	while topic == _topic and (_is_talking() or umpire.is_calling()):
		await get_tree().process_frame
	if topic != _topic:
		return
	topic = _change_topic()
	_talk_time = INF
	await _wait(sentence_pause.y)
	await _say_event(&"set_break", topic)
	await _wait(sentence_pause.y)
	if topic == _topic:
		if not _story:
			_begin_story()
		await _tell_story(topic)
	_end_topic(topic)


## The event to react to after a point, the most important first; empty for no reaction.
func _reaction(report: PointReport) -> StringName:
	var is_remarked: bool = randf() < ordinary_reaction_chance
	var is_saved: bool = report.was_break_point and report.winner == report.server
	var candidates: Dictionary[StringName, bool] = {
		&"match_won": report.match_ended,
		&"set_won": report.set_ended,
		&"break": report.is_break(),
		&"long_rally": report.rally_length >= long_rally_shots,
		&"hold": report.game_ended and report.loser_scored and is_remarked,
		&"hold_love": report.game_ended and not report.loser_scored and is_remarked,
		&"break_saved": is_saved,
		&"double_fault": report.ending == PointReport.Ending.DOUBLE_FAULT,
		&"ace": report.ending == PointReport.Ending.ACE,
		&"net_winner": report.ending == PointReport.Ending.NET_WINNER and is_remarked,
		&"error": report.ending == PointReport.Ending.OUT and is_remarked,
		&"net_error": report.ending == PointReport.Ending.NET and is_remarked,
		&"winner": report.ending == PointReport.Ending.WINNER and is_remarked,
	}
	return _first_true(candidates)


## What is at stake in the coming point; empty for nothing special.
func _preview(score: Score) -> StringName:
	var server: int = score.current_server
	var importance: Array[Score.PointImportance] = [
		score.point_importance(server), score.point_importance(1 - server)
	]
	var is_deuce: bool = (
		not score.is_tiebreak
		and score.points[0] == Score.TennisPoint.FORTY
		and score.points[1] == Score.TennisPoint.FORTY
	)
	var candidates: Dictionary[StringName, bool] = {
		&"match_point": importance.has(Score.PointImportance.MATCH),
		&"set_point": importance.has(Score.PointImportance.SET),
		&"break_point": score.is_break_point(),
		&"tiebreak": score.is_tiebreak and score.tiebreak_points == [0, 0],
		&"deuce": is_deuce,
	}
	return _first_true(candidates)


func _first_true(candidates: Dictionary[StringName, bool]) -> StringName:
	for event in candidates:
		if candidates[event]:
			return event
	return &""


## Says one of the exchanges of `event`, not the one said last.
func _say_event(event: StringName, topic: int) -> void:
	if not library.events.has(event):
		return
	var choices: Array[CommentaryExchange] = library.events[event].exchanges.filter(_can_say)
	if choices.size() > 1:
		choices.erase(_last_said.get(event))
	if choices.is_empty():
		return
	var exchange: CommentaryExchange = choices.pick_random()
	_last_said[event] = exchange
	for i in exchange.lines.size():
		if i > 0:
			await _pause_after(exchange.lines[i - 1])
			while topic == _topic and umpire.is_speaking():
				await get_tree().process_frame
		# A name is never left without what is said about the player.
		var is_mid_sentence: bool = (
			i > 0 and exchange.lines[i - 1].name_of != CommentaryLine.NameOf.NONE
		)
		var is_time_up: bool = match_manager.is_ball_in_play() or _is_finishing
		if topic != _topic or (is_time_up and not is_mid_sentence):
			return
		await _say(exchange.lines[i], topic)


## Goes on with the story, or begins one if it is time for it, for as long as the break allows.
func _tell_story(topic: int) -> void:
	if _break_seconds >= _talk_time or _is_finishing:
		return
	if not _story:
		if _points_since_story < points_between_stories or randf() >= story_chance:
			return
		_begin_story()
	elif _story_line > 0 and _story_rest > points_until_resume_word:
		await _say_event(&"resume", topic)
		await _wait(sentence_pause.x)
	_is_telling_story = topic == _topic
	while _story and topic == _topic and _break_seconds < _talk_time:
		var line: CommentaryLine = _story.lines[_story_line]
		await _say(line, topic)
		if topic != _topic:
			# Broken off within the sentence: it is said again later.
			return
		_story_rest = 0
		_story_line += 1
		if _story_line == _story.lines.size():
			_story = null
			_points_since_story = 0
			break
		await _pause_after(line)
	if topic == _topic:
		_is_telling_story = false


## Picks a story not told yet, about one of the players or any; once all are told, all again.
func _begin_story() -> void:
	var about_players: Array[CommentaryExchange] = []
	for i in 2:
		var player_name: String = _player_name(i)
		if library.player_stories.has(player_name):
			about_players.append_array(library.player_stories[player_name].exchanges)
	var untold := func(story: CommentaryExchange) -> bool:
		return not _told_stories.has(story) and _can_say(story)
	var player_choices: Array[CommentaryExchange] = about_players.filter(untold)
	var choices: Array[CommentaryExchange] = library.stories.exchanges.filter(untold)
	if choices.is_empty():
		_told_stories.clear()
		choices = library.stories.exchanges.filter(_can_say)
	if not player_choices.is_empty() and randf() < player_story_chance:
		choices = player_choices
	if choices.is_empty():
		return
	_story = choices.pick_random()
	_story_line = 0
	_story_rest = 0
	_told_stories.append(_story)


## Says `line` and returns once it is over, or broken off for another topic.
func _say(line: CommentaryLine, topic: int) -> void:
	var voice: AudioStreamPlayer = _voices[line.speaker]
	voice.stream = _clip(line)
	match line.delivery:
		CommentaryLine.Delivery.NORMAL:
			voice.volume_db = normal_volume
		CommentaryLine.Delivery.EXCITED:
			voice.volume_db = excited_volume
	voice.play()
	# A voice paused with the game does not count as playing.
	while topic == _topic and (voice.playing or not can_process()):
		await get_tree().process_frame


func _pause_after(line: CommentaryLine) -> void:
	if line.name_of == CommentaryLine.NameOf.NONE:
		await _wait(randf_range(sentence_pause.x, sentence_pause.y))
	else:
		await _wait(name_pause)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


## Stops what is being said and returns the number of the new topic, on which they are busy until
## _end_topic().
func _change_topic() -> int:
	_fall_silent()
	_is_finishing = false
	_is_busy = true
	return _topic


func _end_topic(topic: int) -> void:
	if topic == _topic:
		_is_busy = false


func _fall_silent() -> void:
	_topic += 1
	_is_busy = false
	_is_telling_story = false
	for voice in _voices:
		voice.stop()


func _is_heard() -> bool:
	var bus: int = AudioServer.get_bus_index(_voices[0].bus)
	return not AudioServer.is_bus_mute(bus) and AudioServer.get_bus_volume_db(bus) > SILENT_DB


func _is_talking() -> bool:
	return _voices.any(func(voice: AudioStreamPlayer) -> bool: return voice.playing)


func _clip(line: CommentaryLine) -> AudioStream:
	if line.name_of == CommentaryLine.NameOf.NONE:
		return line.clip
	var spoken: CommentaryName = library.names[_player_name(_player_index(line.name_of))]
	return spoken.excited if line.delivery == CommentaryLine.Delivery.EXCITED else spoken.normal


## Whether `exchange` fits the place and the names it needs are recorded (not those of players made
## by the user).
func _can_say(exchange: CommentaryExchange) -> bool:
	if exchange.us_open_only and not GlobalGameData.venue().is_us_open():
		return false
	return exchange.lines.all(
		func(line: CommentaryLine) -> bool:
			return (
				line.name_of == CommentaryLine.NameOf.NONE
				or library.names.has(_player_name(_player_index(line.name_of)))
			)
	)


## The player `name_of` stands for. On a point just played the server is that point's; the score
## already has the next one's, which is the same within a game.
func _player_index(name_of: CommentaryLine.NameOf) -> int:
	match name_of:
		CommentaryLine.NameOf.WINNER:
			return _point.winner
		CommentaryLine.NameOf.LOSER:
			return 1 - _point.winner
		CommentaryLine.NameOf.SERVER:
			return _point.server
		CommentaryLine.NameOf.RECEIVER:
			return 1 - match_manager.match_data.get_server()
		CommentaryLine.NameOf.SECOND:
			return 1
	return 0


func _player_name(index: int) -> String:
	return match_manager.get_player(index).player_data.full_name()
