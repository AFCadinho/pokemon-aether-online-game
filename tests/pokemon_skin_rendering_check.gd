extends SceneTree

const SKIN_IDS := {
	"charizard": "charizard-clone", "blastoise": "blastoise-clone",
	"venusaur": "venusaur-clone", "mewtwo": "mewtwo-armored",
}
const ITEM := "skin-charizard-clone"
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func _run() -> void:
	await _check_lapras()
	_check_followers()
	var settings := root.get_node("SettingsManager")
	var catalog := OS.get_environment("SUMMARY_MODEL_CATALOG")
	settings.battle_presentation_mode = "2d" if catalog.is_empty() else "3d"
	settings.battle_3d_arena = "classic"
	settings.battle_3d_camera_motion = false
	settings.battle_3d_catalog_path = catalog
	settings._manual_model_catalog_this_session = true
	var host = load("res://scenes/battle/battle_screen_host.tscn").instantiate()
	var battle = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(host)
	host.mount(battle)
	var stage = battle.animation_router.model_presenter
	var team := [{"species": "Charizard", "active": true, "partySlot": 1},
		{"species": "Charizard", "active": false, "partySlot": 2, "skinItemId": ITEM, "shiny": true}]
	battle.battle_state.requests = {"p2": {"side": {"pokemon": team}}}
	_check(battle._battle_skin_item("p2") == "", "Opponent cannot use our save")
	_check(battle._battle_skin_item("p2", {"partySlot": 2, "toIdent": "p2a: Charizard"}) == ITEM, "Switch uses canonical slot")
	_check(battle._get_switch_event_is_shiny("p2", "p2a: Charizard", "Charizard", {"partySlot": 2}), "Shiny follows slot")
	var skins := []
	var keys = stage._preview_identities(team, skins)
	_check(keys == ["charizard", "charizard@shiny"] and skins == ["", "charizard-clone"], "Preview keeps identical species distinct")
	stage.set_combatant(0, "Charizard", true, true, ITEM)
	_check(stage._combatant_key(0) == "charizard@shiny", "Shiny clone uses shiny atlas")
	stage.set_combatant(0, "Charizard-Mega-X", true, true, ITEM)
	_check(stage._combatant_key(0).ends_with("@shiny") and stage.combatants[0].skin == "", "Unsupported forms keep own look")
	if not catalog.is_empty():
		stage.set_team_preview(team, [{"species": "Blastoise", "skinItemId": "skin-blastoise-clone"},
			{"species": "Mewtwo", "skinItemId": "skin-mewtwo-armored"}])
		await stage.await_prepared(true, 20000)
		await process_frame
		if is_instance_valid(stage.preview_visual):
			var slots: Array = stage.preview_visual.slots
			_check(slots.size() == 4 and not slots[0].actor.has_meta("pokemon_skin") and slots[1].actor.get_meta("pokemon_skin", "") == "charizard-clone" and slots[2].actor.get_meta("pokemon_skin", "") == "blastoise-clone", "Team Preview skins")
			_check(slots.size() == 4 and slots[3].actor.get_meta("pokemon_skin", "") == "mewtwo-armored", "Armored Team Preview")
		else:
			_check(false, "Team Preview failed " + str(stage.reason))
		stage.clear_team_preview()
		for species: String in SKIN_IDS:
			await _check_pair(stage, species)
		settings.battle_presentation_mode = "2.5d"
		await _check_pair(stage, "blastoise")
		await _check_pair(stage, "mewtwo")
	host.queue_free()
	for frame in 8:
		await process_frame
	print("Skin rendering checks ", "FAILED" if failed else "passed")
	quit(1 if failed else 0)


func _check_pair(stage: Node, species: String) -> void:
	var skin: String = SKIN_IDS[species]
	print("Battle pair ", species)
	stage.set_combatant(0, species, true, true, "skin-" + skin)
	stage.set_combatant(1, species, false, true)
	await stage.await_prepared(true, 20000)
	if not stage.active or not stage.handles("p1") or not stage.handles("p2"):
		_check(false, str(stage.reason))
		return
	var actor: Node = stage.actors[0]
	_check(actor.get_meta("pokemon_skin", "") == skin, "Mask on " + species)
	_check(not stage.actors[1].has_meta("pokemon_skin"), "Opponent remains original")
	if species == "mewtwo":
		_check(not is_instance_valid(stage._story_armor), "Cosmetic armor does not enable the story break")
		_check(actor.get_child_count(true) == stage.actors[1].get_child_count(true) + 1, "One armor instance")
	var original_id := actor.get_instance_id()
	var shiny_key := species + "@shiny"
	_check(stage.identities[0] == shiny_key, "Shiny model loaded for " + species)
	var packed = stage.packed[shiny_key]
	stage.stage_switch_model("p1", species, true)
	_check(stage.staged_switch_species[0] == shiny_key, "Switch stages shiny model")
	stage.set_combatant(0, species, true, true)
	await stage.await_switch_actor("p1")
	_check(original_id != stage.actors[0].get_instance_id() and not stage.actors[0].has_meta("pokemon_skin"), "Same-species switch removes mask")
	_check(stage.packed[shiny_key] == packed, "Shared base model stays cached")
	stage.set_combatant(1, species, false, true, "skin-" + skin)
	await stage.await_switch_actor("p2")
	_check(stage.actors[1].get_meta("pokemon_skin", "") == skin, "Remote skin on reused model")


