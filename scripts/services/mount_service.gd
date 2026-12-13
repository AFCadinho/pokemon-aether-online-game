extends RefCounted

class_name MountService

const CATALOG_PATH := "res://data/mounts.json"
const RIDER_FRAMES_CACHE_LIMIT := 128
const FRAME_COLUMNS := 4
const FRAME_ROWS := 4
const DEFAULT_FRAME_SIZE := Vector2i(64, 64)
const IDLE_ANIMATION_SPEED := 5.0
const WALK_ANIMATION_SPEED := 7.5
const MOVEMENT_MODE_LAND := "land"
const MOVEMENT_MODE_SURF := "surf"
const AVAILABLE_MOVEMENT_MODES: Array[String] = [MOVEMENT_MODE_LAND, MOVEMENT_MODE_SURF]

static var _catalog: Dictionary = {}
static var _mount_by_unlock_item: Dictionary = {}
static var _mount_frames_cache: Dictionary = {}
static var _mount_foreground_frames_cache: Dictionary = {}
static var _rider_frames_cache: Dictionary = {}
static var _mask_image_cache: Dictionary = {}
static var _texture_cache: Dictionary = {}


static func get_default_mount_id(movement_mode: String) -> String:
	var normalized_mode := movement_mode.strip_edges().to_lower()
	var defaults_value: Variant = _get_catalog().get("defaults", {})
	if not defaults_value is Dictionary:
		return ""
	return normalize_mount_id(str((defaults_value as Dictionary).get(normalized_mode, "")))


static func normalize_mount_id(mount_id: String) -> String:
	var normalized_id := mount_id.strip_edges().to_lower()
	if normalized_id == "":
		return ""
	var definitions := _get_mount_definitions()
	return normalized_id if definitions.has(normalized_id) else ""


static func get_mount_definition(mount_id: String) -> Dictionary:
	var normalized_id := normalize_mount_id(mount_id)
	if normalized_id == "":
		return {}
	var definition_value: Variant = _get_mount_definitions().get(normalized_id, {})
	return (definition_value as Dictionary).duplicate(true) \
		if definition_value is Dictionary \
		else {}


static func get_mount_movement_mode(mount_id: String) -> String:
	return str(get_mount_definition(mount_id).get("movementMode", "")).strip_edges().to_lower()


static func get_interaction_height_offset(mount_id: String, direction: String) -> float:
	var offsets: Variant = get_mount_definition(mount_id).get("interactionHeightOffsets", {})
	if not offsets is Dictionary:
		return 0.0
	return float(offsets.get(direction, 0.0))


static func get_mount_display_name(mount_id: String) -> String:
	var definition := get_mount_definition(mount_id)
	var fallback := normalize_mount_id(mount_id).replace("_", " ").replace("-", " ").capitalize()
	return str(definition.get("displayName", fallback)).strip_edges()


static func get_mount_unlock_item_id(mount_id: String) -> String:
	return str(get_mount_definition(mount_id).get("unlockItemId", "")).strip_edges().to_lower()


static func get_mount_id_for_unlock_item(item_id: String) -> String:
	var normalized_item_id := item_id.strip_edges().to_lower().replace("_", "-").replace(" ", "-")
	if normalized_item_id == "":
		return ""
	# Item icons query this for every inventory entry, including non-mounts.
	if _mount_by_unlock_item.is_empty():
		for mount_id_value: Variant in _get_mount_definitions():
			var mount_id := normalize_mount_id(str(mount_id_value))
			var unlock := get_mount_unlock_item_id(mount_id)
			if not unlock.is_empty() and not _mount_by_unlock_item.has(unlock):
				_mount_by_unlock_item[unlock] = mount_id
	return str(_mount_by_unlock_item.get(normalized_item_id, ""))


static func is_mount_unlocked(mount_id: String, owned_item_ids: Array) -> bool:
	var unlock_item_id := get_mount_unlock_item_id(mount_id)
	return unlock_item_id.is_empty() or unlock_item_id in owned_item_ids or unlock_item_id + "-bound" in owned_item_ids


