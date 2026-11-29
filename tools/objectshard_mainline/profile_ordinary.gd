extends SceneTree

# One observation script copied byte-for-byte into accepted main and candidate.
# All mutations use the ordinary Workbench; only immutable packets and real
# Main-owned Rapier counters are observed. This is a descriptive timing probe.
const Setup = preload("res://scripts/workbench_setup.gd")
var host: Control
var bench: Control
var checks: int = 0
var failures: Array[String] = []
var output: String = ""
var seconds: float = 6.0
var workload: String = "playing"
var draw_times: Array[int] = []
var result: Dictionary = {}

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="): output = argument.trim_prefix("--output=")
		elif argument.begins_with("--seconds="): seconds = clampf(float(argument.trim_prefix("--seconds=")),3.0,30.0)
		elif argument.begins_with("--workload="): workload = argument.trim_prefix("--workload=")
	_run.call_deferred()

func expect(value: bool, detail: String) -> bool:
	checks += 1
	if not value:
		failures.append(detail)
		push_error("OBJECTSHARD_MAINLINE_ORDINARY_PROFILE: " + detail)
	return value

func until(predicate: Callable, detail: String) -> bool:
	var deadline: int = Time.get_ticks_msec()+60000
	while not predicate.call() and Time.get_ticks_msec()<deadline:
		if host != null and host.simulation_worker.has_failed(): break
		await process_frame
	return expect(bool(predicate.call()),detail)

func installed() -> bool:
	return host != null and host.shared_workbench != null and not host.shared_workbench.busy() \
		and not host.shared_workbench.applied.is_empty() and host.pending_microscenario_apply.is_empty() \
		and host.latest_snapshot != null

func pause() -> bool:
	if not host.paused and not expect(bench.toggle_pause(),"ordinary Pause admitted"): return false
	var request: int = host.simulation_worker.workbench_pause_request_serial()
	return await until(func(): return host.paused and host.latest_snapshot.paused \
		and int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial",-1))>=request,
		"ordinary Pause acknowledged by actual native owner")

func _draw() -> void:
	draw_times.append(Time.get_ticks_usec())

func distribution(values: Array[int]) -> Dictionary:
	if values.is_empty(): return {"count":0}
	values.sort()
	return {"count":values.size(),"p50_usec":values[ceili(values.size()*0.50)-1],
		"p95_usec":values[ceili(values.size()*0.95)-1],"p99_usec":values[ceili(values.size()*0.99)-1],
		"maximum_usec":values.back()}

