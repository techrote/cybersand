extends RefCounted
# Diagnostic only. One writer per instance: Main, or native owner after start
# and before join. Never pass a World, node, snapshot or callable into storage.
const LIMIT: int = 256
var enabled: bool = OS.get_environment("CYBERSAND_WORKBENCH_READINESS_TRACE") == "1"
var _role: String
var _written: int = 0
var _dropped: int = 0
var _emission_usec: int = 0
var _max_emission_usec: int = 0

func _init(role: String) -> void:
	_role = role

func mark(event: String, values: Dictionary = {}) -> void:
	if not enabled: return
	if _written >= LIMIT:
		_dropped += 1
		return
	var began: int = Time.get_ticks_usec()
	_written += 1
	print("WB_RRC ", JSON.stringify({"role":_role,"trace_id":get_instance_id(),
		"sequence":_written,"event":event,"usec":began,"values":values}))
	var cost: int = Time.get_ticks_usec() - began
	_emission_usec += cost
	_max_emission_usec = maxi(_max_emission_usec, cost)

func finish() -> void:
	if not enabled: return
	print("WB_RRC_SUMMARY ", JSON.stringify({"role":_role,"trace_id":get_instance_id(),
		"records":_written,"dropped":_dropped,"limit":LIMIT,
		"emission_usec":_emission_usec,"max_emission_usec":_max_emission_usec,
		"usec":Time.get_ticks_usec()}))
