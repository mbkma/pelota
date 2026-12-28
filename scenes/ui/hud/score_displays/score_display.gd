## The score panel of the TV broadcast, as at the US Open 2025 (at the other venues in their colors,
## see Venue): one row per player on a deep blue panel with a glowing top edge (seed, name, country,
## the serve swoosh, the games of each set, yellow for the set's winner, and the points in a white
## box; see ScoreRow). It shows extra information the way the broadcast does:
## - a caption (e.g. "BREAK POINT #2") on a yellow tab that slides up from behind the panel;
## - a statistic: the scores wipe away while the panel widens, the statistic's values fade in
##   and its title rises on a tab with the IBM logo; then all of it reverses.
## The look is made in the scene, for a 1080 pixel high screen, and scaled to the actual one.
class_name ScoreDisplay
extends Control

const DESIGN_HEIGHT: float = 1080.0
## Animation times (s)
const TAB_TIME: float = 0.25
const WIPE_TIME: float = 0.3
const FADE_TIME: float = 0.2
const INTRO_TIME: float = 0.45

## Distance of the panel from the screen's left and bottom edges
@export var margin: Vector2 = Vector2(105.0, 105.0)

## Width of the name column (fits both players) and of the scores
var _names_width: float = 0.0
var _scores_width: float = 0.0
## Animated: shown width of the scores (the rest is wiped away)
var _scores_shown: float = 0.0:
	set(value):
		_scores_shown = value
		_layout()
## Animated: how far the panel is widened for a statistic (0 to 1)
var _statistic_open: float = 0.0:
	set(value):
		_statistic_open = value
		_layout()
## Animated: opacity of the statistic's values
var _statistic_alpha: float = 0.0:
	set(value):
		_statistic_alpha = value
		_layout()
## Animated: how much of the panel is revealed (0 to 1, for its intro)
var _reveal: float = 1.0:
	set(value):
		_reveal = value
		_layout()
## Animated: height of the tab above the panel's top (0: hidden behind the panel)
var _tab_shown: float = 0.0:
	set(value):
		_tab_shown = value
		_layout()
var _tween: Tween

@onready var _panel: Control = %Panel
@onready var _panel_style: StyleBoxFlat = $Panel/Background.get_theme_stylebox(&"panel")
@onready var _separator: ColorRect = $Panel/Separator
@onready var _band_style: StyleBoxFlat = $Tab/Band.get_theme_stylebox(&"panel")
@onready var _rows: Array[ScoreRow] = [%Player1Row, %Player2Row]
@onready var _tab: Control = %Tab
@onready var _tab_logo: Control = %TabLogo
@onready var _sponsor_logo: TextureRect = %TabLogo/Ibm
@onready var _tab_label: Label = %TabLabel
## Hides the shown caption or statistic
@onready var _graphic_timer: Timer = %GraphicTimer


func _ready() -> void:
	(_sponsor_logo.texture as AtlasTexture).atlas = GlobalGameData.boards()
	if GlobalGameData.has_venue_boards():
		_paint(GlobalGameData.venue())
	get_viewport().size_changed.connect(_fit_to_screen)
	_fit_to_screen()
	_measure()
	_scores_shown = _scores_width


## Gives the panel and the captions the colors of `venue`.
func _paint(venue: Venue) -> void:
	_panel_style.bg_color = venue.panel_color
	_panel_style.border_color = venue.panel_edge_color
	_separator.color = Color(venue.panel_edge_color, _separator.color.a)
	_band_style.bg_color = venue.caption_color
	_tab_label.add_theme_color_override(&"font_color", venue.panel_color)


## Shows the name, country and seed of `player_index`'s player.
func set_player(player_index: int, player_data: PlayerData) -> void:
	_rows[player_index].set_player(player_data)
	_measure()
	_layout()


