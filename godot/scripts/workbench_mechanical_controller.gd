extends Node

# Ordinary Workbench integration. The existing worker grants one joined-thread
# lease over its own World. The material component owns only the selected Rapier
# space; Main continues to own input, camera, publication and session replacement.
const MaterialComponent = preload("res://scripts/workbench_mechanical_material.gd")
const Scenarios = preload("res://scripts/workbench_mechanical_scenarios.gd")
const Overlay = preload("res://scripts/workbench_mechanical_overlay.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Retirement = preload("res://scripts/workbench_mechanical_retirement.gd")
const Span = preload("res://scripts/workbench_structure_span.gd")
const WaveLaw = preload("res://scripts/workbench_wave_law.gd")
const WORKERS: Array[int] = [1,2,4,6]
const SHARED_MOST := 4 # Coordinator::kMotionShareMaximum
const BLOW := 9.0         # Cells a second lost in one turn before it counts as a blow,
const IMPACT := 0.077     # and how much weight each of them is worth: a fifth of what would stop it in a turn.
const FRACTURES := 24     # Contacts that may let go in one turn. The worst go first.
const BODIES: Array[int] = [16,24,32,48,64,96,128,192,256]
const SEGMENTS: Array[int] = [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16]
var host: Control
var bench: Control
var material: RefCounted
var lease_id: int = 0
var generation: int = -1
var selected_id: int = 0
var segment_count: int = 4
# The solver takes a turn's segments one after another and the World hears of them
# once, after the last: it moves once a turn itself. Off, it is told of each.
var one_update: bool = not OS.get_cmdline_user_args().has("--structures-each-segment")
# How often a turn the World is told: the owner's own step count goes up by this.
func updates_a_turn() -> int:
	return 1 if one_update and segment_count <= SHARED_MOST else segment_count
var _shared_turn: bool = false # How the turn now under way was admitted.
var body_capacity: int = 48 # Loose pieces at once, from the next time Structures starts.
var completed_intervals: int = 0
var completed_segments: int = 0
var last_interval: Dictionary = {}
var last_action: Dictionary = {}
var last_retirement: Dictionary = {}
var fault: String = ""
var _overlay: Control
var _panel: Window
var _scenario: OptionButton
var _workers: OptionButton
var _draw_budget: CheckBox
var _last_frame := -1
var _opportunities := 0
var throttled_callbacks := 0
var _segments: OptionButton
var _bodies: OptionButton
var _enable: Button
var _mixed: CheckButton
var _actors: Node
var _disable: Button
var _inspector: Label
var _status: Label
var _help: Label
var _pick: CheckButton
var _diagnostics: CheckButton
var _select_support: Button
var _withdraw: Button
var _support_status: Label
var _support_region := Rect2i()
var _support_source: Dictionary = {}
var _support_notice: String = ""
var _replace_confirmation: ConfirmationDialog
var _presentation_dirty: bool = false
var _last_status_msec: int = -1000
var _closing: bool = false
var _retirement: RefCounted
var _enable_pending: bool = false
var _enable_generation: int = -1
var span: Span
# A change of the running Wave law waits here while a turn is under way.
var wave_law_receipt: Dictionary = {}
var _wave_law: Dictionary = {}
var _wave_law_serial: int = 0
var _span_toggle: Button
var structures: Control

func bind(main: Control, workbench: Control) -> void:
	host = main
	bench = workbench
	set_process(false)
	_overlay = Overlay.new()
	_overlay.host = host
	host.world_view.add_child(_overlay)
	structures = preload("res://scripts/workbench_structures_runtime.gd").new()
	structures.mount(self)
	bench.paint_editor.selection_changed.connect(_support_selected)

func owns_world() -> bool:
	return lease_id > 0

func active() -> bool:
	return owns_world() and material != null and fault.is_empty() and not _closing

func change_wave_law(request: Dictionary) -> int:
	if not active() or not WaveLaw.valid(request): return 0
	_wave_law_serial += 1
	_wave_law = request.duplicate(true)
	if not material.pending(): _before_turn()
	return _wave_law_serial


# The World is Main's between turns: change its law, and tell it what is looked at.
func _before_turn() -> void:
	if not _wave_law.is_empty():
		wave_law_receipt = WaveLaw.apply(material._world,_wave_law)
		wave_law_receipt["request_id"] = _wave_law_serial
		_wave_law = {}
	WaveLaw.look(material._world,Rect2i(Vector2i(host.camera_origin.floor()),host.current_view_size),
		material._owner.shared_sample.get("states",PackedFloat64Array()) if _actors != null else PackedFloat64Array(),
		CyberRigidBodyCoupling.GCR_INPUT_STRIDE)


func wave_law_state() -> Dictionary:
	var state := {"wave":host.tower_context.get("wave_flow",{}),"receipt":wave_law_receipt,"tiers":host.tower_context.get("wave_tiers",PackedInt32Array())}
	# Nothing is published while play is paused, so a change is read from the World itself.
	if host.paused and active() and not material.pending(): state.wave = material._world.get_wave_flow_status()
	return state


func open_panel() -> void:
	_prepare_panel()
	_panel.open()


func enable_from_drive() -> Dictionary:
	_prepare_panel()
	if not owns_world() and not _enable_pending:
		_mixed.button_pressed = true
		return enable()
	return _refuse("Structures is already running or starting.")


# Whoever asked for Structures no longer wants it, and the World has not been handed over:
# the one ordinary step it was waiting for completes, and nothing follows from it.
func cancel_enable() -> bool:
	if owns_world(): return false
	_enable_pending = false
	drawing_stands = false
	falls = false
	if _mixed != null: _mixed.set_pressed_no_signal(false)
	_refresh_controls()
	return true


func _prepare_panel() -> void:
	bench._cancel()
	if _panel == null: _build_panel()
	var requested: int = int(host.workbench_water_options.get("workbench_worker_threads",0))
	if requested > 0 and _workers.get_item_index(requested) < 0: _workers.add_item(str(requested),requested)
	_workers.select(maxi(0,_workers.get_item_index(requested)))
	_refresh_controls()

func _button(parent: Control, text: String, callback: Callable) -> Button:
	var result := Button.new()
	result.text = text
	result.pressed.connect(callback)
	parent.add_child(result)
	return result

func _row(parent: Control) -> HFlowContainer:
	var result := HFlowContainer.new()
	result.add_theme_constant_override("h_separation",8)
	result.add_theme_constant_override("v_separation",6)
	parent.add_child(result)
	return result

func _label(parent: Control, text: String) -> Label:
	var result := Label.new()
	result.text = text
	# Flow items need an intrinsic width. An auto-wrapped Label advertises a
	# one-character minimum, making the entire row hundreds of pixels tall.
	result.autowrap_mode = TextServer.AUTOWRAP_OFF if parent is HFlowContainer else TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(result)
	return result

func _build_panel() -> void:
	_panel = preload("res://scripts/workbench_structures_lab.gd").new()
	_panel.hide()
	add_child(_panel)
	var column: VBoxContainer = _panel.mount(self)
	_label(column,"Session settings and mechanical test tools. These are separate from the saved construction.")
	_span_toggle = _button(_row(column),"Timber span…",_toggle_span)
	_span_toggle.toggle_mode = true
	span = Span.new()
	column.add_child(span)
	span.mount(self)
	span.hide()
	_mixed = CheckButton.new()
	_mixed.text = "Share actor space · experimental · 4 segments"
	_mixed.tooltip_text = "Keep the paused actor roster. Structures takes over terrain and physics. Restore start to leave."
	column.add_child(_mixed)
	var row := _row(column)
	_enable = _button(row,"Enable Structures in this World",enable)
	_disable = _button(row,"End mechanics / Restore start…",request_disable)
	_button(row,"Play / Pause",bench.toggle_pause)
	_button(row,"Single native interval",bench.step_once)
	row = _row(column)
	_label(row,"Mechanical segments")
	_segments = OptionButton.new()
	for value: int in SEGMENTS: _segments.add_item(str(value),value)
	_segments.select(SEGMENTS.find(segment_count))
	_segments.item_selected.connect(func(index: int) -> void: segment_count = _segments.get_item_id(index))
	row.add_child(_segments)
	_label(row,"Loose pieces")
	_bodies = OptionButton.new()
	_bodies.tooltip_text = "How many separate pieces may be loose at once. More fall together and cost more a turn. Applies the next time Structures starts."
	for value: int in BODIES: _bodies.add_item(str(value),value)
	_bodies.item_selected.connect(func(index: int) -> void: body_capacity = _bodies.get_item_id(index))
	row.add_child(_bodies)
	set_body_capacity(body_capacity)
	row = _row(column)
	_label(row,"Native workers for next start")
	_workers = OptionButton.new()
	_workers.add_item("Inherit",0)
	_workers.tooltip_text = "Leave the current pool unchanged. A new session without an override uses engine defaults."
	for value: int in WORKERS: _workers.add_item(str(value),value)
	row.add_child(_workers)
	_button(row,"Apply workers / Restore start",apply_workers)
	_draw_budget = CheckBox.new()
	_draw_budget.text = "Responsive shared play"
	_draw_budget.tooltip_text = "Allow at most two shared physics turns per process frame. Under overload the simulation can slow down. Uncheck for full catch-up."
	_draw_budget.button_pressed = true
	row.add_child(_draw_budget)
	row = _row(column)
	var once := CheckBox.new()
	once.text = "One World update a turn"
	once.tooltip_text = "On: the segments are solved together and the World makes room for the pieces once, where they end. Off: after every segment, as before, and dearer."
	once.button_pressed = one_update
	once.toggled.connect(func(on: bool) -> void: one_update = on)
	row.add_child(once)
	_label(column,"One completed interval advances native chemistry, growth and transport once by 1/60 second. Segments subdivide mechanics. Worker changes require a fresh start; they do not mutate the live pool.")
	row = _row(column)
	_scenario = OptionButton.new()
	for item: Dictionary in Scenarios.SCENES: _scenario.add_item(item.label)
	_scenario.add_item(Scenarios.TRANSFER.label)
	_scenario.item_selected.connect(func(_index: int) -> void: _refresh_scenario_help())
	row.add_child(_scenario)
	_button(row,"Load scene · Structures off",load_selected_scene)
	_help = _label(column,"")
	_refresh_scenario_help()
	row = _row(column)
	_pick = CheckButton.new()
	_pick.text = "Click canvas to inspect a body"
	row.add_child(_pick)
	_button(row,"Inspect first body",select_first)
	_button(row,"Split selected",func() -> void: action("split"))
	_button(row,"Upward impulse",func() -> void: action("pulse"))
	_button(row,"Ignite Wood",func() -> void: action("ignite"))
	_button(row,"Return selected to native",func() -> void: action("return"))
	_label(column,"Return requires a supported settled pose and empty native destinations. Use the palette to place Acid, Lava, Water and Sand. Split and ignition are live operations; they are not saved construction steps.")
	row = _row(column)
	_select_support = _button(row,"Select support…",select_support)
	_withdraw = _button(row,"Withdraw Wall",withdraw_support)
	_withdraw.tooltip_text = "Removes only the current PAINT selection. Clears Undo. Restore start to recover the authored map."
	_label(row,"Paused · live only · clears Undo")
	_support_status = _label(column,"")
	row = _row(column)
	_button(row,"Capture simulation state",capture)
	_button(row,"Save authored start",save_start)
	_diagnostics = CheckButton.new()
	_diagnostics.text = "Ownership / timing details"
	_diagnostics.toggled.connect(func(_value: bool) -> void: _refresh_controls())
	row.add_child(_diagnostics)
	_status = _label(column,"")
	_inspector = _label(column,"")
	_button(_row(column),"Close panel · continue authoring",_panel.hide)
	_replace_confirmation = ConfirmationDialog.new()
	_replace_confirmation.title = "End experimental mechanics"
	_replace_confirmation.dialog_text = "Restore the authored starting map in a fresh native World and turn Structures off?\nCurrent motion, chemistry and growth will be discarded. The authored start and saved files are retained."
	_replace_confirmation.ok_button_text = "Restore start / Structures off"
	_replace_confirmation.confirmed.connect(restore_start)
	add_child(_replace_confirmation)

func _toggle_span() -> void:
	span.visible = _span_toggle.button_pressed
	if not span.visible: span.cancel()

func _refresh_scenario_help() -> void:
	if _help != null and _scenario != null:
		_help.text = _selected_scene().help

func _refuse(reason: String) -> Dictionary:
	bench.refuse(reason)
	last_action = {"accepted":false,"reason":reason}
	_refresh_controls()
	return last_action.duplicate(true)

func enable() -> Dictionary:
	if OS.has_feature("web") and not CyberWebCapabilities.physics().ok:
		return _refuse("Structures requires Rapier2D. "+str(CyberWebCapabilities.physics().reason))
	if owns_world(): return _refuse("Structures already owns this World. Restore start to create another session.")
	if not host.paused: return _refuse("Pause before enabling Structures.")
	if bench.applied.is_empty() or bench.busy(): return _refuse("Wait for the installed Workbench and all native edits.")
	var mixed: bool = not bench.applied.get("actors",[]).is_empty()
	if mixed and is_instance_valid(host.physical_actor_session) and host.physical_actor_session.has_tracked_cargo():
		return _refuse("Empty the tool and finish the transfer before enabling Structures.")

	if mixed and (_mixed == null or not _mixed.button_pressed):
		return _refuse("This Structures route requires an actor-free canvas. Choose Share actor space or load a mechanical scene.")
	var extent: Vector2i = Setup.extent_of(bench.applied)
	if extent.x < 64 or extent.y < 64 or extent.x > MaterialComponent.MAX_WORLD_SIDE or extent.y > MaterialComponent.MAX_WORLD_SIDE or extent.x*extent.y > MaterialComponent.MAX_WORLD_CELLS:
		return _refuse("Structures takes canvases of 64 to 8192 cells a side, 16 million in all.")
	if bench.paint_editor != null and bench.paint_editor.dragging:
		return _refuse("Finish or cancel the paint gesture before enabling Structures.")
	if host.latest_snapshot != null and int(host.latest_snapshot.tick_index) == 0:
		if not bench.step_once(): return _refuse("Complete one ordinary native step before enabling Structures.")
		_enable_pending = true
		_enable_generation = int(host.latest_snapshot.render_world_generation)
		bench.message = "Preparing Structures: completing one ordinary native interval before the ownership handoff."
		return {"accepted":false,"pending":true,"reason":"ordinary_native_frontier_preparation"}
	var expected: int = int(host.latest_snapshot.render_world_generation) if host.latest_snapshot != null else -1
	var identity := {}
	var actors: Node = host.physical_actor_session
	if mixed:
		if actors == null or not actors.active() or not actors._suspended or not host._physical_terrain_ready \
				or actors.bridge != host.rapier_bridge or not actors.bridge.has_method("transfer_identity") \
				or not host._workbench_frame_error.is_empty() or host._pending_physical_candidate != null:
			return _refuse("Wait for the paused actor roster and terrain to settle.")
		identity = actors.bridge.transfer_identity()
		if identity.is_empty(): return _refuse("Actor space, roster or terrain is still changing.")
	var acquired: Dictionary = host.simulation_worker.workbench_mechanical_acquire(expected,identity,mixed and actors.deckwalker,bench.applied.has(Setup.EQUIPMENT_KEY) and not (mixed and actors.deckwalker))
	if not acquired.get("accepted",false):
		return _refuse("Native ownership handoff refused: " + str(acquired.get("reason","unavailable")))
	lease_id = int(acquired.lease_id)
	generation = int(acquired.generation)
	if mixed:
		_actors = actors
		if not actors.suspending.is_connected(settle_for_pause): # Does nothing unless a step is out.
			actors.suspending.connect(settle_for_pause)
		actors.hand_over_tracks()

		if not actors.bridge.transfer_to_structures(identity):
			_hold("Could not transfer the actor terrain lease")
			return {"accepted":false,"reason":fault}
		segment_count = 4
		_segments.select(SEGMENTS.find(segment_count))
		_segments.disabled = true
	else:
		host._close_physical_actors()
		host._close_prepared_reference_bodies()
		host.rapier_bridge.shutdown()
	# The authored picture, before admission takes floating members out of it.
	if _overlay != null and host.image != null and host.image.get_size() == extent:
		var start: Image = host.image.duplicate()
		start.convert(Image.FORMAT_RGBA8)
		_overlay.layer.adopt_start(acquired.world,extent,start.get_data())
	if acquired.world.has_method("object_shard_drawing_stands"): acquired.world.object_shard_drawing_stands(drawing_stands)
	material = MaterialComponent.new()
	var installed: Dictionary = material.initialize(host,acquired.world,Rect2i(Vector2i.ZERO,extent),156.0,_actors,body_capacity,falls)
	if not installed.get("accepted",false):
		_hold("Material admission refused: " + str(installed.get("reason","unavailable")))
		return installed
	if bench.applied.has("structures"):
		var attached: Dictionary = structures.apply(bench.applied.structures)
		if not attached.accepted:
			_hold(attached.reason)
			return attached
	var synchronized: Dictionary = material.synchronize()
	if not synchronized.get("accepted",false) and not synchronized.get("deferred",false):
		_hold("Material admission held: " + str(synchronized.get("reason","unavailable")))
		return synchronized
	completed_intervals = 0
	completed_segments = 0
	_presentation_dirty = true
	var publication: Dictionary = host.simulation_worker.workbench_mechanical_publish(lease_id)
	if not publication.get("accepted",false):
		_hold("Material admission publication held: " + str(publication.get("reason","unavailable")))
		return publication
	bench.message = "Structures enabled in the existing World. Play or single-step; paint surrounding material with the normal palette."
	last_action = {"accepted":true,"reason":"ordinary_workbench_material_owner","generation":generation,"lease_id":lease_id}
	_refresh_presentation()
	_refresh_controls()
	return last_action.duplicate(true)

func process_owner() -> void:
	if _enable_pending:
		if host.simulation_worker.has_failed() or host.latest_snapshot == null \
				or int(host.latest_snapshot.render_world_generation) != _enable_generation:
			_enable_pending = false
			_refuse("The native preparation was replaced or failed. Structures remains off.")
		elif not bench.step_pending and int(host.latest_snapshot.tick_index) > 0:
			_enable_pending = false
			enable()
		return
	if not owns_world() or _closing: return
	# Playing turns pump before the single owned interval. Paused authoring
	# still needs ordinary edit acknowledgements and immutable render output.
	if host.paused and active() and not material.pending(): _pump()
	if _presentation_dirty and active(): _refresh_presentation()
	elif _overlay != null: _overlay.queue_redraw()
	if _panel != null and _panel.visible and Time.get_ticks_msec()-_last_status_msec >= 150:
		_last_status_msec = Time.get_ticks_msec()
		_refresh_controls()

func _pump() -> bool:
	var result: Dictionary = host.simulation_worker.workbench_mechanical_pump(lease_id,host.paused)
	if not result.get("accepted",false):
		_hold("Native edit boundary held: " + str(result.get("reason","unavailable")))
		return false
	if result.get("changed",false):
		var synchronized: Dictionary = material.synchronize()
		if not synchronized.get("accepted",false) and not synchronized.get("deferred",false):
			_hold("Edited geometry held: " + str(synchronized.get("reason","unavailable")))
			return false
		_presentation_dirty = true
	if result.get("changed",false) or result.get("publication_required",false):
		var published: Dictionary = host.simulation_worker.workbench_mechanical_publish(lease_id)
		if not published.get("accepted",false):
			_hold("Edited material publication held: " + str(published.get("reason","unavailable")))
			return false
	return true

var _background: bool = OS.get_name() == "Windows" and (OS.get_cmdline_user_args().has("--structures-async") or OS.get_cmdline_user_args().has("--independent-simulation")) and DisplayServer.get_name() != "headless"
# Optional timestamps on the main clock. Worker service is measured by
# the native owner. The wait inside collect is included in that service.
var trace_turns := false
var turn_trace := {}
var _pending_started: int = 0
var _pending_frame: int = -1 # The drawn frame whose physics tick handed the World step over.
var worker_submissions: int = 0
var worker_late: int = 0


# A scenario without actors may let the World step while a frame is drawn. What
# it does between turns then belongs in turn_finished, where no loan is open.
var overlap_alone: bool = false


func set_body_capacity(count: int) -> void:
	body_capacity = count if count in BODIES else BODIES[0]
	if _bodies != null: _bodies.select(BODIES.find(body_capacity))


var turns_a_frame: int = 1 # More only while such a scenario is winding forward to a moment.
signal turn_finished


# Machines may be watched too. While nobody has one, a turn need not answer a hand:
# the World may step beside the picture, and a late turn is drawn, not doubled.
var spectated: bool = false:
	set(value):
		spectated = value
		if value and _actors != null and not _actors.suspending.is_connected(settle_for_pause): _actors.suspending.connect(settle_for_pause)


func _nobody_drives() -> bool:
	return _actors == null or (spectated and bench.pilot_id() == 0)


func uses_worker() -> bool:
	if not active(): return false
	if not _nobody_drives(): return _background or _falls_beside_the_picture()
	return (overlap_alone or (_actors != null and _background)) and OS.get_name() == "Windows" and DisplayServer.get_name() != "headless"


# While a World comes down its own step costs as much as the picture. Done one after the
# other they miss the frame; side by side they mostly make it, and a pilot gives up at
# most one drawn frame of answer for it. Everywhere else a pilot keeps the direct path.
func _falls_beside_the_picture() -> bool:
	return not collapse.is_empty() and OS.get_name() == "Windows" and DisplayServer.get_name() != "headless"


func has_provisional_step() -> bool:
	return uses_worker() and material.pending()


# Pause invalidates the live actor command frontier. Settle its already
# admitted interval before suspending input, even on a slow worker.
func settle_for_pause() -> bool:
	if active() and material.pending():
		_collect_turn()
	return active()


func _collect_turn() -> void:
	var lifetime: WeakRef = weakref(self)
	if trace_turns:
		turn_trace.collect = Time.get_ticks_usec()
		turn_trace.ready_at_collect = material.ready_to_publish()
	var interval: Dictionary = material.collect()
	if lifetime.get_ref() == null: return
	if trace_turns:
		turn_trace.collected = Time.get_ticks_usec()
		turn_trace.service_us = roundi(material._world.get_simulation_time_ms()*1000.0)
	_finish_turn(interval,false,_pending_started,lifetime)


func _collect_if_ready() -> void:
	if active() and material.ready_to_publish():
		_collect_turn()


func physics_tick() -> void:
	if not active(): return
	if material.pending():
		# A long frame owes several physics ticks at once. Waiting in the second for
		# the World step the first began would leave nothing to draw beside.
		var waits := _waits_for_the_world()
		# During a heavy observer collapse, a turn can span several physics
		# callbacks. Offer one more draw if we would otherwise block on
		# the first frame after submission. A ready interval is collected
		# immediately. The following frame joins even a slow worker.
		if waits and _nobody_drives() and _walls != null and _walls.owns_sections() \
				and _pending_frame+1 == Engine.get_process_frames() \
				and _turn_cost > 2000.0 / Engine.physics_ticks_per_second:
			waits = false
		if waits and (turns_a_frame <= 1 or not _nobody_drives()) and _pending_frame == Engine.get_process_frames() and DisplayServer.get_name() != "headless":
			throttled_callbacks += 1
			return
		# Retain the ordinary wait for pilots, single steps and fast turns.
		if waits: _collect_turn()
		else: _collect_if_ready()
		if not active(): return
		if material.pending():
			worker_late += 1
			throttled_callbacks += 1
			return
	# Collection can enqueue a deferred Course pause or pilot handoff.
	# Do not admit another interval on the departing pilot's controls.
	if uses_worker() and is_instance_valid(bench.route) and bench.route.action_pending():
		return
	var single: bool = host.paused and bench.step_requested
	if host.paused and not single:
		if _actors != null: _actors.set_suspended(true)
		return
	# Bound catch-up locally, before admitting a turn. Never drop an
	# accepted interval, a single Step or an intermediate Rapier segment.
	if not single and _draw_budget != null and _draw_budget.button_pressed and DisplayServer.get_name() != "headless":
		var frame := Engine.get_process_frames()
		if _last_frame != frame:
			_last_frame = frame
			_opportunities = 0
		# Over budget, a scene with nobody to control slows down rather than skip:
		# every turn it takes is drawn.
		if _opportunities >= _turns_admitted():
			throttled_callbacks += 1
			return
		_opportunities += 1
	_run_turn(single)


# With somebody at the controls two turns may share a frame, to keep the clock. When a World
# is coming down that only makes it worse: turns that cost this much would halve the frames
# and win no time. Then every turn is drawn, and the World runs a little slow instead.
const DEAR_TURN := 7.0 # Milliseconds.
var _turn_cost := 0.0

# A screen refresh missed by a millisecond is a whole one lost, for the World and for whoever
# is flying in it: the hands are read once a turn. So a dear turn is waited for, like one
# that nobody drives. A cheap one is ready by itself, and the frames in between are kept.
func _waits_for_the_world() -> bool:
	return _nobody_drives() or (not collapse.is_empty() and _turn_cost > DEAR_TURN)


func _turns_admitted() -> int:
	if _nobody_drives() and uses_worker(): return turns_a_frame
	return 1 if not collapse.is_empty() and _turn_cost > DEAR_TURN else 2


func _run_turn(single: bool) -> void:
	var pumping: int = Time.get_ticks_usec()
	if not _pump(): return
	material._owner._cost("pump_usec", Time.get_ticks_usec() - pumping)
	if _actors != null:
		_actors.set_suspended(false)
		if _actors.pressure_active:
			host.shared_workbench.deckwalker.pressure.fleet.step()
		host.publish_actor_keyboard_input()
	var started: int = Time.get_ticks_usec()
	var lifetime: WeakRef = weakref(self)
	var commands: Array[Dictionary] = []
	var overlap: bool = uses_worker() and not single and (_actors == null or host._workbench_actor_frame.has("completed_parts"))
	var shared: bool = updates_a_turn() == 1 and segment_count > 1 and commands.is_empty()
	material._owner.solver_steps = segment_count if shared else 1
	_shared_turn = shared
	_before_turn()
	if trace_turns: turn_trace = {"start":started}
	var interval: Dictionary = material.advance(1 if shared else segment_count,commands,overlap)
	if lifetime.get_ref() == null or _closing: return
	if interval.get("pending",false):
		if trace_turns: turn_trace.submitted = Time.get_ticks_usec()
		_pending_started = started
		_pending_frame = Engine.get_process_frames()
		worker_submissions += 1
		if not RenderingServer.frame_post_draw.is_connected(_collect_if_ready):
			RenderingServer.frame_post_draw.connect(_collect_if_ready)
		return
	_finish_turn(interval,single,started,lifetime)


func _finish_turn(interval: Dictionary, single: bool, started: int, lifetime: WeakRef) -> void:
	# A contact callback can remove Main. Only retained resource custody may
	# continue after that point; no stale UI/worker publication is permitted.
	if lifetime.get_ref() == null: return
	if _closing or not is_inside_tree(): return
	last_interval = interval
	last_interval["public_turn_usec"] = Time.get_ticks_usec()-started
	_turn_cost = lerpf(_turn_cost,float(last_interval.public_turn_usec)/1000.0,0.1)
	if not last_interval.get("accepted",false):
		if last_interval.get("deferred",false): return
		_hold("Mechanical interval held: " + str(last_interval.get("reason","unavailable")))
		return
	var sample: Dictionary = material._owner.shared_sample if _actors != null else {}
	if _actors != null and _actors.deckwalker:
		# Focus or a controller change can retire an edge while the worker
		# finishes this turn. Keep the sampled geometry, check the new lease.
		var pending: Array = sample.equipment_requests
		var admitted := []
		for request: Dictionary in pending:
			if not single and not host.paused and not _actors._suspended \
					and request.generation == _actors._generations[request.actor_id] \
					and request.equipment_epoch == _actors._equipment[request.actor_id].equipment_epoch:
				admitted.append(request)
			else:
				_actors.reject_equipment_requests([request],"cancelled")
		sample.equipment_requests = admitted
		if sample.has("pressure_emitters"):
			preload("res://scripts/pressure_fleet_emitter.gd").approve(_actors,sample,bench.pilot_id(),not single and not host.paused)
	var publishing: int = Time.get_ticks_usec()
	var published: Dictionary = host.simulation_worker.workbench_mechanical_publish(lease_id,bench.step_serial if single else 0,
		sample,material._owner.shared_result if _actors!=null else {},
		_accept_shared_response if _actors != null else Callable())
	material._owner._cost("publish_usec", Time.get_ticks_usec() - publishing)
	if trace_turns: turn_trace.published = Time.get_ticks_usec()
	if not published.get("accepted",false):
		# The solver did advance. It cannot be rewound, retried or credited
		# to the player. Retain raw evidence separately from public progress.
		last_interval = interval.duplicate()
		last_interval["native_completed"] = true
		last_interval["accepted"] = false
		last_interval["reason"] = str(published.get("reason","unavailable"))
		last_interval["held_actor_step"] = _actors.tick if _actors != null else -1
		_hold("Completed interval publication held: " + last_interval.reason)
		return
	completed_intervals += int(last_interval.get("native_ticks_advanced",1))
	completed_segments += segment_count if _shared_turn else int(last_interval.get("completed_segments",segment_count))
	if _actors != null:
		if _actors.deckwalker:
			_actors.accept_equipment_feedback(published.get("equipment",{}))
		_actors.publish_shared_bearing()
		host._workbench_completed_step = _actors.tick
		host._workbench_completed_step_usec = Time.get_ticks_usec()
		if host.workbench_actor_authority() == "physical_owner":
			host._capture_workbench_actor_frame(host.latest_snapshot)
		host._record_workbench_presentation_sample(sample)
		if not sample.get("pixelflyers",[]).is_empty():
			_actors.ingest_pixelflyers_payload(host.simulation_worker._pixelflyers_payloads.receipt())
		if interval.has("unsupported_requests"):
			bench.refuse("Structures cannot receive equipment or emitter requests. Restore the start to use them.")
		bench.record_pixelboat_experiment_step(host.latest_snapshot,published.get("liquid",{}))
		if single: _actors.set_suspended(true)
	if single: bench.step_requested = false
	_presentation_dirty = true
	if trace_turns: turn_trace.strain = Time.get_ticks_usec()
	if strength: _give_way()
	if not structures.doc.is_empty(): structures.completed()
	if trace_turns: turn_trace.strata = Time.get_ticks_usec()
	if _walls != null: _walls.turn(completed_intervals)
	if _actors != null: _actors.complete_salvage(self)
	if trace_turns: turn_trace.finished = Time.get_ticks_usec()
	turn_finished.emit()

# ---- the collapse preset. One place for how a World that is coming down is solved, so
# that the Collapse Theatre, a tower and any other map behave alike.
const Quick = preload("res://scripts/quick_liquids.gd")
const COLLAPSE := {"geometry_pace":8,"together":true,"crumble":4096,"shed":160,"specks":6,"rubble":[40,30,40],"quick":true,"vent":true,"burst":150.0,"intake":[30000,2],"ground_rounds":16,"survey":40000,"counts":false,"one_update":true,"outline":true,"slices":[140.0,330.0,540.0],
	"loose":[[13,5],[29,5],[213,5],[134,2],[14,3]]} # Stone rubble, rust, cullet, ash and dust: cells a turn each may fall.
const SCRAP := 64.0        # Cells. What is lighter does not set the pace of the solver.
var collapse := {}         # The preset in use, or nothing.

## Returns whether the engine clears small hanging scraps by itself.
func use_collapse(changes: Dictionary = {}) -> bool:
	collapse = COLLAPSE.merged(changes,true)
	material.set_geometry_pace(collapse.geometry_pace,collapse.together)
	material.set_crumble_limit(collapse.crumble)
	material.set_shed_limit(collapse.shed)
	var specks: bool = material.set_speck_pace(collapse.specks)
	Quick.apply(material._world,collapse.quick,collapse.quick)
	if material._world.has_method("count_physics"): material._world.count_physics(collapse.counts)
	for row: Array in collapse.loose: material._world.set_swift_fall(row[0],row[1] if collapse.quick else 0,0)
	material.set_rubble_keep(collapse.rubble[0],collapse.rubble[1],collapse.rubble[2])
	material.set_vent(collapse.vent)
	material.set_intake(collapse.intake[0],collapse.intake[1])
	material.set_terrain_rounds(collapse.ground_rounds)
	material.set_survey_share(collapse.survey)
	material.set_burst(collapse.burst)
	material.set_outline(collapse.outline and not OS.get_cmdline_user_args().has("--exact-covers"))
	return specks


## A turn is one sixtieth of a second however it is divided. Divide it so that no
## corner of the fastest piece crosses more than about a cell and a half a step, with
## room for what one more turn of falling adds. Machines are tuned for four.
func fit_steps(fastest: float, machines: bool) -> void:
	var s: Array = collapse.slices
	segment_count = 4 if machines else 1 if fastest < s[0] else 2 if fastest < s[1] else 3 if fastest < s[2] else 4
	one_update = collapse.one_update


# ---- general strength. Anything solid carries what rests on it and gives where it is
# weakest. The World as it stood when this was turned on is what is meant to stand.
var strength := false
var falls := false          # Set before enabling: this World is meant to come down, so its shapes are kept for that.
var drawing_stands := false # Set before enabling: what is drawn in mid-air stays there until something beside it goes.
var gave := 0              # contacts that have let go
var _speeds := {}          # piece -> its speed a turn ago

func set_strength(on: bool) -> bool:
	if not active() or not material._world.has_method("object_shard_set_strength"): return false
	strength = bool(material._world.object_shard_set_strength(on)) and on
	_speeds.clear()
	return strength == on


# A piece that lost speed it had was stopped by something. What is under it feels that.
func _give_way() -> void:
	if not active() or material.pending(): return
	var world: Object = material._world
	var now := {}
	var fastest := 0.0
	for shard: Dictionary in material._frame.get("shards",[]):
		if not shard.get("has_body",false): continue
		var speed := Vector2(shard.vx,shard.vy)
		if float(shard.mass) > SCRAP: fastest = maxf(fastest,speed.length()+absf(float(shard.angular_velocity))*Vector2(shard.width,shard.height).length()*0.5)
		now[int(shard.id)] = speed
		if not _speeds.has(int(shard.id)): continue
		var lost: Vector2 = _speeds[int(shard.id)]+Vector2(0,2.6)-speed
		var authored: bool = structures.authored
		if lost.length() < (0.01 if authored else BLOW): continue
		var box: Rect2 = Transform2D(float(shard.rotation),Vector2(shard.position_x,shard.position_y))*Rect2(0,0,float(shard.width),float(shard.height))
		if authored:
			for i: int in 3:
				world.object_shard_impact(floori(box.position.x+box.size.x*(0.2+0.3*i)),floori(box.end.y+2.0),lost.length(),float(shard.mass)/3.0)
			continue
		var weight: float = float(shard.mass)*lost.length()*IMPACT
		for i: int in 3: world.object_shard_strike(Vector2(box.position.x+box.size.x*(0.2+0.3*i),box.end.y+2.0),weight/3.0)
	_speeds = now
	if not collapse.is_empty(): fit_steps(fastest,_actors != null)
	_burst(world)
	var cells: PackedInt32Array = world.object_shard_fractures(FRACTURES)
	if cells.is_empty(): return
	var list: Array = []
	for i: int in range(0,cells.size(),2): list.append(Vector2i(cells[i],cells[i+1]))
	if sever(list,true).get("accepted",false):
		gave += cells.size()/32
		structures.fractured(list[0])


# What burns too fast for its place goes off like a click with the blast tool, and leans on
# what stands around it. Two a turn at most: a vessel goes up in a row of them.
const BURSTS := 2
var bursts := 0
# The layers drawn behind Play go down with it.
const BackWalls = preload("res://scripts/depth/strata_wear.gd")
var _walls: Node

## Holes in what stands there and in the layers behind it. `reach` in cells.
func hit_walls(at: Vector2, reach: float) -> void:
	if _walls != null: _walls.hit(at,reach)


func back_walls(on: bool) -> void:
	if _walls != null:
		_walls.retire()
		_walls = null
	if not on or not active(): return
	_walls = BackWalls.new()
	_walls.name = "BackWalls"
	add_child(_walls)
	if not _walls.begin(bench,material._world,_overlay.layer if is_instance_valid(_overlay) else null):
		_walls.queue_free()
		_walls = null


func _burst(world: Object) -> void:
	if float(collapse.get("burst",0.0)) <= 0.0 or not world.has_method("object_shard_bursts"): return
	var hot: PackedInt32Array = world.object_shard_bursts(BURSTS)
	var size: Vector2i = host.world_extent
	for i: int in range(0,hot.size(),3):
		var at := Vector2i(hot[i],hot[i+1])
		var reach := clampi(roundi(sqrt(float(hot[i+2]))*1.1),8,26)
		var cells: Array[Vector2i] = []
		for y: int in range(maxi(0,at.y-reach),mini(size.y,at.y+reach+1)):
			for x: int in range(maxi(0,at.x-reach),mini(size.x,at.x+reach+1)):
				if Vector2i(x,y).distance_squared_to(at) <= reach*reach: cells.append(Vector2i(x,y))
		bursts += 1
		hit_walls(Vector2(at),reach*0.85)
		if sever(cells,true).get("accepted",false):
			for side: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]: world.object_shard_strike(Vector2(at)+side*(reach+6.0),float(hot[i+2])*8.0)


