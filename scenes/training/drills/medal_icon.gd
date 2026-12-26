## A medal on its ribbon; only its outline if it has not been won.
@tool
class_name MedalIcon
extends Control

const COLORS: Dictionary[Drill.Medal, Color] = {
	Drill.Medal.NONE: Color(Palette.CREAM, 0.25),
	Drill.Medal.BRONZE: Color("#c47a3d"),
	Drill.Medal.SILVER: Color("#c9ced6"),
	Drill.Medal.GOLD: Color("#ffc63d"),
}
const RIBBON_COLORS: Array[Color] = [Palette.RED, Palette.TEAL]

@export var medal: Drill.Medal = Drill.Medal.NONE:
	set(value):
		medal = value
		queue_redraw()


func _draw() -> void:
	var unit: float = minf(size.x, size.y)
	var radius: float = unit * 0.3
	var center := Vector2(size.x * 0.5, size.y * 0.5 + unit * 0.17)
	if medal == Drill.Medal.NONE:
		draw_arc(center, radius, 0.0, TAU, 48, COLORS[medal], unit * 0.045, true)
		return
	# The ribbon: two bands crossing behind the medal.
	var width := Vector2(unit * 0.17, 0.0)
	for i in 2:
		var lean: float = unit * (0.2 if i == 0 else -0.2)
		var top := Vector2(center.x - lean, center.y - unit * 0.64)
		draw_colored_polygon(
			PackedVector2Array(
				[top - width / 2, top + width / 2, center + width / 2, center - width / 2]
			),
			RIBBON_COLORS[i]
		)
	var color: Color = COLORS[medal]
	draw_circle(center, radius, color.darkened(0.35), true, -1.0, true)
	draw_circle(center, radius * 0.88, color, true, -1.0, true)
	draw_arc(center, radius * 0.66, 0.0, TAU, 48, color.lightened(0.4), unit * 0.02, true)
