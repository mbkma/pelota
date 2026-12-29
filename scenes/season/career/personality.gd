## What somebody of the team is like: what the player has to do for their trust, and what they say.
## Trust goes from 0 to 100 (see TeamSpirit). The resources in personalities/ are those there are.
class_name Personality
extends Resource

@export var display_name: String = ""
## What they want, in a sentence
@export var description: String = ""
@export_group("Trust")
## Every week, whatever happens
@export var per_week: float = 0.0
@export var training_week: float = 0.0
@export var health_week: float = 0.0
## A week of rest for a tired player, and for a fresh one
@export var needed_rest: float = 0.0
@export var idle_rest: float = 0.0
@export var per_win: float = 0.0
@export var first_round_loss: float = 0.0
@export var title: float = 5.0
## A week the player ends without energy, and one with matches played injured
@export var exhausted: float = 0.0
@export var played_injured: float = 0.0
## Whether they leave for somebody else once the trust is gone
@export var can_leave: bool = true
@export_group("Words")
## What they say with much, some and little trust
@export var good_words: String = ""
@export var usual_words: String = ""
@export var bad_words: String = ""
