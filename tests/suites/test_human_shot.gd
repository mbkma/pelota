## How a human player's button becomes a shot: held for the pace, let go for the timing (see
## HumanShot and HitFeel).
extends TestSuite

const STEP: float = 1.0 / 60.0


## A device with one button held as the test says
class ButtonDevice:
	extends InputDevice
	var held: int = -1
	var is_high_down: bool = false

	func get_device_id() -> int:
		return 0

	func get_display_name() -> String:
		return "Test"

	func _read_direction() -> Vector2:
		return Vector2.ZERO

	func _is_action_held(action: Action) -> bool:
		return action == held

	func _is_high_held() -> bool:
		return is_high_down

	func _is_accept_held() -> bool:
		return false


var _device: ButtonDevice
var _shot: HumanShot


func before_each() -> void:
	_device = ButtonDevice.new()
	_shot = HumanShot.new()


func test_the_pace_grows_as_long_as_the_button_is_held() -> void:
	_press(InputDevice.Action.STRIKE)
	var last: float = _shot.load01()
	check_equal(last, 0.0, "a tap")
	for i in 4:
		_hold(HumanShot.FEEL.load_time * 0.2)
		check(_shot.load01() > last, "harder after %d parts" % (i + 1))
		last = _shot.load01()


func test_holding_longer_than_needed_does_no_harm() -> void:
	_press(InputDevice.Action.STRIKE)
	_hold(HumanShot.FEEL.load_time + 2.0)
	check_equal(_shot.load01(), 1.0, "full")
	check(_shot.is_loading, "still held")


func test_letting_go_keeps_the_pace() -> void:
	_press(InputDevice.Action.STRIKE)
	_hold(HumanShot.FEEL.load_time * 0.5)
	var loaded: float = _shot.load01()
	_device.held = -1
	_device.poll()
	check(_shot.hold(_device, STEP), "let go")
	_hold(0.5)
	check_equal(_shot.load01(), loaded, "pace")


func test_another_button_changes_the_stroke_and_keeps_the_pace() -> void:
	_press(InputDevice.Action.STRIKE)
	_hold(HumanShot.FEEL.load_time * 0.5)
	var loaded: float = _shot.load01()
	_press(InputDevice.Action.SLICE)
	check_equal(_shot.action, InputDevice.Action.SLICE, "stroke")
	check_equal(_shot.load01(), loaded, "pace")


func test_the_high_button_counts_at_any_time_of_the_load() -> void:
	_press(InputDevice.Action.STRIKE)
	_hold(0.2)
	check(not _shot.is_high, "flat at first")
	_device.is_high_down = true
	_hold(0.1)
	_device.is_high_down = false
	_hold(0.1)
	check(_shot.is_high, "high")


func test_timing_is_clean_around_the_best_moment_only() -> void:
	var feel: HitFeel = HumanShot.FEEL
	check_equal(feel.timing(feel.release_time, 1.0), 0.0, "the best moment")
	check_equal(feel.timing(feel.release_time + feel.clean_time * 0.9, 1.0), 0.0, "a bit early")
	check_equal(feel.timing(feel.release_time - feel.clean_time * 0.9, 1.0), 0.0, "a bit late")
	check(feel.timing(feel.release_time + feel.clean_time * 2.0, 1.0) < 0.0, "too early")
	check_equal(feel.timing(1.0, 1.0), -1.0, "much too early")
	check_equal(feel.timing(0.0, 1.0), 1.0, "still held at contact")


func test_good_timing_forgives_more() -> void:
	var feel: HitFeel = HumanShot.FEEL
	var seconds: float = feel.release_time + feel.clean_time * 1.5
	check(feel.timing(seconds, 1.4) > feel.timing(seconds, 0.7), "early")


func test_every_stroke_gets_its_pace_from_the_load() -> void:
	for type: Stroke.StrokeType in [
		Stroke.StrokeType.FOREHAND_VOLLEY,
		Stroke.StrokeType.SMASH,
		Stroke.StrokeType.BACKHAND_DROP_SHOT,
		Stroke.StrokeType.FOREHAND_DROP_VOLLEY,
	]:
		var tapped: Stroke = _touch(type, 0.0)
		var loaded: Stroke = _touch(type, 1.0)
		var gain: float = loaded.stroke_power / tapped.stroke_power
		check(gain > 1.2, "stroke %d: %.2f times as fast" % [type, gain])


func test_a_low_volley_cannot_be_hit_hard() -> void:
	_touch(Stroke.StrokeType.FOREHAND_VOLLEY, 1.0, 0.5)
	check(_shot.fit < 0.5, "below the net")
	_touch(Stroke.StrokeType.FOREHAND_VOLLEY, 1.0, 1.8)
	check_equal(_shot.fit, 1.0, "high above it")


func test_a_drop_volley_lives_from_its_timing() -> void:
	var clean: Stroke = _touch(Stroke.StrokeType.FOREHAND_DROP_VOLLEY, 0.1)
	var clean_target: float = absf(_shot.planned(clean).stroke_target.z)
	_shot.timing = -1.0
	_apply_touch(clean)
	var aimed: Stroke = _shot.planned(clean)
	check_near(absf(aimed.stroke_target.z), clean_target, 0.01, "shown where aimed until let go")
	_shot.is_timed = true
	var mistimed: Stroke = _shot.planned(clean)
	check(absf(mistimed.stroke_target.z) > clean_target + 2.0, "goes longer")
	check(mistimed.net_clearance > Player.STROKE_NET_CLEARANCE + 0.5, "sits up")


func test_the_line_of_the_tutorial_shows_the_shot_without_its_error() -> void:
	var stroke: Stroke = _touch(Stroke.StrokeType.FOREHAND_VOLLEY, 0.5)
	var planned: Stroke = _shot.planned(stroke)
	check_equal(planned.stroke_target, stroke.intended_stroke_target, "target")
	check_equal(planned.stroke_power, stroke.stroke_power, "pace")


## A volley, smash or drop shot of `type` with this share of the full load, met `height` (m) up
## near the net
func _touch(type: Stroke.StrokeType, load_share: float, height: float = 1.2) -> Stroke:
	_shot = HumanShot.new()
	_press(InputDevice.Action.STRIKE)
	_hold(HumanShot.FEEL.load_time * load_share)
	var stroke := Stroke.new()
	stroke.stroke_type = type
	stroke.step = TrajectoryStep.new(Vector3(0.0, height, 3.0), 0.0, 0)
	_apply_touch(stroke)
	return stroke


func _apply_touch(stroke: Stroke) -> void:
	var shot := ShotRisk.Shot.new()
	shot.contact = stroke.step.point
	shot.target = Vector3(1.0, 0.0, -8.0)
	shot.forward = Vector3.FORWARD
	shot.right = Vector3.RIGHT
	shot.incoming_velocity = Vector3(0.0, 0.0, 15.0)
	_shot.apply_touch(stroke, shot, 15.0, 6.0, Vector3.ZERO)


func _press(action: InputDevice.Action) -> void:
	_device.held = action
	_device.poll()
	_shot.press(action)


func _hold(seconds: float) -> void:
	for i in roundi(seconds / STEP):
		_device.poll()
		_shot.hold(_device, STEP)
