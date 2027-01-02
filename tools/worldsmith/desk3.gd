extends "desk2.gd"
## The pages of Worldsmith III on the finished maps, by pointer and the same buttons. -- OUT
const Runs := preload("res://scripts/worldsmith/runs.gd")


func chosen(title: String) -> Dictionary: return wb.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.title == title and g.parent.is_empty())[0]


func load_(id: String) -> void:
	wb.ensure_strata().load_document(Maps.make(Maps.read(id),wb._liquids.bridge.default_liquid_policy()))
	while wb.busy() or wb._pending_request_serial != 0: await process_frame
	await frames(10)


func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	set_meta("cybersand_feature","shared_workbench")
	var host: Node = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	while host.shared_workbench == null or host.latest_snapshot == null or host.shared_workbench.applied.is_empty() or host.shared_workbench.busy(true): await process_frame
	wb = host.shared_workbench
	while not host.paused:
		wb.toggle_pause()
		await process_frame
	await load_("verdigris-shaft")
	wb.lighting.change("on",true)
	wb.open_worldsmith()
	smith = wb.worldsmith
	wb._select_camera_mode(0)
	wb._set_view(Vector2(600,120),Vector2i(480,270))
	smith.show_page("select")
	smith.parts_list.choose([chosen("Falling main").id])
	await shot("1-select")
	smith.parts_list.rework()
	smith._process(0.3)
	var lay: RefCounted = smith.layout
	sweep([lay.points[1],lay.points[1]+Vector2i(0,30),lay.points[1]+Vector2i(0,64)])
	smith._process(0.3)
	await shot("2-rework")
	smith.cancel()
	smith.parts_list.choose([chosen("Gallery 2").id])
	smith.parts_list.restyle()
	smith.use_palette("Bone and hazard")
	smith._process(0.3)
	await shot("3-palette")
	smith.cancel()
	smith.show_page("shelf")
	smith._ui.made.select(1)
	smith._ui.does.select(smith.DOES.find("is laid in runs")+1)
	smith._list()
	for i: int in smith._ui.items.item_count: if smith._ui.items.get_item_metadata(i).title == "Water main, strapped": smith._ui.items.select(i)
	smith._describe_entry()
	await shot("4-shelf")
	wb._set_view(Vector2(120,200),Vector2i(480,270))
	smith.show_page("check")
	smith.checks.inspect(Rect2i(140,240,300,160))
	smith.checks.pick(0)
	await shot("5-check")
	await load_("rootlight-labyrinth")
	wb._set_view(Vector2(880,440),Vector2i(480,270))
	smith.set_expert(true)
	smith.show_page("brush")
	smith.brushes.choose("roots")
	await frames(12)
	sweep(between(Vector2i(1060,560),Vector2i(1300,486)))
	smith.brushes.add_layer("moss")
	smith.brushes.add_layer("curtain")
	smith.brushes.shape("width","Thins out")
	smith.brushes.process(0.3)
	smith.brushes.show_four()
	smith.brushes._ui.bend.button_pressed = true
	smith.brushes._ui.bend.pressed.emit()
	smith._process(0.3)
	await shot("6-brush")
	smith.set_expert(false)
	quit(0)