func _accept_shared_response(serial: int, packet: Dictionary) -> String:
	if not active() or not is_instance_valid(_actors) or _actors != host.physical_actor_session:
		return "Actor owner retired"
	_actors.apply_workbench_results(serial,packet)
	var receipt: Dictionary = _actors.bridge.last_application
	if not receipt.get("accepted",false) or receipt.get("snapshot",-1) != serial:
		return "Actor response refused " + str(receipt.get("refusal","unavailable"))
	return ""

func _hold(reason: String) -> void:
	if is_instance_valid(_actors): _actors.set_suspended(true)
	fault = reason
	host.paused = true
	bench.cancel_step()
	bench.message = reason + ". Restore the authored start to replace this World."
	host.update_worker_frame_state()
	_refresh_controls()

func _refresh_presentation() -> void:
	if material == null or _overlay == null: return
	var rows: Array = material._drawing_rows(_overlay.appearance.is_valid())
	_overlay.selected_id = selected_id
	_overlay.publish(rows,completed_intervals)
	if _walls != null and _walls.owns_sections():
		_walls.publish_sections(rows,material._frame.get("shards",[]),completed_intervals)
	_presentation_dirty = false

func inspect(cell: Vector2i) -> Dictionary:
	if not active(): return _refuse("Enable Structures before inspecting coherent material.")
	var result: Dictionary = material.inspect(cell)
	selected_id = int(result.get("id",result.get("body_id",0)))
	if result.get("shard") is Dictionary: selected_id = int(result.shard.get("id",selected_id))
	last_action = result.duplicate(true)
	_presentation_dirty = true
	_refresh_controls()
	return result

