## Window of the training in which a drill is picked. Every drill shows what to do, the points for
## its medals and the best result so far. Closing it leaves the player to the ball machine.
@tool
class_name DrillMenu
extends OverlaidWindow

signal drill_picked(drill: Drill)

@export var catalog: DrillCatalog
@export var row_scene: PackedScene

var _rows: Array[DrillRow] = []
## Drill whose row gets the focus when the window opens
var _last_drill: Drill = null

@onready var _list: VBoxContainer = %DrillList
@onready var _scroll: ScrollContainer = %DrillScroll
@onready var _title: Label = %DrillTitle
@onready var _goal: Label = %DrillGoal
@onready var _tip: Label = %DrillTip
@onready var _balls: Label = %DrillBalls
@onready var _best: Label = %DrillBest
@onready var _medals: HBoxContainer = %DrillMedals


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	for drill_set in catalog.sets:
		var header := Label.new()
		header.text = drill_set.title
		header.theme_type_variation = &"CardTitleLabel"
		_list.add_child(header)
		for drill in drill_set.drills:
			_add_row(drill)
	# Not `opened`: showing a window from elsewhere does not emit it.
	visibility_changed.connect(_on_visibility_toggled)


func _add_row(drill: Drill) -> void:
	var row: DrillRow = row_scene.instantiate()
	_list.add_child(row)
	row.show_drill(drill)
	row.focus_entered.connect(_show_drill.bind(drill))
	row.mouse_entered.connect(_show_drill.bind(drill))
	row.pressed.connect(_pick.bind(drill))
	_rows.append(row)


func _on_visibility_toggled() -> void:
	if not visible:
		return
	var focused: DrillRow = _rows[0]
	for row in _rows:
		row.show_drill(row.drill)
		if row.drill == _last_drill:
			focused = row
	_show_drill(focused.drill)
	# After the window has taken the focus from what is behind it
	await get_tree().process_frame
	focused.grab_focus()
	_scroll.ensure_control_visible(focused)


func _show_drill(drill: Drill) -> void:
	var best: int = DrillRecords.best(drill)
	_title.text = drill.title
	_goal.text = drill.goal
	_tip.text = drill.tip
	_balls.text = drill.size_text()
	_best.text = (
		tr("Best result: %s") % Drill.points_text(best) if best > 0 else tr("Not played yet")
	)
	if drill.kind == Drill.Kind.HITTING:
		_best.text = (tr("Longest rally: %d") % best) if best > 0 else tr("Not played yet")
	_best.visible = drill.kind != Drill.Kind.POINTS
	_medals.visible = not drill.is_partner_practice()
	for goal: MedalGoal in _medals.get_children():
		goal.show_goal(drill, best)


func _pick(drill: Drill) -> void:
	_last_drill = drill
	close()
	drill_picked.emit(drill)


## The pause button must not open the pause menu over this window.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)
