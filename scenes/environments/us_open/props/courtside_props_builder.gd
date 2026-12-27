## Builds the meshes of the stadium's courtside props into MESH_DIR. Run it after changing it:
##
##     godot --headless --path . \
##         -s res://scenes/environments/us_open/props/courtside_props_builder.gd
##
## The props are scenes placed by hand in the stadium scene, so they can be moved, turned and
## copied in the editor; this only makes their meshes, and running it again keeps where they are.
## Every prop faces the court along its +Z and stands on the floor at its origin:
## - the players' benches: a mat with the Polo pony, a navy Polo box, a white chair;
## - the tournament's towels, folded and hanging over a chair's back, water bottles, tennis bags
##   (colored per brand, see TennisBag);
## - an evian cooler and a bin next to the umpire's chair;
## - a photographer's place (a stool and a camera with a long white lens on a monopod) and a TV
##   camera operator's stool; the photographers and operators themselves are crowd people.
class_name CourtsidePropsBuilder
extends SceneTree

const MESH_DIR: String = "res://scenes/environments/us_open/props/meshes/"
## Tennis bag: length, width and height (m)
const BAG_SIZE: Vector3 = Vector3(0.78, 0.33, 0.3)
## Rings the bag is made of along its length, and points of each around it
const BAG_RINGS: int = 44
const BAG_SIDES: int = 40
## Width (m) of a towel, and thickness of one of its folded layers
const TOWEL_WIDTH: float = 0.48
const TOWEL_LAYER: float = 0.02
## Facets of round props
const ROUND_SIDES: int = 20

var _materials: Dictionary[String, Material] = ArthurAsheMaterials.make()


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	DirAccess.make_dir_recursive_absolute(MESH_DIR)
	_save("bench_mat", _bench_mat())
	_save("bench_box", _bench_box())
	_save("bench_chair", _bench_chair())
	_save("towel", _towel())
	_save("hanging_towel", _hanging_towel())
	_save("water_bottle", _water_bottle())
	_save("tennis_bag", _tennis_bag())
	_save("cooler", _cooler())
	_save("bin", _bin())
	_save("photographer", _photographer())
	_save("operator_stool", _operator_stool())
	quit()


func _save(mesh_name: String, geometry: FlatGeometry) -> void:
	var path: String = MESH_DIR + mesh_name + ".res"
	var error: Error = ResourceSaver.save(geometry.to_mesh(), path, ResourceSaver.FLAG_COMPRESS)
	assert(error == OK, "Could not save %s: %s" % [path, error_string(error)])
	print("saved ", path)


## A navy mat under the bench, 3.3 m along the court, with the Polo pony at both ends.
func _bench_mat() -> FlatGeometry:
	var geometry := FlatGeometry.new()
	geometry.box(
		_materials["mat"],
		Transform3D(Basis(), Vector3(0.0, 0.006, 0.0)),
		Vector3(3.3, 0.012, 1.4),
		Color(0.6, 0.6, 0.65)
	)
	for x: float in [-1.35, 1.35]:
		UsOpenLogos.add_flat(
			geometry,
			_materials["logos"],
			&"polo_pony",
			Vector3(x, 0.013, 0.0),
			Vector3.FORWARD,
			0.4
		)
	return geometry


## The navy box the spare rackets lean against, POLO on its front and ends.
func _bench_box() -> FlatGeometry:
	return _sponsor_box(Vector3(1.6, 0.46, 0.54), &"polo", 0.12, 0.05)


