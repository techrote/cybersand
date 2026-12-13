extends SceneTree

# Exercise the real prepared native constructor and activation path. Sparse
# coherent owner IDs remain independent of the contiguous occupancy proxy IDs.
const Contract = preload("res://scripts/microscenario_contract.gd")
const DAM := "res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json"
var checks := 0
var failures: Array[String] = []
var records: Array = []
var native: Object
var adapter: Object
var checked: Dictionary

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("PREPARED_ROSTER_FRONTIER: " + label)
	return value

func packet(ids: PackedInt64Array, serial: int, session: int, epoch: int) -> Dictionary:
	var states := PackedFloat64Array()
	var geometry := PackedFloat64Array()
	var initial := PackedFloat32Array()
	var bodies: Array[Dictionary] = []
	for slot: int in ids.size():
		var center := Vector2(50.5 + slot * 24.0,50.5)
		var proxy := slot + 1
		states.append_array(PackedFloat64Array([proxy,center.x,center.y,0,9,9,0,0,0,2,serial,
			27,center.x,center.y,0,1.0/60.0,session]))
		initial.append_array(PackedFloat32Array([ids[slot],center.x,center.y,0,9,9,0,0,0,2,serial]))
		geometry.append_array(PackedFloat64Array([0,0,9,9]))
		bodies.append({"id":ids[slot],"first_proxy":proxy,"count":1,"instance_id":10000+ids[slot],
			"generation":epoch,"budget":20.0,"gravity":0.0,"external_drive":false,"local_com":Vector2.ZERO})
	return {"states":states,"geometry":geometry,"bodies":bodies,"initial":initial,"session":session,"epoch":epoch}

func prepare(value: Dictionary, retained: bool) -> int:
	var options := {"workbench_extent":Vector2i(256,256),"workbench_response":"LA-SELECTIVE",
		"workbench_sample":value,"region":PackedInt32Array([0,0,256,256]),
		"intent":"exploratory","definition_hash":checked.hash,"workbench_worker_threads":1,
		"workbench_retain_cells":retained,"initial_bodies":value.initial}
	return adapter.prepare_liquid_world(native,
		PackedInt32Array() if retained else PackedInt32Array([8,90,80,1,1, 53,55,1,1,3]),
		checked.transport.packed,PackedInt32Array(checked.definition.water_semantics),
		PackedInt32Array() if retained else PackedInt32Array([53,55,1,1,97,11]),
		adapter.default_liquid_policy(),options)

func sample(value: Dictionary) -> bool:
	return native.prepare_workbench_coupling(value.states,value.geometry,value.bodies,value.session,value.epoch,true)

