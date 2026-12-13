extends SceneTree

# Actual native World and the existing native cargo/path contract. Grading is
# measured with paused cellular time, then its settling drift is reported.
# Powered arm transport remains the separate inherited actual-Rapier witness.
const Excavation = preload("res://scripts/machinery_lab/excavation.gd")
const Terrain = preload("res://scripts/pixeltanks/pixeltanks_terrain.gd")
const EXTENT := Vector2i(256, 128)
var checks: int = 0
var failures: Array[String] = []
var records: Array[Dictionary] = []
var operation_usec: Array[int] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error(label)


func _fresh() -> Dictionary:
	var world: Object = ClassDB.instantiate("CyberNativeCellWorld")
	if world == null or not world.has_method("mechanical_terrain_command"):
		return {}
	if not world.diagnostic_reset({"extent": EXTENT, "mechanical_world": true,
		"workbench": true, "workers": 1, "wave_flow": false}):
		return {}
	world.set_simulation_window_enabled(false)
	var terrain = Terrain.new()
	terrain.configure(world, EXTENT)
	var observer = Excavation.new()
	if observer.configure(terrain, 0) != OK:
		return {}
	return {"world": world, "terrain": terrain, "observer": observer}


func _execute(fixture: Dictionary, proposals: Array[Dictionary]) -> Array[Dictionary]:
	var receipts: Array[Dictionary] = []
	var started: int = Time.get_ticks_usec()
	for request: Dictionary in proposals:
		receipts.append(fixture.terrain.command(request))
	var observed: bool = fixture.observer.observe_receipts(receipts)
	operation_usec.append(Time.get_ticks_usec() - started)
	_check(observed, "native receipt batch matches exact current cargo")
	return receipts


func _inventory(fixture: Dictionary) -> Dictionary:
	var sample: Dictionary = fixture.terrain.crop(Vector2i.ZERO, EXTENT)
	var cells: PackedByteArray = sample.get("cells", PackedByteArray())
	var totals: Dictionary = {}
	for material: int in cells:
		if material > 0:
			totals[material] = int(totals.get(material, 0)) + 1
	var cargo: Dictionary = fixture.world.mechanical_cargo_state()
	var parcels: PackedInt32Array = cargo.get("parcels", PackedInt32Array())
	for index: int in range(0, parcels.size(), 5):
		var material: int = parcels[index + 1]
		totals[material] = int(totals.get(material, 0)) + 1
	return totals


func _run() -> void:
	var started: int = Time.get_ticks_usec()
	if not ClassDB.class_exists("CyberNativeCellWorld"):
		_check(false, "source-matched native mechanical runtime required")
		_finish(started)
		return
	_cargo_cycle()
	_capacity_and_blocked_dump()
	_grade_case("level", PackedVector2Array([Vector2(70, 72), Vector2(81, 72)]))
	_grade_case("ramp", PackedVector2Array([Vector2(70, 72), Vector2(81, 82)]))
	_grade_case("trench", PackedVector2Array([
		Vector2(70, 70), Vector2(73, 82), Vector2(78, 82), Vector2(81, 70)]))
	_lifetime_and_refusals()
	_finish(started)


func _cargo_cycle() -> void:
	var fixture: Dictionary = _fresh()
	_check(not fixture.is_empty(), "mixed cargo World admitted")
	if fixture.is_empty():
		return
	fixture.world.diagnostic_fill_rect(Vector2i(30, 40), Vector2i(4, 4), 2, 17)
	fixture.world.diagnostic_fill_rect(Vector2i(35, 40), Vector2i(4, 4), 23, 77)
	var initial: Dictionary = _inventory(fixture)
	var requests: Array[Dictionary] = [
		{"kind": "collect", "origin": Vector2i(32, 42), "radius": 3, "max_cells": 32, "bucket_id": 0},
		{"kind": "collect", "origin": Vector2i(37, 42), "radius": 3, "max_cells": 32, "bucket_id": 0}]
	var receipts: Array[Dictionary] = _execute(fixture, requests)
	var manifest: Dictionary = fixture.observer.manifest()
	_check(int(manifest.count) == 32, "both distinct native material banks captured")
	_check(manifest.by_material == {2: 16, 23: 16}, "cargo retains exact per-material quantities")
	_check(manifest.tuples.has("2/0/17/200") and manifest.tuples.has("23/0/77/200"),
		"native state fields remain material-specific")
	_check(_inventory(fixture) == initial, "terrain plus mixed cargo conserves each material")
	var removed_before: int = int(fixture.observer.telemetry().removed)
	_check(not fixture.observer.observe_receipts(receipts), "duplicate native receipts rejected")
	_check(int(fixture.observer.telemetry().removed) == removed_before, "duplicate receipt earns no transfer credit")
	_check(fixture.observer.fault.is_empty(), "duplicate observation does not poison native authority")
	for index: int in range(3):
		_execute(fixture, fixture.observer.propose_dump(Vector2(100, 40)))
	_check(int(fixture.observer.manifest().count) == 0, "every carried tuple deposited into real native terrain")
	_check(_inventory(fixture) == initial, "complete mixed-material cycle has zero loss or generation")
	var audit: Dictionary = fixture.observer.telemetry()
	_check(audit.accounting_verified and int(audit.removed) == int(audit.deposited),
		"removed equals deposited when carried is empty")
	_check(fixture.observer.propose_capture(Vector2(NAN, 1.0)).is_empty(), "nonfinite capture pose refused")
	records.append({"name": "mixed_material_custody", "initial": initial, "audit": audit,
		"scope": "actual native transfer with paused cellular time"})


