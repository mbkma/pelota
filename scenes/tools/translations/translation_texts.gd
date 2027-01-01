## Finds the texts of the game to translate: the texts of the scenes and resources, what the
## scripts pass to tr(), the constants that end up in one, and the texts of the menu template that
## the game shows. The English text is the key of its translations (see res://translations). What
## the commentators say is among them, for voices in other languages: so far they speak English.
class_name TranslationTexts
extends RefCounted

const ROOTS: PackedStringArray = ["res://scenes", "res://scripts"]
## Files and folders without texts for the player
const SKIPPED: PackedStringArray = [
	"res://scenes/ball/",
	"res://scenes/credits/",
	"res://scenes/end_credits/",
	"res://scenes/environments/",
	"res://scenes/tools/",
	"res://scenes/ui/hud/debug_hud.tscn",
	"res://scenes/player/player.tscn",
]
## Properties of scenes and resources that hold a text, and those that hold a list of them
const TEXT_PROPERTIES: String = (
	"text|tooltip_text|title|close_button_text|confirm_button_text|description|goal"
	+ "|tip|fact|product|display_name|location|country|one_player_text|two_players_text"
	+ "|effect|advice|wrong_choice|good_words|usual_words|bad_words"
)
## The names of options are shown with this behind them (see OptionControl.label_suffix).
const OPTION_PROPERTY: String = "option_name"
const OPTION_SUFFIX: String = " :"
const LIST_PROPERTIES: String = "option_titles|tips"
const LITERAL: String = '"((?:[^"\\\\]|\\\\.)*)"'
## Texts only seen in the editor or in debug builds: the game shows others in their place, or they
## are names
const SAMPLES: PackedStringArray = [
	"Debug",
	"12 mm",
	"12 km/h",
	"Continue US Open",
	"US Open",
	"FXAA",
	"SMAA",
	"English",
	"Deutsch",
	"Español",
	"Français",
	"Description",
	"Title",
	"Text",
	"C. Alcaraz",
	"Grand Slam  |  Hard",
	"Champion: C. Alcaraz",
	"SEASON 1",
	"Carlos Alcaraz",
	"World no. 3",
	"Next: Australian Open",
	"Play the Australian Open",
	"Jannik Sinner",
	"You lead 2-1",
	"US OPEN",
	"GRAND SLAM",
	"New York, USA  |  Men's Singles  |  128 players",
	"US OPEN CHAMPION",
	"Carlos",
	"Alcaraz",
	"ESP",
	"Upset! Quentin Halys knocks out (30) Alejandro Tabilo in the 3rd Round",
	"C. Alcaraz (2)",
	"CARLOS",
	"ALCARAZ",
	"183 cm",
	"Right-handed, two-handed backhand",
	"Into the R16  (3-0)",
	"0 points",
	"Bronze at 10",
	"Ball 1 / 10",
	"+3  TARGET",
	"10 balls",
	"3 points to silver",
	"PELOTA",
	"Jannik",
	"Sinner",
	"ITA",
	"PLAYER",
	"Artist",
	"Week",
	"THE BASELINE",
	"NATIONS CUP",
	"TEAMS",
	"7Q2M-0XKD-9F3A",
	"LT",
	"RT",
]
## Constants of scripts whose texts are translated where they are shown
const CONSTANTS: Dictionary[String, Array] = {
	"res://scenes/season/season_calendar.gd": ["MONTHS"],
	"res://scenes/season/screen/ranking_window.gd": ["FORM_WORDS"],
	"res://scenes/season/career/staff_member.gd": ["ROLE_NAMES", "ROLE_EFFECTS"],
	"res://scenes/season/career/ledger_entry.gd": ["KIND_NAMES"],
	"res://scenes/season/career/career_news.gd":
	[
		"SEASON_BEGINS",
		"SEASON_ENDS",
		"TITLE",
		"RUN",
		"CHAMPION",
		"NEW_FIRST",
		"NEW_BEST",
		"INJURY",
		"FIT_AGAIN",
		"TOGETHER",
		"HIRED",
		"UNPAID",
		"GOAL",
		"PREVIEW",
		"WORSE",
		"GOALS_REACHED",
		"GOALS_MISSED",
		"LEFT_FOR",
		"RIVAL_AHEAD",
		"RIVAL_BEATEN",
		"RIVAL_WINS",
		"QUALIFIED",
		"LUCKY_LOSER",
		"RETIRED",
		"NEWCOMER",
		"MEDALS",
		"OWN_MEDAL",
		"TEAM_CUP",
		"NATIONAL_PREVIEW",
	],
	"res://scenes/season/career/season_goals.gd": ["NAMES"],
	"res://scenes/menus/create_player/create_player_window.gd": ["HAIR_NAMES", "EYE_NAMES"],
	"res://scenes/tournament/tournament.gd": ["EARLY_ROUND_NAMES", "LATE_ROUND_NAMES"],
	"res://scenes/player/controllers/shot_feedback.gd": ["MISS_CAUSE_TEXT"],
	"res://scenes/training/drills/drill_runner.gd": ["WRONG_SHOT_TEXTS"],
	"res://scenes/tutorial/shot_check.gd": ["TEXTS"],
	"res://scripts/core/gameplay_settings.gd": ["DIFFICULTY_NAMES"],
	"res://scripts/core/online/online_play.gd":
	["NOBODY_ANSWERED", "OPPONENT_LEFT", "VERSIONS_DIFFER", "MODS_DIFFER"],
	"res://scripts/core/mods/mod_content.gd": ["KIND_NAMES"],
	"res://scenes/menus/online_menu/online_menu.gd": ["ROUTER_CLOSED"],
	"res://scenes/court/surfaces/court_surface.gd": ["SPEED_NAMES", "BOUNCE_NAMES"],
	"res://scenes/environments/venues/venue.gd": ["WIND_NAMES"],
}
## Texts of the menu template, and those made from names in scripts (medals, misses)
const OTHERS: PackedStringArray = [
	"%d m above the sea",
	"Indoors",
	"Your friend's code",
	"Bronze",
	"Silver",
	"Gold",
	"NET",
	"WIDE",
	"LONG",
	"OUT",
	"Actions & Inputs",
	"Add",
	"Already Assigned",
	"Any Moment Now...",
	"Are you sure you want to remove {key} from {action}?",
	"Are you sure you want to reset controls back to the defaults?",
	"Assign Key for {action}",
	"Audio",
	"Cancel",
	"Close",
	"Confirm",
	"Controls",
	"Credits",
	"Disabled for fullscreen",
	"Exit",
	"Focus here to assign inputs.",
	"Fullscreen :",
	"Gameplay",
	"Graphics",
	"Inputs",
	"Interface",
	"Listening for input...",
	"Loading Complete!",
	"Loading...",
	"Mute :",
	"New Game",
	"None",
	"On",
	"One Input Minimum",
	"Options",
	"Press again to confirm...",
	"Really exit the game?",
	"Remove",
	"Remove Key",
	"Remove Key for {action}",
	"Reset",
	"Reset to Default",
	"Resolution :",
	"Select a screen size",
	"Still Loading...",
	"V-Sync :",
	"Video",
	"{key} already assigned to {action}.",
	"Move Left",
	"Move Right",
	"Move Front",
	"Move Back",
	"Request Ball",
	"Open Drills",
	"Slice",
	"Challenge",
	"Drop Shot",
	"Primary",
	"Secondary",
	"Tertiary",
	"Left Trigger",
	"Right Trigger",
	"Left Shoulder",
	"Right Shoulder",
	"Button Start",
	"Button Back",
	"Master :",
	"Music :",
	"SFX :",
	"Umpire :",
	"Crowd :",
	"Commentary :",
	"Disabled",
	"Enabled",
	"Adaptive",
	"Mailbox",
]


