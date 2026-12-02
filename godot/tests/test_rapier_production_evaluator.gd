extends SceneTree
var checks: int = 0
var failures: Array[String] = []
var modes: Array[Dictionary] = []
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label); push_error(label)
func run() -> void:
	root.size = Vector2i(1920,1080)
	var scene = load("res://rapier_continuity.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.set_paused(true)
	for mode: int in range(4):
		check(scene.select_mode(mode),"admit authored continuity mode %d" % mode)
		for tick: int in range(90): check(scene.step_once().get("accepted",false),"completed bench step")
		var before: int = scene.status().total_steps
		check(scene.command("impulse").get("accepted",false),"bench retains impulse")
		check(not scene.capture_state().get("ok",true),"bench refuses capture with pending impulse")
		check(scene.status().total_steps==before,"capture refusal has no hidden step")
		check(scene.step_once().get("accepted",false),"pending impulse completes")
		check(scene.capture_state().get("ok",false),"completed supported capture")
		var generation: int = scene.status().generation
		before = scene.status().total_steps
		check(scene.reconstruct().get("ok",false),"private preparation and activation")
		check(scene.status().generation>generation and scene.status().step==0,"reconstruction establishes fresh unstepped owner")
		check(scene.status().total_steps==before,"reconstruction has no hidden integration")
		check(scene.step_once().get("accepted",false),"reconstructed body continues")
		check(scene.capture_state().get("ok",false),"capture before deliberate stale replacement")
		check(scene.step_once().get("accepted",false),"advance makes captured frontier stale")
		generation = scene.status().generation
		check(not scene.reconstruct().get("ok",true),"stale GUI capture refuses")
		check(scene.status().generation==generation and scene.step_once().get("accepted",false),"failed GUI replacement preserves active assembly")
		if mode==0:
			check(scene.command("impulse").get("accepted",false),"retain effect before attempted split")
			check(not scene.structural_change("split").get("ok",true),"structural GUI refuses pending effect")
			check(scene.step_once().get("accepted",false),"refused split preserves pending effect")
			check(scene.structural_change("split").get("ok",false),"GUI admits bounded free-body split")
			check(scene.status().observations.body_ids==PackedInt64Array([102,103]),"split publishes both real fragment identities")
			check(scene.step_once().get("accepted",false),"split fragments continue physically")
		elif mode==1:
			check(scene.structural_change("spring").get("ok",false),"GUI replaces pin with actual spring")
			check(scene.step_once().get("accepted",false),"replacement spring executes")
			check(scene.structural_change("release").get("ok",false),"GUI releases actual constraints")
			check(scene.step_once().get("accepted",false),"released body continues physically")
		modes.append(scene.status())
	await process_frame
	for node: Node in scene.find_children("*","Button",true,false):
		var rect: Rect2 = node.get_global_rect()
		check(rect.position.x>=0 and rect.end.x<=1920 and rect.end.y<=1080,"owner controls fit target viewport: "+node.text)
	var capture: String = OS.get_environment("CYBERSAND_PRODUCTION_CAPTURE")
	if not capture.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(capture)
		check(root.get_texture().get_image().save_png(capture.path_join("continuity-bench.png"))==OK,"actual rendered bench captured")
	scene.free()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"bench retires every owned space")
	print("RAPIER_PRODUCTION_EVALUATOR_TEST ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,"modes":modes,"display":DisplayServer.get_name()}))
	quit(0 if failures.is_empty() else 1)
