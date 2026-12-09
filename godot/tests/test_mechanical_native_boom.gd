extends SceneTree

const Specimen = preload("res://scripts/mechanical_consumer_specimen.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("MECHANICAL_NATIVE_BOOM: " + label)
	return value

func _stored_sand(value: RefCounted) -> int:
	var count: int = 0
	for y: int in range(Specimen.EXTENT.y):
		for x: int in range(Specimen.EXTENT.x):
			count += int(value.native.stored_material_at(x, y) == 2)
	return count

func _retire(value: RefCounted) -> void:
	var receipt: Dictionary = value.retire()
	for _frame: int in range(4):
		if receipt.get("complete", false):
			break
		await process_frame
		receipt = value.retire()
	_check(receipt.get("complete", false), "native boom ordinary complete retirement")

func _case(workers: int, with_sand: bool, powered: bool) -> Dictionary:
	var value: RefCounted = Specimen.new()
	var setup: Dictionary = value.initialize(self, "sand_boom", workers, with_sand)
	if not _check(setup.get("ok", false), "actual native boom admission " + str(setup)):
		await _retire(value)
		return {}
	var initial_cells: PackedByteArray = value.native.get_cells()
	var quantity: int = initial_cells.count(2)
	var stone: int = initial_cells.count(1)
	_check(quantity == (3200 if with_sand else 0) and _stored_sand(value) == quantity,
		"initial stored Sand identity and exact quantity")
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	var contacts: int = 0
	var response_turns: int = 0
	var preparation_displaced: int = 0
	var retained_readback_displaced: int = 0
	var unresolved: int = 0
	var maximum_anchor_error: float = 0.0
	var maximum_command_work: float = 0.0
	var maximum_impulse: float = 0.0
	var maximum_torque: float = 0.0
	var preparation_contact_turns: int = 0
	var first_phase_angle: float = 0.0
	var traces: Array[Dictionary] = []
	for step: int in range(600):
		var drive: float = (0.8 if step < 300 else -0.8) if powered else 0.0
		var result: Dictionary = value.turn({"drive": drive})
		if not _check(result.get("ok", false), "actual finite boom turn " + str(result.get("reason", ""))):
			break
		_check(result.mechanical_steps == step + 1 and result.native_tick == step + 1 and result.native_tick_before == step,
			"native and mechanical clocks advance exactly once")
		var snapshot: Dictionary = value.snapshot()
		var pose := Transform2D(snapshot.states[12], Vector2(snapshot.states[10], snapshot.states[11]))
		var anchor_error: float = (pose * Vector2(-32, 0)).distance_to(Vector2(84, 136))
		maximum_anchor_error = maxf(maximum_anchor_error, anchor_error)
		_check(anchor_error < 0.01 and snapshot.states[12] >= -0.66 and snapshot.states[12] <= 0.86,
			"actual passive pin closure and limits under native response")
		_check(Vector2(snapshot.states[0], snapshot.states[1]) == Vector2(84, 136) and snapshot.states[5] == 0.0,
			"fixed external reaction endpoint remains fixed")
		var law: Dictionary = result.plan.law
		maximum_command_work = maxf(maximum_command_work, float(law.absolute_instantaneous_work_bound))
		_check(absf(float(law.impulse)) <= 6000.0 * Specimen.DT + 0.000001
			and float(law.absolute_instantaneous_work_bound) <= 1200.0 * Specimen.DT + 0.000001,
			"finite drive ratings at authenticated completed sample")
		var contact_count: int = 0
		var displaced: int = 0
		for native_row: Dictionary in result.native_contact:
			contact_count += int(native_row.contacts)
			preparation_displaced += int(native_row.displaced)
			displaced += int(native_row.displaced)
			unresolved += int(native_row.unresolved)
		contacts += contact_count
		preparation_contact_turns += int(contact_count > 0)
		retained_readback_displaced += int(result.native_completed_readback.displaced)
		_check(int(result.native_completed_readback.displaced) == displaced,
			"completed native readback retains preparation effects without double booking")
		var reacted: bool = false
		for action: Dictionary in result.native_action.bodies:
			_check(not action.has("refusal"), "native action admitted for current body generation")
			if action.has("refusal"):
				continue
			var impulse: float = Vector2(action.impulse).length()
			var torque: float = absf(float(action.torque))
			maximum_impulse = maxf(maximum_impulse, impulse)
			maximum_torque = maxf(maximum_torque, torque)
			reacted = reacted or impulse > 0.0 or torque > 0.0 or Vector2(action.correction) != Vector2.ZERO
		response_turns += int(reacted)
		var cells: PackedByteArray = value.native.get_cells()
		_check(cells.size() == Specimen.EXTENT.x * Specimen.EXTENT.y and cells.count(2) == quantity and cells.count(1) == stone,
			"exact Sand and fixed terrain quantities through real native continuation")
		digest.update(cells)
		digest.update(snapshot.states.to_byte_array())
		if step == 299:
			first_phase_angle = snapshot.states[12]
		if step % 30 == 0 or step in [299, 599]:
			traces.append({"turn": step + 1, "states": Array(snapshot.states),
				"sand_cells": cells.count(2), "native_contacts": contact_count,
				"prepared_displaced_cumulative": preparation_displaced,
				"retained_readback_displaced_cumulative": retained_readback_displaced,
				"drive_impulse": law.impulse, "sample_work_bound": law.absolute_instantaneous_work_bound})
	_check(_stored_sand(value) == quantity, "final authoritative stored Sand readback")
	_check(not value.capture_state().get("ok", true), "mechanical capture cannot invent native material reconstruction")
	var finish: Dictionary = value.snapshot()
	if with_sand and powered:
		_check(preparation_contact_turns > 100 and response_turns > 100, "actual Sand contact and mechanical response")
		_check(preparation_displaced > 0, "actual native material displacement")
		_check(first_phase_angle > 0.01 and first_phase_angle < 0.4 and finish.states[12] < -0.5,
			"bounded penetration and reverse obstruction release")
	elif not with_sand:
		_check(contacts == 0 and response_turns == 0 and preparation_displaced == 0 and retained_readback_displaced == 0,
			"empty native terrain is a real negative response control")
		_check(first_phase_angle > 0.8 and finish.states[12] < -0.5, "dry boom reaches passive limits")
	else:
		_check(preparation_displaced == 0 and retained_readback_displaced == 0, "neutral drive creates no material displacement")
	var report: Dictionary = {"family": "native_fixed_pivot_boom", "workers": workers,
		"with_sand": with_sand, "powered": powered, "mechanical_steps": finish.step,
		"native_ticks": value.native.get_tick_index(), "sand_cells": quantity, "fixed_terrain_cells": stone,
		"preparation_contact_turns": preparation_contact_turns, "contact_observations": contacts,
		"response_turns": response_turns, "preparation_displaced": preparation_displaced,
		"retained_readback_displaced": retained_readback_displaced, "unresolved_observations": unresolved,
		"displacement_accounting": "preparation events counted once; post-tick retained readback is not an additional transfer",
		"maximum_anchor_error": maximum_anchor_error, "maximum_completed_sample_work_bound": maximum_command_work,
		"maximum_native_impulse": maximum_impulse, "maximum_native_torque": maximum_torque,
		"first_phase_angle": first_phase_angle, "final_angle": finish.states[12],
		"full_material_and_mechanical_trace_sha256": digest.finish().hex_encode(), "checkpoints": traces,
		"scope": "existing native Workbench material displacement; no cargo, calibrated soil energy, general excavation or net energy conservation claim"}
	rows.append(report)
	await _retire(value)
	return report

func _run() -> void:
	var reference: Dictionary = {}
	for workers: int in [1, 2, 4, 6]:
		var result: Dictionary = await _case(workers, true, true)
		if reference.is_empty():
			reference = result
		else:
			_check(result.get("full_material_and_mechanical_trace_sha256") == reference.get("full_material_and_mechanical_trace_sha256"),
				"worker count preserves complete native/material and mechanical trace")
	var dry: Dictionary = await _case(1, false, true)
	await _case(1, true, false)
	_check(float(dry.get("first_phase_angle", 0.0)) - float(reference.get("first_phase_angle", 0.0)) > 0.5,
		"actual native resistance differs from matched dry actuation")
	_check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "all native boom ownership leases retired")
	print("MECHANICAL_NATIVE_BOOM ", JSON.stringify({"ok": failures.is_empty(), "checks": checks,
		"failures": failures, "measurements": rows, "engine": Engine.get_version_info(),
		"physics_server": PhysicsServer2D.get_class(), "scope": "fixed-pivot Sand contact, conservative material displacement and obstruction recovery through actual native/owned turns"}))
	quit(0 if failures.is_empty() else 1)
