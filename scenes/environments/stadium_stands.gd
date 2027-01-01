class_name StadiumStands
extends RefCounted
## The stands of a stadium: the rows of its tiers (see StadiumTier) around the field, their aisles
## with steps, the seats on them and the TV camera platforms behind the baselines. Used by the
## builders of the stadiums (see ArthurAsheBuilder and VenueBuilder).

## Seat width (m), gap kept to aisles and kinks, and aisle width
const SEAT_WIDTH: float = 0.52
const SEAT_GAP: float = 0.1
const AISLE_WIDTH: float = 1.2
## Seats of a row between two aisles, roughly (m)
const SECTION_LENGTH: float = 9.0
## Suites along the suite rings, roughly (m)
const SUITE_LENGTH: float = 4.6
## Where the seat stands on its row, from the row's front (share of the row's depth): far enough
## back that a spectator's feet stay on the row
const SEAT_POSITION: float = 0.68
## Height (m) a spectator sits at, and where the seat's back begins behind its middle. The crowd is
## made to sit there (see make_crowd_levels.py of the CrowdRefiner).
const SEAT_HEIGHT: float = 0.43
const SEAT_BACK: float = 0.17

## TV camera platforms in the stands behind both baselines, where the match's TV cameras and the
## broadcast cameras stand (see the stadium scene; the main camera's place was measured from the
## US Open 2025 final):
## half width, and the lower and upper deck (front offset, back offset, floor height)
const PLATFORM_HALF_WIDTH: float = 2.3
const LOWER_PLATFORM: Vector3 = Vector3(6.9, 9.9, 5.35)
const UPPER_PLATFORM: Vector3 = Vector3(9.9, 13.6, 8.2)

## Spectators' seats per section name (see StadiumSeating)
var sections: Dictionary[String, PackedVector4Array] = {}

var _shape: StadiumShape
## Middle (x, z) and half size (m) of the field inside the field wall
var _center: Vector2
var _field: Vector2
var _materials: Dictionary[String, Material]


func _init(
	shape: StadiumShape,
	field_center: Vector2,
	field_half_size: Vector2,
	materials: Dictionary[String, Material]
) -> void:
	_shape = shape
	_center = field_center
	_field = field_half_size
	_materials = materials


## The rows of a tier with their seats, and its aisles with their steps.
func build_rows(geometry: FlatGeometry, tier: StadiumTier) -> void:
	for row in tier.rows:
		var front: float = tier.row_front(row)
		var height: float = tier.row_height(row)
		_shape.ring_floor(
			geometry, _materials["concrete"], front, front + tier.depth, height, true, 0.03
		)
		if row > 0:
			_shape.ring_wall(
				geometry,
				_materials["concrete"],
				front,
				tier.row_height(row - 1),
				height,
				true,
				0.03
			)
	for edge in range(_shape.edge_count()).filter(_shape.builds):
		var aisles: PackedFloat32Array = _aisles(tier, edge)
		for t in aisles:
			if t > 0.0:
				_build_aisle(geometry, tier, edge, t)
		if _is_aisle_vertex(tier, edge):
			_build_aisle(geometry, tier, edge, 0.0)
		for row in tier.rows:
			add_row_seats(tier, edge, row, aisles)


## Low walls of `material`, `height` above the rows, up one side of every aisle of `tier`.
func build_parapets(
	geometry: FlatGeometry, tier: StadiumTier, material: String, height: float
) -> void:
	for edge in range(_shape.edge_count()).filter(_shape.builds):
		var along: Vector2 = _shape.directions[edge]
		var places: PackedFloat32Array = _aisles(tier, edge)
		if _is_aisle_vertex(tier, edge):
			places.append(0.0)
		for t in places:
			for row in tier.rows:
				var sides: Array[PackedVector3Array] = []
				for shift: float in [0.0, 0.1]:
					var side: Vector2 = along * (AISLE_WIDTH * 0.5 + shift)
					var near: Vector2 = _shape.on_edge(edge, t, tier.row_front(row)) + side
					var far: Vector2 = _shape.on_edge(edge, t, tier.row_front(row + 1)) + side
					var low: float = tier.row_height(row)
					var high: float = tier.row_height(row + 1) if row + 1 < tier.rows else low
					var corners := PackedVector3Array(
						[
							Vector3(near.x, low - 0.3, near.y),
							Vector3(far.x, low - 0.3, far.y),
							Vector3(far.x, high + height, far.y),
							Vector3(near.x, low + height, near.y),
						]
					)
					sides.append(corners)
				var out := Vector3(along.x, 0.0, along.y)
				var a: PackedVector3Array = sides[0]
				var b: PackedVector3Array = sides[1]
				geometry.quad(_materials[material], a[0], a[1], a[2], a[3], -out)
				geometry.quad(_materials[material], b[0], b[1], b[2], b[3], out)
				geometry.quad(_materials[material], a[3], a[2], b[2], b[3], Vector3.UP)
				if row == 0:
					geometry.quad(
						_materials[material], a[0], b[0], b[3], a[3], -_shape.outward(edge)
					)