func _check_followers() -> void:
	var remote = load("res://scripts/world/remote_player_avatar.gd").new()
	var world = load("res://scripts/world/world.gd").new()
	var save := root.get_node("PlayerSave")
	root.get_node("GameState").show_follower = true
	var player = load("res://scripts/world/player.gd").new()
	world.add_child(player)
	player.feet_marker = Marker2D.new()
	player.add_child(player.feet_marker)
	player._setup_pokemon_follower()
	var follower = player.pokemon_follower
	var followers := SKIN_IDS.merged({"lapras": "lapras-silph-crystal"})
	for species: String in followers:
		var id := "skin-" + str(followers[species])
		var payload := {"species": species.capitalize(), "speciesId": species, "shiny": false}
		save.replace_party_from_state([payload])
		var unskinned: SpriteFrames = follower.sprite.sprite_frames
		payload.shiny = true
		save.replace_party_from_state([payload])
		var base: SpriteFrames = follower.sprite.sprite_frames
		remote._apply_follower_state(world._get_current_follower_presence_state())
		payload.skinItemId = id
		save.replace_party_from_state([payload])
		var state: Dictionary = world._get_current_follower_presence_state()
		_check(state == {"visible": true, "species": species.capitalize(), "shiny": true, "skinItemId": id}, "Presence includes equipped lead")
		remote._apply_follower_state(state)
		var dressed: SpriteFrames = follower.sprite.sprite_frames
		_check(dressed != base, "Stationary follower changed skin")
		for node in [follower, remote.pokemon_follower]:
			_check(node.visible and node.current_shiny, "Shiny follower visible")
			_check(node.current_skin == followers[species] and node.sprite.sprite_frames == dressed, "Both players see the same skin")
		payload.shiny = false
		save.replace_party_from_state([payload])
		var normal: SpriteFrames = follower.sprite.sprite_frames
		_check(normal != dressed, "Normal and shiny have separate frames")
		_check(normal != unskinned, "Normal follower shows skin on " + species)
		var icon := ItemIconResolver.load_icon(id) as AtlasTexture
		_check(icon != null and icon.region == Rect2(0, 0, 64, 64), "Skin icon on " + species)
		if species == "mewtwo":
			_check_armored_sheet(normal, dressed)
		elif species == "lapras":
			_check_crystal_followers(normal, dressed)
		else:
			_check_sheet(species, base, dressed, normal, unskinned)
		payload.shiny = true
		save.replace_party_from_state([payload])
		_check(follower.sprite.sprite_frames == dressed, "Shiny cache reused")
		payload.erase("skinItemId")
		save.replace_party_from_state([payload])
		remote._apply_follower_state(world._get_current_follower_presence_state())
		_check(follower.sprite.sprite_frames == base and remote.pokemon_follower.sprite.sprite_frames == base, "Removal restores shiny for both")
	remote._apply_follower_state({"visible": false})
	_check(not remote.pokemon_follower.visible, "Hidden follower")
	save.party.clear()
	world.free()
	remote.free()


func _check_armored_sheet(normal: SpriteFrames, dressed: SpriteFrames) -> void:
	var atlas: Texture2D = normal.get_frame_texture("walk_down", 0).atlas
	var original := FollowerSpriteService.load_sheet("res://assets/npcs/story/armored_mewtwo.png")
	var shiny: Image = dressed.get_frame_texture("walk_down", 0).atlas.get_image()
	var regular := atlas.get_image()
	_check(regular.get_data() == original.get_image().get_data(), "Story sprite remains unchanged")
	var changed := {}
	for y in 256:
		for x in 256:
			var before := regular.get_pixel(x, y)
			var after := shiny.get_pixel(x, y)
			if before == after:
				continue
			if before.a != after.a or after.g <= after.r or after.g <= after.b:
				_check(false, "Only the exposed tail turns green")
				return
			changed[Vector2i(x >> 6, y >> 6)] = true
	_check(changed.size() == 16, "Shiny tail visible in all armored frames")


