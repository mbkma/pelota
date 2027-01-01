## The gameplay settings: how good the CPU is and whether there is weather. They are kept in
## the player config (see PlayerConfig), set in
## the options and in the player select menu, and apply to the next shot.
class_name GameplaySettings
extends RefCounted

enum Difficulty { BEGINNER, EASY, NORMAL, HARD }

const SECTION: StringName = AppSettings.GAME_SECTION
const DIFFICULTY_KEY: StringName = &"Difficulty"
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


## Whether matches are played in wind, heat and thin air (see MatchConditions).
static func has_weather() -> bool:
	return PlayerConfig.get_config(SECTION, WEATHER_KEY, true)
