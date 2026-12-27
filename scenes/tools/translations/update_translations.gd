## Brings the translations in res://translations up to date with the texts of the game: adds what
## is missing with an empty translation to fill in, and drops what the game does not say any more.
##
##     godot --headless --path . res://scenes/tools/translations/update_translations.tscn
extends Node

const FOLDER: String = "res://translations"


func _ready() -> void:
	var texts: PackedStringArray = TranslationTexts.collect()
	for file in DirAccess.get_files_at(FOLDER):
		if file.get_extension() == "po":
			_update(FOLDER.path_join(file), texts)
	# Quitting while the debug menu still reads the hardware information does not end the game.
	while DebugMenu.thread.is_alive():
		await get_tree().process_frame
	get_tree().quit()


func _update(path: String, texts: PackedStringArray) -> void:
	var language: String = path.get_file().get_basename()
	var old: Translation = load(path)
	var blocks: PackedStringArray = [
		(
			'msgid ""\nmsgstr ""\n"Language: %s\\n"\n"Content-Type: text/plain; charset=UTF-8\\n"'
			% language
		)
	]
	var missing: int = 0
	for text in texts:
		var translated: String = old.get_message(text)
		missing += int(translated.is_empty())
		blocks.append("msgid %s\nmsgstr %s" % [_quoted(text), _quoted(translated)])
	FileAccess.open(path, FileAccess.WRITE).store_string("\n\n".join(blocks) + "\n")
	print("%s: %d texts, %d to translate" % [path, texts.size(), missing])


func _quoted(text: String) -> String:
	return '"%s"' % text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
