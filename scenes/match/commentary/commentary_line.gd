## One thing a commentator says without a break: a recorded sentence, or a player's name (recorded
## once per player, see CommentaryLibrary.names).
class_name CommentaryLine
extends Resource

## LEAD calls the match, the ANALYST is the former player beside him
enum Speaker { LEAD, ANALYST }
enum Delivery { NORMAL, EXCITED }
## The player whose name is said instead of a recorded sentence. WINNER and LOSER are of the point
## just played, SERVER and RECEIVER of the one the exchange is about, FIRST and SECOND the players
## of the match.
enum NameOf { NONE, WINNER, LOSER, SERVER, RECEIVER, FIRST, SECOND }

@export var speaker: Speaker = Speaker.LEAD
@export var delivery: Delivery = Delivery.NORMAL
@export var name_of: NameOf = NameOf.NONE
## What is said (empty for a name)
@export_multiline var text: String = ""
@export var clip: AudioStream
