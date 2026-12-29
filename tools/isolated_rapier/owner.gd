extends "res://tests/test_object_shard_m5_synthesis.gd"

# Off-process experiment only. The inert space, scene objects and native World
# never leave this process's Godot main thread. No serialization of live RIDs.
const BODIES := 8
const TURNS := 150
const SEGMENTS := 4
const WORKERS := 2
var accepted := 0
var epoch: String
var local_trace: Array[String] = []


func emit(record: Dictionary) -> void:
	print("ISOLATED ", JSON.stringify(record))


func input_record() -> PackedStringArray:
	# Nonblocking OS.execute_with_pipe can leave stdin temporarily empty.
	var deadline := Time.get_ticks_usec() + 3000000
	while Time.get_ticks_usec() < deadline:
		var message := OS.read_string_from_stdin(128).strip_edges()
		if not message.is_empty(): return message.split(" ", false)
		OS.delay_usec(300)
	return PackedStringArray()


func encode(reply: Dictionary, isolated: bool) -> void:
	var line := JSON.stringify(reply)
	if isolated:
		print("ISOLATED ", line)
	else:
		local_trace.append(line)


func run() -> void:
	var isolated := "--isolated" in OS.get_cmdline_user_args()
	var f := fixture(BODIES, WORKERS, 156.0, "shared_uniform60")
	if not f.valid or not failures.is_empty():
		emit({"kind":"failed","errors":failures})
		close(f)
		quit(1)
		return
	var owner: RefCounted = f.owner
	var first_tick: int = f.world.get_tick_index()
	epoch = "%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	emit({"kind":"ready","epoch":epoch,"tick":first_tick,"turns":TURNS,
		"workers":WORKERS,"bodies":BODIES,"isolated":isolated,
		"main_thread":OS.get_thread_caller_id() == OS.get_main_thread_id()})
	while accepted < TURNS:
		var turn := accepted + 1
		var sign_x := 1 if turn == 9 else (-1 if turn == 48 else 0)
		if isolated:
			var record := input_record()
			if record.is_empty():
				check(false, "owner input closed")
				break
			if record.size() != 3 or record[0] != epoch or record[1] != str(turn) or record[2] not in ["-1","0","1"]:
				emit({"kind":"refused","epoch":epoch,"accepted":accepted,
					"tick":f.world.get_tick_index(),"steps":owner.manual_step_count()})
				continue
			sign_x = int(record[2])
		var commands: Array[Dictionary] = []
		if sign_x:
			var id: int = owner.roster_status().body_ids[0]
			var body: RigidBody2D = owner._material_bodies[id].node
			commands.append({"kind":"impulse","impulse":Vector2(sign_x * 12.0 * body.mass,0.0),
				"torque":0.0,"body_id":id})
		var begin := Time.get_ticks_usec()
		var receipt: Dictionary = owner.run_material_interval(SEGMENTS,commands)
		var finished := Time.get_ticks_usec()
		if not check(receipt.get("accepted",false),"interval %d • %s" % [turn,receipt.get("reason","unknown")]):
			break
		var observation: Dictionary = owner.observe()
		if not check(receipt.completed_segments == SEGMENTS and observation.step == turn * SEGMENTS and
			first_tick + turn == receipt.native_tick and f.world.get_tick_index() == receipt.native_tick and
			observation.body_ids.size() == BODIES and observation.states.size() == 10 * BODIES,
			"advancing native and Rapier interval"):
			break
		var snap: Dictionary = owner.material_snapshot()
		var custody := []
		for piece: Dictionary in snap.shards:
			custody.append([piece.id,piece.geometry_revision,piece.material_revision,str(piece.payload_digest),piece.position_x,piece.position_y,piece.rotation])
		var state: PackedFloat64Array = observation.states
		var reply := {"kind":"accepted","epoch":epoch,"turn":turn,"tick":receipt.native_tick,
			"steps":observation.step,"ids":Array(observation.body_ids),"impulse_sign":sign_x,
			"states":Marshalls.raw_to_base64(state.to_byte_array()),"materials":Array(snap.world_material_counts),
			"custody":custody,"physics_us":finished - begin,"capture_us":Time.get_ticks_usec() - finished}
		accepted += 1
		encode(reply, isolated)
	var terminal: Dictionary = owner.material_snapshot(true)
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(var_to_bytes([terminal.world_materials,terminal.world_rgba]))
	var world_digest := digest.finish().hex_encode()
	check(census(owner) == BODIES * 19,"final inventory")
	var costs: Dictionary = owner.segment_cost_status()
	close(f)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all leases released")
	for row: String in local_trace:
		print("ISOLATED ", row)
	emit({"kind":"complete","epoch":epoch,"accepted":accepted,"checks":checks,
		"failures":failures,"costs":costs,"world_digest":world_digest})
	quit(0 if failures.is_empty() and accepted == TURNS else 1)
