## Lines the commentators say one after the other: a remark, a dialogue or a story.
class_name CommentaryExchange
extends Resource

## Whether it is about the US Open, its stadium or New York, and only said there
@export var us_open_only: bool = false
@export var lines: Array[CommentaryLine] = []