func select_first() -> void:
	if not active(): return
	for row: Dictionary in material.frame().get("shards",[]):
		if row.get("has_body",false):
			selected_id = int(row.id)
			_presentation_dirty = true
			_refresh_controls()
			return
	selected_id = 0
	_refuse("No admitted material body exists yet. Paint disconnected Wood, then Play or single-step.")

func world_input(event: InputEvent) -> bool:
	if not active() or _pick == null or not _pick.button_pressed: return false
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed: return false
	var cell: Vector2i = host.world_cell_from_pointer_position(event.position,true)
	if cell.x < 0: return false
	inspect(cell)
	return true

func brush_admission(center: Vector2i, radius: int) -> Dictionary:
	if not active():
		return {"accepted":false,"reason":"material_owner_held",
			"message":"Structures holds this World. Restore the authored start before further painting."}
	return material.brush_admission(center,radius)

func select_support() -> void:
	if not active() or not host.paused or bench.busy():
		_refuse("Enable Structures and pause before selecting a support.")
		return
	_pick.button_pressed = false
	_support_region = Rect2i()
	_support_source.clear()
	_support_notice = ""
	bench.paint_editor.select_tool("Select")
	_panel.hide()
	bench.message = "Zoom in for individual cells. Drag up to 256 ambient Wall cells, then Structures → Withdraw Wall."

