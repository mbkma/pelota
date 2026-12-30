## Online matches: the codes to join with, the messages, the lobby of two games connected on this
## computer, and the ball that flies slower to the opponent.
extends TestSuite

const ONLINE_PLAY: String = "res://scripts/core/online/online_play.gd"
const SECONDS_TO_CONNECT: float = 5.0


## Leaves the router of whoever runs the tests alone.
class NoRouter:
	extends RouterPort

	func open(_port: int) -> void:
		pass

	func close() -> void:
		pass


var _host: Node
var _guest: Node


func after_each() -> void:
	for side: Node in [_host, _guest]:
		if is_instance_valid(side):
			side.leave()
			get_tree().set_multiplayer(null, side.get_parent().get_path())
			side.get_parent().queue_free()
	_host = null
	_guest = null
	await get_tree().process_frame
	CourtSurface.current = CourtSurface.of_type(CourtSurface.Type.HARD)


func test_codes_lead_to_the_address() -> void:
	for address: String in ["192.168.178.20", "8.8.4.4", "255.255.255.255", "1.0.0.0"]:
		var code: String = JoinCode.create(address, 24871)
		check_equal(code.length(), 14, "length of " + code)
		for typed: String in [code, code.to_lower().replace("-", " "), code.replace("0", "O")]:
			var found: JoinCode = JoinCode.parse(typed, 1)
			check(found != null, "%s is a code" % typed)
			if found:
				check_equal([found.host, found.port], [address, 24871], typed)
	check_equal(JoinCode.create("", 24870), "", "no address, no code")
	check_equal(JoinCode.create("2001:db8::1", 24870), "", "no code for IPv6")


func test_typing_mistakes_are_found() -> void:
	var code: String = JoinCode.create("93.184.216.34", 24870)
	for i in code.length():
		if code[i] == "-":
			continue
		var typed: String = code
		typed[i] = "7" if code[i] != "7" else "8"
		check(JoinCode.parse(typed, 1) == null, "%s instead of %s" % [typed, code])
	for typed: String in ["", "ABC", code + "7", "hello there", "example.org:0", ":5", "a b.org"]:
		check(JoinCode.parse(typed, 1) == null, "'%s' is no code" % typed)


func test_addresses_can_be_typed() -> void:
	var expected: Dictionary[String, Array] = {
		"1.2.3.4": ["1.2.3.4", 5],
		"1.2.3.4:99": ["1.2.3.4", 99],
		" example.org ": ["example.org", 5],
		"2001:db8::1": ["2001:db8::1", 5],
		"[2001:db8::1]:99": ["2001:db8::1", 99],
	}
	for typed in expected:
		var found: JoinCode = JoinCode.parse(typed, 5)
		check(found != null, "'%s' is an address" % typed)
		if found:
			check_equal([found.host, found.port], expected[typed], typed)


func test_public_addresses() -> void:
	for address: String in ["8.8.8.8", "172.32.0.1", "100.63.0.1"]:
		check(RouterPort.is_public(address), address + " is public")
	for address: String in ["10.1.2.3", "192.168.0.1", "172.20.1.1", "100.64.0.1", "", "fe80::1"]:
		check(not RouterPort.is_public(address), "'%s' is not public" % address)


func test_messages_arrive_as_sent() -> void:
	var hit := OnlineHit.new()
	hit.stroke.stroke_type = Stroke.StrokeType.BACKHAND_LOB
	hit.stroke.stroke_power = 21.5
	hit.stroke.stroke_target = Vector3(1.0, 0.0, -9.0)
	hit.stroke.stroke_spin = Vector3(-0.25, 0.75, 0.0)
	hit.stroke.step = TrajectoryStep.new(Vector3(2.0, 1.0, 11.0), 0.0, 1)
	hit.ball_position = Vector3(2.0, 1.25, 11.5)
	hit.ball_velocity = Vector3(1.0, 8.0, -20.0)
	hit.ball_spin = Vector3(-0.25, 0.5, 0.0)
	hit.was_forced = true
	var received: OnlineHit = OnlineHit.from_floats(hit.to_floats())
	check(received != null, "a hit arrives")
	check_equal(received.to_floats(), hit.to_floats(), "the hit")
	check_equal(received.ball_velocity, hit.ball_velocity, "the ball's velocity")
	var state := OnlineState.new()
	state.placements = 7
	state.position = Vector3(1.0, 0.5, -12.0)
	state.stroke_type = Stroke.StrokeType.FOREHAND
	state.contact = Vector3(1.5, 1.0, -11.0)
	check_equal(
		OnlineState.from_floats(state.to_floats()).to_floats(), state.to_floats(), "the state"
	)
	var broken: PackedFloat32Array = hit.to_floats()
	broken[10] = NAN
	check(OnlineHit.from_floats(broken) == null, "no hit without numbers")
	broken = hit.to_floats()
	broken[0] = 99.0
	check(OnlineHit.from_floats(broken) == null, "no unknown stroke")
	check(OnlineState.from_floats([1.0, 2.0]) == null, "no state too short")


