## What the device of a player does, and when it does nothing (see PlaySession.locks_input).
extends TestSuite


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
	aim.begin_flick(InputDevice.AimMode.STICK, Vector2.RIGHT, true)
	check_near(aim.value.x, 1.0, 0.01, "to the right")
	aim.begin_flick(InputDevice.AimMode.STICK, Vector2.DOWN, true)
	check_near(aim.value.y, 0.0, 0.01, "stepping in does not aim deep")
