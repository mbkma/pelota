## How a venue sounds: the echo its stands or roof give the strokes, its crowd, what else is heard
## around the court and what stops the balls behind the baselines. The stadiums share the .tres
## files beside this script: the great ones, those of the tour, the halls, the small clubs and the
## training grounds (see Venue.acoustics).
class_name VenueAcoustics
extends Resource

## Sounds of the crowd; none on the training grounds
@export var crowd: CrowdAudioConfig
## What is heard around the court, played over and over, e.g. birds or the ventilation of a hall
@export var surroundings: AudioStream
@export_range(-40.0, 6.0, 0.5, "suffix:dB") var surroundings_db: float = 0.0
## Echo of everything that happens on the court; none for an open training ground
@export var echo: AudioEffectReverb
## The ball against the wall or fence around the court
@export var wall: AudioStream
