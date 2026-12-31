class_name PlayerData
extends Resource

@export var first_name := ""
@export var last_name := ""
@export var age := 20
@export var country := ""
## Three-letter country code, as TV graphics show it (e.g. "ITA")
@export var country_code := ""
@export var height := 180
@export var hand := "R"
@export var backhand := 2
## ATP singles ranking; 0 for a player without one (e.g. retired)
@export var rank := 1
## Whether the player has ended the career: listed apart in the player select menu, and in no
## tournament field
@export var is_retired: bool = false
## Identity-layer play style profile used by tactical systems.
@export var play_style: AiPlayStyle
## Full gameplay stat profile used by movement, stamina, shot synthesis, and AI behavior.
@export var stats: PlayerStatsProfile
## Body of the player: an imported player body (see scenes/player/rig/player_body_import.gd);
## none for the model's default body.
@export var body: PackedScene
## Textures and colors of the body
@export var appearance: PlayerAppearance
## The strokes the player swings in its own way; none swings the model's.
@export var stroke_style: StrokeStyle
@export_group("Return")
## How the player waits for a serve
@export
var return_style: ReturnStyle = preload("res://scenes/player/resources/return_styles/sway.tres")
## How far (m) behind the baseline the player waits for a first and for a second serve
@export_range(-1.0, 7.0, 0.1, "suffix:m") var first_return_depth: float = 1.8
@export_range(-1.0, 7.0, 0.1, "suffix:m") var second_return_depth: float = 0.9
@export_group("")
## The racket the player plays with: its brand and look
@export var racket: RacketDesign
## Color of the overgrip on its handle: white for most, light blue for a Tourna Grip
@export_color_no_alpha var grip_color := Color.WHITE
## The umpire saying the player's name (see UmpireCalls)
@export var name_call: AudioStream
@export var sounds := {
	"grunt_flat": [],
	"grunt_frequency": 0.0,
	"victory": [],
}
## A true sentence about the player, shown on TV before a match (see PlayerFactsCard); may be empty
@export_multiline var fact: String = ""


func is_left_handed() -> bool:
	return hand == "L"


## "Carlos Alcaraz"
func full_name() -> String:
	return "%s %s" % [first_name, last_name]


## Name as on a draw: "C. Alcaraz"
func short_name() -> String:
	return "%s. %s" % [first_name.left(1), last_name]
