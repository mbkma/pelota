## What the device of a player does, and when it does nothing (see PlaySession.locks_input).
extends TestSuite

const STEP: float = 1.0 / 60.0


## A device with its buttons down as the test says
class TestDevice:
	extends InputDevice
	var is_down: bool = false
	var direction := Vector2.ZERO

	func get_device_id() -> int:
		return 0

	func get_display_name() -> String:
		return "Test"

	func _read_direction() -> Vector2:
		return direction

	func _is_action_held(action: Action) -> bool:
		return is_down and action == Action.STRIKE

	func _is_high_held() -> bool:
		return is_down

	func _is_accept_held() -> bool:
		return false


func test_a_muted_device_does_nothing() -> void:
	var device := TestDevice.new()
	device.is_down = true
	device.direction = Vector2.RIGHT
	device.is_muted = true
	device.poll()
	check(not device.is_action_held(InputDevice.Action.STRIKE), "no button")
	check_equal(device.get_direction(), Vector2.ZERO, "no direction")


func test_a_button_held_since_a_lock_waits_to_be_let_go() -> void:
	var device := TestDevice.new()
	device.is_down = true
	device.is_muted = true
	device.poll()
	device.is_muted = false
	device.poll()
	check(not device.is_action_held(InputDevice.Action.STRIKE), "still held")
	check(not device.is_high_held(), "high still held")
	device.is_down = false
	device.poll()
	device.is_down = true
	device.poll()
	check(device.is_action_just_pressed(InputDevice.Action.STRIKE), "pressed anew")


func test_a_held_direction_aims_a_shot() -> void:
	var aim := ShotAim.new()
	aim.begin(InputDevice.AimMode.STICK, Vector2.RIGHT, true)
	check_near(aim.value.x, 1.0, 0.01, "to the right")
	aim.begin(InputDevice.AimMode.STICK, Vector2(0.0, 1.0), true)
	check_near(aim.value.y, 1.0, 0.01, "forward aims deep")
	aim.begin(InputDevice.AimMode.STICK, Vector2(0.0, -1.0), true)
	check_near(aim.value.y, 0.0, 0.01, "giving ground does not aim short")


func test_the_aim_follows_the_stick_everywhere() -> void:
	var aim := ShotAim.new()
	aim.begin(InputDevice.AimMode.STICK, Vector2.ZERO, true)
	for push: Vector2 in [Vector2(1.0, 0.0), Vector2(0.95, 0.0), Vector2(0.9, 0.0)]:
		aim.move(InputDevice.AimMode.STICK, push, Vector2.ZERO, STEP)
	check_near(aim.value.x, 0.9, 0.01, "eased back")
	aim.move(InputDevice.AimMode.STICK, Vector2(-0.3, 0.0), Vector2.ZERO, 1.0)
	check_near(aim.value.x, -0.3, 0.01, "a small push to the other side")
	aim.move(InputDevice.AimMode.STICK, Vector2.ONE.normalized(), Vector2.ZERO, STEP)
	check_near(aim.value.x, 1.0, 0.01, "the corner")
	check_near(aim.value.y, 1.0, 0.01, "the corner, deep")


func test_the_aim_stays_when_the_stick_springs_back() -> void:
	var aim := ShotAim.new()
	aim.begin(InputDevice.AimMode.STICK, Vector2.RIGHT, true)
	for length: float in [0.7, 0.3, 0.0, 0.0]:
		aim.move(InputDevice.AimMode.STICK, Vector2.RIGHT * length, Vector2.ZERO, STEP)
	check_near(aim.value.x, 1.0, 0.01, "still to the right")


func test_held_keys_move_the_aim() -> void:
	var aim := ShotAim.new()
	aim.begin(InputDevice.AimMode.KEYS, Vector2.ZERO, true)
	aim.move(InputDevice.AimMode.KEYS, Vector2.RIGHT, Vector2.ZERO, 0.1)
	check(aim.value.x > 0.1 and aim.value.x < 0.9, "on the way")
	var reached: float = aim.value.x
	aim.move(InputDevice.AimMode.KEYS, Vector2.ZERO, Vector2.ZERO, 0.1)
	check_equal(aim.value.x, reached, "let go")
	aim.move(InputDevice.AimMode.KEYS, Vector2.RIGHT, Vector2.ZERO, 1.0)
	check_equal(aim.value.x, 1.0, "at the line")
