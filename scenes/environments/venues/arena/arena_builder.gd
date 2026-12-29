## Builds the stadium of a Masters tournament (see VenueBuilder and RingBuilder): a big oval bowl of
## three tiers with a ring of boxes, and a wide roof that covers all but the court.
class_name ArenaBuilder
extends RingBuilder

const BOX_GLASS: float = 22.4
const BOX_HEIGHTS: Vector2 = Vector2(12.6, 15.4)
const TOP_PARAPET: Vector3 = Vector3(20.6, 15.4, 16.8)
const TOP_RIM: Vector2 = Vector2(36.0, 25.2)
const TOP_WALL: float = 27.0
## The roof: inner and outer offset; height at the inner edge and at its highest
const WIDE_ROOF: Vector2 = Vector2(17.0, 41.0)
const WIDE_ROOF_HEIGHTS: Vector2 = Vector2(33.0, 36.5)


func _plan() -> void:
	folder = "res://scenes/environments/venues/arena/"
	stadium_name = "Arena"
	corner_radius = 7.5
	corner_facets = 5
	shade_seed = 1000
	upper_tiers = [
		StadiumTier.new("second", 16.0, 0.82, 7, 8.3, 0.5, 0.01, BOX_HEIGHTS.x, true),
		StadiumTier.new("top", 21.4, 0.8, 15, 16.4, 0.52, 0.008, TOP_RIM.y, true),
	]
	facade = 38.5


func _build_levels(geometry: FlatGeometry) -> void:
	var second: StadiumTier = upper_tiers[0]
	var top: StadiumTier = upper_tiers[1]
	shape.ring_wall(
		geometry, materials["concrete"], CROSS_AISLE_BACK, CROSS_AISLE_HEIGHT, PARAPET_TOP, true
	)
	parapet(
		geometry, "fascia", second, PARAPET_FRONT, PARAPET_TOP - 1.3, PARAPET_TOP, CROSS_AISLE_BACK
	)
	back_wall(geometry, "concrete", second, BOX_GLASS, BOX_HEIGHTS.x)
	glass_front(geometry, BOX_GLASS, BOX_HEIGHTS.x, BOX_HEIGHTS.y, 3.0)
	parapet(geometry, "fascia", top, TOP_PARAPET.x, TOP_PARAPET.y, TOP_PARAPET.z, BOX_GLASS)
	back_wall(geometry, "concrete", top, TOP_RIM.x, TOP_RIM.y)
	shape.ring_wall(geometry, materials["concrete"], TOP_RIM.x, TOP_RIM.y, TOP_WALL, true)
	shape.ring_floor(geometry, materials["concrete"], TOP_RIM.x, facade, TOP_WALL)


func _build_roof(geometry: FlatGeometry) -> void:
	var crest: float = lerpf(WIDE_ROOF.x, WIDE_ROOF.y, 0.62)
	for up: bool in [true, false]:
		var thick: float = 0.5 if up else 0.0
		shape.ring_slope(
			geometry,
			materials["membrane"],
			Vector2(WIDE_ROOF.x, WIDE_ROOF_HEIGHTS.x + thick),
			Vector2(crest, WIDE_ROOF_HEIGHTS.y + thick),
			up,
			0.02
		)
		shape.ring_slope(
			geometry,
			materials["membrane"],
			Vector2(crest, WIDE_ROOF_HEIGHTS.y + thick),
			Vector2(WIDE_ROOF.y, WIDE_ROOF_HEIGHTS.x - 2.0 + thick),
			up,
			0.02
		)
	shape.ring_wall(
		geometry,
		materials["fascia"],
		WIDE_ROOF.x,
		WIDE_ROOF_HEIGHTS.x - 0.8,
		WIDE_ROOF_HEIGHTS.x + 0.6,
		true,
		0.0
	)
	shape.ring_wall(
		geometry,
		materials["steel"],
		WIDE_ROOF.y,
		WIDE_ROOF_HEIGHTS.x - 2.1,
		WIDE_ROOF_HEIGHTS.x - 1.4,
		false,
		0.0
	)
	for edge in shape.edge_count():
		var bays: int = maxi(1, roundi(shape.edge_length(edge, TOP_RIM.x) / 9.0))
		for i in bays:
			_roof_truss(geometry, edge, float(i) / bays)
	lamps(geometry, WIDE_ROOF.x - 0.3, WIDE_ROOF_HEIGHTS.x - 1.1, 2.6)


## A beam under the roof at `share` along `edge`, on a post behind the last row.
func _roof_truss(geometry: FlatGeometry, edge: int, share: float) -> void:
	var inner: Vector2 = shape.on_edge(edge, share, WIDE_ROOF.x + 0.6)
	var post: Vector2 = shape.on_edge(edge, share, TOP_RIM.x + 0.8)
	var head := Vector3(post.x, WIDE_ROOF_HEIGHTS.x + 0.6, post.y)
	geometry.beam(materials["steel"], Vector3(post.x, TOP_WALL, post.y), head, 0.45)
	truss(
		geometry,
		"steel",
		Vector3(inner.x, WIDE_ROOF_HEIGHTS.x - 0.9, inner.y),
		Vector3(post.x, WIDE_ROOF_HEIGHTS.x - 0.9, post.y),
		1.5,
		3.0,
		0.2
	)


func _build_facade(geometry: FlatGeometry) -> void:
	shape.ring_wall(geometry, materials["glass"], facade - 0.8, 0.0, TOP_WALL, false, 0.03)
	for storey in 6:
		var level: float = (storey + 1) * TOP_WALL / 6.0
		shape.ring_wall(geometry, materials["fascia"], facade, level - 0.9, level, false, 0.02)
		for up: bool in [true, false]:
			shape.ring_floor(
				geometry,
				materials["concrete"],
				facade - 0.8,
				facade,
				level - (0.0 if up else 0.9),
				up,
				0.02
			)
	for edge in shape.edge_count():
		var count: int = maxi(1, roundi(shape.edge_length(edge, facade) / 6.5))
		for i in count:
			# Leaning columns, crossing from bay to bay
			var a: Vector2 = shape.on_edge(edge, float(i) / count, facade + 0.6)
			var b: Vector2 = shape.on_edge(edge, float(i + 1) / count, facade + 0.6)
			var low: float = WIDE_ROOF_HEIGHTS.x - 2.4
			geometry.beam(
				materials["membrane"], Vector3(a.x, 0.0, a.y), Vector3(b.x, low, b.y), 0.4
			)
			geometry.beam(
				materials["membrane"], Vector3(b.x, 0.0, b.y), Vector3(a.x, low, a.y), 0.4
			)


func _video_boards() -> Array[Dictionary]:
	return end_boards(20.0, 29.8, Vector2(11.0, 5.2))


func _build_signs(geometry: FlatGeometry) -> void:
	for ring: Vector2 in [
		Vector2(PARAPET_FRONT, PARAPET_TOP - 0.65),
		Vector2(TOP_PARAPET.x, (TOP_PARAPET.y + TOP_PARAPET.z) * 0.5)
	]:
		ring_logos(
			geometry,
			[&"jp_morgan", &"us_open", &"usopen_org", &"us_open"],
			ring.x,
			ring.y,
			0.75,
			12.0
		)
	facade_logo(geometry, &"jp_morgan", facade + 1.2, 20.0, 2.6)
