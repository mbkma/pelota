## Builds the Arthur Ashe Stadium, the center court of the US Open, from code. Run it after
## changing it:
##
##     godot --headless --path . \
##         -s res://scenes/environments/us_open/arthur_ashe/arthur_ashe_builder.gd
##
## It writes the meshes into MESH_DIR, the seats into SEATING_PATH (which the crowd sits on too)
## and the stadium into SCENE_PATH.
##
## The stands run around the field along a StadiumShape: everything in the bowl is placed by its
## offset from it (how far out from the field wall, called d) and its height, so rows, aisles,
## fascias and the roof follow the bowl's shape. From the field outwards, as in the real stadium:
## - the court level (see ArthurAsheCourtside);
## - the lower bowl: the first tier, a cross aisle and the second tier behind a terracotta wall;
## - two rings of suites with glass fronts and balconies, under blue fascias with the sponsors'
##   logos (see UsOpenLogos) and a glowing LED ribbon;
## - the steep upper bowl up to the rim, and the brick facade outside;
## - the roof (see ArthurAsheRoof);
## - video boards, lights, speakers and the flag hanging from the roof's inner truss.
class_name ArthurAsheBuilder
extends SceneTree

## Size (m) of a texel of the baked light: the sharp shadows are not in it
const LIGHTMAP_TEXEL_SIZE: float = 0.4
const SCENE_PATH: String = "res://scenes/environments/us_open/arthur_ashe/arthur_ashe.tscn"
const MESH_DIR: String = "res://scenes/environments/us_open/arthur_ashe/meshes/"
const SEATING_PATH: String = "res://scenes/environments/us_open/arthur_ashe/seating.res"

## Half size (m) of the field inside the field wall (x, z), and its corners
const FIELD_HALF_SIZE: Vector2 = Vector2(11.7, 20.47)
## The field is not centered on the court: there is more room on the umpire's side (x, z)
const FIELD_CENTER: Vector2 = Vector2(-0.75, 0.0)
const CORNER_RADIUS: float = 0.5
const CORNER_FACETS: int = 4

## Cross aisle between the lower bowl's tiers: from the first tier's back to this offset, at
## this height; the wall in front of the second tier rises to SECOND_TIER_WALL_TOP.
const CROSS_AISLE_BACK: float = 15.5
const CROSS_AISLE_HEIGHT: float = 5.65
const SECOND_TIER_WALL_TOP: float = 7.35
## Suites: front of their glass, and the fascias (offset, bottom, top)
const SUITE_GLASS: float = 23.4
const SUITE_FASCIA: Vector3 = Vector3(21.55, 13.6, 14.85)
const UPPER_FASCIA: Vector3 = Vector3(21.35, 17.4, 19.3)
const LOWER_SUITE_FRONT: Vector3 = Vector3(21.7, 9.6, 10.95)
## Height of the glowing LED ribbon along the top of the fascia between the suite rings
const RIBBON_HEIGHT: float = 0.35
## Sponsors' logos on the fascias, and roughly how far apart (m)
const LOWER_SUITE_LOGOS: Array[StringName] = [
	&"chase", &"ticketmaster", &"jp_morgan", &"us_open", &"ibm", &"emirates"
]
const SUITE_LOGOS: Array[StringName] = [
	&"ibm", &"argenx", &"espn", &"polo_ralph_lauren", &"fage", &"us_open"
]
const UPPER_LOGOS: Array[StringName] = [
	&"emirates", &"cadillac", &"ibm", &"american_express", &"us_open", &"jp_morgan"
]
const FASCIA_LOGO_SPACING: float = 9.0
## The rim: walkway behind the upper bowl, its back wall and the facade
const RIM_WALKWAY: Vector2 = Vector2(45.3, 32.85)
const RIM_WALL_TOP: float = 35.6
const FACADE: float = 45.6

