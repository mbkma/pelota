## Builds the hard court arena of the Australian Open (see VenueBuilder): a round, bright blue bowl
## with a ring of boxes and light ribbons between its two tiers, under a white roof whose two shells
## are slid open over the long sides on trusses. Outside, glass behind tall white fins that lean
## out.
class_name AustralianOpenBuilder
extends VenueBuilder

const SECOND_WALL_TOP: float = 7.0
const BOX_GLASS: float = 24.6
const BOX_HEIGHTS: Vector2 = Vector2(11.0, 13.9)
const UPPER_PARAPET: Vector3 = Vector3(22.2, 13.9, 15.9)
const RIBBON_HEIGHT: float = 0.5
const RIM: Vector2 = Vector2(44.0, 27.5)
const RIM_WALL_TOP: float = 30.0
## The fixed roof's inner and outer edge: offset and height
const ROOF_INNER: Vector2 = Vector2(27.0, 36.0)
const ROOF_OUTER: Vector2 = Vector2(48.0, 32.0)
const TRUSS_HEIGHT: float = 3.4
## The open shells: from where (x), how wide and how long (half), and how high they arch
const SHELL_FROM: float = 41.0
const SHELL_WIDTH: float = 24.0
const SHELL_HALF_LENGTH: float = 47.0
const SHELL_ARCH: float = 5.0


func _plan() -> void:
	folder = "res://scenes/environments/venues/australian_open/"
	stadium_name = "AustralianOpen"
	corner_facets = 8
	shade_seed = 1905
	upper_tiers = [
		StadiumTier.new("second", 15.75, 0.82, 9, 6.75, 0.41, 0.01, BOX_HEIGHTS.x, true),
		StadiumTier.new("upper", 22.5, 0.8, 25, 15.5, 0.44, 0.005, RIM.y, true),
	]
	facade = 45.0


func _plan_courtside(courtside: ArthurAsheCourtside) -> void:
	courtside.wall_logos = [
		&"us_open_finals", &"jp_morgan", &"chase", &"emirates", &"american_express", &"usopen_org"
	]
	courtside.right_board_logos = [&"emirates", &"us_open", &"usopen_org", &"us_open", &"emirates"]
	courtside.left_board_logos = courtside.right_board_logos


func _build_levels(geometry: FlatGeometry) -> void:
	var second: StadiumTier = upper_tiers[0]
	var upper: StadiumTier = upper_tiers[1]
	parapet(geometry, "tier_wall", second, CROSS_AISLE_BACK, CROSS_AISLE_HEIGHT, SECOND_WALL_TOP)
	back_wall(geometry, "concrete", second, BOX_GLASS, BOX_HEIGHTS.x)
	glass_front(geometry, BOX_GLASS, BOX_HEIGHTS.x, BOX_HEIGHTS.y, 2.0)
	parapet(
		geometry, "fascia", upper, UPPER_PARAPET.x, UPPER_PARAPET.y + RIBBON_HEIGHT, UPPER_PARAPET.z
	)
	shape.ring_wall(
		geometry,
		materials["ribbon"],
		UPPER_PARAPET.x,
		UPPER_PARAPET.y,
		UPPER_PARAPET.y + RIBBON_HEIGHT,
		true,
		0.0
	)
	shape.ring_floor(
		geometry, materials["fascia"], UPPER_PARAPET.x, BOX_GLASS, UPPER_PARAPET.y, false, 0.0
	)
	back_wall(geometry, "concrete", upper, RIM.x, RIM.y)
	shape.ring_wall(geometry, materials["fascia"], RIM.x, RIM.y, RIM_WALL_TOP, true, 0.0)
	shape.ring_floor(geometry, materials["concrete"], RIM.x, facade, RIM_WALL_TOP)


func _build_roof(geometry: FlatGeometry) -> void:
	shape.ring_slope(
		geometry,
		materials["membrane"],
		Vector2(ROOF_INNER.x, ROOF_INNER.y + TRUSS_HEIGHT),
		Vector2(ROOF_OUTER.x, ROOF_OUTER.y + 1.2),
		true,
		0.02
	)
	shape.ring_wall(
		geometry,
		materials["membrane"],
		ROOF_OUTER.x,
		ROOF_OUTER.y - 0.6,
		ROOF_OUTER.y + 1.2,
		false,
		0.0
	)
	shape.ring_wall(
		geometry,
		materials["ribbon"],
		ROOF_INNER.x - 0.05,
		ROOF_INNER.y + TRUSS_HEIGHT - 0.7,
		ROOF_INNER.y + TRUSS_HEIGHT - 0.3,
		true,
		0.0
	)
	for edge in shape.edge_count():
		var a: Vector2 = shape.at(edge, ROOF_INNER.x)
		var b: Vector2 = shape.at(edge + 1, ROOF_INNER.x)
		truss(
			geometry,
			"steel",
			Vector3(a.x, ROOF_INNER.y, a.y),
			Vector3(b.x, ROOF_INNER.y, b.y),
			TRUSS_HEIGHT,
			3.4,
			0.36
		)
		var arms: int = maxi(1, roundi(shape.edge_length(edge, ROOF_INNER.x) / 9.0))
		for i in arms:
			var inner: Vector2 = shape.on_edge(edge, float(i) / arms, ROOF_INNER.x)
			var outer: Vector2 = shape.on_edge(edge, float(i) / arms, ROOF_OUTER.x - 0.5)
			truss(
				geometry,
				"steel",
				Vector3(inner.x, ROOF_INNER.y, inner.y),
				Vector3(outer.x, ROOF_OUTER.y - 1.2, outer.y),
				2.0,
				4.0,
				0.26
			)
	lamps(geometry, ROOF_INNER.x - 0.4, ROOF_INNER.y - 0.2, 2.4)
	_build_shells(geometry)


