extends "res://tests/test_deckwalker_play.gd"

# Both runs retain the same Play bytes, lighting, pipe, Cableworks rig,
# camera, rack, inputs and cuts. Only the Industry opt-in differs.
var elapsed := PackedInt64Array()
var service := PackedInt64Array()
var joined := PackedInt64Array()
var _peak_reads := 0
var _peak_writes := 0
var _peak_bodies := 0


func sample() -> void:
	var trace: Dictionary = controller.turn_trace
	if last>0 and elapsed.size()<240:
		elapsed.append(trace.finished-last)
		joined.append(trace.finished-trace.start)
		service.append(roundi(controller.material._world.get_simulation_time_ms()*1000.0))
		var machines: Dictionary = host.physical_actor_session._equipment[0]._machines
		_peak_reads = maxi(_peak_reads,machines.get("reads",0))
		_peak_writes = maxi(_peak_writes,machines.get("writes",0))
		_peak_bodies = maxi(_peak_bodies,controller.material._owner._material_bodies.size())
	last = trace.finished


func quantiles(samples: PackedInt64Array) -> Array:
	samples.sort()
	return [samples[120],samples[228],samples[-1]]


func exercise() -> void:
	var retained := "--retained" in OS.get_cmdline_user_args()
	if retained:
		var previous: int = host.get_instance_id()
		var start: Dictionary = bench.authored_start().duplicate(true)
		start.deckwalker.erase("industry")
		if not check(bench.apply(start,false,0,false,false,bench._generated_active,bench._material_baseline,false,{},{},true,{},{},true),"control"): return
		if not await replacement(previous): return
	if not check(bench.toggle_pause(),"run"): return
	if not await turns(35): return
	controller.trace_turns = true
	controller.turn_finished.connect(sample)
	bench.breakable.radius = 5
	for i: int in 4:
		if i==0 or i==2: tap(KEY_I)
		var direction := KEY_D if i%2==0 else KEY_A
		key(direction,true)
		key(KEY_SPACE,true)
		await turns(12)
		key(direction,false)
		key(KEY_SPACE,false)
		tap(KEY_COMMA)
		await turns(5)
		key(KEY_M,true)
		await turns(15)
		key(KEY_M,false)
		if i==0 or i==2:
			check(bench.breakable.blast(Vector2i(1031,600) if i==0 else Vector2i(1274,604)),"local cut")
		await turns(32)
	check(controller.active(),"owner still running")
	if not check(elapsed.size()==240,"240 accepted turns"): return
	var gear: Dictionary = bench.actor_observation(1).equipment
	print("INDUSTRY_TURNS ",JSON.stringify({"retained":retained,"turns":elapsed.size(),"worker":controller.uses_worker(),
		"workers":host.latest_snapshot.native_worker_request,"elapsed_us":quantiles(elapsed),"turn_us":quantiles(joined),
		"simulation_us":quantiles(service),"peak_reads":_peak_reads,"peak_writes":_peak_writes,
		"bodies":_peak_bodies,"uses":gear.accepted_uses,"actuator":gear.get("machines",{}).get("last",{})}))