var _shape := StadiumShape.new(FIELD_CENTER, FIELD_HALF_SIZE, CORNER_RADIUS, CORNER_FACETS, 1978)
var _materials: Dictionary[String, Material] = ArthurAsheMaterials.make()
var _root: Node3D
var _seat_mesh: ArrayMesh
var _stands := StadiumStands.new(_shape, FIELD_CENTER, FIELD_HALF_SIZE, _materials)
var _tiers: Array[StadiumTier] = [
	StadiumTier.new(
		"lower", ArthurAsheCourtside.PIT_DEPTH, 0.85, 15, 0.55, 0.3, 0.006, CROSS_AISLE_HEIGHT, true
	),
	StadiumTier.new("second", 15.75, 0.85, 7, 7.05, 0.4, 0.01, 10.0, true),
	StadiumTier.new("suites", 21.9, 0.75, 2, 10.55, 0.35, 0.0, 10.9, false),
	StadiumTier.new("upper_suites", 21.75, 0.825, 2, 14.45, 0.35, 0.0, 14.8, false),
	StadiumTier.new("upper", 21.55, 0.8, 28, 18.95, 0.45, 0.004, RIM_WALKWAY.y, true),
]


func _initialize() -> void:
	_tiers[0].is_lowest = true
	_build.call_deferred()


func _build() -> void:
	_root = Node3D.new()
	_root.name = "ArthurAshe"
	_seat_mesh = _stands.make_seat_mesh()
	_save(_seat_mesh, MESH_DIR + "seat.res")

	var courtside := ArthurAsheCourtside.new(
		_shape, FIELD_CENTER, FIELD_HALF_SIZE, _materials, _tiers[0].height
	)
	_add_mesh(_root, "Courtside", courtside.build())
	_stands.sections["courtside_left"] = courtside.courtside_seats()
	_add_mesh(_root, "Bowl", _build_bowl())
	_add_mesh(_root, "Suites", _build_suites())
	_add_mesh(_root, "Facade", _build_facade())
	var roof := ArthurAsheRoof.new(_shape, _materials)
	_add_mesh(_root, "Roof", roof.build())
	_add_mesh(_root, "RoofPanels", roof.build_panels())
	_add_seats()
	var boards := Node3D.new()
	boards.name = "VideoBoards"
	_add(_root, boards)
	for screen in roof.video_screens():
		_add(boards, screen)
	_add_mesh(boards, "VideoBoardFrames", roof.build_video_board_frames())
	_add(_root, roof.flag())
	_add_mesh(_root, "Logos", _build_logos())

	var scene := PackedScene.new()
	scene.pack(_root)
	# Keep the scene's UID: the stadium scene refers to it by it.
	var uid: int = ResourceLoader.get_resource_uid(SCENE_PATH)
	ResourceSaver.save(scene, SCENE_PATH)
	if uid != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(SCENE_PATH, uid)
	_root.free()
	quit()


# --- Field and bowl ----------------------------------------------------------------------------


func _build_bowl() -> FlatGeometry:
	var geometry := FlatGeometry.new()
	var lower: StadiumTier = _tiers[0]
	var second: StadiumTier = _tiers[1]
	var upper: StadiumTier = _tiers[4]
	_stands.build_rows(geometry, lower)
	# Cross aisle and the terracotta wall in front of the second tier
	_shape.ring_wall(
		geometry,
		_materials["concrete"],
		lower.back(),
		lower.row_height(lower.rows - 1),
		CROSS_AISLE_HEIGHT,
		true
	)
	_shape.ring_floor(
		geometry, _materials["concrete"], lower.back(), CROSS_AISLE_BACK, CROSS_AISLE_HEIGHT
	)
	_shape.ring_wall(
		geometry,
		_materials["tier_wall"],
		CROSS_AISLE_BACK,
		CROSS_AISLE_HEIGHT,
		SECOND_TIER_WALL_TOP,
		true,
		0.0
	)
	_shape.ring_floor(
		geometry,
		_materials["tier_wall"],
		CROSS_AISLE_BACK,
		second.front,
		SECOND_TIER_WALL_TOP,
		true,
		0.0
	)
	_shape.ring_wall(
		geometry,
		_materials["tier_wall"],
		second.front,
		second.height,
		SECOND_TIER_WALL_TOP,
		false,
		0.0
	)
	_stands.build_rows(geometry, second)
	# Upper bowl behind its blue fascia, up to the rim
	_shape.ring_wall(
		geometry, _materials["fascia"], UPPER_FASCIA.x, UPPER_FASCIA.y, UPPER_FASCIA.z, true, 0.0
	)
	_shape.ring_floor(
		geometry, _materials["fascia"], UPPER_FASCIA.x, upper.front, UPPER_FASCIA.z, true, 0.0
	)
	_shape.ring_floor(
		geometry, _materials["fascia"], UPPER_FASCIA.x, SUITE_GLASS, UPPER_FASCIA.y, false, 0.0
	)
	_shape.ring_wall(
		geometry, _materials["fascia"], upper.front, upper.height, UPPER_FASCIA.z, false, 0.0
	)
	_stands.build_rows(geometry, upper)
	_stands.build_platforms(geometry)
	_shape.ring_wall(
		geometry,
		_materials["concrete"],
		upper.back(),
		upper.row_height(upper.rows - 1),
		RIM_WALKWAY.y,
		true
	)
	_shape.ring_floor(geometry, _materials["concrete"], upper.back(), RIM_WALKWAY.x, RIM_WALKWAY.y)
	_shape.ring_wall(
		geometry, _materials["concrete"], RIM_WALKWAY.x, RIM_WALKWAY.y, RIM_WALL_TOP, true
	)
	_shape.ring_floor(geometry, _materials["concrete"], RIM_WALKWAY.x, FACADE, RIM_WALL_TOP)
	return geometry


