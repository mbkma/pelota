## The court level of Roland-Garros (see ArthurAsheCourtside): dark green walls behind the baselines
## with a long, pale banner, boards over dark doorways in the corners, planters of white flowers on
## the boards along the sides, and the rolled drag nets beside the court.
class_name RolandGarrosCourtside
extends ArthurAsheCourtside

## The banner: half its length, and its lower and upper edge (m)
const BANNER_HALF_WIDTH: float = 8.0
const BANNER: Vector2 = Vector2(1.2, 2.0)
## Lettering on the banner
const DARK_GREEN: Color = Color(0.012, 0.045, 0.03)
## The corners' boards: from and to (x, from the field's middle), lower and upper edge, and how far
## they stand behind the walls (m)
const CORNER_BOARD: Vector2 = Vector2(9.6, 17.4)
const CORNER_BOARD_HEIGHTS: Vector2 = Vector2(3.25, 4.55)
const CORNER_BOARD_DEPTH: float = 0.45
## The planters on the side boards (height and depth, m), and how far apart the flowers are
const PLANTER: Vector2 = Vector2(0.1, 0.24)
const FLOWER_SPACING: float = 0.24


## Whether the seat at `seat` (see StadiumSeating) is behind a corner's board, where no one sees
## the court.
func is_hidden(seat: Vector4) -> bool:
	var x: float = absf(seat.x - _center.x)
	return (
		absf(seat.z) > _field.y
		and x > CORNER_BOARD.x - 0.3
		and x < CORNER_BOARD.y + 0.5
		and seat.y + 1.1 < CORNER_BOARD_HEIGHTS.y
	)


## Where the tufts of flowers stand (see SceneryInstances.places).
func flower_places() -> PackedVector4Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1891
	var places := PackedVector4Array()
	var reach: float = _field.y - CORNER_GAP
	for side: float in [-1.0, 1.0]:
		var x: float = _center.x + side * (_field.x + BOARD.y * 0.5)
		for i in floori(reach * 2.0 / FLOWER_SPACING):
			var z: float = -reach + (i + 0.5) * FLOWER_SPACING
			places.append(Vector4(x, z, rng.randf_range(0.85, 1.15), rng.randf() * TAU))
	return places


## A tuft of white flowers over green leaves, standing on a planter.
func flower_mesh() -> ArrayMesh:
	var geometry := FlatGeometry.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bottom: float = BOARD.x + PLANTER.x
	for i in 16:
		var is_petal: bool = i >= 7
		var at := Vector3(
			rng.randf_range(-0.12, 0.12),
			bottom + (rng.randf_range(0.07, 0.16) if is_petal else rng.randf_range(0.0, 0.08)),
			rng.randf_range(-0.13, 0.13)
		)
		var turned := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
		var size: Vector3 = Vector3(0.055, 0.03, 0.055) if is_petal else Vector3(0.13, 0.02, 0.06)
		geometry.box(_materials["petal" if is_petal else "foliage"], Transform3D(turned, at), size)
	return geometry.to_mesh()


func _build_walls(geometry: FlatGeometry) -> void:
	super(geometry)
	for end: float in [1.0, -1.0]:
		var z: float = end * _field.y
		_box(
			geometry,
			_materials["banner"],
			Vector3(-BANNER_HALF_WIDTH, BANNER.x, z - end * 0.015),
			Vector3(BANNER_HALF_WIDTH, BANNER.y, z + end * 0.02)
		)
		_box(
			geometry,
			_materials["emblem_green"],
			Vector3(-0.62, BANNER.x - 0.1, z - end * 0.03),
			Vector3(0.62, BANNER.y + 0.1, z + end * 0.02)
		)
		# A pale ledge on the wall
		_box(
			geometry,
			_materials["partition"],
			Vector3(_center.x - WALL_HALF_WIDTH, BACK_WALL.x, z - end * 0.04),
			Vector3(_center.x + WALL_HALF_WIDTH, BACK_WALL.x + 0.06, z + end * (BACK_WALL.y + 0.04))
		)
		for side: float in [1.0, -1.0]:
			_build_corner_board(geometry, end, side)
	for side: float in [1.0, -1.0]:
		var x: float = _center.x + side * (_field.x + BOARD.y * 0.5)
		var reach: float = _field.y - CORNER_GAP
		_box(
			geometry,
			_materials["wall"],
			Vector3(x - PLANTER.y * 0.5, BOARD.x, -reach),
			Vector3(x + PLANTER.y * 0.5, BOARD.x + PLANTER.x, reach)
		)
	# Two drag nets, rolled up beside the board on the right
	for z: float in [4.6, 8.2]:
		geometry.extrusion(
			_materials["drag_net"],
			_materials["drag_net"],
			Transform3D(Basis(), Vector3(_center.x + _field.x - 0.3, 0.1, z)),
			FlatGeometry.circle_outline(Vector2(0.13, 0.1), 12),
			1.9
		)


