## Builds what stands on the court at Roland-Garros in place of the US Open's things (see
## Venue.props_path), into its own folder, under the file names of the meshes they replace: the net
## between wooden posts, the umpire's green tower with brown steps up its front, the players'
## terracotta benches and the green boxes beside them. Run it after changing it:
##
##     godot --headless --path . \
##         -s res://scenes/environments/venues/roland_garros/props/roland_garros_props_builder.gd
class_name RolandGarrosPropsBuilder
extends CourtModelBuilder

const FOLDER: String = "res://scenes/environments/venues/roland_garros/props/"
## The umpire's tower seen from the side (z, y): its foot and its top
const TOWER_FOOT: Vector2 = Vector2(-0.55, 0.85)
const TOWER_TOP: Vector2 = Vector2(-0.42, 0.3)
const TOWER_HEIGHT: float = 1.52
const TOWER_HALF_WIDTH: float = 0.4
## The open shelf in the tower: its lower and upper edge
const SHELF: Vector2 = Vector2(1.0, 1.24)
const SEAT_HEIGHT: float = UmpireChairBuilder.SEAT_HEIGHT


func _build() -> void:
	_materials = MaterialLibrary.load_folder(MATERIAL_FOLDER)
	_materials.merge(MaterialLibrary.load_folder(FOLDER + "materials/"))
	_materials["black"] = load("res://scenes/environments/us_open/materials/black.tres")
	_materials["logos"] = UsOpenLogos.MATERIAL
	var net := FlatGeometry.new()
	_build_net(net)
	_save("net_model", net)
	_save("umpire_chair", _umpire_chair())
	_save("bench_box", _bench())
	_save("bench_chair", _bench_seat())
	_save("cooler", _sponsor_box(Vector3(0.95, 0.72, 0.75), 0.0, &"evian", 0.17))
	_save("net_box", _sponsor_box(Vector3(0.95, 0.5, 0.5), 0.09, &"wilson", 0.16))
	# There are no mats on the clay.
	ResourceSaver.save(ArrayMesh.new(), FOLDER + "bench_mat.res")
	quit()


func _save(mesh_name: String, geometry: FlatGeometry) -> void:
	ResourceSaver.save(geometry.to_mesh(), FOLDER + mesh_name + ".res", ResourceSaver.FLAG_COMPRESS)


## Square wooden posts with a brown winch.
func _build_posts(geometry: FlatGeometry) -> void:
	for side: float in [-1.0, 1.0]:
		var post := Vector3(side * POST.x, 0.0, 0.0)
		geometry.rounded_box(
			_materials["wood"],
			Transform3D(Basis(), post + Vector3.UP * (POST.y + 0.03) * 0.5),
			Vector3(0.13, POST.y + 0.03, 0.13),
			0.01
		)
		geometry.rounded_box(
			_materials["brown"],
			Transform3D(Basis(), post + Vector3(side * 0.085, 0.86, 0.0)),
			Vector3(0.05, 0.14, 0.07),
			0.012
		)
		geometry.tube(
			_materials["brown"],
			PackedVector3Array(
				[post + Vector3(side * 0.1, 0.86, 0.0), post + Vector3(side * 0.16, 0.86, 0.0)]
			),
			0.012
		)
		# The net is laced to the post.
		var end: float = side * (POST.x - 0.075)
		geometry.box(
			_materials["net_tape"],
			Transform3D(Basis(), Vector3(end, _cord(end) * 0.5, 0.0)),
			Vector3(0.03, _cord(end), NET_HALF_THICKNESS * 1.6)
		)


## The tournament's emblem, large, near each post; each face shows from its own side only.
func _build_net_signs(geometry: FlatGeometry) -> void:
	for side: float in [-1.0, 1.0]:
		for face: float in [-1.0, 1.0]:
			UsOpenLogos.add(
				geometry,
				_materials["net_sign"],
				&"cadillac_crest",
				Vector3(side * 4.5, 0.5, face * (NET_HALF_THICKNESS + 0.004)),
				Vector3(0.0, 0.0, face),
				0.56
			)


