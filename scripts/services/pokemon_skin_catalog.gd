extends RefCounted
## Purely cosmetic. Empty skin ID always means the Pokémon's own appearance.
const Clone = preload("res://scripts/services/clone_model_skin.gd")
const SKINS := {
	"charizard-clone": {
		"species": "charizard", "item_id": "skin-charizard-clone",
		"name_key": "ui.pokemon_summary.skins.charizard",
		"sheet": "res://assets/pokemon_skins/charizard-clone.png",
		"model": Clone,
	},
	"blastoise-clone": {
		"species": "blastoise", "item_id": "skin-blastoise-clone",
		"name_key": "ui.pokemon_summary.skins.blastoise",
		"sheet": "res://assets/pokemon_skins/blastoise-clone.png",
		"model": Clone,
	},
	"venusaur-clone": {
		"species": "venusaur", "item_id": "skin-venusaur-clone",
		"name_key": "ui.pokemon_summary.skins.venusaur",
		"sheet": "res://assets/pokemon_skins/venusaur-clone.png",
		"model": Clone,
	},
}


static var _frames: Dictionary[String, SpriteFrames] = {}


static func skin_for_item(item_id: String) -> String:
	if item_id.begins_with("skin-"):
		for id: String in SKINS:
			if SKINS[id].item_id == item_id:
				return id
	return ""


static func has_equipped_skin(payload: Dictionary) -> bool:
	# Ownership transfers also require removal of skins unknown to this client.
	var item: Variant = payload.get("skinItemId", payload.get("skin_item_id"))
	return item != null and not str(item).strip_edges().is_empty()


static func equipped_id(species: String, item_id: String) -> String:
	var id := skin_for_item(item_id)
	return id if compatible(species, id) else ""


static func compatible(species: String, skin_id: String) -> bool:
	return SKINS.has(skin_id) and SKINS[skin_id].species == species.strip_edges().to_lower()


static func for_species(species: String) -> Array[String]:
	var result: Array[String] = []
	for skin_id: String in SKINS:
		if compatible(species, skin_id):
			result.append(skin_id)
	return result


## Apply before the arena converts the instance's materials to lighting shaders.
static func dress_actor(actor: Node, species: String, skin_id: String) -> void:
	if compatible(species, skin_id):
		var changes: Array = SKINS[skin_id].model.apply(actor, SKINS[skin_id].species)
		if not changes.is_empty():
			actor.set_meta("pokemon_skin", skin_id)


static func follower_frames(pokemon: Pokemon, skin_id: String) -> SpriteFrames:
	if compatible(pokemon.species, skin_id):
		if _frames.has(skin_id):
			return _frames[skin_id]
		var sheet: String = SKINS[skin_id].sheet
		if ResourceLoader.exists(sheet):
			var texture := load(sheet) as Texture2D
			if texture != null and texture.get_size() == Vector2(256, 256):
				_frames[skin_id] = FollowerSpriteService._build_sprite_frames(texture, pokemon.species)
				return _frames[skin_id]
	return FollowerSpriteService.get_sprite_frames(pokemon.species, pokemon.shiny)
