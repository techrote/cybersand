extends "res://tests/test_cumulative_mechanical_workbench.gd"

# Scripted play. Run with -- --map=cableworks. Use the ordinary launched
# Workbench, including the initial handoff to the Breakable owner.
var session: Node
var rig: Node
var turn := 0
var initial := 0.0
var shortest := INF
var released := false
var saw_piece := false
class Driver extends Main:
	var command := {}
	func _publish_workbench_keyboard() -> void:
		if command.is_empty(): return
		_actor_input_rearm = false # Synthetic pilot owns this lease.
		var ports := {"q":false, "e":false, "s":false, "boost":false}
		if not physical_actor_session.submit_workbench_action(1,command,ports,false):
			push_error(physical_actor_session.last_error)

var moving := false
var pulled := false
var slots: Array[int] = []
var cargo: RefCounted

func run() -> void:
	root.size = Vector2i(1440,900)
	set_meta("cybersand_feature","shared_workbench")
	var scene := load("res://main.tscn").instantiate() as Node
	scene.set_script(Driver)
	root.add_child(scene)
	current_scene = scene
	if not await until(func() -> bool: return current_scene != null and current_scene.get("shared_workbench") != null, "open Workbench"):
		finish(); return
	host = current_scene
	bench = host.shared_workbench
	if not await until(func() -> bool: return bench.breakable.awake and not bench.busy(), "Breakable ready", 120000):
		print("CABLEWORKS refusal ", bench.message)
		finish(); return
	session = host.physical_actor_session
	controller = host.workbench_mechanics
	rig = session._rigs[0]
	cargo = session._equipment[0].salvage
	host._actor_input_rearm = false # The scripted driver owns the keyboard sampler.
	check(bench.pilot_id() == 1 and controller.material._owner._space == PhysicsServer2D.body_get_space(rig.bodies()[0].get_rid()), "pilot and pieces share a space")
	print("CABLEWORKS open ",rig.rig_id, " ",rig.centre()," ",host.current_view_size)
	var film := OS.get_cmdline_user_args().has("--film-free") and not OS.get_environment("CYBERSAND_CUMULATIVE_CAPTURE").is_empty()
	if film: RenderingServer.frame_post_draw.connect(_record_free_frame)
	await exercise()
	if film: RenderingServer.frame_post_draw.disconnect(_record_free_frame)
	finish()

# Optional unretimed render frames for inspecting a short encounter. Draws
# and material turns have independent clocks. Recording adds readback cost.
var _free_frames := 0
func _record_free_frame() -> void:
	if turn < 1 or _free_frames >= 360: return
	_free_frames += 1
	var dir := OS.get_environment("CYBERSAND_CUMULATIVE_CAPTURE")
	var path := dir.path_join("free-%04d.png" % _free_frames)
	var result := root.get_texture().get_image().save_png(path)
	if result != OK:
		_free_frames = 360
		check(false,"Save play frames")

func exercise() -> void:
	controller.turn_finished.connect(play)
	if host.paused: bench.toggle_pause()
	await until(func() -> bool: return turn >= 55 or not controller.active(), "completed play",20000)
	check(controller.active(),controller.fault)
	check(initial > 0.0 and shortest < initial - 2.0 and released, "cast, reel, release")
	check(saw_piece, "ordinary rig ray sees detached ObjectShard")
	if cargo:
		print("CABLEWORKS cargo ",cargo.history," ",cargo.message," ",session._equipment[0].last_result," slots ",slots)
		check(slots == [1,2,3,1],"seamless rotations")
		check(moving and pulled,"body-local catch and reaction")
		check(not cargo.history.is_empty() and cargo.history[0].ok, "Seed reached actual cells")
	print("CABLEWORKS result ",initial," -> ",shortest," release ",released," piece ",saw_piece)

func play() -> void:
	turn += 1
	var view: Dictionary = rig.observation()
	if turn in [1,5,10,20,30,40,50]:
		print("CABLEWORKS ",turn," ",rig.centre()," ",view.rope_attached," ",view.rope_length," ",view.tension)
	if view.rope_attached:
		if initial == 0: initial = view.rope_length
		shortest = minf(shortest,view.rope_length)
	elif turn > 24 and initial > 0: released = true
	if turn == 28:
		bench.breakable.radius = 6
		check(bench.breakable.blast(Vector2i(228,186)), "sever billet")
	if turn > 28 and not saw_piece:
		var hit: Dictionary = rig._ray(rig.centre(),Vector2(228,207))
		if hit.get("collider") is RigidBody2D:
			saw_piece = str(hit.collider.name).begins_with("CoherentMaterial_")
			if saw_piece: print("CABLEWORKS collider ", hit.collider.name," ",hit.position, " mass ",hit.collider.mass," eligible ",rig._holds(hit))
	var action := {"aim":Vector2.UP, "primary":turn >= 3 and turn < 23, "secondary":turn == 23, "reel":1.0 if turn < 23 else 0.0}
	if cargo:
		var cable: Dictionary = view.cable
		if slots.is_empty() or slots.back() != cable.slot: slots.append(cable.slot)
		if turn in [7,11,16]: action.cw_slot = {7:2,11:3,16:1}[turn]
		action.tool = turn == 5
		if turn >= 30:
			action.aim = rig.centre().direction_to(Vector2(228,208))
			action.primary = true
			action.reel = 1.0
		if cable.moving:
			moving = true
			if cable.reaction.length() > 0.0 and not pulled:
				print("CABLEWORKS reaction ",cable.reaction," local ",cable.local," pull ",cable.pull)
				pulled = true
		if turn == 40: print("CABLEWORKS view ",cable)
	host.command = action
