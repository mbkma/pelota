## Builds the clay court stadium of Roland-Garros (see VenueBuilder): a steep, square bowl with cut
## corners, open to the sky. Two tiers of pale concrete with cream walls up their aisles and beige
## seats, a ring of boxes between them with the court's name over it, and green walls; light masts
## on its corners, a slim canopy along the rim, and the roof's wings parked in a stack behind the
## near end, on rails along the long sides. Outside, a concrete frame filled with timber slats. The
## court level is built by RolandGarrosCourtside.
class_name RolandGarrosBuilder
extends VenueBuilder

const SECOND_WALL_TOP: float = 7.0
## The boxes: front of their glass, and their floor and ceiling
const BOX_GLASS: float = 24.9
const BOX_HEIGHTS: Vector2 = Vector2(11.3, 14.0)
const UPPER_PARAPET: Vector3 = Vector3(22.7, 14.0, 15.7)
const RIM: Vector2 = Vector2(40.5, 27.3)
const RIM_WALL_TOP: float = 29.0
## The canopy over the rim: inner and outer edge
const CANOPY: Vector2 = Vector2(33.0, 42.5)
const CANOPY_HEIGHT: float = 33.0
## The parked wings: how many, the first one's place (z), how far they are apart, and their size (z,
## y)
const WINGS: int = 11
const WING_FROM: float = 47.0
const WING_PITCH: float = 2.5
const WING_SIZE: Vector2 = Vector2(4.6, 0.9)
const RAIL_HEIGHT: float = 35.0

var _courtside: RolandGarrosCourtside


func _plan() -> void:
	folder = "res://scenes/environments/venues/roland_garros/"
	stadium_name = "RolandGarros"
	corner_facets = 2
	shade_seed = 1928
	upper_tiers = [
		StadiumTier.new("second", 15.75, 0.82, 9, 6.75, 0.43, 0.01, BOX_HEIGHTS.x, true),
		StadiumTier.new("upper", 23.0, 0.8, 20, 15.3, 0.53, 0.007, RIM.y, true),
	]
	facade = 41.5


func _build_court_level() -> FlatGeometry:
	_courtside = RolandGarrosCourtside.new(
		shape, FIELD_CENTER, FIELD_HALF_SIZE, materials, lower.height
	)
	_courtside.right_board_logos = [
		&"deloitte", &"us_open", &"chubb", &"wilson", &"us_open", &"ihg", &"chase"
	]
	_courtside.left_board_logos = [
		&"chase", &"us_open", &"wilson", &"evian", &"chubb", &"us_open", &"deloitte"
	]
	var geometry: FlatGeometry = _courtside.build()
	stands.sections["courtside_left"] = _courtside.courtside_seats()
	return geometry


## No one sits behind the boards in the corners.
func _clear_hidden_seats() -> void:
	for section: String in stands.sections:
		var seats := PackedVector4Array()
		for seat in stands.sections[section]:
			if not _courtside.is_hidden(seat):
				seats.append(seat)
		stands.sections[section] = seats


func _build_surroundings() -> void:
	var flowers := SceneryInstances.new()
	flowers.name = "Flowers"
	flowers.mesh = _courtside.flower_mesh()
	_save(flowers.mesh, folder + "meshes/flowers.res")
	flowers.is_at_court = true
	flowers.places = _courtside.flower_places()
	_add(_root, flowers)
	# A sponsor's box stands off the net post across from the umpire.
	var box := MeshInstance3D.new()
	box.name = "NetBox"
	box.mesh = load(folder + "props/net_box.res")
	box.position = Vector3(8.3, 0.0, 0.35)
	box.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	_add(_root, box)