## All texts, each once, in the order of the files they are in.
static func collect() -> PackedStringArray:
	var texts: Dictionary[String, bool] = {}
	for root in ROOTS:
		for path in _files(root):
			for text in _texts_of(path):
				if _is_text(text):
					texts[text] = true
	for path: String in CONSTANTS:
		var constants: Dictionary = (load(path) as Script).get_script_constant_map()
		for constant: String in CONSTANTS[path]:
			for text in _strings_in(constants[constant]):
				texts[text] = true
	for text in OTHERS:
		texts[text] = true
	return PackedStringArray(texts.keys())


static func _files(folder: String) -> PackedStringArray:
	var files: PackedStringArray = []
	for file in DirAccess.get_files_at(folder):
		files.append(folder.path_join(file))
	for sub_folder in DirAccess.get_directories_at(folder):
		files.append_array(_files(folder.path_join(sub_folder)))
	return files


static func _texts_of(path: String) -> PackedStringArray:
	for skipped in SKIPPED:
		if path.begins_with(skipped):
			return []
	match path.get_extension():
		"gd":
			return _matches(
				FileAccess.get_file_as_string(path), "\\b(?:tr|translate)\\(\\s*" + LITERAL
			)
		"tscn", "tres":
			var source: String = FileAccess.get_file_as_string(path)
			var texts: PackedStringArray = _matches(
				source, "(?m)^(?:%s) = %s" % [TEXT_PROPERTIES, LITERAL]
			)
			for option in _matches(source, "(?m)^%s = %s" % [OPTION_PROPERTY, LITERAL]):
				texts.append(option + OPTION_SUFFIX)
			for list in _matches(source, "(?m)^(?:%s) = (.*)$" % LIST_PROPERTIES, false):
				texts.append_array(_matches(list, LITERAL))
			return texts
	return []


## The first group of each match of `pattern` in `source`; with `unescape` the text of a literal.
static func _matches(source: String, pattern: String, unescape: bool = true) -> PackedStringArray:
	var found: PackedStringArray = []
	for result in RegEx.create_from_string(pattern).search_all(source):
		var text: String = result.get_string(1)
		found.append(text.c_unescape() if unescape else text)
	return found


## Whether there is something to translate: a word, and not a sample.
static func _is_text(text: String) -> bool:
	return text not in SAMPLES and RegEx.create_from_string("\\p{L}{2}").search(text) != null


static func _strings_in(value: Variant) -> PackedStringArray:
	if value is String:
		return [value]
	var strings: PackedStringArray = []
	if value is Dictionary:
		value = (value as Dictionary).values()
	for item: Variant in value:
		strings.append_array(_strings_in(item))
	return strings
