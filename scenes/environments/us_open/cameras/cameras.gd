## Broadcast and debug cameras of the match. The TV and courtside cameras among them move like
## real broadcast cameras (see TvCamera and CourtsideCamera).
## The camera of the camera view setting (see UiSettings.CameraView, set in the options and the
## pause menu) is picked, also when the setting changes during the match; the debug HUD can pick
## any camera. The picked camera stays picked until another is picked. While
## the view is behind a human player (see show_from_behind), a camera that has a twin on the other
## end of the court, or a player's own view, is shown from that player's end or through their
## eyes, also after they change ends.
## While the commentators tell a story the director cuts away from the picked camera, like a real
## tennis broadcast (see cover_story).
class_name MatchCameras
extends Node3D

## Emitted when the broadcast of the warm-up cuts to `shot`; `player` is the one in close-up or null
signal warm_up_shot_shown(shot: Shot, player: Player)

## Shots the director cuts to between points
enum Shot { PICKED, WINNER_CLOSE_UP, LOSER_CLOSE_UP, CROWD, AERIAL }

## Seconds the picked camera stays on before the first cutaway (shortest, longest)
const REACTION_HOLD: Vector2 = Vector2(1.2, 2.2)
## Seconds the picked camera shows the warm-up between the other shots
const WARM_UP_COURT_SHOT: float = 10.0
## Seconds each player is shown up close in the warm-up: time to read about them
const WARM_UP_CLOSE_UP: float = 7.0
## Seconds a cutaway lasts (shortest, longest)
const CUTAWAY_LENGTH: Vector2 = Vector2(2.5, 4.5)
## Seconds the picked camera is back on before the break ends, so the players are seen getting
## ready for the next point
const RETURN_LEAD: float = 2.0
## Weight of each shot as a cutaway after the calmest and the most exciting point (see
## _pick_cutaway); the aerial shot after a game is more likely
const CALM_WEIGHTS: Dictionary[Shot, float] = {
	Shot.PICKED: 0.8,
	Shot.WINNER_CLOSE_UP: 1.0,
	Shot.LOSER_CLOSE_UP: 0.3,
	Shot.CROWD: 0.2,
	Shot.AERIAL: 0.04,
}
const EXCITED_WEIGHTS: Dictionary[Shot, float] = {
	Shot.PICKED: 0.15,
	Shot.WINNER_CLOSE_UP: 1.6,
	Shot.LOSER_CLOSE_UP: 0.6,
	Shot.CROWD: 1.0,
	Shot.AERIAL: 0.04,
}
const AERIAL_WEIGHT_AFTER_GAME: float = 0.2
## Shots shown in a break before one can be shown again
const SHOTS_BEFORE_REPEAT: int = 3
## Weight of going back to the picked camera after the first cutaway
const RETURN_WEIGHT: float = 1.2
## Weight factor of the shot the previous break opened with, so breaks do not look alike
const REPEAT_FACTOR: float = 0.35
## Breaks after an aerial shot before the next can be shown
const AERIAL_COOLDOWN: int = 6

@export var cams: Array[Camera3D]
## Camera active at the start
@export var active_cam: Camera3D
## Camera of each camera view (see UiSettings.CameraView), in its order; the place of the
## player's own view stays empty
@export var view_cams: Array[Camera3D]
## Cameras showing the court from the front end (z > 0) and, at the same index, their twins
## showing it from the back end (z < 0)
@export var front_end_cams: Array[Camera3D]
@export var back_end_cams: Array[Camera3D]
## Cameras the director cuts away to between points: close-ups of the player on the front and on
## the back half of the court, the crowd and the stadium from above
@export var front_close_up_cam: PlayerCloseUpCamera
@export var back_close_up_cam: PlayerCloseUpCamera
@export var crowd_cam: CrowdShotCamera
@export var aerial_cam: AerialCamera

## Whether the stadium can be seen from above: not one with a closed roof
var has_aerial_shots: bool = true

## Camera picked to watch the match with
var _picked: Camera3D
## Human player the view is behind, null if none
var _viewer: Player
## Each player's own view (see register_player_view)
var _player_views: Dictionary[Player, Camera3D] = {}
## Number of breaks covered so far and picks made; a break's cutaways stop when a newer break
## starts or a camera is picked
var _break_count: int = 0
## Shot the previous break opened with, and breaks since the last aerial shot
var _last_opening: Shot = Shot.PICKED
var _breaks_since_aerial: int = AERIAL_COOLDOWN
## Seconds the active camera has been on
var _shot_seconds: float = 0.0