func _capacity_and_blocked_dump() -> void:
	var fixture: Dictionary = _fresh()
	_check(not fixture.is_empty(), "capacity World admitted")
	if fixture.is_empty():
		return
	fixture.world.diagnostic_fill_rect(Vector2i(20, 20), Vector2i(25, 25), 2, 49)
	fixture.world.diagnostic_fill_rect(Vector2i(60, 20), Vector2i(25, 25), 23, 83)
	var initial: Dictionary = _inventory(fixture)
	for index: int in range(10):
		var x: int = 32 if index < 6 else 72
		_execute(fixture, [{"kind": "collect", "origin": Vector2i(x, 32),
			"radius": 12, "max_cells": 64, "bucket_id": 0}])
	_check(int(fixture.observer.manifest().count) == 512, "native cargo reaches exact finite capacity")
	_check(_inventory(fixture) == initial, "capacity overflow retains uncollected material")
	fixture.world.diagnostic_fill_rect(Vector2i(120, 60), Vector2i(16, 16), 1)
	var full: Dictionary = fixture.observer.manifest()
	var blocked: Array[Dictionary] = _execute(fixture, [{"kind": "release", "origin": Vector2i(128, 68),
		"radius": 4, "max_cells": 64, "bucket_id": 0}])
	_check(int(blocked[0].released) == 0 and int(blocked[0].blocked) > 0, "occupied dump explicitly blocks")
	_check(fixture.observer.manifest().tuples == full.tuples, "blocked dump retains all exact cargo tuples")
	_check(fixture.observer.telemetry().accounting_verified, "capacity and obstruction preserve custody equation")
	records.append({"name": "capacity_and_blocked_dump", "audit": fixture.observer.telemetry()})


func _grade_case(name: String, profile: PackedVector2Array) -> void:
	var fixture: Dictionary = _fresh()
	_check(not fixture.is_empty(), name + ": native grading World admitted")
	if fixture.is_empty():
		return
	for x: int in range(70, 82):
		fixture.world.diagnostic_fill_rect(Vector2i(x, 60), Vector2i(1, 40), 2 if x % 2 == 0 else 23, x)
	fixture.world.diagnostic_fill_rect(Vector2i(1, 100), Vector2i(254, 1), 1)
	fixture.world.diagnostic_fill_rect(Vector2i(1, 0), Vector2i(1, 100), 1)
	fixture.world.diagnostic_fill_rect(Vector2i(254, 0), Vector2i(1, 100), 1)
	_check(fixture.observer.set_grade(profile) == OK, name + ": finite desired profile admitted")
	var initial: Dictionary = _inventory(fixture)
	var region := Rect2i(70, 50, 12, 50)
	var before: Dictionary = fixture.observer.measure_grade(region)
	_check(int(before.cut_cells) > 0, name + ": authored bank requires actual material removal")
	var passes: int = 0
	var command_count: int = 0
	for sweep: int in range(80):
		passes += 1
		for x: int in range(81, 69, -1):
			for y: int in range(82, 53, -6):
				var tip := Vector2(x, y)
				var proposals: Array[Dictionary] = fixture.observer.propose_grade(tip, 1)
				_check(proposals.size() <= Excavation.MAX_PROPOSALS, name + ": grade command count bounded")
				for proposal: Dictionary in proposals:
					_check(Vector2(proposal.origin).distance_to(tip) <= Excavation.CONTACT_RADIUS + 0.0001,
						name + ": no digging outside actual contact footprint")
					_check(proposal.origin.y < ceili(fixture.observer.grade_height(float(proposal.origin.x))),
						name + ": grade command cannot cut below desired profile")
				if not proposals.is_empty():
					command_count += proposals.size()
					_execute(fixture, proposals)
		if int(fixture.observer.measure_grade(region).cut_cells) == 0:
			break
	var after: Dictionary = fixture.observer.measure_grade(region)
	_check(int(after.cut_cells) == 0, name + ": bounded pushes clear every above-grade cell")
	_check(int(after.fill_cells) == 0, name + ": grade operation leaves intended below-grade matter")
	_check(_inventory(fixture) == initial, name + ": grade and berm preserve both material species")
	_check(int(fixture.observer.manifest().count) == 0, name + ": blade operation creates no hidden cargo")
	var berm: PackedByteArray = fixture.terrain.crop(Vector2i(82, 50), Vector2i(24, 50)).cells
	_check(berm.count(2) + berm.count(23) == int(before.cut_cells), name + ": every displaced cell appears in measured berm")
	for tick: int in range(120):
		_check(fixture.world.simulation_tick(), name + ": native settling tick completes")
	_check(_inventory(fixture) == initial, name + ": settled material still conserved")
	var settled: Dictionary = fixture.observer.measure_grade(region)
	records.append({"name": name, "before": before, "after": after, "after_120_native_ticks": settled,
		"passes": passes, "commands": command_count, "audit": fixture.observer.telemetry(),
		"scope": "actual native profile cut and berm; settling drift reported, no rigid soil inference"})


