class_name CrowdAudioConfig
extends Resource
## Sounds of the crowd.

## Background crowd noise between and during points, played one after another
@export var idle_sounds: Array[AudioStream] = []
## Background crowd noise during the changeover after a set, played over and over
@export var changeover_sound: AudioStream
## Applause after a point: short for an ordinary point, medium and big for exciting ones
@export var short_cheers: Array[AudioStream] = []
@export var medium_cheers: Array[AudioStream] = []
@export var big_cheers: Array[AudioStream] = []
## Reactions of the whole crowd: a gasp at a surprise (a ball clipping the net cord), an "ooh" at a
## great get or a ball on the line, a groan at a mistake of the player they are for, and spectators
## asking for silence
@export var gasps: Array[AudioStream] = []
@export var oohs: Array[AudioStream] = []
@export var groans: Array[AudioStream] = []
@export var shushes: Array[AudioStream] = []