func _ready() -> void:
	_picked = active_cam
	activate(active_cam)


func _process(delta: float) -> void:
	_shot_seconds += delta


## Puts the cameras of the front end where those of the same names in `places` are, and their twins
## at the mirrored places on the back end: for a venue where they would stand in a fence or a tree.
func set_up(places: PackedScene) -> void:
	var root: Node = places.instantiate()
	for i in front_end_cams.size():
		var place := root.get_node_or_null(NodePath(front_end_cams[i].name)) as Camera3D
		if place:
			var turned := Transform3D(Basis(Vector3.UP, PI)) * place.transform
			front_end_cams[i].call(&"set_up", place.transform, place.fov)
			back_end_cams[i].call(&"set_up", turned, place.fov)
	root.free()


## Adds `player`'s own view to the cameras. A match or a training adds its players: from then on
## the camera view setting is followed (the stadium behind the menus has a camera of its own).
func register_player_view(player: Player) -> void:
	_player_views[player] = player.first_person_camera
	cams.append(player.first_person_camera)
	if not UiSettings.changed.is_connected(_pick_setting_view):
		UiSettings.changed.connect(_pick_setting_view)
	_pick_setting_view()


## Picks the camera of the camera view setting, unless it is picked already.
func _pick_setting_view() -> void:
	var view: UiSettings.CameraView = UiSettings.get_camera_view()
	var camera: Camera3D = view_cams[UiSettings.CameraView.BROADCAST]
	if view == UiSettings.CameraView.PLAYER:
		camera = _player_views.values()[0]
	elif view < view_cams.size():
		camera = view_cams[view]
	if camera != _picked:
		pick(camera)


## Makes `camera` the picked one, showing it from the viewer's end.
func pick(camera: Camera3D) -> void:
	_picked = camera
	_break_count += 1
	activate(_for_viewer(camera))


func activate(camera: Camera3D) -> void:
	if camera != active_cam:
		_shot_seconds = 0.0
	active_cam = camera
	camera.make_current()


## Puts the view behind the human `player`: the picked camera, from their end of the court.
func show_from_behind(player: Player) -> void:
	_viewer = player
	activate(_for_viewer(_picked))


## Starts the match broadcast: the active TV camera slowly zooms in.
func open_match() -> void:
	if active_cam is TvCamera:
		(active_cam as TvCamera).open_shot()


## Points the courtside cameras at the player on their end of the court, null for nobody there. The
## TV cameras look out for the high balls of the rally.
func track_players(front_player: Player, back_player: Player) -> void:
	for camera in cams:
		if camera is CourtsideCamera:
			var front: bool = camera.global_position.z > 0.0
			var player: Player = front_player if front else back_player
			if player:
				(camera as CourtsideCamera).follow(player)
		elif camera is TvCamera:
			(camera as TvCamera).watch_ball_of(front_player)


## Between points the TV cameras now and then reframe slightly.
func reframe_tv_cameras() -> void:
	for camera in cams:
		if camera is TvCamera:
			(camera as TvCamera).reframe()


## Before a serve the TV cameras on the returner's end widen to keep the returner in the picture.
func frame_return(receiver: Player) -> void:
	for camera in cams:
		if camera is TvCamera:
			(camera as TvCamera).frame_return(receiver)


## After the serve the TV cameras settle back to their standard shot.
func settle_after_serve() -> void:
	for camera in cams:
		if camera is TvCamera:
			(camera as TvCamera).settle_after_serve()


## Covers a story told after a point `winner` won like a real tennis broadcast, until
## end_cutaways(). The picked camera stays on for a moment; then the director cuts between the
## players, the crowd and the picked camera, more often away from it the more `excitement` (0 to 1)
## the point had, and now and then to the stadium from above, more likely when the point ended a
## game (`game_ended`). Picking a camera ends the cutaways too.
func cover_story(winner: Player, excitement: float, game_ended: bool) -> void:
	_break_count += 1
	var break_number: int = _break_count
	_breaks_since_aerial += 1
	await _wait(randf_range(REACTION_HOLD.x, REACTION_HOLD.y))
	var shown: Array[Shot] = []
	while break_number == _break_count:
		var shot: Shot = _pick_cutaway(shown, excitement, game_ended)
		if shown.is_empty():
			_last_opening = shot
		if shot != Shot.PICKED:
			shown.append(shot)
		_cut_to(shot, winner)
		# A long break may show a shot again, but not twice in a row.
		if shown.size() >= SHOTS_BEFORE_REPEAT:
			shown = [shot]
		await _wait(randf_range(CUTAWAY_LENGTH.x, CUTAWAY_LENGTH.y))


