## Builds the grass court stadium of Wimbledon (see VenueBuilder): a low, intimate bowl all in dark
## green, two tiers under a white roof that is close above the last rows. Its fixed ring is made of
## arched bays of cloth between green trusses; the cloth that closes over the court is parked in
## folds at the near end. Outside, green walls with tall white windows under a pitched eave.
class_name WimbledonBuilder
extends VenueBuilder

const TERRACE_WALL_TOP: float = 7.0
const RIM: Vector2 = Vector2(39.0, 18.6)
## The roof's inner and outer edge: offset and height
const ROOF_INNER: Vector2 = Vector2(18.5, 25.0)
const ROOF_OUTER: Vector2 = Vector2(42.5, 21.6)
const ROOF_TRUSS_HEIGHT: float = 2.4
## Folds of the parked cloth: how many, their depth and height, and where they begin (z)
const FOLDS: int = 9
const FOLD_SIZE: Vector2 = Vector2(1.7, 4.6)
const FOLDS_FROM: float = 41.0


func _plan() -> void:
	folder = "res://scenes/environments/venues/wimbledon/"
	stadium_name = "Wimbledon"
	corner_facets = 4
	shade_seed = 1877
	upper_tiers = [StadiumTier.new("terrace", 15.75, 0.82, 26, 6.75, 0.38, 0.006, RIM.y, true)]
	facade = 40.0


func _plan_courtside(courtside: ArthurAsheCourtside) -> void:
	# The walls stay almost bare.
	courtside.wall_logos = [&"us_open_finals", &"american_express"]
	courtside.right_board_logos = [&"usopen_org", &"us_open", &"usopen_org"]
	courtside.left_board_logos = [&"usopen_org", &"us_open", &"usopen_org"]


func _build_levels(geometry: FlatGeometry) -> void:
	var terrace: StadiumTier = upper_tiers[0]
	parapet(geometry, "tier_wall", terrace, CROSS_AISLE_BACK, CROSS_AISLE_HEIGHT, TERRACE_WALL_TOP)
	back_wall(geometry, "concrete", terrace, RIM.x, RIM.y)
	shape.ring_wall(geometry, materials["tier_wall"], RIM.x, RIM.y, ROOF_OUTER.y, true, 0.0)
	shape.ring_wall(geometry, materials["tier_wall"], RIM.x + 0.2, 0.0, RIM.y, true, 0.0)


func _build_roof(geometry: FlatGeometry) -> void:
	shape.ring_wall(
		geometry,
		materials["fascia"],
		ROOF_INNER.x,
		ROOF_INNER.y - 0.3,
		ROOF_INNER.y + ROOF_TRUSS_HEIGHT + 0.3,
		true,
		0.0
	)
	for edge in shape.edge_count():
		var bays: int = maxi(1, roundi(shape.edge_length(edge, 30.0) / 6.5))
		for bay in bays:
			_build_bay(geometry, edge, float(bay) / bays, float(bay + 1) / bays)
			var inner: Vector2 = shape.on_edge(edge, float(bay) / bays, ROOF_INNER.x)
			var outer: Vector2 = shape.on_edge(edge, float(bay) / bays, ROOF_OUTER.x)
			truss(
				geometry,
				"steel",
				Vector3(inner.x, ROOF_INNER.y, inner.y),
				Vector3(outer.x, ROOF_OUTER.y, outer.y),
				ROOF_TRUSS_HEIGHT,
				3.0,
				0.22
			)
			# A slender column on the rim, behind the last row
			var column: Vector2 = shape.on_edge(edge, float(bay) / bays, RIM.x - 0.3)
			geometry.beam(
				materials["steel"],
				Vector3(column.x, RIM.y, column.y),
				Vector3(column.x, 23.0, column.y),
				0.28
			)
	lamps(geometry, ROOF_INNER.x - 0.4, ROOF_INNER.y - 0.2, 3.4)
	_build_parked_cloth(geometry)


## An arched bay of cloth between two trusses, between `from` and `to` along `edge`.
func _build_bay(geometry: FlatGeometry, edge: int, from: float, to: float) -> void:
	const STEPS: int = 6
	for i in STEPS:
		var t0: float = float(i) / STEPS
		var t1: float = float(i + 1) / STEPS
		var points := PackedVector3Array()
		for corner: Vector2 in [Vector2(t0, 0), Vector2(t1, 0), Vector2(t1, 1), Vector2(t0, 1)]:
			var place: Vector2 = ROOF_INNER.lerp(ROOF_OUTER, corner.y)
			var at: Vector2 = shape.on_edge(edge, lerpf(from, to, corner.x), place.x)
			var arch: float = sin(corner.x * PI) * lerpf(1.3, 0.5, corner.y)
			points.append(Vector3(at.x, place.y + ROOF_TRUSS_HEIGHT + arch, at.y))
		geometry.quad(
			materials["membrane"],
			points[0],
			points[1],
			points[2],
			points[3],
			Vector3.UP,
			shape.shade(0.02)
		)


