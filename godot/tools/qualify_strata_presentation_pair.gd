extends "res://tools/qualify_workbench_strata4.gd"

# Original install/reopen/history/import remain unchanged. Compare profiles
# before editing, with exact native readback and camera identity.
func capture(label: String) -> Image:
	if label == "gallery-classic":
		check(strata.set_atmosphere_settings({"paused":true}),"matched static atmosphere paused")
		strata.reset_atmosphere_phase()
		wb._camera.select(2)
		wb.set_camera(2)
		await settle()
		var hashes: Dictionary = await all_native_hashes()
		var profiles: Array[Dictionary] = []
		for profile: String in ["classic","diorama"]:
			check(strata.select_optics_profile(profile),"matched profile "+profile)
			if profile == "diorama":
				check(strata.set_plane_optics("scripted",{"depth":1.3}),"explicit Diorama Rear 1.3")
			await settle()
			var camera := {"origin":[host.camera_origin.x,host.camera_origin.y],
				"view_size":[host.current_view_size.x,host.current_view_size.y],
				"content":str(host.view_content_rect())}
			var before: Dictionary = strata.presenter.diagnostics()
			var snapshots: int = strata.layer_owner.stats().native_snapshot_calls
			var intervals: Array[int] = []
			var previous: int = Time.get_ticks_usec()
			for index: int in range(45):
				await process_frame
				await RenderingServer.frame_post_draw
				var now: int = Time.get_ticks_usec()
				intervals.append(now-previous)
				previous = now
			var after: Dictionary = strata.presenter.diagnostics()
			check(before.full_rg8_uploads == after.full_rg8_uploads,"static window makes no new uploads")
			check(strata.layer_owner.stats().native_snapshot_calls == snapshots,"static window makes no native captures")
			check(camera.origin == [host.camera_origin.x,host.camera_origin.y] and
				camera.view_size == [host.current_view_size.x,host.current_view_size.y],"matched camera stays exact")
			var frame: Image = await super.capture("matched-"+profile)
			var current_hashes: Dictionary = await all_native_hashes()
			check(current_hashes == hashes,"optical window retains all four native planes")
			profiles.append({"profile":profile,"camera":camera,"plane_native_hashes":current_hashes,
				"frame_intervals_usec":intervals,"geometry_writes":after.geometry_writes-before.geometry_writes,
				"geometry_skips":after.geometry_skips-before.geometry_skips,
				"geometry_sync_usec":after.geometry_sync_usec-before.geometry_sync_usec,
				"framebuffer_sha256":digest(frame.get_data()) if frame != null else "",
				"godot_memory_bytes":Performance.get_monitor(Performance.MEMORY_STATIC)})
		record.matched_profiles = profiles
		check(strata.select_optics_profile("classic"),"restore original Classic qualification")
	return await super.capture(label)
