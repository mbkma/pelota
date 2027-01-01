## Builds the look of the court as at the US Open (COURT_MODEL_PATH): the blue hard court with
## its lines, the singles net between posts inside the doubles alleys (no singles sticks), with
## its white tape, center strap and Cadillac crests, and the slogan painted on the surround. It
## is only the look: the court's regions and the net's collision are in the court scene, and
## the ball's flight over the net is computed by the ball, whose cord height the net follows
## (Ball.net_height). Run it after changing it:
##
##     godot --headless --path . -s res://scenes/court/court_model_builder.gd
class_name CourtModelBuilder
extends SceneTree

const COURT_MODEL_PATH: String = "res://scenes/court/court_model.tscn"
const MESH_PATH: String = "res://scenes/court/court_model.res"
## The net is a mesh of its own, lit by the light probes: it is too fine for the baked light, which
## has to be baked again only after the court itself changed.
const NET_MESH_PATH: String = "res://scenes/court/net_model.res"
## The court's materials: the painted acrylic of the court and of its lines (see
## hard_court.gdshader), the net and its posts and tape
const MATERIAL_FOLDER: String = "res://scenes/court/materials/"

## Half size (m) of the doubles court (x) and of its length (z), and the singles court's half
## width, to the lines' outer edges
const DOUBLES_HALF_WIDTH: float = 5.485
const HALF_LENGTH: float = 11.885
const SINGLES_HALF_WIDTH: float = 4.115
## Service lines' distance from the net, and the lines' widths (baselines are wider)
const SERVICE_LINE: float = 6.4
const LINE_WIDTH: float = 0.05
const BASELINE_WIDTH: float = 0.1
const CENTER_MARK_LENGTH: float = 0.1
## Net posts: x of their middle and height (see Ball.NET_HALF_WIDTH and NET_POST_HEIGHT)
const POST: Vector2 = Vector2(Ball.NET_HALF_WIDTH, Ball.NET_POST_HEIGHT)
## Height of the white tape over the cord, and the net's thickness
const TAPE_HEIGHT: float = 0.065
const NET_HALF_THICKNESS: float = 0.017
## Points around the padded tape
const TAPE_SIDES: int = 14
## Segments the net's sagging top is made of, and rows of the mesh, which gives when a ball strikes
## it (see net.gdshader)
const NET_SEGMENTS: int = 96
const NET_ROWS: int = 8
## Size (m) of a texel of the baked light: the sharp shadows are not in it
const LIGHTMAP_TEXEL_SIZE: float = 0.25

var _materials: Dictionary[String, Material] = {}


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	_materials = MaterialLibrary.load_folder(MATERIAL_FOLDER)
	_materials["logos"] = UsOpenLogos.MATERIAL
	_materials["logos_cut_out"] = UsOpenLogos.MATERIAL_CUT_OUT

	var geometry := FlatGeometry.new()
	_build_surface(geometry)
	var net_geometry := FlatGeometry.new()
	_build_net(net_geometry)

	var mesh: ArrayMesh = geometry.to_mesh(LIGHTMAP_TEXEL_SIZE)
	ResourceSaver.save(mesh, MESH_PATH, ResourceSaver.FLAG_COMPRESS)
	mesh.take_over_path(MESH_PATH)
	var model := MeshInstance3D.new()
	model.name = "CourtModel"
	model.mesh = mesh
	var net_mesh: ArrayMesh = net_geometry.to_mesh()
	ResourceSaver.save(net_mesh, NET_MESH_PATH, ResourceSaver.FLAG_COMPRESS)
	net_mesh.take_over_path(NET_MESH_PATH)
	var net := MeshInstance3D.new()
	net.name = "Net"
	net.mesh = net_mesh
	net.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	model.add_child(net)
	net.owner = model
	var scene := PackedScene.new()
	scene.pack(model)
	ResourceSaver.save(scene, COURT_MODEL_PATH)
	model.free()
	quit()


