extends SceneTree

const Clock = preload("res://scripts/persistent_area_clock.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads",1)
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks+=1
	if not ok:
		failures.append(label)
		push_error("GEN006_EXPEDITION_LAUNCHER: "+label)
	return ok

func until(predicate: Callable,label: String,timeout: int=180000) -> bool:
	var deadline := Time.get_ticks_msec()+timeout
	while not predicate.call() and Time.get_ticks_msec()<deadline: await process_frame
	return check(predicate.call(),label)

func click_label(prefix: String) -> bool:
	for node: Node in current_scene.find_children("*","Button",true,false):
		var button: Button=node
		if not button.text.begins_with(prefix): continue
		if not check(button.is_visible_in_tree() and not button.disabled,"discoverable enabled menu button: "+prefix): return false
		# The launcher may extend below a 720p viewport as feature rows are added.
		var scroll := button.get_parent().get_parent() as ScrollContainer
		if not check(scroll != null, "feature list scroll container"): return false
		scroll.ensure_control_visible(button)
		await process_frame
		var point := button.get_global_rect().get_center()
		if not check(scroll.get_global_rect().has_point(point) and root.get_visible_rect().has_point(point),
			"menu button center visible after scrolling: "+prefix): return false
		if DisplayServer.get_name()=="headless":
			button.pressed.emit()
		else:
			var motion := InputEventMouseMotion.new()
			motion.position=point
			motion.global_position=point
			root.push_input(motion,true)
			await process_frame
			for down: bool in [true,false]:
				var event := InputEventMouseButton.new()
				event.position=point
				event.global_position=point
				event.button_index=MOUSE_BUTTON_LEFT
				event.pressed=down
				root.push_input(event,true)
		return true
	return check(false,"missing actual menu button: "+prefix)

func exercise() -> void:
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1280,720)
	if not check("--persistent-start-paused" in OS.get_cmdline_user_args() and not "--persistent-expedition" in OS.get_cmdline_user_args(),
		"menu qualification selects expedition without CLI profile flag"): return
	if not check(change_scene_to_file("res://feature_launcher.tscn")==OK,"real launcher opens"): return
	if not await until(func() -> bool: return current_scene!=null and current_scene.scene_file_path=="res://feature_launcher.tscn","launcher ready"): return
	await process_frame
	if not await click_label("Persistent expedition —"): return
	if not await until(func() -> bool: return current_scene!=null and current_scene.scene_file_path=="res://persistent_expedition.tscn","actual expedition scene reached"): return
	var host: Control=current_scene
	var controller: Node=host.persistent_areas
	if not await until(func() -> bool: return controller!=null and controller.active_ready and not controller.busy,"real seven-area native profile opens"): return
	if not check(controller.manifest.profile_id==Clock.EXPEDITION_PROFILE_ID and controller.manifest.areas.size()==7
		and controller.panel._area_buttons.size()==7 and host.paused,"native expedition identity and seven actual controls"): return
	var first_path: String=controller.profile_path
	var first_session: String=controller.manifest.session_id
	# Hover does not synchronously create native work or override explicit intent.
	controller.request_hover_prefetch("b")
	check(controller._hover_intent=="b" and controller._prefetch_intent=="" and not controller._prefetch_busy,
		"actual controller records only a transient hover hint")
	controller.clear_hover_prefetch("b")
	check(controller._hover_intent=="" and controller._hover_due_msec==0,"leaving clears actual hover hint")
	if not check(host.request_persistent_exit("launcher"),"expedition uses accepted durable exit"): return
	if not await until(func() -> bool: return current_scene!=null and current_scene.scene_file_path=="res://feature_launcher.tscn","expedition save and menu"): return
	await process_frame
	if not await click_label("Persistent areas —"): return
	if not await until(func() -> bool: return current_scene!=null and current_scene.scene_file_path=="res://persistent_areas.tscn","actual legacy scene reached"): return
	host=current_scene
	controller=host.persistent_areas
	if not await until(func() -> bool: return controller!=null and controller.active_ready and not controller.busy,"real legacy native profile opens"): return
	check(controller.manifest.profile_id=="gen006-three-areas-v1" and controller.manifest.areas.size()==3
		and controller.panel._area_buttons.size()==3 and controller.profile_path!=first_path
		and controller.manifest.session_id!=first_session,"legacy three-area identity and directory remain separate")
	if not check(host.request_persistent_exit("launcher"),"legacy durable exit admitted"): return
	await until(func() -> bool: return current_scene!=null and current_scene.scene_file_path=="res://feature_launcher.tscn","legacy save and menu")

func run() -> void:
	await exercise()
	print("GEN006_EXPEDITION_LAUNCHER checks=",checks," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
