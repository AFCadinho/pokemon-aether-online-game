extends Node

class_name WorldTransitionServiceNode

const TRANSITION_ACCESS_ENDPOINT := "/game/world/transitions/%s/access"
const TRANSITION_ENTER_ENDPOINT := "/game/world/transitions/%s/enter"
const AREA_ACCESS_ENDPOINT := "/game/world/areas/%s/access"
const REQUEST_TIMEOUT_SECONDS := 8.0
const FACING_DIRECTIONS: Array[String] = ["up", "down", "left", "right"]

var transition_access_cache: Dictionary = {}
var area_access_cache: Dictionary = {}


func get_area_access(area_id: String, force_refresh := false) -> Dictionary:
	var normalized_area_id := area_id.strip_edges()
	if normalized_area_id.is_empty():
		return {"success": false, "error": "Missing area_id."}
	if not AuthService.is_authenticated():
		return {"success": false, "error": "Not authenticated."}
	if not force_refresh and area_access_cache.has(normalized_area_id):
		return {
			"success": true,
			"access": area_access_cache[normalized_area_id],
		}

	var base_url: String = await GatewayApiConfig.get_base_url()
	var response := await _request_json(
		base_url + (_area_access_endpoint() % normalized_area_id.uri_encode()),
		HTTPClient.METHOD_GET,
		GatewayApiConfig.get_accept_headers(),
		""
	)
	if not bool(response.get("success", false)):
		return response

	var access := _dictionary_from_value(response.get("body", {}))
	if access.is_empty():
		return {"success": false, "error": "Area access response was empty."}
	area_access_cache[normalized_area_id] = access
	return {"success": true, "access": access}


func get_transition_access(transition_id: String, force_refresh := false) -> Dictionary:
	var normalized_transition_id := transition_id.strip_edges()
	if normalized_transition_id.is_empty():
		return {"success": false, "error": "Missing transition_id."}
	if not AuthService.is_authenticated():
		return {"success": false, "error": "Not authenticated."}
	if not force_refresh and transition_access_cache.has(normalized_transition_id):
		return {
			"success": true,
			"access": transition_access_cache[normalized_transition_id],
		}

	var base_url: String = await GatewayApiConfig.get_base_url()
	var response := await _request_json(
		base_url + (_transition_access_endpoint() % normalized_transition_id.uri_encode()),
		HTTPClient.METHOD_GET,
		GatewayApiConfig.get_accept_headers(),
		""
	)
	if not bool(response.get("success", false)):
		return response

	var access := _dictionary_from_value(response.get("body", {}))
	if access.is_empty():
		return {"success": false, "error": "Transition access response was empty."}
	transition_access_cache[normalized_transition_id] = access
	return {"success": true, "access": access}


func enter_transition(
	transition_id: String,
	facing_direction: String,
	confirm_entry_fee := false,
	safari_ticket_item_id := "",
	confirm_league_entry := false
) -> Dictionary:
	var normalized_transition_id := transition_id.strip_edges()
	var normalized_facing_direction := facing_direction.strip_edges().to_lower()
	if normalized_transition_id.is_empty():
		return {"success": false, "error": "Missing transition_id."}
	if normalized_facing_direction not in FACING_DIRECTIONS:
		return {"success": false, "error": "Invalid transition facing direction."}
	if not AuthService.is_authenticated():
		return {"success": false, "error": "Not authenticated."}
	if OS.has_feature("web"):
		var checked := await get_transition_access(normalized_transition_id, true)
		if not bool(checked.get("success", false)):
			return checked
		var access := _dictionary_from_value(checked.get("access", {}))
		var reason := str(access.get("reasonCode", ""))
		var has_admission_confirmation := (
			(confirm_entry_fee and reason == "ENTRY_FEE_REQUIRED")
			or (confirm_league_entry and reason == "LEAGUE_CONFIRMATION_REQUIRED")
			or (not safari_ticket_item_id.is_empty() and reason == "SAFARI_TICKET_REQUIRED")
		)
		if bool(access.get("allowed", false)) or has_admission_confirmation:
			var area_id := str(access.get("areaId", ""))
			var scene_path := WebAssetModuleService.scene_for_map(area_id)
			if not scene_path.is_empty():
				var assets := await WebAssetModuleService.ensure_scene_available(scene_path)
				if not bool(assets.get("success", false)):
					return assets

	var base_url: String = await GatewayApiConfig.get_base_url()
	var enter_payload := {"facingDirection": normalized_facing_direction}
	if confirm_league_entry:
		enter_payload["confirmLeagueEntry"] = true
	if confirm_entry_fee:
		enter_payload["confirmEntryFee"] = true
	if not safari_ticket_item_id.is_empty():
		enter_payload["safariTicketItemId"] = safari_ticket_item_id
	var response := await _request_json(
		base_url + (_transition_enter_endpoint() % normalized_transition_id.uri_encode()),
		HTTPClient.METHOD_POST,
		GatewayApiConfig.get_json_headers(),
		JSON.stringify(enter_payload)
	)
	if not bool(response.get("success", false)):
		return response

	var body := _dictionary_from_value(response.get("body", {}))
	var access := _dictionary_from_value(body.get("access", {}))
	if not access.is_empty():
		transition_access_cache[normalized_transition_id] = access
	var story := _dictionary_from_value(body.get("story", {}))
	var wallet := _dictionary_from_value(body.get("wallet", {}))
	if not wallet.is_empty():
		PlayerWalletService.apply_wallet_result({"success": true, "wallet": wallet})
	if not story.is_empty():
		StoryService.apply_story_if_not_stale(story)
	if bool(body.get("allowed", false)) and not safari_ticket_item_id.is_empty():
		InventoryService.load_inventory.call_deferred()
	return {
		"success": true,
		"allowed": bool(body.get("allowed", false)),
		"transitionId": str(body.get("transitionId", normalized_transition_id)),
		"access": access,
		"state": _dictionary_from_value(body.get("state", {})),
		"story": story,
	}


