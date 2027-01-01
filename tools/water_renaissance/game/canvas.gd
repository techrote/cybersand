extends SceneTree
## An owner Water canvas in the ordinary Workbench: loaded by the Workbench's
## own route, played with the session's own Wave law, drawn lit and whole.
## CANVAS=file.txt or a Water Lab scene id  HZ=60 (paced) or 1000 (uncapped)
## TICKS, OUT=file.json. The last ticks are single steps, so two libraries stop
## on the same tick and their physical state hashes can be compared.
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true

const Setup = preload("res://scripts/workbench_setup.gd")
const SETTLE := 40 # single steps after the measured run
var host: Control
var wb: Control
var frames := []
var start := 0
var limit := 0

func _initialize() -> void: run.call_deferred()

func until(ready: Callable, ms: int = 150000) -> bool:
	limit = Time.get_ticks_msec()+ms
	while not ready.call():
		if Time.get_ticks_msec() > limit or host.simulation_worker.has_failed(): return false
		await process_frame
	return true

func installed() -> bool:
	return host.shared_workbench != null and not host.shared_workbench.applied.is_empty() and not host.shared_workbench.busy() \
		and host.pending_microscenario_apply.is_empty() and host.latest_snapshot != null

func tick() -> int: return int(host.latest_snapshot.tick_index)
func generation() -> int: return int(host.latest_snapshot.render_world_generation)

func stop(why: String, code: int) -> void:
	print("FAILED ",why," ",wb.message if is_instance_valid(wb) else "")
	quit(code)

func canvas(path: String) -> Dictionary:
	var lines := FileAccess.get_file_as_string(path).strip_edges().split("\n",false)
	var size := lines[0].split_floats(" ",false)
	var setup: Dictionary = Setup.fresh(wb.session_policy(),Vector2i(int(size[0]),int(size[1])))
	setup.material = Setup.WATER
	for i: int in range(1,lines.size()):
		setup.edits.append(Array(PackedInt32Array(Array(lines[i].split_floats(" ",false)))))
	return setup

func on_picture() -> void:
	var s: CyberSimulationSnapshot = host.latest_snapshot
	frames.append([Time.get_ticks_usec()-start,int(s.tick_index),host.last_uploaded_render_snapshot_serial,
		int(host._material_publication_last.get("submitted_bytes",0)),host._material_publication_last.get("backend_submit_usec",-1)])

func run() -> void:
	var name := OS.get_environment("CANVAS")
	var ticks := OS.get_environment("TICKS").to_int()
	var hz := OS.get_environment("HZ").to_int()
	root.unfocusable = true
	root.mouse_passthrough = true
	root.gui_disable_input = true
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	if not await until(installed): return stop("Workbench",2)
	wb = host.shared_workbench
	host.paused = true
	var before := generation()
	var workers := OS.get_environment("CASCADE_WORKERS").to_int()
	if workers > 0:
		host.workbench_water_options["workbench_worker_threads"] = workers
		host.microscenario_liquid_setup["workbench_worker_threads"] = workers
	var accepted: bool = wb.apply(canvas(name)) if name.ends_with(".txt") else wb.load_water_comparison(name)
	if not accepted or not await until(func() -> bool: return installed() and generation() != before and host.paused): return stop("canvas",3)
	wb.workspace_layout.set_collapsed(true)
	wb.set_camera(0)
	wb._set_view(Vector2.ZERO,host.world_extent)
	for i: int in 60: await process_frame
	var worker: Object = host.simulation_worker
	var law: Dictionary = worker._world.get_wave_flow_status()
	var relief: Control = host.material_relief
	if not law.enabled or RenderingServer.get_current_rendering_driver_name() != "vulkan" or not relief.visible: return stop("law or light",4)
	if hz != 60: worker.set_engine_lab_pixel_pacing(hz,false)
	var first := tick()
	start = Time.get_ticks_usec()
	RenderingServer.frame_post_draw.connect(on_picture)
	host.paused = false
	while tick() < first+ticks:
		await process_frame
		if worker.has_failed(): return stop("native",5)
	host.paused = true
	RenderingServer.frame_post_draw.disconnect(on_picture)
	for i: int in 10: await process_frame
	var goal := first+ticks+SETTLE
	if tick() > goal: return stop("overshot by %d ticks" % (tick()-goal),6)
	while tick() < goal:
		var at := tick()
		if not wb.step_once(): return stop("step",7)
		if not await until(func() -> bool: return tick() == at+1 and not wb.step_pending,20000): return stop("step",7)
	for i: int in 5: await process_frame
	var end: Dictionary = worker._world.get_wave_flow_status()
	var data := {"canvas":name.get_file(),"hz":hz,"ticks":ticks,"first":first,"adapter":RenderingServer.get_video_adapter_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"resolution":str(root.size),"view":str(host.current_view_size),
		"workers":host.latest_snapshot.scheduler_thread_capacity_hint,"worker_request":host.latest_snapshot.native_worker_request,
		"state":{"hash":worker._world.get_physical_state_hash(),"tick":tick()},"law":law,"end":end,"frames":frames}
	var f := FileAccess.open(OS.get_environment("OUT"),FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	print("FINISH ",data.canvas," ",data.state," ",end.water_quantity)
	quit(0)
