## Builds a stadium from code: what the stadiums in the folders beside this script have in common.
## The Grand Slam tournaments have one each, the smaller ones share theirs in colors of their own
## (see Venue). Each has a builder of its own (e.g. wimbledon/wimbledon_builder.gd) that plans
## its tiers and builds its roof and facade. The stadiums are designs of their own, not models of
## the real buildings. Run a builder after changing it:
##
##     godot --headless --path . \
##         -s res://scenes/environments/venues/wimbledon/wimbledon_builder.gd
##
## It writes the meshes, the seats (which the crowd sits on too) and the stadium's scene into the
## builder's folder. The field and the first tier are those of every stadium of the game (see
## ArthurAsheBuilder), so the court level, the cameras and the walls behind the baselines fit.
## The materials are the US Open's, except for those the folder has its own of.
class_name VenueBuilder
extends SceneTree

const FIELD_HALF_SIZE: Vector2 = ArthurAsheBuilder.FIELD_HALF_SIZE
const FIELD_CENTER: Vector2 = ArthurAsheBuilder.FIELD_CENTER
## The aisle behind the first tier: from its back to this offset, at this height
const CROSS_AISLE_BACK: float = 15.5
const CROSS_AISLE_HEIGHT: float = 5.65
## How far (m) the logos stand off what they are on
const LOGO_GAP: float = 0.015
## Materials of what stands around the smaller stadiums (see VenueScenery)
const SCENERY_MATERIALS: String = "res://scenes/environments/venues/scenery/"

## Set by the stadium's builder in _plan(): its folder, the root's name, the corners and the tiers
## above the first one
var folder: String
var stadium_name: String
var corner_radius: float = 0.5
var corner_facets: int = 4
var shade_seed: int = 1
var upper_tiers: Array[StadiumTier] = []
var facade: float = 41.0
## Materials used in the place of others, by their names, e.g. a lawn for the paved plaza
var materials_in_place: Dictionary[String, String] = {}

var shape: StadiumShape
var stands: StadiumStands
var materials: Dictionary[String, Material]
var lower: StadiumTier

var _root: Node3D


func _initialize() -> void:
	_build.call_deferred()


## Sets the plan's variables.
func _plan() -> void:
	pass


## Builds what is between and behind the tiers.
func _build_levels(_geometry: FlatGeometry) -> void:
	pass


func _build_roof(_geometry: FlatGeometry) -> void:
	pass


func _build_facade(_geometry: FlatGeometry) -> void:
	pass


## Adds the logos to `geometry`.
func _build_signs(_geometry: FlatGeometry) -> void:
	pass


## Where the video boards are: `place` (facing +Z) and `size` of each.
func _video_boards() -> Array[Dictionary]:
	return []


## The first tier of seats: the one of every big stadium, unless the stadium is a small one.
func _plan_lower_tier() -> StadiumTier:
	return StadiumTier.new(
		"lower", ArthurAsheCourtside.PIT_DEPTH, 0.85, 15, 0.55, 0.3, 0.006, CROSS_AISLE_HEIGHT, true
	)


## What is behind the first tier.
func _build_lower_back(geometry: FlatGeometry) -> void:
	back_wall(geometry, "concrete", lower, CROSS_AISLE_BACK, CROSS_AISLE_HEIGHT)


## The court level, with the seats beside the court.
func _build_court_level() -> FlatGeometry:
	var courtside := ArthurAsheCourtside.new(
		shape, FIELD_CENTER, FIELD_HALF_SIZE, materials, lower.height
	)
	_plan_courtside(courtside)
	var geometry: FlatGeometry = courtside.build()
	stands.sections["courtside_left"] = courtside.courtside_seats()
	return geometry


## Adds what stands around the stadium: a mesh called "Grounds", trees.
func _build_surroundings() -> void:
	pass


## Middle of the hanging flag's upper edge, zero for a stadium without one
func _flag_place() -> Vector3:
	return Vector3.ZERO