func _support_selected(region: Rect2i) -> void:
	# Borrow PAINT's existing gesture, preview, camera mapping and source.
	# Selection alone never edits terrain or transfers physical ownership.
	if not active() or not host.paused: return
	_support_region = region
	_support_source = bench.paint_editor.art_context_state().source
	_support_notice = ""

func _support_guard() -> String:
	if not active() or not host.paused: return "Enable Structures and pause to withdraw a loaded Wall support."
	if not _support_region.has_area(): return "Use PAINT Select on 1–256 ambient Wall cells. Reopen Structures to withdraw."
	if _support_region.get_area() > MaterialComponent.MAX_SUPPORT_CELLS:
		return "Selected %d cells. Reduce the rectangle to 256 or fewer." % _support_region.get_area()
	var state: Dictionary = bench.paint_editor.art_context_state()
	if state.busy or bench.busy() or bench.step_requested or bench.paint_editor.dragging:
		return "Finish the current edit or step first."
	if _support_region != state.selection or _support_source != state.source:
		return "The selection or World changed. Select the support again."
	return ""

func withdraw_support() -> Dictionary:
	var guard := _support_guard()
	if not guard.is_empty(): return _refuse(guard)
	if not bench.paint_editor._ready_to_author():
		_support_notice = "Withdrawal refused · " + bench.message
		return _refuse(bench.message)
	if not _pump(): return {"accepted":false,"reason":fault}
	var lifetime: WeakRef = weakref(self)
	var result: Dictionary = material.remove_wall_support(_support_region,_support_source)
	if lifetime.get_ref() == null: return result
	if _closing or not is_inside_tree(): return result
	last_action = result
	if result.get("requires_world_replacement",false):
		_hold("Support withdrawal held · " + str(result.reason))
		return result.duplicate(true)
	if not result.get("accepted",false):
		var reason := str(result.get("message",""))
		if reason.is_empty(): reason = str(result.get("reason","native refusal"))
		_support_notice = "Withdrawal refused · " + reason
		bench.message = _support_notice
		_refresh_controls()
		return result.duplicate(true)
	bench.paint_editor.invalidate_history("Wall support withdrawn")
	_support_notice = "Removed %d Wall cells at (%d, %d) · Play or step to observe movement." % [
		result.removed_cells,_support_region.position.x,_support_region.position.y]
	_support_region = Rect2i()
	_support_source.clear()
	bench.message = _support_notice
	return _publish_action()