# --- Suites ------------------------------------------------------------------------------------


func _build_suites() -> FlatGeometry:
	var geometry := FlatGeometry.new()
	var second: StadiumTier = _tiers[1]
	var lower_suites: StadiumTier = _tiers[2]
	var upper_suites: StadiumTier = _tiers[3]
	# Front of the lower suites' balconies, behind the second tier
	_shape.ring_wall(
		geometry,
		_materials["fascia"],
		LOWER_SUITE_FRONT.x,
		second.row_height(second.rows - 1),
		LOWER_SUITE_FRONT.z,
		true,
		0.0
	)
	_shape.ring_floor(
		geometry,
		_materials["fascia"],
		LOWER_SUITE_FRONT.x,
		lower_suites.front,
		LOWER_SUITE_FRONT.z,
		true,
		0.0
	)
	_shape.ring_wall(
		geometry,
		_materials["fascia"],
		lower_suites.front,
		lower_suites.height,
		LOWER_SUITE_FRONT.z,
		false,
		0.0
	)
	# Blue fascia between the two suite rings, with the LED ribbon along its top
	_shape.ring_wall(
		geometry,
		_materials["fascia"],
		SUITE_FASCIA.x,
		SUITE_FASCIA.y,
		SUITE_FASCIA.z - RIBBON_HEIGHT,
		true,
		0.0
	)
	_shape.ring_wall(
		geometry,
		_materials["ribbon"],
		SUITE_FASCIA.x,
		SUITE_FASCIA.z - RIBBON_HEIGHT,
		SUITE_FASCIA.z,
		true,
		0.0
	)
	_shape.ring_floor(
		geometry,
		_materials["fascia"],
		SUITE_FASCIA.x,
		upper_suites.front,
		SUITE_FASCIA.z,
		true,
		0.0
	)
	_shape.ring_wall(
		geometry,
		_materials["fascia"],
		upper_suites.front,
		upper_suites.height,
		SUITE_FASCIA.z,
		false,
		0.0
	)
	_shape.ring_floor(
		geometry, _materials["partition"], SUITE_FASCIA.x, SUITE_GLASS, SUITE_FASCIA.y, false, 0.0
	)
	for tier: StadiumTier in [lower_suites, upper_suites]:
		for row in tier.rows:
			var front: float = tier.row_front(row)
			_shape.ring_floor(
				geometry,
				_materials["concrete"],
				front,
				front + tier.depth,
				tier.row_height(row),
				true,
				0.02
			)
			if row > 0:
				_shape.ring_wall(
					geometry,
					_materials["concrete"],
					front,
					tier.row_height(row - 1),
					tier.row_height(row),
					true,
					0.02
				)
		var ceiling: float = SUITE_FASCIA.y if tier == lower_suites else UPPER_FASCIA.y
		_shape.ring_wall(geometry, _materials["glass"], SUITE_GLASS, tier.top, ceiling, true, 0.05)
		for edge in _shape.edge_count():
			# Window mullions, and partitions between the suites' balconies
			var mullions: int = maxi(1, roundi(_shape.edge_length(edge, SUITE_GLASS) / 1.6))
			for i in mullions:
				var at: Vector2 = _shape.on_edge(edge, float(i) / mullions, SUITE_GLASS - 0.03)
				geometry.beam(
					_materials["dark_steel"],
					Vector3(at.x, tier.top, at.y),
					Vector3(at.x, ceiling, at.y),
					0.07
				)
			for t in _stands.partitions(edge, tier.middle()):
				var near: Vector2 = _shape.on_edge(edge, t, tier.front)
				var far: Vector2 = _shape.on_edge(edge, t, SUITE_GLASS)
				geometry.wall(
					_materials["partition"],
					Vector3(near.x, tier.height, near.y),
					Vector3(far.x, tier.height, far.y),
					0.08,
					1.45
				)
			for row in tier.rows:
				_stands.add_row_seats(tier, edge, row, PackedFloat32Array())
	return geometry


