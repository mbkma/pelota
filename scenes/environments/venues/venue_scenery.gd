## Parts of what stands around the smaller stadiums (see VenueBuilder): trees, fences, light masts,
## tents, houses and courts beside the one played on.
class_name VenueScenery
extends RefCounted

## Half size of a court and of its surround (m), and the width of its lines
const COURT_HALF: Vector2 = Vector2(5.485, 11.885)
const SINGLES_HALF_WIDTH: float = 4.115
const SERVICE_LINE: float = 6.4
const LINE_WIDTH: float = 0.06
const NET_HEIGHT: float = 0.95

var _geometry: FlatGeometry
var _materials: Dictionary[String, Material]


func _init(geometry: FlatGeometry, materials: Dictionary[String, Material]) -> void:
	_geometry = geometry
	_materials = materials


## A fence of posts and mesh from `from` to `to` (x, z), `height` high. Its lower part up to
## `screen` is covered with a windscreen.
func fence(from: Vector2, to: Vector2, height: float, screen: float) -> void:
	var a := Vector3(from.x, 0.0, from.y)
	var b := Vector3(to.x, 0.0, to.y)
	var posts: int = maxi(1, roundi(a.distance_to(b) / 3.0))
	for i in posts + 1:
		var foot: Vector3 = a.lerp(b, float(i) / posts)
		_geometry.beam(_materials["dark_steel"], foot, foot + Vector3.UP * height, 0.07)
	for level: float in [screen, height]:
		_geometry.beam(
			_materials["dark_steel"], a + Vector3.UP * level, b + Vector3.UP * level, 0.05
		)
	if screen > 0.0:
		_geometry.wall(_materials["tier_wall"], a, b, 0.03, screen)
	var along: Vector3 = b - a
	var facing: Vector3 = along.cross(Vector3.UP).normalized()
	var length: float = along.length()
	_geometry.quad(
		_materials["wire"],
		a + Vector3.UP * screen,
		b + Vector3.UP * screen,
		b + Vector3.UP * height,
		a + Vector3.UP * height,
		facing,
		Color.WHITE,
		[
			Vector2(0.0, screen),
			Vector2(length, screen),
			Vector2(length, height),
			Vector2(0.0, height)
		]
	)


## A mast `height` high at `at` (x, z) with a rack of `lamps` (columns, rows) tilted at the court.
func light_mast(at: Vector2, height: float, lamps: Vector2i) -> void:
	var foot := Vector3(at.x, 0.0, at.y)
	_geometry.beam(_materials["steel"], foot, foot + Vector3.UP * height, 0.34)
	var facing: Vector3 = -foot.normalized()
	var right: Vector3 = Vector3.UP.cross(facing)
	var tilted: Basis = Basis(right, Vector3.UP, facing).rotated(right, 0.5)
	var head: Vector3 = foot + Vector3.UP * height
	var pitch := Vector2(1.0, 0.8)
	_geometry.box(
		_materials["dark_steel"],
		Transform3D(tilted, head),
		Vector3(lamps.x * pitch.x, lamps.y * pitch.y, 0.18)
	)
	for column in lamps.x:
		for row in lamps.y:
			var offset := Vector3(
				(column - (lamps.x - 1) * 0.5) * pitch.x, (row - (lamps.y - 1) * 0.5) * pitch.y, 0.2
			)
			_geometry.box(
				_materials["lamp"],
				Transform3D(tilted, head + tilted * offset),
				Vector3(0.78, 0.6, 0.22)
			)


## A white tent with a pointed roof, `size` wide and open at the front.
func tent(at: Vector2, size: float, turn: float) -> void:
	var place := Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, 0.0, at.y))
	var half: float = size * 0.5
	var corners: Array[Vector3] = []
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		corners.append(place * Vector3(corner.x * half, 2.4, corner.y * half))
	var top: Vector3 = place * Vector3(0.0, 4.3, 0.0)
	var middle: Vector3 = place * Vector3(0.0, 2.9, 0.0)
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var out: Vector3 = ((a + b) * 0.5 - place.origin) * Vector3(1.0, 0.0, 1.0)
		# Two slopes: the canvas sags between its edge and the pole.
		var near_a: Vector3 = a.lerp(middle, 0.55) + Vector3.UP * 0.1
		var near_b: Vector3 = b.lerp(middle, 0.55) + Vector3.UP * 0.1
		_geometry.quad(_materials["membrane"], a, b, near_b, near_a, out + Vector3.UP * size)
		_geometry.polygon(_materials["membrane"], [near_a, near_b, top], out + Vector3.UP)
		_geometry.quad(
			_materials["fascia"], a, b, b + Vector3.DOWN * 0.35, a + Vector3.DOWN * 0.35, out
		)
		_geometry.beam(_materials["steel"], Vector3(a.x, 0.0, a.z), a, 0.09)
		if i > 0:
			_geometry.quad(
				_materials["membrane"], Vector3(a.x, 0.0, a.z), Vector3(b.x, 0.0, b.z), b, a, out
			)


