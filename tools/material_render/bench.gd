extends SceneTree
# One authored map, one scripted camera path, one renderer. The scene, path, tick and zoom are the same
# in every run; only the engine's renderer flags differ. Prints the driver that really ran.
# BENCH = {"map":id,"pan":[x0,y,x1,w,h],"warm":seconds,"cool":seconds,"shots":[[x,y,w,h,name],...],"relief":0|1,"light":0|1,"shadow":0|1}
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
var host: Node
var wb: Control
func _initialize() -> void: run.call_deferred()
func ready_now() -> bool: return wb != null and host.latest_snapshot != null and not wb.applied.is_empty() and not wb.busy(true)
func pause(on: bool) -> void:
	while host.paused != on:
		wb.toggle_pause()
		await process_frame
func stats(rows: PackedFloat64Array) -> Dictionary:
	if rows.is_empty(): return {}
	var s := rows.duplicate()
	s.sort()
	var n := s.size()
	return {"n":n,"p50":snappedf(s[n/2],0.001),"p95":snappedf(s[n*95/100],0.001),"p99":snappedf(s[n*99/100],0.001),"worst":snappedf(s[n-1],0.001)}
func sweep(job: Dictionary, seconds: float) -> Dictionary:
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view,true)
	var pan: Array = job.pan
	var frame := PackedFloat64Array()
	var gpu := PackedFloat64Array()
	var cpu := PackedFloat64Array()
	var step := PackedFloat64Array()
	var from := Time.get_ticks_usec()
	var last := from
	while Time.get_ticks_usec()-from < seconds*1e6:
		await process_frame
		var now := Time.get_ticks_usec()
		frame.append((now-last)/1000.0); last = now
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(view))
		step.append(float(host.latest_snapshot.render_worker_step_time_ms))
		var u := 0.5-0.5*cos(TAU*fmod((now-from)/8e6,1.0))
		wb._set_view(Vector2(lerpf(pan[0],pan[2],u),pan[1]),Vector2i(int(pan[3]),int(pan[4])))
	return {"frame":stats(frame),"gpu":stats(gpu),"cpu":stats(cpu),"native_step":stats(step)}
func run() -> void:
	var boot := Time.get_ticks_usec()
	var job: Dictionary = JSON.parse_string(OS.get_environment("BENCH"))
	var out := OS.get_environment("OUT")
	root.size = Vector2i(1600,900)
	if job.has("msaa"): root.msaa_2d = int(job.msaa)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	while not ready_now():
		await process_frame
		wb = host.shared_workbench
	await pause(true)
	if not Maps._install(wb,str(job.map),""): print("BENCH FAIL ",wb.message); quit(1); return
	while wb._name.text != str(job.map) or not ready_now(): await process_frame
	wb.workspace_layout.set_collapsed(true)
	wb.set_camera(0)
	var opened := Time.get_ticks_usec()
	var info := {"method":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"device":RenderingServer.get_video_adapter_name(),"api":RenderingServer.get_video_adapter_api_version(),"vsync":DisplayServer.window_get_vsync_mode(),"open_ms":(opened-boot)/1000}
	if job.has("relief") and host.has_method("set_material_relief"): info["refused"] = host.set_material_relief({"relief":float(job.relief),"light":float(job.get("light",0)),"shadow":float(job.get("shadow",0)),"ambient":float(job.get("ambient",1)),"mirror":float(job.get("mirror",0)),"foliage":float(job.get("foliage",0)),"surface":float(job.get("surface",0)),"torch":float(job.get("torch",0)),"still":float(job.get("still",0))})
	if job.has("ticks"):                     # let a reaction get going before the pictures
		await pause(false)
		while int(host.latest_snapshot.tick_index) < int(job.ticks): await process_frame
		await pause(true)
	for s: Array in job.get("shots",[]):
		wb._set_view(Vector2(s[0],s[1]),Vector2i(int(s[2]),int(s[3])))
		for i: int in 20: await process_frame
		await RenderingServer.frame_post_draw
		var c: Rect2 = host.view_content_rect()
		var t: Transform2D = host._world_view_screen_transform()
		root.get_texture().get_image().get_region(Rect2i(Rect2(t*c.position,c.size*t.get_scale()))).save_png(out.path_join(str(s[4])+".png"))
	await pause(false)
	info["cold"] = await sweep(job,float(job.get("cool",4)))
	info["warm"] = await sweep(job,float(job.get("warm",16)))
	info["vram_mb"] = snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0,0.1)
	info["texture_mb"] = snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576.0,0.1)
	info["ticks"] = int(host.latest_snapshot.tick_index)
	info["healthy"] = not host.simulation_worker.has_failed()
	print("BENCH ",JSON.stringify(info))
	quit(0)