func _check_sheet(species: String, base: SpriteFrames, dressed: SpriteFrames, normal: SpriteFrames, unskinned: SpriteFrames) -> void:
	var shiny: Image = base.get_frame_texture("walk_down", 0).atlas.get_image()
	var clone: Image = dressed.get_frame_texture("walk_down", 0).atlas.get_image()
	var regular: Image = normal.get_frame_texture("walk_down", 0).atlas.get_image()
	var original: Image = unskinned.get_frame_texture("walk_down", 0).atlas.get_image()
	# An absolute path exercises the raw PNG reader even in an imported slot.
	var path := ProjectSettings.globalize_path("res://assets/pokemon_skins/%s-clone.png" % species)
	var raw := FollowerSpriteService.load_sheet(path)
	if raw == null or raw.get_size() != Vector2(regular.get_size()):
		_check(false, "Raw Clone sheet unavailable for " + species)
		return
	var png := raw.get_image()
	var marked_frames := {}
	for y in range(0, 256, 2):
		for x in range(0, 256, 2):
			var source := original.get_pixel(x, y)
			var variant := shiny.get_pixel(x, y)
			var marked := regular.get_pixel(x, y)
			var result := clone.get_pixel(x, y)
			# Godot can bleed neighbouring colours into fully transparent pixels on import.
			var raw_pixel := png.get_pixel(x, y)
			if raw_pixel.a != marked.a or (marked.a > 0 and raw_pixel != marked):
				_check(false, "Raw and imported Clone sprites must match for " + species)
				return
			var ink := source.a > 0 and marked != source
			var changed := variant.a > 0 and result != variant
			if ink != changed or marked.a != source.a or result.a != variant.a:
				_check(false, "Only the Clone markings may change on shiny " + species)
				return
			if changed:
				marked_frames[Vector2i(x >> 6, y >> 6)] = true
	_check(marked_frames.size() == 16, "Shiny markings in all 16 frames of " + species)


func _check_crystal_followers(normal: SpriteFrames, shiny: SpriteFrames) -> void:
	for direction in ["down", "left", "right", "up"]:
		var walk := "walk_" + str(direction)
		for frame in 4:
			var regular := normal.get_frame_texture(walk, frame) as AtlasTexture
			var variant := shiny.get_frame_texture(walk, frame) as AtlasTexture
			_check(regular.region == variant.region and regular.region.size == Vector2(64, 64),
				"Crystal Lapras keeps its frame alignment")
			var a := regular.atlas.get_image().get_region(regular.region)
			var b := variant.atlas.get_image().get_region(variant.region)
			_check(a.get_data() != b.get_data(), "Shiny crystal Lapras has a distinct palette")
			var facets := 0
			for y in range(0, 64, 2):
				for x in range(0, 64, 2):
					if a.get_pixel(x, y).to_html(false) == "26e7f2":
						facets += 1
						_check(b.get_pixel(x, y) == a.get_pixel(x, y), "Shiny preserves crystal facets")
			_check(facets > 0, "Crystal facets visible in " + walk)


func _check_lapras() -> void:
	var catalog := preload("res://scripts/services/pokemon_skin_catalog.gd")
	var item := "skin-lapras-silph-crystal"
	var skin := catalog.equipped_id("Lapras", item)
	_check(skin == "lapras-silph-crystal", "Silph gift maps to Lapras")
	_check(catalog.equipped_id("Ditto", item).is_empty(), "Only Lapras can wear the crystal skin")
	_check(ItemIconResolver.load_icon(item) != null, "Silph skin has a bag icon")
	var pack := OS.get_environment("LAPRAS_MODEL_PACK")
	if pack.is_empty():
		return
	if not ProjectSettings.load_resource_pack(pack, false):
		_check(false, "Cannot load Lapras model pack")
		return
	for variant in ["normal", "shiny"]:
		var scene := load("res://models/%s.scn" % variant) as PackedScene
		var actor := scene.instantiate()
		var original := scene.instantiate()
		root.add_child(actor)
		root.add_child(original)
		var identity := "lapras@shiny" if variant == "shiny" else "lapras"
		var changes := catalog.apply_model(actor, identity, skin)
		_check(changes.size() == 5, "Body, shell, both eyes and crystal attachments on " + variant)
		if changes.size() == 5:
			var gems := actor.get_node("SilphCrystals")
			_check(gems.get_child_count() == 2, "Head and shell attachments")
			for mount: BoneAttachment3D in gems.get_children():
				_check(mount.bone_idx >= 0 and mount.get_child(0).mesh != null, "Crystal follows " + mount.bone_name)
			var animation := actor.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
			animation.play("physical_attack")
			animation.seek(animation.current_animation_length * .45, true)
			await process_frame
			await process_frame
			var rig := actor.find_child("Skeleton3D", true, false) as Skeleton3D
			for mount: BoneAttachment3D in gems.get_children():
				var pose := rig.global_transform * rig.get_bone_global_pose(mount.bone_idx)
				_check(mount.global_transform.is_equal_approx(pose), "Attachment follows attack pose " + mount.bone_name)
			for index in 4:
				var entry: Array = changes[index]
				var other := original.get_node(actor.get_path_to(entry[0])) as MeshInstance3D
				_check(entry[0].get_active_material(entry[1]) != other.get_active_material(entry[1]), "Separate materials")
			catalog.SKINS[skin].model.restore(changes)
			_check(not actor.has_node("SilphCrystals"), "Removal frees attachments")
			for index in 4:
				var entry: Array = changes[index]
				_check(entry[0].get_surface_override_material(entry[1]) == entry[2], "Removal restores material")
		actor.free()
		original.free()