## The board over the doorway in the corner at `end` (z) and `side` (x).
func _build_corner_board(geometry: FlatGeometry, end: float, side: float) -> void:
	var z: float = end * (_field.y + CORNER_BOARD_DEPTH)
	var from: float = _center.x + side * CORNER_BOARD.x
	var to: float = _center.x + side * CORNER_BOARD.y
	_box(
		geometry,
		_materials["wall"],
		Vector3(from, CORNER_BOARD_HEIGHTS.x, z),
		Vector3(to, CORNER_BOARD_HEIGHTS.y, z + end * 0.3)
	)
	_box(
		geometry,
		_materials["partition"],
		Vector3(from, CORNER_BOARD_HEIGHTS.y, z - end * 0.05),
		Vector3(to, CORNER_BOARD_HEIGHTS.y + 0.08, z + end * 1.1)
	)
	# The dark doorway below, and the pale wall beside it
	_box(
		geometry,
		_materials["black"],
		Vector3(from, 0.0, z + end * 0.9),
		Vector3(to, CORNER_BOARD_HEIGHTS.x, z + end * 1.0)
	)
	_box(
		geometry,
		_materials["partition"],
		Vector3(from - side * 0.25, 0.0, z - end * 0.1),
		Vector3(from, CORNER_BOARD_HEIGHTS.y + 0.08, z + end * 1.4)
	)


func _build_logos(geometry: FlatGeometry) -> void:
	for end: float in [1.0, -1.0]:
		var facing := Vector3(0.0, 0.0, -end)
		var z: float = end * (_field.y - 0.018)
		var middle: float = (BANNER.x + BANNER.y) * 0.5
		UsOpenLogos.add(
			geometry, _logos, &"us_open_finals", Vector3(0.0, middle, z - end * 0.02), facing, 0.78
		)
		for side: float in [1.0, -1.0]:
			for logo: Array in [[&"chase", 2.75, 0.66], [&"jp_morgan", 6.3, 0.42]]:
				var at := Vector3(side * logo[1], middle, z)
				UsOpenLogos.add(geometry, _logos, logo[0], at, facing, logo[2], DARK_GREEN)
			for x: float in [1.9, 5.6]:
				var at := Vector3(side * x, 0.62, z + end * 0.006)
				UsOpenLogos.add(geometry, _logos, &"chase", at, facing, 0.36)
			# The corners' boards
			var board := Vector3(
				_center.x + side * (CORNER_BOARD.x + 3.3),
				(CORNER_BOARD_HEIGHTS.x + CORNER_BOARD_HEIGHTS.y) * 0.5,
				end * (_field.y + CORNER_BOARD_DEPTH - 0.012)
			)
			UsOpenLogos.add(geometry, _logos, &"emirates", board, facing, 0.84)
		# In the corner beside the umpire's chair: across from it the clock hangs
		var emblem := Vector3(_center.x - 10.9, 1.5, end * (_field.y - 0.012))
		UsOpenLogos.add(geometry, _logos, &"us_open", emblem, facing, 0.7)
	_build_side_logos(geometry)