func run() -> void:
	checked = Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	if not check(checked.get("ok",false),"construction fixture contract validates"):
		finish(); return
	native = ClassDB.instantiate(&"CyberNativeCellWorld")
	adapter = ClassDB.instantiate(&"CyberDemoBridge")
	var rosters := [PackedInt64Array([4096]),PackedInt64Array([1]),PackedInt64Array(),
		PackedInt64Array([1,4096]),PackedInt64Array([4096])]
	for cycle: int in rosters.size():
		var ids: PackedInt64Array = rosters[cycle]
		var input := packet(ids,0,100+cycle,cycle+1)
		var old_hash: String = native.get_physical_state_hash()
		var old_tick: int = native.get_tick_index()
		var old_generation: int = native.get_liquid_policy_session_generation()
		if not ids.is_empty():
			var invalid: Dictionary = input.duplicate(true)
			invalid.geometry[-2] = -1
			check(prepare(invalid,cycle>0)==0,"late cold geometry refusal %d"%cycle)
			check(native.get_physical_state_hash()==old_hash and native.get_tick_index()==old_tick
				and native.get_liquid_policy_session_generation()==old_generation,
				"failed cold parse preserves source material/time/owner %d"%cycle)
		var token: int = prepare(input,cycle>0)
		if not check(token>0,"actual cold roster prepares %d: %s"%[cycle,adapter.get_last_error()]):
			finish(); return
		check(native.get_physical_state_hash()==old_hash and native.get_tick_index()==old_tick
			and native.get_liquid_policy_session_generation()==old_generation,
			"successful private preparation preserves source frontier %d"%cycle)
		if not check(adapter.commit_liquid_world(native,token),"prepared sparse roster activates %d"%cycle):
			finish(); return
		check(native.get_tick_index()==0 and native.get_liquid_policy_session_generation()==old_generation+1,
			"cold activation advances generation and resets native clock %d"%cycle)
		var cold: Dictionary = native.workbench_coupling_results()
		check(not cold.valid and cold.active_bodies==ids.size() and cold.active_proxies==ids.size()
			and cold.rows.is_empty(),"cold roster bounds exist before first response %d"%cycle)
		check(native.water_experiment_observation(Vector2i.ZERO,Vector2i(256,256)).water_integer==97,
			"cold replacement retains exact native Water quantity %d"%cycle)
		if not ids.is_empty():
			var before_refusal: String = native.get_physical_state_hash()
			check(not sample(packet(PackedInt64Array(),1,input.session,input.epoch)),
				"cold admitted roster cannot disappear on first publication %d"%cycle)
			var invalid: Dictionary = packet(ids,1,input.session,input.epoch)
			invalid.states[-8] = 0
			check(not sample(invalid),"late live mass refusal preserves cold roster %d"%cycle)
			check(native.get_physical_state_hash()==before_refusal and native.get_tick_index()==0,
				"first-response refusals change no material or native time %d"%cycle)
		var fresh := packet(ids,1,input.session,input.epoch)
		check(sample(fresh),"first same-roster native response admits after refusals %d"%cycle)
		var result: Dictionary = native.workbench_coupling_results()
		check(result.valid and result.active_bodies==ids.size() and result.active_proxies==ids.size()
			and result.rows.size()==ids.size(),"first response has exact live roster %d"%cycle)
		for slot: int in ids.size():
			check(result.rows[slot].id==ids[slot] and result.rows[slot].sample==1,
				"first response retains coherent identity and fresh serial %d/%d"%[cycle,slot])
		if cycle==0:
			check(Vector2(result.rows[0].impulse).length()>0.00002,
				"sparse owner4096 receives actual native Water reaction")
		check(native.simulation_tick() and native.get_tick_index()==1,
			"cold successor continues real native activity %d"%cycle)
		var changed: String = native.get_physical_state_hash()
		check(not adapter.commit_liquid_world(native,token) and native.get_physical_state_hash()==changed,
			"spent activation token cannot reset continued state %d"%cycle)
		records.append({"cycle":cycle,"ids":Array(ids),"cold_active_bodies":cold.active_bodies,
			"rows":result.rows,"physical_hash":changed,"tick":native.get_tick_index(),
			"water_quantity":native.water_experiment_observation(Vector2i.ZERO,Vector2i(256,256)).water_integer})
	check(native.diagnostic_reset({"workbench":true,"extent":Vector2i(256,256),"workers":4}),
		"fresh diagnostic World resets a previously cold-admitted sparse roster")
	check(sample(packet(PackedInt64Array(),1,999,999)),"empty successor roster after reset admits")
	var empty: Dictionary = native.workbench_coupling_results()
	check(empty.valid and empty.rows.is_empty() and empty.active_bodies==0 and empty.active_proxies==0,
		"cold sparse owners and contact bins do not survive reset")
	check(native.simulation_tick() and native.get_tick_index()==1,"empty reset World continues")
	finish()

func finish() -> void:
	print("RAPIER_PREPARED_ROSTER_FRONTIER ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"actual cold native roster admission, reaction and material-preserving replacement; no general coupled-save claim"}))
	quit(0 if failures.is_empty() else 1)
