## Invents young players who are to join the tour in a career (see PlayerGenerator and NamePools).
class_name Newcomers
extends RefCounted

const FIRST_AGE: int = 17
const LAST_AGE: int = 20
## Ranks the first ratings are those of
const FIRST_RANK: int = 130
const LAST_RANK: int = 220
## How good they can become (average rating): most a little better than the lowest on the tour, one
## in a while as good as the best
const POTENTIAL: Vector2 = Vector2(71.0, 88.0)
## The higher, the rarer the great talents
const POTENTIAL_FALL: float = 1.8
## Mean and spread of their height (cm)
const HEIGHT: Vector2 = Vector2(187.0, 5.5)
const LEFT_HANDED_SHARE: float = 0.13
const ONE_HANDED_SHARE: float = 0.08
## Tries to find a name nobody on the tour has
const NAME_TRIES: int = 30


## Somebody nobody has heard of yet, with a last name not in `taken`, for the season `number`; from
## `country_code` if it is one with names, otherwise from anywhere.
static func invent(taken: PackedStringArray, number: int, country_code: String = "") -> SeasonEntry:
	var pools: NamePools = NamePools.load_pools()
	var row: Dictionary = {}
	for attempt in NAME_TRIES:
		var pool: NamePool = pools.of_country(country_code)
		if not pool:
			pool = pools.pick()
		row.first_name = pool.first_names[randi() % pool.first_names.size()]
		row.last_name = pool.last_names[randi() % pool.last_names.size()]
		row.country = pool.country
		row.country_code = pool.country_code
		if row.last_name not in taken:
			break
	row.age = randi_range(FIRST_AGE, LAST_AGE)
	row.height = clampi(roundi(randfn(HEIGHT.x, HEIGHT.y)), 172, 206)
	row.hand = "L" if randf() < LEFT_HANDED_SHARE else "R"
	row.backhand = 1 if randf() < ONE_HANDED_SHARE else 2
	row.rank = randi_range(FIRST_RANK, LAST_RANK)
	row.style = PlayerGenerator.STYLE_STATS.keys().pick_random()
	var rackets: PackedStringArray = PlayerGenerator.racket_names()
	row.racket = rackets[randi() % rackets.size()]
	var entry := SeasonEntry.new()
	entry.player = PlayerGenerator.generated(row)
	PlayerGenerator.apply_facts(entry.player, row)
	entry.player.stroke_style = PlayerGenerator.stroke_style_for(row)
	entry.player.rank = 0
	entry.first_season = number
	entry.is_newcomer = true
	entry.potential = lerpf(POTENTIAL.x, POTENTIAL.y, pow(randf(), POTENTIAL_FALL))
	return entry
