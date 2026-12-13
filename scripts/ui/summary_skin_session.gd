extends RefCounted
## Local Summary prototype only. No inventory requests or writes to Pokémon data.
const Catalog = preload("res://scripts/services/pokemon_skin_catalog.gd")

signal changed

# One test copy of each item per overlay. Card selections are not equipment.
var _wearers: Dictionary[String, String] = {}


static func owner_key(pokemon: Pokemon) -> String:
	if pokemon.owned_pokemon_id > 0:
		return "owned:%d" % pokemon.owned_pokemon_id
	if not pokemon.instance_id.is_empty():
		return "instance:" + pokemon.instance_id
	return "local:%d" % pokemon.get_instance_id()


func equipped(pokemon: Pokemon) -> String:
	var key := owner_key(pokemon)
	for id: String in _wearers:
		if _wearers[id] == key and Catalog.compatible(pokemon.species, id):
			return id
	return ""


func available(id: String) -> bool:
	return Catalog.SKINS.has(id) and not _wearers.has(id)


func equip(pokemon: Pokemon, id: String) -> bool:
	if not id.is_empty() and (not Catalog.compatible(pokemon.species, id) or not available(id)):
		return false
	var previous := equipped(pokemon)
	if previous == id:
		return false
	_wearers.erase(previous)
	if not id.is_empty():
		_wearers[id] = owner_key(pokemon)
	changed.emit()
	return true
