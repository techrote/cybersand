extends "res://qualification/phase_original_owned.gd"
# Diagnostic subclass only. Staging preserves the exact original owner file at
# the path above. No production script or historical workload is modified.
const PHASE_NAMES: Array[String] = ["membership", "admission_inclusive", "command_admission",
	"completed_dynamic_reads", "publication", "native_pack", "native_apply", "observe_inclusive",
	"observation_materialization", "active_pose_batch"]
var phase_usec := PackedInt64Array()
var phase_calls := PackedInt64Array()

func phase_reset() -> void:
	phase_usec.resize(PHASE_NAMES.size())
	phase_calls.resize(PHASE_NAMES.size())
	phase_usec.fill(0)
	phase_calls.fill(0)

func phase_record(slot: int, started: int) -> void:
	var elapsed: int = Time.get_ticks_usec() - started
	if phase_usec.is_empty(): phase_reset()
	phase_usec[slot] += elapsed
	phase_calls[slot] += 1

func phase_snapshot() -> Dictionary:
	return {"names": PHASE_NAMES.duplicate(), "usec": Array(phase_usec), "calls": Array(phase_calls)}

func _live_members() -> bool:
	var started: int = Time.get_ticks_usec()
	var result: bool = super._live_members()
	phase_record(0, started)
	return result

func can_advance() -> Dictionary:
	var started: int = Time.get_ticks_usec()
	var result: Dictionary = super.can_advance()
	phase_record(1, started)
	return result

func submit_commands(envelope: Dictionary) -> Dictionary:
	var started: int = Time.get_ticks_usec()
	var result: Dictionary = super.submit_commands(envelope)
	phase_record(2, started)
	return result

func refresh_dynamic_states() -> void:
	var started: int = Time.get_ticks_usec()
	super.refresh_dynamic_states()
	phase_record(3, started)

func _publish() -> void:
	var started: int = Time.get_ticks_usec()
	super._publish()
	phase_record(4, started)

func pack_body_states() -> PackedFloat32Array:
	var started: int = Time.get_ticks_usec()
	var result: PackedFloat32Array = super.pack_body_states()
	phase_record(5, started)
	return result

func apply_cellular_results(snapshot_serial: int, results: PackedFloat32Array) -> int:
	var started: int = Time.get_ticks_usec()
	var result: int = super.apply_cellular_results(snapshot_serial, results)
	phase_record(6, started)
	return result

func observe() -> Dictionary:
	var started: int = Time.get_ticks_usec()
	var result: Dictionary = super.observe()
	phase_record(7, started)
	return result

func _materialize_publication() -> void:
	var started: int = Time.get_ticks_usec()
	super._materialize_publication()
	phase_record(8, started)