## A house `size` big (width, height to the eaves, depth) with a gabled roof and rows of windows.
## Its front faces along +z of `turn`.
func house(at: Vector2, size: Vector3, turn: float, wall: String, shade: Color) -> void:
	var place := Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, 0.0, at.y))
	_geometry.box(
		_materials[wall], place * Transform3D(Basis(), Vector3.UP * size.y * 0.5), size, shade
	)
	var ridge: float = size.y + size.z * 0.34
	var half := Vector2(size.x * 0.5 + 0.5, size.z * 0.5 + 0.6)
	for side: float in [-1.0, 1.0]:
		_geometry.quad(
			_materials["roof_tiles"],
			place * Vector3(-half.x, size.y - 0.25, side * half.y),
			place * Vector3(half.x, size.y - 0.25, side * half.y),
			place * Vector3(half.x, ridge, 0.0),
			place * Vector3(-half.x, ridge, 0.0),
			place.basis * Vector3(0.0, 1.0, side * 0.6)
		)
		_geometry.polygon(
			_materials[wall],
			[
				place * Vector3(side * size.x * 0.5, size.y, -size.z * 0.5),
				place * Vector3(side * size.x * 0.5, size.y, size.z * 0.5),
				place * Vector3(side * size.x * 0.5, ridge - 0.2, 0.0)
			],
			place.basis * Vector3(side, 0.0, 0.0),
			shade
		)
	_windows(place, size)


func _windows(place: Transform3D, size: Vector3) -> void:
	var storeys: int = maxi(1, floori(size.y / 3.0))
	var columns: int = maxi(1, floori(size.x / 2.6))
	for storey in storeys:
		for column in columns:
			for side: float in [-1.0, 1.0]:
				var middle := Vector3(
					(column - (columns - 1) * 0.5) * 2.6,
					(storey + 0.55) * size.y / storeys,
					side * size.z * 0.5
				)
				_geometry.box(
					_materials["white"],
					place * Transform3D(Basis(), middle),
					Vector3(1.3, 1.65, 0.08)
				)
				_geometry.box(
					_materials["glass"],
					place * Transform3D(Basis(), middle),
					Vector3(1.1, 1.45, 0.12)
				)


## A court with its net and lines around `center` (x, z), in a surround of `half` size.
func court(center: Vector2, half: Vector2) -> void:
	_floor("field", center, half, -0.012)
	_floor("court", center, COURT_HALF, -0.006)
	for side: float in [-1.0, 1.0]:
		_line(center, Vector2(side * COURT_HALF.x, 0.0), Vector2(LINE_WIDTH, COURT_HALF.y * 2.0))
		_line(
			center, Vector2(side * SINGLES_HALF_WIDTH, 0.0), Vector2(LINE_WIDTH, COURT_HALF.y * 2.0)
		)
		_line(center, Vector2(0.0, side * COURT_HALF.y), Vector2(COURT_HALF.x * 2.0, 0.1))
		_line(
			center, Vector2(0.0, side * SERVICE_LINE), Vector2(SINGLES_HALF_WIDTH * 2.0, LINE_WIDTH)
		)
		var post := Vector3(center.x + side * 6.4, 0.0, center.y)
		_geometry.beam(_materials["dark_steel"], post, post + Vector3.UP * 1.07, 0.09)
	_line(center, Vector2.ZERO, Vector2(LINE_WIDTH, SERVICE_LINE * 2.0))
	var net := Vector3(center.x, 0.0, center.y)
	var reach := Vector3(6.4, 0.0, 0.0)
	_geometry.quad(
		_materials["wire"],
		net - reach,
		net + reach,
		net + reach + Vector3.UP * NET_HEIGHT,
		net - reach + Vector3.UP * NET_HEIGHT,
		Vector3.BACK,
		Color(0.25, 0.25, 0.25),
		[Vector2.ZERO, Vector2(38.0, 0.0), Vector2(38.0, 3.0), Vector2(0.0, 3.0)]
	)
	_geometry.box(
		_materials["white"],
		Transform3D(Basis(), net + Vector3.UP * NET_HEIGHT),
		Vector3(12.8, 0.07, 0.03)
	)


