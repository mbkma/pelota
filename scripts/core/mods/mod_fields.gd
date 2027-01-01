## The fields of an object in a mod's JSON file, read one by one: each has to have the right kind
## and size of value, and none may be left over at the end, so that a misspelled name is found.
class_name ModFields
extends RefCounted

const TEXT_LENGTH: int = 80

## The file and the fields leading to this object, for the messages
var place: String

var _reader: ModReader
var _values: Dictionary
var _known: Dictionary[String, bool] = {}


func _init(reader: ModReader, object: Dictionary, at_place: String) -> void:
	_reader = reader
	_values = object
	place = at_place


func has(key: String) -> bool:
	return _values.has(key)


## Notes that the value of `key` is wrong: `reason` goes on after its name.
func refuse(key: String, reason: String) -> void:
	_reader.errors.append("%s: '%s' %s." % [place, key.left(40).c_escape(), reason])


## Notes every field nobody asked for.
func refuse_others() -> void:
	for key: Variant in _values:
		if not _known.has(str(key)):
			refuse(str(key), "is unknown")


## The plain text of `key`: one line, and without the brackets of formatted text.
func text(key: String, default: String = "", max_length: int = TEXT_LENGTH) -> String:
	var value: Variant = _take(key, default)
	if not value is String:
		refuse(key, "has to be a text")
		return default
	if value.length() > max_length:
		refuse(key, "is longer than %d letters" % max_length)
		return default
	for i in value.length():
		if value.unicode_at(i) < 32 or value.unicode_at(i) == 127 or value[i] in "[]":
			refuse(key, "has letters that are not allowed")
			return default
	return value.strip_edges()


func number(key: String, default: float, lowest: float, highest: float) -> float:
	var value: Variant = _take(key, default)
	if not (value is float or value is int) or not is_finite(value):
		refuse(key, "has to be a number")
		return default
	if value < lowest or value > highest:
		refuse(key, "has to be from %s to %s" % [String.num(lowest, 3), String.num(highest, 3)])
		return default
	return value


func whole(key: String, default: int, lowest: int, highest: int) -> int:
	var value: float = number(key, default, lowest, highest)
	if value != floorf(value):
		refuse(key, "has to be a whole number")
		return default
	return int(value)


func truth(key: String, default: bool) -> bool:
	var value: Variant = _take(key, default)
	if not value is bool:
		refuse(key, "has to be true or false")
		return default
	return value


## A color like "#1e90ff"
func color(key: String, default: Color) -> Color:
	if not has(key):
		return default
	var value: Variant = _take(key, "")
	if not (value is String and value.begins_with("#") and Color.html_is_valid(value)):
		refuse(key, 'has to be a color like "#1e90ff"')
		return default
	return Color.html(value)


## One of `choices`
func choice(key: String, default: String, choices: PackedStringArray) -> String:
	var value: Variant = _take(key, default)
	if not value is String or not value in choices:
		refuse(key, "has to be one of: " + ", ".join(choices))
		return default
	return value


## The resource of the game that `key` names: the name of a file in `folder`; null without one.
func resource(key: String, folder: String, extension: String = ".tres") -> Resource:
	if not has(key):
		refuse(key, "is missing")
		return null
	var name: String = choice(key, "", names_in(folder, "", extension))
	return load(folder + name + extension) if name else null


## Two numbers
func vector(key: String, default: Vector2, limit: float) -> Vector2:
	if not has(key):
		return default
	var value: Variant = _take(key, [])
	var is_right: bool = value is Array and value.size() == 2
	for part: Variant in value if is_right else []:
		is_right = is_right and part is float and absf(part) <= limit
	if not is_right:
		refuse(key, "has to be two numbers up to %s" % str(limit))
		return default
	return Vector2(value[0], value[1])


## The fields of the object `key`, without any if there is none.
func object(key: String) -> ModFields:
	var value: Variant = _take(key, {})
	if not value is Dictionary:
		refuse(key, "has to be an object in { }")
		value = {}
	return ModFields.new(_reader, value, "%s, %s" % [place, key])


## The fields of each object in the list `key`
func objects(key: String, max_count: int) -> Array[ModFields]:
	var value: Variant = _take(key, [])
	if not value is Array or value.size() > max_count:
		refuse(key, "has to be a list in [ ] of at most %d" % max_count)
		return []
	var all: Array[ModFields] = []
	for i: int in value.size():
		if not value[i] is Dictionary:
			refuse(key, "has to be a list of objects in { }")
			return []
		all.append(ModFields.new(_reader, value[i], "%s, %s %d" % [place, key, i + 1]))
	return all


## Sets those of the `properties` of `resource` that are given; empty: all simple ones it has. The
## ranges and choices are those the property has in the editor.
func fill(resource: Resource, properties: PackedStringArray = []) -> void:
	for property in resource.get_property_list():
		if (
			not property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE
			or not property.usage & PROPERTY_USAGE_EDITOR
			or not (properties.is_empty() or property.name in properties)
			or not has(property.name)
		):
			continue
		var old: Variant = resource.get(property.name)
		match property.type:
			TYPE_BOOL:
				resource.set(property.name, truth(property.name, old))
			TYPE_STRING:
				resource.set(property.name, text(property.name, old))
			TYPE_COLOR:
				resource.set(property.name, color(property.name, old))
			TYPE_INT, TYPE_FLOAT:
				resource.set(property.name, _numeric(property, old))


## A number or a choice, as the editor would take it
func _numeric(property: Dictionary, old: Variant) -> Variant:
	var hints: PackedStringArray = property.hint_string.split(",")
	if property.hint == PROPERTY_HINT_ENUM:
		var numbers: Dictionary[String, int] = {}
		for i in hints.size():
			var parts: PackedStringArray = hints[i].split(":")
			numbers[parts[0].to_snake_case()] = int(parts[1]) if parts.size() > 1 else i
		var names: PackedStringArray = numbers.keys()
		return numbers[choice(property.name, numbers.find_key(old), names)]
	# Without a range in the editor: anything up to ten times as much.
	var limits := Vector2(minf(old * 10.0, 0.0), maxf(old * 10.0, 1.0))
	if property.hint == PROPERTY_HINT_RANGE:
		limits = Vector2(float(hints[0]), float(hints[1]))
	if property.type == TYPE_INT:
		return whole(property.name, old, ceili(limits.x), floori(limits.y))
	return number(property.name, old, limits.x, limits.y)


## The names of the files in `folder` that begin with `prefix` and end with `suffix`, without both
static func names_in(folder: String, prefix: String, suffix: String) -> PackedStringArray:
	var names: PackedStringArray = []
	for file in ResourceLoader.list_directory(folder):
		if file.begins_with(prefix) and file.ends_with(suffix):
			names.append(file.trim_prefix(prefix).trim_suffix(suffix))
	return names


func _take(key: String, default: Variant) -> Variant:
	_known[key] = true
	return _values.get(key, default)