## The cloth that closes over the court, folded over the near end, and the rails it runs on.
func _build_parked_cloth(geometry: FlatGeometry) -> void:
	var half_width: float = FIELD_HALF_SIZE.x + ROOF_INNER.x + 1.5
	var rail: float = ROOF_INNER.y + ROOF_TRUSS_HEIGHT + 1.7
	for side: float in [-1.0, 1.0]:
		var x: float = FIELD_CENTER.x + side * half_width
		geometry.beam(materials["steel"], Vector3(x, rail, -58.0), Vector3(x, rail, 58.0), 0.7)
	for fold in FOLDS:
		var z: float = FOLDS_FROM + fold * FOLD_SIZE.x
		var crest: float = rail + FOLD_SIZE.y
		const STEPS: int = 14
		for i in STEPS:
			var a := Vector2(lerpf(-1.0, 1.0, float(i) / STEPS), 0.0)
			var b := Vector2(lerpf(-1.0, 1.0, float(i + 1) / STEPS), 0.0)
			a.y = (1.0 - a.x * a.x) * 2.2
			b.y = (1.0 - b.x * b.x) * 2.2
			var x0: float = FIELD_CENTER.x + a.x * half_width
			var x1: float = FIELD_CENTER.x + b.x * half_width
			for half: float in [0.0, 1.0]:
				var valley: float = z + half * FOLD_SIZE.x
				var middle: float = z + FOLD_SIZE.x * 0.5
				geometry.quad(
					materials["membrane"],
					Vector3(x0, rail + 0.6 + a.y, valley),
					Vector3(x1, rail + 0.6 + b.y, valley),
					Vector3(x1, crest + b.y, middle),
					Vector3(x0, crest + a.y, middle),
					Vector3(0.0, 0.3, half * 2.0 - 1.0),
					shape.shade(0.02)
				)
			geometry.beam(
				materials["steel"],
				Vector3(x0, rail + 0.4 + a.y, z),
				Vector3(x1, rail + 0.4 + b.y, z),
				0.3
			)


func _build_facade(geometry: FlatGeometry) -> void:
	shape.ring_wall(geometry, materials["brick"], facade, 0.0, ROOF_OUTER.y - 0.4, false, 0.02)
	shape.ring_floor(geometry, materials["concrete"], RIM.x, facade, ROOF_OUTER.y - 0.4, true, 0.0)
	for edge in shape.edge_count():
		var length: float = shape.edge_length(edge, facade)
		var facing: Basis = StadiumShape.facing(shape.normals[edge])
		var bays: int = maxi(1, roundi(length / 5.2))
		for bay in bays:
			for storey: Vector2 in [Vector2(2.6, 3.4), Vector2(8.4, 4.2), Vector2(14.6, 4.2)]:
				var at: Vector2 = shape.on_edge(edge, (bay + 0.5) / bays, facade)
				_window(geometry, facing, Vector3(at.x, storey.x, at.y), Vector2(2.2, storey.y))
			var pier: Vector2 = shape.on_edge(edge, float(bay) / bays, facade + 0.2)
			geometry.box(
				materials["tier_wall"],
				Transform3D(facing, Vector3(pier.x, ROOF_OUTER.y * 0.5, pier.y)),
				Vector3(0.5, ROOF_OUTER.y - 0.6, 0.5)
			)
	for height: float in [5.6, 11.9]:
		shape.ring_wall(
			geometry, materials["partition"], facade + 0.3, height, height + 0.35, false, 0.0
		)
		shape.ring_floor(
			geometry, materials["partition"], facade, facade + 0.3, height + 0.35, true, 0.0
		)


## A tall window in a white frame, `size` big, its middle at `at`.
func _window(geometry: FlatGeometry, facing: Basis, at: Vector3, size: Vector2) -> void:
	geometry.box(
		materials["partition"],
		Transform3D(facing, at + facing.z * 0.04),
		Vector3(size.x + 0.3, size.y + 0.3, 0.12)
	)
	geometry.box(
		materials["black"], Transform3D(facing, at + facing.z * 0.08), Vector3(size.x, size.y, 0.1)
	)
	geometry.box(
		materials["partition"],
		Transform3D(facing, at + facing.z * 0.13),
		Vector3(0.08, size.y, 0.06)
	)
	for bar in 3:
		var height: float = size.y * ((bar + 1) * 0.25 - 0.5)
		geometry.box(
			materials["partition"],
			Transform3D(facing, at + facing.z * 0.13 + Vector3.UP * height),
			Vector3(size.x, 0.06, 0.06)
		)


func _video_boards() -> Array[Dictionary]:
	return [
		corner_board(0, ROOF_INNER.x - 0.6, 21.9, Vector2(7.4, 4.2)),
		corner_board(2, ROOF_INNER.x - 0.6, 21.9, Vector2(7.4, 4.2)),
	]


func _flag_place() -> Vector3:
	return Vector3(FIELD_CENTER.x, ROOF_INNER.y - 0.4, -FIELD_HALF_SIZE.y - ROOF_INNER.x + 0.8)


func _build_signs(geometry: FlatGeometry) -> void:
	var height: float = (CROSS_AISLE_HEIGHT + TERRACE_WALL_TOP) * 0.5
	ring_logos(geometry, [&"arthur_ashe_stadium"], CROSS_AISLE_BACK, height, 0.36, 40.0)
	facade_logo(geometry, &"arthur_ashe_stadium", facade + 0.6, 19.4, 1.1)
	facade_logo(geometry, &"us_open", facade + 0.6, 16.6, 2.4)
