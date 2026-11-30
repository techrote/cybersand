extends SceneTree

# Real Compatibility renderer and production launcher; no synthetic UI image.
var host: Control
var directory := ""
var failures: Array[String] = []
var captures: Array = []

func _initialize() -> void: run.call_deferred()

func capture(viewport: Viewport, label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if image==null or image.is_empty():
		failures.append("No rendered image: "+label)
		return
	var colors := {}
	for y: int in range(0,image.get_height(),12):
		for x: int in range(0,image.get_width(),12): colors[image.get_pixel(x,y).to_rgba32()] = true
	if colors.size()<16: failures.append("Rendered image lacks expected UI/material variety: "+label)
	var path := directory.path_join(label+".png")
	if image.save_png(path)!=OK: failures.append("Could not retain rendered image: "+label)
	captures.append({"name":label,"width":image.get_width(),"height":image.get_height(),"sampled_colors":colors.size(),"sha256":FileAccess.get_sha256(path)})

func run() -> void:
	directory = OS.get_environment("PIXELFLYERS_RENDERED_EVIDENCE")
	if directory.is_empty() or DisplayServer.get_name()=="headless":
		push_error("Rendered qualification requires a real display and explicit output directory.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(directory)
	root.size = Vector2i(1920,1080)
	root.gui_embed_subwindows = true
	if change_scene_to_file("res://feature_launcher.tscn")!=OK:
		failures.append("Production launcher failed")
	else:
		var deadline := Time.get_ticks_msec()+90000
		var installed := false
		while Time.get_ticks_msec()<deadline:
			host = root.get_node_or_null("Main")
			if host!=null and host.shared_workbench!=null and not host.shared_workbench.applied.is_empty() and not host.shared_workbench.busy() and host._physical_terrain_ready:
				installed = true
				break
			await process_frame
		if not installed:
			failures.append("Production PixelFlyers installation did not complete")
		else:
			await capture(root,"flight-depot")
			host.shared_workbench.pixel_flight.open()
			var lab = host.shared_workbench.pixel_flight.panel
			if not lab.visible: failures.append("Flight Lab did not open")
			for tab: int in range(lab.tabs.get_tab_count()):
				lab.tabs.current_tab = tab
				lab.refresh()
				await capture(lab,"lab-%d" % tab)
	await finish()

func finish() -> void:
	var context := {"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),"vendor":RenderingServer.get_video_adapter_vendor(),"engine":Engine.get_version_info().string}
	if is_instance_valid(host):
		var worker = host.simulation_worker
		host.queue_free()
		await process_frame
		await process_frame
		if worker._thread.is_started(): failures.append("Native worker remained after renderer teardown")
	var native_name := "cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"
	var result := {"schema":"pixelflyers-rendered-application-v1","source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+native_name),"context":context,"passed":failures.is_empty() and captures.size()==6,"failures":failures,"captures":captures,"scope":"Actual production launcher and five Flight Lab tabs rendered; owner physical playability remains HOLD."}
	var file := FileAccess.open(directory.path_join("receipt.json"),FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify(result,"\t")); file.close()
	print("PIXELFLYERS_RENDERED_RESULT "+JSON.stringify(result))
	quit(0 if bool(result.passed) else 1)