func admit_viridian_gym_challenger() -> Dictionary:
	return await _confirm_viridian_gym_access("guard/admit", "kanto_viridian_city__to_gym")


func complete_viridian_giovanni_dialogue() -> Dictionary:
	return await _confirm_viridian_gym_access("giovanni/complete", "kanto_viridian_city_gym__to_b1f")


func _confirm_viridian_gym_access(action: String, transition_id: String) -> Dictionary:
	var base_url: String = await GatewayApiConfig.get_base_url()
	var response := await _request_json(
		base_url + "/game/world/viridian-gym/" + action, HTTPClient.METHOD_POST,
		GatewayApiConfig.get_accept_headers(), ""
	)
	if not response.get("success", false):
		return response
	var access := _dictionary_from_value(response.get("body", {}))
	var area_id := str(access.get("areaId", ""))
	if area_id.is_empty():
		return {"success": false, "error": "Missing gym area access."}
	area_access_cache[area_id] = access
	transition_access_cache.erase(transition_id)
	return {"success": true, "access": access}


func get_league_ceremony() -> Dictionary:
	var base_url: String = await GatewayApiConfig.get_base_url()
	return await _request_json(
		base_url + "/game/world/kanto-league/ceremony", HTTPClient.METHOD_GET,
		GatewayApiConfig.get_accept_headers(), ""
	)


func finish_league_ceremony(entry_id: String) -> Dictionary:
	var base_url: String = await GatewayApiConfig.get_base_url()
	return await _request_json(
		base_url + "/game/world/kanto-league/ceremony/" + entry_id.uri_encode() + "/home",
		HTTPClient.METHOD_POST, GatewayApiConfig.get_accept_headers(), ""
	)


func get_safari_visit() -> Dictionary:
	var base_url: String = await GatewayApiConfig.get_base_url()
	return await _request_json(
		base_url + "/game/world/safari/visit", HTTPClient.METHOD_GET,
		GatewayApiConfig.get_accept_headers(), ""
	)


func return_from_safari() -> Dictionary:
	var base_url: String = await GatewayApiConfig.get_base_url()
	return await _request_json(
		base_url + "/game/world/safari/return", HTTPClient.METHOD_POST,
		GatewayApiConfig.get_accept_headers(), ""
	)


func clear_cache() -> void:
	transition_access_cache.clear()
	area_access_cache.clear()


func _transition_access_endpoint() -> String:
	return TRANSITION_ACCESS_ENDPOINT


func _area_access_endpoint() -> String:
	return AREA_ACCESS_ENDPOINT


func _transition_enter_endpoint() -> String:
	return TRANSITION_ENTER_ENDPOINT


func _request_json(
	url: String,
	method: HTTPClient.Method,
	headers: PackedStringArray,
	body: String
) -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = REQUEST_TIMEOUT_SECONDS
	add_child(request)

	var error: Error = request.request(url, headers, method, body)
	if error != OK:
		request.queue_free()
		return {"success": false, "error": "Could not start request: %s" % error_string(error)}

	var result: Array = await request.request_completed
	request.queue_free()

	var request_result := int(result[0])
	var response_code := int(result[1])
	var response_text := (result[3] as PackedByteArray).get_string_from_utf8()
	if request_result != HTTPRequest.RESULT_SUCCESS:
		return {
			"success": false,
			"status": response_code,
			"error": BackendErrorLocalizationService.transport_message(request_result),
			"raw": response_text,
		}

	var parsed_body: Variant = JSON.parse_string(response_text)
	var body_dictionary: Dictionary = parsed_body if typeof(parsed_body) == TYPE_DICTIONARY else {}
	if response_code < 200 or response_code >= 300:
		return {
			"success": false,
			"status": response_code,
			"error": BackendErrorLocalizationService.message({
				"body": body_dictionary,
				"status": response_code,
			}),
			"body": body_dictionary,
			"raw": response_text,
		}
	return {"success": true, "status": response_code, "body": body_dictionary}


func _dictionary_from_value(value: Variant) -> Dictionary:
	return value as Dictionary if typeof(value) == TYPE_DICTIONARY else {}
