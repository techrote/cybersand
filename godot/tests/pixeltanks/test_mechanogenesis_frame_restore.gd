extends SceneTree
## Observe actual scene/physics frames after ordinary file reconstruction.
## No transforms, impulses or clocks are injected by this fixture.
const Runtime = preload("res://scripts/pixeltanks/pixeltanks_runtime.gd")
const MachineryRuntime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Persistence = preload("res://scripts/pixeltanks/pixeltanks_persistence.gd")
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
var checks: int = 0
var failures: Array[String] = []
var evidence: Array[Dictionary] = []
var semantic_ticks: int = 0
var retirements: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)

func _counts(runtime: Variant) -> Dictionary:
	return {"native": int(runtime.world.get_tick_index()), "semantic": int(runtime.tick),
		"rapier": int(runtime.bridge.manual_step_count())}

func _advance(runtime: Variant, count: int, input: Dictionary) -> bool:
	var before: Dictionary = _counts(runtime)
	for _index: int in range(count):
		var seen: Dictionary = runtime.step(input, true)
		if bool(seen.get("failed", false)):
			check(false, "actual semantic step failed: " + str(seen.get("last_error", "")))
			return false
	var after: Dictionary = _counts(runtime)
	for owner: String in ["native", "semantic", "rapier"]:
		check(int(after[owner]) - int(before[owner]) == count, "actual " + owner + " progress matches requested turns")
	semantic_ticks += int(after.semantic) - int(before.semantic)
	return not runtime.failed

func _bodies(runtime: Variant) -> Dictionary:
	var result: Dictionary = {}
	for member: Dictionary in runtime.fleet:
		var vehicle_parts: Array = member.vehicle.bodies()
		for index: int in range(vehicle_parts.size()): result["%d/vehicle/%d" % [member.id, index]] = vehicle_parts[index]
		var equipment_parts: Array = member.equipment.bodies()
		for index: int in range(equipment_parts.size()): result["%d/equipment/%d" % [member.id, index]] = equipment_parts[index]
	var objects: Array = runtime.objects.bodies()
	for index: int in range(objects.size()): result["object/%d" % index] = objects[index]
	return result

func _snapshot(runtime: Variant) -> Dictionary:
	var result: Dictionary = {}
	var bodies: Dictionary = _bodies(runtime)
	for key: String in bodies:
		var body: RigidBody2D = bodies[key]
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		result[key] = {"position": pose.origin, "angle": pose.get_rotation(),
			"velocity": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
			"omega": float(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)),
			"sleeping": bool(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING)),
			"scene_position": body.global_position, "scene_angle": body.global_transform.get_rotation(),
			"mass": body.mass, "instance_id": body.get_instance_id()}
	return result

func _same_semantics(expected: Dictionary, observed: Dictionary, label: String, include_sleep: bool) -> void:
	check(expected.keys() == observed.keys(), label + ": all mechanical parts retained")
	if expected.keys() != observed.keys(): return
	for key: String in expected:
		var a: Dictionary = expected[key]
		var b: Dictionary = observed[key]
		check(Vector2(a.position).distance_to(Vector2(b.position)) < 0.002, label + ": backend position " + key)
		check(absf(angle_difference(float(a.angle), float(b.angle))) < 0.0001, label + ": backend orientation " + key)
		check(Vector2(a.velocity).distance_to(Vector2(b.velocity)) < 0.002, label + ": linear motion " + key)
		check(absf(float(a.omega) - float(b.omega)) < 0.0001, label + ": angular motion " + key)
		check(is_equal_approx(float(a.mass), float(b.mass)), label + ": physical mass " + key)
		check(Vector2(b.scene_position).distance_to(Vector2(b.position)) < 0.002, label + ": scene/backend position agree " + key)
		check(absf(angle_difference(float(b.scene_angle), float(b.angle))) < 0.0001, label + ": scene/backend orientation agree " + key)
		if include_sleep: check(bool(a.sleeping) == bool(b.sleeping), label + ": reconstructed sleep state held " + key)