func action(kind: String) -> Dictionary:
	if _actors != null and kind == "pulse":
		return _refuse("Pulse is unavailable on a shared vehicle step.")
	if not active(): return _refuse("Enable Structures before a material operation.")
	if not _pump(): return {"accepted":false,"reason":fault}
	if selected_id == 0: select_first()
	if selected_id == 0: return _refuse("Select an admitted body first.")
	var lifetime: WeakRef = weakref(self)
	var result: Dictionary = material.action(kind,selected_id,-1,segment_count)
	if lifetime.get_ref() == null: return result
	if _closing or not is_inside_tree(): return result
	last_action = result
	completed_intervals += int(last_action.get("native_ticks_advanced",0))
	completed_segments += int(last_action.get("completed_segments",0))
	if last_action.get("requires_world_replacement",false):
		_hold("Material operation held: " + str(last_action.get("reason","partial material change")))
		return last_action.duplicate(true)
	var accepted: bool = bool(last_action.get("accepted",last_action.get("ok",false)))
	bench.message = ("Material operation completed · " if accepted else "Material operation refused · ") + str(last_action.get("reason",last_action.get("outcome",kind)))
	if kind == "split":
		# FRAGMENT-CONTINUITY-005: say what the cut actually did.
		var outcome: String = str(last_action.get("split_outcome",""))
		var words: Dictionary = {"separated":"split into separate pieces","separated_deferred":"cut through; the pieces separate when a body slot frees",
			"notched":"cut a notch; the body is still one piece"}
		if accepted:
			bench.message = "Split · %s · %d cells cut" % [words.get(outcome,outcome), int(last_action.get("committed_cells",0))]
		elif not str(last_action.get("message","")).is_empty():
			bench.message = "Split refused · " + str(last_action.message)
	return _publish_action()

