## What a match sounds like: every venue, surface and stroke has its own sounds.
extends TestSuite

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const BALL_SCENE: PackedScene = preload("res://scenes/ball/ball.tscn")
const VENUE_SOUNDS: PackedScene = preload(
	"res://scenes/environments/venues/acoustics/venue_sounds.tscn"
)
const TOUR_DIR: String = "res://scenes/environments/venues/tour/"


func after_each() -> void:
	GlobalGameData.set_match_venue(Venue.us_open())


func test_every_venue_has_its_sounds() -> void:
	for venue in _venues():
		var acoustics: VenueAcoustics = venue.acoustics
		var venue_name: String = venue.resource_path.get_file()
		check(acoustics != null, "%s has acoustics" % venue_name)
		if not acoustics:
			continue
		check(acoustics.wall != null, "%s has a wall" % venue_name)
		check((acoustics.crowd == null) == venue.is_practice, "%s has a crowd" % venue_name)
		if acoustics.crowd:
			for kind: String in [
				"idle_sounds",
				"short_cheers",
				"medium_cheers",
				"big_cheers",
				"gasps",
				"oohs",
				"groans",
				"shushes"
			]:
				var sounds: Array = acoustics.crowd.get(kind)
				check(sounds.size() > 1 and not null in sounds, "%s: %s" % [venue_name, kind])
			check(acoustics.crowd.changeover_sound != null, "%s: changeover" % venue_name)


func test_every_stroke_has_its_hit() -> void:
	var player: Player = PLAYER_SCENE.instantiate()
	var sounds: StrokeSounds = player.get_node(^"StrokeSounds")
	for type: Stroke.StrokeType in Stroke.StrokeType.values():
		for speed: float in [12.0, 27.0, 45.0]:
			check(
				sounds.sound_of(_stroke(type), speed) != null, "stroke %d, %d m/s" % [type, speed]
			)
	var forehand: Stroke = _stroke(Stroke.StrokeType.FOREHAND)
	check(sounds.sound_of(forehand, 15.0) == sounds.soft, "a soft forehand")
	check(sounds.sound_of(forehand, 27.0) == sounds.firm, "a firm forehand")
	check(sounds.sound_of(forehand, 36.0) == sounds.hard, "a hard forehand")
	check(sounds.sound_of(_stroke(Stroke.StrokeType.SMASH), 36.0) == sounds.serve, "a smash")
	var drop_volley: Stroke = _stroke(Stroke.StrokeType.BACKHAND_DROP_VOLLEY)
	check(sounds.sound_of(drop_volley, 10.0) == sounds.touch, "a drop volley")
	check(
		sounds.sound_of(_stroke(Stroke.StrokeType.BACKHAND_SLICE), 20.0) == sounds.slice, "a slice"
	)
	forehand.strain = 1.0
	check(sounds.sound_of(forehand, 27.0) == sounds.frame, "a ball off the frame")
	player.free()


## The grunt comes with the swing, right before the hit, and only from players who grunt.
func test_players_grunt() -> void:
	var player: Player = PLAYER_SCENE.instantiate()
	add_child(player)
	var sounds: StrokeSounds = player.stroke_sounds
	sounds.grunt = PlayerGrunt.new()
	sounds.grunt.sounds = load("res://scenes/player/sounds/grunts/alcaraz.tres")
	sounds.grunt.share = 1.0
	var forehand: Stroke = _stroke(Stroke.StrokeType.FOREHAND)
	forehand.stroke_power = 45.0
	sounds.start_swing(forehand)
	sounds.update_swing(0.3)
	check(not sounds.grunt_player.playing, "no grunt long before the hit")
	sounds.update_swing(0.02)
	check(sounds.grunt_player.playing, "a grunt at the hit")
	sounds.grunt_player.stop()
	sounds.start_swing(_stroke(Stroke.StrokeType.BACKHAND_DROP_VOLLEY))
	sounds.update_swing(0.02)
	check(not sounds.grunt_player.playing, "none at a drop volley")
	sounds.grunt = null
	sounds.start_swing(forehand)
	sounds.update_swing(0.02)
	check(not sounds.grunt_player.playing, "none from a quiet player")
	player.free()


## No two players grunt alike.
func test_every_player_has_a_grunt_of_his_own() -> void:
	var heard: Dictionary[String, String] = {}
	for player in GlobalGameData.get_ranked_players():
		if not player.grunt:
			continue
		check(player.grunt.sounds != null, "%s has sounds" % player.last_name)
		var key: String = "%s %.2f" % [player.grunt.sounds.resource_path, player.grunt.pitch]
		check(not key in heard, "%s and %s differ" % [player.last_name, heard.get(key, "")])
		heard[key] = player.last_name
	check(heard.size() > 20, "most players grunt")


## The court echoes as long as the venue is there, and not after it.
func test_court_echoes() -> void:
	var bus: int = AudioServer.get_bus_index(VenueSounds.COURT_BUS)
	check(bus > 0, "the court has a bus")
	check(AudioServer.get_bus_send(bus) == &"SFX", "it is turned down with the effects")
	var sounds: VenueSounds = VENUE_SOUNDS.instantiate()
	add_child(sounds)
	check(AudioServer.get_bus_effect_count(bus) == 1, "an echo in the stadium")
	sounds.free()
	check(AudioServer.get_bus_effect_count(bus) == 0, "none after it")
	GlobalGameData.set_match_venue(Venue.practice(CourtSurface.Type.CLAY))
	sounds = VENUE_SOUNDS.instantiate()
	add_child(sounds)
	check(AudioServer.get_bus_effect_count(bus) == 0, "none on a training ground")
	check(sounds.stream != null, "but something around it")
	var surroundings := sounds.stream as AudioStreamOggVorbis
	check(surroundings and surroundings.loop, "that goes on")
	sounds.free()


func test_ball_hits_the_wall() -> void:
	var ball: Ball = BALL_SCENE.instantiate()
	add_child(ball)
	ball.on_wall.emit(20.0)
	var sounds: BallSounds = ball.get_node(^"Sounds")
	check(sounds.stream == Venue.us_open().acoustics.wall, "the wall is heard")
	ball.free()


func _stroke(type: Stroke.StrokeType) -> Stroke:
	var stroke := Stroke.new()
	stroke.stroke_type = type
	return stroke


func _venues() -> Array[Venue]:
	var venues: Array[Venue] = Venue.all()
	for path: String in Venue.PRACTICE_PATHS.values():
		venues.append(load(path))
	for file_name in ResourceLoader.list_directory(TOUR_DIR):
		if file_name.ends_with(".tres"):
			venues.append(load(TOUR_DIR + file_name))
	return venues
