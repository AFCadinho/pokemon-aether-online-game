extends RefCounted
## Pinned shared-model catalogs for production and local qualification.
const DATA = preload("res://data/model_pair_pilot.json")
const NEW_PRODUCTION = preload("res://data/approved_3d_release_v16.json")
const NEW_CATALOG_PATH := "res://data/model_pair_release_v16_catalog.json"
const NEW_PRODUCTION_PATH := "res://data/approved_3d_bundles_v16_index.json"
const PRODUCTION = preload("res://data/approved_3d_release_v15.json")
const PREVIOUS_PRODUCTION = preload("res://data/approved_3d_release_v14.json")
const LEGACY_PRODUCTION = preload("res://data/approved_3d_release_v13.json")
const RELEASE_CATALOG_PATH := "res://data/model_pair_release_v15_catalog.json"
const PREVIOUS_CATALOG_PATH := "res://data/model_pair_release_v14_catalog.json"
const CATALOG_PATH := "res://data/model_pair_catalog.json"
const QUALIFIED_PATH := "res://data/model_pair_qualified.json"
const GEOMETRY_PATH := "res://data/model_pair_geometry.json"
const GEOMETRY_CATALOG_PATH := "res://data/model_pair_geometry_catalog.json"
const PRODUCTION_PATH := "res://data/approved_3d_bundles_v15_index.json"
const PREVIOUS_PRODUCTION_PATH := "res://data/approved_3d_bundles_v14_index.json"
const LEGACY_PRODUCTION_PATH := "res://data/approved_3d_bundles_v13_index.json"
const TEXTURE_CATALOG_PATH := "res://data/model_texture_pilot_catalog.json"
const REFERENCE_FORMAT := "model-pair-ref-v1"
static var _catalog := {}
static var _qualified_catalog := {}
static var _geometry_catalog := {}
static var _production_catalog := {}
static var _lookups := {}
static var _catalog_mutex := Mutex.new()
static var _lookup_mutex := Mutex.new()

static func textures_enabled() -> bool:
	return OS.is_debug_build() and OS.get_environment("POKEAETHER_SHARED_MODEL_TEXTURE_TEST") == "1"

static func geometry_enabled() -> bool:
	return textures_enabled() or production_enabled() or (OS.is_debug_build() and OS.get_environment("POKEAETHER_SHARED_MODEL_GEOMETRY_TEST") == "1")

static func production_enabled() -> bool:
	var experimental_android := OS.has_feature("android") and OS.has_feature("android_3d_experimental") and not OS.has_feature("web")
	if OS.is_debug_build():
		var override := OS.get_environment("POKEAETHER_SHARED_MODEL_PRODUCTION_TEST")
		if not override.is_empty():
			return override == "1"
		# Local desktop play must use the published collection too: most of the
		# old v11/v12 ZIPs have been retired. Explicit diagnostics keep their pins.
		if not OS.has_feature("editor") and not experimental_android:
			return false
		for mode in ["TEXTURE_TEST", "GEOMETRY_TEST", "QUALIFIED_TEST", "CATALOG_TEST", "PILOT"]:
			if OS.get_environment("POKEAETHER_SHARED_MODEL_" + mode) == "1":
				return false
	return allows_production(OS.has_feature("web"), OS.has_feature("android"), OS.has_feature("android_3d_experimental"),
		OS.has_feature("windows") or OS.has_feature("linuxbsd") or OS.has_feature("macos"))

static func allows_production(web: bool, android: bool, experimental: bool, desktop: bool) -> bool:
	return not web and (experimental if android else desktop)

static func catalog_enabled() -> bool:
	return OS.is_debug_build() and OS.get_environment("POKEAETHER_SHARED_MODEL_CATALOG_TEST") == "1"

static func qualified_enabled() -> bool:
	return OS.is_debug_build() and OS.get_environment("POKEAETHER_SHARED_MODEL_QUALIFIED_TEST") == "1"

static func enabled() -> bool:
	return geometry_enabled() or qualified_enabled() or catalog_enabled() or (OS.is_debug_build() and OS.get_environment("POKEAETHER_SHARED_MODEL_PILOT") == "1")

static func production_revision() -> String:
	# USB renderer comparisons keep the already published model collection.
	# The normal release selects v16; neither flag publishes assets.
	if OS.has_feature("android") and OS.has_feature("android_3d_experimental") and (OS.has_feature("android_3d_local_v14") or (OS.is_debug_build() and OS.has_feature("android_gpu_isolation"))):
		return "v14"
	if OS.is_debug_build():
		var revision := OS.get_environment("POKEAETHER_SHARED_MODEL_PRODUCTION_REVISION")
		if revision in ["v13", "v14", "v15"]:
			return revision
	return "v16"

static func production_v14() -> bool:
	return production_enabled() and production_revision() == "v14"

static func production_current() -> bool:
	return production_enabled() and production_revision() != "v13"

