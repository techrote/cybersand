extends SceneTree

const Coupling = preload("res://scripts/rigid_body_coupling.gd")
var checks: int = 0
var failures: Array[String] = []
var trajectory: Array = []
var output_path: String = ""

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="): output_path = argument.substr(9)
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("NATIVE_BODY_ROSTER_BOUNDS: " + label)

func input(ids: Array, serial: int) -> PackedFloat32Array:
	var states := PackedFloat32Array()
	for index: int in range(ids.size()):
		var center := Vector2(32 + (index % 2) * 48, 64)
		Coupling.append_input(states, int(ids[index]), center, 0.0, Vector2(8,6),
			Vector2.ZERO, 0.0, 2.0, serial)
	return states

func admit(world: Object, ids: Array, serial: int, resolve: bool = false) -> void:
	world.prepare_rigid_body_coupling(input(ids, serial), resolve)
	var values: PackedFloat32Array = world.rigid_body_results()
	var expected: Array = ids.duplicate()
	expected.sort()
	check(values.size() == expected.size() * Coupling.RESULT_STRIDE, "one response per current sparse identity")
	if values.size() != expected.size() * Coupling.RESULT_STRIDE: return
	for index: int in range(expected.size()):
		check(int(values[index * Coupling.RESULT_STRIDE]) == expected[index], "result identity and ascending order")
		check(int(values[index * Coupling.RESULT_STRIDE + Coupling.RESULT_SAMPLE_SERIAL]) == serial,
			"only current sample identity remains")
	for index: int in range(2):
		check(world.rigid_body_id_at(32 + index * 48,64) == (int(ids[index]) if index < ids.size() else 0),
			"departed mask retires before replacement")
	check(not world.has_failed(), "native World remains healthy")
	trajectory.append({"serial":serial,"ids":ids.duplicate(),"results":Array(values),
		"hash":world.get_physical_state_hash(),"contacts":world.get_rigid_body_contacts_last_tick(),
		"displaced":world.get_rigid_body_displaced_last_tick(),"unresolved":world.get_rigid_body_unresolved_last_tick()})

func run() -> void:
	check(ClassDB.class_exists(&"CyberNativeCellWorld"), "actual native extension")
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(world.diagnostic_reset({"workers":1,"extent":Vector2i(128,128),"displacement":0.0,
		"boundary":0.19,"contact":0.0,"cap":3.0}), "bounded native fixture")
	var sequence: Array = [[4096], [1], [4095,2], [], [2], [4096,1], [64,2], [], [4096]]
	var serial: int = 0
	for repeat: int in range(4):
		for ids: Array in sequence:
			serial += 1
			admit(world, ids, serial)
			check(world.simulation_tick(), "meaningful continued native step")
	# An occupied highest ID must produce a real Water reaction, then lose all
	# observation and mask state when the following roster is empty.
	check(world.diagnostic_fill_rect(Vector2i(36,64), Vector2i.ONE, 3, 7), "Water contact authored")
	serial += 1
	admit(world, [4096], serial, true)
	var reaction: PackedFloat32Array = world.rigid_body_results()
	check(reaction.size() == 9 and Vector2(reaction[1],reaction[2]).length() > 0.000001,
		"highest supported identity exerts an actual native reaction")
	serial += 1
	admit(world, [], serial)
	check(world.get_rigid_body_contacts_last_tick() == 0 and world.get_rigid_body_displaced_last_tick() == 0
		and world.get_rigid_body_unresolved_last_tick() == 0, "retired high-ID observations are cleared")
	# Invalid records still follow the existing per-record refusal contract.
	world.prepare_rigid_body_coupling(input([4097],serial + 1),false)
	check(world.rigid_body_results().is_empty() and world.rigid_body_id_at(32,64) == 0,
		"out-of-bound identity cannot resurrect a retired row")
	var duplicate := input([4096,4096],serial + 2)
	world.prepare_rigid_body_coupling(duplicate,false)
	check(world.rigid_body_results().size() == 9 and world.rigid_body_id_at(80,64) == 0,
		"duplicate high identity retains first valid record only")
	var malformed := input([4096,1],serial + 3)
	malformed[Coupling.INPUT_MASS] = NAN
	world.prepare_rigid_body_coupling(malformed,false)
	var admitted: PackedFloat32Array = world.rigid_body_results()
	check(admitted.size() == 9 and int(admitted[0]) == 1 and world.rigid_body_id_at(32,64) == 0,
		"invalid high record cannot contaminate a later low record")
	# Full capacity followed by a small roster exercises the old/new bound union.
	var capacity := PackedFloat32Array()
	for id: int in range(1,4097):
		Coupling.append_input(capacity,id,Vector2(1 + ((id - 1) % 64) * 2,1 + ((id - 1) / 64) * 2),
			0.0,Vector2.ONE,Vector2.ZERO,0.0,1.0,serial + 4)
	world.prepare_rigid_body_coupling(capacity,false)
	check(world.rigid_body_results().size() == 4096 * Coupling.RESULT_STRIDE,
		"all4096 supported IDs remain admitted")
	check(world.rigid_body_id_at(127,127) == 4096, "last full-capacity occupancy exists")
	serial += 5
	admit(world,[1],serial)
	check(world.rigid_body_id_at(127,127) == 0, "full-capacity tail retires on small replacement")
	# Retirement must also erase the previous pose used by swept occupancy. A
	# reintroduced ID has no path from its retired location; the identical live
	# owner control must still reconcile matter along that real moving path.
	for retire_history: bool in [true,false]:
		check(world.diagnostic_reset({"workers":1,"extent":Vector2i(128,128)}), "swept-history fixture reset")
		var before := PackedFloat32Array()
		Coupling.append_input(before,4096,Vector2(32,64),0.0,Vector2(8,6),Vector2.ZERO,0.0,2.0,1)
		world.prepare_rigid_body_coupling(before,false)
		if retire_history: world.prepare_rigid_body_coupling(PackedFloat32Array(),false)
		check(world.diagnostic_fill_rect(Vector2i(44,64),Vector2i.ONE,2,1), "swept-path Sand authored")
		var after := PackedFloat32Array()
		Coupling.append_input(after,4096,Vector2(56,64),0.0,Vector2(8,6),Vector2.ZERO,0.0,2.0,2)
		world.prepare_rigid_body_coupling(after,true)
		if retire_history:
			check(world.stored_material_at(44,64) == 2 and world.get_rigid_body_displaced_last_tick() == 0,
				"reintroduced identity cannot sweep from a retired old pose")
		else:
			check(world.stored_material_at(44,64) != 2 and world.get_rigid_body_displaced_last_tick() > 0,
				"live-history control retains actual swept matter interaction")
		trajectory.append({"retired_history":retire_history,"hash":world.get_physical_state_hash(),
			"results":Array(world.rigid_body_results()),"displaced":world.get_rigid_body_displaced_last_tick()})
	check(world.diagnostic_reset({"workers":4,"extent":Vector2i(128,128)}), "World replacement with new worker count")
	check(world.rigid_body_results().is_empty() and world.rigid_body_id_at(32,64) == 0,
		"World replacement clears body bounds and masks")
	admit(world,[4096,2],1)
	check(world.simulation_tick(), "replacement resumes actual native work")
	admit(world,[],2)
	var report := {"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"trajectory":trajectory,"scope":"sparse maximum IDs, shrinking/empty rosters, material reactions, capacity and World replacement"}
	if not output_path.is_empty():
		var file := FileAccess.open(output_path,FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(report))
	print("NATIVE_BODY_ROSTER_BOUNDS ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
