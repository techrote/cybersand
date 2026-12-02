extends "res://tests/test_workbench_workspace_layout.gd"

# Optional graphical owner-guide capture. The base apparatus retains its exact
# before/after native fixture and full layout checks. This adds combined overlay
# states without changing any simulation, publication or save implementation.
func exercise_layout() -> void:
	var layout: Variant = bench.get("workspace_layout")
	var graph: Variant = bench.get("netgraph")
	if not check(is_instance_valid(layout) and is_instance_valid(graph),
			"integrated workspace and netgraph are present for owner capture"):
		return
	var authored_before: Dictionary = bench.applied.duplicate(true)
	var native_before: Dictionary = host.simulation_worker.paint_state()
	check(not graph.enabled and not layout.blueprint.enabled,
		"integrated optional displays start OFF")
	await pointer(layout.netgraph_toggle)
	await frames(90)
	check(graph.enabled and layout.netgraph_toggle.button_pressed,
		"persistent netgraph checkbox controls the mounted observer")
	await capture("after-netgraph")
	root.size = Vector2i(1280, 720)
	await frames(20)
	check(root.get_visible_rect().size == Vector2(root.size) and graph.size == Vector2(314, 79),
		"production 1280 window preserves the compact observer's actual pixel footprint")
	await capture("after-netgraph-1280")
	root.size = Vector2i(1440, 900)
	await frames(12)
	await key(KEY_F12, false, true)
	check(graph.enabled and graph.expanded,
		"Shift+F12 exposes expanded telemetry through the shared input route")
	await capture("after-netgraph-expanded")
	await key(KEY_F12, false, true)
	await pointer(layout.collapse_button)
	root.size = Vector2i(960, 640)
	await frames(20)
	check(graph.get_global_rect().end.x <= root.size.x \
		and graph.get_global_rect().end.y <= root.size.y,
		"collapsed compact netgraph remains entirely inside the viewport")
	await capture("after-netgraph-compact-window")
	await key(KEY_F1, true)
	layout.tabs.current_tab = 2
	await frames(8)
	await pointer(layout.blueprint_toggle)
	layout.tabs.current_tab = 0
	await frames(8)
	await pointer(layout.collapse_button)
	await frames(12)
	check(graph.enabled and layout.blueprint.visible,
		"optional grid and compact observer coexist without capturing input")
	await capture("after-blueprint-netgraph-compact-window")
	metrics["combined_netgraph"] = graph.diagnostic_snapshot()
	var native_after: Dictionary = host.simulation_worker.paint_state()
	check(authored_before == bench.applied \
		and native_before.get("revision") == native_after.get("revision") \
		and native_before.get("generation") == native_after.get("generation") \
		and native_before.get("tick") == native_after.get("tick"),
		"combined presentation controls leave paused native and authored state unchanged")
	await key(KEY_F12)
	check(not graph.enabled and not layout.netgraph_toggle.button_pressed,
		"F12 and persistent checkbox stay synchronized")
	layout.blueprint.set_enabled(false)
	layout.set_collapsed(false)
	root.size = Vector2i(1440, 900)
	await frames(15)
	await super.exercise_layout()
