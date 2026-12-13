extends RefCounted

# The production Main dispatcher, FlightWorkbench controller, native aircraft
# material owner and Rapier Session run unchanged. Only presentation startup,
# automatic callbacks and the focused-window predicate are isolated. The small
# facade supplies selection/UI context; it never computes controls or mechanics.
# This is not a cellular-World, desktop-focus or throughput qualification.
const Setup = preload("res://scripts/workbench_setup.gd")
const Session = preload("res://scripts/physical_actor_session.gd")
const FlightInput = preload("res://scripts/pixelflyers/input.gd")
const Experiments = preload("res://scripts/pixelflyers/lab_experiments.gd")
const FlightWorkbench = preload("res://scripts/pixelflyers/workbench_flight.gd")

class IsolatedHost extends "res://scripts/main.gd":
	var fixture_focus := true
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)
		set_process_input(false)
		set_process_unhandled_input(false)
		set_process_unhandled_key_input(false)
	func _process(_delta: float) -> void: pass
	func _physics_process(_delta: float) -> void: pass
	func _notification(_what: int) -> void: pass
	func _actor_window_has_focus() -> bool: return fixture_focus
	func _exit_tree() -> void:
		simulation_worker.stop_worker()

class SelectionFacade extends Control:
	var host: Control
	var applied: Dictionary = {}
	var pilot_slot := 0
	var actor_interaction: Variant = null
	var message := ""
	var stroke_cancellations := 0
	var pixel_flight = preload("res://scripts/pixelflyers/workbench_flight.gd").new()
	func pilot_id() -> int: return 1
	func selected_id() -> int: return 1
	func actor(document: Dictionary, id: int) -> Dictionary:
		for entry: Dictionary in document.get("actors",[]):
			if int(entry.id)==id: return entry
		return {}
	func body_state(id: int) -> Dictionary:
		return host.physical_actor_session.workbench_actor_state(id)
	func cancel_stroke() -> void: stroke_cancellations += 1
	func busy() -> bool: return false
	func modal_input_blocked(_except_window: Window = null) -> bool: return false
	func refuse(reason: String) -> bool:
		message = "Refused · "+reason
		return false

var _check_callback: Callable
var _observations: Array = []

func _check(value: bool, label: String) -> bool:
	_check_callback.call(value,"experiment lifecycle: "+label)
	return value

func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _release() -> void:
	for code: Key in FlightInput.KEYS: _key(code,false)

func _finish_step(session: Node) -> void:
	session.bridge.step()
	session.complete_step()

func _drive(host: Control, session: Node) -> bool:
	_release()
	host._publish_workbench_keyboard()
	_key(KEY_W,true)
	_key(KEY_CTRL,true)
	host._publish_workbench_keyboard()
	var command: Dictionary = session._commands[0].get("pixelflyers",{})
	var admitted: bool = float(command.get("thrust",0.0))==1.0 and bool(command.get("pump",false))
	_check(admitted,"fresh physical W/Ctrl reaches the actual session")
	if not admitted: return false
	session.advance(1.0/60.0)
	var body: RigidBody2D = session.bodies()[0]
	var force: Vector2 = PhysicsServer2D.body_get_constant_force(body.get_rid())
	_check(force.is_finite() and force.length()>0.0,"positive control installs a real Rapier force")
	_check(float(session._rigs[0]._flight_forces.gravity_multiplier)==2.0,"positive control actually applies Pump")
	return true

func _experiment(controller: RefCounted, session: Node, id: String, tick: int) -> bool:
	controller.experiment.id = id
	if not _check(controller.experiment_control(id,"run"),"production experiment Run accepts "+id): return false
	# Authored clock boundary, not a claim that these elapsed steps were run.
	controller.experiment.tick = tick
	controller.experiment.last_tick = session.tick
	return true

