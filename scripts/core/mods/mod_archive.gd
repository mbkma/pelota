## The files of a mod: a zip file, or a folder while the mod is being made. Nothing in it is
## trusted: only the kinds of files that hold data are let in, a zip is never unpacked to the disk,
## and the sizes in its directory are checked before anything of it is read. Scripts, scenes,
## resources and game packs, which could all run code, have no way in.
class_name ModArchive
extends RefCounted

const MANIFEST: String = "mod.json"
const EXTENSIONS: PackedStringArray = [
	"json", "png", "jpg", "jpeg", "ogg", "wav", "po", "md", "txt"
]
## Files without an extension that are let in, too
const PLAIN_FILES: PackedStringArray = ["LICENSE", "README"]
## What the file managers of some systems add to a zip: left out
const IGNORED: PackedStringArray = ["__MACOSX", "Thumbs.db", "desktop.ini"]
const PATH_PATTERN: String = "^[A-Za-z0-9_][A-Za-z0-9 _.()+-]*(/[A-Za-z0-9_][A-Za-z0-9 _.()+-]*)*$"
const MAX_ZIP_SIZE: int = 256 * 1024 * 1024
const MAX_FILES: int = 2000
const MAX_FILE_SIZE: int = 64 * 1024 * 1024
const MAX_TOTAL_SIZE: int = 512 * 1024 * 1024
const MAX_DEPTH: int = 8

## Parts of a zip file (see its specification, APPNOTE.TXT)
const ZIP_END_SIGNATURE: int = 0x06054b50
const ZIP_END_SIZE: int = 22
const ZIP64_LOCATOR_SIGNATURE: int = 0x07064b50
const ZIP64_LOCATOR_SIZE: int = 20
const ZIP_ENTRY_SIGNATURE: int = 0x02014b50
const ZIP_ENTRY_SIZE: int = 46
const ZIP_ENCRYPTED_FLAG: int = 1
const ZIP_METHODS: PackedInt32Array = [0, 8]

var path: String
var is_folder: bool = false
## Why the files are refused, empty if they are fine
var error: String = ""
## Size of every file, by its path in the mod
var files: Dictionary[String, int] = {}

## Folder in the zip everything is in, with its "/"; empty if there is none
var _root: String = ""
var _zip: ZIPReader


## The files of the zip or folder `at_path`; see `error` for whether they can be used.
static func open(at_path: String) -> ModArchive:
	var archive := ModArchive.new()
	archive.path = at_path
	archive.is_folder = DirAccess.dir_exists_absolute(at_path)
	var found: Dictionary[String, int] = {}
	if archive.is_folder:
		archive._list_folder("", 0, found)
	else:
		found = archive._list_zip()
	if archive.error.is_empty():
		archive._take_files(found)
	if not archive.error.is_empty():
		archive.files.clear()
	return archive


func has(file: String) -> bool:
	return files.has(file)


## The content of `file`, empty if it cannot be read.
func read(file: String) -> PackedByteArray:
	if not files.has(file):
		return []
	if is_folder:
		return FileAccess.get_file_as_bytes(path.path_join(file))
	if not _zip:
		_zip = ZIPReader.new()
		if _zip.open(path) != OK:
			return []
	return _zip.read_file(_root + file)


## Lets go of the zip, which cannot be replaced on Windows while it is open. Reading opens it again.
func close() -> void:
	_zip = null


## The files right in `folder` with one of `extensions`, sorted.
func list(folder: String, extensions: PackedStringArray) -> PackedStringArray:
	var found: PackedStringArray = []
	for file in files:
		if file.get_base_dir() == folder and file.get_extension() in extensions:
			found.append(file)
	found.sort()
	return found


## Writes all files into the zip `to_path`, to pass the mod on.
func pack(to_path: String) -> Error:
	var packer := ZIPPacker.new()
	var result: Error = packer.open(to_path)
	if result != OK:
		return result
	var names: Array = files.keys()
	names.sort()
	for file: String in names:
		result = packer.start_file(file)
		if result == OK:
			result = packer.write_file(read(file))
		packer.close_file()
		if result != OK:
			break
	packer.close()
	return result


## Takes the files `found` if all of them are allowed, without what system tools added.
func _take_files(found: Dictionary[String, int]) -> void:
	_root = _find_root(found)
	var allowed_path := RegEx.create_from_string(PATH_PATTERN)
	var lower_names: Dictionary[String, bool] = {}
	var total: int = 0
	for full_name in found:
		if _is_ignored(full_name):
			continue
		var file: String = full_name.trim_prefix(_root)
		if not allowed_path.search(file):
			error = "The file name '%s' is not allowed." % full_name.left(80).c_escape()
		elif not (file.get_extension() in EXTENSIONS or file.get_file() in PLAIN_FILES):
			error = "'%s' is not allowed: a mod has only %s files." % [file, ", ".join(EXTENSIONS)]
		elif lower_names.has(file.to_lower()):
			error = "There are two files '%s'." % file
		elif found[full_name] > MAX_FILE_SIZE:
			error = "'%s' is larger than %s." % [file, String.humanize_size(MAX_FILE_SIZE)]
		total += found[full_name]
		if total > MAX_TOTAL_SIZE:
			error = "The mod is larger than %s." % String.humanize_size(MAX_TOTAL_SIZE)
		if not error.is_empty():
			return
		lower_names[file.to_lower()] = true
		files[file] = found[full_name]
	if not files.has(MANIFEST):
		error = "There is no %s in it: this is no mod for Pelota." % MANIFEST


