extends Node

class_name PlayerWalletServiceNode

signal gem_credit_received(amount: int)

const PLAYER_WALLET_ENDPOINT := "/game/wallet"
const GEM_NOTIFICATIONS_ENDPOINT := "/game/support/gem-notifications"
const PLAYER_BANK_TRANSFER_ENDPOINT := "/game/bank/transfer"
const DEV_ADD_MONEY_ENDPOINT := "/game/dev/wallet/money"
const DEV_ADD_GEMS_ENDPOINT := "/game/dev/wallet/gems"
const DEV_ADD_AETHERITE_ENDPOINT := "/game/dev/wallet/aetherite"
const ALPHA_ADD_AETHERITE_ENDPOINT := "/game/alpha/wallet/aetherite"
const DEV_ADD_BATTLE_POINTS_ENDPOINT := "/game/dev/wallet/battle-points"
const DEV_ADD_CASINO_TOKENS_ENDPOINT := "/game/dev/wallet/casino-tokens"
const WILD_BATTLE_REWARD_ENDPOINT := "/game/wallet/rewards/wild-battle"
const TRAINER_BATTLE_REWARD_ENDPOINT := "/game/wallet/rewards/trainer-battle"
const GLOBAL_EXP_BOOST_ENDPOINT := "/game/global-boosts/exp"
const GLOBAL_SKILL_EXP_BOOST_ENDPOINT := "/game/global-boosts/skill-exp"
const GLOBAL_EV_BOOST_ENDPOINT := "/game/global-boosts/ev"
const GLOBAL_RARE_ENCOUNTER_BOOST_ENDPOINT := "/game/global-boosts/rare-encounter"
const GLOBAL_SHINY_BOOST_ENDPOINT := "/game/global-boosts/shiny"
const GLOBAL_HEAL_ENDPOINT := "/game/global-heal"
const GLOBAL_BUFFS_ENDPOINT := "/game/global-buffs"
const GLOBAL_BOOST_ENDPOINTS := {
	"global_exp": GLOBAL_EXP_BOOST_ENDPOINT,
	"global_skill_exp": GLOBAL_SKILL_EXP_BOOST_ENDPOINT,
	"global_ev": GLOBAL_EV_BOOST_ENDPOINT,
	"global_shiny": GLOBAL_SHINY_BOOST_ENDPOINT,
	"global_rare_encounter": GLOBAL_RARE_ENCOUNTER_BOOST_ENDPOINT,
}
const REQUEST_TIMEOUT_SECONDS := 8.0
var _gem_notification_poll_in_flight := false
var _delivered_gem_notifications: Dictionary = {}

# Keep an uncertain request across closing/reopening the counter; never retry with a new id.
var casino_pending_purchase: Dictionary = {}
var _casino_pending_owner := ""
var _casino_purchase_in_flight := false


func _ready() -> void:
	var timer := Timer.new()
	timer.name = "GemNotificationPollTimer"
	timer.wait_time = 20.0
	timer.autostart = true
	timer.timeout.connect(_poll_gem_notifications)
	add_child(timer)


func _poll_gem_notifications() -> void:
	if _gem_notification_poll_in_flight or not AuthService.is_authenticated():
		return
	if get_tree().get_nodes_in_group("ui_overlay").is_empty():
		return
	_gem_notification_poll_in_flight = true
	var base_url: String = await GatewayApiConfig.get_base_url()
	var response := await _request_json(
		base_url + GEM_NOTIFICATIONS_ENDPOINT, HTTPClient.METHOD_GET,
		GatewayApiConfig.get_accept_headers(), ""
	)
	if bool(response.get("success", false)):
		var body: Dictionary = _dictionary_from_value(response.get("body", {}))
		for value: Variant in _array_from_value(body.get("notifications", [])):
			if not value is Dictionary:
				continue
			var notification: Dictionary = value
			var notification_id := str(notification.get("id", ""))
			var amount := int(notification.get("gems", 0))
			if notification_id == "" or amount <= 0 or _delivered_gem_notifications.has(notification_id):
				continue
			_delivered_gem_notifications[notification_id] = true
			var wallet_result := await load_wallet()
			if not bool(wallet_result.get("success", false)):
				_delivered_gem_notifications.erase(notification_id)
				continue
			apply_wallet_result(wallet_result)
			gem_credit_received.emit(amount)
			var acknowledged := await _request_json(
				base_url + GEM_NOTIFICATIONS_ENDPOINT + "/" + notification_id.uri_encode() + "/ack",
				HTTPClient.METHOD_POST, GatewayApiConfig.get_json_headers(), "{}"
			)
			if not bool(acknowledged.get("success", false)):
				_delivered_gem_notifications.erase(notification_id)
	_gem_notification_poll_in_flight = false


