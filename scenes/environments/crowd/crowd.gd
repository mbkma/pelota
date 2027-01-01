@tool
class_name Crowd
extends Node
## The crowd in the stands: its spectators, its sound and its reactions. It fills the stadium's
## seats with spectators, one block per section of seats (also in the editor), runs the clock
## they are animated by, plays an idle ambience and cheers after every point; the more exciting
## the point, the longer and louder the applause and the more spectators cheer.
## The idle sounds crossfade into each other, and the applause plays over them while they are
## turned down (the applause has its own crowd noise), so no sound is heard starting or ending.
## During the changeover after a set the crowd sounds like a changeover instead.
## In between it gasps and groans, settles down for a serve, goes quiet before a big one and murmurs
## in a long rally; when it does so is decided by the CrowdDirector of the match.
## Most spectators follow the ball with their heads (see the crowd shader); without a ball in play
## they look at the court.
## Each section of seats is split into small blocks (see CrowdBlock), so spectators far from the
## camera are drawn with less detailed meshes than those near it, also when the camera stands in
## the stands. Two graphics settings set how many spectators there are (count) and how detailed
## they are drawn (detail).

enum Detail { LOW, MEDIUM, HIGH, ULTRA }

## Per Detail: the most triangles a spectator's mesh keeps (0: all, see CrowdCharacter.get_mesh),
## how soon the spectators switch to less detailed levels (see CrowdBlock.set_detail), up to which
## distance (m) from the camera they are animated in full detail (see crowd.gdshader) and up to
## which they follow the ball with their heads: from the TV cameras most stands are 30-100 m away.
## The levels are made for the crowd (see CrowdRefiner): people keep their shape down to the lowest.
const DETAIL_MAX_TRIANGLES: Array[int] = [3200, 6300, 6300, 0]
const DETAIL_LOD_BIAS: Array[float] = [0.4, 0.6, 0.6, 1.0]
const DETAIL_FULL_DISTANCE: Array[float] = [15.0, 25.0, 40.0, 80.0]
const DETAIL_FOLLOW_DISTANCE: Array[float] = [60.0, 100.0, 200.0, 200.0]
## Whether the hair and lashes are smoothed per Detail (see crowd.gdshader): smoothing them costs
## an extra pass over the crowd, a third of all draw calls at the lower details and a fifth of the
## frame at the high one.
const DETAIL_SMOOTH_HAIR: Array[bool] = [false, false, false, true]
const SMOOTH_HAIR_SHADER: Shader = preload("res://scenes/environments/crowd/crowd.gdshader")
const HARD_HAIR_SHADER: Shader = preload(
	"res://scenes/environments/crowd/crowd_hard_edges.gdshader"
)
## Size (m) of the squares (seen from above) the sections are split into blocks by
const BLOCK_SIZE: float = 10.0

## Excitement from which the applause is medium and big instead of short
const MEDIUM_CHEER_EXCITEMENT: float = 0.35
const BIG_CHEER_EXCITEMENT: float = 0.7
## Cheer volume (dB) for the least and the most exciting point
const CHEER_VOLUME_DB_CALM: float = -4.0
const CHEER_VOLUME_DB_EXCITED: float = 0.0
## Seconds two idle sounds overlap while one fades into the next
const AMBIENCE_CROSSFADE: float = 3.0
## How far (dB) the idle sound is turned down under applause, and how long (s) turning it down
## and back up takes
const AMBIENCE_DUCK_DB: float = -6.0
const DUCK_DOWN_TIME: float = 0.4
const DUCK_UP_TIME: float = 2.0
## Volume (dB) of the calmest reaction (see react); the strongest plays at full volume
const REACTION_VOLUME_DB_CALM: float = -14.0
## Volume (dB) of the idle sound while a point is played
const SETTLED_DB: float = -7.0
## Volume (dB) of the idle sound while the crowd is hushed, and of the shushing
const HUSH_DB: float = -13.0
const SHUSH_VOLUME_DB: float = -9.0
const HUSH_TIME: float = 1.2
## Volume (dB) of its murmur at the greatest tension of a rally, and how long (s) it takes to rise
const TENSION_DB: float = 2.0
const TENSION_TIME: float = 1.5
## Seconds applause still playing fades out over when the next applause starts
const CHEER_FADE_OUT: float = 2.0
## Volume (dB) a fade-out ends at, and silent
const SILENT_DB: float = -60.0
## The blocks join in a cheer over this many frames, in any order: all at once would hold up the
## picture
const CHEER_FRAMES: int = 8
## Share of spectators that cheer for the least and the most exciting point
const CHEER_SHARE_CALM: float = 0.15
const CHEER_SHARE_EXCITED: float = 1.0
## Where the spectators look without a ball in play: the middle of the court
const COURT_LOOK_TARGET: Vector3 = Vector3(0.0, 1.0, 0.0)
## How fast (1/s) the heads catch up with the ball: they follow it closely, with a short lag
const LOOK_FOLLOW_RATE: float = 10.0

