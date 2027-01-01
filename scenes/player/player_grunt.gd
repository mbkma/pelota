## How a player grunts: whose grunts, how high, and how often. Each player has its own (see
## PlayerData.grunt); the sounds are made by pelota-files/sounds/effects/grunts.py.
class_name PlayerGrunt
extends Resource

## How much more seldom a softly played ball is grunted at than one hit with full power
const SOFT_SHARE: float = 0.35

## The grunts, one of which is heard each time
@export var sounds: AudioStream
## Higher for a brighter, lower for a darker voice
@export_range(0.7, 1.4, 0.01) var pitch: float = 1.0
## Share of the groundstrokes hit with full power, and of the serves and smashes, that are
## grunted at
@export_range(0.0, 1.0, 0.05) var share: float = 0.5
@export_range(0.0, 1.0, 0.05) var serve_share: float = 0.5
@export_range(-20.0, 6.0, 0.5, "suffix:dB") var volume_db: float = 0.0


## How likely (0 to 1) a groundstroke, or a stroke over the head, is grunted at when it is played
## with `effort` (0 to 1).
func chance(is_overhead: bool, effort: float) -> float:
	return serve_share if is_overhead else share * lerpf(SOFT_SHARE, 1.0, effort)
