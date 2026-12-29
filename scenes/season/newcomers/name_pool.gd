## Names of a country, for the invented players from there (see Newcomers).
class_name NamePool
extends Resource

@export var country: String = ""
@export var country_code: String = ""
## How many of the players come from here, against the other countries
@export_range(0.0, 10.0, 0.5) var weight: float = 1.0
@export var first_names: PackedStringArray = []
@export var last_names: PackedStringArray = []