@export var config: CrowdAudioConfig
## Seats of the stadium, and who sits on them
@export var seating: StadiumSeating
@export var spectators: CrowdConfig:
	set(value):
		if spectators and spectators.changed.is_connected(_seat_spectators):
			spectators.changed.disconnect(_seat_spectators)
		spectators = value
		if Engine.is_editor_hint() and spectators:
			spectators.changed.connect(_seat_spectators)
## Rows of the photographers' and TV camera operators' places at court level (see PropRow): a
## person sits at each place; they are all there and do not cheer.
@export var crew: Array[PropRow] = []:
	set(value):
		for row in crew:
			if row and row.places_changed.is_connected(_seat_crew):
				row.places_changed.disconnect(_seat_crew)
		crew = value
		if Engine.is_editor_hint():
			for row in crew:
				if row:
					row.places_changed.connect(_seat_crew)
## Whether the crowd plays its idle ambience (off where other music plays, e.g. menus)
@export var play_ambience: bool = true
## Share of the spectators kept on top of the crowd's count, e.g. for a background where a thin
## crowd is enough
@export_range(0.0, 1.0, 0.05) var density_scale: float = 1.0:
	set(value):
		density_scale = value
		_queue_seating()
## Share of the spectators kept (a graphics setting)
@export_range(0.0, 1.0, 0.05) var count: float = 1.0:
	set(value):
		if is_equal_approx(value, count):
			return
		count = value
		_queue_seating()
@export var detail: Detail = Detail.HIGH:
	set(value):
		detail = value
		if is_node_ready():
			_apply_detail()

## Seconds of the crowd's clock
var _time: float = 0.0
## Materials of the spectators, which animate by the clock
var _materials: Array[ShaderMaterial] = []
## Whether the spectators are seated again at the end of the frame: changing the count with a
## slider seats them once per frame at most
var _seating_queued: bool = false
## Ball the spectators follow (null while none is in play) and where they look
var _ball: Ball
var _look_target: Vector3 = COURT_LOOK_TARGET
var _blocks: Array[CrowdBlock] = []
var _photographers: CrowdBlock
## Which of the ambience players plays the current idle sound
var _ambience_current: int = 0
## Sound played last of each kind (an array of the config), which is not played again right away
var _last_sounds: Dictionary[Array, AudioStream] = {}
## Whether the players are at the changeover after a set
var _changeover: bool = false
## Number of idle sounds started so far; only the latest one schedules the next
var _idle_count: int = 0
## How far (0 to 1) the crossfade has moved from the previous idle sound to the current one
var _crossfade: float = 1.0
## Volume factor of the idle sounds, below 1 under applause, and the one it goes back to after
## applause: below 1 hushed, above it in the tension of a rally
var _duck: float = 1.0
var _rest_level: float = 1.0
var _applauding: bool = false
var _crossfade_tween: Tween
var _duck_tween: Tween
## Number of cheers so far; only the latest cheer turns the idle sound back up. The cheer players
## take turns, so that applause still playing can fade out under the next.
var _cheer_count: int = 0
## Blocks that have yet to join in the latest cheer, and the share of their spectators that do
var _still_to_cheer: Array[CrowdBlock] = []
var _cheer_share: float = 0.0

@onready var _ambience_players: Array[AudioStreamPlayer] = [$AmbiencePlayer1, $AmbiencePlayer2]
@onready var _cheer_players: Array[AudioStreamPlayer] = [$CheerPlayer1, $CheerPlayer2]
@onready var _reaction_player: AudioStreamPlayer = $ReactionPlayer


func _ready() -> void:
	for character in spectators.characters:
		_materials.append(character.get_material())
		if not Engine.is_editor_hint():
			_materials[-1].set_shader_parameter(
				&"light_clothes", GlobalGameData.venue().light_clothes
			)
	_seat_spectators()
	if Engine.is_editor_hint() or not play_ambience:
		return
	_play_next_idle_sound()


func _process(delta: float) -> void:
	_time += delta
	var target: Vector3 = _ball.global_position if is_instance_valid(_ball) else COURT_LOOK_TARGET
	_look_target = _look_target.lerp(target, 1.0 - exp(-LOOK_FOLLOW_RATE * delta))
	for material in _materials:
		material.set_shader_parameter(&"crowd_time", _time)
		material.set_shader_parameter(&"look_target", _look_target)
	if not _still_to_cheer.is_empty():
		_cheer_some_blocks()


