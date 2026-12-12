extends "res://scripts/workbench_physics_bridge.gd"

# PixelTanks admits dynamic mass properties under its dedicated mechanical
# native contract. Ordinary property checks stay on the base path. Proxy geometry is
# relative to physical COM while rectangle geometry is authored from body origin.
var _hydro_profiles: Dictionary = {}
var _hydro_receipts: Dictionary = {}

func configure_hydromechanics(body_index: int, profile: Dictionary, authored_probe: Vector2) -> Error:
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or not _initialized or _session != 0 or _serial != 0 or _configuring_instances:
		return ERR_UNCONFIGURED
	if body_index < 0 or body_index >= _body_rids.size() or not authored_probe.is_finite() or absf(authored_probe.x) > 128.0 or absf(authored_probe.y) > 128.0:
		return ERR_INVALID_DATA
	if profile.size() != 3: return ERR_INVALID_DATA
	var bounds: Dictionary = {"density": Vector2(0.002, 0.08), "drag": Vector2(0.0, 4.0), "slam": Vector2(0.0, 4.0)}
	for key: String in bounds:
		var value: Variant = profile.get(key)
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)) or float(value) < bounds[key].x or float(value) > bounds[key].y:
			return ERR_INVALID_DATA
	_hydro_profiles[body_index] = {"profile": profile.duplicate(true), "probe": authored_probe}
	return OK

func _prepare_instance_roster(definitions: Array, rigs: Array, epoch: int) -> Error:
	# Tank profiles are validated after Rapier initialize, before the common
	# roster exists. Configuration's inherited reentrancy guard keeps them
	# immutable during rig callouts. Complete the declaration synchronously,
	# before configure_instances returns and before any native sample exists.
	var profiles: Dictionary = _hydro_profiles.duplicate(true)
	var result: Error = super._prepare_instance_roster(definitions,rigs,epoch)
	if result != OK: return result
	# Successful common admission proves the unchanged body count/generation;
	# these prevalidated indices need no new fallible post-publication checks.
	for slot: int in profiles:
		_members[slot]["hydromechanics"] = profiles[slot].profile.duplicate(true)
		_members[slot]["hydromechanical_probe"] = profiles[slot].probe
	return OK

func pack_sample(drives: Array[bool]) -> Dictionary:
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or not _initialized or _session == 0:
		return {}
	# The cumulative bridge samples authored COM into a detached geometry copy.
	# Retain its admitted roster/geometry; only attach this vehicle's hydro data.
	var sample: Dictionary = super.pack_sample(drives)
	if sample.is_empty(): return sample
	for slot: int in _hydro_profiles:
		var setting: Dictionary = _hydro_profiles[slot]
		var member: Dictionary = sample.bodies[slot]
		member["hydromechanics"] = setting.profile.duplicate(true)
		member["hydromechanical_com_offset"] = member.local_com
		member["hydromechanical_probe"] = Vector2(setting.probe) - Vector2(member.local_com)
	return sample

func preview_sample(drives: Array[bool]) -> Dictionary:
	# A material-tool occupancy preview has no authority to consume a response.
	# Restore the one bounded history slot replaced by the inherited packer and
	# its serial. The final post-tool sample therefore uses the same next serial.
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or not _initialized or _session == 0 or _history.is_empty():
		return {}
	var previous_serial: int = _serial
	var next_serial: int = (previous_serial + 1) % SAMPLE_SERIAL_LIMIT
	var history_slot: int = next_serial % _history.size()
	var previous_history: Dictionary = _history[history_slot]
	var preview: Dictionary = pack_sample(drives)
	_serial = previous_serial
	_history[history_slot] = previous_history
	return preview

func apply_packet(snapshot_serial: int, packet: Dictionary) -> int:
	_hydro_receipts.clear()
	var applied: int = super.apply_packet(snapshot_serial, packet)
	if not bool(last_application.get("accepted", false)): return applied
	for action: Dictionary in last_application.get("bodies", []):
		if action.has("refusal"): continue
		var slot: int = int(action.id) - 1
		if not _hydro_profiles.has(slot): continue
		for row: Dictionary in packet.get("rows", []):
			if int(row.get("id", 0)) != slot + 1 or not row.get("hydromechanics") is Dictionary: continue
			var receipt: Dictionary = row.hydromechanics.duplicate(true)
			receipt["sample"] = int(row.sample)
			receipt["session"] = int(packet.session)
			receipt["accepted"] = true
			_hydro_receipts[slot] = receipt
	return applied

func hydromechanics_receipt(body_index: int = 0) -> Dictionary:
	return Dictionary(_hydro_receipts.get(body_index, {})).duplicate(true)

func shutdown() -> void:
	_hydro_profiles.clear()
	_hydro_receipts.clear()
	super.shutdown()
	_serial = 0
	_last_snapshot = -1
