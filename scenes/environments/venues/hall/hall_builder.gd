## Builds an indoor arena (see VenueBuilder): two tiers under a closed, dark roof with trusses and
## rows of lamps, and a cube of video boards beside the court's ends. It is always lit by the
## lamps.
class_name HallBuilder
extends VenueBuilder

const PARAPET_TOP: float = 8.6
const PARAPET_FRONT: float = 14.6
const RIM: Vector2 = Vector2(30.0, 17.8)
## The roof: height at the walls and in the middle
const ROOF: Vector2 = Vector2(25.0, 28.0)
## The trusses' lower chord; the lamps and the stadium's floodlights hang there
const RIG_HEIGHT: float = 23.0


func _plan() -> void:
	folder = "res://scenes/environments/venues/hall/"
	stadium_name = "Hall"
	corner_radius = 6.0
	corner_facets = 4
	shade_seed = 77
	upper_tiers = [StadiumTier.new("upper", 16.0, 0.84, 15, 8.3, 0.52, 0.01, RIM.y, true)]
	facade = 31.0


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
	back_wall(geometry, "concrete", upper, RIM.x, RIM.y)
	# A line of light around the hall, over the last row
	shape.ring_wall(geometry, materials["black"], RIM.x, RIM.y, ROOF.x, true, 0.0)
	shape.ring_wall(geometry, materials["ribbon"], RIM.x - 0.05, 20.4, 20.8, true, 0.0)


func _build_roof(geometry: FlatGeometry) -> void:
	var middle := Vector3(FIELD_CENTER.x, ROOF.y, FIELD_CENTER.y)
	for edge in shape.edge_count():
		var a: Vector3 = shape.point(edge, facade, ROOF.x)
		var b: Vector3 = shape.point(edge + 1, facade, ROOF.x)
		geometry.polygon(materials["black"], [a, b, middle], Vector3.DOWN)
		geometry.polygon(
			materials["shell"],
			[a + Vector3.UP * 0.6, b + Vector3.UP * 0.6, middle + Vector3.UP * 0.6],
			Vector3.UP
		)
	var reach: float = FIELD_HALF_SIZE.x + facade
	for i in 9:
		var z: float = lerpf(-44.0, 44.0, i / 8.0)
		truss(
			geometry,
			"dark_steel",
			Vector3(FIELD_CENTER.x - reach + 1.0, RIG_HEIGHT, z),
			Vector3(FIELD_CENTER.x + reach - 1.0, RIG_HEIGHT, z),
			1.6,
			3.2,
			0.16
		)
	# The rig over the court: lamps along both sides and across both ends
	for x: float in [-13.0, 13.0]:
		truss(
			geometry,
			"dark_steel",
			Vector3(x, RIG_HEIGHT - 1.4, -24.0),
			Vector3(x, RIG_HEIGHT - 1.4, 24.0),
			1.2,
			2.4,
			0.12
		)
		for i in 17:
			_lamp(geometry, Vector3(x, RIG_HEIGHT - 1.7, lerpf(-23.0, 23.0, i / 16.0)))
	for z: float in [-24.0, 24.0]:
		for i in 8:
			_lamp(geometry, Vector3(lerpf(-12.0, 12.0, i / 7.0), RIG_HEIGHT - 0.2, z))


func _lamp(geometry: FlatGeometry, at: Vector3) -> void:
	var facing: Vector3 = (Vector3(0.0, 0.0, at.z * 0.4) - at).normalized()
	var turned := Basis.looking_at(-facing, Vector3.BACK if absf(facing.y) > 0.99 else Vector3.UP)
	geometry.box(materials["dark_steel"], Transform3D(turned, at), Vector3(0.9, 0.6, 0.3))
	geometry.box(
		materials["lamp"], Transform3D(turned, at + facing * 0.16), Vector3(0.78, 0.48, 0.08)
	)


func _build_facade(geometry: FlatGeometry) -> void:
	shape.ring_wall(geometry, materials["shell"], facade, 0.0, ROOF.x + 0.6, false, 0.03)


func _video_boards() -> Array[Dictionary]:
	return end_boards(12.0, 17.4, Vector2(8.6, 4.8))


func _build_signs(geometry: FlatGeometry) -> void:
	ring_logos(
		geometry,
		[&"jp_morgan", &"us_open", &"usopen_org", &"us_open"],
		PARAPET_FRONT,
		PARAPET_TOP - 0.65,
		0.75,
		12.0
	)
