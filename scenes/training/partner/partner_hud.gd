## What an exercise with a hitting partner shows during play: what to do, the rally or the score,
## and how the last ball ended.
class_name PartnerHud
extends Control

const GOOD_COLOR := Palette.TEAL_LIGHT
const BAD_COLOR := Palette.RED_LIGHT

@export var runner: PartnerRunner
## Seconds the end of a ball stays
@export_range(0.5, 10.0, 0.1, "suffix:s") var result_time: float = 2.0

var _tween: Tween

@onready var _title: Label = %PracticeTitle
@onready var _goal: Label = %PracticeGoal
@onready var _score: Label = %PracticeScore
@onready var _detail: Label = %PracticeDetail
@onready var _headline: Label = %PracticeHeadline
@onready var _feed_prompt: Label = %FeedPrompt


func _ready() -> void:
	hide()
	runner.started.connect(_on_started)
	runner.rally_grown.connect(_show_rally)
	runner.score_changed.connect(_show_score)
	runner.ball_ended.connect(_show_end)
	runner.feed_asked.connect(_feed_prompt.set_visible)
	runner.stopped.connect(hide)


func _on_started(drill: Drill) -> void:
	_title.text = drill.title
	_goal.text = drill.goal
	_headline.hide()
	_feed_prompt.hide()
	if drill.kind == Drill.Kind.POINTS:
		_show_score(0, 0)
		_detail.text = drill.size_text()
	else:
		_show_rally(0, runner.best_rally)
	show()


func _show_rally(strokes: int, best: int) -> void:
	_score.text = tr("Rally: %d") % strokes
	_detail.text = tr("Longest rally: %d") % best


func _show_score(own: int, partner: int) -> void:
	_score.text = "%d : %d" % [own, partner]


func _show_end(headline: String, is_good: bool) -> void:
	_headline.text = headline
	_headline.add_theme_color_override(&"font_color", GOOD_COLOR if is_good else BAD_COLOR)
	_headline.modulate.a = 1.0
	_headline.show()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(result_time)
	_tween.tween_property(_headline, ^"modulate:a", 0.0, 0.3)
