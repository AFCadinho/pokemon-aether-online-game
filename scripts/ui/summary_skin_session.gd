extends RefCounted
## Shared inventory and pending request across all open Summary cards.
const Catalog = preload("res://scripts/services/pokemon_skin_catalog.gd")

signal changed

var submit: Callable
var pending := false
var quantities: Dictionary[String, int] = {}


func set_inventory(items: Array) -> void:
	quantities.clear()
	for item: Dictionary in items:
		if bool(item.get("borrowed", false)):
			continue
		var id := Catalog.skin_for_item(str(item.get("itemId", "")))
		if not id.is_empty():
			quantities[id] = maxi(0, int(item.get("quantity", 0)))
	changed.emit()


func equipped(pokemon: Pokemon) -> String:
	var id := Catalog.skin_for_item(pokemon.skin_item_id)
	return id if Catalog.compatible(pokemon.species, id) else ""


func available(id: String) -> bool:
	return quantities.get(id, 0) > 0


func can_change(pokemon: Pokemon, id: String) -> bool:
	if pending or pokemon.owned_pokemon_id <= 0 or pokemon.borrowed or pokemon.rental_active:
		return false
	if id.is_empty():
		return not pokemon.skin_item_id.is_empty()
	return Catalog.compatible(pokemon.species, id) and available(id) and id != equipped(pokemon)
