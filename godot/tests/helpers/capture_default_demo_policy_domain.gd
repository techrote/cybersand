extends SceneTree

const Profiles = preload("res://scripts/transport_profiles.gd")
var failures: Array[String] = []
var bridge: Object

func _initialize() -> void: run.call_deferred()
func verify(value: bool, label: String) -> bool:
	if not value: failures.append(label)
	return value
func sha(bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish().hex_encode()
func capture(world: Object) -> Dictionary:
	var bytes: PackedByteArray = bridge.export_physical_state(world)
	if not verify(bytes.size() >= 87 and bytes.decode_u32(0) == 0x53505943 and bytes.decode_u32(4) == 2,"CYPS2 capture"):
		return {}
	var transport_words: int = bytes.decode_u32(47)
	var policy_offset: int = 51 + 4 * transport_words
	if not verify(policy_offset + 4 < bytes.size() - 32,"transport extent"):
		return {}
	var policy_words: int = bytes.decode_u32(policy_offset)
	var policy_end: int = policy_offset + 4 + 4 * policy_words
	var policy: Dictionary = world.get_liquid_solver_policy()
	var envelope: PackedInt32Array = policy.envelope
	if not verify(policy_end <= bytes.size() - 32 and policy_words == envelope.size(),"policy extent"):
		return {}
	for index: int in range(policy_words):
		verify(bytes.decode_u32(policy_offset + 4 + 4 * index) == (int(envelope[index]) & 0xffffffff),"serialized policy matches actual construction")
	verify(sha(bytes.slice(0,bytes.size() - 32)) == bytes.slice(bytes.size() - 32).hex_encode(),"complete physical-state checksum")
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes.slice(0,policy_offset))
	h.update(bytes.slice(policy_end,bytes.size() - 32))
	return {"tick":world.get_tick_index(),"physical_hash":world.get_physical_state_hash(),
		"payload_sha256":sha(bridge.export_level(world)),"physical_continuation_sha256":h.finish().hex_encode(),
		"physical_continuation_bytes":policy_offset + bytes.size() - 32 - policy_end,
		"transport_words":transport_words,"policy_words":policy_words,"policy_offset":policy_offset}
func run() -> void:
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/lcb/default-desktop-demo-water-in-capability.json"))
	var rows: Array[Dictionary] = []
	for row: Dictionary in fixture.cohorts:
		var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
		verify(world.diagnostic_reset({"workers":1}),"one worker World")
		if int(row.profile) >= 0:
			var resolved: Dictionary = Profiles.resolve(Profiles.preset(int(row.profile)))
			verify(bridge.build_water_feel_world(world,PackedInt32Array([0,0,1,1,2]),resolved.packed,
				PackedInt32Array([1,int(row.mass_bits),int(row.coherence_ticks),0]),PackedInt32Array()),"inherited Water/transport construction")
		verify(world.reset_demo_world(),"default native recipe")
		world.set_simulation_window(Vector2i.ZERO,Vector2i(320,180),0,0)
		world.set_cadence_lod_enabled(false)
		var observations: Array[Dictionary] = [capture(world)]
		for tick: int in range(4):
			verify(world.simulation_tick(),"ordinary semantic tick")
			observations.append(capture(world))
		rows.append({"profile":row.profile,"mass_bits":row.mass_bits,"coherence_ticks":row.coherence_ticks,
			"components":world.get_liquid_run_receipt({}).components,"observations":observations})
	print("DEFAULT_DEMO_CAPTURE ",JSON.stringify({"ok":failures.is_empty(),"failures":failures,"cohorts":rows,
		"policy":bridge.validate_liquid_policy(bridge.default_liquid_policy()).receipt}))
	quit(0 if failures.is_empty() else 1)
