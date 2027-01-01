## The tutorial (see TutorialRunner) and the questions before it (see FirstStartMenu).
extends TestSuite

const TUTORIAL: PackedScene = preload("res://scenes/tutorial/tutorial.tscn")
const PLAYED: Array[TutorialLesson.Kind] = [
	TutorialLesson.Kind.HIT, TutorialLesson.Kind.SERVE, TutorialLesson.Kind.RALLY
]

var _lessons: Array[TutorialLesson] = []


func before_each() -> void:
	var tutorial: TutorialSession = TUTORIAL.instantiate()
	_lessons = tutorial.runner.lessons
	tutorial.free()


func after_each() -> void:
	TranslationServer.set_locale("en")


func test_the_coach_has_every_line_in_every_language() -> void:
	var lines: Array[StringName] = [&"too_late", &"wrong_shot"]
	lines.append(&"serve_net")
	lines.append_array([ShotCheck.EARLY_LINE, ShotCheck.LATE_LINE])
	lines.append_array(ShotCheck.LINES.values())
	lines.append_array(TutorialRunner.PRAISE_LINES)
	lines.append_array(TutorialRunner.AGAIN_LINES)
	for lesson in _lessons:
		lines.append(lesson.line)
		if lesson.end_line:
			lines.append(lesson.end_line)
	for language in UiSettings.LANGUAGES:
		for line in lines:
			var path: String = "%s/%s/%s.ogg" % [CoachVoice.FOLDER, language, line]
			check(ResourceLoader.exists(path), "no clip " + path)


func test_what_is_played_is_shown_on_the_device() -> void:
	for lesson in _lessons:
		if lesson.kind in PLAYED:
			check(lesson.hint != null, "%s: a picture of the buttons" % lesson.title)
			check(not lesson.goal.is_empty(), "%s: a goal" % lesson.title)


func test_every_serve_is_practised() -> void:
	var types: Array[HumanStrokes.ServeType] = []
	for lesson in _lessons:
		if lesson.kind != TutorialLesson.Kind.SERVE:
			continue
		types.append(lesson.serve_type)
		# The picture shows the buttons of the serve that counts.
		var button: InputHint.Shot = {
			HumanStrokes.ServeType.FLAT: InputHint.Shot.TOPSPIN,
			HumanStrokes.ServeType.SLICE: InputHint.Shot.SLICE,
			HumanStrokes.ServeType.KICK: InputHint.Shot.DROP_SHOT,
		}[lesson.serve_type]
		check_equal(lesson.hint.button, button, "%s: button" % lesson.title)
	for type: HumanStrokes.ServeType in HumanStrokes.ServeType.values():
		check(type in types, "serve %d has a lesson" % type)


func test_balls_and_mats_are_in_the_court() -> void:
	var box := Rect2(
		-GameConstants.COURT_WIDTH_HALF,
		0.0,
		GameConstants.COURT_WIDTH_HALF * 2.0,
		GameConstants.COURT_LENGTH_HALF
	)
	for lesson in _lessons:
		if lesson.zone.has_area():
			check(box.grow(0.001).encloses(lesson.zone), "%s: mat" % lesson.title)
		for bounce in lesson.bounces:
			check(box.has_point(bounce), "%s: bounce %s" % [lesson.title, bounce])


func test_every_kind_of_ball_is_seen_from_the_side_with_its_flight() -> void:
	var watched: Array[TutorialLesson] = _lessons.filter(
		func(lesson: TutorialLesson) -> bool: return lesson.kind == TutorialLesson.Kind.WATCH
	)
	check_equal(watched.size(), 6, "kinds of balls")
	for lesson in watched:
		check(lesson.shows_trail, "%s: trail" % lesson.title)
		check_equal(lesson.view, TutorialCamera.View.SIDE, "%s: view" % lesson.title)


func test_the_first_start_asks_for_everything_once() -> void:
	var section: StringName = AppSettings.GAME_SECTION
	var saved: Dictionary[StringName, Variant] = {}
	for key: StringName in [FirstStartMenu.DONE_KEY, FavoritePlayer.KEY, UiSettings.LANGUAGE_KEY]:
		# A new player has none of them yet; null takes them away again.
		var is_set: bool = PlayerConfig.has_section_key(section, key)
		saved[key] = PlayerConfig.get_config(section, key) if is_set else null
	PlayerConfig.set_config(section, FirstStartMenu.DONE_KEY, false)
	check(FirstStartMenu.is_due(), "asked at the first start")

	var menu: FirstStartMenu = (
		load("res://scenes/menus/first_start/first_start_menu.tscn").instantiate()
	)
	add_child(menu)
	check_equal(menu.languages.get_child_count(), UiSettings.LANGUAGES.size(), "languages")
	var answers: Array[bool] = []
	menu.finished.connect(answers.append)
	(menu.languages.get_child(1) as Button).pressed.emit()
	check_equal(TranslationServer.get_locale(), UiSettings.LANGUAGES[1], "language")
	var list: ItemList = menu.get_node("%PlayerList")
	list.select(5)
	(menu.get_node("%ChooseButton") as Button).pressed.emit()
	check_equal(FavoritePlayer.get_player().full_name(), list.get_item_text(5), "favorite")
	(menu.get_node("%LaterButton") as Button).pressed.emit()
	check_equal(answers, [false] as Array[bool], "tutorial later")
	check(not FirstStartMenu.is_due(), "asked only once")
	menu.free()

	for key in saved:
		PlayerConfig.set_config(section, key, saved[key])