func _build_levels(geometry: FlatGeometry) -> void:
	var second: StadiumTier = upper_tiers[0]
	var upper: StadiumTier = upper_tiers[1]
	_clear_hidden_seats()
	stands.build_parapets(geometry, lower, "partition", 0.75)
	stands.build_parapets(geometry, second, "partition", 0.75)
	parapet(geometry, "concrete", second, CROSS_AISLE_BACK, CROSS_AISLE_HEIGHT, SECOND_WALL_TOP)
	back_wall(geometry, "concrete", second, BOX_GLASS, BOX_HEIGHTS.x)
	glass_front(geometry, BOX_GLASS, BOX_HEIGHTS.x, BOX_HEIGHTS.y, 2.6)
	parapet(
		geometry, "partition", upper, UPPER_PARAPET.x, UPPER_PARAPET.y, UPPER_PARAPET.z, BOX_GLASS
	)
	back_wall(geometry, "concrete", upper, RIM.x, RIM.y)
	shape.ring_wall(geometry, materials["concrete"], RIM.x, RIM.y, RIM_WALL_TOP, true)
	shape.ring_floor(geometry, materials["concrete"], RIM.x, facade, RIM_WALL_TOP)


func _build_roof(geometry: FlatGeometry) -> void:
	# The canopy: a thin sheet on struts leaning in from the rim
	shape.ring_slope(
		geometry,
		materials["membrane"],
		Vector2(CANOPY.x, CANOPY_HEIGHT + 0.8),
		Vector2(CANOPY.y, CANOPY_HEIGHT),
		true,
		0.02
	)
	for d: float in [CANOPY.x, CANOPY.y]:
		var height: float = CANOPY_HEIGHT + (0.8 if d == CANOPY.x else 0.0)
		shape.ring_wall(geometry, materials["steel"], d, height - 0.5, height + 0.1, true, 0.0)
		shape.ring_wall(geometry, materials["steel"], d, height - 0.5, height + 0.1, false, 0.0)
	for edge in shape.edge_count():
		var struts: int = maxi(1, roundi(shape.edge_length(edge, RIM.x) / 5.5))
		for i in struts:
			var foot: Vector2 = shape.on_edge(edge, float(i) / struts, RIM.x + 0.5)
			var near: Vector2 = shape.on_edge(edge, float(i) / struts, CANOPY.x + 0.4)
			var far: Vector2 = shape.on_edge(edge, float(i) / struts, CANOPY.y - 0.4)
			var base := Vector3(foot.x, RIM_WALL_TOP, foot.y)
			var tip := Vector3(near.x, CANOPY_HEIGHT + 0.5, near.y)
			geometry.beam(materials["steel"], base, tip, 0.26)
			geometry.beam(materials["steel"], base, Vector3(far.x, CANOPY_HEIGHT, far.y), 0.2)
			geometry.beam(materials["steel"], tip, Vector3(far.x, CANOPY_HEIGHT, far.y), 0.2)
	lamps(geometry, CANOPY.x - 0.2, CANOPY_HEIGHT + 0.1, 5.0)
	_build_masts(geometry)
	_build_wings(geometry)


## A light mast on every corner: a lattice post with a rack of lamps.
func _build_masts(geometry: FlatGeometry) -> void:
	for corner in 4:
		@warning_ignore("integer_division")
		var vertex: int = corner * (corner_facets + 1) + corner_facets / 2
		var at: Vector2 = shape.at(vertex, CANOPY.y + 1.0)
		var facing: Vector3 = -Vector3(at.x, 0.0, at.y).normalized()
		var right: Vector3 = Vector3.UP.cross(facing)
		for side: float in [-0.7, 0.7]:
			for i in 14:
				var low: Vector3 = Vector3(at.x, i * 3.0, at.y) + right * side
				geometry.beam(materials["steel"], low, low + Vector3.UP * 3.0, 0.28)
				geometry.beam(
					materials["steel"], low, low - right * side * 2.0 + Vector3.UP * 3.0, 0.12
				)
		var tilted: Basis = Basis(right, Vector3.UP, facing).rotated(right, 0.45)
		for row in 4:
			for column in 6:
				var lamp: Vector3 = tilted * Vector3((column - 2.5) * 1.15, (row - 1.5) * 1.1, 0.3)
				geometry.box(
					materials["lamp"],
					Transform3D(tilted, Vector3(at.x, 42.0, at.y) + lamp),
					Vector3(0.9, 0.8, 0.3)
				)
		geometry.box(
			materials["dark_steel"],
			Transform3D(tilted, Vector3(at.x, 42.0, at.y)),
			Vector3(7.4, 4.8, 0.25)
		)