## Closes the ends of a tier built along the sides only (see StadiumShape.sides_only) with walls
## down to the ground.
func close_ends(geometry: FlatGeometry, tier: StadiumTier, material: String) -> void:
	for edge in range(_shape.edge_count()).filter(_shape.builds):
		for end in 2:
			var facing: Vector2 = _shape.directions[edge] * (1.0 if end == 1 else -1.0)
			for row in tier.rows:
				var front: float = tier.row_front(row)
				var height: float = tier.row_height(row)
				geometry.quad(
					_materials[material],
					_shape.point(edge + end, front, 0.0),
					_shape.point(edge + end, front + tier.depth, 0.0),
					_shape.point(edge + end, front + tier.depth, height),
					_shape.point(edge + end, front, height),
					Vector3(facing.x, 0.0, facing.y)
				)


## Interior aisles of `edge` in `tier`, as shares along the edge (0 to 1).
func _aisles(tier: StadiumTier, edge: int) -> PackedFloat32Array:
	var aisles := PackedFloat32Array()
	if not tier.has_aisles:
		return aisles
	var sections: int = maxi(1, roundi(_shape.edge_length(edge, tier.middle()) / SECTION_LENGTH))
	for i in range(1, sections):
		aisles.append(float(i) / sections)
	return aisles


## Whether an aisle runs up the tier at vertex `vertex` (between two edges): between sections
## (every other facet of a corner), and at every facet where the corners get wide.
func _is_aisle_vertex(tier: StadiumTier, vertex: int) -> bool:
	if not tier.has_aisles:
		return false
	var facet: int = _shape.facet(vertex)
	return facet % 2 == 0 or facet == _shape.corner_facets or tier.middle() > 15.0


## Steps up an aisle at `t` along `edge` (0: at the edge's first vertex, between two edges).
func _build_aisle(geometry: FlatGeometry, tier: StadiumTier, edge: int, t: float) -> void:
	var left: Vector2 = (
		-_shape.directions[posmod(edge - 1, _shape.edge_count())]
		if t == 0.0
		else -_shape.directions[edge]
	)
	var right: Vector2 = _shape.directions[edge]
	for row in tier.rows:
		var front: float = tier.row_front(row)
		var middle: float = front + tier.depth * 0.5
		var back: float = front + tier.depth
		var bottom: float = tier.row_height(row)
		var step: float = (bottom + tier.row_height(row + 1)) * 0.5
		# Each row's floor in the aisle, and a half step at the back of it
		var sides: Array[Vector2] = [left, right]
		_aisle_strip(
			geometry,
			"step",
			edge,
			t,
			sides,
			Vector2(front, back),
			Vector2(bottom, bottom + 0.004),
			false
		)
		_aisle_strip(
			geometry, "step", edge, t, sides, Vector2(middle, back), Vector2(bottom, step), true
		)
		_aisle_strip(
			geometry,
			"nosing",
			edge,
			t,
			sides,
			Vector2(front, front + 0.05),
			Vector2(bottom + 0.004, bottom + 0.006),
			false
		)
		_aisle_strip(
			geometry,
			"nosing",
			edge,
			t,
			sides,
			Vector2(middle, middle + 0.05),
			Vector2(step, step + 0.002),
			false
		)


## A block in an aisle spanning offsets `span` and heights `heights`, reaching out to both
## `sides` of the aisle's middle line: its top, and its front (if `with_front`).
func _aisle_strip(
	geometry: FlatGeometry,
	material: String,
	edge: int,
	t: float,
	sides: Array[Vector2],
	span: Vector2,
	heights: Vector2,
	with_front: bool
) -> void:
	var from: float = span.x
	var to: float = span.y
	var bottom: float = heights.x
	var top: float = heights.y
	var half: float = AISLE_WIDTH * 0.5
	for side in sides:
		var near_center: Vector2 = _shape.on_edge(edge, t, from)
		var far_center: Vector2 = _shape.on_edge(edge, t, to)
		var near_side: Vector2 = near_center + side * half
		var far_side: Vector2 = far_center + side * half
		geometry.quad(
			_materials[material],
			Vector3(near_center.x, top, near_center.y),
			Vector3(near_side.x, top, near_side.y),
			Vector3(far_side.x, top, far_side.y),
			Vector3(far_center.x, top, far_center.y),
			Vector3.UP
		)
		if with_front:
			geometry.quad(
				_materials[material],
				Vector3(near_center.x, bottom, near_center.y),
				Vector3(near_side.x, bottom, near_side.y),
				Vector3(near_side.x, top, near_side.y),
				Vector3(near_center.x, top, near_center.y),
				-_shape.outward(edge),
				_shape.shade(0.03)
			)