## Makes the spectators follow `ball` with their heads; null when no ball is in play.
func follow_ball(ball: Ball) -> void:
	_ball = ball


## Lets the next blocks cheer, all of them within CHEER_FRAMES frames.
func _cheer_some_blocks() -> void:
	for _block in ceili(float(_blocks.size()) / CHEER_FRAMES):
		if _still_to_cheer.is_empty():
			return
		_still_to_cheer.pop_back().cheer(_cheer_share, _time)


## Cheers after a point. `excitement` in [0, 1] sets the applause, its volume and how many
## spectators cheer.
func cheer(excitement: float) -> void:
	var sounds: Array[AudioStream] = config.short_cheers
	if excitement >= BIG_CHEER_EXCITEMENT:
		sounds = config.big_cheers
	elif excitement >= MEDIUM_CHEER_EXCITEMENT:
		sounds = config.medium_cheers
	var sound: AudioStream = _pick(sounds)
	_cheer_count += 1
	var previous: AudioStreamPlayer = _cheer_players[(_cheer_count + 1) % 2]
	if previous.playing:
		var fade_out: Tween = create_tween()
		fade_out.tween_property(previous, "volume_db", SILENT_DB, CHEER_FADE_OUT)
		fade_out.tween_callback(previous.stop)
	var player: AudioStreamPlayer = _cheer_players[_cheer_count % 2]
	player.stream = sound
	player.volume_db = lerpf(CHEER_VOLUME_DB_CALM, CHEER_VOLUME_DB_EXCITED, excitement)
	player.play()
	if play_ambience:
		_applauding = true
		_duck_ambience(db_to_linear(AMBIENCE_DUCK_DB), DUCK_DOWN_TIME)
		var cheer_number: int = _cheer_count
		get_tree().create_timer(maxf(sound.get_length() - DUCK_UP_TIME, 0.0), false).timeout.connect(
			func() -> void:
				if cheer_number == _cheer_count:
					_applauding = false
					_duck_ambience(_rest_level, DUCK_UP_TIME)
		)
	_cheer_share = lerpf(CHEER_SHARE_CALM, CHEER_SHARE_EXCITED, excitement)
	_still_to_cheer = _blocks.duplicate()
	_still_to_cheer.shuffle()


## Gasps at a surprise, as loud as `strength` (0 to 1).
func gasp(strength: float) -> void:
	_react(config.gasps, strength)


## Marvels at a shot, as loud as `strength` (0 to 1).
func marvel(strength: float) -> void:
	_react(config.oohs, strength)


## Groans at a mistake, as loud as `strength` (0 to 1).
func groan(strength: float) -> void:
	_react(config.groans, strength)


## Goes quiet for a big serve, until calm_down() or build_tension(); with `shush` some spectators
## ask the others for silence.
func hush(shush: bool) -> void:
	_rest_at(db_to_linear(HUSH_DB), HUSH_TIME)
	if shush:
		_reaction_player.stream = _pick(config.shushes)
		_reaction_player.volume_db = SHUSH_VOLUME_DB
		_reaction_player.play()


## Settles down for a point, until calm_down(), hush() or build_tension().
func settle() -> void:
	_rest_at(db_to_linear(SETTLED_DB), HUSH_TIME)


## Murmurs the louder the greater the `tension` (0 to 1) of a rally.
func build_tension(tension: float) -> void:
	_rest_at(db_to_linear(lerpf(SETTLED_DB, TENSION_DB, tension)), TENSION_TIME)


## Goes back to sounding as between the points.
func calm_down() -> void:
	_rest_at(1.0, DUCK_UP_TIME)


func _react(sounds: Array[AudioStream], strength: float) -> void:
	_reaction_player.stream = _pick(sounds)
	_reaction_player.volume_db = lerpf(REACTION_VOLUME_DB_CALM, 0.0, clampf(strength, 0.0, 1.0))
	_reaction_player.play()


## One of `sounds`, but not the one picked of them last.
func _pick(sounds: Array[AudioStream]) -> AudioStream:
	var others: Array[AudioStream] = sounds.duplicate()
	if others.size() > 1:
		others.erase(_last_sounds.get(sounds))
	_last_sounds[sounds] = others.pick_random()
	return _last_sounds[sounds]


## Plays the idle sounds at `level` (volume factor) unless there is applause, or after it.
func _rest_at(level: float, duration: float) -> void:
	if is_equal_approx(level, _rest_level):
		return
	_rest_level = level
	if play_ambience and not _applauding:
		_duck_ambience(level, duration)


