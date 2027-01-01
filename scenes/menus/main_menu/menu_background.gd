## The stadium behind the menus. While the main menu or the modes menu is open, a player on the
## court swings a stroke for the entry chosen (see MenuStage); behind the other menus the camera
## cuts through the stadium (see MenuCameraDirector). The benches get a random racket and bag, of
## the same brand on each bench. It is the stadium of the last match; after a training, the US
## Open's: a training ground has no big stands and is too small for the camera's shots.
class_name MenuBackground
extends Node3D

@onready var _stadium: Stadium = $Stadium
@onready var _stage: MenuStage = $MenuStage
@onready var _stage_camera: Camera3D = $StageCamera
@onready var _director: MenuCameraDirector = $Camera3D


## Before the stadium and the crowd are ready, which build and seat themselves then
func _enter_tree() -> void:
	if GlobalGameData.venue().is_practice:
		GlobalGameData.set_match_venue(Venue.us_open())
	var venue: Venue = GlobalGameData.venue()
	var crowd: Crowd = $Crowd
	var seating: StadiumSeating = venue.seating()
	if seating:
		crowd.seating = seating
	crowd.density_scale = venue.crowd_share


func _ready() -> void:
	_stadium.show_random_bench_equipment()
	show_stage(true)


## Shows the player on the court, or else the shots through the stadium.
func show_stage(is_shown: bool) -> void:
	_stage.visible = is_shown
	_stage.process_mode = PROCESS_MODE_INHERIT if is_shown else PROCESS_MODE_DISABLED
	_director.set_process(not is_shown)
	(_stage_camera if is_shown else _director).make_current()
	$Shade/StageShade.visible = is_shown
	$Shade/ShadeRect.visible = not is_shown


## Shows `player` on the court, or the usual one with null.
func show_player(player: PlayerData) -> void:
	_stage.show_player(player)


## Lets the player swing for the buttons in `entries`, each in its stroke's color.
func follow_entries(entries: Container) -> void:
	var index: int = 0
	for entry in entries.get_children():
		if entry is not Button:
			continue
		for color_name: StringName in [&"font_focus_color", &"font_hover_color"]:
			entry.add_theme_color_override(color_name, _stage.color_of(index))
		entry.focus_entered.connect(_stage.show_entry.bind(index))
		entry.mouse_entered.connect(_stage.show_entry.bind(index))
		if entry.has_focus():
			_stage.show_entry(index)
		index += 1
