## Feeds a ball out of the hand: the player drops it, swings and plays it over the net, as the coach
## of the tutorial does and the players of a game with a hitting partner.
class_name HandFeed
extends RefCounted

## The easy forehand from a dropped ball, and its marker at which the hand lets go
const EASY_CLIP: StringName = &"feed_forehand"
const DROP_MARKER: StringName = &"drop"
## Seconds of its preparation that are seen
const EASY_TIME: float = 1.5

## Where the ball is to bounce
var target: Vector3
## Speed (m/s) and spin it leaves the racket with
var speed: float = 18.0
var spin := Vector3(0.0, 0.5, 0.0)
## Height (m) it passes the net cord by at the least, and height it rises to (0 for no lob)
var net_clearance: float = 0.4
var lob_height: float = 0.0


## The swing of `EASY_CLIP`
static func easy_swing() -> StrokeBlend:
	var clip := StrokeClip.new()
	clip.animation = EASY_CLIP
	return StrokeBlend.new(clip, clip, 0.0)


## Plays the ball with the easy swing. Returns it as it leaves the racket.
func play_easy(player: Player, stroke: Stroke) -> Ball:
	var swing: StrokeBlend = easy_swing()
	var animator: PlayerAnimator = player.model.animator
	var drop_time: float = (
		animator.get_marker_time(swing, PlayerAnimator.HIT_MARKER)
		- animator.get_marker_time(swing, DROP_MARKER)
	)
	return await play(player, stroke, swing, EASY_TIME, drop_time)


## Plays the ball with `swing`, of which `seen_time` seconds are seen before the contact; the hand
## lets go of the ball `drop_time` seconds before it. Returns the ball as it leaves the racket, null
## if the player is taken off the court meanwhile.
func play(
	player: Player, stroke: Stroke, swing: StrokeBlend, seen_time: float, drop_time: float
) -> Ball:
	var animator: PlayerAnimator = player.model.animator
	var hit_time: float = animator.get_marker_time(swing, PlayerAnimator.HIT_MARKER)
	animator.play_stroke(swing, 1.0, maxf(hit_time - seen_time, 0.0))
	var tree: SceneTree = player.get_tree()
	while animator.seconds_until_marker(PlayerAnimator.HIT_MARKER) > drop_time:
		await tree.physics_frame
		if not is_instance_valid(player):
			return null
	var ball: Ball = _drop(player, player.model.get_contact_point(swing))
	while animator.seconds_until_marker(PlayerAnimator.HIT_MARKER) > 0.0:
		await tree.physics_frame
		if not is_instance_valid(player):
			return null
	_hit(player, ball, stroke)
	return ball


## The hand lets go of the ball, which falls (from a little toss) to where the racket meets it.
func _drop(player: Player, contact: Vector3) -> Ball:
	var dropped: Ball = player.ball_scene.instantiate()
	var hand: Vector3 = player.model.held_ball.global_position
	dropped.initial_position = hand
	dropped.initial_velocity = dropped.velocity_to_reach(
		hand, contact, player.model.animator.seconds_until_marker(PlayerAnimator.HIT_MARKER)
	)
	player.model.hold_ball(false)
	player.get_parent().add_child(dropped)
	return dropped


func _hit(player: Player, ball: Ball, stroke: Stroke) -> void:
	var from: Vector3 = ball.global_position
	var velocity: Vector3
	if lob_height > 0.0:
		velocity = ball.calculate_lob_velocity(from, target, lob_height, spin)
	else:
		velocity = ball.calculate_velocity(
			from, target, signf(target.z) * speed, spin, net_clearance
		)
	ball.apply_stroke(velocity, spin, 0.0)
	player.stroke_sounds.play_hit(stroke, velocity.length())