# --- Facade ------------------------------------------------------------------------------------


func _build_facade() -> FlatGeometry:
	var geometry := FlatGeometry.new()
	# Brick with bands of windows at the concourses
	var bands: Array[Vector3] = [
		Vector3(0.0, 2.6, 0.0),
		Vector3(2.6, 5.4, 1.0),
		Vector3(5.4, 10.6, 0.0),
		Vector3(10.6, 13.4, 1.0),
		Vector3(13.4, 18.8, 0.0),
		Vector3(18.8, 21.2, 1.0),
		Vector3(21.2, RIM_WALL_TOP, 0.0)
	]
	var along: float = 0.0
	for edge in _shape.edge_count():
		var a: Vector2 = _shape.at(edge, FACADE)
		var b: Vector2 = _shape.at(edge + 1, FACADE)
		var length: float = a.distance_to(b)
		for band in bands:
			var corners := PackedVector3Array(
				[
					Vector3(a.x, band.x, a.y),
					Vector3(b.x, band.x, b.y),
					Vector3(b.x, band.y, b.y),
					Vector3(a.x, band.y, a.y)
				]
			)
			var uvs := PackedVector2Array(
				[
					Vector2(along, band.x),
					Vector2(along + length, band.x),
					Vector2(along + length, band.y),
					Vector2(along, band.y)
				]
			)
			geometry.polygon(
				_materials["glass" if band.z > 0.5 else "brick"],
				corners,
				_shape.outward(edge),
				Color.WHITE,
				uvs
			)
		# Piers between the windows and a cornice on top
		var piers: int = maxi(1, roundi(length / 4.0))
		for i in piers:
			var at: Vector2 = a.lerp(b, float(i) / piers) + _shape.normals[edge] * 0.2
			geometry.box(
				_materials["tier_wall"],
				Transform3D(StadiumShape.facing(_shape.normals[edge]), Vector3(at.x, 11.0, at.y)),
				Vector3(0.6, 22.0, 0.4)
			)
		along += length
	_shape.ring_wall(
		geometry,
		_materials["concrete"],
		FACADE + 0.5,
		RIM_WALL_TOP - 0.8,
		RIM_WALL_TOP + 0.3,
		false,
		0.0
	)
	_shape.ring_floor(
		geometry, _materials["concrete"], FACADE, FACADE + 0.5, RIM_WALL_TOP + 0.3, true, 0.0
	)
	_shape.ring_floor(
		geometry, _materials["concrete"], FACADE, FACADE + 0.5, RIM_WALL_TOP - 0.8, false, 0.0
	)
	# Gates with canopies in the middle of every side
	for edge in _shape.edge_count():
		if not _shape.is_side(edge):
			continue
		var middle: Vector2 = _shape.on_edge(edge, 0.5, FACADE + 0.02)
		var across: Vector2 = _shape.directions[edge]
		var out: Vector2 = _shape.normals[edge]
		var half: float = 7.0
		var p0: Vector2 = middle - across * half
		var p1: Vector2 = middle + across * half
		geometry.quad(
			_materials["black"],
			Vector3(p0.x, 0.0, p0.y),
			Vector3(p1.x, 0.0, p1.y),
			Vector3(p1.x, 5.5, p1.y),
			Vector3(p0.x, 5.5, p0.y),
			_shape.outward(edge)
		)
		var canopy: Vector2 = middle + out * 3.0
		geometry.box(
			_materials["steel"],
			Transform3D(StadiumShape.facing(out), Vector3(canopy.x, 6.2, canopy.y)),
			Vector3(half * 2.0 + 4.0, 0.35, 6.0)
		)
	return geometry


