## The whole newspaper: all articles kept, the latest first.
@tool
class_name NewsWindow
extends OverlaidWindow

@export var article_scene: PackedScene

@onready var _issue_label: Label = %IssueLabel
@onready var _articles: GridContainer = %Articles
@onready var _scroll: ScrollContainer = %Scroll


func open(season: Season) -> void:
	_issue_label.text = Newspaper.issue_text(season)
	for child in _articles.get_children():
		child.queue_free()
	show()
	var news: Array[NewsArticle] = season.career.news.filter(
		func(article: NewsArticle) -> bool: return not article.is_outdated(season.week)
	)
	news.reverse()
	for article in news:
		var view: NewsArticleView = article_scene.instantiate()
		_articles.add_child(view)
		view.show_article(article, true)
	_scroll.scroll_vertical = 0