func load_wallet() -> Dictionary:
	if not AuthService.is_authenticated():
		return {
			"success": false,
			"error": "Not authenticated.",
		}

	var base_url: String = await GatewayApiConfig.get_base_url()
	var response: Dictionary = await _request_json(
		base_url + PLAYER_WALLET_ENDPOINT,
		HTTPClient.METHOD_GET,
		GatewayApiConfig.get_accept_headers(),
		""
	)
	return _wallet_result_from_response(response)


func transfer_bank_money(direction: String, amount: int) -> Dictionary:
	if not AuthService.is_authenticated():
		return {
			"success": false,
			"error": "Not authenticated.",
		}
	var normalized_direction := direction.strip_edges().to_lower()
	if normalized_direction not in ["deposit", "withdraw"] or amount <= 0:
		return {
			"success": false,
			"error": "Choose a valid amount.",
		}

	var base_url: String = await GatewayApiConfig.get_base_url()
	var response: Dictionary = await _request_json(
		base_url + PLAYER_BANK_TRANSFER_ENDPOINT,
		HTTPClient.METHOD_POST,
		GatewayApiConfig.get_json_headers(),
		JSON.stringify({
			"direction": normalized_direction,
			"amount": amount,
		})
	)
	return _wallet_result_from_response(response)


func load_global_buffs() -> Dictionary:
	var session := AuthService.session_token
	var user_id := str(AuthService.current_user.get("id", ""))
	if not _global_buffs_context_matches(session, user_id):
		return {"success": false, "error": "Not authenticated."}
	var base_url := await _global_buffs_base_url()
	if not _global_buffs_context_matches(session, user_id):
		return {"success": false, "error": "Session changed."}
	var response := await _request_json(base_url + GLOBAL_BUFFS_ENDPOINT, HTTPClient.METHOD_GET, GatewayApiConfig.get_accept_headers(), "")
	if not _global_buffs_context_matches(session, user_id):
		return {"success": false, "error": "Session changed."}
	if bool(response.get("success", false)):
		if not _valid_global_buffs_body(_dictionary_from_value(response.get("body", {}))):
			return {"success": false, "error": "Incomplete global buffs response."}
		return response
	# Older backends retain their existing APIs. Only a missing route triggers
	# fallback; auth failures/timeouts/server errors must not fan out into six GETs.
	if int(response.get("status", 0)) != 404:
		return response
	var boosts: Array = []
	for boost_id: String in GLOBAL_BOOST_ENDPOINTS:
		response = await _request_json(base_url + str(GLOBAL_BOOST_ENDPOINTS[boost_id]), HTTPClient.METHOD_GET, GatewayApiConfig.get_accept_headers(), "")
		if not _global_buffs_context_matches(session, user_id):
			return {"success": false, "error": "Session changed."}
		var state := _dictionary_from_value(response.get("body", {}))
		if bool(response.get("success", false)) and str(state.get("id", "")) == boost_id:
			boosts.append(state)
	response = await _request_json(base_url + GLOBAL_HEAL_ENDPOINT, HTTPClient.METHOD_GET, GatewayApiConfig.get_accept_headers(), "")
	if not _global_buffs_context_matches(session, user_id):
		return {"success": false, "error": "Session changed."}
	var heal: Dictionary = _dictionary_from_value(response.get("body", {})) if bool(response.get("success", false)) else {}
	return {"success": true, "body": {"boosts": boosts, "heal": heal}}


func _global_buffs_base_url() -> String:
	return await GatewayApiConfig.get_base_url()