## Shows the winner of the match celebrating, until end_cutaways().
func show_celebration(winner: Player) -> void:
	_break_count += 1
	_cut_to_close_up(winner)


## Covers the warm-up before a match, until end_cutaways(): the stadium from above and the players
## up close, but mostly the picked camera, which shows them hitting.
func cover_warm_up(player: Player) -> void:
	_break_count += 1
	var break_number: int = _break_count
	var shots: Dictionary[Shot, float] = {
		Shot.AERIAL: CUTAWAY_LENGTH.y,
		Shot.PICKED: WARM_UP_COURT_SHOT,
		Shot.WINNER_CLOSE_UP: WARM_UP_CLOSE_UP,
		Shot.LOSER_CLOSE_UP: WARM_UP_CLOSE_UP,
	}
	var subjects: Dictionary[Shot, Player] = {
		Shot.WINNER_CLOSE_UP: player, Shot.LOSER_CLOSE_UP: player.opponent
	}
	if not has_aerial_shots:
		shots.erase(Shot.AERIAL)
	for shot in shots:
		_cut_to(shot, player)
		warm_up_shot_shown.emit(shot, subjects.get(shot))
		await _wait(shots[shot])
		if break_number != _break_count:
			return
	_cut_to(Shot.PICKED, player)
	warm_up_shot_shown.emit(Shot.PICKED, null)


## Whether end_cutaways() would not cut a shot off that has only just begun.
func can_end_cutaways() -> bool:
	return active_cam == _for_viewer(_picked) or _shot_seconds >= CUTAWAY_LENGTH.x


## Puts the picked camera back on.
func end_cutaways() -> void:
	_break_count += 1
	activate(_for_viewer(_picked))


## The next cutaway, by the weights of the shots for the point: none (PICKED) or a shot not
## `shown` yet in this break.
func _pick_cutaway(shown: Array[Shot], excitement: float, game_ended: bool) -> Shot:
	var weights: Dictionary[Shot, float] = {}
	for shot: Shot in CALM_WEIGHTS:
		if shot in shown:
			continue
		weights[shot] = lerpf(CALM_WEIGHTS[shot], EXCITED_WEIGHTS[shot], excitement)
	if game_ended:
		weights[Shot.AERIAL] = AERIAL_WEIGHT_AFTER_GAME
	if not has_aerial_shots or _breaks_since_aerial <= AERIAL_COOLDOWN or Shot.AERIAL in shown:
		weights.erase(Shot.AERIAL)
	if shown.is_empty() and weights.has(_last_opening):
		weights[_last_opening] *= REPEAT_FACTOR
	else:
		weights[Shot.PICKED] = RETURN_WEIGHT

	var total: float = 0.0
	for weight in weights.values():
		total += weight
	var roll: float = randf() * total
	for shot: Shot in weights:
		roll -= weights[shot]
		if roll <= 0.0:
			return shot
	return Shot.PICKED


func _cut_to(shot: Shot, winner: Player) -> void:
	match shot:
		Shot.PICKED:
			activate(_for_viewer(_picked))
		Shot.WINNER_CLOSE_UP:
			_cut_to_close_up(winner)
		Shot.LOSER_CLOSE_UP:
			_cut_to_close_up(winner.opponent)
		Shot.CROWD:
			crowd_cam.frame_spectators()
			activate(crowd_cam)
		Shot.AERIAL:
			_breaks_since_aerial = 0
			aerial_cam.frame_stadium()
			activate(aerial_cam)


## Cuts to a close-up of `player` from the camera on their end of the court.
func _cut_to_close_up(player: Player) -> void:
	var camera: PlayerCloseUpCamera = (
		front_close_up_cam if player.global_position.z > 0.0 else back_close_up_cam
	)
	camera.frame(player)
	activate(camera)


## `camera` as the viewer sees it: its twin on the viewer's end of the court, or the viewer's own
## view for a player's view. Without a viewer, and for cameras without a twin, `camera` itself.
func _for_viewer(camera: Camera3D) -> Camera3D:
	if not _viewer:
		return camera
	if camera in _player_views.values():
		return _player_views[_viewer]
	var pair: int = maxi(front_end_cams.find(camera), back_end_cams.find(camera))
	if pair == -1:
		return camera
	return front_end_cams[pair] if _viewer.global_position.z > 0.0 else back_end_cams[pair]


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