func _floor(material: String, center: Vector2, half: Vector2, height: float) -> void:
	_geometry.quad(
		_materials[material],
		Vector3(center.x - half.x, height, center.y - half.y),
		Vector3(center.x + half.x, height, center.y - half.y),
		Vector3(center.x + half.x, height, center.y + half.y),
		Vector3(center.x - half.x, height, center.y + half.y),
		Vector3.UP
	)


func _line(center: Vector2, at: Vector2, size: Vector2) -> void:
	_floor("line", center + at, size * 0.5, 0.0)


## `count` places for trees around the stadium, from `from` to `to` (m) beyond the edge of a
## rectangle of `half` size; none where `is_free` says no. See SceneryInstances.places.
static func tree_places(
	count: int, half: Vector2, from: float, to: float, rng: RandomNumberGenerator, is_free: Callable
) -> PackedVector4Array:
	var places := PackedVector4Array()
	for i in count * 8:
		if places.size() == count:
			break
		var reach := half + Vector2.ONE * to
		var at := Vector2(rng.randf_range(-reach.x, reach.x), rng.randf_range(-reach.y, reach.y))
		if absf(at.x) < half.x + from and absf(at.y) < half.y + from:
			continue
		if not is_free.call(at):
			continue
		places.append(Vector4(at.x, at.y, rng.randf_range(0.75, 1.35), rng.randf() * TAU))
	return places


## A broad tree about 9 m high: a trunk with branches, and a crown of cards with leaves on them.
static func tree_mesh(bark: Material, leaves: Material, rng: RandomNumberGenerator) -> ArrayMesh:
	var wood := FlatGeometry.new()
	wood.tube(bark, [Vector3.ZERO, Vector3(0.1, 2.2, 0.0), Vector3(0.0, 5.0, 0.1)], 0.2, 7)
	var clumps: Array[Vector4] = [Vector4(0.0, 6.6, 0.0, 2.3)]
	for i in 6:
		var angle: float = TAU * (i + rng.randf() * 0.5) / 6.0
		var out: float = rng.randf_range(1.5, 2.2)
		var clump := Vector4(
			cos(angle) * out, rng.randf_range(4.4, 6.2), sin(angle) * out, rng.randf_range(1.3, 1.9)
		)
		clumps.append(clump)
		wood.tube(
			bark, [Vector3(0.05, 2.6, 0.0), Vector3(clump.x, clump.y, clump.z) * 0.8], 0.08, 5
		)
	var mesh: ArrayMesh = wood.to_mesh()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(leaves)
	var middle := Vector3(0.0, 5.2, 0.0)
	for clump in clumps:
		for i in 34:
			var way := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
			var center := (
				Vector3(clump.x, clump.y, clump.z) + way * clump.w * rng.randf_range(0.6, 1.0)
			)
			_leaf_card(tool, center, middle, rng)
	tool.commit(mesh)
	return mesh


## A card with leaves at `center`. It is lit like the crown's surface there, and darker inside.
static func _leaf_card(
	tool: SurfaceTool, center: Vector3, middle: Vector3, rng: RandomNumberGenerator
) -> void:
	var size: float = rng.randf_range(0.7, 1.05)
	var turned := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
	var out: Vector3 = center - middle
	var depth: float = clampf(out.length() / 3.6, 0.0, 1.0)
	var shade: float = lerpf(0.5, 1.05, depth) * rng.randf_range(0.9, 1.1)
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for corner: int in [0, 1, 2, 0, 2, 3]:
		var at: Vector2 = corners[corner]
		var point: Vector3 = center + turned * Vector3(at.x, at.y, 0.0) * size
		tool.set_normal((point - middle).normalized())
		tool.set_color(Color(shade, shade, shade))
		tool.set_uv(at * 0.5 + Vector2.ONE * 0.5)
		tool.add_vertex(point)
