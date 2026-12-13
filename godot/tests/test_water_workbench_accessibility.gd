extends "res://tests/test_workbench_maintenance_layout.gd"

# Reuse the existing real Workbench layout/pointer/framebuffer apparatus. This
# observes ordinary controls before and after a coastal-scene/flyer transition;
# it does not qualify any outstanding PixelBoats or PixelFlyers programme.
func water_bounds(label: String) -> void:
	await frames(12)
	var viewport: Rect2 = root.get_visible_rect()
	var button: Button = bench.workspace_layout._buttons.get("Water Lab…")
	var performance: Label = bench._performance
	check(button != null and button.is_visible_in_tree(),label+" Water Lab visible")
	if button == null: return
	check(viewport.encloses(button.get_global_rect()) and button.size.x > 0 and button.size.y > 0,label+" Water Lab lies within actual viewport")
	check(performance.is_visible_in_tree() and viewport.encloses(performance.get_global_rect()),label+" performance lies within actual viewport")
	check(performance.get_visible_line_count() >= performance.get_line_count(),label+" performance lines are not clipped")
	check(performance.text.contains("FPS") and performance.text.contains("frame") \
		and performance.text.contains("native-phased") and performance.text.contains("workers"),label+" actual performance counters remain available")
	metrics[label] = {"viewport":str(viewport),"water_button":str(button.get_global_rect()),
		"performance":str(performance.get_global_rect()),"performance_lines":performance.get_line_count(),
		"visible_lines":performance.get_visible_line_count(),"text":performance.text,
		"generation":host.latest_snapshot.render_world_generation,"actors":bench.applied.actors.size()}
	await pointer(button)
	check(bench.water_lab.window.visible,label+" actual pointer opens Water controls")
	bench.water_lab.window.hide()
	await frames(3)
	await capture(label)


func run() -> void:
	root.size = Vector2i(1280,720)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	if not await until(func() -> bool: return is_instance_valid(host.shared_workbench),"ordinary Workbench mounted"):
		finish(); return
	bench = host.shared_workbench
	if not await until(settled,"initial native owner") or not await install_fixture():
		finish(); return
	await pointer(bench.workspace_layout.collapse_button)
	check(bench.workspace_layout.collapsed,"real pointer collapses the control shelf")
	await water_bounds("water-vehicle-collapsed")
	root.size = Vector2i(960,640)
	await water_bounds("water-vehicle-compact")
	root.size = Vector2i(1280,720)
	var previous: int = host.latest_snapshot.render_world_generation
	check(bench.water_spray.stage_water_profile(6),"stage existing Fast Lip before coastal scene")
	if check(bench.load_water_comparison("coast-006"),"load existing authored coastal comparison"):
		if not await until(func() -> bool: return settled() and host.latest_snapshot.render_world_generation != previous,"coastal native World installed"):
			finish(); return
		check(bench.place(Setup.Fleet.stable_id(0),Vector2(900,620)),"place existing fleet actor in coastal World")
		if not await until(settled,"coastal actor owner acknowledged"):
			finish(); return
		check(bench.applied.actors.size() == 1,"coastal World retains the placed ordinary vehicle")
		check(bench.workspace_layout.collapsed,"scene replacement preserves collapsed preference")
		bench._zoom = 1
		bench._set_view(Vector2(660,520),Vector2i(480,270))
		await water_bounds("water-coast-vehicle-collapsed")
	host.queue_free()
	await frames(2)
	finish()
