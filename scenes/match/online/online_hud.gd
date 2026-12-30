## What an online match shows beside the usual: that it waits for the opponent, and that the
## opponent has left, which ends it.
class_name OnlineHud
extends Control

@export var match_manager: MatchManager
## Seconds a wait lasts before it is worth a word
@export_range(0.0, 10.0, 0.1, "suffix:s") var patience: float = 1.0

var _seconds_waited: float = 0.0

@onready var _waiting_label: Label = %WaitingLabel
@onready var _opponent_left_window: OverlaidWindow = %OpponentLeftWindow


func _ready() -> void:
	set_process(OnlinePlay.is_playing())
	OnlinePlay.connection_lost.connect(_on_connection_lost)
	_opponent_left_window.closed.connect(_on_window_closed)


func _process(delta: float) -> void:
	_seconds_waited = _seconds_waited + delta if OnlinePlay.is_waiting_for_opponent() else 0.0
	_waiting_label.visible = _seconds_waited > patience


## After the last point the result stays on the screen.
func _on_connection_lost(reason: String) -> void:
	set_process(false)
	_waiting_label.hide()
	if match_manager.current_state == MatchManager.MatchState.GAME_OVER:
		return
	_opponent_left_window.text = reason
	_opponent_left_window.show()


## Not when the window closes because the game ends.
func _on_window_closed() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	SceneLoader.load_scene(AppConfig.main_menu_scene_path)