# A live cut between two completed turns. It is play, not authoring: the start
# keeps its uncut structure, so Restore start always brings the whole site back.
func cut(cell: Vector2i) -> Dictionary:
	return _live_edit(func() -> Dictionary: return material.cut(cell),"Cut")


# Authored collapses. Each is one guarded edit between two completed turns,
# with the same publication, custody and refusal rules as a player's cut.
func sever(cells: Array, crumble: bool = false) -> Dictionary:
	return _live_edit(func() -> Dictionary: return material.sever(cells,crumble),"Sever")


func blast(at: Vector2i, radius: int, cells: Array) -> Dictionary:
	return _live_edit(func() -> Dictionary: return material.blast(at,radius,cells),"Blast")


func crack(id: int, authored: Array) -> Dictionary:
	return _live_edit(func() -> Dictionary: return material.crack(id,authored),"Crack")


func drop_specks() -> Dictionary:
	return _live_edit(func() -> Dictionary: return material.drop_specks(),"Lay")


func lay(id: int, crumble: bool = false) -> Dictionary:
	return _live_edit(func() -> Dictionary: return material.lay(id,crumble),"Lay")


func _live_edit(edit: Callable, label: String) -> Dictionary:
	if not active(): return _refuse("Start Structures before cutting.")
	if material.pending() and not settle_for_pause(): return {"accepted":false,"reason":fault}
	if not _pump(): return {"accepted":false,"reason":fault}
	var started := Time.get_ticks_usec()
	last_action = edit.call()
	last_action["cut_usec"] = Time.get_ticks_usec()-started
	if last_action.get("requires_world_replacement",false):
		_hold(label+" held: "+str(last_action.get("reason","partial material change")))
		return last_action.duplicate(true)
	if not last_action.get("accepted",false):
		# A settled piece that finds no room is asked again later; it is not news.
		if label != "Lay":
			var why := str(last_action.get("message",""))
			bench.refuse(why if not why.is_empty() else str(last_action.get("reason","Cut refused")))
		return last_action.duplicate(true)
	bench.message = "%s · %d cells" % [label,int(last_action.get("placed",last_action.get("removed_cells",0)))]
	return _publish_action()


