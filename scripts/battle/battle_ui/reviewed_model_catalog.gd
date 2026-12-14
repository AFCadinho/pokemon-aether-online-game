extends RefCounted
## Checked-in approval, not metadata supplied by a local catalog or Settings.
const Metadata = preload("res://scripts/services/battle_model_metadata.gd")
static var DATA: JSON = null if OS.get_name() == "Android" else Metadata.read(Metadata.MODELS):
	get:
		return DATA if DATA != null else Metadata.read(Metadata.MODELS)
const SCREENED = preload("res://scripts/battle/battle_ui/screened_model_catalog.json")
const SharedForms = preload("res://scripts/battle/battle_ui/shared_form_models.gd")
const PairPilot = preload("res://scripts/services/model_pair_pilot.gd")
const FORM_NAME_ALIASES := {
	"charizard-megax": "charizard-mega-x", "charizard-megay": "charizard-mega-y",
	"mewtwo-megax": "mewtwo-mega-x", "mewtwo-megay": "mewtwo-mega-y",
	"landorus-incarnate": "landorus", "thundurus-incarnate": "thundurus",
	"tornadus-incarnate": "tornadus", "meloetta-aria": "meloetta",
}

static func key(species: String, shiny: bool) -> String:
	var normalized := species.to_lower().replace(" ", "-")
	return normalized + "@shiny" if shiny and not normalized.is_empty() else normalized

static func canonical_identity(identity: String) -> String:
	# Legends: Z-A gives both Meowstic genders the same Mega design. Keep the
	# battle/catalog identities separate, but resolve both to the shared model.
	var shiny := identity.ends_with("@shiny")
	var base := identity.trim_suffix("@shiny") if shiny else identity
	if base == "meowstic-f-mega":
		base = "meowstic-m-mega"
	if base in ["mr.-mime-galar", "mrmime-galar"]:
		base = "mr-mime-galar"
	base = SharedForms.canonical_species(FORM_NAME_ALIASES.get(base, base))
	return base + ("@shiny" if shiny else "")

static func aliases_for(identity: String) -> Array[String]:
	var base := identity.trim_suffix("@shiny")
	if base == "meowstic-m-mega":
		return ["meowstic-f-mega" + ("@shiny" if identity.ends_with("@shiny") else "")]
	if base == "mr-mime-galar":
		var suffix := "@shiny" if identity.ends_with("@shiny") else ""
		return ["mr.-mime-galar" + suffix, "mrmime-galar" + suffix]
	var named: Array[String] = SharedForms.aliases_for(identity)
	for alias: String in FORM_NAME_ALIASES:
		if FORM_NAME_ALIASES[alias] == base:
			named.append(alias + ("@shiny" if identity.ends_with("@shiny") else ""))
	if not named.is_empty(): return named
	return []

static func add_alias_entries(entries: Dictionary) -> void:
	# Keep the downloaded/catalog row under its canonical identity, then expose
	# a second lookup key for forms that intentionally share that exact model.
	for identity: String in entries.keys():
		for alias: String in aliases_for(identity):
			if entries.has(alias):
				continue
			var entry: Dictionary = entries[identity].duplicate(true)
			entry.species = alias
			entries[alias] = entry

static func entry_key(entry: Dictionary) -> String:
	var species := str(entry.get("species", ""))
	var variant := str(entry.get("variant", "normal"))
	if variant not in ["normal", "shiny"]:
		return ""
	# Read the earlier offline prepared identity as well as explicit variants.
	if species.ends_with("@shiny"):
		if entry.has("variant") and variant != "shiny":
			return ""
		return species
	return key(species, variant == "shiny")

static func supports(identity: String) -> bool:
	if OS.has_feature("web"):
		return false
	var canonical := canonical_identity(identity)
	return DATA.data.models.has(canonical) or SCREENED.data.models.has(canonical)

static func approved_digest(model: Dictionary, digest: String) -> bool:
	return not model.is_empty() and (digest == model.get("sha256", "") or digest in model.get("previous_sha256", []))

static func screened_digest(model: Dictionary, digest: String) -> bool:
	# Screened candidates deliberately do not inherit the old-revision allowance.
	# They are local normal-form test assets, not portable reviewed-pack content.
	return not model.is_empty() and digest == model.get("sha256", "")

static func is_screened(identity: String, digest := "") -> bool:
	var model: Dictionary = SCREENED.data.models.get(identity, {})
	return not model.is_empty() and (digest.is_empty() or screened_digest(model, digest))

