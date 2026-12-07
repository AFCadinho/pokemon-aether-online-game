extends SceneTree

const STORE_SCENE := preload("res://scenes/interface/donator_store_popup.tscn")
const IconResolver := preload("res://scripts/services/item_icon_resolver.gd")
var failed := false

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var host := Control.new()
	host.size = Vector2(1280, 800)
	root.add_child(host)
	var store := STORE_SCENE.instantiate() as DonatorStorePopup
	host.add_child(store)
	store.show()
	await process_frame
	var purchases: Array[Dictionary] = []
	store.purchase_requested.connect(func(item_id: String, _colors: Dictionary, currency: String) -> void:
		purchases.append({"item_id": item_id, "currency": currency})
	)
	var trainer_service := {"itemId": "gender-chance-ticket", "voucherEligible": true,
		"costs": [{"currency": "gems", "amount": 100}]}
	var battle_script: Script = load("res://scripts/battle/battle.gd")
	_check(battle_script != null and battle_script.can_instantiate(), "Battle controller compiles with project autoloads")
	if battle_script != null and battle_script.can_instantiate():
		var battle: Node = battle_script.new()
		var save := root.get_node("PlayerSave")
		var old_party: Array[Pokemon] = save.party
		var holder := Pokemon.new("Pikachu", 5, "aether-band")
		var band_party: Array[Pokemon] = [holder]
		save.party = band_party
		_check(bool(battle.call("_party_holds_aether_band")), "Band holder waits for final PP save")
		holder.item = ""
		_check(not bool(battle.call("_party_holds_aether_band")), "Ordinary party retains existing battle exit")
		save.party = old_party
		battle.free()
	for item_id in ["aether-band", "aether-power-band"]:
		var item: Dictionary = store.call("_catalog_item", item_id)
		_check(item.get("price") == 1000, "Band preview uses 1000 Gems")
		_check(item.get("categories") == ["held-items"], "Band is in Training Items")
		var icon: Texture2D = IconResolver.load_icon(item_id)
		_check(icon != null and icon.resource_path.ends_with(item_id.to_upper().replace("-", "") + ".png"), "Band resolves its own Bag and held-item icon")
		var offer := {"itemId": item_id, "accountUnique": true, "accountBound": true, "owned": false,
			"voucherEligible": true, "costs": [{"currency": "gems", "amount": 1000}]}
		# Older catalogs advertised credit for the Bands.
		store.apply_store_state({"gems": 2000, "gift_voucher_balance": 2000}, {"items": [offer, trainer_service]})
		store.call("_select_category", "held-items")
		store.call("_select_product", trainer_service.itemId)
		_check(store.payment_select.is_visible_in_tree() and not store.payment_select.is_item_disabled(1),
			"Credit remains visible for the Gender Change Ticket")
		store.payment_select.select(1)
		store.call("_refresh_purchase_state")
		_check(store.call("_payment_currency") == "gift_voucher", "Trainer services can select credit")
		store.call("_select_product", item_id)
		_check(not store.purchase_button.disabled, "First purchase is available")
		_check(not store.payment_select.is_visible_in_tree(), "Band hides payment selection even with stale catalog data")
		_check(store.call("_payment_currency") == "gems", "Switching from trainer services resets payment to Gems")
		_check(store.gem_payment_label.is_visible_in_tree(), "Band shows the Gem payment label")
		_check(store.voucher_notice_label.is_visible_in_tree(), "Band keeps its binding notice visible")
		for locale in ["en", "nl", "pt_BR", "zh_CN"]:
			root.get_node("LocalizationManager").set_locale(locale)
			var expected := str(root.get_node("LocalizationManager").text("ui.store.payment.untradable"))
			_check(store.voucher_notice_label.text == expected, "Gem purchase shows untradeable notice in " + locale)
			_check(str(store.call("_item_description", item)).length() > 20, "Band description exists in " + locale)
		store.apply_store_state({"gems": 999, "gift_voucher_balance": 2000}, {"items": [offer]})
		_check(store.purchase_button.disabled, "Credit cannot cover an insufficient Gem balance")
		store.apply_store_state({"gems": 1000, "gift_voucher_balance": 0}, {"items": [offer]})
		_check(not store.purchase_button.disabled, "1000 Gems can buy a Band with no credit")
		store.call("_on_purchase_pressed")
		_check(not purchases.is_empty() and purchases.pop_back() == {"item_id": item_id, "currency": "gems"},
			"Band checkout submits a Gem purchase")
		store.show_purchase_success(str(item.get("name")), "gems")
		_check(store.purchase_button.disabled, "Purchase success immediately prevents rebuying")
		offer["owned"] = true
		store.apply_store_state({"gems": 2000, "gift_voucher_balance": 2000}, {"items": [offer]})
		_check(store.purchase_button.disabled, "Purchased or equipped Band cannot be bought again with Gems")
	host.queue_free()
	await process_frame
	quit(1 if failed else 0)

func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failed = true
		push_error("FAIL: " + message)