static func get_mount_ids_for_mode(movement_mode: String) -> Array[String]:
	var normalized_mode := movement_mode.strip_edges().to_lower()
	if normalized_mode not in AVAILABLE_MOVEMENT_MODES:
		return []
	var mount_ids: Array[String] = []
	for mount_id_value: Variant in _get_mount_definitions().keys():
		var mount_id := normalize_mount_id(str(mount_id_value))
		if mount_id != "" and get_mount_movement_mode(mount_id) == normalized_mode:
			mount_ids.append(mount_id)
	mount_ids.sort()
	return mount_ids


static func get_unlocked_mount_ids_for_mode(
	movement_mode: String,
	owned_item_ids: Array
) -> Array[String]:
	var mount_ids: Array[String] = []
	for mount_id: String in get_mount_ids_for_mode(movement_mode):
		if is_mount_unlocked(mount_id, owned_item_ids):
			mount_ids.append(mount_id)
	return mount_ids


static func resolve_mount_id_for_mode(
	mount_id: String,
	movement_mode: String,
	use_default_fallback := false
) -> String:
	var normalized_mode := movement_mode.strip_edges().to_lower()
	var normalized_id := normalize_mount_id(mount_id)
	if normalized_id != "" and get_mount_movement_mode(normalized_id) == normalized_mode:
		return normalized_id
	return get_default_mount_id(normalized_mode) if use_default_fallback else ""


static func get_mount_icon_texture(mount_id: String) -> Texture2D:
	var icon_path := str(get_mount_definition(mount_id).get("iconTexture", ""))
	var icon := _load_mount_texture(icon_path)
	if icon != null:
		return icon
	var frames := get_mount_frames(mount_id)
	if frames == null or not frames.has_animation(&"idle_down"):
		return null
	if frames.get_frame_count(&"idle_down") <= 0:
		return null
	return frames.get_frame_texture(&"idle_down", 0)


static func get_rider_frame_delta(mount_id: String, direction: String, frame_index: int) -> Vector2i:
	return get_rider_frame_offset(mount_id, direction, frame_index) \
		- get_rider_frame_offset(mount_id, direction, 0)


static func get_surf_fishing_rider_offsets(mount_id: String, fallback: Dictionary) -> Dictionary:
	var offsets := fallback.duplicate()
	var values: Variant = get_mount_definition(mount_id).get("surfFishingRiderOffsets", {})
	if values is Dictionary:
		for direction: String in ["down", "left", "right", "up"]:
			var pair: Variant = values.get(direction)
			if pair is Array and pair.size() == 2:
				offsets[direction] = Vector2i(int(pair[0]), int(pair[1]))
	return offsets


static func get_rider_frame_offset(mount_id: String, direction: String, frame_index: int, idle := false) -> Vector2i:
	# Read-only hot path: do not deep-copy the full catalog record every frame.
	var normalized_id := normalize_mount_id(mount_id)
	var definition: Dictionary = _get_mount_definitions().get(normalized_id, {})
	var rider_offsets_value: Variant = definition.get("idleRiderOffsets", definition.get("riderOffsets", {})) if idle else definition.get("riderOffsets", {})
	if not rider_offsets_value is Dictionary:
		return Vector2i.ZERO
	return _get_rider_offset(rider_offsets_value as Dictionary, direction, frame_index)


static func get_mount_frames(mount_id: String) -> SpriteFrames:
	var normalized_id := normalize_mount_id(mount_id)
	if normalized_id == "":
		return null
	if _mount_frames_cache.has(normalized_id):
		return _mount_frames_cache[normalized_id] as SpriteFrames

	var definition := get_mount_definition(normalized_id)
	var texture_path := str(definition.get("spriteSheet", ""))
	var texture := _load_mount_texture(texture_path)
	var frame_size := _get_mount_frame_size(definition)
	if texture == null or Vector2i(texture.get_size()) != frame_size * Vector2i(FRAME_COLUMNS, FRAME_ROWS):
		return null

	var frames := _build_sprite_frames(texture, frame_size)
	if not _apply_idle_sheet(frames, definition, "idleSpriteSheet", frame_size):
		return null
	var movement_speed := maxf(float(definition.get("movementAnimationSpeed", WALK_ANIMATION_SPEED)), 0.1)
	for direction: String in ["down", "left", "right", "up"]:
		frames.set_animation_speed(StringName("walk_" + direction), movement_speed)
	_mount_frames_cache[normalized_id] = frames
	return frames