func _cancelled(host: Control, ui: Control, session: Node, label: String, generation: int, sequence: int) -> void:
	var body: RigidBody2D = session.bodies()[0]
	var force: Vector2 = PhysicsServer2D.body_get_constant_force(body.get_rid())
	var torque: float = PhysicsServer2D.body_get_constant_torque(body.get_rid())
	var row := {"case":label,"generation_before":generation,"generation_after":int(session._generations[0]),
		"sequence_before":sequence,"sequence_after":int(session._sequences[0]),
		"command_empty":session._commands[0].is_empty(),"held_empty":session._rigs[0]._held.is_empty(),
		"constant_force":[force.x,force.y],"constant_torque":torque,
		"manual_rearm":host._actor_input_rearm,"payload_cancelled":host.simulation_worker._pixelflyers_payload_cancelled}
	_observations.append(row)
	_check(not bool(ui.pixel_flight.experiment.running),label+" stops the production experiment")
	_check(row.command_empty and row.held_empty,label+" retires the actual command and held controls")
	_check(row.generation_after>generation and int(session._deadlines[0])<session.tick,label+" revokes the actual lease")
	_check(row.sequence_after==sequence,label+" does not submit a final empty or active command")
	_check(force.is_zero_approx() and is_zero_approx(torque),label+" clears server force and torque before the physical step")
	_check(row.manual_rearm and row.payload_cancelled,label+" preserves manual rearm and native payload cancellation")

func _held_rearm(host: Control, session: Node, label: String) -> void:
	_check(Input.is_physical_key_pressed(KEY_W) and Input.is_physical_key_pressed(KEY_CTRL),label+" real key state remains held")
	host._publish_workbench_keyboard()
	_check(host._actor_input_rearm and session._commands[0].is_empty(),label+" held W/Ctrl cannot rearm")
	_key(KEY_W,false)
	host._publish_workbench_keyboard()
	_check(host._actor_input_rearm and session._commands[0].is_empty(),label+" releasing W alone cannot bypass held Ctrl")
	_key(KEY_CTRL,false)
	host._publish_workbench_keyboard()
	var command: Dictionary = session._commands[0].get("pixelflyers",{})
	_check(not host._actor_input_rearm and not session._commands[0].is_empty()
		and float(command.get("thrust",0.0))==0.0 and not bool(command.get("pump",false)),
		label+" releasing all controls admits only a fresh neutral manual sample")

