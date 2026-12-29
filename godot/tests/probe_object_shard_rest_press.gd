extends "res://tests/probe_object_shard_shared_wedge_press.gd"

# OBJECTSHARD-SUPPORTED-REST-001: the unchanged paired Rubble Press with the
# supported-rest mode (--supported-rest=0|1) set before the first release, in
# addition to the support-reaction and shared-wedge options of its parents.
var _rest_set: bool = false


func cut_and_release(id: int, compact: bool) -> bool:
	if not _rest_set:
		_rest_set = true
		var mode: int = 0
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--supported-rest="):
				mode = int(arg.get_slice("=", 1))
		print("SUPPORTED_REST_MODE ", workshop._owner.set_supported_rest(mode))
	return await super.cut_and_release(id, compact)


func intervals(count: int, label: String) -> bool:
	var ok: bool = super.intervals(count, label)
	print("SUPPORTED_REST_PRESS ", label, " ", JSON.stringify(workshop._owner.supported_rest_status()))
	return ok