## The umpire's chair, facing +Z like the US Open's (see UmpireChairBuilder): a solid green tower
## that is wider at its foot, steps up its sloping front, and a brown seat under a small shade.
func _umpire_chair() -> FlatGeometry:
	var geometry := FlatGeometry.new()
	var green: Material = _materials["green"]
	var brown: Material = _materials["brown"]
	_tower_part(geometry, green, 0.0, SHELF.x, TOWER_HALF_WIDTH)
	_tower_part(geometry, green, SHELF.y, TOWER_HEIGHT, TOWER_HALF_WIDTH)
	_tower_part(geometry, _materials["black"], SHELF.x, SHELF.y, TOWER_HALF_WIDTH - 0.1)
	for side: float in [-1.0, 1.0]:
		var x: float = side * TOWER_HALF_WIDTH
		# Rails up the front and the back's edges
		geometry.beam(
			brown,
			Vector3(x, 0.0, TOWER_FOOT.y + 0.02),
			Vector3(x, TOWER_HEIGHT + 0.1, TOWER_TOP.y + 0.0),
			0.06
		)
		geometry.beam(
			green, Vector3(x * 0.95, 0.0, -0.52), Vector3(x * 0.95, TOWER_HEIGHT, -0.4), 0.06
		)
		var facing := Vector3(side, 0.0, 0.0)
		UsOpenLogos.add(
			geometry,
			_materials["logos"],
			&"polo",
			Vector3(x + side * 0.004, 0.46, 0.06),
			facing,
			0.24
		)
		UsOpenLogos.add(
			geometry,
			_materials["logos"],
			&"polo",
			Vector3(x + side * 0.004, 1.38, -0.05),
			facing,
			0.13
		)
	for step in 4:
		var height: float = 0.27 + step * 0.27
		geometry.rounded_box(
			brown,
			Transform3D(Basis(), Vector3(0.0, height, _front(height) + 0.1)),
			Vector3(0.74, 0.035, 0.24),
			0.008
		)
	_umpire_seat(geometry)
	return geometry


## Where the tower's sloping front is at `height` (z).
func _front(height: float) -> float:
	return lerpf(TOWER_FOOT.y, TOWER_TOP.y, height / TOWER_HEIGHT)


func _back(height: float) -> float:
	return lerpf(TOWER_FOOT.x, TOWER_TOP.x, height / TOWER_HEIGHT)


func _tower_part(
	geometry: FlatGeometry, material: Material, low: float, high: float, half_width: float
) -> void:
	# The extrusion runs along its z axis, which lies across the tower.
	var outline := PackedVector2Array(
		[
			Vector2(-_back(low), low),
			Vector2(-_front(low), low),
			Vector2(-_front(high), high),
			Vector2(-_back(high), high)
		]
	)
	var place := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	geometry.extrusion(material, material, place, outline, half_width * 2.0)