func _publish_action() -> Dictionary:
	var publication: Dictionary = host.simulation_worker.workbench_mechanical_publish(lease_id)
	last_action["publication"] = publication.duplicate(true)
	if not publication.get("accepted",false):
		_hold("Material operation publication held: " + str(publication.get("reason","unavailable")))
		last_action["requires_world_replacement"] = true
	_presentation_dirty = true
	_refresh_controls()
	return last_action.duplicate(true)

func capture() -> Dictionary:
	if not owns_world(): return _refuse("Structures is off; use the ordinary supported save controls.")
	var result: Dictionary = material.capture() if material != null else {"accepted":false,"reason":"material_owner_unavailable"}
	_refuse("Current native coherent-material motion and inventory cannot be reconstructed from this save format. Save the authored start, or keep this World open.")
	return result

func save_start() -> bool:
	return bench.save_setup()

func request_disable() -> void:
	if not owns_world() and not host.workbench_mechanical_replacement_required(): return
	if active() and not settle_for_pause(): return
	if _replace_confirmation == null: _build_panel()
	# Confirmation can be cancelled and resumed between physics callbacks.
	bench._cancel()
	host.paused = true
	if is_instance_valid(_actors): _actors.set_suspended(true)
	host.update_worker_frame_state()
	_replace_confirmation.popup_centered(Vector2i(620,220))

