## Motion blur of something small and fast: a ribbon along the way it went while the shutter of a TV
## camera would have been open, fading out toward where it came from. What moves gives its two edges
## each frame (see _edges): the ribbon runs between them. A graphics setting turns it off (see
## GraphicsSettings).
class_name MotionStreak
extends MeshInstance3D

## Edges remembered, and points the ribbon has between two of them
const HISTORY: int = 4
const SMOOTHING: int = 6
## A jump farther than this (m) in one frame is a cut, not a motion.
const MAX_JUMP: float = 2.5

## Seconds the shutter is open: the length of the ribbon
@export_range(0.0, 0.05, 0.001, "suffix:s") var shutter: float = 0.014
## Speeds (m/s) from which the ribbon shows, and from which fully
@export var speeds: Vector2 = Vector2(8.0, 22.0)
@export var color: Color = Color(1.0, 1.0, 1.0, 0.5)

## Whether the ribbon is drawn (a graphics setting)
var enabled: bool = true:
	set(value):
		enabled = value
		if not enabled:
			_forget()

var _ribbon := ImmediateMesh.new()
var _lower: PackedVector3Array = []
var _upper: PackedVector3Array = []


func _ready() -> void:
	top_level = true
	mesh = _ribbon
	# Its vertices are in the world, wherever this node hangs.
	global_transform = Transform3D.IDENTITY
	process_priority = 100


## What hangs on a skeleton moves after everything is processed.
func _process(delta: float) -> void:
	_follow.call_deferred(delta)


func _follow(delta: float) -> void:
	_ribbon.clear_surfaces()
	if not enabled or delta <= 0.0:
		return
	var edges: PackedVector3Array = _edges()
	if edges.is_empty():
		_forget()
		return
	if not _lower.is_empty() and _lower[-1].distance_to(edges[0]) > MAX_JUMP:
		_forget()
	_lower.append(edges[0])
	_upper.append(edges[1])
	if _lower.size() > HISTORY:
		_lower.remove_at(0)
		_upper.remove_at(0)
	if _lower.size() == HISTORY:
		_draw(delta)


## The two edges in the world of what moves, across its motion; empty while it is not to be seen.
func _edges() -> PackedVector3Array:
	return []


func _forget() -> void:
	_lower.clear()
	_upper.clear()
	_ribbon.clear_surfaces()


func _draw(delta: float) -> void:
	var way: Vector3 = (_lower[-1] + _upper[-1] - _lower[-2] - _upper[-2]) * 0.5
	var strength: float = smoothstep(speeds.x, speeds.y, way.length() / delta)
	if strength <= 0.0:
		return
	# The shutter may have been open for longer than a frame.
	var frames: float = minf(shutter / delta, HISTORY - 2.0)
	var points: int = maxi(ceili(frames * SMOOTHING), 2)
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in points + 1:
		var back: float = float(i) / points
		var fade: Color = color
		fade.a *= strength * (1.0 - back)
		for edge: PackedVector3Array in [_lower, _upper]:
			_ribbon.surface_set_color(fade)
			_ribbon.surface_set_normal(Vector3.UP)
			_ribbon.surface_add_vertex(_at(edge, back * frames))
	_ribbon.surface_end()


## Where the edge was `frames` ago, on a smooth curve through the remembered points.
func _at(edge: PackedVector3Array, frames: float) -> Vector3:
	var last: int = HISTORY - 1
	var index: int = mini(floori(frames), last - 1)
	var from: Vector3 = edge[last - index]
	var to: Vector3 = edge[last - index - 1]
	var before: Vector3 = edge[mini(last - index + 1, last)]
	var after: Vector3 = edge[maxi(last - index - 2, 0)]
	return from.cubic_interpolate(to, before, after, frames - index)