## The seat on the tower, the rest for the feet, the desk with the microphone and the shade.
func _umpire_seat(geometry: FlatGeometry) -> void:
	var brown: Material = _materials["brown"]
	var green: Material = _materials["dark_green"]
	var black: Material = _materials["black"]
	geometry.rounded_box(
		brown,
		Transform3D(Basis(), Vector3(0.0, SEAT_HEIGHT - 0.1, -0.05)),
		Vector3(0.78, 0.05, 0.72),
		0.012
	)
	geometry.rounded_box(
		green,
		Transform3D(Basis(), Vector3(0.0, SEAT_HEIGHT - 0.02, -0.05)),
		Vector3(0.55, 0.1, 0.5),
		0.03
	)
	geometry.rounded_box(
		brown,
		Transform3D(Basis(), Vector3(0.0, SEAT_HEIGHT - 0.55, 0.62)),
		Vector3(0.74, 0.04, 0.34),
		0.01
	)
	for side: float in [-1.0, 1.0]:
		var x: float = side * 0.37
		# The frame: legs, arm rests, and the poles of the back up to the shade
		geometry.beam(
			brown, Vector3(x, TOWER_HEIGHT, 0.25), Vector3(x, SEAT_HEIGHT + 0.27, 0.27), 0.045
		)
		geometry.beam(
			brown, Vector3(x, SEAT_HEIGHT - 0.1, 0.27), Vector3(x, SEAT_HEIGHT - 0.55, 0.76), 0.035
		)
		geometry.rounded_box(
			brown,
			Transform3D(Basis(), Vector3(x, SEAT_HEIGHT + 0.28, -0.06)),
			Vector3(0.08, 0.035, 0.7),
			0.012
		)
		geometry.beam(
			brown, Vector3(x, TOWER_HEIGHT, -0.36), Vector3(x, SEAT_HEIGHT + 1.42, -0.56), 0.045
		)
	geometry.rounded_box(
		green,
		Transform3D(Basis(Vector3.RIGHT, -0.13), Vector3(0.0, SEAT_HEIGHT + 0.42, -0.4)),
		Vector3(0.66, 0.6, 0.06),
		0.02
	)
	for height: float in [0.85, 1.12, 1.4]:
		var z: float = lerpf(-0.36, -0.56, (SEAT_HEIGHT + height - TOWER_HEIGHT) / 1.75)
		geometry.beam(
			brown,
			Vector3(-0.37, SEAT_HEIGHT + height, z),
			Vector3(0.37, SEAT_HEIGHT + height, z),
			0.035
		)
	# The shade is small and leans forward.
	geometry.rounded_box(
		green,
		Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0.0, SEAT_HEIGHT + 1.47, -0.2)),
		Vector3(0.86, 0.035, 0.74),
		0.012
	)
	var desk := Vector3(0.0, SEAT_HEIGHT + 0.31, 0.35)
	geometry.rounded_box(
		brown, Transform3D(Basis(Vector3.RIGHT, 0.2), desk), Vector3(0.78, 0.03, 0.24), 0.01
	)
	geometry.box(
		black,
		Transform3D(Basis(Vector3.RIGHT, -0.5), desk + Vector3(0.2, 0.08, 0.02)),
		Vector3(0.24, 0.16, 0.015)
	)
	(
		geometry
		. tube(
			black,
			PackedVector3Array(
				[
					desk + Vector3(-0.24, 0.0, 0.06),
					desk + Vector3(-0.24, 0.16, 0.1),
					desk + Vector3(-0.2, 0.27, 0.06),
					desk + Vector3(-0.13, 0.31, -0.03),
				]
			),
			0.008
		)
	)
	geometry.rounded_box(
		black,
		Transform3D(Basis(), desk + Vector3(-0.11, 0.31, -0.06)),
		Vector3(0.045, 0.045, 0.07),
		0.018
	)


## The players' terracotta bench, with ends that lean in.
func _bench() -> FlatGeometry:
	var geometry := FlatGeometry.new()
	var size := Vector3(1.7, 0.46, 0.56)
	_leaning_box(geometry, _materials["terracotta"], size, 0.1, 0.0)
	UsOpenLogos.add(
		geometry,
		_materials["logos"],
		&"polo",
		Vector3(0.0, 0.26, size.z * 0.5 + 0.004),
		Vector3.BACK,
		0.16
	)
	for side: float in [-1.0, 1.0]:
		_leaning_logo(geometry, &"polo", size, 0.1, side, 0.1)
	return geometry