## A zip made of a folder often has everything in that folder.
static func _find_root(found: Dictionary[String, int]) -> String:
	if found.has(MANIFEST):
		return ""
	var root: String = ""
	for file in found:
		if _is_ignored(file):
			continue
		var folder: String = file.get_slice("/", 0) + "/"
		if root.is_empty():
			root = folder
		if folder != root or not "/" in file:
			return ""
	return root if found.has(root + MANIFEST) else ""


static func _is_ignored(file: String) -> bool:
	for part in file.split("/"):
		# Names like "..", "..." are no hidden files, but refused.
		if (
			part in IGNORED
			or (part.begins_with(".") and not part.begins_with("..") and part != ".")
		):
			return true
	return false


## Adds the files in `folder` of the mod to `found`. Links are left out: they may lead anywhere.
func _list_folder(folder: String, depth: int, found: Dictionary[String, int]) -> void:
	var dir := DirAccess.open(path.path_join(folder))
	if not dir or depth > MAX_DEPTH:
		error = "The folder '%s' cannot be read." % folder
		return
	for file in dir.get_files():
		var name: String = folder.path_join(file)
		if dir.is_link(file) or _is_ignored(name):
			continue
		found[name] = FileAccess.get_size(path.path_join(name))
		if found.size() > MAX_FILES:
			error = "There are more than %d files." % MAX_FILES
			return
	for sub_folder in dir.get_directories():
		if not dir.is_link(sub_folder) and not _is_ignored(sub_folder):
			_list_folder(folder.path_join(sub_folder), depth + 1, found)


## The files in the zip's directory with their unpacked sizes, none if it is refused.
func _list_zip() -> Dictionary[String, int]:
	var file := FileAccess.open(path, FileAccess.READ)
	error = _check_zip(file) if file else "The file cannot be opened."
	if not error.is_empty():
		return {}
	file.seek(file.get_length() - ZIP_END_SIZE)
	var end: PackedByteArray = file.get_buffer(ZIP_END_SIZE)
	file.seek(end.decode_u32(16))
	return _read_zip_directory(file.get_buffer(end.decode_u32(12)), end.decode_u16(10))


## Why the zip is refused, empty if it is fine. It has to be a plain one, in which there is exactly
## one way to read the directory: so what is checked here is what the engine's reader finds later.
static func _check_zip(file: FileAccess) -> String:
	var length: int = file.get_length()
	if length > MAX_ZIP_SIZE:
		return "The file is larger than %s." % String.humanize_size(MAX_ZIP_SIZE)
	if length < ZIP_END_SIZE:
		return "This is no zip file."
	if length >= ZIP_END_SIZE + ZIP64_LOCATOR_SIZE:
		file.seek(length - ZIP_END_SIZE - ZIP64_LOCATOR_SIZE)
		if file.get_32() == ZIP64_LOCATOR_SIGNATURE:
			return "This is no plain zip file."
	file.seek(length - ZIP_END_SIZE)
	var end: PackedByteArray = file.get_buffer(ZIP_END_SIZE)
	if (
		end.decode_u32(0) != ZIP_END_SIGNATURE
		or _has_signature_after(end, 1)
		or end.decode_u32(4) != 0
		or end.decode_u16(8) != end.decode_u16(10)
		or end.decode_u16(20) != 0
		or end.decode_u32(16) + end.decode_u32(12) != length - ZIP_END_SIZE
	):
		return "This is no plain zip file."
	if end.decode_u16(10) > MAX_FILES:
		return "There are more than %d files." % MAX_FILES
	return ""


static func _has_signature_after(end: PackedByteArray, start: int) -> bool:
	for i in range(start, end.size() - 3):
		if end.decode_u32(i) == ZIP_END_SIGNATURE:
			return true
	return false


func _read_zip_directory(directory: PackedByteArray, count: int) -> Dictionary[String, int]:
	var found: Dictionary[String, int] = {}
	var at: int = 0
	for i in count:
		if (
			at + ZIP_ENTRY_SIZE > directory.size()
			or directory.decode_u32(at) != ZIP_ENTRY_SIGNATURE
			or directory.decode_u16(at + 8) & ZIP_ENCRYPTED_FLAG
			or not directory.decode_u16(at + 10) in ZIP_METHODS
		):
			error = "The zip file is damaged, or packed in a way the game does not read."
			return {}
		var name_length: int = directory.decode_u16(at + 28)
		var name_end: int = at + ZIP_ENTRY_SIZE + name_length
		var name: String = directory.slice(at + ZIP_ENTRY_SIZE, name_end).get_string_from_ascii()
		if name.length() != name_length or found.has(name):
			error = "The zip file is damaged."
			return {}
		# An entry ending with "/" is a folder.
		if not name.ends_with("/"):
			found[name] = directory.decode_u32(at + 24)
		at = name_end + directory.decode_u16(at + 30) + directory.decode_u16(at + 32)
	if at != directory.size():
		error = "The zip file is damaged."
		return {}
	return found
