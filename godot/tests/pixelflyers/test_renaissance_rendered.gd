extends "res://tests/pixelflyers/test_flight_rendered.gd"

# Separate gallery; the predecessor eight-frame gate is unchanged.
const Environments = preload("res://scripts/pixelflyers/environments.gd")
const ROUTES := [["alpine_soaring","pxf_zephyr"],["canyon_descent","pxf_kestrel"],
	["thermal_archipelago","pxf_pelican"],["storm_corridor","pxf_stratus"],
	["industrial_airlift","pxf_atlas"],["mountain_wave","pxf_zephyr"]]
var weather_rows: Array[Dictionary] = []

func run() -> void:
	directory = OS.get_environment("PIXELFLYERS_RENAISSANCE_EVIDENCE")
	if directory.is_empty() or DisplayServer.get_name()=="headless":
		push_error("Renaissance gallery requires a real display and explicit output directory.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(directory)
	root.size = Vector2i(1920,1080)
	root.gui_embed_subwindows = true
	if require(change_scene_to_file("res://feature_launcher.tscn")==OK,"Production launcher"):
		if await wait_for(func() -> bool:
			host = root.get_node_or_null("Main")
			return ready()
			,"Production launcher ready",90000):
			for route: Array in ROUTES:
				var id: String = route[0]
				if not await principal(id,Environments.DEFAULTS[id],route[1]): break
				var ui = host.shared_workbench
				var weather = ui.pixel_flight.weather
				var observed: Dictionary = ui.pixelflyers_snapshot().observation.get("pixelflyers",{})
				var force: Dictionary = observed.get("forces",{})
				require(weather!=null and weather.configured and weather.transport_enabled,"Shared transported weather: "+id)
				require(bool(force.get("valid",false)) and bool(observed.get("atmosphere",{}).get("shared_weather",false)),"Completed shared-air flight forces: "+id)
				require(int(principal_runs[-1].physical_steps)>=60 and int(principal_runs[-1].native_steps)>0,"Native and physical progress: "+id)
				if weather!=null:
					weather_rows.append({"environment":id,"seconds":weather.seconds,"cloud_steps":int(weather.clouds.diagnostics().steps),"force_valid":bool(force.get("valid",false))})
					require(weather.seconds>0.0 and int(weather.clouds.diagnostics().steps)>0,"Shared clock and cloud progress: "+id)
	await finish()

func finish() -> void:
	var context := {"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string}
	if is_instance_valid(host):
		var worker = host.simulation_worker
		host.queue_free()
		await process_frame
		await process_frame
		require(not worker._thread.is_started(),"Native worker retired")
	var native_name := "cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"
	var result := {"schema":"pixelflyers-renaissance-gallery-v1","source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+native_name),"context":context,
		"passed":failures.is_empty() and captures.size()==ROUTES.size() and principal_runs.size()==ROUTES.size() and weather_rows.size()==ROUTES.size(),
		"failures":failures,"captures":captures,"principal_runs":principal_runs,"weather":weather_rows,
		"scope":"Six actual launch/step/render/retirement witnesses; not long-route completion, physical owner acceptance or cargo/landing qualification."}
	var file := FileAccess.open(directory.path_join("receipt.json"),FileAccess.WRITE)
	if file!=null:
		file.store_string(JSON.stringify(result,"\t"))
		file.close()
	print("PIXELFLYERS_RENAISSANCE_RESULT "+JSON.stringify(result))
	quit(0 if bool(result.passed) else 1)