## A navy box of `size` with a lid, `logo` on its front and ends, `logo_height` m high and `raise` m
## above the middle.
func _sponsor_box(
	size: Vector3, logo: StringName, logo_height: float, raise: float
) -> FlatGeometry:
	var geometry := FlatGeometry.new()
	var lid: float = 0.045
	var body := Vector3(size.x - 0.02, size.y - lid, size.z - 0.02)
	geometry.box(_materials["fascia"], Transform3D(Basis(), Vector3(0.0, body.y * 0.5, 0.0)), body)
	geometry.rounded_box(
		_materials["fascia"],
		Transform3D(Basis(), Vector3(0.0, size.y - lid * 0.5, 0.0)),
		Vector3(size.x, lid, size.z),
		0.012
	)
	var center := Vector3(0.0, size.y * 0.5 + raise, 0.0)
	for face: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT]:
		var offset: Vector3 = face * (body * 0.5 + Vector3.ONE * 0.003)
		UsOpenLogos.add(geometry, _materials["logos"], logo, center + offset, face, logo_height)
	return geometry


## The cooler with the players' water.
func _cooler() -> FlatGeometry:
	return _sponsor_box(Vector3(0.95, 0.72, 0.55), &"evian", 0.15, 0.0)


## A round bin.
func _bin() -> FlatGeometry:
	var geometry := FlatGeometry.new()
	var profile := PackedVector2Array(
		[
			Vector2(0.2, 0.0),
			Vector2(0.215, 0.03),
			Vector2(0.225, 0.56),
			Vector2(0.24, 0.57),
			Vector2(0.24, 0.6),
			Vector2(0.225, 0.61),
			Vector2(0.2, 0.6),
			Vector2(0.19, 0.4),
			Vector2(0.0, 0.38),
		]
	)
	geometry.turned(_materials["fascia"], Vector3.ZERO, profile, 28)
	return geometry


## The player's white chair: a molded seat and back on a frame of tubes, with arm rests.
func _bench_chair() -> FlatGeometry:
	var geometry := FlatGeometry.new()
	var white: Material = _materials["white"]
	var frame: Material = _materials["steel"]
	geometry.rounded_box(
		white, Transform3D(Basis(), Vector3(0.0, 0.455, 0.0)), Vector3(0.5, 0.05, 0.5), 0.02
	)
	var tilt := Basis(Vector3.RIGHT, -0.1)
	# The back is bent around the sitter.
	for face: float in [0.0, 1.0]:
		var rows: Array[PackedVector3Array] = []
		for i in 9:
			var up: float = lerpf(-0.24, 0.31, i / 8.0)
			var narrow: float = 0.04 * smoothstep(0.2, 0.31, up)
			var row := PackedVector3Array()
			for j in 13:
				var across: float = lerpf(-1.0, 1.0, j / 12.0)
				var bend: float = 0.05 * across * across - 0.02
				var thickness: float = 0.012 * (1.0 if face > 0.0 else -1.0)
				# Both faces meet in a round edge
				var edge: float = maxf(absf(across), absf(lerpf(-1.0, 1.0, i / 8.0)))
				thickness *= sqrt(maxf(1.0 - pow(edge, 12.0), 0.0))
				row.append(
					(
						tilt * Vector3(across * (0.25 - narrow), up, bend + thickness)
						+ Vector3(0.0, 0.8, -0.27)
					)
				)
			rows.append(row)
		geometry.sheet(_materials["shell"], rows)
	for x: float in [-1.0, 1.0]:
		var legs := PackedVector3Array(
			[
				Vector3(x * 0.255, 0.0, 0.25),
				Vector3(x * 0.25, 0.4, 0.23),
				Vector3(x * 0.255, 0.63, 0.22),
				Vector3(x * 0.257, 0.665, 0.19),
				Vector3(x * 0.257, 0.67, 0.12),
				Vector3(x * 0.257, 0.67, -0.2),
				Vector3(x * 0.252, 0.67, -0.27),
			]
		)
		geometry.tube(frame, legs, 0.012)
		(
			geometry
			. tube(
				frame,
				PackedVector3Array(
					[
						Vector3(x * 0.25, 0.0, -0.3),
						Vector3(x * 0.245, 0.45, -0.25),
						Vector3(x * 0.24, 0.98, -0.292),
					]
				),
				0.012
			)
		)
		geometry.rounded_box(
			white,
			Transform3D(Basis(), Vector3(x * 0.257, 0.688, -0.03)),
			Vector3(0.05, 0.024, 0.34),
			0.01
		)
	for z: float in [0.23, -0.25]:
		geometry.tube(
			frame, PackedVector3Array([Vector3(-0.25, 0.42, z), Vector3(0.25, 0.42, z)]), 0.012
		)
	return geometry