func _global_buffs_context_matches(session: String, user_id: String) -> bool:
	return AuthService.is_authenticated() and AuthService.session_token == session and str(AuthService.current_user.get("id", "")) == user_id


func _valid_global_buffs_body(body: Dictionary) -> bool:
	var boosts: Variant = body.get("boosts")
	var heal: Variant = body.get("heal")
	if not boosts is Array or not heal is Dictionary or str(heal.get("id", "")) != "global_heal":
		return false
	var seen: Dictionary = {}
	for value: Variant in boosts:
		if not value is Dictionary:
			return false
		var boost_id := str(value.get("id", ""))
		if not GLOBAL_BOOST_ENDPOINTS.has(boost_id) or seen.has(boost_id):
			return false
		seen[boost_id] = true
	return seen.size() == GLOBAL_BOOST_ENDPOINTS.size()


func load_global_exp_boost() -> Dictionary:
	return await _request_json(
		(await GatewayApiConfig.get_base_url()) + GLOBAL_EXP_BOOST_ENDPOINT,
		HTTPClient.METHOD_GET,
		GatewayApiConfig.get_accept_headers(),
		""
	)


func contribute_to_global_exp_boost(amount: int) -> Dictionary:
	return await _request_json(
		(await GatewayApiConfig.get_base_url()) + GLOBAL_EXP_BOOST_ENDPOINT + "/contributions",
		HTTPClient.METHOD_POST,
		GatewayApiConfig.get_json_headers(),
		JSON.stringify({"amount": amount})
	)


func load_global_skill_exp_boost() -> Dictionary:
	return await _request_json(
		(await GatewayApiConfig.get_base_url()) + GLOBAL_SKILL_EXP_BOOST_ENDPOINT,
		HTTPClient.METHOD_GET,
		GatewayApiConfig.get_accept_headers(),
		""
	)


func contribute_to_global_skill_exp_boost(amount: int) -> Dictionary:
	return await _request_json(
		(await GatewayApiConfig.get_base_url()) + GLOBAL_SKILL_EXP_BOOST_ENDPOINT + "/contributions",
		HTTPClient.METHOD_POST,
		GatewayApiConfig.get_json_headers(),
		JSON.stringify({"amount": amount})
	)


func load_global_ev_boost() -> Dictionary:
	return await _request_json(
		(await GatewayApiConfig.get_base_url()) + GLOBAL_EV_BOOST_ENDPOINT,
		HTTPClient.METHOD_GET,
		GatewayApiConfig.get_accept_headers(),
		""
	)


func contribute_to_global_ev_boost(amount: int) -> Dictionary:
	return await _request_json(
		(await GatewayApiConfig.get_base_url()) + GLOBAL_EV_BOOST_ENDPOINT + "/contributions",
		HTTPClient.METHOD_POST,
		GatewayApiConfig.get_json_headers(),
		JSON.stringify({"amount": amount})
	)


func load_global_rare_encounter_boost() -> Dictionary:
	return await _request_json(
		(await GatewayApiConfig.get_base_url()) + GLOBAL_RARE_ENCOUNTER_BOOST_ENDPOINT,
		HTTPClient.METHOD_GET,
		GatewayApiConfig.get_accept_headers(),
		""
	)


func contribute_to_global_rare_encounter_boost(amount: int) -> Dictionary:
	return await _request_json(
		(await GatewayApiConfig.get_base_url()) + GLOBAL_RARE_ENCOUNTER_BOOST_ENDPOINT + "/contributions",
		HTTPClient.METHOD_POST,
		GatewayApiConfig.get_json_headers(),
		JSON.stringify({"amount": amount})
	)


func load_global_shiny_boost() -> Dictionary:
	return await _request_json(
		(await GatewayApiConfig.get_base_url()) + GLOBAL_SHINY_BOOST_ENDPOINT,
		HTTPClient.METHOD_GET,
		GatewayApiConfig.get_accept_headers(),
		""
	)


func contribute_to_global_shiny_boost(amount: int) -> Dictionary:
	return await _request_json(
		(await GatewayApiConfig.get_base_url()) + GLOBAL_SHINY_BOOST_ENDPOINT + "/contributions",
		HTTPClient.METHOD_POST,
		GatewayApiConfig.get_json_headers(),
		JSON.stringify({"amount": amount})
	)


