extends RefCounted

class_name ItemIconResolver

const SkinCatalog = preload("res://scripts/services/pokemon_skin_catalog.gd")
const ICON_ROOT := "res://assets/items/icons/"
const REGIONAL_EVOLUTION_STONE_ICONS := {
	"alola-stone": ICON_ROOT + "ALOLASTONE.svg",
	"galar-stone": ICON_ROOT + "GALARSTONE.svg",
	"hisui-stone": ICON_ROOT + "HISUISTONE.svg",
}
const MOVE_TYPE_INDEX_PATH := "res://data/move_type_index.json"
const CharacterAppearanceServiceScript := preload("res://scripts/services/character_appearance_service.gd")
const MountServiceScript := preload("res://scripts/services/mount_service.gd")

static var _move_type_index: Dictionary = {}
static var _move_type_index_loaded := false


static func load_icon(
	item_id: String,
	machine_kind: String = "",
	machine_move_type: String = "",
	cosmetic_gender: String = "male"
) -> Texture2D:
	var canonical_id := _canonical_item_id(item_id)
	var skin := SkinCatalog.skin_for_item(canonical_id)
	if not skin.is_empty() and SkinCatalog.SKINS[skin].has("sheet"):
		var sheet := FollowerSpriteService.load_sheet(SkinCatalog.SKINS[skin].sheet)
		if sheet != null:
			var icon := AtlasTexture.new()
			icon.atlas = sheet
			icon.region = Rect2(0, 0, 64, 64)
			return icon
	if skin == "lapras-silph-crystal":
		return _load_texture(ICON_ROOT + "ICESTONE.png")
	if canonical_id == "encounter-guard":
		return _load_texture(ICON_ROOT + "ENCOUNTERGUARD.svg")
	if REGIONAL_EVOLUTION_STONE_ICONS.has(canonical_id):
		return _load_texture(REGIONAL_EVOLUTION_STONE_ICONS[canonical_id])
	if canonical_id in ["guild-room-1-template", "guild-room-2-template"]:
		return _load_texture(ICON_ROOT + ("ROOM1TEMPLATE.svg" if canonical_id == "guild-room-1-template" else "ROOM2TEMPLATE.svg"))
	if canonical_id == "aether-band":
		return _load_texture(ICON_ROOT + "AETHERBAND.png")
	if canonical_id == "gold-coin":
		return _load_texture(ICON_ROOT + "GIMMIGHOULCOIN.png")
	if canonical_id in ["safari-ticket-hour", "safari-ticket-day", "safari-ticket-week"]:
		return _load_texture("res://assets/ui/store_service_ticket.svg")
	if canonical_id in [
		"abra-box", "clefairy-box", "scyther-box", "pinsir-box", "dratini-box", "porygon-box",
		"omanyte-box", "kabuto-box", "aerodactyl-box", "lileep-box", "anorith-box",
		"cranidos-box", "shieldon-box", "tirtouga-box", "archen-box", "tyrunt-box", "amaura-box",
		"dracozolt-box", "arctozolt-box", "dracovish-box", "arctovish-box",
	]:
		var sprite := PokemonAssets.load_home_sprite(canonical_id.trim_suffix("-box"))
		return sprite if sprite != null else PokemonAssets.load_unknown_icon()
	if canonical_id == "aether-gift-voucher":
		return _load_texture("res://assets/ui/store_credit_card.svg")
	if canonical_id.begins_with("aether-credit-voucher-"):
		return _load_texture("res://assets/ui/store_voucher.svg")
	if canonical_id == "escape-rope-action":
		canonical_id = "escape-rope"
	if canonical_id.is_empty():
		return _load_texture(ICON_ROOT + "000.png")

	var cosmetic_icon := CharacterAppearanceServiceScript.get_cosmetic_item_icon(
		canonical_id,
		cosmetic_gender
	)
	if cosmetic_icon == null:
		var fallback_gender := "female" if cosmetic_gender.strip_edges().to_lower() == "male" else "male"
		cosmetic_icon = CharacterAppearanceServiceScript.get_cosmetic_item_icon(
			canonical_id,
			fallback_gender
		)
	if cosmetic_icon != null:
		return cosmetic_icon

	var mount_item_id := canonical_id.trim_suffix("-box") if canonical_id.ends_with("-mount-box") else canonical_id
	var mount_id := MountServiceScript.get_mount_id_for_unlock_item(mount_item_id)
	if not mount_id.is_empty():
		var mount_icon := MountServiceScript.get_mount_icon_texture(mount_id)
		if mount_icon != null:
			return mount_icon

	var normalized_stem := canonical_id.to_upper().replace("-", "").replace("_", "").replace(" ", "")
	var candidates: Array[String] = [
		ICON_ROOT + "field_move_charms/" + normalized_stem + ".png",
	]
	if normalized_stem == "POKEDEX":
		candidates.append("res://assets/ui/pokedex.svg")
	var machine_path := _machine_icon_path(canonical_id, machine_kind, machine_move_type)
	if not machine_path.is_empty():
		candidates.append(machine_path)
	candidates.append_array([
		ICON_ROOT + normalized_stem + ".png",
		ICON_ROOT + canonical_id + ".png",
	])
	if normalized_stem.ends_with("Z"):
		candidates.append(ICON_ROOT + normalized_stem + "HELD.png")
	candidates.append(ICON_ROOT + "000.png")
	for path: String in candidates:
		var texture := _load_texture(path)
		if texture != null:
			return texture
	return null


static func _machine_icon_path(item_id: String, machine_kind: String, machine_move_type: String) -> String:
	var resolved_kind := machine_kind.strip_edges().to_lower()
	var resolved_type := machine_move_type.strip_edges().to_upper()
	if resolved_kind.is_empty():
		if item_id.begins_with("tm-"):
			resolved_kind = "tm"
		elif item_id.begins_with("hm-"):
			resolved_kind = "hm"
	if resolved_type.is_empty() and resolved_kind in ["tm", "hm"]:
		var move_id := item_id.trim_prefix("%s-" % resolved_kind)
		resolved_type = _move_type(move_id).to_upper()
	if resolved_kind not in ["tm", "hm"] or resolved_type.is_empty():
		return ""
	var prefix := "machine_tr_" if resolved_kind == "hm" else "machine_"
	return ICON_ROOT + prefix + resolved_type + ".png"


static func machine_icon_path(item_id: String, machine_kind: String = "", machine_move_type: String = "") -> String:
	return _machine_icon_path(item_id, machine_kind, machine_move_type)


static func _move_type(move_id: String) -> String:
	_ensure_move_type_index()
	var normalized_id := move_id.strip_edges().to_lower().replace("_", "-").replace(" ", "-")
	return str(_move_type_index.get(normalized_id, ""))


static func _ensure_move_type_index() -> void:
	if _move_type_index_loaded:
		return
	_move_type_index_loaded = true
	if not FileAccess.file_exists(MOVE_TYPE_INDEX_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MOVE_TYPE_INDEX_PATH))
	if parsed is Dictionary:
		_move_type_index = parsed as Dictionary


static func _canonical_item_id(item_id: String) -> String:
	return item_id.strip_edges().to_lower().replace("_", "-").replace(" ", "-").trim_suffix("-bound")


static func _load_texture(path: String) -> Texture2D:
	return ResourceLoader.load(path) as Texture2D if ResourceLoader.exists(path) else null