## A towel of the tournament folded in four, its logo on top. The layers are soft: a little askew,
## thinner towards their ends, and round where the cloth is folded.
func _towel() -> FlatGeometry:
	var geometry := FlatGeometry.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for layer in 4:
		var askew: float = rng.randf_range(-0.02, 0.02)
		var shift := Vector2(rng.randf_range(-0.006, 0.006), rng.randf_range(-0.008, 0.008))
		var middle: float = TOWEL_LAYER * (layer + 0.5)
		var rows: Array[PackedVector3Array] = []
		var uvs: Array[PackedVector2Array] = []
		for i in 25:
			var x: float = lerpf(-1.0, 1.0, i / 24.0)
			var thin: float = pow(maxf(1.0 - pow(absf(x), 14.0), 0.0), 0.5)
			var row := PackedVector3Array()
			var row_uvs := PackedVector2Array()
			for point in FlatGeometry.rounded_outline(Vector2(0.2, TOWEL_LAYER * 0.56), 5.0, 40):
				var ripple: float = (
					0.0018 * sin(x * 9.0 + layer * 2.0) * sin(point.x * 31.0 + layer)
				)
				var sag: float = -0.007 * pow(absf(x), 4.0) * (layer / 3.0)
				var place := Vector3(
					x * TOWEL_WIDTH * 0.5 + shift.x,
					middle + point.y * thin + ripple + sag,
					point.x + shift.y + 0.002 * sin(x * 7.0 + layer * 3.0)
				)
				row.append(place.rotated(Vector3.UP, askew))
				# The part of the towel with the logo lies on top
				row_uvs.append(Vector2(x * 0.5 + 0.5, 0.785 + point.x * 0.95))
			rows.append(row)
			uvs.append(row_uvs)
		geometry.sheet(_materials["towel"], rows, uvs)
	return geometry


## A towel hanging over a chair's back: its origin is where it lies on the back's top edge. The
## cloth falls in soft folds, deeper towards its hem.
func _hanging_towel() -> FlatGeometry:
	var geometry := FlatGeometry.new()
	var hang := Vector2(0.44, 0.62)
	var rows: Array[PackedVector3Array] = []
	var uvs: Array[PackedVector2Array] = []
	var steps: int = 44
	var length: float = hang.x + hang.y
	for i in steps + 1:
		# Along the towel, from the hem behind the chair over the back to the hem in front
		var along: float = lerpf(-hang.x, hang.y, float(i) / steps)
		var side: float = clampf(along / 0.03, -1.0, 1.0)
		var down: float = maxf(absf(along) - 0.03, 0.0)
		var row := PackedVector3Array()
		var row_uvs := PackedVector2Array()
		for j in 33:
			var across: float = lerpf(-1.0, 1.0, j / 32.0)
			var fold: float = sin(across * 7.0 + 0.6 + side) + 0.5 * sin(across * 13.0 + side * 2.0)
			var depth: float = 0.011 * smoothstep(0.0, 0.5, down)
			# In front it follows the back's lean and lies on the seat's side of it
			var lean: float = 0.1 * down * (1.0 if side > 0.0 else 0.35)
			var z: float = (0.03 + depth * fold) * side + lean
			var y: float = -down - 0.012 * (1.0 - cos(side * PI * 0.5)) - 0.006 * across * down
			var width: float = TOWEL_WIDTH * 0.5 * (1.0 - 0.06 * smoothstep(0.0, 0.6, down))
			row.append(Vector3(across * width, y, z))
			row_uvs.append(Vector2(across * 0.5 + 0.5, (along + hang.x) / length))
		rows.append(row)
		uvs.append(row_uvs)
	geometry.sheet(_materials["towel"], rows, uvs)
	return geometry


