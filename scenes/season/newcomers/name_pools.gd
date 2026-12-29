## The names of all countries invented players come from. Edit them in name_pools.tres.
class_name NamePools
extends Resource

const PATH: String = "res://scenes/season/newcomers/name_pools.tres"

@export var pools: Array[NamePool] = []


static func load_pools() -> NamePools:
	return load(PATH)


## A country, those with more weight more often.
func pick() -> NamePool:
	var weights := PackedFloat32Array()
	for pool in pools:
		weights.append(pool.weight)
	return pools[RandomNumberGenerator.new().rand_weighted(weights)]


func of_country(country_code: String) -> NamePool:
	for pool in pools:
		if pool.country_code == country_code:
			return pool
	return null