static func get_mount_foreground_frames(mount_id: String) -> SpriteFrames:
	var normalized_id := normalize_mount_id(mount_id)
	if normalized_id == "":
		return null
	if _mount_foreground_frames_cache.has(normalized_id):
		return _mount_foreground_frames_cache[normalized_id] as SpriteFrames

	var definition := get_mount_definition(normalized_id)
	var foreground_path := str(definition.get("foregroundSheet", ""))
	if not foreground_path.is_empty():
		var texture := _load_mount_texture(foreground_path)
		var frame_size := _get_mount_frame_size(definition)
		if texture == null or Vector2i(texture.get_size()) != frame_size * Vector2i(FRAME_COLUMNS, FRAME_ROWS):
			return null
		var sheet_frames := _build_sprite_frames(texture, frame_size)
		if not _apply_idle_sheet(sheet_frames, definition, "idleForegroundSheet", frame_size):
			return null
		var speed := maxf(float(definition.get("movementAnimationSpeed", WALK_ANIMATION_SPEED)), 0.1)
		for direction: String in ["down", "left", "right", "up"]:
			sheet_frames.set_animation_speed(StringName("walk_" + direction), speed)
		_mount_foreground_frames_cache[normalized_id] = sheet_frames
		return sheet_frames
	var regions_value: Variant = definition.get("foregroundRegions", {})
	if not regions_value is Dictionary or (regions_value as Dictionary).is_empty():
		return null
	var mount_frames := get_mount_frames(normalized_id)
	if mount_frames == null:
		return null

	var foreground_frames := SpriteFrames.new()
	if foreground_frames.has_animation(&"default"):
		foreground_frames.remove_animation(&"default")
	for animation_name_text: String in mount_frames.get_animation_names():
		var animation_name := StringName(animation_name_text)
		foreground_frames.add_animation(animation_name)
		foreground_frames.set_animation_speed(
			animation_name,
			mount_frames.get_animation_speed(animation_name)
		)
		foreground_frames.set_animation_loop(
			animation_name,
			mount_frames.get_animation_loop(animation_name)
		)
		var direction := _direction_from_animation(animation_name_text)
		var region := _foreground_region(regions_value as Dictionary, direction)
		var frame_count := mount_frames.get_frame_count(animation_name)
		for frame_index: int in range(frame_count):
			var source_image := _get_texture_image(
				mount_frames.get_frame_texture(animation_name, frame_index)
			)
			var foreground_image := _extract_foreground(source_image, region)
			foreground_frames.add_frame(
				animation_name,
				ImageTexture.create_from_image(foreground_image),
				mount_frames.get_frame_duration(animation_name, frame_index)
			)

	if not _apply_idle_sheet(foreground_frames, definition, "idleForegroundSheet", _get_mount_frame_size(definition)):
		return null
	_mount_foreground_frames_cache[normalized_id] = foreground_frames
	return foreground_frames