func _roundtrip(runtime: Variant, name: String, expected_cargo: int) -> void:
	runtime.set_paused(true)
	var before: Dictionary = _snapshot(runtime)
	var state: Dictionary = runtime.capture_state()
	check(bool(state.get("ok", false)), name + ": semantic capture admitted")
	if not bool(state.get("ok", false)): return
	var cargo: Dictionary = runtime.world.mechanical_cargo_state()
	var identities: Array = []
	for member: Dictionary in runtime.fleet: identities.append([int(member.id), int(member.get("generation", 1))])
	var path: String = "user://pixeltanks-frame-restore/" + name + ".pxt"
	var saved: Dictionary = Persistence.save(runtime, path)
	check(bool(saved.get("ok", false)), name + ": ordinary save file written")
	var reopened: Dictionary = Persistence.restore(runtime, path) if bool(saved.get("ok", false)) else {}
	check(bool(reopened.get("ok", false)), name + ": ordinary save file reopened " + str(reopened.get("reason", "")))
	if not bool(reopened.get("ok", false)): return
	var immediate: Dictionary = _snapshot(runtime)
	var counts: Dictionary = _counts(runtime)
	check(int(counts.native) == int(state.tick) and int(counts.semantic) == int(state.tick) and int(counts.rapier) == 0,
		name + ": reconstruction preserves saved clocks and performs no hidden Rapier step")
	_same_semantics(before, immediate, name + " immediate", false)
	for key: String in before:
		check(not is_instance_id_valid(int(before[key].instance_id)), name + ": previous body retired " + key)
	var frames: Array[Dictionary] = []
	for phase: String in ["process_frame", "physics_frame", "following_process_frame"]:
		if phase == "physics_frame": await physics_frame
		else: await process_frame
		var observed: Dictionary = _snapshot(runtime)
		_same_semantics(immediate, observed, name + " " + phase, true)
		check(_counts(runtime) == counts, name + ": no coupled clock advanced during " + phase)
		check(runtime.world.mechanical_cargo_state() == cargo, name + ": exact native cargo unchanged during " + phase)
		check(runtime.world.mechanical_terramechanics_save() == state.terramechanics, name + ": exact soil companion unchanged during " + phase)
		frames.append({"phase": phase, "bodies": observed, "counts": _counts(runtime)})
	var after_identity: Array = []
	for member: Dictionary in runtime.fleet: after_identity.append([int(member.id), int(member.get("generation", 1))])
	check(identities == after_identity, name + ": assembly identities and generations retained")
	check(runtime._cargo_consistent(), name + ": actual equipment agrees with native custody")
	var held: int = 0
	for bank: Dictionary in runtime.world.mechanical_cargo_state().get("buckets", []): held += int(bank.get("remaining", 0))
	check(held == expected_cargo, name + ": exact captured cargo quantity retained")
	var frame_bodies: Dictionary = _snapshot(runtime)
	check(_advance(runtime, 1, {"brake": true}), name + ": resumed actual semantic progress")
	var resumed: Dictionary = _snapshot(runtime)
	for key: String in frame_bodies:
		check(Vector2(frame_bodies[key].position).distance_to(Vector2(resumed[key].position)) < 12.0,
			name + ": first resumed step remains near reconstructed part " + key)
	evidence.append({"case": name, "saved_tick": state.tick, "cargo_cells": held, "identities": identities,
		"before": before, "immediate": immediate, "frames": frames, "resumed": resumed,
		"save": saved, "physical_turns_during_frame_observation": 0,
		"sleep_semantics": "Saved format does not preserve solver sleeping flags; reconstructed flags must remain stable across observer frames."})

func _descendant_ids(owner: Node) -> Array[int]:
	var result: Array[int] = [owner.get_instance_id()]
	for child: Node in owner.get_children(): result.append_array(_descendant_ids(child))
	return result

func _retire(runtime: Variant) -> void:
	var parts: Dictionary = _snapshot(runtime)
	var nodes: Array[int] = _descendant_ids(runtime)
	# Identity observations retain no strong reference to a resource being
	# retired. Bodies alone do not witness the native and Rapier space owners.
	var owners: Dictionary = {"native_world":runtime.world.get_instance_id(),
		"terrain":runtime.terrain.get_instance_id(), "bridge":runtime.bridge.get_instance_id(),
		"physics_world":runtime.viewport.world_2d.get_instance_id()}
	runtime.close()
	runtime.free()
	for key: String in parts: check(not is_instance_id_valid(int(parts[key].instance_id)), "final reconstructed body retired " + key)
	for id: int in nodes: check(not is_instance_id_valid(id), "final reconstructed scene owner retired " + str(id))
	for key: String in owners: check(not is_instance_id_valid(int(owners[key])), "final reconstructed resource owner retired " + key)
	# Exercise pending server/tree callbacks after every owner has gone. This
	# is an actual lifecycle boundary, with no runtime left to advance. Do not
	# replace it with a sleep or interpret the report marker as a process pass.
	await physics_frame
	await process_frame
	for id: int in nodes: check(not is_instance_id_valid(id), "retired scene remains absent after real frame " + str(id))
	for key: String in owners: check(not is_instance_id_valid(int(owners[key])), "retired resource remains absent after real frame " + key)
	var active_objects: int = PhysicsServer2D.get_process_info(PhysicsServer2D.INFO_ACTIVE_OBJECTS)
	check(active_objects == 0, "no active Rapier objects remain after retirement boundary")
	retirements.append({"scene_owners":nodes.size(), "resource_owners":owners.keys(),
		"active_objects_after_boundary":active_objects, "physical_turns_after_retirement":0,
		"boundary":"physics_frame then process_frame after immediate owner invalidation"})

