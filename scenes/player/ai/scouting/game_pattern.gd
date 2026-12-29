## Something a CPU player does again and again, so that its opponent can learn to expect it: where
## it serves, which shots it looks for. The patterns are the .tres files in patterns/; which ones a
## player has follows from its ratings and play style (see ScoutingReport), unless its play style
## names them.
class_name GamePattern
extends Resource

enum Kind {
	SERVE_WIDE,
	SERVE_DOWN_THE_T,
	KICK_TO_BACKHAND,
	SERVE_AND_VOLLEY,
	RUSH_THE_NET,
	FOREHAND_ATTACK,
	BACKHAND_DOWN_THE_LINE,
	PIN_THE_BACKHAND,
	PATIENT_CROSS_COURT,
	HEAVY_TOPSPIN,
	SLICED_BACKHAND,
	DROP_SHOTS,
	SHORT_ANGLES,
	COUNTERPUNCH,
	ATTACK_SECOND_SERVES,
}

@export var kind: Kind = Kind.SERVE_WIDE
## What the player does, for the scouting report
@export var description: String = ""
## What helps against it
@export var tip: String = ""
## How much it changes the player's choices: not at all at 0
@export_range(0.0, 1.0, 0.05) var strength: float = 1.0
