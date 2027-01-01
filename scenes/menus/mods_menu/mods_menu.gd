## The player's mods (see Mods): a list to turn them on and off, and what each is. New ones are
## added with a button or by dropping their zip onto the window. For those who make mods it shows
## the mistakes in them and packs their folder into a zip. What changed counts after a new start.
class_name ModsMenu
extends Control

## Errors listed for a mod
const SHOWN_ERRORS: int = 8

@export var row_scene: PackedScene

var _mod: Mod
## Zip that waits for the player to agree that it replaces an installed mod
var _new_file: String = ""

@onready var _rows: VBoxContainer = %Rows
@onready var _empty_label: Label = %EmptyLabel
@onready var _details: Control = %Details
@onready var _name_label: Label = %NameLabel
@onready var _author_label: Label = %AuthorLabel
@onready var _summary_label: Label = %SummaryLabel
@onready var _description_label: Label = %DescriptionLabel
@onready var _error_label: Label = %ErrorLabel
@onready var _homepage_button: Button = %HomepageButton
@onready var _pack_button: Button = %PackButton
@onready var _remove_button: Button = %RemoveButton
@onready var _message_label: Label = %MessageLabel
@onready var _add_button: Button = %AddButton
@onready var _folder_button: Button = %FolderButton
@onready var _restart_button: Button = %RestartButton
@onready var _back_button: Button = %BackButton
@onready var _file_dialog: FileDialog = %FileDialog
@onready var _replace_confirmation: ConfirmationOverlaidWindow = %ReplaceConfirmation
@onready var _remove_confirmation: ConfirmationOverlaidWindow = %RemoveConfirmation


func _ready() -> void:
	_add_button.pressed.connect(_file_dialog.popup_centered_ratio.bind(0.6))
	_file_dialog.file_selected.connect(_add)
	get_window().files_dropped.connect(_on_files_dropped)
	_folder_button.pressed.connect(_open_folder.bind(Mods.folder))
	_homepage_button.pressed.connect(_on_homepage_pressed)
	_pack_button.pressed.connect(_on_pack_pressed)
	_remove_button.pressed.connect(_remove_confirmation.show)
	_replace_confirmation.confirmed.connect(_install)
	_remove_confirmation.confirmed.connect(_on_remove_confirmed)
	_restart_button.pressed.connect(Mods.restart)
	_back_button.pressed.connect(queue_free)
	Mods.scan()
	_message_label.text = ""
	if Mods.crashed_mod:
		_message_label.text = (
			tr("The game did not start with the mod '%s', so it was turned off.") % Mods.crashed_mod
		)
	_list_mods()
	_back_button.grab_focus()


func _list_mods() -> void:
	for row in _rows.get_children():
		row.queue_free()
	for mod in Mods.all:
		var row: ModRow = row_scene.instantiate()
		_rows.add_child(row)
		row.show_mod(mod)
		row.selected.connect(_show_mod.bind(mod))
		row.switched.connect(_on_switched.bind(row, mod))
	_empty_label.visible = Mods.all.is_empty()
	_show_mod(Mods.all[0] if Mods.all else null)


func _show_mod(mod: Mod) -> void:
	_mod = mod
	_details.visible = mod != null
	_restart_button.visible = Mods.needs_restart()
	if not mod:
		return
	Mods.examine(mod)
	_name_label.text = "%s  %s" % [mod.title(), mod.info.version]
	_author_label.text = tr("by %s") % mod.info.author if mod.info.author else ""
	_summary_label.text = mod.summary
	_description_label.text = mod.info.description
	_error_label.visible = not mod.errors.is_empty()
	_error_label.text = _errors_of(mod)
	_homepage_button.visible = not mod.info.homepage.is_empty() and mod.errors.is_empty()
	_homepage_button.tooltip_text = mod.info.homepage
	_pack_button.visible = mod.archive.is_folder
	_pack_button.disabled = not mod.errors.is_empty()


static func _errors_of(mod: Mod) -> String:
	var lines: PackedStringArray = mod.errors.slice(0, SHOWN_ERRORS)
	if mod.errors.size() > SHOWN_ERRORS:
		lines.append("+ %d" % (mod.errors.size() - SHOWN_ERRORS))
	return "\n".join(lines)


func _on_switched(is_on: bool, row: ModRow, mod: Mod) -> void:
	Mods.set_enabled(mod, is_on)
	row.show_mod(mod)
	_show_mod(mod)


func _on_files_dropped(files: PackedStringArray) -> void:
	if _replace_confirmation.visible or _remove_confirmation.visible:
		return
	if files.size() == 1:
		_add(files[0])
	else:
		_message_label.text = tr("Add one mod at a time.")


## Adds the mod in the zip `path`; the player is asked before it replaces one.
func _add(path: String) -> void:
	_new_file = path
	var mod: Mod = Mod.open(path)
	var old: Mod = Mods.find(mod.info.id) if mod.errors.is_empty() else null
	if not old:
		_install()
		return
	_replace_confirmation.text = (
		tr("%s %s by %s replaces %s %s by %s.")
		% [
			mod.title(),
			mod.info.version,
			mod.info.author if mod.info.author else "?",
			old.title(),
			old.info.version,
			old.info.author if old.info.author else "?",
		]
	)
	_replace_confirmation.show()


func _install() -> void:
	var mod: Mod = Mods.install(_new_file)
	if not mod.errors.is_empty():
		_message_label.text = (
			"%s\n%s" % [tr("%s was not added:") % _new_file.get_file(), _errors_of(mod)]
		)
		return
	_message_label.text = tr("%s was added.") % mod.title()
	_list_mods()
	_show_mod(mod)


func _on_homepage_pressed() -> void:
	# Checked when the mod was read, too: nothing but a web page may be opened.
	if _mod.info.homepage.begins_with("https://"):
		OS.shell_open(_mod.info.homepage)


func _on_pack_pressed() -> void:
	var path: String = Mods.pack(_mod)
	if path.is_empty():
		_message_label.text = tr("The mod could not be packed.")
		return
	_message_label.text = tr("%s is ready to be passed on.") % path.get_file()
	_open_folder(Mods.packed_folder)


func _on_remove_confirmed() -> void:
	var title: String = _mod.title()
	if Mods.remove(_mod):
		_message_label.text = tr("%s was moved to the trash.") % title
	else:
		_message_label.text = tr("%s could not be removed.") % title
	_list_mods()


static func _open_folder(folder: String) -> void:
	OS.shell_show_in_file_manager(ProjectSettings.globalize_path(folder), true)