static func data_path() -> String:
	if textures_enabled(): return TEXTURE_CATALOG_PATH
	if production_enabled():
		if production_revision() == "v16": return NEW_PRODUCTION_PATH
		return LEGACY_PRODUCTION_PATH if production_revision() == "v13" else (PREVIOUS_PRODUCTION_PATH if production_v14() else PRODUCTION_PATH)
	if geometry_enabled():
		return GEOMETRY_PATH
	if qualified_enabled():
		return QUALIFIED_PATH
	return CATALOG_PATH if catalog_enabled() else "res://data/model_pair_pilot.json"

static func catalog() -> Dictionary:
	if textures_enabled(): return load(TEXTURE_CATALOG_PATH).data
	if production_current():
		_catalog_mutex.lock()
		var revision := production_revision()
		if not _production_catalog.has(revision):
			var trusted_path := NEW_CATALOG_PATH if revision == "v16" else (PREVIOUS_CATALOG_PATH if production_v14() else RELEASE_CATALOG_PATH)
			_production_catalog[revision] = _expand_index(load(data_path()).data, load(trusted_path).data)
		var production: Dictionary = _production_catalog[revision]
		_catalog_mutex.unlock()
		return production
	if not catalog_enabled() and not qualified_enabled() and not geometry_enabled():
		return DATA.data
	_catalog_mutex.lock()
	if _catalog.is_empty():
		# Only this checked-in resource supplies bindings; a local index cannot.
		_catalog = load(CATALOG_PATH).data
	var result := _catalog
	if qualified_enabled():
		if _qualified_catalog.is_empty():
			_qualified_catalog = _expand_index(load(QUALIFIED_PATH).data, _catalog)
		result = _qualified_catalog
	if geometry_enabled():
		if _geometry_catalog.is_empty():
			var merged := _catalog.duplicate(true)
			var positions := {}
			for i in merged.assets.size(): positions[merged.assets[i].asset_id] = i
			for asset: Dictionary in load(GEOMETRY_CATALOG_PATH).data.assets:
				if positions.has(asset.asset_id): merged.assets[positions[asset.asset_id]] = asset
				else: merged.assets.append(asset)
			_geometry_catalog = _expand_index(load(data_path()).data, merged)
		result = _geometry_catalog
	_catalog_mutex.unlock()
	return result

static func release() -> Dictionary:
	if production_enabled() and not textures_enabled():
		if production_revision() == "v16": return NEW_PRODUCTION.data
		return LEGACY_PRODUCTION.data if production_revision() == "v13" else (PREVIOUS_PRODUCTION.data if production_v14() else PRODUCTION.data)
	if not enabled():
		return {}
	var path := data_path()
	var selected := catalog()
	var digest := FileAccess.get_sha256(path)
	var file := FileAccess.open(path, FileAccess.READ)
	var ids: Array[String] = []
	for asset: Dictionary in selected.assets:
		ids.append(str(asset.asset_id))
	return {"revision": selected.catalog_revision, "requiredAssetIds": ids,
		"index": {"object_key": "optional-assets/pokemon_3d/index/pilot-" + digest + ".json", "sha256": digest, "size_bytes": file.get_length()}}

static func asset_for(identity: String, digest: String) -> Dictionary:
	if not enabled():
		return {}
	var path := data_path()
	var key := identity + ":" + digest
	_lookup_mutex.lock()
	if not _lookups.has(path):
		_lookups[path] = _index_assets(catalog().assets)
	var asset: Variant = _lookups[path].get(key)
	# Only older installed packs need a fallback. Resolve each checked-in
	# cohort once, preserving the same exact identity + digest requirements.
	if asset == null and production_current():
		for source: String in [RELEASE_CATALOG_PATH, PREVIOUS_CATALOG_PATH, LEGACY_PRODUCTION_PATH]:
			var fallback_key := "fallback:" + source
			if not _lookups.has(fallback_key):
				var trusted: Dictionary = _legacy_trusted() if source == LEGACY_PRODUCTION_PATH else load(source).data
				_lookups[fallback_key] = _index_assets(trusted.assets, true)
			asset = _lookups[fallback_key].get(key)
			if asset != null:
				break
	_lookup_mutex.unlock()
	if asset is PackedByteArray:
		return bytes_to_var(asset)
	return asset.duplicate(true) if asset != null else {}

static func _index_assets(assets: Array, compact := false) -> Dictionary:
	var lookup := {}
	for asset: Dictionary in assets:
		if asset.get("format") in ["model-pair-pck-v1", "model-texture-pck-v1"]:
			# The active catalog is already resident. Keep only a single binary
			# value per historical binding, shared by its asset and appearance
			# keys. Only locally encoded, trusted data is ever decoded here.
			var value: Variant = var_to_bytes(asset) if compact else asset
			lookup["asset:" + str(asset.asset_id) + ":" + str(asset.sha256)] = value
			for appearance: Dictionary in asset.appearances:
				lookup[str(appearance.runtime_identity) + ":" + str(appearance.runtime_sha256)] = value
	return lookup

static func reference_asset(reference: Variant) -> Dictionary:
	if not reference is Dictionary or reference.size() != 2 or not reference.get("asset_id") is String or not reference.get("sha256") is String:
		return {}
	return asset_for("asset:" + reference.asset_id, reference.sha256)