func _queue_seating() -> void:
	if not is_node_ready() or _seating_queued:
		return
	_seating_queued = true
	_seat_spectators.call_deferred()


func _seat_spectators() -> void:
	_seating_queued = false
	for block in _blocks:
		block.free()
	_blocks.clear()
	_still_to_cheer.clear()
	var occupancy: float = spectators.occupancy * count * density_scale
	for i in seating.sections.size():
		var blocks: Array[PackedVector4Array] = _split_into_blocks(seating.sections[i])
		for j in blocks.size():
			var block := CrowdBlock.new(spectators, blocks[j], occupancy, i * 100 + j)
			add_child(block)
			_blocks.append(block)
	_seat_crew()


## Seats the photographers and TV camera operators at their places: all of them are there.
func _seat_crew() -> void:
	if _photographers:
		_photographers.free()
	var places := PackedVector4Array()
	for row in crew:
		for place in row.places():
			var seat: Transform3D = row.global_transform * place
			places.append(
				Vector4(seat.origin.x, seat.origin.y, seat.origin.z, seat.basis.get_euler().y)
			)
	_photographers = CrowdBlock.new(spectators, places, 1.0, -1)
	add_child(_photographers)
	_apply_detail()


func _apply_detail() -> void:
	var meshes: Array[ArrayMesh] = []
	for character in spectators.characters:
		meshes.append(character.get_mesh(DETAIL_MAX_TRIANGLES[detail]))
	for block: CrowdBlock in _blocks + [_photographers]:
		if block:
			block.set_detail(meshes, DETAIL_LOD_BIAS[detail])
	var shader: Shader = SMOOTH_HAIR_SHADER if DETAIL_SMOOTH_HAIR[detail] else HARD_HAIR_SHADER
	for material in _materials:
		if material.shader != shader:
			material.shader = shader
		material.set_shader_parameter(&"follow_distance", DETAIL_FOLLOW_DISTANCE[detail])
		material.set_shader_parameter(&"full_detail_distance", DETAIL_FULL_DISTANCE[detail])


## `seats` split by the BLOCK_SIZE squares they are in.
static func _split_into_blocks(seats: PackedVector4Array) -> Array[PackedVector4Array]:
	var squares: Dictionary[Vector2i, PackedVector4Array] = {}
	for seat in seats:
		var square := Vector2i(floori(seat.x / BLOCK_SIZE), floori(seat.z / BLOCK_SIZE))
		if not squares.has(square):
			squares[square] = PackedVector4Array()
		squares[square].append(seat)
	var blocks: Array[PackedVector4Array] = []
	blocks.assign(squares.values())
	return blocks


## The players sit down for the changeover after a set: the crowd sounds like a changeover.
func start_changeover() -> void:
	_changeover = true
	if play_ambience:
		_play_next_idle_sound()


## The changeover is over: the crowd sounds as during play again.
func end_changeover() -> void:
	_changeover = false
	if play_ambience:
		_play_next_idle_sound()


## Starts another idle sound (not the one just played, apart from the changeover sound) on the
## other ambience player, crossfading into it from the current one, and the next one shortly
## before it ends.
func _play_next_idle_sound() -> void:
	var sound: AudioStream = config.changeover_sound
	if not _changeover:
		sound = _pick(config.idle_sounds)
	_ambience_current = 1 - _ambience_current
	_ambience_players[_ambience_current].stream = sound
	_ambience_players[_ambience_current].play()
	_set_crossfade(0.0)
	if _crossfade_tween:
		_crossfade_tween.kill()
	_crossfade_tween = create_tween()
	_crossfade_tween.tween_method(_set_crossfade, 0.0, 1.0, AMBIENCE_CROSSFADE)
	_idle_count += 1
	var idle_number: int = _idle_count
	get_tree().create_timer(sound.get_length() - AMBIENCE_CROSSFADE, false).timeout.connect(
		func() -> void:
			if idle_number == _idle_count:
				_play_next_idle_sound()
	)


func _duck_ambience(target: float, duration: float) -> void:
	if _duck_tween:
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_method(_set_duck, _duck, target, duration)


func _set_crossfade(value: float) -> void:
	_crossfade = value
	_apply_ambience_volume()


func _set_duck(value: float) -> void:
	_duck = value
	_apply_ambience_volume()


## Equal-power crossfade: together the two idle sounds stay as loud as either alone.
func _apply_ambience_volume() -> void:
	var current: AudioStreamPlayer = _ambience_players[_ambience_current]
	var previous: AudioStreamPlayer = _ambience_players[1 - _ambience_current]
	current.volume_linear = sin(_crossfade * PI * 0.5) * _duck
	previous.volume_linear = cos(_crossfade * PI * 0.5) * _duck