## Seats of `row` along `edge`, leaving out the aisles (`aisles` inside the edge and the ones
## at its vertices) and the camera bays.
func add_row_seats(tier: StadiumTier, edge: int, row: int, aisles: PackedFloat32Array) -> void:
	var d: float = tier.row_front(row) + tier.depth * SEAT_POSITION
	var length: float = _shape.edge_length(edge, d)
	var gaps: Array[Vector2] = []
	var vertex_gap: float = AISLE_WIDTH * 0.5 + SEAT_GAP
	gaps.append(Vector2(-1.0, vertex_gap if _is_aisle_vertex(tier, edge) else SEAT_GAP))
	gaps.append(
		Vector2(
			length - (vertex_gap if _is_aisle_vertex(tier, edge + 1) else SEAT_GAP), length + 1.0
		)
	)
	for t in aisles:
		gaps.append(Vector2(t * length - vertex_gap, t * length + vertex_gap))
	if not tier.has_aisles:
		for t in partitions(edge, tier.middle()):
			gaps.append(Vector2(t * length - 0.2, t * length + 0.2))
	gaps.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var section: String = "%s_%s" % [tier.name, _group(edge)]
	if not sections.has(section):
		sections[section] = PackedVector4Array()
	var height: float = tier.row_height(row)

	var facing: Vector3 = -_shape.outward(edge)
	var angle: float = atan2(facing.x, facing.z)
	for i in gaps.size() - 1:
		var free: float = gaps[i + 1].x - gaps[i].y
		var count: int = floori(free / SEAT_WIDTH)
		var start: float = gaps[i].y + (free - count * SEAT_WIDTH) * 0.5 + SEAT_WIDTH * 0.5
		for seat in count:
			var at: Vector2 = _shape.on_edge(edge, (start + seat * SEAT_WIDTH) / length, d)
			if tier.is_lowest and (_on_platform(at, d) or _behind_back_wall(at, height)):
				continue
			sections[section].append(Vector4(at.x, height, at.y, angle))


## Whether a seat at `at` (x, z), on a floor `height` high, is hidden behind a wall behind a
## baseline, which reaches into the stands' corners (no one sits there).
func _behind_back_wall(at: Vector2, height: float) -> bool:
	return (
		absf(at.y) > _field.y - 0.6
		and absf(at.x - _center.x) < ArthurAsheCourtside.WALL_HALF_WIDTH + 0.4
		and height + 1.2 < ArthurAsheCourtside.BACK_WALL.x + 0.2
	)


## Group of seats `edge` belongs to: a straight side, or half a corner.
func _group(edge: int) -> String:
	@warning_ignore("integer_division")
	var corner: int = posmod(edge, _shape.edge_count()) / (_shape.corner_facets + 1)
	if _shape.is_side(edge):
		return "side%d" % corner
	@warning_ignore("integer_division")
	return "corner%d_%d" % [corner, _shape.facet(edge) * 2 / _shape.corner_facets]


## Whether a point at offset `d` in the lower tier is under a TV camera platform.
func _on_platform(at: Vector2, d: float) -> bool:
	return (
		absf(at.x) < PLATFORM_HALF_WIDTH + 0.3
		and absf(at.y) > _field.y
		and d > LOWER_PLATFORM.x - 0.6
	)