static func _legacy_trusted() -> Dictionary:
	var merged: Dictionary = load(CATALOG_PATH).data.duplicate(true)
	var positions := {}
	for i in merged.assets.size(): positions[merged.assets[i].asset_id] = i
	for asset: Dictionary in load(GEOMETRY_CATALOG_PATH).data.assets:
		if positions.has(asset.asset_id): merged.assets[positions[asset.asset_id]] = asset
		else: merged.assets.append(asset)
	return merged

static func _expand_index(value: Dictionary, trusted: Dictionary) -> Dictionary:
	if not value.get("assets") is Array:
		return {}
	var by_id := {}
	for asset: Dictionary in trusted.get("assets", []):
		by_id[str(asset.asset_id)] = asset
	var result := value.duplicate(true)
	for position in result.assets.size():
		var row: Variant = result.assets[position]
		if not row is Dictionary:
			return {}
		if row.get("format") != REFERENCE_FORMAT:
			continue
		var asset: Dictionary = by_id.get(row.get("asset_id", ""), {})
		if row.size() != 3 or asset.get("format") not in ["model-pair-pck-v1", "model-texture-pck-v1"] or row.get("sha256") != asset.get("sha256"):
			return {}
		result.assets[position] = asset.duplicate(true)
	return result

static func expand_index(value: Dictionary) -> Dictionary:
	# References are meaningful only against the currently compiled opt-in set.
	if enabled() and value.get("catalog_revision") == LEGACY_PRODUCTION.data.revision:
		return _expand_index(value, _legacy_trusted())
	if enabled() and value.get("catalog_revision") == PRODUCTION.data.revision:
		return _expand_index(value, load(RELEASE_CATALOG_PATH).data)
	if enabled() and value.get("catalog_revision") == PREVIOUS_PRODUCTION.data.revision:
		# A pinned v14 USB build already owns this exact immutable compiled cohort.
		# Reuse it instead of reparsing its large JSON for every cached encounter.
		return _expand_index(value, catalog() if production_v14() else load(PREVIOUS_CATALOG_PATH).data)
	return _expand_index(value, catalog() if enabled() else {})

static func compact_entries(entries: Array) -> Array:
	if not qualified_enabled() and not geometry_enabled():
		return entries
	var result := entries.duplicate(true)
	for entry: Dictionary in result:
		_compact_pair(entry)
	return result

static func expand_entries(value: Variant) -> Array:
	if not value is Array:
		return []
	for entry: Variant in value:
		if entry is Dictionary and not _expand_pair(entry):
			return []
	return value

static func compact_state(state: Dictionary) -> Dictionary:
	if not qualified_enabled() and not geometry_enabled():
		return state
	var result := state.duplicate(true)
	for entry: Dictionary in result.get("assets", {}).values():
		_compact_pair(entry)
	return result

static func expand_state(state: Dictionary) -> Dictionary:
	if not state.get("assets") is Dictionary:
		return {}
	for entry: Variant in state.assets.values():
		if not entry is Dictionary or not _expand_pair(entry):
			return {}
	return state

static func _compact_pair(entry: Dictionary) -> void:
	if entry.get("pair_asset") is Dictionary:
		var asset: Dictionary = entry.pair_asset
		var reference := {"asset_id": asset.get("asset_id"), "sha256": asset.get("sha256")}
		if reference_asset(reference) == asset:
			entry.erase("pair_asset")
			entry["pair_ref"] = reference

static func _expand_pair(entry: Dictionary) -> bool:
	if not entry.has("pair_ref"):
		return true
	if entry.has("pair_asset"):
		return false
	var asset := reference_asset(entry.pair_ref)
	if asset.is_empty():
		return false
	entry.erase("pair_ref")
	entry["pair_asset"] = asset
	return true

static func source_digest(identity: String, digest: String) -> String:
	for appearance: Dictionary in asset_for(identity, digest).get("appearances", []):
		if appearance.runtime_identity == identity:
			return str(appearance.source_sha256)
	return digest

static func entry_asset(entry: Dictionary) -> Dictionary:
	var identity := preload("res://scripts/battle/battle_ui/shared_form_models.gd").canonical_species(str(entry.get("species", "")).trim_suffix("@shiny"))
	if entry.get("variant") == "shiny" or str(entry.get("species", "")).ends_with("@shiny"):
		identity += "@shiny"
	var asset := asset_for(identity, str(entry.get("runtime_sha256", "")))
	if asset.is_empty() or entry.get("pair_asset") != asset or not preload("res://scripts/services/model_pair_pack.gd").texture_paths_valid(entry, asset) or not str(entry.get("pack_path", "")).is_absolute_path():
		return {}
	for appearance: Dictionary in asset.appearances:
		if appearance.runtime_identity == identity:
			if entry.get("runtime_path") == str(asset.pair_manifest.resource_root).path_join(appearance.runtime_path) and entry.get("bytes") == appearance.bytes:
				return asset
	return {}
