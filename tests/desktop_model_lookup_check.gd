extends SceneTree
## Compare every admitted key with the checked-in catalogs, including keys
## shared by multiple revisions. No downloaded data or account required.
const Pilot = preload("res://scripts/services/model_pair_pilot.gd")
var seen := {}
var checked := 0
var failed := false

func _init() -> void:
	OS.set_environment("POKEAETHER_SHARED_MODEL_PRODUCTION_TEST", "1")
	OS.set_environment("POKEAETHER_SHARED_MODEL_PRODUCTION_REVISION", "v16")
	_run.call_deferred()

func _run() -> void:
	if not Pilot._lookups.is_empty() or not Pilot.production_current():
		push_error("Run the desktop lookup check in a clean, offline slot profile")
		quit(1)
		return
	var current := Pilot.catalog()
	_check_parallel(current)
	_check_catalog(current)
	if Pilot._lookups.size() != 1:
		push_error("A current binding must not load previous releases")
		failed = true
	var previous: Dictionary = load(Pilot.RELEASE_CATALOG_PATH).data
	_check_parallel(previous)
	_check_catalog(previous)
	_check_catalog(load(Pilot.PREVIOUS_CATALOG_PATH).data)
	_check_catalog(Pilot._legacy_trusted())
	if checked == 0 or not Pilot.asset_for("invalid", "0".repeat(64)).is_empty():
		push_error("Expected checked bindings only")
		failed = true
	print("DESKTOP_LOOKUPS ", "FAIL" if failed else "PASS", " keys=", seen.size(), " checked=", checked)
	quit(1 if failed else 0)

# Start several readers before either the active index or its fallback
# exists. Each reader modifies only its own copy of an approved binding.
func _check_parallel(catalog: Dictionary) -> void:
	var readers: Array[Thread] = []
	for lane in 4:
		var reader := Thread.new()
		if reader.start(_read_bindings.bind(catalog.assets, lane)) == OK:
			readers.append(reader)
		else:
			push_error("Could not start catalog reader")
			failed = true
	for reader in readers:
		if reader.wait_to_finish() != true:
			push_error("Concurrent lookup changed a model binding")
			failed = true

func _read_bindings(assets: Array, lane: int) -> bool:
	for i in range(lane, assets.size(), 4):
		var asset: Dictionary = assets[i]
		if asset.get("format") not in ["model-pair-pck-v1", "model-texture-pck-v1"]:
			continue
		var copy := Pilot.asset_for("asset:" + asset.asset_id, asset.sha256)
		if copy != asset:
			return false
		copy.pair_manifest.clear()
	return true

func _check_catalog(catalog: Dictionary) -> void:
	for asset: Dictionary in catalog.assets:
		if asset.get("format") not in ["model-pair-pck-v1", "model-texture-pck-v1"]:
			continue
		_compare("asset:" + asset.asset_id, asset.sha256, asset)
		for appearance: Dictionary in asset.appearances:
			_compare(appearance.runtime_identity, appearance.runtime_sha256, asset)

func _compare(identity: String, digest: String, expected: Dictionary) -> void:
	var key := identity + ":" + digest
	var result := Pilot.asset_for(identity, digest)
	if result != expected:
		if not failed:
			push_error("Incorrect historical or current model binding for " + identity)
		failed = true
	seen[key] = true
	checked += 1
	if checked % 101 == 1:
		result.clear()
		if Pilot.asset_for(identity, digest) != expected:
			push_error("A caller changed the trusted binding for " + identity)
			failed = true
