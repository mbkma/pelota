## Builds the court of a small club that hosts a Challenger (see VenueBuilder): five rows of seats
## along either side and none behind the baselines, tents and a club house, the club's other courts
## next door, and trees all around. The TV cameras stand on scaffolds behind the walls.
class_name ClubBuilder
extends VenueBuilder

const ROWS: int = 5
const STAND_TOP: float = 2.1
## Where the club's fence runs (offset from the field)
const FENCE: float = 16.5
const MASTS: Vector3 = Vector3(23.0, 15.0, 25.0)
const LAWN_HEIGHT: float = -0.02


func _plan() -> void:
	folder = "res://scenes/environments/venues/club/"
	stadium_name = "Club"
	corner_facets = 1
	shade_seed = 12
	# The ground around it is a lawn.
	materials_in_place = {"plaza": "lawn"}


func _plan_lower_tier() -> StadiumTier:
	shape.sides_only = true
	return StadiumTier.new(
		"lower", ArthurAsheCourtside.PIT_DEPTH, 0.85, ROWS, 0.55, 0.3, 0.006, STAND_TOP, true
	)


func _build_lower_back(geometry: FlatGeometry) -> void:
	var back: float = lower.back()
	stands.close_ends(geometry, lower, "tier_wall")
	shape.ring_wall(geometry, materials["tier_wall"], back, 0.0, STAND_TOP + 0.9, false)
	shape.ring_wall(
		geometry, materials["tier_wall"], back, lower.row_height(ROWS - 1), STAND_TOP + 0.9, true
	)
	shape.sides_only = false


func _plan_courtside(courtside: ArthurAsheCourtside) -> void:
	courtside.wall_logos = [&"us_open_finals", &"jp_morgan", &"chase", &"american_express"]
	courtside.right_board_logos = [&"wilson", &"us_open", &"evian", &"usopen_org", &"deloitte"]
	courtside.left_board_logos = [&"chubb", &"usopen_org", &"argenx", &"us_open", &"fage"]


func _build_surroundings() -> void:
	var geometry := FlatGeometry.new()
	var scenery := VenueScenery.new(geometry, materials)
	shape.ring_floor(geometry, materials["paving"], 0.0, FENCE - 3.0, LAWN_HEIGHT, true, 0.0)
	add_masts(scenery, MASTS, Vector2i(4, 2))
	# The other courts, along both sides
	var reach: float = FIELD_HALF_SIZE.x + FENCE
	for side: float in [-1.0, 1.0]:
		for i in 2:
			var center := Vector2(FIELD_CENTER.x + side * (reach + 9.5 + i * 18.0), -2.0)
			scenery.court(center, Vector2(9.0, 18.0))
		var near: float = FIELD_CENTER.x + side * (reach + 0.3)
		var far: float = near + side * 36.4
		for z: float in [-20.2, 16.2]:
			scenery.fence(Vector2(near, z), Vector2(far, z), 3.4, 1.8)
		for x: float in [near, far]:
			scenery.fence(Vector2(x, -20.2), Vector2(x, 16.2), 3.4, 0.0)
	# Tents along the way in, and the club house at the far end
	for i in 4:
		scenery.tent(Vector2(-14.0 + i * 9.3, 41.0), 5.0, PI)
	for side: float in [-1.0, 1.0]:
		scenery.tent(Vector2(FIELD_CENTER.x + side * 18.0, -36.0), 5.0, 0.0)
	scenery.house(Vector2(-2.0, -58.0), Vector3(34.0, 6.6, 12.0), 0.0, "plaster", Color.WHITE)
	scenery.house(Vector2(24.0, -56.0), Vector3(11.0, 4.0, 9.0), PI * 0.5, "timber", Color.WHITE)
	for i in 24:
		var x: float = -26.0 + i * 2.2
		var post := Vector3(x, 0.0, -47.0)
		if i % 4 == 0:
			geometry.beam(materials["white"], post, post + Vector3.UP * 3.0, 0.16)
	geometry.box(
		materials["membrane"],
		Transform3D(Basis(Vector3.RIGHT, 0.09), Vector3(-2.0, 3.2, -49.4)),
		Vector3(40.0, 0.12, 5.4)
	)
	_add_mesh("Grounds", geometry)

	var rng := RandomNumberGenerator.new()
	rng.seed = shade_seed
	add_trees(
		VenueScenery.tree_places(150, Vector2(27.0, 36.0), 1.0, 62.0, rng, _is_free_for_a_tree)
	)


## Not on the courts next door, nor in the club house.
func _is_free_for_a_tree(at: Vector2) -> bool:
	var beside_courts: bool = absf(at.x) < 68.0 and at.y > -23.0 and at.y < 19.0
	var in_house: bool = absf(at.x) < 34.0 and at.y < -40.0 and at.y > -68.0
	return not beside_courts and not in_house


func _video_boards() -> Array[Dictionary]:
	return [corner_board(2, 7.5, 5.4, Vector2(4.4, 2.5))]
