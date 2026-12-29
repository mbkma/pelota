## Builds the stadium of a small tour event in the middle of a town (see VenueBuilder): a single
## bowl of fifteen rows on scaffolding, a canvas roof over the seats on one side, light masts, a
## ring of pennants, and the town's houses and trees behind.
class_name TownBuilder
extends VenueBuilder

const RIM_WALL_TOP: float = 6.8
## The canvas roof over the seats: inner and outer offset, and height over the seats' back
const CANVAS: Vector2 = Vector2(8.0, 16.5)
const CANVAS_HEIGHT: float = 9.6
const MASTS: Vector3 = Vector3(30.0, 22.0, 36.0)
const HOUSES: int = 34


func _plan() -> void:
	folder = "res://scenes/environments/venues/town/"
	stadium_name = "Town"
	corner_radius = 3.0
	corner_facets = 3
	shade_seed = 250
	facade = 16.4


func _plan_courtside(courtside: ArthurAsheCourtside) -> void:
	courtside.wall_logos = [
		&"us_open_finals", &"jp_morgan", &"chase", &"emirates", &"american_express"
	]
	courtside.right_board_logos = [
		&"wilson", &"us_open", &"evian", &"usopen_org", &"deloitte", &"us_open", &"chubb"
	]
	courtside.left_board_logos = [
		&"chubb", &"usopen_org", &"argenx", &"us_open", &"fage", &"usopen_org", &"wilson"
	]


func _build_levels(geometry: FlatGeometry) -> void:
	shape.ring_wall(
		geometry, materials["fascia"], CROSS_AISLE_BACK, CROSS_AISLE_HEIGHT, RIM_WALL_TOP, true
	)


func _build_roof(geometry: FlatGeometry) -> void:
	for edge in shape.edge_count():
		if not shape.is_long_side(edge) or shape.outward(edge).x < 0.0:
			continue
		var bays: int = 9
		for i in bays + 1:
			var share: float = lerpf(0.06, 0.94, float(i) / bays)
			var foot: Vector2 = shape.on_edge(edge, share, CANVAS.y)
			var tip: Vector2 = shape.on_edge(edge, share, CANVAS.x)
			var top := Vector3(foot.x, CANVAS_HEIGHT + 1.6, foot.y)
			geometry.beam(materials["steel"], Vector3(foot.x, 0.0, foot.y), top, 0.22)
			geometry.beam(materials["steel"], top, Vector3(tip.x, CANVAS_HEIGHT, tip.y), 0.16)
			if i == bays:
				break
			# Each bay sags a little between its beams.
			var next: float = lerpf(0.06, 0.94, float(i + 1) / bays)
			var middle: float = (share + next) * 0.5
			for part: Vector2 in [Vector2(share, middle), Vector2(middle, next)]:
				var sag := Vector2(
					0.35 if part.x == middle else 0.0, 0.35 if part.y == middle else 0.0
				)
				geometry.quad(
					materials["membrane"],
					_canvas_point(edge, part.x, CANVAS.x, CANVAS_HEIGHT - sag.x),
					_canvas_point(edge, part.y, CANVAS.x, CANVAS_HEIGHT - sag.y),
					_canvas_point(edge, part.y, CANVAS.y, CANVAS_HEIGHT + 1.5 - sag.y),
					_canvas_point(edge, part.x, CANVAS.y, CANVAS_HEIGHT + 1.5 - sag.x),
					Vector3.UP
				)


func _canvas_point(edge: int, share: float, d: float, height: float) -> Vector3:
	var at: Vector2 = shape.on_edge(edge, share, d)
	return Vector3(at.x, height, at.y)