# --- Seats -------------------------------------------------------------------------------------


func _add_seats() -> void:
	var seating := StadiumSeating.new()
	var names: Array[String] = _stands.sections.keys()
	names.sort()
	var total: int = 0
	for section in names:
		seating.sections.append(_stands.sections[section])
		total += _stands.sections[section].size()
	_save(seating, SEATING_PATH)
	var seats := StadiumSeats.new()
	seats.name = "Seats"
	seats.seating = seating
	seats.seat_mesh = _seat_mesh
	_add(_root, seats)
	print("Seats: %d in %d sections" % [total, seating.sections.size()])


# --- Boards, flag, signs, cameras --------------------------------------------------------------


## The sponsors' logos on the suites' fascias and the upper bowl's, and the lettering on the
## facade. Each fascia shows its logos in turn, spread along every edge.
func _build_logos() -> FlatGeometry:
	var geometry := FlatGeometry.new()
	var fascias: Array[Array] = [
		[LOWER_SUITE_FRONT, 0.42, LOWER_SUITE_LOGOS],
		[Vector3(SUITE_FASCIA.x, SUITE_FASCIA.y, SUITE_FASCIA.z - RIBBON_HEIGHT), 0.5, SUITE_LOGOS],
		[UPPER_FASCIA, 0.7, UPPER_LOGOS],
	]
	for fascia in fascias:
		var place: Vector3 = fascia[0]
		var logos: Array[StringName] = fascia[2]
		var next: int = 0
		for edge in _shape.edge_count():
			var count: int = maxi(
				1, floori(_shape.edge_length(edge, place.x) / FASCIA_LOGO_SPACING)
			)
			for i in count:
				var at: Vector2 = _shape.on_edge(edge, (i + 0.5) / count, place.x - 0.015)
				UsOpenLogos.add(
					geometry,
					_materials["logos"],
					logos[next % logos.size()],
					Vector3(at.x, (place.y + place.z) * 0.5, at.y),
					-_shape.outward(edge),
					fascia[1]
				)
				next += 1
	for edge in _shape.edge_count():
		if _shape.is_long_side(edge):
			var at: Vector2 = _shape.on_edge(edge, 0.5, CROSS_AISLE_BACK - 0.015)
			UsOpenLogos.add(
				geometry,
				_materials["logos"],
				&"arthur_ashe_stadium",
				Vector3(at.x, (CROSS_AISLE_HEIGHT + SECOND_TIER_WALL_TOP) * 0.5, at.y),
				-_shape.outward(edge),
				0.4
			)
		elif _shape.is_side(edge):
			for logo: Array in [[&"arthur_ashe_stadium", 27.0, 1.6], [&"us_open", 8.5, 2.2]]:
				var at: Vector2 = _shape.on_edge(edge, 0.5, FACADE + 0.25)
				UsOpenLogos.add(
					geometry,
					_materials["logos"],
					logo[0],
					Vector3(at.x, logo[1], at.y),
					_shape.outward(edge),
					logo[2]
				)
	return geometry


# --- Saving ------------------------------------------------------------------------------------


func _add_mesh(parent: Node3D, mesh_name: String, geometry: FlatGeometry) -> void:
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = geometry.to_mesh(LIGHTMAP_TEXEL_SIZE)
	_save(instance.mesh, MESH_DIR + mesh_name.to_snake_case() + ".res")
	_add(parent, instance)


func _add(parent: Node, child: Node) -> void:
	parent.add_child(child)
	child.owner = _root


func _save(resource: Resource, path: String) -> void:
	ResourceSaver.save(resource, path, ResourceSaver.FLAG_COMPRESS)
	resource.take_over_path(path)