## Chooses the logos on the walls and boards around the court.
func _plan_courtside(_courtside: ArthurAsheCourtside) -> void:
	pass


func _build() -> void:
	_plan()
	materials = ArthurAsheMaterials.make()
	materials.merge(MaterialLibrary.load_folder(SCENERY_MATERIALS))
	materials.merge(MaterialLibrary.load_folder(folder + "materials/"), true)
	for replaced in materials_in_place:
		materials[replaced] = materials[materials_in_place[replaced]]
	shape = StadiumShape.new(
		FIELD_CENTER, FIELD_HALF_SIZE, corner_radius, corner_facets, shade_seed
	)
	stands = StadiumStands.new(shape, FIELD_CENTER, FIELD_HALF_SIZE, materials)
	lower = _plan_lower_tier()
	lower.is_lowest = true
	_root = Node3D.new()
	_root.name = stadium_name

	_add_mesh("Courtside", _build_court_level())
	var bowl := FlatGeometry.new()
	if lower.rows > 0:
		stands.build_rows(bowl, lower)
		stands.build_platforms(bowl)
		_build_lower_back(bowl)
	for tier in upper_tiers:
		stands.build_rows(bowl, tier)
	_build_levels(bowl)
	_add_mesh("Bowl", bowl)
	var roof := FlatGeometry.new()
	_build_roof(roof)
	_add_mesh("Roof", roof)
	var facade_geometry := FlatGeometry.new()
	_build_facade(facade_geometry)
	_add_mesh("Facade", facade_geometry)
	_add_seats()
	_add_video_boards()
	if _flag_place() != Vector3.ZERO:
		_add_flag()
	var signs := FlatGeometry.new()
	_build_signs(signs)
	_add_mesh("Logos", signs)
	_build_surroundings()
	_save_scene()
	quit()


# --- Parts of a bowl ---------------------------------------------------------------------------


## The wall behind the last row of `tier` and the walkway behind it, out to `to` at `height`.
func back_wall(
	geometry: FlatGeometry, material: String, tier: StadiumTier, to: float, height: float
) -> void:
	shape.ring_wall(
		geometry, materials[material], tier.back(), tier.row_height(tier.rows - 1), height, true
	)
	shape.ring_floor(geometry, materials[material], tier.back(), to, height)


## The parapet in front of `tier`: a wall at offset `front` from `bottom` to `top`, with a ledge
## back to the first row. An overhanging one is closed below, back to `overhang`.
func parapet(
	geometry: FlatGeometry,
	material: String,
	tier: StadiumTier,
	front: float,
	bottom: float,
	top: float,
	overhang: float = 0.0
) -> void:
	var paint: Material = materials[material]
	shape.ring_wall(geometry, paint, front, bottom, top, true, 0.0)
	shape.ring_floor(geometry, paint, front, tier.front, top, true, 0.0)
	shape.ring_wall(geometry, paint, tier.front, tier.height, top, false, 0.0)
	if overhang > front:
		shape.ring_floor(geometry, paint, front, overhang, bottom, false, 0.0)


## A ring of glass-fronted boxes at offset `d`, with mullions about `spacing` apart.
func glass_front(
	geometry: FlatGeometry, d: float, bottom: float, top: float, spacing: float
) -> void:
	shape.ring_wall(geometry, materials["glass"], d, bottom, top, true, 0.05)
	for edge in shape.edge_count():
		var count: int = maxi(1, roundi(shape.edge_length(edge, d) / spacing))
		for i in count:
			var at: Vector2 = shape.on_edge(edge, float(i) / count, d - 0.05)
			geometry.beam(
				materials["dark_steel"], Vector3(at.x, bottom, at.y), Vector3(at.x, top, at.y), 0.1
			)