## Scaffolding covered with canvas, up to the rim.
func _build_facade(geometry: FlatGeometry) -> void:
	shape.ring_floor(
		geometry, materials["concrete"], CROSS_AISLE_BACK, facade, CROSS_AISLE_HEIGHT - 0.1, false
	)
	shape.ring_floor(geometry, materials["fascia"], CROSS_AISLE_BACK, facade, RIM_WALL_TOP)
	shape.ring_wall(geometry, materials["tier_wall"], facade, 1.0, RIM_WALL_TOP, false)
	for edge in shape.edge_count():
		var posts: int = maxi(1, roundi(shape.edge_length(edge, facade) / 2.6))
		for i in posts:
			var at: Vector2 = shape.on_edge(edge, float(i) / posts, facade + 0.12)
			var foot := Vector3(at.x, 0.0, at.y)
			geometry.beam(materials["steel"], foot, foot + Vector3.UP * RIM_WALL_TOP, 0.1)
			if i % 3 == 0:
				var pole: Vector3 = foot + Vector3.UP * RIM_WALL_TOP
				geometry.beam(materials["steel"], pole, pole + Vector3.UP * 2.6, 0.05)
				var along := Vector3(shape.directions[edge].x, 0.0, shape.directions[edge].y)
				geometry.polygon(
					materials["pennant"],
					[
						pole + Vector3.UP * 2.6,
						pole + Vector3.UP * 1.8,
						pole + Vector3.UP * 2.1 + along * 1.4
					],
					shape.outward(edge)
				)


func _build_surroundings() -> void:
	var geometry := FlatGeometry.new()
	var scenery := VenueScenery.new(geometry, materials)
	add_masts(scenery, MASTS, Vector2i(5, 3))
	var rng := RandomNumberGenerator.new()
	rng.seed = shade_seed
	var walls: Array[Color] = [
		Color.WHITE, Color(1.0, 0.86, 0.66), Color(0.95, 0.74, 0.6), Color(0.82, 0.86, 0.88)
	]
	for i in HOUSES:
		var angle: float = TAU * i / HOUSES
		var out := Vector2(cos(angle) * 72.0, sin(angle) * 82.0)
		out *= rng.randf_range(0.96, 1.12)
		var size := Vector3(
			rng.randf_range(11.0, 15.5), rng.randf_range(8.0, 14.5), rng.randf_range(10.0, 13.0)
		)
		scenery.house(
			out, size, atan2(-out.x, -out.y), "plaster", walls[rng.randi_range(0, walls.size() - 1)]
		)
	# The church
	var church := Vector2(-52.0, -112.0)
	scenery.house(church, Vector3(14.0, 14.0, 30.0), 0.4, "plaster", Color.WHITE)
	var tower := Vector3(church.x + 9.0, 0.0, church.y + 14.0)
	geometry.box(
		materials["plaster"],
		Transform3D(Basis(), tower + Vector3.UP * 15.0),
		Vector3(7.0, 30.0, 7.0)
	)
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		geometry.polygon(
			materials["roof_tiles"],
			[
				tower + turn * Vector3(-3.9, 30.0, 3.9),
				tower + turn * Vector3(3.9, 30.0, 3.9),
				tower + Vector3.UP * 44.0
			],
			turn * Vector3(0.0, 0.3, 1.0)
		)
	_add_mesh("Grounds", geometry)
	add_trees(
		VenueScenery.tree_places(
			80, Vector2(30.0, 39.0), 1.5, 22.0, rng, func(_at: Vector2) -> bool: return true
		)
	)


func _video_boards() -> Array[Dictionary]:
	return [
		corner_board(0, 15.0, 9.6, Vector2(6.0, 3.4)), corner_board(2, 15.0, 9.6, Vector2(6.0, 3.4))
	]


func _build_signs(geometry: FlatGeometry) -> void:
	ring_logos(
		geometry,
		[&"jp_morgan", &"us_open", &"usopen_org", &"us_open"],
		CROSS_AISLE_BACK,
		(CROSS_AISLE_HEIGHT + RIM_WALL_TOP) * 0.5,
		0.55,
		11.0
	)
