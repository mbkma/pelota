## Reads the JSON files, pictures and sounds of a mod and notes the mistakes in them. Pictures and
## sounds become resources of the game here, made from the raw data: Godot's own resource files,
## which may have scripts in them, are never loaded from a mod.
class_name ModReader
extends RefCounted

const PICTURES: PackedStringArray = ["png", "jpg", "jpeg"]
const SOUNDS: PackedStringArray = ["ogg", "wav"]
const MAX_JSON_SIZE: int = 1024 * 1024
const MAX_PICTURE_SIDE: int = 4096
## Pixels of all pictures of a mod together: a small file can unpack to a huge picture.
const MAX_PIXELS: int = 128 * 1024 * 1024

var archive: ModArchive
## What is wrong with the mod, for its author; empty if nothing is
var errors: PackedStringArray = []
## Pictures and sounds read so far, by their files
var media: Dictionary[String, Resource] = {}

var _pixels: int = 0


func _init(of_archive: ModArchive) -> void:
	archive = of_archive
	if not archive.error.is_empty():
		errors.append(archive.error)


## The object in the JSON file `file`, empty if there is a mistake.
func read_json(file: String) -> Dictionary:
	if not archive.has(file):
		# The archive has told why.
		return {}
	if archive.files[file] > MAX_JSON_SIZE:
		errors.append("%s: larger than %s." % [file, String.humanize_size(MAX_JSON_SIZE)])
		return {}
	var json := JSON.new()
	if json.parse(archive.read(file).get_string_from_utf8()) != OK:
		errors.append(
			"%s, line %d: %s." % [file, json.get_error_line() + 1, json.get_error_message()]
		)
		return {}
	if not json.data is Dictionary:
		errors.append("%s: has to be an object in { }." % file)
		return {}
	return json.data


## The picture `file`, null if it cannot be used.
func read_picture(file: String) -> ImageTexture:
	if media.has(file):
		return media[file] as ImageTexture
	if not (archive.has(file) and file.get_extension() in PICTURES):
		errors.append("There is no picture '%s'." % file.left(80).c_escape())
		return null
	var image: Image = _decode_picture(file, archive.read(file))
	if not image:
		return null
	image.generate_mipmaps()
	media[file] = ImageTexture.create_from_image(image)
	return media[file]


## The picture in `data`, null if it is none or too large. Its size is looked up in the header
## before anything is unpacked.
func _decode_picture(file: String, data: PackedByteArray) -> Image:
	var is_png: bool = file.get_extension() == "png"
	var size: Vector2i = _png_size(data) if is_png else _jpg_size(data)
	if size.x < 1 or size.y < 1:
		errors.append("%s: this is no %s file." % [file, "PNG" if is_png else "JPG"])
		return null
	if maxi(size.x, size.y) > MAX_PICTURE_SIDE:
		errors.append("%s: larger than %d pixels." % [file, MAX_PICTURE_SIDE])
		return null
	_pixels += size.x * size.y
	if _pixels > MAX_PIXELS:
		errors.append("%s: the pictures are too large altogether." % file)
		return null
	var image := Image.new()
	var result: Error = (
		image.load_png_from_buffer(data) if is_png else image.load_jpg_from_buffer(data)
	)
	if result != OK or image.get_size() != size:
		errors.append("%s: the picture is damaged." % file)
		return null
	return image


## The sound `file`, null if it cannot be used.
func read_sound(file: String) -> AudioStream:
	if media.has(file):
		return media[file] as AudioStream
	if not (archive.has(file) and file.get_extension() in SOUNDS):
		errors.append("There is no sound '%s'." % file.left(80).c_escape())
		return null
	var data: PackedByteArray = archive.read(file)
	var stream: AudioStream
	if file.get_extension() == "ogg" and _begins_with(data, "OggS"):
		stream = AudioStreamOggVorbis.load_from_buffer(data)
	elif file.get_extension() == "wav" and _begins_with(data, "RIFF"):
		stream = AudioStreamWAV.load_from_buffer(data)
	if not stream or stream.get_length() <= 0.0:
		errors.append("%s: this is no OGG Vorbis or WAV sound." % file)
		return null
	media[file] = stream
	return stream


static func _begins_with(data: PackedByteArray, letters: String) -> bool:
	return data.slice(0, letters.length()) == letters.to_ascii_buffer()


## Width and height in the header of a PNG file, zero if it is none
static func _png_size(data: PackedByteArray) -> Vector2i:
	if data.size() < 33 or data.slice(0, 8).hex_encode() != "89504e470d0a1a0a":
		return Vector2i.ZERO
	return Vector2i(_big_endian(data, 16, 4), _big_endian(data, 20, 4))


## Width and height in the header of a JPG file, zero if it is none
static func _jpg_size(data: PackedByteArray) -> Vector2i:
	if data.size() < 4 or _big_endian(data, 0, 2) != 0xFFD8:
		return Vector2i.ZERO
	var at: int = 2
	while at + 9 <= data.size() and data[at] == 0xFF:
		var marker: int = data[at + 1]
		# The frame header: C0 to CF, but for three others in between
		if marker >= 0xC0 and marker <= 0xCF and not marker in [0xC4, 0xC8, 0xCC]:
			return Vector2i(_big_endian(data, at + 7, 2), _big_endian(data, at + 5, 2))
		at += 2 + maxi(_big_endian(data, at + 2, 2), 2)
	return Vector2i.ZERO


static func _big_endian(data: PackedByteArray, at: int, count: int) -> int:
	var value: int = 0
	for i in count:
		value = value << 8 | data[at + i]
	return value