static func get_mounted_rider_frames(
	base_frames: SpriteFrames,
	mount_id: String,
	rider_offset_adjustments: Dictionary = {},
	hidden_regions: Dictionary = {},
	static_source_pose := false
) -> SpriteFrames:
	if base_frames == null:
		return null
	var normalized_id := normalize_mount_id(mount_id)
	if normalized_id == "":
		return base_frames

	var cache_key := "%s:%d:%s:%s:%s" % [
		normalized_id,
		base_frames.get_instance_id(),
		JSON.stringify(rider_offset_adjustments),
		JSON.stringify(hidden_regions),
		static_source_pose,
	]
	if _rider_frames_cache.has(cache_key):
		return _rider_frames_cache[cache_key] as SpriteFrames

	var mask_image := _get_mask_image(normalized_id)
	if mask_image == null:
		return base_frames
	var idle_mask_image := _get_mask_image(normalized_id, true)
	if idle_mask_image == null:
		return base_frames
	var definition := get_mount_definition(normalized_id)
	var mount_frame_size := _get_mount_frame_size(definition)
	var has_idle_mask := not str(definition.get("idleRiderMaskSheet", "")).is_empty()
	var rider_offsets_value: Variant = definition.get("riderOffsets", {})
	if not rider_offsets_value is Dictionary:
		return base_frames

	var transformed := SpriteFrames.new()
	if transformed.has_animation(&"default"):
		transformed.remove_animation(&"default")

	for animation_name_text: String in base_frames.get_animation_names():
		var animation_name := StringName(animation_name_text)
		transformed.add_animation(animation_name)
		transformed.set_animation_speed(animation_name, base_frames.get_animation_speed(animation_name))
		transformed.set_animation_loop(animation_name, base_frames.get_animation_loop(animation_name))
		var direction := _direction_from_animation(animation_name_text)
		var direction_row := _direction_row(direction)
		var is_idle := animation_name_text.begins_with("idle_")
		var source_count := base_frames.get_frame_count(animation_name)
		var animated_idle := is_idle and _idle_frame_count(definition) > 1
		var frame_count := _idle_frame_count(definition) if animated_idle else source_count
		if animated_idle:
			transformed.set_animation_speed(animation_name, _idle_speed(definition))
		for frame_index: int in range(frame_count):
			# Mounted riders keep one seated pose while the mount animates. Repeat
			# that source pose so every mount frame still receives its own mask.
			var source_frame_index := 0 if static_source_pose or animated_idle else frame_index
			var source_texture := base_frames.get_frame_texture(
				animation_name,
				source_frame_index
			)
			var source_image := _get_texture_image(source_texture)
			var offset := get_rider_frame_offset(normalized_id, direction, frame_index, is_idle)
			offset += _get_rider_offset_adjustment(rider_offset_adjustments, direction)
			var mounted_image := _transform_rider_frame(
				source_image,
				idle_mask_image if is_idle else mask_image,
				direction_row,
				mini(frame_index, _idle_frame_count(definition) - 1) if is_idle and has_idle_mask else mini(frame_index, FRAME_COLUMNS - 1),
				offset,
				mount_frame_size
			)
			_clear_hidden_region(mounted_image, hidden_regions, direction)
			var mounted_texture := ImageTexture.create_from_image(mounted_image) \
				if mounted_image != null \
				else source_texture
			transformed.add_frame(
				animation_name,
				mounted_texture,
				_idle_duration(definition, frame_index) if animated_idle else base_frames.get_frame_duration(animation_name, frame_index)
			)

	while _rider_frames_cache.size() >= RIDER_FRAMES_CACHE_LIMIT:
		_rider_frames_cache.erase(_rider_frames_cache.keys()[0])
	_rider_frames_cache[cache_key] = transformed
	return transformed