func run(tree: SceneTree, check_callback: Callable) -> Dictionary:
	_check_callback = check_callback
	_observations.clear()
	_release()
	var host: Control = load("res://main.tscn").instantiate()
	host.set_script(IsolatedHost)
	tree.root.add_child(host)
	var ui := SelectionFacade.new()
	host.add_child(ui)
	ui.host = host
	ui.pixel_flight.mount(ui)
	host.shared_workbench = ui
	host.world_extent = Vector2i(512,512)
	host.paused = false
	host._physical_epoch = 73
	host._actor_input_rearm = true
	var setup := Setup.fresh(PackedInt32Array(),Vector2i(512,512))
	setup.actors = [Setup.instance("pxf_wisp",1,Vector2(300,200))]
	setup.actors[0].pixelflyers.assistance = "hover"
	setup.next_id = 2
	setup.selected = 1
	ui.applied = setup
	var session := Session.new()
	host.add_child(session)
	host.physical_actor_session = session
	host.simulation_worker.set_physical_actor_epoch(73)
	session.input_cancelled.connect(host._on_physical_actor_input_cancelled)
	var configured: bool = session.configure(Setup.physical_definitions(setup),host.get_world_2d().space,73)
	_check(configured,"actual native-structure/Rapier session configures: "+session.last_error)
	if configured:
		if _drive(host,session):
			var generation: int = session._generations[0]
			var sequence: int = session._sequences[0]
			_experiment(ui.pixel_flight,session,"thrust_response",int(Experiments.definition("thrust_response").duration_ticks))
			host._publish_workbench_keyboard()
			_cancelled(host,ui,session,"natural completion",generation,sequence)
			_finish_step(session)
			_held_rearm(host,session,"natural completion")
		if _drive(host,session):
			var generation: int = session._generations[0]
			var sequence: int = session._sequences[0]
			_experiment(ui.pixel_flight,session,"dynamic_ballast",120)
			# Existing pending ownership refuses a second structural transaction.
			var retained := {"operation":"fixture_owned_transaction"}
			ui.pixel_flight.pending = retained.duplicate(true)
			host.simulation_worker._pixelflyers_payload_cancelled = false
			host._publish_workbench_keyboard()
			_check(ui.pixel_flight.pending==retained,"refused event preserves prior transaction ownership")
			_check(ui.pixel_flight.experiment.events.size()==1
				and ui.pixel_flight.experiment.events[0].operation=="ballast"
				and not bool(ui.pixel_flight.experiment.events[0].accepted),"real scripted ballast event records admission refusal")
			_cancelled(host,ui,session,"refused event",generation,sequence)
			ui.pixel_flight.pending.clear()
			_finish_step(session)
			_held_rearm(host,session,"refused event")
		# Deliberate script Run bypasses manual-key rearming without sampling W/Ctrl.
		if _drive(host,session):
			host.cancel_playable_course_input()
			_finish_step(session)
			_experiment(ui.pixel_flight,session,"unpowered_glide",0)
			host._publish_workbench_keyboard()
			var scripted: Dictionary = session._commands[0].get("pixelflyers",{})
			_check(not host._actor_input_rearm and bool(scripted.get("glide",false))
				and float(scripted.get("thrust",-1.0))==0.0 and not bool(scripted.get("pump",false)),
				"scripted Run bypasses held-key wait without inheriting physical thrust/Pump")
			session.advance(1.0/60.0)
			var generation: int = session._generations[0]
			var sequence: int = session._sequences[0]
			host.simulation_worker._pixelflyers_payload_cancelled = false
			_check(ui.pixel_flight.experiment_control("","stop"),"production explicit Stop accepts")
			_cancelled(host,ui,session,"explicit Stop",generation,sequence)
			_finish_step(session)
			_held_rearm(host,session,"explicit Stop")
		if _drive(host,session):
			var generation: int = session._generations[0]
			var sequence: int = session._sequences[0]
			_experiment(ui.pixel_flight,session,"thrust_response",0)
			ui.pixel_flight.replacement_submitted(104,false)
			_cancelled(host,ui,session,"manual World replacement",generation,sequence)
			_check(ui.pixel_flight._experiment_continuation.is_empty(),"manual replacement has no script continuation token")
			_finish_step(session)
			_held_rearm(host,session,"manual World replacement")
		if _drive(host,session):
			var generation: int = session._generations[0]
			var sequence: int = session._sequences[0]
			_experiment(ui.pixel_flight,session,"thrust_response",0)
			ui.pixel_flight.experiment.epoch = session.epoch-1
			host._publish_workbench_keyboard()
			_cancelled(host,ui,session,"unbound session epoch",generation,sequence)
			_finish_step(session)
			_held_rearm(host,session,"unbound session epoch")
		if _drive(host,session):
			var pump := InputEventKey.new()
			pump.keycode = KEY_CTRL
			pump.physical_keycode = KEY_CTRL
			pump.ctrl_pressed = true
			pump.pressed = true
			var generation: int = session._generations[0]
			_check(ui.pixel_flight.key(pump) and session._generations[0]==generation
				and not session._commands[0].is_empty(),"ordinary Ctrl Pump retains the active aircraft lease")
			_finish_step(session)
		for code: Key in [KEY_S,KEY_K,KEY_F1]:
			if not _drive(host,session): continue
			var generation: int = session._generations[0]
			var sequence: int = session._sequences[0]
			var chord := InputEventKey.new()
			chord.keycode = code
			chord.physical_keycode = code
			chord.ctrl_pressed = true
			chord.pressed = true
			Input.parse_input_event(chord)
			Input.flush_buffered_events()
			var label := "reserved Ctrl+"+OS.get_keycode_string(code)
			_check(not ui.pixel_flight.key(chord),label+" falls through to the existing command owner")
			_cancelled(host,ui,session,label,generation,sequence)
			_finish_step(session)
			_key(code,false)
			_held_rearm(host,session,label)
		ui.pixel_flight.pending = {"operation":"fixture_owned_transaction"}
		_check(not ui.pixel_flight.experiment_control("thrust_response","prepare"),"busy Prepare is refused before staging")
		_check(ui.pixel_flight._prepared_experiment.is_empty(),"refused Prepare leaves no staged experiment metadata")
		ui.pixel_flight.pending.clear()
		var restored_body: RigidBody2D = session.bodies()[0]
		PhysicsServer2D.body_set_state(restored_body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(125,-40))
		session._rigs[0].reseed_motion_observation()
		_check(session._rigs[0]._last_velocity.is_equal_approx(Vector2(125,-40)) and session._rigs[0]._acceleration.is_zero_approx(),"restored motion reseeds measured derivative without an acceleration spike")
		session.close()
	_release()
	host.physical_actor_session = null
	session.free()
	host.shared_workbench = null
	ui.free()
	host.free()
	return {"scope":"Production Main input/controller, native aircraft cells and actual Rapier Session; isolated startup/UI selection/focus predicate; no cellular World stepping or desktop focus claim.",
		"authored_clock_boundaries":true,"observations":_observations.duplicate(true)}
