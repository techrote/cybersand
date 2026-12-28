extends "res://tests/test_workbench_worlds.gd"

## One map per process in a disposable profile. The map decides whether it
## starts Breakable. No replacement terrain, route, lighting or speed override.
const BLASTS := {
	"bunker":{"radius":7,"y":620,"xs":[1938,2019,2101]},
	"tower":{"radius":20,"y":522,"xs":[751,820,948,1076,1148]}
}
const VIEWS := {
	"bunker":Rect2i(1632,444,960,540),
	"tower":Rect2i(374,0,1408,792),
	"caldera":Rect2i(840,640,768,432)
}
const LIP := Rect2i(1108,880,208,92)
const TRIP := Vector2i(1028,698)
var site := OS.get_environment("CYBERSAND_FLAGSHIP")


func run() -> void:
	if OS.has_environment("CYBERSAND_PRODUCTION_CAPTURE"):
		output = OS.get_environment("CYBERSAND_PRODUCTION_CAPTURE")
		DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	var complete := false
	if await until(func() -> bool: return host.shared_workbench != null,"Workbench"):
		ui = host.shared_workbench
		if await until(installed,"Initial canvas"): complete = await exercise()
	check(complete,"Play a Places map")
	var record := {"map":site,"checks":checks,"failures":failures,"receipts":evidence,
		"native":_native_sha256,"screenshots":screenshots,"godot":Engine.get_version_info().hash,
		"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"renderer":RenderingServer.get_current_rendering_method(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"gpu":RenderingServer.get_video_adapter_name()}
	print("FLAGSHIP ",JSON.stringify(record))
	if not output.is_empty():
		var report := FileAccess.open(output.path_join("lifetime.json"),FileAccess.WRITE)
		if report != null:
			report.store_string(JSON.stringify(record,"\t"))
			report.close()
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)


func exercise() -> bool:
	# Ordinary test discovery has no capture selector. Exercise the real shutter.
	if not OS.has_environment("CYBERSAND_FLAGSHIP"): site = "caldera"
	if not check(site in VIEWS,"CYBERSAND_FLAGSHIP expects caldera, bunker or tower"): return false
	if not check(RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan","Vulkan Forward+"): return false
	if not check(Maps._install(ui,site,""),"Open "+site): return false
	if not await until(func() -> bool: return not ui.busy() and not ui.presenting and ui._name.text==site,"Install "+site): return false
	if not check(host.paused and ui.applied.actors.is_empty() and ui.pilot_id()==0,"Paused Observer"): return false
	if not check(ui.applied.has(Setup_.GEN_PLACES) and ui.breakable.wanted==(site in BLASTS),"Retain recipe and intended physics"): return false
	ui.navigator.set_compact(true)
	if not ui.workspace_layout.canvas_only: ui.workspace_layout.toggle_canvas()
	for i: int in 12: await process_frame
	await capture("01-opening")
	var view: Rect2i = VIEWS[site]
	ui.set_camera(0)
	ui._set_view(Vector2(view.position),view.size)
	for i: int in 8: await process_frame
	if site=="caldera": return await quench()
	return await sever_supports()


func lip() -> PackedInt32Array:
	var reply := {}
	var request: Dictionary = ui.paint_editor.art_context_capture(LIP,func(r: Dictionary) -> void: reply.merge(r))
	if not check(request.ok,"Inspect the vent"): return PackedInt32Array()
	if not await until(func() -> bool: return not reply.is_empty(),"Native observation"): return PackedInt32Array()
	if not check(reply.status=="completed" and reply.materials.size()==LIP.get_area(),"Complete observation"): return PackedInt32Array()
	return reply.materials


func quench() -> bool:
	await capture("02-valve")
	var before := await lip()
	if before.is_empty() or not check(before.has(8),"Lava at the lip"): return false
	if not check(ui.paint_editor.commit_cells(PackedInt32Array([TRIP.x,TRIP.y,34]),"Spark"),"Touch the shutter switch"): return false
	if not await until(func() -> bool: return not ui.paint_editor.busy() and not ui.busy(),"Paint committed"): return false
	if not check(ui.toggle_pause(),"Run the works"): return false
	for tick: int in [126,275,520]:
		if not await until(func() -> bool: return native_tick()>=tick,"Run to the next view"): return false
		await capture("03-vent-%03d" % tick)
	if not check(ui.toggle_pause(),"Pause the works"): return false
	# An Observer-only map has no physical actor session.
	if not await until(func() -> bool:
		return installed() and host.paused and host.simulation_worker.paint_state().get("paused",false),
		"Inspect the same lip"): return false
	var after := await lip()
	if after.is_empty(): return false
	evidence.append({"spark":TRIP,"area":LIP,"tick":native_tick(),
		"stone_before":before.count(13),"stone_after":after.count(13),"steam_after":after.count(22)})
	return check(after.count(13)>before.count(13),"The spill formed fresh stone at the vent")


func sever_supports() -> bool:
	if not await until(func() -> bool: return ui.breakable.controls_ready(),"Breakable live"): return false
	ctl = host.workbench_mechanics
	var pattern: Dictionary = BLASTS[site]
	var tool: Array = ui.breakable.find_children("*","SpinBox",true,false)
	if not check(tool.size()==1,"Blast radius control"): return false
	tool[0].value = pattern.radius
	if not check(ui.breakable.radius==pattern.radius,"Set blast radius"): return false
	if host.paused and not ui.toggle_pause(): return check(false,"Start the structure")
	await spend(36)
	if not check(ctl.fault.is_empty() and loose()==0 and ctl.gave==0,"No collapse before the cut"): return false
	if not check(ui.toggle_pause() and host.paused,"Pause before blasting"): return false
	await capture("02-standing")
	ctl.settle_for_pause()
	for x: int in pattern.xs:
		if not check(ui.breakable.blast(Vector2i(x,pattern.y)),"Blast at x %d" % x): return false
	if not check(ui.toggle_pause() and not host.paused,"Run the damaged building"): return false
	var peak := 0
	for delta: int in [12,30,70,142]:
		await spend(delta)
		if not check(ctl.active() and ctl.fault.is_empty(),"Falling structure / "+str(ctl.fault)): return false
		peak = maxi(peak,loose())
		evidence.append({"blasts":pattern,"turn":ctl.completed_intervals,
			"gave":ctl.gave,"loose":loose()})
		await capture("03-fall-%03d" % ctl.completed_intervals)
	ctl.settle_for_pause()
	return check(peak>0,"Detached structure after severing")