func _fleet_case() -> void:
	var runtime: Variant = Runtime.new()
	root.add_child(runtime)
	var definition: Dictionary = Definitions.entry("scout", "raycast_virtual")
	definition["initial_ballast_mass"] = 2.0
	check(runtime.configure({"vehicle": "scout", "architecture": "raycast_virtual", "definition": definition,
		"environment": "suspension", "extent": Vector2i(1024, 512), "workers": 1}), "moving fleet configures")
	if not runtime.active(): runtime.free(); return
	var peer: Dictionary = Definitions.entry("centipede", "raycast_virtual")
	peer["initial_ballast_mass"] = 1.5
	check(runtime.spawn_vehicle(peer, Vector2(700, 220)), "distant articulated assembly is physically admitted")
	check(runtime.spawn_object("crate", Vector2(880, 240)), "independent crate admitted")
	check(runtime.select_vehicle(0), "moving primary selected")
	await process_frame
	if _advance(runtime, 180, {"brake": true}) and _advance(runtime, 300, {"drive": 0.65}):
		var observed: Dictionary = runtime.observation()
		check(Vector2(observed.position).x > 180.0, "primary reaches a physical pose far from constructor depot")
		check(Vector2(observed.velocity).length() > 0.1, "nonzero actual motion exists at capture")
		check(runtime.fleet.size() == 2 and runtime.objects.count() == 1, "fleet and independent object survive operation")
		await _roundtrip(runtime, "moving_fleet", 0)
	await _retire(runtime)
	await process_frame

func _cargo_case() -> void:
	var runtime: Variant = MachineryRuntime.new()
	root.add_child(runtime)
	check(runtime.configure({"vehicle": "excavator", "architecture": "raycast_virtual",
		"environment": "mechanogenesis", "extent": Vector2i(512, 512), "workers": 1}), "actual powered excavator configures")
	if not runtime.active(): runtime.free(); return
	await process_frame
	var healthy: bool = _advance(runtime, 120, {"brake": true}) and _advance(runtime, 90, {"drive": 0.65})
	if healthy: healthy = _advance(runtime, 1, {"brake": true, "outriggers": true}) and _advance(runtime, 119, {"brake": true})
	if healthy:
		check(bool(runtime.equipment.refresh_observation().get("outriggers_deployed", false)), "real physical supports deployed")
		var bucket: RigidBody2D = runtime.equipment.bodies()[runtime.equipment._bucket_index]
		var mouth: Vector2 = Equipment._pose(bucket) * Vector2(3.0, 5.0)
		check(runtime.paint(Vector2i(mouth + Vector2(0, 2)), 2, 6), "actual native cutting bank authored")
		healthy = _advance(runtime, 60, {"tool": true, "brake": true})
	var held: int = 0
	for bank: Dictionary in runtime.world.mechanical_cargo_state().get("buckets", []): held += int(bank.get("remaining", 0))
	check(healthy and held > 0, "powered bucket captures actual native matter before file continuation")
	check(runtime._cargo_consistent(), "native and articulated bucket custody agree before save")
	if healthy and held > 0: await _roundtrip(runtime, "loaded_excavator", held)
	await _retire(runtime)
	await process_frame

func _run() -> void:
	var initial_children: int = root.get_child_count()
	await _fleet_case()
	await _cargo_case()
	check(evidence.size() == 2, "both asynchronous continuation specimens completed")
	check(root.get_child_count() == initial_children, "all runtime scene owners retire")
	var sources: Dictionary = {}
	for path: String in ["scripts/pixeltanks/pixeltanks_runtime.gd", "scripts/pixeltanks/pixeltanks_vehicle.gd",
		"scripts/pixeltanks/pixeltanks_articulated_vehicle.gd", "scripts/pixeltanks/pixeltanks_persistence.gd",
		"scripts/pixeltanks/pixeltanks_objects.gd", "scripts/machinery_lab/machinery_runtime.gd",
		"scripts/machinery_lab/equipment.gd", "addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
		"addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
		"addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
		"addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"]:
		if FileAccess.file_exists("res://" + path): sources[path] = FileAccess.get_sha256("res://" + path)
	var report: Dictionary = {"schema_version": 1, "specimen": "mechanogenesis_frame_restore", "checks": checks,
		"failures": failures, "semantic_steps": semantic_ticks, "observations": evidence, "retirements": retirements,
		"godot": Engine.get_version_info(), "source_files_sha256": sources,
		"fixture_sha256": FileAccess.get_sha256(get_script().resource_path),
		"source_sha": OS.get_environment("MECHANOGENESIS_SOURCE_SHA"), "physical_owner_acceptance": false,
		"scope": "Actual ordinary file reconstruction followed by scene and physics frame boundaries; semantic state, not opaque solver caches."}
	var output: String = OS.get_environment("CYBERSAND_MECHANOGENESIS_FRAME_RESTORE_REPORT")
	if not output.is_empty():
		var file: FileAccess = FileAccess.open(output, FileAccess.WRITE)
		check(file != null, "frame restoration receipt opens")
		if file != null:
			report.checks = checks
			file.store_string(JSON.stringify(report, "\t") + "\n")
			file.close()
	print("MECHANOGENESIS_FRAME_RESTORE " + JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
