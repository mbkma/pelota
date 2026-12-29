## An article of the newspaper: headline, text and a picture of who or what it is about.
class_name NewsArticleView
extends HBoxContainer

@export var headline_size: int = 24:
	set(value):
		headline_size = value
		if is_node_ready():
			_headline_label.add_theme_font_size_override(&"font_size", headline_size)

@onready var _date_label: Label = %DateLabel
@onready var _headline_label: Label = %HeadlineLabel
@onready var _body_label: Label = %BodyLabel
@onready var _picture: TextureRect = %Picture


func _ready() -> void:
	headline_size = headline_size


func show_article(article: NewsArticle, with_date: bool = false) -> void:
	_date_label.visible = with_date
	_date_label.text = (
		"%s  ·  %s" % [tr("Season %d") % article.season, SeasonCalendar.date_text(article.week)]
	)
	_headline_label.text = article.headline_text()
	_body_label.text = article.body_text()
	if article.player:
		get_tree().call_group(PlayerPortraits.GROUP, &"show_in", _picture, article.player)
	elif article.event:
		_picture.texture = _emblem(article.event)


static func _emblem(info: TournamentInfo) -> Texture2D:
	return UsOpenLogos.emblem(info.venue.boards())
