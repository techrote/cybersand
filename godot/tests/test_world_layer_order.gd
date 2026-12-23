extends SceneTree
# Back to front in the World view: World and rear planes, material glow, material relief, actor overlays and labels.
# Headless, so a plain rectangle stands in for the Vulkan relief pass; tools/material_render/order.py checks the pixels.
var failures := 0
var checks := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error(what); print("FAIL ",what)
func run() -> void:
	set_meta("cybersand_feature","shared_workbench")
	var host: Control = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	var wb: Control
	var deadline := Time.get_ticks_msec()+60000
	while (wb == null or host.latest_snapshot == null or wb.applied.is_empty() or wb.busy(true)) and Time.get_ticks_msec() < deadline:
		await process_frame
		wb = host.shared_workbench
	check(wb != null and not wb.applied.is_empty(),"Workbench opens")
	var view: Control = host.world_view
	var glow: Control = host.glow_overlay
	check(host.material_relief == null,"lighting is off until it is asked for")
	check(host.world_layer_fault().is_empty(),"the opened Workbench keeps the order: "+host.world_layer_fault())
	for layer: String in host.WORLD_FOREGROUND: check(view.get_node_or_null(layer) != null,"the World view has "+layer)
	var planes: Control = view.get_node_or_null("WorkbenchStrataPresentation")
	if planes != null: check(planes.get_index() < glow.get_index(),"rear planes are under the glow")
	# Mounted last, as the real pass is, then put in its place.
	var stand_in := ColorRect.new()
	stand_in.name = "MaterialRelief"
	view.add_child(stand_in)
	host.material_relief = stand_in
	check(not host.world_layer_fault().is_empty(),"relief over the actors is reported")
	host.order_world_layers()
	check(host.world_layer_fault().is_empty() and stand_in.get_index() == glow.get_index()+1,"relief sits directly over the glow")
	var settled := view.get_children()
	host.order_world_layers()
	check(settled == view.get_children(),"ordering twice moves nothing")
	view.move_child(stand_in,0)
	check(not host.world_layer_fault().is_empty(),"relief under the glow is reported")
	host.order_world_layers()
	check(settled == view.get_children(),"relief returns from below the glow")
	view.move_child(glow,-1)
	check(not host.world_layer_fault().is_empty(),"glow over the actors is reported")
	host.order_world_layers()
	check(settled == view.get_children(),"glow returns from the top")
	# The scene grade of the older showcases reorders the same view; both must survive it.
	var grade: Control = host.blacksite_nine_presentation.grade_overlay
	view.move_child(grade,-1)
	for layer: String in ["ActorPrototypeOverlay","UsableOverlay","PhysicalActorOverlay","BrushPreview"]:
		if view.has_node(layer): view.move_child(view.get_node(layer),-1)
	check(host.world_layer_fault().is_empty(),"the scene grade keeps the order: "+host.world_layer_fault())
	host.order_world_layers()
	check(grade.get_index() > stand_in.get_index() and grade.get_index() < host.physical_actor_overlay.get_index(),"the scene grade stays between lighting and actors")
	# The boat's Water composition is a child of the actor overlay, drawn just before it: still over the relief.
	var overlay: Control = host.physical_actor_overlay
	var picture := ImageTexture.create_from_image(Image.create_empty(8,8,false,Image.FORMAT_RG8))
	overlay.set_water_composition({"enabled":true,"current_texture":picture,"previous_texture":picture,"world_size":Vector2i(8,8)})
	check(overlay._water_layer.get_parent() == overlay and overlay._water_layer.show_behind_parent and overlay._water_layer.z_index == 0 and host.world_layer_fault().is_empty(),"Water composition belongs to the actor layer")
	overlay.set_water_composition({})
	check(not host.blacksite_nine_presentation.launch_grey() and not host.showcase_presentation.launch() and host.pending_microscenario_apply.is_empty(),"standalone scenes cannot replace a Workbench map")
	print("world layer order: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