func load_global_heal() -> Dictionary:
	return await _request_json(
		(await GatewayApiConfig.get_base_url()) + GLOBAL_HEAL_ENDPOINT,
		HTTPClient.METHOD_GET,
		GatewayApiConfig.get_accept_headers(),
		""
	)


func activate_global_heal() -> Dictionary:
	return await _request_json(
		(await GatewayApiConfig.get_base_url()) + GLOBAL_HEAL_ENDPOINT + "/activate",
		HTTPClient.METHOD_POST,
		GatewayApiConfig.get_json_headers(),
		"{}"
	)


func dev_add_money(amount: int) -> Dictionary:
	if not AuthService.is_authenticated():
		return {
			"success": false,
			"error": "Not authenticated.",
		}
	if amount <= 0:
		return {
			"success": false,
			"error": "Amount must be positive.",
		}

	var base_url: String = await GatewayApiConfig.get_base_url()
	var response: Dictionary = await _request_json(
		base_url + DEV_ADD_MONEY_ENDPOINT,
		HTTPClient.METHOD_POST,
		GatewayApiConfig.get_json_headers(),
		JSON.stringify({
			"amount": amount,
		})
	)
	return _wallet_result_from_response(response)


func dev_add_gems(amount: int) -> Dictionary:
	if not AuthService.is_authenticated():
		return {
			"success": false,
			"error": "Not authenticated.",
		}
	if amount <= 0:
		return {
			"success": false,
			"error": "Amount must be positive.",
		}

	var base_url: String = await GatewayApiConfig.get_base_url()
	var response: Dictionary = await _request_json(
		base_url + DEV_ADD_GEMS_ENDPOINT,
		HTTPClient.METHOD_POST,
		GatewayApiConfig.get_json_headers(),
		JSON.stringify({
			"amount": amount,
		})
	)
	return _wallet_result_from_response(response)


func dev_add_aetherite(amount: int) -> Dictionary:
	if not AuthService.is_authenticated():
		return {
			"success": false,
			"error": "Not authenticated.",
		}
	if amount <= 0:
		return {
			"success": false,
			"error": "Amount must be positive.",
		}

	var base_url: String = await GatewayApiConfig.get_base_url()
	var response: Dictionary = await _request_json(
		base_url + DEV_ADD_AETHERITE_ENDPOINT,
		HTTPClient.METHOD_POST,
		GatewayApiConfig.get_json_headers(),
		JSON.stringify({
			"amount": amount,
		})
	)
	return _wallet_result_from_response(response)


func claim_alpha_aetherite(amount: int) -> Dictionary:
	if not AuthService.is_authenticated():
		return {"success": false, "error": "Not authenticated."}
	if amount < 1 or amount > 999999999:
		return {"success": false, "error": "Choose an amount from 1 to 999999999."}
	var base_url: String = await GatewayApiConfig.get_base_url()
	var response: Dictionary = await _request_json(
		base_url + ALPHA_ADD_AETHERITE_ENDPOINT,
		HTTPClient.METHOD_POST,
		GatewayApiConfig.get_json_headers(),
		JSON.stringify({"amount": amount})
	)
	return _wallet_result_from_response(response)


func dev_add_battle_points(amount: int) -> Dictionary:
	if not AuthService.is_authenticated():
		return {
			"success": false,
			"error": "Not authenticated.",
		}
	if amount <= 0:
		return {
			"success": false,
			"error": "Amount must be positive.",
		}

	var base_url: String = await GatewayApiConfig.get_base_url()
	var response: Dictionary = await _request_json(
		base_url + DEV_ADD_BATTLE_POINTS_ENDPOINT,
		HTTPClient.METHOD_POST,
		GatewayApiConfig.get_json_headers(),
		JSON.stringify({
			"amount": amount,
		})
	)
	return _wallet_result_from_response(response)


