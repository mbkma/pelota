## Reads translations from a gettext file (.po) of a mod: the English texts ("msgid") and what they
## are in the other language ("msgstr"). Texts that are not translated yet are left out.
class_name PoFile
extends RefCounted

const MAX_SIZE: int = 4 * 1024 * 1024
const LINE: String = '^(msgid|msgstr)?\\s*"((?:[^"\\\\]|\\\\.)*)"$'
## What is filled into a text: "%d", "%s", "{name}"
const PLACEHOLDER: String = "%[-+0-9.]*[a-z%]|\\{\\w+\\}"

static var _placeholder := RegEx.create_from_string(PLACEHOLDER)


## The texts in `file`; mistakes are noted by `reader`.
static func read(reader: ModReader, file: String) -> Translation:
	var translation := Translation.new()
	if reader.archive.files[file] > MAX_SIZE:
		reader.errors.append("%s: larger than %s." % [file, String.humanize_size(MAX_SIZE)])
		return translation
	var line_pattern := RegEx.create_from_string(LINE)
	var texts: Dictionary[String, String] = {"msgid": "", "msgstr": ""}
	# Which of the two the line belongs to; texts can go on over several lines.
	var part: String = "msgid"
	var lines: PackedStringArray = reader.archive.read(file).get_string_from_utf8().split("\n")
	for i in lines.size():
		var line: String = lines[i].strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		var found: RegExMatch = line_pattern.search(line)
		if not found:
			reader.errors.append("%s, line %d: cannot be read." % [file, i + 1])
			return translation
		if found.get_string(1):
			part = found.get_string(1)
			if part == "msgid":
				_add(translation, texts, reader, file)
				texts["msgstr"] = ""
			texts[part] = ""
		texts[part] += found.get_string(2).c_unescape()
	_add(translation, texts, reader, file)
	return translation


## What is filled into `text`, in its order
static func placeholders(text: String) -> Array:
	return _placeholder.search_all(text).map(
		func(result: RegExMatch) -> String: return result.get_string()
	)


## Other placeholders than in the English text would break what is filled in.
static func _add(
	translation: Translation, texts: Dictionary[String, String], reader: ModReader, file: String
) -> void:
	if texts["msgid"].is_empty() or texts["msgstr"].is_empty():
		return
	if placeholders(texts["msgid"]) != placeholders(texts["msgstr"]):
		reader.errors.append(
			"%s: '%s' needs the same %% and { } as in English." % [file, texts["msgid"].left(60)]
		)
		return
	translation.add_message(texts["msgid"], texts["msgstr"])
