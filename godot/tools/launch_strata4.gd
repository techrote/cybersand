extends SceneTree

## Direct explicit scene launch through the ordinary Main/Workbench host.
## This is not a second editor, renderer, native owner, or persistence format.
const Gallery = preload("res://scripts/depth/strata_worldgen_scenes.gd")
const Districts = preload("res://scripts/depth/strata_native_districts.gd")
var host: Control
var wb: Control

func _initialize() -> void:
	run.call_deferred()

func wait_for(predicate: Callable, limit_ms: int) -> bool:
	var deadline := Time.get_ticks_msec()+limit_ms
	while Time.get_ticks_msec()<deadline:
		if predicate.call(): return true
		if host != null and host.simulation_worker.has_failed(): return false
		await process_frame
	return predicate.call()

func idle() -> bool:
	return wb != null and not wb.applied.is_empty() and not wb.busy() and host.pending_microscenario_apply.is_empty() and not host.simulation_worker.paint_state().busy

func refuse(message: String) -> void:
	push_error("STRATA_DIRECT_LAUNCH: "+message)
	quit(1)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<2 or args[0]!="--scene":
		refuse("Explicit --scene ID required."); return
	var id: String = args[1]
	if id not in Gallery.ids() and id not in Districts.ids():
		refuse("Unregistered scene "+id); return
	var smoke := "--smoke" in args
	var native := "--native-hierarchy" in args
	if native and (id not in Districts.ids() or not Districts.native_sampler_available()):
		refuse("Explicit source-built native hierarchy is unavailable for this scene."); return
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	for control: SpinBox in host.shared_workbench._extent: control.value=512
	wb=host.shared_workbench
	if not await wait_for(idle,180000):
		refuse("Ordinary Workbench bootstrap failed."); return
	var strata: Node = wb.ensure_strata()
	if native:
		var options := Districts.defaults(id)
		options.native_sampler = true
		var review: Dictionary = strata.preview_native_worldgen(id,options)
		if review.has("error"):
			refuse(str(review.error)); return
		for region: Dictionary in review.manifest.regions:
			if region.sampler != "strata_district-v1":
				refuse("Wrong sampler in reviewed native proposal."); return
		if not strata.commit_native_worldgen(str(review.token)):
			refuse(str(wb.message)); return
	elif not strata.load_demo(id):
		refuse(str(wb.message)); return
	if not await wait_for(func() -> bool: return idle() and strata.has_document() and host.physical_actor_session!=null,180000):
		refuse("Four-plane scene admission failed: "+str(wb.message)); return
	var meta := Districts.metadata(id) if id in Districts.ids() else Gallery.metadata(id)
	var owners: Dictionary = strata.layer_owner.stats()
	if Array(strata.document().extent)!=meta.extent or owners.native_world_count!=3 or owners.owns_play_world or not host.paused:
		refuse("Wrong native ownership or authored extent."); return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image==null or image.is_empty():
		refuse("Actual framebuffer missing."); return
	print("STRATA_DIRECT_LAUNCH_READY ",JSON.stringify({"id":id,"extent":meta.extent,"pixels":[image.get_width(),image.get_height()],"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"native_sampler":native}))
	if smoke: quit()
