## Builds a stadium of middle size (see VenueBuilder), for the bigger tour events: a second tier
## over the walkway of the first, a narrow roof along the rim with the lamps on it, and white fins
## around the outside, in a park.
class_name RingBuilder
extends VenueBuilder

const PARAPET_TOP: float = 8.6
const PARAPET_FRONT: float = 14.6
const RIM_WALL_TOP: float = 16.6
## The roof: inner and outer offset, and height
const ROOF: Vector2 = Vector2(21.0, 31.0)
const ROOF_HEIGHT: float = 22.0

var upper_rows: int = 12
var rim: Vector2 = Vector2(27.0, 15.4)
var fins: float = 3.2


func _plan() -> void:
	folder = "res://scenes/environments/venues/ring/"
	stadium_name = "Ring"
	corner_radius = 5.0
	corner_facets = 4
	shade_seed = 500
	upper_tiers = [StadiumTier.new("upper", 16.0, 0.82, upper_rows, 8.3, 0.5, 0.01, rim.y, true)]
	facade = 29.0


func _plan_courtside(courtside: ArthurAsheCourtside) -> void:
	courtside.wall_logos = [
		&"us_open_finals", &"jp_morgan", &"chase", &"emirates", &"american_express", &"usopen_org"
	]
	courtside.right_board_logos = [
		&"wilson", &"us_open", &"evian", &"usopen_org", &"deloitte", &"us_open", &"chubb"
	]
	courtside.left_board_logos = [
		&"chubb", &"usopen_org", &"argenx", &"us_open", &"fage", &"usopen_org", &"wilson"
	]


func _build_levels(geometry: FlatGeometry) -> void:
	var upper: StadiumTier = upper_tiers[0]
	shape.ring_wall(
		geometry, materials["concrete"], CROSS_AISLE_BACK, CROSS_AISLE_HEIGHT, PARAPET_TOP, true
	)
	parapet(
		geometry, "fascia", upper, PARAPET_FRONT, PARAPET_TOP - 1.3, PARAPET_TOP, CROSS_AISLE_BACK
	)
	back_wall(geometry, "concrete", upper, rim.x, rim.y)
	shape.ring_wall(geometry, materials["concrete"], rim.x, rim.y, RIM_WALL_TOP, true)
	shape.ring_floor(geometry, materials["concrete"], rim.x, facade, RIM_WALL_TOP)


func _build_roof(geometry: FlatGeometry) -> void:
	for up: bool in [true, false]:
		shape.ring_slope(
			geometry,
			materials["membrane"],
			Vector2(ROOF.x, ROOF_HEIGHT + (0.35 if up else 0.0)),
			Vector2(ROOF.y, ROOF_HEIGHT - 1.4 + (0.35 if up else 0.0)),
			up,
			0.02
		)
	shape.ring_wall(
		geometry, materials["steel"], ROOF.x, ROOF_HEIGHT - 0.1, ROOF_HEIGHT + 0.45, true, 0.0
	)
	shape.ring_wall(
		geometry, materials["steel"], ROOF.y, ROOF_HEIGHT - 1.5, ROOF_HEIGHT - 0.95, false, 0.0
	)
	for edge in shape.edge_count():
		var struts: int = maxi(1, roundi(shape.edge_length(edge, rim.x) / 6.0))
		for i in struts:
			var foot: Vector2 = shape.on_edge(edge, float(i) / struts, facade - 0.8)
			var near: Vector2 = shape.on_edge(edge, float(i) / struts, ROOF.x + 0.5)
			var base := Vector3(foot.x, RIM_WALL_TOP, foot.y)
			var top := Vector3(foot.x, ROOF_HEIGHT - 1.1, foot.y)
			geometry.beam(materials["steel"], base, top, 0.28)
			geometry.beam(materials["steel"], base, Vector3(near.x, ROOF_HEIGHT - 0.1, near.y), 0.2)
	lamps(geometry, ROOF.x - 0.25, ROOF_HEIGHT + 0.1, 3.4)


func _build_facade(geometry: FlatGeometry) -> void:
	shape.ring_wall(geometry, materials["glass"], facade - 0.5, 0.0, RIM_WALL_TOP, false, 0.03)
	for level: float in [4.2, 8.4, 12.6, RIM_WALL_TOP]:
		shape.ring_wall(geometry, materials["concrete"], facade, level - 0.35, level, false, 0.02)
		for up: bool in [true, false]:
			shape.ring_floor(
				geometry,
				materials["concrete"],
				facade - 0.5,
				facade,
				level - (0.0 if up else 0.35),
				up,
				0.02
			)
	for edge in shape.edge_count():
		var facing: Basis = StadiumShape.facing(shape.normals[edge])
		var count: int = maxi(1, roundi(shape.edge_length(edge, facade) / fins))
		for i in count:
			var at: Vector2 = shape.on_edge(edge, float(i) / count, facade + 0.3)
			geometry.box(
				materials["membrane"],
				Transform3D(facing, Vector3(at.x, ROOF_HEIGHT * 0.45, at.y)),
				Vector3(0.22, ROOF_HEIGHT * 0.9, 1.3),
				shape.shade(0.03)
			)


func _build_surroundings() -> void:
	var geometry := FlatGeometry.new()
	var scenery := VenueScenery.new(geometry, materials)
	for i in 10:
		var angle: float = TAU * i / 10.0
		scenery.tent(
			Vector2(cos(angle) * 56.0, sin(angle) * 64.0), 6.0, atan2(cos(angle), sin(angle)) + PI
		)
	_add_mesh("Grounds", geometry)
	var rng := RandomNumberGenerator.new()
	rng.seed = shade_seed
	add_trees(
		VenueScenery.tree_places(
			130, Vector2(56.0, 64.0), 4.0, 60.0, rng, func(_at: Vector2) -> bool: return true
		)
	)


func _video_boards() -> Array[Dictionary]:
	return end_boards(23.5, 19.0, Vector2(8.0, 4.0))


func _build_signs(geometry: FlatGeometry) -> void:
	ring_logos(
		geometry,
		[&"jp_morgan", &"us_open", &"usopen_org", &"us_open"],
		PARAPET_FRONT,
		PARAPET_TOP - 0.65,
		0.75,
		12.0
	)
	facade_logo(geometry, &"jp_morgan", facade + 1.0, 14.6, 2.2)