## An evian bottle: a pale blue ribbed body with a pink label and cap.
func _water_bottle() -> FlatGeometry:
	var geometry := FlatGeometry.new()
	var body := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.027, 0.0), Vector2(0.033, 0.006)])
	for i in 6:
		body.append(Vector2(0.0335 if i % 2 == 0 else 0.0315, 0.016 + i * 0.01))
	(
		body
		. append_array(
			PackedVector2Array(
				[
					Vector2(0.0335, 0.075),
					Vector2(0.0335, 0.15),
					Vector2(0.031, 0.168),
					Vector2(0.024, 0.19),
					Vector2(0.015, 0.206),
					Vector2(0.0125, 0.213),
					Vector2(0.0125, 0.222),
				]
			)
		)
	)
	geometry.turned(_materials["bottle"], Vector3.ZERO, body, ROUND_SIDES)
	for band: Array in [
		[
			Vector2(0.0338, 0.078),
			Vector2(0.0345, 0.08),
			Vector2(0.0345, 0.145),
			Vector2(0.0338, 0.147)
		],
		[Vector2(0.0145, 0.22), Vector2(0.0152, 0.222), Vector2(0.015, 0.238), Vector2(0.0, 0.241)],
	]:
		geometry.turned(
			_materials["bottle_label"], Vector3.ZERO, PackedVector2Array(band), ROUND_SIDES
		)
	return geometry


## A racket bag lying along x, soft and round at its ends. The upper part is the body, the end panel
## and a slanted stripe are in the accent color, the bottom is black; with zips along both sides,
## a pocket on each side, two handles held together by a grip, and the straps to carry it.
## The surfaces are the body, the accent and the black trim, in this order (see TennisBag).
func _tennis_bag() -> FlatGeometry:
	var geometry := FlatGeometry.new()
	var body: Material = _materials["bag_body"]
	var accent: Material = _materials["bag_accent"]
	var trim: Material = _materials["black"]
	var rows: Array[PackedVector3Array] = []
	for i in BAG_RINGS + 1:
		var row := PackedVector3Array()
		for j in BAG_SIDES + 1:
			row.append(_bag_point(lerpf(-1.0, 1.0, float(i) / BAG_RINGS), TAU * j / BAG_SIDES, 1.0))
		rows.append(row)
	# So that the surfaces come in the right order
	geometry.sheet(
		body, [rows[BAG_RINGS / 2], rows[BAG_RINGS / 2 + 1]] as Array[PackedVector3Array]
	)
	geometry.sheet(
		body,
		rows,
		[],
		func(ring: int, side: int) -> Material:
			var x: float = lerpf(-1.0, 1.0, (ring + 0.5) / BAG_RINGS)
			var height: float = sin(TAU * (side + 0.5) / BAG_SIDES)
			if height < -0.6:
				return trim
			var slant: float = x + height * 0.09
			return accent if slant > 0.76 or (slant > 0.6 and slant < 0.68) else body
	)
	# Zips along both sides and over the pockets
	for side: float in [1.0, -1.0]:
		for zip: Array in [[0.62, -0.93, 0.93], [0.13, -0.5, 0.42]]:
			var path := PackedVector3Array()
			for i in 31:
				var angle: float = zip[0] if side > 0.0 else PI - zip[0]
				path.append(_bag_point(lerpf(zip[1], zip[2], i / 30.0), angle, 1.004))
			geometry.tube(trim, path, 0.0045, 6)
	# Handles from both sides over the top, and the grip around them
	for side: float in [1.0, -1.0]:
		var handle := PackedVector3Array()
		for i in 17:
			var t: float = lerpf(-1.0, 1.0, i / 16.0)
			var rise: float = 0.075 * pow(maxf(cos(t * PI * 0.5), 0.0), 0.55)
			var foot: Vector3 = _bag_point(0.34 * t, PI * 0.5 - side * 0.42, 1.0)
			var top := Vector3(foot.x, BAG_SIZE.z + rise - 0.01, side * 0.012)
			handle.append(foot.lerp(top, smoothstep(0.0, 0.05, rise)))
		geometry.tube(trim, handle, 0.009, 8)
	geometry.rounded_box(
		accent,
		Transform3D(Basis(), Vector3(0.0, BAG_SIZE.z + 0.063, 0.0)),
		Vector3(0.11, 0.03, 0.05),
		0.012
	)
	# Shoulder strap lying over the bag's far side
	var strap: Array[PackedVector3Array] = []
	for i in 25:
		var t: float = i / 24.0
		var x: float = lerpf(-0.8, 0.5, t)
		var angle: float = PI * 0.5 + 0.35 + 0.75 * sin(t * PI)
		(
			strap
			. append(
				PackedVector3Array(
					[
						_bag_point(x, angle - 0.11, 1.012),
						_bag_point(x, angle, 1.05),
						_bag_point(x, angle + 0.11, 1.012),
					]
				)
			)
		)
	geometry.sheet(trim, strap)
	return geometry