static func _get_catalog() -> Dictionary:
	if not _catalog.is_empty():
		return _catalog
	if not FileAccess.file_exists(CATALOG_PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	if parsed is Dictionary:
		_catalog = parsed as Dictionary
	return _catalog


static func _get_mount_definitions() -> Dictionary:
	var definitions_value: Variant = _get_catalog().get("mounts", {})
	return definitions_value as Dictionary if definitions_value is Dictionary else {}


static func _get_mount_frame_size(definition: Dictionary) -> Vector2i:
	var frame_size_value: Variant = definition.get("frameSize", [])
	if frame_size_value is Array and (frame_size_value as Array).size() >= 2:
		var values := frame_size_value as Array
		var frame_size := Vector2i(int(values[0]), int(values[1]))
		if frame_size.x > 0 and frame_size.y > 0:
			return frame_size
	return DEFAULT_FRAME_SIZE


static func _get_mask_image(mount_id: String, idle := false) -> Image:
	var definition := get_mount_definition(mount_id)
	var idle_path := str(definition.get("idleRiderMaskSheet", ""))
	if idle and idle_path.is_empty():
		return _get_mask_image(mount_id)
	var cache_key := mount_id + (":idle" if idle else "")
	if _mask_image_cache.has(cache_key):
		return _mask_image_cache[cache_key] as Image
	var mask_path := idle_path if idle else str(definition.get("riderMaskSheet", ""))
	var texture := _load_mount_texture(mask_path)
	if texture == null:
		return null
	var image := texture.get_image()
	var frame_size := _get_mount_frame_size(definition)
	if image == null or image.get_size() != frame_size * Vector2i(_idle_frame_count(definition) if idle else FRAME_COLUMNS, FRAME_ROWS):
		return null
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	_mask_image_cache[cache_key] = image
	return image


static func _load_mount_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _texture_cache.has(path):
		return _texture_cache[path] as Texture2D
	var texture: Texture2D = null
	if ResourceLoader.exists(path, "Texture2D"):
		texture = ResourceLoader.load(path, "Texture2D") as Texture2D
	# A Git merge can add PNGs while the editor is open. Load the source until
	# that checkout has imported it; exported builds still prefer their imports.
	if texture == null and path.get_extension().to_lower() == "png" and FileAccess.file_exists(path):
		var bytes := FileAccess.get_file_as_bytes(path)
		var image := Image.new()
		if not bytes.is_empty() and image.load_png_from_buffer(bytes) == OK and not image.is_empty():
			texture = ImageTexture.create_from_image(image)
	if texture != null:
		_texture_cache[path] = texture
	return texture


static func _transform_rider_frame(
	source_image: Image,
	mask_image: Image,
	direction_row: int,
	frame_column: int,
	offset: Vector2i,
	mount_frame_size: Vector2i = DEFAULT_FRAME_SIZE
) -> Image:
	if source_image == null:
		return null
	var source := source_image
	if source.get_format() != Image.FORMAT_RGBA8:
		source = source_image.duplicate()
		source.convert(Image.FORMAT_RGBA8)
	var rider_frame_size := source.get_size()
	# Sprites share their centers; a larger mount has extra padding around the
	# unchanged rider. Convert rider pixels into that mount's mask coordinates.
	var rider_origin := Vector2i((Vector2(mount_frame_size) - Vector2(rider_frame_size)) * 0.5)
	var output := Image.create(
		rider_frame_size.x,
		rider_frame_size.y,
		false,
		Image.FORMAT_RGBA8
	)
	output.fill(Color.TRANSPARENT)
	var used_rect := source.get_used_rect()
	for source_y: int in range(used_rect.position.y, used_rect.end.y):
		for source_x: int in range(used_rect.position.x, used_rect.end.x):
			var target_x := source_x + offset.x + rider_origin.x
			var target_y := source_y + offset.y + rider_origin.y
			var source_color := source.get_pixel(source_x, source_y)
			if target_x >= 0 and target_y >= 0 \
				and target_x < mount_frame_size.x and target_y < mount_frame_size.y:
				var mask_position := Vector2i(
					frame_column * mount_frame_size.x + target_x,
					direction_row * mount_frame_size.y + target_y
				)
				if mask_image.get_pixelv(mask_position).a > 0.001:
					source_color = Color.TRANSPARENT
			output.set_pixel(source_x, source_y, source_color)
	return output


static func _foreground_region(regions: Dictionary, direction: String) -> Rect2i:
	var region_value: Variant = regions.get(direction, [])
	if not region_value is Array or (region_value as Array).size() < 4:
		return Rect2i()
	var values := region_value as Array
	return Rect2i(int(values[0]), int(values[1]), int(values[2]), int(values[3]))


static func _extract_foreground(source_image: Image, region: Rect2i) -> Image:
	var output_size := DEFAULT_FRAME_SIZE
	if source_image != null:
		output_size = source_image.get_size()
	var output := Image.create(
		output_size.x,
		output_size.y,
		false,
		Image.FORMAT_RGBA8
	)
	output.fill(Color.TRANSPARENT)
	if source_image == null or region.size.x <= 0 or region.size.y <= 0:
		return output
	var source := source_image
	if source.get_format() != Image.FORMAT_RGBA8:
		source = source_image.duplicate()
		source.convert(Image.FORMAT_RGBA8)
	var clipped_region := region.intersection(Rect2i(Vector2i.ZERO, output_size))
	if clipped_region.size.x > 0 and clipped_region.size.y > 0:
		output.blit_rect(source, clipped_region, clipped_region.position)
	return output


static func _get_rider_offset(
	rider_offsets: Dictionary,
	direction: String,
	frame_index: int
) -> Vector2i:
	var offsets_value: Variant = rider_offsets.get(direction, [])
	if not offsets_value is Array or (offsets_value as Array).is_empty():
		return Vector2i.ZERO
	var offsets := offsets_value as Array
	var offset_value: Variant = offsets[mini(frame_index, offsets.size() - 1)]
	if not offset_value is Array or (offset_value as Array).size() < 2:
		return Vector2i.ZERO
	return Vector2i(int((offset_value as Array)[0]), int((offset_value as Array)[1]))


static func _get_rider_offset_adjustment(adjustments: Dictionary, direction: String) -> Vector2i:
	var adjustment_value: Variant = adjustments.get(direction, Vector2i.ZERO)
	if adjustment_value is Vector2i:
		return adjustment_value as Vector2i
	if adjustment_value is Vector2:
		return Vector2i(adjustment_value as Vector2)
	return Vector2i.ZERO


static func _clear_hidden_region(image: Image, regions: Dictionary, direction: String) -> void:
	if image == null:
		return
	var region_value: Variant = regions.get(direction, Rect2i())
	if not region_value is Rect2i:
		return
	var region := (region_value as Rect2i).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if region.size.x <= 0 or region.size.y <= 0:
		return
	image.fill_rect(region, Color.TRANSPARENT)


static func _direction_from_animation(animation_name: String) -> String:
	for direction: String in ["down", "left", "right", "up"]:
		if animation_name.ends_with("_%s" % direction):
			return direction
	return "down"


static func _direction_row(direction: String) -> int:
	match direction:
		"left":
			return 1
		"right":
			return 2
		"up":
			return 3
		_:
			return 0


static func _idle_frame_count(definition: Dictionary) -> int:
	return clampi(int(definition.get("idleFrameCount", 1)), 1, FRAME_COLUMNS)


static func _idle_speed(definition: Dictionary) -> float:
	return maxf(float(definition.get("idleAnimationSpeed", IDLE_ANIMATION_SPEED)), 0.1)


static func _idle_duration(definition: Dictionary, frame: int) -> float:
	var durations: Array = definition.get("idleFrameDurations", [])
	return maxf(float(durations[frame]), 0.01) if frame < durations.size() else 1.0


static func _apply_idle_sheet(frames: SpriteFrames, definition: Dictionary, field: String, frame_size: Vector2i) -> bool:
	# A dedicated idle atlas can hold a standing pose or a slow authored cycle.
	var path := str(definition.get(field, ""))
	if path.is_empty():
		return true
	var count := _idle_frame_count(definition)
	var texture := _load_mount_texture(path)
	if texture == null or Vector2i(texture.get_size()) != frame_size * Vector2i(count, FRAME_ROWS):
		return false
	for row: int in range(FRAME_ROWS):
		var direction: String = str(["down", "left", "right", "up"][row])
		var animation := StringName("idle_" + direction)
		frames.clear(animation)
		frames.set_animation_speed(animation, _idle_speed(definition))
		for column in range(count):
			frames.add_frame(animation, _make_frame_texture(texture, column, row, frame_size), _idle_duration(definition, column))
	return true


static func _build_sprite_frames(texture: Texture2D, frame_size: Vector2i) -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	for row: int in range(FRAME_ROWS):
		var direction: String = str(["down", "left", "right", "up"][row])
		var idle_name := StringName("idle_%s" % direction)
		frames.add_animation(idle_name)
		frames.set_animation_speed(idle_name, IDLE_ANIMATION_SPEED)
		frames.set_animation_loop(idle_name, true)
		frames.add_frame(idle_name, _make_frame_texture(texture, 0, row, frame_size))

		var walk_name := StringName("walk_%s" % direction)
		frames.add_animation(walk_name)
		frames.set_animation_speed(walk_name, WALK_ANIMATION_SPEED)
		frames.set_animation_loop(walk_name, true)
		for column: int in range(FRAME_COLUMNS):
			frames.add_frame(walk_name, _make_frame_texture(texture, column, row, frame_size))
	return frames


static func _make_frame_texture(
	texture: Texture2D,
	column: int,
	row: int,
	frame_size: Vector2i
) -> AtlasTexture:
	var frame := AtlasTexture.new()
	frame.atlas = texture
	frame.region = Rect2(
		Vector2(column * frame_size.x, row * frame_size.y),
		Vector2(frame_size)
	)
	return frame


static func _get_texture_image(texture: Texture2D) -> Image:
	if texture == null:
		return null
	if texture is AtlasTexture:
		var atlas_texture := texture as AtlasTexture
		if atlas_texture.atlas == null:
			return null
		var atlas_image := atlas_texture.atlas.get_image()
		if atlas_image == null:
			return null
		var region := atlas_texture.region
		return atlas_image.get_region(Rect2i(
			Vector2i(region.position),
			Vector2i(region.size)
		))
	return texture.get_image()
