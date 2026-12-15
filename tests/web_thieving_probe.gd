extends Node
## Loaded only in the isolated Chromium test. The browser supplies the two
## server responses and checks the published player positions independently.

func _ready() -> void:
	JavaScriptBridge.eval("window.jailProbeReady = true", true)


func _process(_delta: float) -> void:
	if not JavaScriptBridge.eval("window.startJailProbe === true", true):
		return
	set_process(false)
	var service := get_node("/root/ThievingService")
	var result: Dictionary = await service.attempt_pickpocket("test_civilian", true)
	if not result.get("success") or not service.is_arrest_transfer_pending():
		JavaScriptBridge.eval("window.jailProbeError = 'Missing deferred arrest'", true)
		return
	await service.complete_deferred_arrest(result.arrest)
	if service.is_arrest_transfer_pending():
		JavaScriptBridge.eval("window.jailProbeError = 'Arrest still pending'", true)
		return
	# Simulate expiry without waiting for a full sentence.
	await service._release_after_sentence(service.jail_release_generation, 0)
	JavaScriptBridge.eval("window.jailProbeDone = true", true)