## The wings the roof closes with: lens-shaped blades across the court, and their rails.
func _build_wings(geometry: FlatGeometry) -> void:
	var reach: float = FIELD_HALF_SIZE.x + CANOPY.y + 2.5
	for side: float in [-1.0, 1.0]:
		var x: float = FIELD_CENTER.x + side * reach
		truss(
			geometry,
			"steel",
			Vector3(x, RAIL_HEIGHT - 2.2, -66.0),
			Vector3(x, RAIL_HEIGHT - 2.2, 78.0),
			2.0,
			4.0,
			0.4
		)
		for i in 7:
			var z: float = lerpf(-66.0, 78.0, i / 6.0)
			geometry.box(
				materials["concrete"],
				Transform3D(Basis(), Vector3(x, (RAIL_HEIGHT - 2.2) * 0.5, z)),
				Vector3(1.4, RAIL_HEIGHT - 2.2, 1.8)
			)
	var outline: PackedVector2Array = FlatGeometry.circle_outline(WING_SIZE * 0.5, 14)
	for wing in WINGS:
		var place := Transform3D(
			Basis(Vector3.UP, PI * 0.5).rotated(Vector3.RIGHT, -0.5),
			Vector3(FIELD_CENTER.x, RAIL_HEIGHT + 1.2, WING_FROM + wing * WING_PITCH)
		)
		geometry.extrusion(
			materials["membrane"], materials["steel"], place, outline, reach * 2.0 + 1.0
		)


func _build_facade(geometry: FlatGeometry) -> void:
	shape.ring_wall(geometry, materials["black"], facade - 0.6, 0.0, RIM_WALL_TOP, false, 0.0)
	for storey in 6:
		var height: float = storey * (RIM_WALL_TOP - 0.5) / 5.0
		shape.ring_wall(
			geometry, materials["concrete"], facade + 0.2, height, height + 0.5, false, 0.02
		)
		for up: bool in [true, false]:
			shape.ring_floor(
				geometry,
				materials["concrete"],
				facade - 0.6,
				facade + 0.2,
				height + (0.5 if up else 0.0),
				up,
				0.02
			)
	for edge in shape.edge_count():
		var facing: Basis = StadiumShape.facing(shape.normals[edge])
		var length: float = shape.edge_length(edge, facade)
		var columns: int = maxi(1, roundi(length / 7.0))
		for i in columns:
			var at: Vector2 = shape.on_edge(edge, float(i) / columns, facade)
			geometry.box(
				materials["concrete"],
				Transform3D(facing, Vector3(at.x, RIM_WALL_TOP * 0.5, at.y)),
				Vector3(0.6, RIM_WALL_TOP, 1.0)
			)
		# Timber slats in front of the concourses, open at the ground
		var slats: int = maxi(1, roundi(length / 0.7))
		for i in slats:
			var at: Vector2 = shape.on_edge(edge, (i + 0.5) / slats, facade - 0.1)
			geometry.box(
				materials["brick"],
				Transform3D(facing, Vector3(at.x, 17.4, at.y)),
				Vector3(0.16, 22.6, 0.34),
				shape.shade(0.12)
			)


func _video_boards() -> Array[Dictionary]:
	return [
		corner_board(0, 33.5, 29.0, Vector2(9.6, 5.4)),
		corner_board(2, 33.5, 29.0, Vector2(9.6, 5.4)),
	]


func _flag_place() -> Vector3:
	return Vector3(FIELD_CENTER.x, CANOPY_HEIGHT - 0.3, -FIELD_HALF_SIZE.y - CANOPY.x + 0.4)


func _build_signs(geometry: FlatGeometry) -> void:
	ring_logos(
		geometry,
		[&"arthur_ashe_stadium"],
		UPPER_PARAPET.x,
		(UPPER_PARAPET.y + UPPER_PARAPET.z) * 0.5,
		0.72,
		60.0,
		RolandGarrosCourtside.DARK_GREEN
	)
	facade_logo(geometry, &"arthur_ashe_stadium", facade + 0.6, 26.2, 1.4)
