## Window with the result of a drill: the points, the medal won and the best result. From here the
## drill is played again, or the next one, or another one is picked.
@tool
class_name DrillResultWindow
extends OverlaidWindow

signal again_pressed
signal next_pressed
## The window was closed without either: another drill is to be picked
signal menu_requested

var _chosen: bool = false

@onready var _medal_icon: MedalIcon = %ResultMedal
@onready var _points_label: Label = %ResultPoints
@onready var _record_label: Label = %ResultRecord
@onready var _goal_label: Label = %ResultGoal
@onready var _again_button: Button = %AgainButton
@onready var _next_button: Button = %NextButton


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	closed.connect(_on_closed)
	_again_button.pressed.connect(_leave.bind(again_pressed))
	_next_button.pressed.connect(_leave.bind(next_pressed))


## Opens the window with the `points` scored in `drill`; `next_drill` is the one to go on with, null
## if there is none.
func show_result(drill: Drill, points: int, is_record: bool, next_drill: Drill) -> void:
	_chosen = false
	title = drill.title
	var medal: Drill.Medal = drill.medal_for(points)
	_medal_icon.show()
	_medal_icon.medal = medal
	_points_label.text = Drill.points_text(points)
	_record_label.text = (
		tr("New best result!")
		if is_record
		else tr("Best result: %s") % Drill.points_text(DrillRecords.best(drill))
	)
	if medal == Drill.Medal.GOLD:
		_goal_label.text = tr("Gold medal!")
	else:
		var next_medal: Drill.Medal = (medal + 1) as Drill.Medal
		_goal_label.text = (
			tr("%s to %s")
			% [
				Drill.points_text(drill.points_for(next_medal) - points),
				tr((Drill.Medal.keys()[next_medal] as String).capitalize()),
			]
		)
	_next_button.visible = next_drill != null
	if next_drill:
		_next_button.text = tr("Next: %s") % tr(next_drill.title)
	show()
	# After the window has taken the focus from what is behind it
	await get_tree().process_frame
	(_next_button if next_drill and medal != Drill.Medal.NONE else _again_button).grab_focus()


## Opens the window with the result of a game with a partner.
func show_game_result(drill: Drill, own: int, partner: int) -> void:
	_chosen = false
	title = drill.title
	_medal_icon.hide()
	_points_label.text = "%d : %d" % [own, partner]
	_record_label.text = tr("You won the game!") if own > partner else tr("Your partner won")
	_goal_label.text = ""
	_next_button.hide()
	show()
	await get_tree().process_frame
	_again_button.grab_focus()


## Shows the result of the drill of a season's training week: it is not repeated.
func show_season_result(drill: Drill, points: int, is_record: bool) -> void:
	_again_button.hide()
	close_button_text = tr("Career")
	await show_result(drill, points, is_record, null)
	close_button.grab_focus()


func _leave(chosen: Signal) -> void:
	_chosen = true
	close()
	chosen.emit()


func _on_closed() -> void:
	if not _chosen:
		menu_requested.emit()


## The pause button must not open the pause menu over this window.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)