func dev_add_casino_tokens(amount: int) -> Dictionary:
	if not AuthService.is_authenticated():
		return {
			"success": false,
			"error": "Not authenticated.",
		}
	if amount < 1 or amount > 999999999:
		return {
			"success": false,
			"error": "Choose an amount from 1 to 999999999.",
		}

	var base_url: String = await GatewayApiConfig.get_base_url()
	var response: Dictionary = await _request_json(
		base_url + DEV_ADD_CASINO_TOKENS_ENDPOINT,
		HTTPClient.METHOD_POST,
		GatewayApiConfig.get_json_headers(),
		JSON.stringify({
			"amount": amount,
		})
	)
	return _wallet_result_from_response(response)


func award_wild_battle_money(battle_id: String) -> Dictionary:
	if not AuthService.is_authenticated():
		return {
			"success": false,
			"error": "Not authenticated.",
		}
	if battle_id.strip_edges() == "":
		return {
			"success": false,
			"error": "Missing battle id.",
		}

	var base_url: String = await GatewayApiConfig.get_base_url()
	var response: Dictionary = await _request_json(
		base_url + WILD_BATTLE_REWARD_ENDPOINT,
		HTTPClient.METHOD_POST,
		GatewayApiConfig.get_json_headers(),
		JSON.stringify({
			"battleId": battle_id,
		})
	)
	return _reward_claim_result_from_response(response)


func award_trainer_battle_rewards(battle_id: String) -> Dictionary:
	if not AuthService.is_authenticated():
		return {
			"success": false,
			"error": "Not authenticated.",
		}
	if battle_id.strip_edges() == "":
		return {
			"success": false,
			"error": "Missing battle id.",
		}

	var base_url: String = await GatewayApiConfig.get_base_url()
	var response: Dictionary = await _request_json(
		base_url + TRAINER_BATTLE_REWARD_ENDPOINT,
		HTTPClient.METHOD_POST,
		GatewayApiConfig.get_json_headers(),
		JSON.stringify({
			"battleId": battle_id,
		})
	)
	return _reward_claim_result_from_response(response)


func _sync_casino_owner() -> void:
	var account_key := str(AuthService.current_user.get("id", AuthService.current_user.get("username", "")))
	if account_key != _casino_pending_owner:
		casino_pending_purchase.clear()
		_casino_pending_owner = account_key

func load_casino_tokens() -> Dictionary:
	if not AuthService.is_authenticated():
		return {"success": false, "error": "Not authenticated."}
	_sync_casino_owner()
	var account_key := _casino_pending_owner
	var base_url: String = await GatewayApiConfig.get_base_url()
	var response := await _request_json(base_url + "/game/casino/tokens", HTTPClient.METHOD_GET, GatewayApiConfig.get_accept_headers(), "")
	_sync_casino_owner()
	if account_key != _casino_pending_owner:
		return {"success": false, "error": "Account changed."}
	if not bool(response.get("success", false)):
		return response
	var body: Dictionary = _dictionary_from_value(response.get("body", {}))
	if not body.get("offers") is Array or not body.get("wallet") is Dictionary or int(body.get("unitPrice", 0)) <= 0:
		return {"success": false, "error": "Invalid token counter response."}
	var result := {"success": true, "wallet": body.wallet, "offers": body.offers, "unitPrice": body.unitPrice}
	apply_wallet_result(result)
	return result

func purchase_casino_tokens(amount: int) -> Dictionary:
	if not AuthService.is_authenticated():
		return {"success": false, "error": "Not authenticated."}
	_sync_casino_owner()
	if _casino_purchase_in_flight:
		return {"success": false, "error": "A token purchase is already in progress."}
	if not amount in [10, 50, 100, 500]:
		return {"success": false, "error": "Invalid token bundle."}
	if not casino_pending_purchase.is_empty() and int(casino_pending_purchase.tokenAmount) != amount:
		return {"success": false, "retryRequired": true}
	if casino_pending_purchase.is_empty():
		var hex := Crypto.new().generate_random_bytes(16).hex_encode()
		var request_id := "%s-%s-%s-%s-%s" % [hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4), hex.substr(16, 4), hex.substr(20, 12)]
		casino_pending_purchase = {"tokenAmount": amount, "requestId": request_id}
	_casino_purchase_in_flight = true
	var account_key := _casino_pending_owner
	var base_url: String = await GatewayApiConfig.get_base_url()
	var response := await _request_json(base_url + "/game/casino/tokens/purchase", HTTPClient.METHOD_POST, GatewayApiConfig.get_json_headers(), JSON.stringify(casino_pending_purchase))
	_casino_purchase_in_flight = false
	_sync_casino_owner()
	if account_key != _casino_pending_owner:
		return {"success": false, "error": "Account changed."}
	return _finish_casino_purchase(response)

