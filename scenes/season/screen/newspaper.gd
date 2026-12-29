## The front page of the newspaper: the biggest stories of the last weeks. Pressing it opens the
## whole paper (see NewsWindow).
class_name Newspaper
extends MarginContainer

signal opened

@onready var _issue_label: Label = %IssueLabel
@onready var _articles: Array[Node] = %Articles.get_children()


func _ready() -> void:
	(%Button as Button).pressed.connect(opened.emit)


func show_season(season: Season) -> void:
	_issue_label.text = issue_text(season)
	var stories: Array[NewsArticle] = front_page(season, _articles.size())
	for i in _articles.size():
		var view: NewsArticleView = _articles[i]
		view.visible = i < stories.size()
		if view.visible:
			view.show_article(stories[i])


static func issue_text(season: Season) -> String:
	return (
		"%s  ·  %s"
		% [
			TranslationServer.translate("Season %d") % season.number,
			SeasonCalendar.date_text(mini(season.week, SeasonCalendar.WEEKS)),
		]
	)


## The biggest of the latest news: as many weeks back as it takes to fill `count` places.
static func front_page(season: Season, count: int) -> Array[NewsArticle]:
	var news: Array[NewsArticle] = season.career.news.filter(
		func(article: NewsArticle) -> bool: return not article.is_outdated(season.week)
	)
	var latest: Array[NewsArticle] = []
	for i in range(news.size() - 1, -1, -1):
		var is_older: bool = not latest.is_empty() and news[i].week != latest[-1].week
		# This week's paper is about the week before.
		if is_older and latest.size() >= count and latest[-1].week != latest[0].week:
			break
		latest.append(news[i])
	latest.sort_custom(func(a: NewsArticle, b: NewsArticle) -> bool: return a.weight > b.weight)
	return latest.slice(0, count)
