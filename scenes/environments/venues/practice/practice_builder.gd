## Builds a training ground (see VenueBuilder): a row of fenced courts among trees, without stands,
## cameras or boards. The player trains on the one in the middle.
class_name PracticeBuilder
extends VenueBuilder

const FENCE_HEIGHT: float = 3.6
const SCREEN_HEIGHT: float = 2.0
## Courts on either side of the one in the middle, and how far apart they are
const NEIGHBORS: int = 2


func _plan() -> void:
	folder = "res://scenes/environments/venues/practice/"
	stadium_name = "Practice"
	corner_facets = 1
	shade_seed = 5
	materials_in_place = {"plaza": "lawn"}


## Nobody watches.
func _plan_lower_tier() -> StadiumTier:
	return StadiumTier.new("lower", 2.2, 0.85, 0, 0.0, 0.0, 0.0, 0.0, false)


func _build_court_level() -> FlatGeometry:
	var geometry := FlatGeometry.new()
	var scenery := VenueScenery.new(geometry, materials)
	var pitch: float = FIELD_HALF_SIZE.x * 2.0
	geometry.quad(
		materials["plaza"],
		Vector3(-300.0, -0.05, -300.0),
		Vector3(300.0, -0.05, -300.0),
		Vector3(300.0, -0.05, 300.0),
		Vector3(-300.0, -0.05, 300.0),
		Vector3.UP
	)
	for side in range(-NEIGHBORS, NEIGHBORS + 1):
		var center := Vector2(FIELD_CENTER.x + side * pitch, 0.0)
		if side == 0:
			_field(geometry)
		else:
			scenery.court(center, FIELD_HALF_SIZE)
	# Fences behind the baselines, with windscreens, and lower ones between the courts
	var reach: float = pitch * (NEIGHBORS + 0.5)
	for z: float in [-FIELD_HALF_SIZE.y, FIELD_HALF_SIZE.y]:
		scenery.fence(
			Vector2(FIELD_CENTER.x - reach, z),
			Vector2(FIELD_CENTER.x + reach, z),
			FENCE_HEIGHT,
			SCREEN_HEIGHT
		)
	for i in NEIGHBORS * 2 + 2:
		var x: float = FIELD_CENTER.x - reach + i * pitch
		var is_outer: bool = i == 0 or i == NEIGHBORS * 2 + 1
		scenery.fence(
			Vector2(x, -FIELD_HALF_SIZE.y),
			Vector2(x, FIELD_HALF_SIZE.y),
			FENCE_HEIGHT if is_outer else 1.6,
			SCREEN_HEIGHT if is_outer else 0.0
		)
	return geometry


## The surround of the court in the middle; the court itself is the stadium scene's.
func _field(geometry: FlatGeometry) -> void:
	var from := FIELD_CENTER - FIELD_HALF_SIZE
	var to := FIELD_CENTER + FIELD_HALF_SIZE
	geometry.quad(
		materials["field"],
		Vector3(from.x, -0.01, from.y),
		Vector3(to.x, -0.01, from.y),
		Vector3(to.x, -0.01, to.y),
		Vector3(from.x, -0.01, to.y),
		Vector3.UP
	)


func _build_surroundings() -> void:
	var geometry := FlatGeometry.new()
	var scenery := VenueScenery.new(geometry, materials)
	for z: float in [-26.0, 26.0]:
		geometry.quad(
			materials["paving"],
			Vector3(-62.0, -0.03, z - 1.8),
			Vector3(62.0, -0.03, z - 1.8),
			Vector3(62.0, -0.03, z + 1.8),
			Vector3(-62.0, -0.03, z + 1.8),
			Vector3.UP
		)
	scenery.house(Vector2(-6.0, -44.0), Vector3(30.0, 6.4, 11.0), 0.0, "timber", Color.WHITE)
	scenery.house(Vector2(30.0, -42.0), Vector3(12.0, 4.2, 8.0), 0.0, "plaster", Color.WHITE)
	for x: float in [-46.0, -24.0, 23.0, 46.0]:
		for z: float in [-21.8, 21.8]:
			scenery.light_mast(Vector2(x, z), 11.0, Vector2i(3, 1))
	_add_mesh("Grounds", geometry)
	var rng := RandomNumberGenerator.new()
	rng.seed = shade_seed
	add_trees(
		VenueScenery.tree_places(140, Vector2(62.0, 28.5), 1.0, 45.0, rng, _is_free_for_a_tree)
	)


## Not in the houses, nor right in front of them.
func _is_free_for_a_tree(at: Vector2) -> bool:
	return not (at.x > -27.0 and at.x < 42.0 and at.y < -28.0 and at.y > -56.0)