func _finish_casino_purchase(response: Dictionary) -> Dictionary:
	var body: Dictionary = _dictionary_from_value(response.get("body", {}))
	var receipt: Dictionary = _dictionary_from_value(body.get("purchase", {}))
	var wallet: Dictionary = _dictionary_from_value(body.get("wallet", {}))
	if bool(response.get("success", false)) and not casino_pending_purchase.is_empty() \
			and str(receipt.get("requestId", "")) == str(casino_pending_purchase.requestId) \
			and int(receipt.get("tokenAmount", 0)) == int(casino_pending_purchase.tokenAmount) \
			and wallet.has("money") and wallet.has("casino_tokens"):
		casino_pending_purchase.clear()
		var result := {"success": true, "wallet": wallet, "purchase": receipt}
		apply_wallet_result(result)
		return result
	var detail: Dictionary = _dictionary_from_value(body.get("detail", {}))
	var definitive_codes := ["casino_invalid_bundle", "casino_invalid_request", "casino_activity_blocked",
		"casino_vendor_required", "not_enough_money", "casino_tokens_balance_overflow",
		"casino_request_conflict", "money_reserved_for_trade", "thieving_most_wanted_arrested"]
	if not bool(response.get("success", false)) and str(detail.get("code", "")) in definitive_codes:
		casino_pending_purchase.clear()
		return response
	# Transport errors, 5xx and malformed successful replies may have committed.
	return {"success": false, "retryRequired": true, "error": response.get("error", "")}


func open_casino_machine() -> Dictionary:
	return await _casino_machine_request("open", {})


func spin_casino_machine(session_id: String, sequence: int, stake: int = 0) -> Dictionary:
	var payload := {"sessionId": session_id, "sequence": sequence}
	if stake > 0:
		payload["stake"] = stake
	return await _casino_machine_request("spin", payload)


func close_casino_machine(session_id: String) -> void:
	await _casino_machine_request("close", {"sessionId": session_id})


func _casino_machine_request(action: String, payload: Dictionary) -> Dictionary:
	if not AuthService.is_authenticated():
		return {"success": false, "error": "Not authenticated."}
	_sync_casino_owner()
	var account_key := _casino_pending_owner
	var base_url: String = await GatewayApiConfig.get_base_url()
	_sync_casino_owner()
	if account_key != _casino_pending_owner or not AuthService.is_authenticated():
		return {"success": false, "error": "Account changed."}
	var response := await _request_json(
		base_url + "/game/casino/machine/" + action, HTTPClient.METHOD_POST,
		GatewayApiConfig.get_json_headers(), JSON.stringify(payload)
	)
	_sync_casino_owner()
	if account_key != _casino_pending_owner or not AuthService.is_authenticated():
		return {"success": false, "error": "Account changed."}
	if not bool(response.get("success", false)):
		var status := int(response.get("status", 0))
		var code := str(_dictionary_from_value(_dictionary_from_value(response.get("body")).get("detail")).get("code", ""))
		response["retryRequired"] = action == "spin" and (not response.has("body") or status >= 500 or status == 429)
		response["machineError"] = code
		return response

	var body := _dictionary_from_value(response.get("body"))
	if action == "close":
		return {"success": true}
	var wallet := _dictionary_from_value(body.get("wallet"))
	if not wallet.has("casino_tokens") or not wallet.has("money"):
		return {"success": false, "retryRequired": action == "spin", "error": "Invalid machine response."}
	body["success"] = true
	return body


