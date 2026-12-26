extends RefCounted
## Purely cosmetic. Empty skin ID always means the Pokémon's own appearance.
const Clone = preload("res://scripts/services/clone_model_skin.gd")
const SKINS := {
	"lapras-silph-crystal": {
		"species": "lapras", "item_id": "skin-lapras-silph-crystal",
		"name_key": "ui.pokemon_summary.skins.lapras_crystal",
		"collection": "silph",
		"sheet": "res://assets/pokemon_skins/lapras-silph-crystal.png",
		"shiny_sheet": "res://assets/pokemon_skins/lapras-silph-crystal-shiny.png",
		"model": preload("res://scripts/services/silph_crystal_lapras.gd"),
	},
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
	"mewtwo-armored": {
		"species": "mewtwo", "item_id": "skin-mewtwo-armored",
		"name_key": "ui.pokemon_summary.skins.mewtwo_armored",
		"collection": "armor",
		"sheet": "res://assets/npcs/story/armored_mewtwo.png",
		"model": preload("res://scripts/services/armored_mewtwo_skin.gd"),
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


## Only strip the variant when matching species. Keep it on the loaded actor.
static func apply_model(actor: Node, identity: String, skin_id: String) -> Array:
	if not compatible(identity.trim_suffix("@shiny"), skin_id):
		return []
	var spec: Dictionary = SKINS[skin_id]
	return spec.model.apply(actor, spec.species, identity.ends_with("@shiny"))


## Apply before the arena converts the instance's materials to lighting shaders.
static func dress_actor(actor: Node, identity: String, skin_id: String) -> void:
	if not apply_model(actor, identity, skin_id).is_empty():
		actor.set_meta("pokemon_skin", skin_id)


static func follower_frames(pokemon: Pokemon, skin_id: String) -> SpriteFrames:
	if compatible(pokemon.species, skin_id) and SKINS[skin_id].has("sheet"):
		var key := skin_id + ("@shiny" if pokemon.shiny else "")
		if _frames.has(key):
			return _frames[key]
		var spec: Dictionary = SKINS[skin_id]
		var use_shiny_sheet := pokemon.shiny and spec.has("shiny_sheet")
		var texture := FollowerSpriteService.load_sheet(spec.shiny_sheet if use_shiny_sheet else spec.sheet)
		if texture != null and pokemon.shiny and not use_shiny_sheet:
			texture = spec.model.shiny_follower(texture, spec.species)
		if texture != null and texture.get_size() == Vector2(256, 256):
			_frames[key] = FollowerSpriteService._build_sprite_frames(texture, pokemon.species, pokemon.shiny)
			return _frames[key]
	return FollowerSpriteService.get_sprite_frames(pokemon.species, pokemon.shiny)