## `logos` in turn along the whole bowl at offset `d`, their middle at `height`, `size` m high and
## about `spacing` m apart.
func ring_logos(
	geometry: FlatGeometry,
	logos: Array[StringName],
	d: float,
	height: float,
	size: float,
	spacing: float,
	color: Color = Color.WHITE
) -> void:
	var next: int = 0
	for edge in shape.edge_count():
		var length: float = shape.edge_length(edge, d)
		var count: int = floori(length / spacing)
		if count == 0 and length < size * 8.0:
			continue
		count = maxi(count, 1)
		for i in count:
			var at: Vector2 = shape.on_edge(edge, (i + 0.5) / count, d - LOGO_GAP)
			UsOpenLogos.add(
				geometry,
				materials["logos"],
				logos[next % logos.size()],
				Vector3(at.x, height, at.y),
				-shape.outward(edge),
				size,
				color
			)
			next += 1


## `logo` in the middle of every side of the facade at offset `d`.
func facade_logo(
	geometry: FlatGeometry, logo: StringName, d: float, height: float, size: float
) -> void:
	for edge in shape.edge_count():
		if shape.is_side(edge):
			var at: Vector2 = shape.on_edge(edge, 0.5, d + LOGO_GAP)
			UsOpenLogos.add(
				geometry,
				materials["logos"],
				logo,
				Vector3(at.x, height, at.y),
				shape.outward(edge),
				size
			)


## A Warren truss from `from` to `to` (its lower chord), `height` high.
func truss(
	geometry: FlatGeometry,
	material: String,
	from: Vector3,
	to: Vector3,
	height: float,
	panel: float,
	width: float
) -> void:
	var steel: Material = materials[material]
	var up: Vector3 = Vector3.UP * height
	var panels: int = maxi(1, roundi(from.distance_to(to) / panel))
	for i in panels:
		var a: Vector3 = from.lerp(to, float(i) / panels)
		var b: Vector3 = from.lerp(to, float(i + 1) / panels)
		geometry.beam(steel, a, b, width)
		geometry.beam(steel, a + up, b + up, width)
		geometry.beam(steel, a, a + up, width * 0.7)
		geometry.beam(steel, a if i % 2 == 0 else a + up, b + up if i % 2 == 0 else b, width * 0.6)
	geometry.beam(steel, to, to + up, width * 0.7)


## A row of lamps along the bowl at offset `d`, tilted down at the court.
func lamps(geometry: FlatGeometry, d: float, height: float, spacing: float) -> void:
	for edge in shape.edge_count():
		var count: int = maxi(1, roundi(shape.edge_length(edge, d) / spacing))
		var facing: Vector3 = -shape.outward(edge)
		var right: Vector3 = Vector3.UP.cross(facing)
		var tilted: Basis = Basis(right, Vector3.UP, facing).rotated(right, 0.5)
		for i in count:
			var at: Vector2 = shape.on_edge(edge, (i + 0.5) / count, d)
			geometry.box(
				materials["lamp"],
				Transform3D(tilted, Vector3(at.x, height, at.y)),
				Vector3(0.8, 0.45, 0.25)
			)


## A video board `size` big in the bowl's corner `corner`, at offset `d`, its middle at `height`.
func corner_board(corner: int, d: float, height: float, size: Vector2) -> Dictionary:
	@warning_ignore("integer_division")
	var vertex: int = corner * (corner_facets + 1) + corner_facets / 2
	var at: Vector2 = shape.at(vertex, d)
	return _board(at, -Vector3(at.x, 0.0, at.y).normalized(), height, size)


## A video board over the middle of the end behind each baseline.
func end_boards(d: float, height: float, size: Vector2) -> Array[Dictionary]:
	var boards: Array[Dictionary] = []
	for edge in shape.edge_count():
		if shape.is_side(edge) and not shape.is_long_side(edge):
			boards.append(_board(shape.on_edge(edge, 0.5, d), -shape.outward(edge), height, size))
	return boards


func _board(at: Vector2, facing: Vector3, height: float, size: Vector2) -> Dictionary:
	var basis := Basis(Vector3.UP.cross(facing), Vector3.UP, facing)
	return {place = Transform3D(basis, Vector3(at.x, height, at.y)), size = size}


