extends "res://tests/test_object_shard_m5_rubble_press.gd"

# OBJECTSHARD-RECIPROCAL-SUPPORT-001: the unchanged paired Rubble Press with
# the support-reaction sidecar set before the first release.
# User args: the press flags plus --support-mode=0|1|2.
var _support_set: bool = false
var _interval_usec: Array = []


func _support_mode() -> int:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--support-mode="):
			return int(arg.get_slice("=", 1))
	return 0


func cut_and_release(id: int, compact: bool) -> bool:
	if not _support_set:
		_support_set = true
		print("SUPPORT_MODE ", workshop._world.object_shard_set_support_reaction(_support_mode()))
	return await super.cut_and_release(id, compact)


func intervals(count: int, label: String) -> bool:
	var t0: int = Time.get_ticks_usec()
	var ok: bool = super.intervals(count, label)
	var status: Dictionary = workshop._world.object_shard_support_reaction_status(false)
	print("SUPPORT_PRESS ", label, " ok=", ok, " tick=", workshop._world.get_tick_index(), " usec=", Time.get_ticks_usec() - t0,
		" arrests=", workshop._world.object_shard_status().get("contact_arrests_total", -1),
		" hash=", workshop._world.get_physical_state_hash(), " status=", JSON.stringify(status))
	return ok
