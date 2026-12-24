## Everything the commentators can say, spoken by text to speech (see
## pelota-files/sounds/commentary/make_commentary.py, which writes this resource).
class_name CommentaryLibrary
extends Resource

## What is said on an event of the match, e.g. "ace" or "break_point" (see Commentary)
@export var events: Dictionary[StringName, CommentarySet] = {}
## Stories and facts told in any match
@export var stories: CommentarySet
## Stories about a player, by full name
@export var player_stories: Dictionary[String, CommentarySet] = {}
## The players' names, by full name
@export var names: Dictionary[String, CommentaryName] = {}
