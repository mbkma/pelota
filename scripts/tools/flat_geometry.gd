class_name FlatGeometry
extends RefCounted
## Collects triangles per material and turns them into a mesh: flat-shaded faces, and smooth sheets
## for round and soft things.

var _tools: Dictionary[Material, SurfaceTool] = {}


## A flat convex polygon (points in order around it, either way round) facing `facing`.
func polygon(
	material: Material,
	points: PackedVector3Array,
	facing: Vector3,
	color: Color = Color.WHITE,
	uvs: PackedVector2Array = PackedVector2Array()
) -> void:
	var normal: Vector3 = (points[2] - points[0]).cross(points[1] - points[0])
	if normal.length_squared() < 1e-10:
		normal = facing
	if normal.dot(facing) < 0.0:
		points.reverse()
		uvs.reverse()
		normal = -normal
	normal = normal.normalized()
	var tool: SurfaceTool = _tool(material)
	for i in range(1, points.size() - 1):
		for corner: int in [0, i, i + 1]:
			tool.set_normal(normal)
			tool.set_color(color)
			if not uvs.is_empty():
				tool.set_uv(uvs[corner])
			tool.add_vertex(points[corner])


func quad(
	material: Material,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	facing: Vector3,
	color: Color = Color.WHITE,
	uvs: PackedVector2Array = PackedVector2Array()
) -> void:
	polygon(material, PackedVector3Array([a, b, c, d]), facing, color, uvs)


## A box of `size` placed by `place` (its center and orientation).
func box(material: Material, place: Transform3D, size: Vector3, color: Color = Color.WHITE) -> void:
	var half: Vector3 = size * 0.5
	for axis in 3:
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			var points := PackedVector3Array()
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var local := Vector3()
				local[axis] = side * half[axis]
				local[u] = corner.x * half[u]
				local[v] = corner.y * half[v]
				points.append(place * local)
			var facing := Vector3()
			facing[axis] = side
			polygon(material, points, place.basis * facing, color)


## A prism: the convex `outline` (points in order around it, in its own x/y plane) extruded
## `length` along its z, centered and turned by `place`. `cap_material` covers its ends (added
## after the sides, so a new material for the ends comes after the sides' in the mesh).
func extrusion(
	material: Material,
	cap_material: Material,
	place: Transform3D,
	outline: PackedVector2Array,
	length: float,
	color: Color = Color.WHITE
) -> void:
	var ends: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for point in outline:
		ends[0].append(place * Vector3(point.x, point.y, -length * 0.5))
		ends[1].append(place * Vector3(point.x, point.y, length * 0.5))
	var center: Vector3 = place.origin
	for i in outline.size():
		var j: int = (i + 1) % outline.size()
		var middle: Vector3 = (ends[0][i] + ends[0][j] + ends[1][i] + ends[1][j]) * 0.25
		quad(
			material,
			ends[0][i],
			ends[0][j],
			ends[1][j],
			ends[1][i],
			_away_from_axis(middle - center, place.basis.z),
			color
		)
	polygon(cap_material, ends[0], place.basis * Vector3.FORWARD, color)
	polygon(cap_material, ends[1], place.basis * Vector3.BACK, color)


