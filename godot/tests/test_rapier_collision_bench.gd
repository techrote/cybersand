extends SceneTree
const Bench = preload("res://rapier_collision_bench.tscn")
const LEASES: StringName = &"_cybersand_physics_space_leases_v1"
var checks: int = 0
var failures: Array[String] = []
var observations: Array[Dictionary] = []
var captures: Array[String] = []
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label); push_error("COLLISION_BENCH: "+label)
func run() -> void:
	root.size = Vector2i(1920,1080)
	var scene = Bench.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	for mode: int in range(4):
		check(scene.select_mode(mode),"authored collision specimen admits")
		var initial: Dictionary = scene.status()
		check(initial.scene_operational and initial.step==0 and initial.completed_trace.size()==1,"no hidden preparation step")
		check(not initial.collision_observation.executed,"unexecuted collision never reported as an outcome")
		check(not scene.select_mode(9) and scene.status().generation==initial.generation,"invalid picker preserves active assembly")
		var original: Dictionary = initial.duplicate(true)
		for tick: int in range(8):
			check(scene.step_once().get("accepted",false),"one authored physical turn completes")
			var current: Dictionary = scene.status()
			check(current.step==tick+1 and current.completed_trace.size()==tick+2,"one step and one bounded trace row")
			var values: PackedFloat64Array = current.observation.states
			check(current.observation.body_ids==PackedInt64Array([101,202]) and values.size()==20,"exact admitted roster")
			for slot: int in range(2):
				var id: int = 101 if slot==0 else 202
				var body: RigidBody2D = scene._candidate._bodies[id]
				var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
				var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
				check(Vector2(values[slot*10],values[slot*10+1])==pose.origin,"picture and recorded position use completed server values")
				check(Vector2(values[slot*10+3],values[slot*10+4])==velocity,"recorded velocity uses completed server values")
			for value: float in values: check(is_finite(value),"completed value is finite")
			check(initial==original,"earlier detached owner report remains immutable")
			if tick==0:
				if mode==0:
					# The deferred default startup must not replace an explicitly
					# admitted, already stepped assembly on the first frame yield.
					# Exercise this boundary even without graphical captures.
					await process_frame
					var after_startup: Dictionary = scene.status()
					check(after_startup.generation==current.generation and after_startup.step==current.step
						and after_startup.completed_trace==current.completed_trace,
						"deferred startup preserves explicit generation and completed progression")
				var crossing: Dictionary = scene.collision_observation()
				check(crossing.executed,"completed collision has explicit observed outcome")
				if mode==3: check(crossing.predicate_met,"true near miss does not manufacture a response")
				var capture: String = OS.get_environment("CYBERSAND_PRODUCTION_CAPTURE")
				if not capture.is_empty() and DisplayServer.get_name()!="headless":
					await process_frame
					await RenderingServer.frame_post_draw
					DirAccess.make_dir_recursive_absolute(capture)
					var path: String = capture.path_join("collision-bench-%d.png" % mode)
					check(root.get_texture().get_image().save_png(path)==OK,"actual collision frame captured")
					captures.append(path)
		check(not scene.step_once().get("accepted",true) and scene.status().step==8,"eight-turn playback bound has no extra step")
		if mode==1: check(scene.collision_observation().predicate_met,"retained fast-box fixed-wall positive control")
		var record: Dictionary = scene.record_observation("automated functional fixture; no physical owner verdict")
		check(record.ok,"owner can record actual result without a compiler or Python")
		if record.ok:
			var payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(record.path))
			check(payload.step==8 and payload.completed_trace.size()==9 and payload.owner_physical_acceptance==false,"record preserves bounded actual trajectory and acceptance boundary")
			check(payload.collision_observation.predicate_met==scene.collision_observation().predicate_met,"failed physical predicates are not relabeled in saved reports")
			DirAccess.remove_absolute(record.path)
		observations.append(scene.status())
		await process_frame
		scene._retry_retirements()
	await process_frame
	for node: Node in scene.find_children("*","Button",true,false):
		var rect: Rect2 = node.get_global_rect()
		check(rect.position.x>=0 and rect.end.x<=1920 and rect.end.y<=1080,"controls fit owner viewport: "+node.text)
	scene.free()
	for tick: int in range(4): await process_frame
	# Consume the same retirement handoff through a fresh production scene.
	var successor = Bench.instantiate()
	root.add_child(successor)
	successor.set_physics_process(false)
	await process_frame
	successor._retry_retirements()
	check(successor.retirement_rows().is_empty(),"fresh scene completes all prior resource custody")
	successor.free()
	for tick: int in range(4): await process_frame
	check(get_meta(LEASES,{}).is_empty(),"all collision bench leases retire")
	print("RAPIER_COLLISION_BENCH ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"observations":observations,"captures":captures,"display":DisplayServer.get_name(),
		"scope":"Scene operation, true near-miss control, exact observation, bounded recording and retirement. Other collision predicates are exploratory and individually retained."}))
	quit(0 if failures.is_empty() else 1)