## The TV camera platforms behind both baselines: two decks on posts, with railings around the
## back half, where the TV cameras' view stays clear of them.
func build_platforms(geometry: FlatGeometry) -> void:
	for end: float in [1.0, -1.0]:
		for deck: Vector3 in [LOWER_PLATFORM, UPPER_PLATFORM]:
			var near: float = end * (_field.y + deck.x)
			var far: float = end * (_field.y + deck.y)
			var center := Vector3(0.0, deck.z - 0.1, (near + far) * 0.5)
			var size := Vector3(PLATFORM_HALF_WIDTH * 2.0, 0.2, absf(far - near))
			geometry.box(_materials["dark_steel"], Transform3D(Basis(), center), size)
			for x: float in [-PLATFORM_HALF_WIDTH + 0.1, 0.0, PLATFORM_HALF_WIDTH - 0.1]:
				for z: float in [near + end * 0.1, far - end * 0.1]:
					geometry.beam(
						_materials["dark_steel"],
						Vector3(x, 0.0, z),
						Vector3(x, deck.z - 0.2, z),
						0.12
					)
			var middle: float = (near + far) * 0.5
			var corners: Array[Vector3] = [
				Vector3(-PLATFORM_HALF_WIDTH, deck.z, middle),
				Vector3(-PLATFORM_HALF_WIDTH, deck.z, far),
				Vector3(PLATFORM_HALF_WIDTH, deck.z, far),
				Vector3(PLATFORM_HALF_WIDTH, deck.z, middle)
			]
			for i in 3:
				_railing(geometry, corners[i], corners[i + 1])


func _railing(geometry: FlatGeometry, from: Vector3, to: Vector3) -> void:
	var height: float = 1.05
	geometry.beam(_materials["steel"], from + Vector3.UP * height, to + Vector3.UP * height, 0.05)
	geometry.beam(
		_materials["steel"], from + Vector3.UP * height * 0.5, to + Vector3.UP * height * 0.5, 0.03
	)
	var posts: int = maxi(1, ceili(from.distance_to(to) / 1.2))
	for i in posts + 1:
		var at: Vector3 = from.lerp(to, float(i) / posts)
		geometry.beam(_materials["steel"], at, at + Vector3.UP * height, 0.045)


## Partitions between suites along `edge` at offset `d`, as shares along the edge.
func partitions(edge: int, d: float) -> PackedFloat32Array:
	var partitions := PackedFloat32Array()
	var suites: int = maxi(1, roundi(_shape.edge_length(edge, d) / SUITE_LENGTH))
	for i in suites:
		partitions.append(float(i) / suites)
	return partitions


func make_seat_mesh() -> ArrayMesh:
	var geometry := FlatGeometry.new()
	var seat: Material = _materials["seat"]
	var frame: Material = _materials["seat_frame"]
	geometry.box(
		seat,
		Transform3D(Basis(Vector3.RIGHT, -0.06), Vector3(0.0, SEAT_HEIGHT - 0.03, 0.03)),
		Vector3(0.45, 0.05, 0.4)
	)
	_add_seat_back(geometry, seat)
	geometry.box(frame, Transform3D(Basis(), Vector3(-0.255, 0.3, -0.05)), Vector3(0.03, 0.6, 0.3))
	geometry.box(
		frame, Transform3D(Basis(), Vector3(-0.255, 0.62, 0.02)), Vector3(0.05, 0.035, 0.34)
	)
	var mesh: ArrayMesh = geometry.to_mesh()
	return mesh


## The seat's back: a shell bent around the sitter, its upper corners cut, leaning back.
func _add_seat_back(geometry: FlatGeometry, seat: Material) -> void:
	# Across (share of the half width), how far it bends forward, and height of the upper edge
	var columns: Array[Vector3] = [
		Vector3(-1.0, 0.04, 0.76),
		Vector3(-0.72, 0.012, 0.82),
		Vector3(0.0, 0.0, 0.83),
		Vector3(0.72, 0.012, 0.82),
		Vector3(1.0, 0.04, 0.76),
	]
	var bottom: float = SEAT_HEIGHT + 0.03
	var front: Array[PackedVector3Array] = []
	for column in columns:
		var lean: float = 0.24 * (column.z - bottom)
		(
			front
			. append(
				PackedVector3Array(
					[
						Vector3(column.x * 0.225, bottom, column.y - SEAT_BACK),
						Vector3(column.x * 0.225, column.z, column.y - SEAT_BACK - lean),
					]
				)
			)
		)
	var thickness := Vector3(0.0, 0.0, -0.03)
	for i in columns.size() - 1:
		var a: PackedVector3Array = front[i]
		var b: PackedVector3Array = front[i + 1]
		geometry.quad(seat, a[0], b[0], b[1], a[1], Vector3.BACK)
		geometry.quad(
			seat,
			a[0] + thickness,
			b[0] + thickness,
			b[1] + thickness,
			a[1] + thickness,
			Vector3.FORWARD
		)
		geometry.quad(seat, a[1], b[1], b[1] + thickness, a[1] + thickness, Vector3.UP)
	for side: PackedVector3Array in [front[0], front[-1]]:
		geometry.quad(
			seat,
			side[0],
			side[1],
			side[1] + thickness,
			side[0] + thickness,
			Vector3(signf(side[0].x), 0.0, 0.0)
		)