## A regular polygon of `sides` points around the middle, `radius` out (x, y).
static func circle_outline(radius: Vector2, sides: int) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for i in sides:
		var angle: float = TAU * i / sides
		outline.append(Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	return outline


## `offset` without its part along `axis`: which way a side of a prism around `axis` faces.
static func _away_from_axis(offset: Vector3, axis: Vector3) -> Vector3:
	var unit: Vector3 = axis.normalized()
	return offset - unit * offset.dot(unit)


## A square beam `width` thick from `from` to `to`.
func beam(
	material: Material, from: Vector3, to: Vector3, width: float, color: Color = Color.WHITE
) -> void:
	var along: Vector3 = to - from
	var z: Vector3 = along.normalized()
	var up: Vector3 = Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT
	var x: Vector3 = up.cross(z).normalized()
	var y: Vector3 = z.cross(x)
	box(
		material,
		Transform3D(Basis(x, y, z), (from + to) * 0.5),
		Vector3(width, width, along.length()),
		color
	)


## A wall `thickness` thick from `from` to `to` (both at its foot), `height` high.
func wall(
	material: Material,
	from: Vector3,
	to: Vector3,
	thickness: float,
	height: float,
	color: Color = Color.WHITE
) -> void:
	var z: Vector3 = (to - from).normalized()
	var x: Vector3 = Vector3.UP.cross(z).normalized()
	var center: Vector3 = (from + to) * 0.5 + Vector3.UP * height * 0.5
	box(
		material,
		Transform3D(Basis(x, Vector3.UP, z), center),
		Vector3(thickness, height, (to - from).length()),
		color
	)


## A smooth surface through a grid of points: `rows` of equally many points each. A row that ends
## where it starts closes the surface around. It faces away from its middle. `material_of` (called
## with a face's row and column) can give faces a material other than `material`, `uvs` are laid out
## like the rows.
func sheet(
	material: Material,
	rows: Array[PackedVector3Array],
	uvs: Array[PackedVector2Array] = [],
	material_of: Callable = Callable()
) -> void:
	var normals: Array[PackedVector3Array] = _sheet_normals(rows)
	for row in rows.size() - 1:
		for column in rows[row].size() - 1:
			var tool: SurfaceTool = _tool(
				material_of.call(row, column) if material_of.is_valid() else material
			)
			var corners: Array[Vector2i] = [
				Vector2i(row, column),
				Vector2i(row, column + 1),
				Vector2i(row + 1, column + 1),
				Vector2i(row + 1, column),
			]
			for triangle: Array in [[0, 1, 2], [0, 2, 3]]:
				var at: Array = triangle.map(
					func(corner: int) -> Vector3: return rows[corners[corner].x][corners[corner].y]
				)
				var facing: Vector3 = (at[2] - at[0]).cross(at[1] - at[0])
				if facing.length_squared() < 1e-14:
					continue
				if facing.dot(normals[corners[triangle[1]].x][corners[triangle[1]].y]) < 0.0:
					triangle.reverse()
				for corner: int in triangle:
					var place: Vector2i = corners[corner]
					tool.set_normal(normals[place.x][place.y])
					tool.set_color(Color.WHITE)
					if not uvs.is_empty():
						tool.set_uv(uvs[place.x][place.y])
					tool.add_vertex(rows[place.x][place.y])


## Smooth normals of the grid of points `rows` (see sheet), facing away from its middle.
static func _sheet_normals(rows: Array[PackedVector3Array]) -> Array[PackedVector3Array]:
	var middle := Vector3.ZERO
	for row in rows:
		for point in row:
			middle += point / (rows.size() * row.size())
	var normals: Array[PackedVector3Array] = []
	var outward: float = 0.0
	for i in rows.size():
		var row_normals := PackedVector3Array()
		var last: int = rows[i].size() - 1
		var closed: bool = rows[i][0].is_equal_approx(rows[i][last])
		for j in rows[i].size():
			var before: int = last - 1 if closed and j == 0 else maxi(j - 1, 0)
			var after: int = 1 if closed and j == last else mini(j + 1, last)
			var along: Vector3 = rows[i][after] - rows[i][before]
			var across: Vector3 = rows[mini(i + 1, rows.size() - 1)][j] - rows[maxi(i - 1, 0)][j]
			var normal: Vector3 = along.cross(across)
			outward += normal.dot(rows[i][j] - middle)
			row_normals.append(normal.normalized())
		normals.append(row_normals)
	if outward < 0.0:
		for row_normals in normals:
			for j in row_normals.size():
				row_normals[j] = -row_normals[j]
	return normals


## A closed outline around the middle, `half` wide and high: an ellipse with the `roundness` 2, the
## more a rounded box the higher it is. Its last point is its first.
static func rounded_outline(half: Vector2, roundness: float, sides: int) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for i in sides + 1:
		var angle: float = TAU * (i % sides) / sides
		var direction := Vector2(cos(angle), sin(angle))
		var reach: float = pow(
			pow(absf(direction.x), roundness) + pow(absf(direction.y), roundness), -1.0 / roundness
		)
		outline.append(direction * reach * half)
	return outline


## A box of `size` with round edges and corners, placed by `place`.
func rounded_box(material: Material, place: Transform3D, size: Vector3, radius: float) -> void:
	var rows: Array[PackedVector3Array] = []
	var steps: int = 4
	for end: float in [-1.0, 1.0]:
		for step in steps + 1:
			var angle: float = PI * 0.5 * (step if end < 0.0 else steps - step) / steps
			var inset: float = radius * (1.0 - sin(angle))
			var depth: float = size.y * 0.5 - radius + radius * cos(angle)
			var row := PackedVector3Array()
			var half := Vector2(size.x, size.z) * 0.5 - Vector2.ONE * inset
			for corner in 4:
				for turn in steps + 1:
					var around: float = PI * 0.5 * (corner + float(turn) / steps)
					var point := Vector2(cos(around), sin(around))
					# The middle of the corner's arc, shrinking with the inset
					var middle := Vector2(
						signf(cos(PI * 0.5 * corner + PI * 0.25)),
						signf(sin(PI * 0.5 * corner + PI * 0.25))
					)
					point = (
						middle * (half - Vector2.ONE * (radius - inset)) + point * (radius - inset)
					)
					row.append(place * Vector3(point.x, end * depth, point.y))
			row.append(row[0])
			rows.append(row)
	sheet(material, rows)
	for row: PackedVector3Array in [rows[0], rows[-1]]:
		var facing: Vector3 = row[0] - place.origin
		polygon(material, row.slice(0, -1), place.basis.y * signf(facing.dot(place.basis.y)))


## A round body turned around the vertical at `at`, through `profile` (radius, height) upwards.
func turned(material: Material, at: Vector3, profile: PackedVector2Array, sides: int) -> void:
	var rows: Array[PackedVector3Array] = []
	for point in profile:
		var row := PackedVector3Array()
		for i in sides + 1:
			var angle: float = TAU * (i % sides) / sides
			row.append(at + Vector3(cos(angle) * point.x, point.y, sin(angle) * point.x))
		rows.append(row)
	sheet(material, rows)


## A round cord `radius` thick along the points of `path`.
func tube(material: Material, path: PackedVector3Array, radius: float, sides: int = 8) -> void:
	var rows: Array[PackedVector3Array] = []
	for i in path.size():
		var along: Vector3 = (
			(path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		)
		var side: Vector3 = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT)
		side = side.normalized()
		var up: Vector3 = side.cross(along)
		var row := PackedVector3Array()
		for j in sides + 1:
			var angle: float = TAU * (j % sides) / sides
			row.append(path[i] + (side * cos(angle) + up * sin(angle)) * radius)
		rows.append(row)
	sheet(material, rows)


func is_empty() -> bool:
	return _tools.is_empty()


## With a `lightmap_texel_size` (m) it is unwrapped for baked light (see LightmapGI).
func to_mesh(lightmap_texel_size: float = 0.0) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for material: Material in _tools:
		_tools[material].commit(mesh)
	if lightmap_texel_size > 0.0:
		var error: Error = mesh.lightmap_unwrap(Transform3D.IDENTITY, lightmap_texel_size)
		assert(error == OK, "Could not unwrap a mesh: %s" % error_string(error))
	return mesh


func _tool(material: Material) -> SurfaceTool:
	if not _tools.has(material):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(material)
		_tools[material] = tool
	return _tools[material]
