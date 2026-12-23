extends "res://tests/test_workbench_session_lifetime.gd"

# Evaluator launchers pass --lighting. With Vulkan the Workbench opens lit; without
# it the plain picture is named on screen, never passed off as the lit one.
# --require-vulkan turns the second outcome into a failure for the Vulkan gate.
func exercise() -> bool:
	if not await until(paused_publication,"ready"): return false
	var driver := RenderingServer.get_current_rendering_driver_name()
	var vulkan := RenderingServer.get_rendering_device() != null # any device that can light
	print("LIT_START ",JSON.stringify({"driver":driver,"adapter":RenderingServer.get_video_adapter_name(),"vulkan":vulkan}))
	if "--require-vulkan" in OS.get_cmdline_user_args() and not check(vulkan and driver=="vulkan","Vulkan really runs / "+driver): return false
	check(ui.lighting.values.on,"the launcher's request is the starting choice")
	if vulkan:
		check(ui.lighting._on.button_pressed and str(ui.lighting._state.text).begins_with("Running on"),"lit from the first picture")
		ui.lighting.change("on",false)
		check(not ui.lighting._on.button_pressed,"lighting can be switched off")
		ui.lighting.change("on",true)
		check(ui.lighting._on.button_pressed,"and on again")
		check(is_instance_valid(ui.lighting.notice) == (driver!="vulkan"),"another driver is named on screen, Vulkan needs no notice")
	else:
		var notice: Control = ui.lighting.notice
		check(not ui.lighting._on.button_pressed and is_instance_valid(notice) and notice.is_visible_in_tree()
			and "lighting is off" in notice.get_child(0).text,"missing Vulkan is said on screen")
	if not check(ui.toggle_pause(),"play") or not await advance("play with the chosen picture",30): return false
	return check(ui.toggle_pause(),"pause") and await until(paused_publication,"settled")
