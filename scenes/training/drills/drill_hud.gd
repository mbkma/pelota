## What a drill shows during play: its goal, the balls played, the points and the medal they are
## worth, and how the last ball went.
class_name DrillHud
extends Control

const GAIN_COLOR := Palette.TEAL_LIGHT
const TARGET_COLOR := Palette.AMBER
const MISS_COLOR := Palette.RED_LIGHT

@export var runner: DrillRunner
## Seconds the result of a ball stays
@export_range(0.5, 10.0, 0.1, "suffix:s") var result_time: float = 3.0

var _tween: Tween

@onready var _title: Label = %HudTitle
@onready var _goal: Label = %HudGoal
@onready var _ball_count: Label = %HudBalls
@onready var _points: Label = %HudPoints
@onready var _medal: MedalIcon = %HudMedal
@onready var _next_medal: Label = %HudNextMedal
@onready var _result: VBoxContainer = %HudResult
@onready var _headline: Label = %HudHeadline
@onready var _detail: Label = %HudDetail


func _ready() -> void:
	hide()
	runner.started.connect(_on_started)
	runner.ball_started.connect(_show_ball)
	runner.ball_judged.connect(_on_ball_judged)
	runner.step_judged.connect(_on_ball_judged)
	runner.step_started.connect(func(step: DrillStep) -> void: _goal.text = step.text)
	runner.ball_repeated.connect(_on_ball_repeated)
	runner.stopped.connect(hide)


func _on_started(drill: Drill) -> void:
	_title.text = drill.title
	_goal.text = drill.goal
	_result.hide()
	_show_ball(0)
	_show_points()
	show()


func _show_ball(index: int) -> void:
	var text: String = tr("Rally %d / %d") if runner.drill.is_rally() else tr("Ball %d / %d")
	_ball_count.text = text % [mini(index + 1, runner.drill.balls), runner.drill.balls]


func _show_points() -> void:
	var drill: Drill = runner.drill
	var medal: Drill.Medal = drill.medal_for(runner.points)
	_points.text = Drill.points_text(runner.points)
	_medal.medal = medal
	if medal == Drill.Medal.GOLD:
		_next_medal.text = tr("Gold")
	else:
		var next_medal: Drill.Medal = (medal + 1) as Drill.Medal
		var medal_name: String = Drill.Medal.keys()[next_medal]
		_next_medal.text = (
			tr("%s at %d") % [tr(medal_name.capitalize()), drill.points_for(next_medal)]
		)


func _on_ball_judged(gained: int, headline: String, detail: String) -> void:
	_show_points()
	if gained == 0:
		_show_result(headline, detail, MISS_COLOR)
		return
	var color: Color = TARGET_COLOR if gained >= runner.drill.zone_points else GAIN_COLOR
	_show_result("+%d  %s" % [gained, headline], detail, color)


func _on_ball_repeated(reason: String) -> void:
	_show_points()
	_show_result(reason, tr("The ball is played again"), Palette.CREAM)


func _show_result(headline: String, detail: String, color: Color) -> void:
	_headline.text = headline
	_headline.add_theme_color_override(&"font_color", color)
	_detail.text = detail
	_result.modulate.a = 1.0
	_result.show()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(result_time)
	_tween.tween_property(_result, ^"modulate:a", 0.0, 0.4)