func _lifetime_and_refusals() -> void:
	for iteration: int in range(20):
		var fixture: Dictionary = _fresh()
		_check(not fixture.is_empty(), "fresh native owner lifetime admitted")
		if fixture.is_empty():
			return
		_check(fixture.observer.set_grade(PackedVector2Array([Vector2(10, 40), Vector2(9, 40)])) != OK,
			"reversed profile refused")
		_check(fixture.observer.set_grade(PackedVector2Array([Vector2(10, 40), Vector2(20, 40)])) == OK,
			"valid profile available after refusal")
		_check(not fixture.observer.measure_grade(Rect2i(0, 0, 129, 97)).ok, "oversized survey refused")
		_check(not fixture.observer.measure_grade(Rect2i(70, 40, 10, 10)).ok, "absent profile is unavailable, never a false zero error")
		fixture.world.diagnostic_reset({"extent": EXTENT, "mechanical_world": true,
			"workbench": true, "workers": 1, "wave_flow": false})
		_check(fixture.observer.propose_grade(Vector2(15, 40), 1).is_empty(), "old generation cannot mutate replacement World")
		_check(not fixture.observer.telemetry().active, "old generation is visibly inactive")
		_check(fixture.observer.configure(fixture.terrain, 0) == OK, "new generation requires explicit rebind")
		fixture.world.paint_disc(20, 40, 0, 2)
		var receipt: Dictionary = fixture.terrain.collect(Vector2i(20, 40), 0, 0, 1)
		var wrong: Dictionary = receipt.duplicate(true)
		wrong.remaining = int(wrong.remaining) + 1
		_check(not fixture.observer.observe_receipt(wrong), "false custody receipt refused")
		_check(not fixture.observer.fault.is_empty(), "custody disagreement stops further proposals")
		_check(fixture.observer.propose_dump(Vector2(50, 40)).is_empty(), "faulted observer offers no mutation")
		var actual: Dictionary = fixture.world.mechanical_cargo_state()
		_check(int(actual.buckets[0].remaining) == 1, "rejected observation never erases real carried material")
		_check(fixture.observer.configure(fixture.terrain, 0) == OK, "explicit rebind observes retained native custody")
		var future: Dictionary = {"ok": true, "request_id": int(actual.last_request_id) + 10,
			"bucket_id": 0, "moved": 0, "collected": 0, "released": 0, "remaining": 1}
		_check(not fixture.observer.observe_receipt(future), "future receipt cannot invent a native acknowledgement")
		_check(fixture.observer.telemetry().accounting_difference == null, "unavailable custody audit is not a false zero-loss claim")
	records.append({"name": "world_replacement", "lifetimes": 20,
		"scope": "native owners recreated; no solver handles are serialized"})


func _finish(started: int) -> void:
	operation_usec.sort()
	var count: int = operation_usec.size()
	var timings: Dictionary = {"samples": count, "semantics": "native command plus copied receipt audit; hosted CPU only"}
	if count > 0:
		timings["p50_usec"] = operation_usec[mini(count - 1, int(ceil(count * 0.50)) - 1)]
		timings["p95_usec"] = operation_usec[mini(count - 1, int(ceil(count * 0.95)) - 1)]
		timings["p99_usec"] = operation_usec[mini(count - 1, int(ceil(count * 0.99)) - 1)]
		timings["maximum_usec"] = operation_usec[-1]
	var report: Dictionary = {"suite": "machinery-excavation-v1", "checks": checks,
		"failures": failures, "records": records, "timings": timings,
		"wall_ms": (Time.get_ticks_usec() - started) / 1000.0,
		"godot": Engine.get_version_info().string, "owner_physically_qualified": false}
	var encoded: String = JSON.stringify(report)
	print("MACHINERY_EXCAVATION_RESULT " + encoded)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--machinery-output="):
			var output := FileAccess.open(argument.trim_prefix("--machinery-output="), FileAccess.WRITE)
			if output != null:
				output.store_string(encoded + "\n")
	quit(0 if failures.is_empty() else 1)