## The seat beside it, with a back of brown slats.
func _bench_seat() -> FlatGeometry:
	var geometry := FlatGeometry.new()
	_leaning_box(geometry, _materials["terracotta"], Vector3(0.62, 0.43, 0.54), 0.05, 0.0)
	geometry.rounded_box(
		_materials["brown"],
		Transform3D(Basis(), Vector3(0.0, 0.455, 0.0)),
		Vector3(0.58, 0.05, 0.54),
		0.015
	)
	for x: float in [-0.25, 0.25]:
		geometry.beam(_materials["brown"], Vector3(x, 0.0, -0.28), Vector3(x, 1.09, -0.325), 0.045)
	for height: float in [0.68, 0.86, 1.04]:
		geometry.rounded_box(
			_materials["brown"],
			Transform3D(Basis(Vector3.RIGHT, -0.06), Vector3(0.0, height, -0.315)),
			Vector3(0.56, 0.12, 0.03),
			0.01
		)
	return geometry


## A green box of `size` whose ends lean in by `lean`, with a white panel on top and `logo` on its
## front and back.
func _sponsor_box(size: Vector3, lean: float, logo: StringName, logo_height: float) -> FlatGeometry:
	var geometry := FlatGeometry.new()
	_leaning_box(geometry, _materials["green"], size, lean, lean * 0.6)
	var middle := Vector3(0.0, size.y * 0.52, 0.0)
	for face: float in [-1.0, 1.0]:
		var z: float = face * (size.z * 0.5 - (lean * 0.6) * 0.3 + 0.01)
		UsOpenLogos.add(
			geometry,
			_materials["logos"],
			logo,
			middle + Vector3.BACK * z,
			Vector3(0.0, 0.0, face),
			logo_height
		)
	if lean == 0.0:
		for side: float in [-1.0, 1.0]:
			_leaning_logo(geometry, logo, size, 0.0, side, logo_height * 0.8)
	UsOpenLogos.add_flat(
		geometry,
		_materials["logos"],
		logo,
		Vector3(0.0, size.y + 0.004, 0.0),
		Vector3.FORWARD,
		logo_height * 0.8
	)
	return geometry


## A box whose top is `lean` shorter at each end (x) and `lean_z` at its front and back.
func _leaning_box(
	geometry: FlatGeometry, material: Material, size: Vector3, lean: float, lean_z: float
) -> void:
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		low.append(Vector3(corner.x * size.x * 0.5, 0.0, corner.y * size.z * 0.5))
		high.append(
			Vector3(corner.x * (size.x * 0.5 - lean), size.y, corner.y * (size.z * 0.5 - lean_z))
		)
	for i in 4:
		var next: int = (i + 1) % 4
		geometry.quad(material, low[i], low[next], high[next], high[i], low[i] + low[next])
	geometry.quad(material, high[0], high[1], high[2], high[3], Vector3.UP)


## `logo` on the end of a leaning box at `side` (x).
func _leaning_logo(
	geometry: FlatGeometry, logo: StringName, size: Vector3, lean: float, side: float, height: float
) -> void:
	var x: float = side * (size.x * 0.5 + 0.006)
	# The quad stands upright, so it has to be clear of the end's foot.
	if lean == 0.0:
		UsOpenLogos.add(
			geometry,
			_materials["logos"],
			logo,
			Vector3(x, size.y * 0.52, 0.0),
			Vector3(side, 0.0, 0.0),
			height
		)
		return
	var up := Vector3(-side * lean, size.y, 0.0).normalized()
	var right := Vector3(0.0, 0.0, -side)
	var center := Vector3(side * (size.x * 0.5 - lean * 0.5), size.y * 0.5, 0.0)
	center += right.cross(up).normalized() * 0.006
	var rect: Rect2 = UsOpenLogos.RECTS[logo]
	right *= height * UsOpenLogos.aspect(logo) * 0.5
	up *= height * 0.5
	geometry.quad(
		_materials["logos"],
		center - right - up,
		center + right - up,
		center + right + up,
		center - right + up,
		Vector3(side, 0.0, 0.0),
		Color.WHITE,
		PackedVector2Array(
			[
				Vector2(rect.position.x, rect.end.y),
				rect.end,
				Vector2(rect.end.x, rect.position.y),
				rect.position
			]
		)
	)