func _run() -> void:
	result = {"schema":"objectshard-mainline-ordinary-throughput-v1",
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"pid":OS.get_process_id(),
		"workload":workload,"requested_seconds":seconds,"engine_version":Engine.get_version_info().string,
		"display_driver":DisplayServer.get_name(),"process_fps_cap":Engine.max_fps,
		"observer_sha256":FileAccess.get_sha256("res://tests/objectshard_mainline_ordinary_profile.gd"),
		"scope":"ordinary actor/Water native throughput, callback gaps and engine allocator usage; hosted callbacks are not physical monitor cadence"}
	if not expect(workload in ["playing","paused"],"explicit ordinary workload"):
		await finish(); return
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	if not await until(installed,"ordinary Workbench installed"):
		await finish(); return
	bench = host.shared_workbench
	var authored: Dictionary = Setup.fresh(PackedInt32Array(bench.applied.liquid_policy),Vector2i(512,512))
	authored.edits = [[0,464,512,48,1],[0,0,3,512,1],[509,0,3,512,1],
		[40,360,280,104,3],[70,140,40,20,2]]
	authored.actors = [Setup.instance(Setup.BARREL,1,Vector2(200,300))]
	authored.next_id = 2
	authored.selected = 1
	result.authored_rectangles_sha256 = JSON.stringify(Array(Setup.rectangles(authored).runs)).sha256_text()
	result.authored_actor_sha256 = JSON.stringify(authored.actors).sha256_text()
	result.canvas_extent = [512,512]
	if not expect(bench.apply(authored),"common authored Water/Sand/barrel fixture admitted") \
		or not await until(installed,"common authored native owner installed"):
		await finish(); return
	bench.set_camera(2)
	if host.paused and not expect(bench.toggle_pause(),"ordinary Play admitted"):
		await finish(); return
	var initial: int = int(host.latest_snapshot.tick_index)
	if not await until(func(): return host.physical_actor_session != null \
		and host.physical_actor_session.tick>4 and int(host.latest_snapshot.tick_index)>initial+4,
		"real native and mounted actor clocks warm up") or not await pause():
		await finish(); return
	result.publication = host.material_publication_status()
	result.actor_authority = host.workbench_actor_authority()
	result.actor_members = host.rapier_bridge._members.size()
	result.camera_origin = [host.camera_origin.x,host.camera_origin.y]
	result.view_size = [host.current_view_size.x,host.current_view_size.y]
	result.window_extent = [root.size.x,root.size.y]
	expect(result.actor_members>0,"a real ordinary actor has installed Rapier members")
	for property: Dictionary in host.get_property_list():
		if str(property.name)=="object_shard_m4_runtime":
			expect(not host.get("object_shard_m4_runtime").enabled,"ObjectShard remains disabled in ordinary accepted-main control")
	var generation: int = int(host.latest_snapshot.physics_world_generation)
	var native_start: int = int(host.latest_snapshot.tick_index)
	var physical_start: int = host.physical_actor_session.tick
	var solver_start: int = host.rapier_bridge.manual_step_count()
	var render_start: int = host.last_uploaded_render_snapshot_serial
	var callback_gaps: Array[int] = []
	var native_observation_times: Array[int] = []
	var last_native: int = native_start
	var memory_start: int = int(Performance.get_monitor(Performance.MEMORY_STATIC))
	var memory_peak: int = memory_start
	if workload=="playing" and not expect(bench.toggle_pause(),"timed ordinary Play admitted"):
		await finish(); return
	if DisplayServer.get_name()!="headless": RenderingServer.frame_post_draw.connect(_draw)
	var started: int = Time.get_ticks_usec()
	var previous: int = started
	while Time.get_ticks_usec()-started<int(seconds*1000000.0) and not host.simulation_worker.has_failed():
		await process_frame
		var now: int = Time.get_ticks_usec()
		callback_gaps.append(now-previous)
		previous = now
		var current: int = int(host.latest_snapshot.tick_index)
		if current>last_native: native_observation_times.append(now)
		last_native = current
		memory_peak = maxi(memory_peak,int(Performance.get_monitor(Performance.MEMORY_STATIC)))
	var elapsed: int = maxi(1,Time.get_ticks_usec()-started)
	if RenderingServer.frame_post_draw.is_connected(_draw): RenderingServer.frame_post_draw.disconnect(_draw)
	var native_ticks: int = int(host.latest_snapshot.tick_index)-native_start
	var actor_steps: int = host.physical_actor_session.tick-physical_start
	var solver_steps: int = host.rapier_bridge.manual_step_count()-solver_start
	var draw_gaps: Array[int] = []
	for i: int in range(1,draw_times.size()): draw_gaps.append(draw_times[i]-draw_times[i-1])
	var native_gaps: Array[int] = []
	for i: int in range(1,native_observation_times.size()): native_gaps.append(native_observation_times[i]-native_observation_times[i-1])
	result.merge({"elapsed_usec":elapsed,"native_ticks":native_ticks,"actor_steps":actor_steps,"solver_steps":solver_steps,
		"native_ticks_per_second":float(native_ticks)*1000000.0/elapsed,
		"actor_steps_per_second":float(actor_steps)*1000000.0/elapsed,"callbacks":callback_gaps.size(),
		"process_gaps":distribution(callback_gaps),"renderer_callbacks":draw_times.size(),"renderer_gaps":distribution(draw_gaps),
		"native_observed_progress_gaps_upper_bound":distribution(native_gaps),
		"material_publications":host.last_uploaded_render_snapshot_serial-render_start,
		"engine_static_memory_start_bytes":memory_start,"engine_static_memory_peak_bytes":memory_peak,
		"memory_scope":"Godot static allocator monitor only; not whole process RSS or native allocator consumption"})
	expect(not host.simulation_worker.has_failed(),"timed ordinary native owner remains healthy")
	expect(int(host.latest_snapshot.physics_world_generation)==generation,"timed observation retains one exact native generation")
	if workload=="playing":
		expect(native_ticks>0 and actor_steps>0 and solver_steps>0,"timed native, actor and actual Rapier clocks all advance")
	else:
		expect(native_ticks==0 and actor_steps==0 and solver_steps==0,"acknowledged ordinary idle runs no physical or native time")
	if DisplayServer.get_name()!="headless": expect(draw_times.size()>0,"actual renderer callbacks observed")
	await finish()

func finish() -> void:
	if RenderingServer.frame_post_draw.is_connected(_draw): RenderingServer.frame_post_draw.disconnect(_draw)
	if host != null:
		root.remove_child(host)
		host.free()
		await process_frame
	result.checks = checks
	result.failures = failures
	if not output.is_empty():
		var file := FileAccess.open(output,FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(result,"\t")+"\n")
		else: failures.append("could not write original profile receipt")
	print(JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
