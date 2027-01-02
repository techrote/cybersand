extends "look.gd"
## The construction pages in use, photographed as a person sees them. Everything is done with the
## pointer and the same buttons. -- OUT
const Workshop = preload("res://scripts/workbench_setup.gd")
var smith: Control
var wb: Control
var out := ""


func shot(name_: String) -> void:
	await frames(34)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+"/"+name_+".png")
	print("LOOK ",name_)


func hand(kind: InputEventMouse, cell: Vector2i) -> void:
	kind.position = smith.overlay.to_screen(Vector2(cell)+Vector2(0.5,0.5))
	wb._world_input(kind)


func move(cell: Vector2i) -> void:
	hand(InputEventMouseMotion.new(),cell)
	smith._process(0.01)


func press(cell: Vector2i, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	hand(event,cell)


func sweep(path: Array, let_go := true) -> void:
	press(path[0],true)
	for p: Vector2i in path.slice(1): move(p)
	if let_go: press(path[-1],false)


func between(a: Vector2i, b: Vector2i) -> Array: return range(0,25).map(func(i: int) -> Vector2i: return Vector2i(Vector2(a).lerp(b,i/24.0)))


func settled() -> void:
	smith._process(0.01)
	smith.place_now()
	while wb.paint_editor.busy(): await process_frame
	await frames(3)


func pick(title: String) -> void:
	smith.show_page("shelf")
	for i: int in smith._ui.items.item_count: if smith._ui.items.get_item_metadata(i).title == title: smith._ui.items.select(i)
	smith._describe_entry()
	smith.place_entry()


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
	var setup: Dictionary = Workshop.fresh(wb._liquids.bridge.default_liquid_policy(),Vector2i(1024,576))
	setup.edits = [[0,0,1024,576,40 | 17 << 16],[24,24,976,500,0],[24,300,220,30,40 | 17 << 16],[700,360,300,164,40 | 17 << 16]]
	var doc := Document.default_document(Vector2i(1024,576))
	doc.presentation.enabled = true
	for plane: Dictionary in doc.planes: if plane.id == "background": plane.rectangles = [[0,0,1024,576,58 | 4 << 16]]
	wb.ensure_strata().load_document({"setup":setup,"document":Document.canonical(doc)})
	while wb.busy() or wb._pending_request_serial != 0: await process_frame
	wb.lighting.change("on",true)
	wb.ensure_strata().set_scenery({"lights":CyberLightFixtures.canonical([Vector2(260,60),Vector2(700,80),Vector2(300,420)].map(func(p: Vector2) -> Dictionary: return CyberLightFixtures.fresh("spot",p).merged({"spread":360.0,"reach":520.0,"strength":2.4,"falloff":0.5,"soft":0.5,"shadows":false},true)))})
	wb.open_worldsmith()
	smith = wb.worldsmith
	wb._select_camera_mode(0)
	wb._set_view(Vector2(0,0),Vector2i(760,428))
	await frames(10)
	pick("Root passage")
	smith.layout._ui.run.pressed.emit()
	sweep([Vector2i(70,90),Vector2i(300,92),Vector2i(470,92),Vector2i(560,92)])
	sweep([smith.layout.points[-1],Vector2i(560,180),Vector2i(560,270)],false)
	await shot("1-run-drawing")
	press(Vector2i(560,270),false)
	smith._process(0.3)
	await shot("2-run-in-hand")
	await settled()
	smith._ui.piece.pressed.emit()
	smith.parts_list.at(Vector2i(300,62),0)
	smith.parts_list.at(Vector2i(300,62),0)
	await shot("3-pieces")
	smith.show_page("brush")
	smith.brushes.choose("curtain")
	sweep(between(Vector2i(40,335),Vector2i(240,335)))
	smith.brushes.show_four()
	await shot("4-brush")
	await settled()
	pick("Hanging carrier")
	smith.corner = Vector2i(600,290)
	smith.pin_at(Vector2i(610,200))
	smith._process(0.3)
	await shot("5-mechanism")
	await settled()
	smith.show_page("check")
	smith.checks.shows.bodies = true
	smith.checks.inspect(Rect2i(540,180,220,200))
	smith.checks.pick(0)
	await shot("6-check")
	smith.show_page("try")
	smith.variants.pin("A")
	smith.parts_list.turn(wb.applied.assemblies[-1].id,0,1.0)
	while wb.paint_editor.busy(): await process_frame
	smith.show_page("try")
	smith.variants.pin("B")
	smith.variants.add_act({"kind":"cut","id":wb.applied.assemblies[-1].ties[0]})
	smith.variants.plan.after = 120
	smith.variants.measure(["A","B"])
	while not smith.variants._trying.is_empty() or not smith.variants._queue.is_empty(): await process_frame
	await shot("7-measured")
	quit(0)
