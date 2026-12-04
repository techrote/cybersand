extends SceneTree

# Actual ordinary Workbench and its continuously advancing native worker.
# No diagnostic World, private physics space or independent timer advances.
const Setup = preload("res://scripts/workbench_setup.gd")
const SOURCE := Rect2i(32,64,64,64)
const RETURN := Rect2i(352,200,64,48)
const WHOLE := Rect2(0,0,512,512)
var host: Control
var bench: Control
var failures: Array[String] = []
var checks := 0
var events: Array[Dictionary] = []
var output := ""
var initial_native_tick := 0

func _initialize() -> void:
	Engine.max_fps = 60
	run.call_deferred()

func expect(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures.append(label)
		push_error("WORKBENCH_HYBRID: " + label)
	return condition

func until(predicate: Callable, label: String, timeout_ms: int = 12000) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_ms
	while not predicate.call() and Time.get_ticks_msec() < deadline: await process_frame
	return expect(predicate.call(), label + (" / " + str(host.microscenario_error) if host != null else ""))

func installed() -> bool:
	return bench != null and not bench.applied.is_empty() and not bench.busy() \
		and host.pending_microscenario_apply.is_empty()

func hybrid() -> Dictionary:
	return host.salva_hybrid_state()

func phase() -> String:
	return str(hybrid().get("phase", "inactive"))

func mark(label: String) -> void:
	events.append({"label": label, "state": hybrid(), "native_tick": host.latest_snapshot.tick_index,
		"native_generation": host.latest_snapshot.physics_world_generation,
		"external": host.workbench_salva.telemetry(), "wall_usec": Time.get_ticks_usec()})

func pause() -> bool:
	if not host.paused and not expect(bench.toggle_pause(), "existing Pause accepts"): return false
	return await until(func() -> bool: return host.paused and host.latest_snapshot.paused and installed(), "Pause acknowledges native owner")

func advance(ticks: int) -> bool:
	var native_before: int = host.latest_snapshot.tick_index
	var fluid_before: int = int(hybrid().get("particles", {}).get("steps", 0))
	if host.paused and not expect(bench.toggle_pause(), "existing Play accepts"): return false
	if not await until(func() -> bool:
		return host.latest_snapshot.tick_index >= native_before+ticks \
			and int(hybrid().get("particles", {}).get("steps", 0)) >= fluid_before+ticks,
		"native and particle time both advance"): return false
	return await pause()

func step() -> bool:
	var before: int = int(hybrid().get("particles", {}).get("steps", 0))
	if not expect(bench.step_once(), "existing single-step accepts"): return false
	return await until(func() -> bool:
		return not bench.step_pending and int(hybrid().get("particles", {}).get("steps", 0)) == before+1,
		"one authoritative interval acknowledges particle retirement")

func write_cells(region: Rect2i, material: int) -> bool:
	var cells := PackedInt32Array()
	for y: int in range(region.position.y, region.end.y):
		for x: int in range(region.position.x, region.end.x): cells.append_array(PackedInt32Array([x,y,material]))
	bench.paint_editor.select_material(58)
	if not expect(bench.paint_editor.commit_cells(cells,"Hybrid capacity edit"), "ordinary terrain authoring accepts capacity edit"): return false
	return await until(func() -> bool: return not bench.paint_editor.busy() and installed(), "native terrain edit completes")

func bind_hybrid() -> bool:
	if not expect(host.salva_hybrid_enable().get("accepted", false), "same-space hybrid attachment accepted"): return false
	if not await until(func() -> bool: return phase() in ["ready","unavailable","held"], "native hybrid binding completes"): return false
	return expect(phase() == "ready", "mass8 FreeMass binding succeeds: " + str(hybrid().get("last_receipt", {})))

func points(count: int) -> PackedVector2Array:
	var result := PackedVector2Array()
	for index: int in count: result.append(Vector2(176+(index%4)*8,48+(index/4)*8))
	return result

func convert_particles(count: int) -> bool:
	var before := int(hybrid().particles.count)
	if not expect(host.salva_hybrid_convert(SOURCE,points(count),Vector2(80,0)).get("accepted",false), "native-to-particle transfer queued"): return false
	if not await until(func() -> bool: return phase() in ["ready","escrow","held"], "native debit and actual backend admission settle"): return false
	mark("native_to_particles")
	return expect(phase() == "ready" and int(hybrid().particles.count) == before+count, "native debit yields exact admitted particle count")

func return_all(destination: Rect2i = RETURN) -> bool:
	var count := int(hybrid().particles.count)
	if not expect(host.salva_hybrid_return(destination,WHOLE,count).get("accepted",false), "particle-to-native return queued"): return false
	if not await until(func() -> bool: return phase() in ["retirement_pending","ready","held"], "native capacity reservation settles"): return false
	if not expect(phase() == "retirement_pending", "actual deletion remains pending before advancement"): return false
	mark("retirement_pending")
	if not await step(): return false
	if not await until(func() -> bool: return phase() in ["ready","escrow","held"], "completed backend retirement and native deposition settle"): return false
	mark("returned_to_native")
	return expect(phase() == "ready" and int(hybrid().particles.count) == 0, "native credit follows completed backend deletion")

func exercise() -> void:
	if not await pause(): return
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var setup := Setup.fresh(bridge.default_liquid_policy(),Vector2i(512,512))
	for key: String in ["workbench_wave_flow","workbench_ballistic","workbench_face_release","workbench_inertial_signed"]:
		host.workbench_water_options[key] = false
	setup.edits = [[8,8,12,248,58],[456,8,12,248,58],[8,248,460,12,58],
		[24,56,8,80,58],[96,56,8,80,58],[24,128,80,8,58],[32,64,64,64,3]]
	setup.actors = [Setup.instance("salva_waterwheel",1,Vector2(256,184))]
	setup.next_id = 2
	setup.selected = 1
	if not expect(bench.apply(setup), "native reservoir and ordinary waterwheel install"): return
	if not await until(installed, "authored Workbench environment completes"): return
	if not expect(host.salva_set_enabled(true).get("accepted",false), "select Salva in ordinary Workbench"): return
	if not await until(func() -> bool:
		return installed() and host.workbench_salva.is_enabled() and host.rapier_bridge.pending_hard_surface_chunks() == 0,
		"actual shared mechanical owner and native geometry ready"): return
	if not await bind_hybrid(): return
	var transfer_service: RefCounted = host._workbench_salva_host._hybrid_fluid
	var configured_segments := int(transfer_service.mechanical_segments)
	transfer_service.mechanical_segments = 0
	var denied: Dictionary = host._workbench_salva_host.before_step(host.latest_snapshot,true)
	expect(not denied.get("accepted",true) and str(denied.get("reason","")) == "mechanical_segment_capacity",
		"second population preflight rejects before either interval prepares")
	expect(host.workbench_salva.can_prepare_step(host.latest_snapshot.physics_world_generation,
		host.latest_snapshot.hard_surface_revision).get("accepted",false),
		"refused second population does not strand the external prepared frontier")
	transfer_service.mechanical_segments = configured_segments
	expect(int(hybrid().native.particle_units) == 13056, "selected radius-four nominal volume calibration is exact")
	expect(hybrid().particles.same_workbench_space, "transferred fluid joins actual adopted mechanical space")
	expect(host.physical_actor_session.bodies().size() == 1, "actual Workbench wheel remains in same environment")
	var external: Dictionary = host.workbench_salva.admit(PackedVector2Array([Vector2(400,100)]))
	if not expect(external.get("accepted",false), "external brush authority remains independently available"): return
	initial_native_tick = host.latest_snapshot.tick_index
	if not await advance(12): return
	var stale: Dictionary = host.simulation_worker.salva_hybrid_request({"op":"status"},host.latest_snapshot.physics_world_generation-1)
	expect(not stale.get("accepted",true), "stale Workbench generation refuses transaction admission")
	if not expect(host.salva_hybrid_convert(Rect2i(420,64,8,8),points(1)).get("accepted",false), "empty source request reaches native preflight"): return
	if not await until(func() -> bool: return phase() == "ready", "insufficient source refusal settles"): return
	expect(str(hybrid().last_receipt.code) == "insufficient_native_quantity" and int(hybrid().native.native_debited) == 0,
		"insufficient native quantity leaves all ownership unchanged")
	var capacity_refusal: Dictionary = host.salva_hybrid_convert(SOURCE,points(65))
	expect(not capacity_refusal.get("accepted",true) and str(capacity_refusal.get("reason","")) == "particle_capacity",
		"fixed-region population exhaustion refuses before native debit")
	if not expect(host.salva_hybrid_convert(SOURCE,PackedVector2Array([Vector2(28,72)])).get("accepted",false),
		"occupied inlet reaches actual same-space admission preflight"): return
	if not await until(func() -> bool: return phase() in ["ready","escrow","held"], "definite particle refusal refunds checked native capacity"): return
	expect(phase() == "ready" and int(hybrid().particles.count) == 0 and int(hybrid().native.native_debited) == 13056 \
		and int(hybrid().native.native_credited) == 13056 and hybrid().native.balanced,
		"rejected particle admission returns exact native debit without producing particles")
	mark("blocked_inlet_refunded")
	if not await convert_particles(2): return
	var transferred_points: PackedVector2Array = host.salva_hybrid_snapshot().positions
	var peer_refusal: Dictionary = host.workbench_salva.admit(PackedVector2Array([transferred_points[0]]))
	expect(not peer_refusal.get("accepted",true) and str(peer_refusal.get("reason","")) == "occupied_or_capacity",
		"external authoring refuses a coincident transferred particle before mutation")
	expect(int(host.workbench_salva.telemetry().count) == 1 and int(hybrid().particles.count) == 2 \
		and int(hybrid().native.particle_quantity) == 26112 and int(hybrid().native.escrow_quantity) == 0,
		"inverse peer-spacing refusal leaves both populations and transferred quantity unchanged")
	mark("external_peer_overlap_refused")
	events.back()["admission_receipt"] = peer_refusal
	expect(int(hybrid().native.particle_quantity) == 26112 and int(hybrid().native.escrow_quantity) == 0 and hybrid().native.balanced,
		"admission moves exact native escrow into exclusive particle ownership")
	expect(int(host.workbench_salva.telemetry().external_created) == 1 and int(hybrid().particles.external_created) == 0,
		"external brush and converted quantities have separate ledgers")
	var capture: Dictionary = host.simulation_worker.material_capture_request(host.latest_snapshot.physics_world_generation)
	expect(not capture.get("ok",true), "ordinary native material capture refuses particle-owned Water")
	expect(not host._workbench_salva_host.replacement_allowed(false).is_empty(), "World replacement refuses unresolved transferred ownership")
	if not await advance(12): return
	if not expect(host.salva_hybrid_return(Rect2i(24,128,64,8),WHOLE,2).get("accepted",false), "occupied return request reaches native preflight"): return
	if not await until(func() -> bool: return phase() == "ready", "occupied target refuses cleanly"): return
	expect(int(hybrid().particles.count) == 2 and int(hybrid().native.native_credited) == 13056,
		"occupied capacity never deletes particles or credits native Water")
	var blocked := Rect2i(352,208,32,8)
	if not expect(host.salva_hybrid_return(blocked,WHOLE,2).get("accepted",false), "return capacity reserved before terrain mutation"): return
	if not await until(func() -> bool: return phase() == "retirement_pending", "deletion is actually deferred"): return
	expect(int(hybrid().native.native_credited) == 13056 and int(hybrid().particles.count) == 2,
		"no premature native credit at deletion request")
	if not await write_cells(blocked,58): return
	if not await step(): return
	if not await until(func() -> bool: return phase() in ["escrow","held"], "changed deposition capacity retains retired quantity"): return
	mark("occupied_after_reservation_escrow")
	expect(phase() == "escrow" and int(hybrid().particles.count) == 0 and int(hybrid().native.escrow_quantity) == 26112 \
		and int(hybrid().native.native_credited) == 13056 and hybrid().native.balanced,
		"completed deletion plus unavailable destination remains exact recoverable escrow")
	if not expect(host.salva_hybrid_retry_deposit(Rect2i(320,32,1,1)).get("accepted",false),
		"one-cell recovery admits only its exact native capacity"): return
	if not await until(func() -> bool: return phase() in ["escrow","ready","held"], "partial native recovery completes"): return
	expect(phase() == "escrow" and int(hybrid().particles.count) == 0 \
		and str(hybrid().last_receipt.code) == "partial_credit_retained" \
		and int(hybrid().last_receipt.moved_quantity) == 255 \
		and int(hybrid().native.native_credited) == 13311 \
		and int(hybrid().native.escrow_quantity) == 25857 and hybrid().native.balanced,
		"partial native credit preserves exact non-particle-multiple residual without readmission")
	mark("partial_native_deposit")
	expect(not bench._save_block_reason().is_empty() and not host._workbench_salva_host.replacement_allowed(false).is_empty(),
		"partial recovery still blocks save and replacement until residual is returned")
	if not expect(host.salva_hybrid_retry_deposit(Rect2i(352,216,64,32)).get("accepted",false), "explicit recovery to valid native capacity accepted"): return
	if not await until(func() -> bool: return phase() == "ready", "escrow recovery completes"): return
	expect(int(hybrid().native.escrow_quantity) == 0 and int(hybrid().native.native_credited) == 39168,
		"retained escrow deposited once without duplicate credit")
	for cycle: int in 6:
		if not await convert_particles(2): return
		if not await advance(4): return
		if not await return_all(): return
		var native: Dictionary = hybrid().native
		expect(native.balanced and int(native.native_debited) == int(native.native_credited) \
			and int(native.escrow_quantity) == 0 and int(native.particle_quantity) == 0,
			"live conservative circulation %d" % (cycle+1))
	mark("balanced_live_circulation")
	expect(host.latest_snapshot.tick_index > initial_native_tick+40, "native World continued ordinary simulation between transfers")
	expect(host._workbench_salva_host.replacement_allowed(false).is_empty(), "returned ownership permits ordinary replacement")
	await exercise_replacement(setup)

func exercise_replacement(setup: Dictionary) -> void:
	if not expect(bench.apply(setup), "clean World replacement accepted"): return
	if not await until(func() -> bool: return installed() and host.workbench_salva.is_enabled(), "replacement restores selected Salva owner"): return
	if not await bind_hybrid(): return
	expect(int(hybrid().native.native_debited) == 0 and int(hybrid().particles.count) == 0, "new generation begins an empty exact journal")
	if not await exercise_peer_refund(): return
	var pressure: Dictionary = bench._liquids._preset(2)
	if not expect(pressure.get("ok",false), "existing native pressure policy remains available"): return
	var pressure_setup := Setup.fresh(pressure.request,Vector2i(512,512))
	if not expect(bench.apply(pressure_setup), "ordinary PressureFlow configuration accepted"): return
	if not await until(func() -> bool: return installed() and host.workbench_salva.is_enabled(), "PressureFlow owner installation settles"): return
	if not expect(host.salva_hybrid_enable().get("accepted",false), "unsupported hybrid policy is checked by native"): return
	if not await until(func() -> bool: return phase() == "unavailable", "PressureFlow hybrid conversion explicitly refused"): return
	expect(str(hybrid().last_receipt.code) == "native_policy_unsupported" and not hybrid().save_refused,
		"unsupported policy acquires no quantity and does not block ordinary Workbench")
	expect(host.salva_set_enabled(false).get("accepted",false), "native liquid selection restored after clean hybrid retirement")
	mark("ordinary_native_return")
	var pending: Dictionary = host.simulation_worker.salva_hybrid_request({"op":"status"},host.latest_snapshot.physics_world_generation)
	if expect(pending.get("accepted",false), "bounded copied request admitted before shutdown"):
		host.simulation_worker.stop_worker()
		var stopped: Dictionary = host.simulation_worker.salva_hybrid_poll(int(pending.ticket))
		expect(stopped.get("completed",false), "joined native owner preserves executed receipt or explicitly refuses unexecuted command")
		events.append({"label":"stopped_command_receipt","receipt":stopped})

func exercise_peer_refund() -> bool:
	if not await until(func() -> bool:
		return bool(host.workbench_salva.telemetry().mutation_ready) and bool(hybrid().particles.mutation_ready),
		"successor populations reach their common mutation boundary"): return false
	var inlet := PackedVector2Array([Vector2(400,100)])
	var external: Dictionary = host.workbench_salva.admit(inlet)
	if not expect(external.get("accepted",false) and int(external.get("admitted",0)) == 1,
		"fresh external particle occupies the explicit transfer inlet"): return false
	if not expect(host.salva_hybrid_convert(SOURCE,inlet).get("accepted",false),
		"peer-occupied inlet reaches native debit then actual backend preflight"): return false
	if not await until(func() -> bool: return phase() in ["ready","escrow","held"],
		"cross-population refusal and native refund settle"): return false
	var state := hybrid()
	expect(phase() == "ready" and not state.last_particle_receipt.get("accepted",true) \
		and str(state.last_particle_receipt.get("reason","")) == "occupied_or_capacity" \
		and int(state.native.native_debited) == 13056 and int(state.native.native_credited) == 13056 \
		and int(state.native.escrow_quantity) == 0 and int(state.native.particle_quantity) == 0 \
		and state.native.balanced and int(state.particles.count) == 0 \
		and int(host.workbench_salva.telemetry().count) == 1,
		"definite peer-spacing refusal refunds exact native debit without duplicated liquid")
	mark("transferred_peer_overlap_refunded")
	if not await convert_particles(1): return false
	if not await advance(2): return false
	if not await return_all(): return false
	expect(int(hybrid().native.native_debited) == 26112 and int(hybrid().native.native_credited) == 26112 \
		and int(hybrid().particles.count) == 0 and int(hybrid().native.escrow_quantity) == 0 \
		and int(host.workbench_salva.telemetry().count) == 1 and hybrid().native.balanced,
		"separated transfer and conservative return remain available after peer refusal")
	mark("separated_transfer_after_peer_refusal")
	return true

func run() -> void:
	output = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if output.is_empty(): output = ProjectSettings.globalize_path("user://workbench-hybrid-water")
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1920,1080)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	bench = host.shared_workbench
	if await until(installed,"ordinary Workbench opens"): await exercise()
	var receipt := {"schema":"cybersand.workbench.hybrid-water-qualification.v1","checks":checks,
		"failures":failures,"events":events,"source_commit":OS.get_environment("GITHUB_SHA"),
		"godot":Engine.get_version_info().string,"display":DisplayServer.get_name(),
		"rayon_num_threads_env":OS.get_environment("RAYON_NUM_THREADS"),
		"native_worker_request":int(ProjectSettings.get_setting("cybersand/native_worker_threads",0)),
		"scope":"Actual ordinary Workbench; copied application API actions; continuously advancing native World; same-space selected Salva. No physical-owner or momentum qualification.",
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/" + ("cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"))}
	var source_hashes := {}
	for path: String in ["scripts/main.gd","scripts/workbench_salva_session.gd","scripts/workbench_salva_host.gd",
			"scripts/workbench_hybrid_water.gd","scripts/simulation_worker.gd","tests/test_workbench_hybrid_water.gd"]:
		source_hashes[path] = FileAccess.get_sha256("res://"+path)
	receipt["source_file_sha256"] = source_hashes
	var file := FileAccess.open(output.path_join("workbench-hybrid-water.json"),FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(receipt,"\t")+"\n")
		file.close()
	else: expect(false,"retain immutable hybrid qualification receipt")
	if is_instance_valid(host): host.queue_free()
	await process_frame
	await process_frame
	print("WORKBENCH_HYBRID_WATER ",JSON.stringify({"checks":checks,"failures":failures,"events":events.size()}))
	quit(int(not failures.is_empty()))
