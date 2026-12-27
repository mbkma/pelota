## The translations are complete and fit the texts of the game.
extends TestSuite

const FOLDER: String = "res://translations"
## All but that of the logo
const FONTS: PackedStringArray = [
	"res://assets/fonts/Figtree.ttf",
	"res://assets/fonts/HumanSans-Regular.otf",
	"res://assets/fonts/Lato-Black.ttf",
	"res://assets/fonts/Lato-Bold.ttf",
]


func after_each() -> void:
	TranslationServer.set_locale("en")


## If this fails: run scenes/tools/translations/update_translations.tscn and fill in the .po files.
func test_every_text_is_translated() -> void:
	var texts: PackedStringArray = TranslationTexts.collect()
	check(texts.size() > 500, "found only %d texts" % texts.size())
	for language in _languages():
		var translation: Translation = _translation(language)
		for text in texts:
			check(not translation.get_message(text).is_empty(), "%s: '%s'" % [language, text])


## A translation with other placeholders than the text breaks what is filled in.
func test_placeholders_are_those_of_the_text() -> void:
	var placeholder := RegEx.create_from_string("%[-+0-9.]*[a-z%]|\\{\\w+\\}")
	var found := func(text: String) -> Array:
		return placeholder.search_all(text).map(
			func(result: RegExMatch) -> String: return result.get_string()
		)
	for language in _languages():
		var translation: Translation = _translation(language)
		for text in translation.get_message_list():
			var expected: Array = found.call(text)
			check_equal(found.call(translation.get_message(text)), expected, language + ": " + text)


func test_fonts_have_all_letters() -> void:
	for language in _languages():
		var letters: Dictionary[String, bool] = {}
		for text in _translation(language).get_translated_message_list():
			for letter in text:
				letters[letter] = true
		for path in FONTS:
			var font: Font = load(path)
			for letter: String in letters:
				if letter != "\n":
					check(font.has_char(letter.unicode_at(0)), "%s: no %s" % [path, letter])


func test_languages_of_the_options_have_translations() -> void:
	var expected: Array = UiSettings.LANGUAGES.filter(
		func(language: String) -> bool: return language != "en"
	)
	var actual: Array = Array(_languages())
	actual.sort()
	expected.sort()
	check_equal(actual, expected, "languages")
	for language: String in expected:
		TranslationServer.set_locale(language)
		check(tr("Back") != "Back", "%s is loaded by the project" % language)


func _languages() -> PackedStringArray:
	var languages: PackedStringArray = []
	for file in ResourceLoader.list_directory(FOLDER):
		if file.get_extension() == "po":
			languages.append(file.get_basename())
	return languages


func _translation(language: String) -> Translation:
	return load(FOLDER.path_join(language + ".po"))
