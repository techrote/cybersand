extends "res://tests/probe_object_shard_support_press.gd"

# OBJECTSHARD-SHARED-WEDGE-001: the unchanged paired Rubble Press with the
# support-reaction sidecar (--support-mode=N) and the shared-wedge candidate
# (--shared-wedge=0|1) set before the first release.
var _wedge_set: bool = false


func cut_and_release(id: int, compact: bool) -> bool:
	if not _wedge_set:
		_wedge_set = true
		var mode: int = 0
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--shared-wedge="):
				mode = int(arg.get_slice("=", 1))
		print("SHARED_WEDGE_MODE ", workshop._world.object_shard_set_shared_wedge(mode))
	return await super.cut_and_release(id, compact)


func intervals(count: int, label: String) -> bool:
	var ok: bool = super.intervals(count, label)
	print("SHARED_WEDGE_PRESS ", label, " ", JSON.stringify(workshop._world.object_shard_shared_wedge_status()))
	return ok