## A slower ball takes the same way, only longer.
func test_ball_flies_slower_to_the_opponent() -> void:
	var ball: Ball = load("res://scenes/ball/ball.tscn").instantiate()
	ball.initial_position = Vector3(1.0, 1.0, 11.0)
	add_child(ball)
	ball.set_physics_process(false)
	ball.apply_stroke(Vector3(0.0, 5.0, -25.0), Vector3(0.0, 0.5, 0.0), 0.0)
	var usual: TrajectoryStep = ball.predict_trajectory().back()
	ball.flight_rate = 0.8
	var slow: TrajectoryStep = ball.predict_trajectory().back()
	check(usual.point.is_equal_approx(slow.point), "the same way")
	check_near(slow.time, usual.time / 0.8, 0.001, "time")
	ball.apply_stroke(Vector3(0.0, 5.0, 25.0), Vector3.ZERO, 0.0)
	check_equal(ball.flight_rate, 1.0, "the next stroke flies at full speed")
	ball.queue_free()


## Two games meet in the lobby, pick, and start the same match; then the host leaves.
func test_lobby() -> void:
	_host = _create_side("Host")
	_guest = _create_side("Guest")
	_host.pick_character("sinner")
	_guest.pick_character("alcaraz")
	check(_host.host(), "a match is hosted")
	var port: int = _host._peer.host.get_local_port()
	check(_guest.join("127.0.0.1:%d" % port), "the address is one")
	var is_known := func() -> bool: return _host.opponent_character == "alcaraz"
	await _wait_until(is_known, "the host knows the guest's player")
	_host.pick_match(2, true, 3)
	check(not _host.can_start(), "the guest is not ready")
	_guest.set_guest_ready(true)
	await _wait_until(_host.can_start, "the guest is ready")
	check(not _guest.can_start(), "only the host starts")
	_host.start_match()
	await _wait_until(_guest.is_playing, "the match begins")
	check_equal(_guest.venue_index, 2, "the venue")
	check_equal(GlobalGameData.best_of_sets, 3, "the sets")
	check_equal(_guest.conditions.wind, _host.conditions.wind, "the wind")
	check_equal(_guest.gusts.randf(), _host.gusts.randf(), "the gusts")
	check(_host.is_remote(1) and _guest.is_remote(0), "each plays its own player")
	var reasons: PackedStringArray = []
	_guest.connection_lost.connect(func(reason: String) -> void: reasons.append(reason))
	_host.leave()
	await _wait_until(func() -> bool: return not reasons.is_empty(), "the guest is told")
	check(not _guest.is_playing(), "the match is over")


## One of two games, each with a connection of its own.
func _create_side(side_name: String) -> Node:
	var branch := Node.new()
	branch.name = side_name
	add_child(branch)
	get_tree().set_multiplayer(MultiplayerAPI.create_default_interface(), branch.get_path())
	var side: Node = load(ONLINE_PLAY).new()
	side.name = "OnlinePlay"
	side._router.free()
	side._router = NoRouter.new()
	branch.add_child(side)
	return side


func _wait_until(is_done: Callable, what: String) -> void:
	var deadline: int = Time.get_ticks_msec() + int(SECONDS_TO_CONNECT * 1000)
	while not is_done.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	check(is_done.call(), what)
