## Where an online match is hosted, as a short code to tell a friend ("7Q2M-0XKD-9F3A"): the IPv4
## address, the port and a checksum that finds typing mistakes. Letters and digits that look alike
## count as the same (O as 0, I and L as 1). An address can be typed in place of a code.
class_name JoinCode
extends RefCounted

const LETTERS: String = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const LOOK_ALIKES: Dictionary[String, String] = {"O": "0", "I": "1", "L": "1"}
const LENGTH: int = 12
const GROUP_LENGTH: int = 4
const BITS_PER_LETTER: int = 5
const CHECKSUM_BITS: int = 12

var host: String
var port: int


func _init(p_host: String, p_port: int) -> void:
	host = p_host
	port = p_port


## The code of the IPv4 address `address`, "" if it is none.
static func create(address: String, for_port: int) -> String:
	var parts: PackedStringArray = address.split(".")
	if parts.size() != 4 or not address.is_valid_ip_address():
		return ""
	var value: int = 0
	for part in parts:
		value = value << 8 | int(part)
	value = value << 16 | for_port
	value = value << CHECKSUM_BITS | _checksum(value)
	var code: String = ""
	for i in LENGTH:
		code = LETTERS[value & (LETTERS.length() - 1)] + code
		value >>= BITS_PER_LETTER
	for i in range(LENGTH - GROUP_LENGTH, 0, -GROUP_LENGTH):
		code = code.insert(i, "-")
	return code


## What the code or address `text` stands for, null if it is neither. An address without a port
## gets `usual_port`.
static func parse(text: String, usual_port: int) -> JoinCode:
	text = text.strip_edges()
	if "." in text or ":" in text:
		return _parse_address(text, usual_port)
	var value: int = 0
	var length: int = 0
	for letter in text.to_upper():
		if letter in "- ":
			continue
		var digit: int = LETTERS.find(LOOK_ALIKES.get(letter, letter))
		length += 1
		if digit < 0 or length > LENGTH:
			return null
		value = value << BITS_PER_LETTER | digit
	var checksum: int = value & ((1 << CHECKSUM_BITS) - 1)
	value >>= CHECKSUM_BITS
	if length != LENGTH or checksum != _checksum(value) or value & 0xFFFF == 0:
		return null
	var parts: PackedStringArray = []
	for shift: int in [40, 32, 24, 16]:
		parts.append(str(value >> shift & 0xFF))
	return JoinCode.new(".".join(parts), value & 0xFFFF)


## "example.org", "1.2.3.4:24870", "2001:db8::1" or "[2001:db8::1]:24870"
static func _parse_address(text: String, usual_port: int) -> JoinCode:
	if text.is_valid_ip_address():
		return JoinCode.new(text, usual_port)
	var name: String = text
	var port_text: String = str(usual_port)
	var colon: int = text.rfind(":")
	if colon >= 0:
		name = text.left(colon).trim_prefix("[").trim_suffix("]")
		port_text = text.substr(colon + 1)
	var found_port: int = int(port_text) if port_text.is_valid_int() else 0
	if name.is_empty() or " " in name or found_port < 1 or found_port > 0xFFFF:
		return null
	return JoinCode.new(name, found_port)


static func _checksum(value: int) -> int:
	return str(value).md5_text().left(3).hex_to_int()