func restore_start() -> bool:
	if bench.applied.is_empty(): return false
	return bench.restore_structures_start()

func _stage_workers() -> void:
	if _workers.get_selected_id() == 0:
		host.workbench_water_options.erase("workbench_worker_threads")
	else:
		host.workbench_water_options["workbench_worker_threads"] = _workers.get_selected_id()


func apply_workers() -> bool:
	if owns_world():
		_refuse("End mechanics / Restore start before changing the native worker count.")
		return false
	if _workers == null or bench.applied.is_empty(): return false
	_stage_workers()
	return bench.apply(bench.applied,false,0,false,false,bench._generated_active,bench._material_baseline,true)

func _selected_scene() -> Dictionary:
	return Scenarios.TRANSFER if _scenario.selected == Scenarios.SCENES.size() else Scenarios.SCENES[_scenario.selected]

func load_selected_scene() -> bool:
	if _scenario == null: return false
	return load_scene(str(_selected_scene().id))

func load_scene(id: String) -> bool:
	if bench.applied.is_empty() or (not owns_world() and bench.busy()): return false
	var candidate: Dictionary = Scenarios.create(id,bench.session_policy())
	if candidate.is_empty(): return false
	candidate.rule_radius = int(bench.applied.rule_radius)
	if _workers != null and _panel.visible: _stage_workers()
	var result: bool = host.workbench_restart(candidate) if owns_world() else bench.apply(candidate)
	if result:
		bench.message = "Loading ordinary mechanical scene. Structures stays off until Enable is selected."
		if _panel != null: _panel.hide()
	return result

func _refresh_controls() -> void:
	if not is_instance_valid(_panel) or not is_instance_valid(bench): return
	var replacement_required: bool = host.workbench_mechanical_replacement_required()
	_mixed.disabled = owns_world() or _enable_pending or replacement_required
	_span_toggle.disabled = _mixed.disabled
	if _span_toggle.disabled and span.visible:
		_span_toggle.set_pressed_no_signal(false)
		_toggle_span()
	_enable.disabled = owns_world() or _enable_pending or replacement_required
	_disable.disabled = not owns_world() and not replacement_required
	_workers.disabled = owns_world() or replacement_required
	_select_support.disabled = not active() or not host.paused or bench.busy()
	var support_guard := _support_guard()
	_withdraw.disabled = not support_guard.is_empty()
	_support_status.text = support_guard
	if support_guard.is_empty():
		_support_status.text = "PAINT selection at (%d, %d) · %d × %d · ambient Wall only" % [
			_support_region.position.x,_support_region.position.y,_support_region.size.x,_support_region.size.y]
	if not _support_notice.is_empty() and active() and host.paused and (_support_region == Rect2i() or support_guard.is_empty()):
		_support_status.text = _support_notice
	var held: bool = not fault.is_empty() or _closing
	var state: String = "OFF · ordinary native Workbench"
	if owns_world(): state = ("HELD · " + fault if held else "ON · " + ("paused" if host.paused else "playing"))
	elif replacement_required: state = "ENDED · restore the authored start before continuing"
	# The entry remains visible when the popup is closed, and must not call a
	# retired, fenced native World an ordinary running Workbench after refusal.
	var entry: Button = bench.workspace_layout._buttons.get("Structures / Mechanics…")
	if entry != null:
		# Every acquired lease requires replacement after retirement. While its
		# current owner is healthy, that future fence is not a held operation.
		if owns_world():
			entry.text = "Structures HELD / Mechanics…" if held else "Structures ON / Mechanics…"
		else:
			entry.text = "Structures HELD / Mechanics…" if replacement_required else "Structures / Mechanics…"
	_status.text = "Structures %s\nNative intervals %d · mechanical segments %d · requested segments/interval %d" % [state,completed_intervals,completed_segments,segment_count]
	var selected: Dictionary = material.body_summary(selected_id) if material != null and owns_world() and selected_id > 0 else {}
	_inspector.text = "Select a material body to inspect it."
	if not selected.is_empty():
		_inspector.text = "Body %d · %d structural cells · mass %.3f · inertia %.3f\nGeometry r%d / installed r%d · %s" % [
			selected.id,selected.get("structural",0),selected.get("mass",0.0),selected.get("inertia",0.0),
			selected.get("geometry_revision",0),selected.get("applied_physics_revision",0),"sleeping" if selected.get("sleeping",false) else "awake"]
	if _diagnostics != null and _diagnostics.button_pressed:
		if uses_worker():
			_inspector.text += "\nStructures worker · %d sent · %d busy callbacks" % [worker_submissions,worker_late]
		_inspector.text += "\nShared catch-up callbacks skipped %d" % throttled_callbacks
		_inspector.text += "\nWorld generation %d · lease %d · native workers %s\nLast interval %s µs · last outcome %s" % [
			generation,lease_id,host.latest_snapshot.native_worker_request if host.latest_snapshot != null else "pending",
			last_interval.get("public_turn_usec",0),last_interval.get("reason","none")]

func retirement_custody() -> RefCounted:
	if _retirement == null and material != null and lease_id > 0:
		_retirement = Retirement.new(material.retirement_custody(),host.simulation_worker,lease_id,host.get_tree())
		_closing = true
		material = null
		lease_id = 0
	return _retirement

func shutdown(defer_viewport_free: bool = false) -> Dictionary:
	if _retirement != null: return {"closed":false,"custody_transferred":true,"rows":_retirement.rows()}
	if _closing and last_retirement.get("closed",false): return last_retirement.duplicate(true)
	_closing = true
	if material != null:
		last_retirement = material.stop(defer_viewport_free)
		if not last_retirement.get("accepted",last_retirement.get("ok",false)):
			fault = "Mechanical retirement pending; retry Restore start or the confirmed exit."
			bench.refuse(fault)
			if not last_retirement.get("deferred",false):
				push_error("Ordinary material owner retirement failed: " + str(last_retirement))
			return last_retirement.duplicate(true)
	if lease_id > 0:
		var released: Dictionary = host.simulation_worker.workbench_mechanical_release(lease_id)
		last_retirement["native_release"] = released
		if not released.get("accepted",false):
			last_retirement["closed"] = false
			return last_retirement.duplicate(true)
	lease_id = 0
	material = null
	if _overlay != null and is_instance_valid(_overlay): _overlay.clear_material()
	last_retirement["closed"] = true
	if is_inside_tree(): _refresh_controls()
	return last_retirement.duplicate(true)