## The two shells of the roof, slid open over the long sides, and the trusses they run on.
func _build_shells(geometry: FlatGeometry) -> void:
	const ACROSS: int = 14
	const ALONG: int = 16
	var base: float = ROOF_INNER.y + TRUSS_HEIGHT + 2.6
	for side: float in [-1.0, 1.0]:
		var arch := func(u: float, v: float) -> Vector3:
			var rise: float = sin(u * PI * 0.85 + 0.15) * SHELL_ARCH * (1.0 - 0.35 * v * v)
			return Vector3(
				FIELD_CENTER.x + side * (SHELL_FROM + u * SHELL_WIDTH),
				base + rise,
				v * SHELL_HALF_LENGTH
			)
		for i in ACROSS:
			for j in ALONG:
				var u0: float = float(i) / ACROSS
				var u1: float = float(i + 1) / ACROSS
				var v0: float = lerpf(-1.0, 1.0, float(j) / ALONG)
				var v1: float = lerpf(-1.0, 1.0, float(j + 1) / ALONG)
				geometry.quad(
					materials["membrane"],
					arch.call(u0, v0),
					arch.call(u1, v0),
					arch.call(u1, v1),
					arch.call(u0, v1),
					Vector3.UP,
					shape.shade(0.015)
				)
				geometry.beam(
					materials["steel"],
					arch.call(u0, v0) + Vector3.DOWN * 0.35,
					arch.call(u1, v0) + Vector3.DOWN * 0.35,
					0.35
				)
	# Across the ends run the trusses the shells slide on, on pairs of columns.
	for end: float in [-1.0, 1.0]:
		var z: float = end * (SHELL_HALF_LENGTH + 0.8)
		var reach: float = SHELL_FROM + SHELL_WIDTH + 1.5
		truss(
			geometry,
			"steel",
			Vector3(FIELD_CENTER.x - reach, base - 4.4, z),
			Vector3(FIELD_CENTER.x + reach, base - 4.4, z),
			4.0,
			4.2,
			0.6
		)
		for side: float in [-1.0, 1.0]:
			for x: float in [reach - 1.0, reach - 9.0]:
				geometry.beam(
					materials["steel"],
					Vector3(FIELD_CENTER.x + side * (x + 3.0), 0.0, z),
					Vector3(FIELD_CENTER.x + side * x, base - 4.4, z),
					1.3
				)


func _build_facade(geometry: FlatGeometry) -> void:
	shape.ring_wall(geometry, materials["glass"], facade, 4.5, RIM_WALL_TOP, false, 0.05)
	shape.ring_wall(geometry, materials["brick"], facade, 0.0, 4.5, false, 0.02)
	for storey in 5:
		var height: float = 4.5 + storey * 6.0
		shape.ring_wall(
			geometry, materials["partition"], facade + 0.1, height, height + 0.6, false, 0.0
		)
	for edge in shape.edge_count():
		var fins: int = maxi(1, roundi(shape.edge_length(edge, facade) / 3.0))
		var out: Vector3 = shape.outward(edge)
		for i in fins:
			var at: Vector2 = shape.on_edge(edge, float(i) / fins, facade)
			var foot: Vector3 = Vector3(at.x, 0.0, at.y) + out * 0.8
			var top: Vector3 = Vector3(at.x, ROOF_OUTER.y, at.y) + out * 3.0
			geometry.beam(materials["membrane"], foot, top, 0.5)
			geometry.beam(materials["steel"], foot.lerp(top, 0.8), Vector3(at.x, 28.0, at.y), 0.2)


func _video_boards() -> Array[Dictionary]:
	var boards: Array[Dictionary] = end_boards(
		ROOF_INNER.x - 1.0, ROOF_INNER.y - 4.2, Vector2(12.0, 6.75)
	)
	for corner in 4:
		boards.append(
			corner_board(corner, ROOF_INNER.x - 1.0, ROOF_INNER.y - 3.7, Vector2(9.6, 5.4))
		)
	return boards


func _flag_place() -> Vector3:
	return Vector3(
		FIELD_CENTER.x + 11.0, ROOF_INNER.y - 0.6, -FIELD_HALF_SIZE.y - ROOF_INNER.x + 0.6
	)


func _build_signs(geometry: FlatGeometry) -> void:
	var height: float = (CROSS_AISLE_HEIGHT + SECOND_WALL_TOP) * 0.5
	ring_logos(geometry, [&"arthur_ashe_stadium"], CROSS_AISLE_BACK, height, 0.4, 40.0)
	ring_logos(
		geometry,
		[&"jp_morgan", &"us_open", &"emirates", &"us_open"],
		UPPER_PARAPET.x,
		(UPPER_PARAPET.y + RIBBON_HEIGHT + UPPER_PARAPET.z) * 0.5,
		0.75,
		11.0
	)
	facade_logo(geometry, &"arthur_ashe_stadium", facade + 3.6, 25.0, 2.0)