## The blue court, its lines, and the slogan painted on the green beside the near half.
func _build_surface(geometry: FlatGeometry) -> void:
	_rectangle(
		geometry,
		"court",
		Vector2(-DOUBLES_HALF_WIDTH, -HALF_LENGTH),
		Vector2(DOUBLES_HALF_WIDTH, HALF_LENGTH),
		0.0
	)
	var lines: Array[Rect2] = []
	for side: float in [-1.0, 1.0]:
		# Baselines and center marks, service lines, sidelines
		lines.append(
			_span(
				-DOUBLES_HALF_WIDTH,
				DOUBLES_HALF_WIDTH,
				side * HALF_LENGTH,
				side * (HALF_LENGTH - BASELINE_WIDTH)
			)
		)
		lines.append(
			_span(
				-LINE_WIDTH * 0.5,
				LINE_WIDTH * 0.5,
				side * (HALF_LENGTH - BASELINE_WIDTH),
				side * (HALF_LENGTH - BASELINE_WIDTH - CENTER_MARK_LENGTH)
			)
		)
		lines.append(
			_span(
				-SINGLES_HALF_WIDTH,
				SINGLES_HALF_WIDTH,
				side * (SERVICE_LINE - LINE_WIDTH * 0.5),
				side * (SERVICE_LINE + LINE_WIDTH * 0.5)
			)
		)
		for half_width: float in [DOUBLES_HALF_WIDTH, SINGLES_HALF_WIDTH]:
			lines.append(
				_span(
					side * half_width, side * (half_width - LINE_WIDTH), -HALF_LENGTH, HALF_LENGTH
				)
			)
	lines.append(
		_span(
			-LINE_WIDTH * 0.5,
			LINE_WIDTH * 0.5,
			-SERVICE_LINE - LINE_WIDTH * 0.5,
			SERVICE_LINE + LINE_WIDTH * 0.5
		)
	)
	for line in lines:
		_rectangle(geometry, "line", line.position, line.end, 0.002)
	UsOpenLogos.add_flat(
		geometry,
		_materials["logos"],
		&"healthiest_sport",
		Vector3(8.6, 0.003, 4.2),
		Vector3.FORWARD,
		1.25,
		Color(1.0, 1.0, 1.0, 0.85)
	)


## The net: posts, the mesh with its white tape over the sagging cord, the
## center strap, the bands along its ends and foot, and a Cadillac crest near each end.
func _build_net(geometry: FlatGeometry) -> void:
	var half: float = NET_HALF_THICKNESS
	_build_posts(geometry)
	_build_net_signs(geometry)
	for i in NET_SEGMENTS:
		var x0: float = lerpf(-POST.x + 0.05, POST.x - 0.05, float(i) / NET_SEGMENTS)
		var x1: float = lerpf(-POST.x + 0.05, POST.x - 0.05, float(i + 1) / NET_SEGMENTS)
		var top0: float = _cord(x0)
		var top1: float = _cord(x1)
		# Mesh, both sides showing (the shader draws both faces)
		for row in NET_ROWS:
			var low: float = float(row) / NET_ROWS
			var high: float = float(row + 1) / NET_ROWS
			var corners := PackedVector2Array(
				[
					Vector2(x0, (top0 - TAPE_HEIGHT) * low),
					Vector2(x1, (top1 - TAPE_HEIGHT) * low),
					Vector2(x1, (top1 - TAPE_HEIGHT) * high),
					Vector2(x0, (top0 - TAPE_HEIGHT) * high),
				]
			)
			geometry.quad(
				_materials["net"],
				Vector3(corners[0].x, corners[0].y, 0.0),
				Vector3(corners[1].x, corners[1].y, 0.0),
				Vector3(corners[2].x, corners[2].y, 0.0),
				Vector3(corners[3].x, corners[3].y, 0.0),
				Vector3.BACK,
				Color.WHITE,
				corners
			)
		# A band along the net's foot
		for face: float in [-1.0, 1.0]:
			geometry.quad(
				_materials["post"],
				Vector3(x0, 0.0, face * half * 0.4),
				Vector3(x1, 0.0, face * half * 0.4),
				Vector3(x1, 0.045, face * half * 0.4),
				Vector3(x0, 0.045, face * half * 0.4),
				Vector3(0.0, 0.0, face)
			)
	_build_tape(geometry)
	# Center strap holding the cord down, over the tape, with its buckle near the ground
	geometry.rounded_box(
		_materials["net_tape"],
		Transform3D(Basis(), Vector3(0.0, Ball.NET_CENTER_HEIGHT * 0.5, 0.0)),
		Vector3(0.05, Ball.NET_CENTER_HEIGHT + 0.006, half * 2.0 + 0.01),
		0.005
	)
	geometry.rounded_box(
		_materials["post"],
		Transform3D(Basis(), Vector3(0.0, 0.13, 0.0)),
		Vector3(0.062, 0.03, half * 2.0 + 0.018),
		0.005
	)