func apply_wallet_result(result: Dictionary) -> void:
	if not bool(result.get("success", false)):
		return

	var wallet: Dictionary = _dictionary_from_value(result.get("wallet", {}))
	PlayerSave.money = max(int(wallet.get("money", PlayerSave.money)), 0)
	PlayerSave.bank_money = max(int(wallet.get("bank_money", PlayerSave.bank_money)), 0)
	PlayerSave.gems = max(int(wallet.get("gems", PlayerSave.gems)), 0)
	PlayerSave.aetherite = max(int(wallet.get("aetherite", PlayerSave.aetherite)), 0)
	PlayerSave.battle_points = max(int(wallet.get("battle_points", PlayerSave.battle_points)), 0)
	PlayerSave.casino_tokens = max(int(wallet.get("casino_tokens", PlayerSave.casino_tokens)), 0)
	var party: Array = _array_from_value(result.get("party", []))
	if not party.is_empty():
		PlayerSave.replace_party_from_state(party)
	var badges: Dictionary = _dictionary_from_value(result.get("badges", {}))
	if not badges.is_empty():
		PlayerSave.apply_gym_badge_state(badges)
	var level_cap: Dictionary = _dictionary_from_value(result.get("pokemonLevelCap", {}))
	if not level_cap.is_empty():
		GameState.apply_pokemon_level_cap_state(level_cap)


func _wallet_result_from_response(response: Dictionary) -> Dictionary:
	if not bool(response.get("success", false)):
		return response

	var body: Dictionary = _dictionary_from_value(response.get("body", {}))
	return {
		"success": true,
		"wallet": _dictionary_from_value(body.get("wallet", {})),
	}


func _reward_claim_result_from_response(response: Dictionary) -> Dictionary:
	if not bool(response.get("success", false)):
		return response

	var body: Dictionary = _dictionary_from_value(response.get("body", {}))
	var party: Dictionary = _dictionary_from_value(body.get("party", {}))
	return {
		"success": true,
		"wallet": _dictionary_from_value(body.get("wallet", {})),
		"reward": _dictionary_from_value(body.get("reward", {})),
		"inventory": _dictionary_from_value(body.get("inventory", {})),
		"party": _array_from_value(party.get("party", [])),
		"pokemonLevelCap": _dictionary_from_value(party.get("pokemonLevelCap", {})),
		"badges": _dictionary_from_value(body.get("badges", {})),
		"gymBadgeAward": _dictionary_from_value(body.get("gymBadgeAward", {})),
		"trainerProgress": _dictionary_from_value(body.get("trainerProgress", {})),
		"storyEffects": _array_from_value(body.get("storyEffects", [])),
	}


func _request_json(url: String, method: HTTPClient.Method, headers: PackedStringArray, body: String) -> Dictionary:
	url = WebRuntime.gameplay_url(url)
	var request := HTTPRequest.new()
	request.timeout = REQUEST_TIMEOUT_SECONDS
	add_child(request)

	var error: Error = request.request(url, headers, method, body)
	if error != OK:
		request.queue_free()
		return {
			"success": false,
			"error": "Could not start request: %s" % error_string(error),
		}

	var result: Array = await request.request_completed
	request.queue_free()

	var request_result: int = int(result[0])
	var response_code: int = int(result[1])
	var response_body: PackedByteArray = result[3]
	var response_text := response_body.get_string_from_utf8()

	if request_result != HTTPRequest.RESULT_SUCCESS:
		return {
			"success": false,
			"status": response_code,
			"error": _request_result_message(request_result),
			"raw": response_text,
		}

	var parsed_body: Variant = JSON.parse_string(response_text)
	var body_dictionary: Dictionary = {}
	if typeof(parsed_body) == TYPE_DICTIONARY:
		body_dictionary = parsed_body

	if response_code < 200 or response_code >= 300:
		return {
			"success": false,
			"status": response_code,
			"error": _extract_error(body_dictionary, response_code),
			"body": body_dictionary,
			"raw": response_text,
		}

	return {
		"success": true,
		"status": response_code,
		"body": body_dictionary,
	}


func _extract_error(body: Dictionary, response_code: int) -> String:
	return BackendErrorLocalizationService.message({"body": body, "status": response_code})


func _dictionary_from_value(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	var dictionary: Dictionary = value
	return dictionary


func _array_from_value(value: Variant) -> Array:
	if typeof(value) != TYPE_ARRAY:
		return []
	var array: Array = value
	return array


func _request_result_message(result: int) -> String:
	return BackendErrorLocalizationService.transport_message(result)