## A point on the bag: `along` its length (-1 to 1) and at `angle` around it (0 to the front, a
## quarter turn up), `scale` times as far out.
func _bag_point(along: float, angle: float, scale: float) -> Vector3:
	var end: float = absf(along)
	# Full in the middle, a little lower towards the ends, which are round
	var fill: float = pow(maxf(1.0 - pow(end, 7.0), 0.0), 0.42) * (1.0 - 0.1 * end * end)
	var direction := Vector2(cos(angle), sin(angle))
	var reach: float = pow(pow(absf(direction.x), 3.2) + pow(absf(direction.y), 3.2), -1.0 / 3.2)
	var pocket: float = (
		0.016
		* smoothstep(0.62, 0.5, absf(along + 0.04))
		* smoothstep(0.35, 0.15, absf(direction.y + 0.22))
		* signf(direction.x)
	)
	# The cloth gives between the rackets inside
	var sag: float = 1.0 - 0.018 * maxf(direction.y, 0.0) * (1.0 + sin(along * 8.0))
	var across: float = direction.x * reach * BAG_SIZE.y * 0.5 * fill * scale + pocket * fill
	var up: float = direction.y * reach * BAG_SIZE.z * 0.5 * fill * scale * sag
	# Lies on its flat bottom
	return Vector3(
		along * BAG_SIZE.x * 0.5, maxf(up, -BAG_SIZE.z * 0.47 * fill) + BAG_SIZE.z * 0.5, across
	)


## A photographer's place: a stool, and a camera with a long white lens held at chest height
## towards the court on a monopod.
func _photographer() -> FlatGeometry:
	var geometry := _operator_stool()
	var body := Vector3(0.0, 1.0, 0.42)
	geometry.box(_materials["black"], Transform3D(Basis(), body), Vector3(0.14, 0.13, 0.12))
	# The lens gets wider towards its hood
	for part: Array in [
		[_materials["black"], 0.05, 0.12, 0.04],
		[_materials["lens"], 0.12, 0.24, 0.045],
		[_materials["lens"], 0.24, 0.36, 0.055],
		[_materials["black"], 0.36, 0.48, 0.064],
	]:
		geometry.extrusion(
			part[0],
			_materials["black"],
			Transform3D(Basis(), body + Vector3.BACK * (part[1] + part[2]) * 0.5),
			FlatGeometry.circle_outline(Vector2.ONE * part[3], 12),
			part[2] - part[1]
		)
	geometry.beam(
		_materials["black"], body + Vector3.BACK * 0.2, Vector3(body.x, 0.0, body.z + 0.2), 0.025
	)
	return geometry


## The stool a photographer or TV camera operator sits on.
func _operator_stool() -> FlatGeometry:
	var geometry := FlatGeometry.new()
	geometry.box(
		_materials["dark_steel"],
		Transform3D(Basis(), Vector3(0.0, 0.21, -0.05)),
		Vector3(0.34, 0.42, 0.34)
	)
	return geometry