## Shows `score`. Points change at once, as on TV; when a set begins the panel widens.
func set_score(score: Score) -> void:
	for player in _rows.size():
		_rows[player].set_score(score, player)
	var previous_width: float = _scores_width
	_measure()
	if _scores_width != previous_width and _scores_shown >= previous_width:
		_new_tween().tween_property(self, ^"_scores_shown", _scores_width, WIPE_TIME)


## Wipes the panel in from its left edge, as at the start of the broadcast.
func play_intro() -> void:
	_reveal = 0.0
	(
		_new_tween()
		. tween_property(self, ^"_reveal", 1.0, INTRO_TIME)
		. set_trans(Tween.TRANS_CUBIC)
		. set_ease(Tween.EASE_OUT)
	)


## Shows `text` on the yellow tab above the panel for `seconds`.
func show_caption(text: String, seconds: float) -> void:
	_hide_graphic_now()
	_set_tab(text, false)
	_tween_tab(_new_tween(), _tab.size.y)
	_graphic_timer.start(seconds)


## Shows the statistic `title` for `seconds`: per player its value and percentage (or "").
func show_statistic(title: String, values: Array[PackedStringArray], seconds: float) -> void:
	_hide_graphic_now()
	for player in _rows.size():
		_rows[player].set_statistic(values[player][0], values[player][1])
	_set_tab(title, true)
	var tween: Tween = _new_tween()
	tween.tween_property(self, ^"_scores_shown", 0.0, WIPE_TIME)
	tween.parallel().tween_property(self, ^"_statistic_open", 1.0, WIPE_TIME)
	tween.tween_property(self, ^"_statistic_alpha", 1.0, FADE_TIME)
	_tween_tab(tween.parallel(), _tab.size.y)
	_graphic_timer.start(seconds)


## Slides the tab down behind the panel and, after a statistic, brings the scores back.
func _hide_graphic() -> void:
	var tween: Tween = _new_tween()
	_tween_tab(tween, 0.0)
	if _statistic_open > 0.0:
		tween.parallel().tween_property(self, ^"_statistic_alpha", 0.0, FADE_TIME)
		tween.tween_property(self, ^"_statistic_open", 0.0, WIPE_TIME)
		tween.parallel().tween_property(self, ^"_scores_shown", _scores_width, WIPE_TIME)


## Ends a shown caption or statistic at once, for the next one.
func _hide_graphic_now() -> void:
	_graphic_timer.stop()
	if _tween:
		_tween.kill()
	_tab_shown = 0.0
	_statistic_alpha = 0.0
	_statistic_open = 0.0
	_scores_shown = _scores_width
	_reveal = 1.0


func _tween_tab(tween: Tween, shown: float) -> void:
	(
		tween
		. tween_property(self, ^"_tab_shown", shown, TAB_TIME)
		. set_trans(Tween.TRANS_CUBIC)
		. set_ease(Tween.EASE_OUT)
	)


func _new_tween() -> Tween:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	return _tween


func _set_tab(text: String, with_logo: bool) -> void:
	_tab_label.text = text
	_tab_logo.visible = with_logo
	_tab.reset_size()


## Takes the widths of the name and score columns from the rows, the same for both.
func _measure() -> void:
	_names_width = maxf(_rows[0].get_names_width(), _rows[1].get_names_width())
	_scores_width = _rows[0].get_scores_width()


## Places everything for the current widths and animation state. The panel is as wide as the
## names and the shown scores, or the statistic's columns while it opens.
func _layout() -> void:
	var content: float = maxf(_scores_shown, _rows[0].get_statistic_width() * _statistic_open)
	_panel.size.x = (_names_width + content) * _reveal
	_tab.position.y = -_tab_shown
	_tab.visible = _reveal >= 1.0
	for row in _rows:
		row.lay_out(_names_width, _scores_shown, _statistic_alpha)


func _fit_to_screen() -> void:
	var screen: Vector2 = get_viewport_rect().size
	var factor: float = screen.y / DESIGN_HEIGHT
	scale = Vector2.ONE * factor
	position = Vector2(margin.x * factor, screen.y - (margin.y + _panel.size.y) * factor)