## The posts with the winch that tightens the cord, and the dark bands along the net's ends.
func _build_posts(geometry: FlatGeometry) -> void:
	var half: float = NET_HALF_THICKNESS
	for side: float in [-1.0, 1.0]:
		var post := Vector3(side * POST.x, 0.0, 0.0)
		geometry.rounded_box(
			_materials["post"],
			Transform3D(Basis(), post + Vector3.UP * POST.y * 0.5),
			Vector3(0.1, POST.y, 0.1),
			0.008
		)
		geometry.rounded_box(
			_materials["post"],
			Transform3D(Basis(), post + Vector3.UP * (POST.y + 0.015)),
			Vector3(0.12, 0.03, 0.12),
			0.01
		)
		# The winch that tightens the cord
		geometry.rounded_box(
			_materials["post"],
			Transform3D(Basis(), post + Vector3(side * 0.08, 0.85, 0.0)),
			Vector3(0.07, 0.12, 0.08),
			0.012
		)
		# Dark band along the net's end at the post
		var end: float = side * (POST.x - 0.07)
		geometry.box(
			_materials["post"],
			Transform3D(Basis(), Vector3(end, _cord(end) * 0.5, 0.0)),
			Vector3(0.05, _cord(end), half * 2.2)
		)


## A crest on the net near each post, on both faces.
func _build_net_signs(geometry: FlatGeometry) -> void:
	var half: float = NET_HALF_THICKNESS
	for side: float in [-1.0, 1.0]:
		for face: float in [-1.0, 1.0]:
			UsOpenLogos.add(
				geometry,
				_materials["logos_cut_out"],
				&"cadillac_crest",
				Vector3(side * 4.55, 0.66, face * (half + 0.004)),
				Vector3(0.0, 0.0, face),
				0.3
			)


## The padded white tape around the cord: round on top, closing on the mesh below.
func _build_tape(geometry: FlatGeometry) -> void:
	var rows: Array[PackedVector3Array] = []
	for i in NET_SEGMENTS + 1:
		var x: float = lerpf(-POST.x + 0.05, POST.x - 0.05, float(i) / NET_SEGMENTS)
		var middle: float = _cord(x) - TAPE_HEIGHT * 0.5
		var row := PackedVector3Array()
		for point in FlatGeometry.rounded_outline(
			Vector2(NET_HALF_THICKNESS, TAPE_HEIGHT * 0.5), 2.6, TAPE_SIDES
		):
			var narrow: float = remap(point.y, -TAPE_HEIGHT * 0.5, 0.0, 0.45, 1.0)
			row.append(Vector3(x, middle + point.y, point.x * minf(narrow, 1.0)))
		rows.append(row)
	geometry.sheet(_materials["net_tape"], rows)


## Height of the net's top at `x`, where the ball meets the cord.
func _cord(x: float) -> float:
	return Ball.net_height(x)


## A flat rectangle on the ground from `from` to `to` (x, z) at `height`.
func _rectangle(
	geometry: FlatGeometry, material: String, from: Vector2, to: Vector2, height: float
) -> void:
	geometry.quad(
		_materials[material],
		Vector3(from.x, height, from.y),
		Vector3(to.x, height, from.y),
		Vector3(to.x, height, to.y),
		Vector3(from.x, height, to.y),
		Vector3.UP
	)


## The rectangle between x `x0` and `x1` and z `z0` and `z1`, in any order.
func _span(x0: float, x1: float, z0: float, z1: float) -> Rect2:
	var from := Vector2(minf(x0, x1), minf(z0, z1))
	return Rect2(from, Vector2(maxf(x0, x1), maxf(z0, z1)) - from)
