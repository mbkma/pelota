## Banner announcing the song that just started: slides in with the cover, title and artist,
## stays a few seconds and slides out again. Its container keeps it in the screen's corner; the
## slide is an offset from that place.
class_name NowPlayingBanner
extends PanelContainer

const SLIDE_IN_TIME: float = 0.6
const SHOW_TIME: float = 6.0
const SLIDE_OUT_TIME: float = 0.5
## Distance (px) to the right of its place where it is out of the screen, beyond its own width
const HIDDEN_MARGIN: float = 52.0

var _tween: Tween
var _time: float = 0.0

@onready var _cover: TextureRect = %Cover
@onready var _title_label: Label = %TitleLabel
@onready var _artist_label: Label = %ArtistLabel
@onready var _equalizer_bars: Array[Node] = %Equalizer.get_children()


func _ready() -> void:
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	# Small equalizer animation next to "NOW PLAYING".
	_time += delta
	for i in _equalizer_bars.size():
		var bar: Control = _equalizer_bars[i]
		bar.scale.y = 0.35 + 0.65 * absf(sin(_time * (5.0 + i * 1.7) + i))


func announce(track: MusicTrack) -> void:
	_cover.texture = track.cover
	_cover.get_parent().visible = track.cover != null
	_title_label.text = track.title
	_artist_label.text = track.artist
	_artist_label.visible = not track.artist.is_empty()
	visible = true
	var hidden_x: float = get_combined_minimum_size().x + HIDDEN_MARGIN
	offset_transform_position.x = hidden_x
	modulate.a = 0.0

	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	(
		_tween
		. tween_property(self, ^"offset_transform_position:x", 0.0, SLIDE_IN_TIME)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)
	_tween.tween_property(self, ^"modulate:a", 1.0, SLIDE_IN_TIME * 0.6)
	_tween.chain().tween_interval(SHOW_TIME)
	(
		_tween
		. chain()
		. tween_property(self, ^"offset_transform_position:x", hidden_x, SLIDE_OUT_TIME)
		. set_trans(Tween.TRANS_CUBIC)
		. set_ease(Tween.EASE_IN)
	)
	_tween.chain().tween_callback(hide)