static func pack_entries(manifest: Dictionary, directory: String) -> Array:
	if OS.has_feature("web"):
		return []
	# Portable packs are stricter than the historical two-model local catalog.
	var engine := Engine.get_version_info()
	if engine.major != 4 or engine.minor != 6 or manifest.get("godot") != "4.6":
		return []
	if manifest.get("schema") != 1 or manifest.get("kind") != "pokeaether-reviewed-model-pack" or manifest.get("qualification_sha256") != DATA.data.qualification_sha256:
		return []
	var entries: Variant = manifest.get("entries")
	if not entries is Array or entries.is_empty() or entries.size() > DATA.data.models.size():
		return []
	var result := []
	var seen := {}
	var total := 0
	var folder := DirAccess.open(directory)
	if folder == null or folder.is_link("models"):
		return []
	for raw: Variant in entries:
		if not raw is Dictionary or not raw.get("species") is String or "@" in raw.species:
			return []
		var identity := entry_key(raw)
		var model: Dictionary = DATA.data.models.get(identity, {})
		if seen.has(identity) or raw.get("runtime_schema") != 1 or not approved_digest(model, str(raw.get("runtime_sha256", ""))):
			return []
		var expected: String = "models/" + str(raw.runtime_sha256) + ".scn"
		var bytes: Variant = raw.get("bytes")
		if raw.get("runtime_path") != expected or folder.is_link(expected) or not (bytes is int or bytes is float):
			return []
		if not is_finite(float(bytes)) or bytes != floor(float(bytes)) or bytes <= 0 or bytes > 134217728:
			return []
		total += int(bytes)
		if total > 536870912:
			return []
		seen[identity] = true
		var entry: Dictionary = raw.duplicate(true)
		entry.runtime_path = directory.path_join(expected)
		result.append(entry)
	return result

static func resolve(identity: String, digest: String) -> Dictionary:
	if OS.has_feature("web"):
		return {}
	var requested_identity := identity
	identity = canonical_identity(identity)
	var model: Dictionary = DATA.data.models.get(identity, {})
	var profiles: Dictionary = DATA.data.profiles
	var accepted := approved_digest(model, digest)
	var source_digest := digest
	if not accepted:
		var pair := PairPilot.asset_for(identity, digest)
		for appearance: Dictionary in pair.get("appearances", []):
			if appearance.runtime_identity == identity:
				source_digest = str(appearance.source_sha256)
				accepted = approved_digest(model, source_digest)
	# Superseded wrong-species archives remain recognizable by old installers,
	# but may never borrow the replacement anatomy, placement or attack sockets.
	if source_digest in model.get("revoked_runtime_sha256", []):
		return {}
	if not accepted:
		model = SCREENED.data.models.get(identity, {})
		profiles = SCREENED.data.profiles
		accepted = screened_digest(model, digest)
	if not accepted or not profiles.has(model.get("profile", "")):
		return {}
	var profile: Dictionary = profiles[model.profile].duplicate(true)
	# A qualified smaller container keeps its original cache admission cost.
	# This comes only from the checked-in approval, never from a local catalog.
	var cache_bytes: Variant = model.get("cache_source_bytes", 0)
	if (cache_bytes is int or cache_bytes is float) and is_finite(float(cache_bytes)) and cache_bytes == floor(float(cache_bytes)) and cache_bytes > 0 and cache_bytes <= 134217728:
		profile["cache_source_bytes"] = int(cache_bytes)
	profile = preload("res://scripts/battle/animations/gliscor_flight.gd").profile_for(identity, source_digest, profile)
	profile = preload("res://scripts/battle/animations/mega_garchomp_standing.gd").profile_for(identity, source_digest, profile)
	profile = preload("res://scripts/battle/animations/charmander_breath.gd").profile_for(identity, source_digest, profile)
	# The screened cohort has source timing and placement only. It has not passed
	# arena grounding or motion-clearance calibration, so keep those optional and
	# let the presenter select its existing safe classic-arena fallback.
	if profile.get("grounding") is Dictionary:
		profile.grounding["sha256"] = digest
	if profile.get("motion") is Dictionary:
		profile.motion["sha256"] = digest
	# Semantic attack routing is accepted only from the checked-in review
	# profile. A selected local catalog can never supply or override it.
	var attack_family_actions: Variant = profile.get("attack_family_actions", {})
	if not attack_family_actions is Dictionary:
		profile.attack_family_actions = {}
	else:
		var filtered := {}
		var available_actions: Dictionary = profile.get("action_timing", {})
		for family: Variant in attack_family_actions:
			var action := str(attack_family_actions[family])
			if family is String and family in ["bite", "claw_slash", "punch", "kick", "body_charge", "tail", "wing", "generic"] and action in ["physical_attack", "physical_attack_2"] and available_actions.has(action):
				filtered[family] = action
		profile.attack_family_actions = filtered
	return SharedForms.profile_for(requested_identity, profile)
