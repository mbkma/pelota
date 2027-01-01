## Builds the coach's basket: its mesh, and the heap of balls in it. Run it after changing it:
##
##     godot --headless --path . -s res://scenes/tutorial/basket/ball_basket_builder.gd
##
## It stands on the floor at its origin.
class_name BallBasketBuilder
extends SceneTree

const FOLDER: String = "res://scenes/tutorial/basket/"
## Half the width (m) of the basket at its rim and at its bottom, and their heights
const RIM: float = 0.23
const BOTTOM: float = 0.19
const RIM_HEIGHT: float = 0.96
const BOTTOM_HEIGHT: float = 0.66
const WIRE: float = 0.006
const FRAME: float = 0.014
const WIRES: int = 7
## Height (m) the balls lie up to, and how far they are from each other
const BALLS_HEIGHT: float = 0.9
const BALL_RADIUS: float = 0.033
const BALL_GAP: float = 0.069


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	var mesh: Mesh = _basket().to_mesh()
	ResourceSaver.save(mesh, FOLDER + "basket.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(_balls(), FOLDER + "balls.res", ResourceSaver.FLAG_COMPRESS)
	quit()


func _basket() -> FlatGeometry:
	var geometry := FlatGeometry.new()
	var steel: Material = load(FOLDER + "steel.tres")
	var corners: Array[Vector2] = [
		Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)
	]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		geometry.beam(steel, _at(a, 1.0), _at(b, 1.0), FRAME)
		geometry.beam(steel, _at(a, 0.0), _at(b, 0.0), FRAME)
		for height: float in [0.33, 0.67]:
			geometry.beam(steel, _at(a, height), _at(b, height), WIRE)
		for wire in range(1, WIRES):
			var side: Vector2 = a.lerp(b, float(wire) / WIRES)
			geometry.beam(steel, _at(side, 0.0), _at(side, 1.0), WIRE)
		for wire in range(1, WIRES):
			var from: Vector2 = a.lerp(b, float(wire) / WIRES)
			if i < 2:
				var to := Vector2(from.x, -from.y) if i == 0 else Vector2(-from.x, from.y)
				geometry.beam(steel, _at(from, 0.0), _at(to, 0.0), WIRE)
		# The legs go out a little to the floor.
		var foot := Vector3(a.x * 0.25, 0.0, a.y * 0.25)
		geometry.beam(steel, foot, _at(a, 1.0), FRAME)
		var next_foot := Vector3(b.x * 0.25, 0.0, b.y * 0.25)
		var low: float = 0.16 / RIM_HEIGHT
		geometry.beam(steel, foot.lerp(_at(a, 1.0), low), next_foot.lerp(_at(b, 1.0), low), FRAME)
	return geometry


## The point `height` (0: bottom, 1: rim) up the basket's side, `side` off its middle.
func _at(side: Vector2, height: float) -> Vector3:
	var half: float = lerpf(BOTTOM, RIM, height)
	return Vector3(side.x * half, lerpf(BOTTOM_HEIGHT, RIM_HEIGHT, height), side.y * half)


## Layers of balls, each lying in the gaps of the one below, heaped in the middle
func _balls() -> Mesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var ball := SphereMesh.new()
	ball.radius = BALL_RADIUS
	ball.height = BALL_RADIUS * 2.0
	ball.radial_segments = 14
	ball.rings = 7
	var places: Array[Transform3D] = []
	var layer: int = 0
	var height: float = BOTTOM_HEIGHT + BALL_RADIUS + WIRE
	while height < BALLS_HEIGHT + 0.06:
		var half: float = lerpf(
			BOTTOM, RIM, (height - BOTTOM_HEIGHT) / (RIM_HEIGHT - BOTTOM_HEIGHT)
		)
		half -= BALL_RADIUS + maxf(height - BALLS_HEIGHT, 0.0) * 2.2
		var count: int = int(half * 2.0 / BALL_GAP) + 1
		for x in count:
			for z in count:
				var spot := Vector3(x - (count - 1) * 0.5, 0.0, z - (count - 1) * 0.5) * BALL_GAP
				spot += Vector3(0.5, 0.0, 0.5) * BALL_GAP * 0.5 * float(layer % 2)
				spot += Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 0.008
				spot.y += height
				var turn := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
				places.append(Transform3D(turn, spot))
		height += BALL_GAP * 0.74
		layer += 1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for place in places:
		tool.append_from(ball, 0, place)
	tool.set_material(load(FOLDER + "felt.tres"))
	return tool.commit()
