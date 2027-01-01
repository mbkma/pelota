## Makes the venue sound like itself as long as it is in the scene: the sounds on the court echo
## from its stands (on the bus COURT_BUS), and what is around it is heard. See VenueAcoustics.
class_name VenueSounds
extends AudioStreamPlayer

## Bus of everything that happens on the court: strokes, balls and steps
const COURT_BUS: StringName = &"_Court"

var _echo: AudioEffectReverb


func _ready() -> void:
	var acoustics: VenueAcoustics = GlobalGameData.venue().acoustics
	_echo = acoustics.echo
	if _echo:
		AudioServer.add_bus_effect(AudioServer.get_bus_index(COURT_BUS), _echo)
	if acoustics.surroundings:
		stream = acoustics.surroundings
		volume_db = acoustics.surroundings_db
		play()


func _exit_tree() -> void:
	var bus_index: int = AudioServer.get_bus_index(COURT_BUS)
	for i in range(AudioServer.get_bus_effect_count(bus_index) - 1, -1, -1):
		if _echo and AudioServer.get_bus_effect(bus_index, i) == _echo:
			AudioServer.remove_bus_effect(bus_index, i)
			return