# --- Scene -------------------------------------------------------------------------------------


func _add_video_boards() -> void:
	var boards := Node3D.new()
	boards.name = "VideoBoards"
	_add(_root, boards)
	var frames := FlatGeometry.new()
	var mesh := QuadMesh.new()
	mesh.material = materials["video_board"]
	for board in _video_boards():
		var place: Transform3D = board.place
		var size: Vector2 = board.size
		frames.box(
			materials["black"],
			Transform3D(place.basis, place.origin - place.basis.z * 0.35),
			Vector3(size.x + 0.5, size.y + 0.5, 0.6)
		)
		var screen := MeshInstance3D.new()
		screen.name = "Screen%d" % boards.get_child_count()
		screen.mesh = mesh
		screen.transform = Transform3D(
			place.basis.scaled_local(Vector3(size.x, size.y, 1.0)),
			place.origin + place.basis.z * 0.01
		)
		screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		screen.set_instance_shader_parameter("aspect", size.x / size.y)
		_add(boards, screen)
	_add_mesh("VideoBoardFrames", frames)


## Plants a tree at every one of `places` (see VenueScenery.tree_places).
func add_trees(places: PackedVector4Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = shade_seed
	var trees := SceneryInstances.new()
	trees.name = "Trees"
	trees.mesh = VenueScenery.tree_mesh(materials["bark"], materials["leaves"], rng)
	_save(trees.mesh, folder + "meshes/tree.res")
	trees.places = places
	_add(_root, trees)


## Four light masts, one off each corner of the court, where the stadium's floodlights are (see
## Venue.floodlight_position).
func add_masts(scenery: VenueScenery, at: Vector3, lamps_each: Vector2i) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			scenery.light_mast(Vector2(x * at.x, z * at.z), at.y, lamps_each)


func _add_flag() -> void:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(6.4, 3.4)
	mesh.subdivide_width = 16
	mesh.subdivide_depth = 6
	mesh.material = materials["flag"]
	var flag := MeshInstance3D.new()
	flag.name = "Flag"
	flag.mesh = mesh
	flag.position = _flag_place() + Vector3.DOWN * mesh.size.y * 0.5
	_add(_root, flag)


func _add_seats() -> void:
	var seat_mesh: ArrayMesh = stands.make_seat_mesh()
	_save(seat_mesh, folder + "meshes/seat.res")
	var seating := StadiumSeating.new()
	var names: Array[String] = stands.sections.keys()
	names.sort()
	var total: int = 0
	for section in names:
		seating.sections.append(stands.sections[section])
		total += stands.sections[section].size()
	_save(seating, folder + "seating.res")
	var seats := StadiumSeats.new()
	seats.name = "Seats"
	seats.seating = seating
	seats.seat_mesh = seat_mesh
	_add(_root, seats)
	print("%s: %d seats" % [stadium_name, total])


func _add_mesh(mesh_name: String, geometry: FlatGeometry) -> void:
	if geometry.is_empty():
		return
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = geometry.to_mesh(ArthurAsheBuilder.LIGHTMAP_TEXEL_SIZE)
	_save(instance.mesh, folder + "meshes/" + mesh_name.to_snake_case() + ".res")
	_add(_root, instance)


func _add(parent: Node, child: Node) -> void:
	parent.add_child(child)
	child.owner = _root


func _save(resource: Resource, path: String) -> void:
	ResourceSaver.save(resource, path, ResourceSaver.FLAG_COMPRESS)
	resource.take_over_path(path)


func _save_scene() -> void:
	var path: String = folder + "stadium.tscn"
	var uid: int = ResourceLoader.get_resource_uid(path)
	var scene := PackedScene.new()
	scene.pack(_root)
	ResourceSaver.save(scene, path)
	if uid != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(path, uid)
	_root.free()
