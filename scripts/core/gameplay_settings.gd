## The gameplay settings: how good the CPU is and how much help human players get with the timing
## and the positioning of their shots. They are kept in the player config (see PlayerConfig), set in
## the options and in the player select menu, and apply to the next shot.
class_name GameplaySettings
extends RefCounted

## How a human player hits the ball
enum Hitting {
	## By reading the ball: what the player chooses to do with it decides (see ReadShot)
	READING,
	## By holding the stroke button and releasing it at the right moment (see HumanController)
	TIMING,
}
enum Difficulty { BEGINNER, EASY, NORMAL, HARD }
enum Help { OFF, SOME, FULL }

const SECTION: StringName = AppSettings.GAME_SECTION
const DIFFICULTY_KEY: StringName = &"Difficulty"
const HITTING_KEY: StringName = &"Hitting"
const TIMING_HELP_KEY: StringName = &"TimingHelp"
const POSITIONING_HELP_KEY: StringName = &"PositioningHelp"
const WEATHER_KEY: StringName = &"Weather"

const DIFFICULTY_NAMES: Dictionary[Difficulty, String] = {
	Difficulty.BEGINNER: "Beginner",
	Difficulty.EASY: "Easy",
	Difficulty.NORMAL: "Normal",
	Difficulty.HARD: "Hard",
}
const DIFFICULTIES: Dictionary[Difficulty, AiDifficulty] = {
	Difficulty.BEGINNER: preload("res://scenes/player/ai/difficulty/beginner.tres"),
	Difficulty.EASY: preload("res://scenes/player/ai/difficulty/easy.tres"),
	Difficulty.NORMAL: preload("res://scenes/player/ai/difficulty/normal.tres"),
	Difficulty.HARD: preload("res://scenes/player/ai/difficulty/hard.tres"),
}
## Scale of the window in which a shot or serve is perfectly timed
const TIMING_WINDOW_SCALE: Dictionary[Help, float] = {
	Help.OFF: 1.0,
	Help.SOME: 1.4,
	Help.FULL: 2.0,
}
## Share of its top speed a human player runs to the ball at on its own once a stroke button is
## pressed
const POSITIONING_SPEED: Dictionary[Help, float] = {
	Help.OFF: 0.75,
	Help.SOME: 0.9,
	Help.FULL: 1.0,
}


static func get_difficulty() -> Difficulty:
	return PlayerConfig.get_config(SECTION, DIFFICULTY_KEY, Difficulty.NORMAL)


static func set_difficulty(difficulty: Difficulty) -> void:
	PlayerConfig.set_config(SECTION, DIFFICULTY_KEY, difficulty)


## How good the CPU playing `player` is: the level picked against a human, the normal one against
## another CPU and in the training.
static func get_ai_difficulty(player: Player) -> AiDifficulty:
	var is_against_human: bool = (
		player.opponent != null and player.opponent.controller is HumanController
	)
	if is_against_human and player.session.uses_difficulty():
		return DIFFICULTIES[get_difficulty()]
	return DIFFICULTIES[Difficulty.NORMAL]


## Whether human players hit by reading the ball instead of timing the stroke button.
static func reads_ball() -> bool:
	return PlayerConfig.get_config(SECTION, HITTING_KEY, Hitting.READING) == Hitting.READING


static func get_timing_window_scale() -> float:
	return TIMING_WINDOW_SCALE[PlayerConfig.get_config(SECTION, TIMING_HELP_KEY, Help.OFF)]


static func get_positioning_speed() -> float:
	return POSITIONING_SPEED[_get_positioning_help()]


## Whether a human player giving no direction runs to the incoming ball before it presses a stroke
## button.
static func runs_to_ball() -> bool:
	return _get_positioning_help() == Help.FULL


## Whether matches are played in wind, heat and thin air (see MatchConditions).
static func has_weather() -> bool:
	return PlayerConfig.get_config(SECTION, WEATHER_KEY, true)


static func _get_positioning_help() -> Help:
	return PlayerConfig.get_config(SECTION, POSITIONING_HELP_KEY, Help.OFF)
