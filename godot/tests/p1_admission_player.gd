extends "res://tests/p1_stack_receipts.gd"

# P1 experimental trial only. Run Godot with --path godot
# --script res://tests/p1_admission_player.gd -- '<one traced fixture JSON>'.
# Use lift.json lift_p1 or epic-q-s8.json wd_on. The launcher supplies
# CYBERSAND_SOURCE, CYBERSAND_SUPPORT_OUT and optionally CYBERSAND_P1_LABEL.
# CYBERSAND_P1_AUTOPLAY=1 starts at 1x. Headless runs straight through,
# or CYBERSAND_P1_SMOKE=1 exercises the same frame waits and controls.
# Normal steps include a full witness. Their timing is a traced cost.
# For a separate, endpoint-only receipt run --headless with
# CYBERSAND_P1_TIMING=paced (60 Hz) or unpaced. Give each process a
# fresh path. Omit optional P1 settings on stock. No inference of sustained
# clearance, direct contact or intermediate custody from these timings.
#
# Reuse the frozen rubble probe's authoring, command and witness methods.
# Limit the operator to stepping, pacing and replay. No solver edits.
const RATES := [0.125, 0.25, 0.5, 1.0]
var timing_mode := OS.get_environment("CYBERSAND_P1_TIMING")
var timing_origin := 0
var toolbar: PanelContainer
var play_button: Button
var next_button: Button
var reset_button: Button
var pace: OptionButton
var phase_label: Label
var motion_label: Label
var path_label: Label
var trace_label: Label
var run_live := false
var one_step := false
var finished := false
var closing := false
var deadline := 0
var replay_index := 0
var observation_index := 0
var rewind_count := 0
var tip_max := 0.0
var first_clear := -1
var pairs_at_clear := 0
var total_intervals := 0
var ready_pose: Dictionary
var costs: Array = []
var interactive := false
var last_row: Dictionary

func _button(row: Container, title: String, on_press: Callable) -> Button:
	var control := Button.new()
	control.text = title
	control.pressed.connect(on_press)
	row.add_child(control)
	return control

func _line(panel: Container, tint: Color) -> Label:
	var line := Label.new()
	line.add_theme_color_override("font_color", tint)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(line)
	return line

func _toggle() -> void:
	run_live = not run_live
	play_button.text = "Pause" if run_live else "Resume"
	next_button.disabled = run_live
	deadline = 0
	_status_line()

func _status_line() -> void:
	var state := "Playing" if run_live else "Paused"
	phase_label.text = "%s   %d / %d intervals   •   solver %d" % [
		state, evidence.post.size(), total_intervals, workshop._owner._manual_step_count]

func _close_session() -> void:
	if finished:
		workshop._retire_world()
		quit()
	else:
		closing = true

func _restart() -> void:
	if not finished:
		return
	finished = false
	reset_button.disabled = true
	workshop._retire_world()
	workshop.queue_free()
	await process_frame
	toolbar = null
	replay_index += 1
	witness = []
	witness_on = false
	target_id = -1
	receiver_id = -1
	cargo_id = -1
	chip_source_id = -1
	observation_index = 0
	rewind_count = 0
	tip_max = 0.0
	first_clear = -1
	pairs_at_clear = 0
	costs = []
	deadline = 0
	run_live = false
	one_step = false
	report = {"schema":"cybersand.owner-playthrough-m5.v1", "inputs":[], "observations":[]}
	run.call_deferred()

# Layout and inspection can republish the ordinary shortcut hint after
# presentation. Keep the trial's own controls authoritative on redraw.
func _trial_inspector() -> void:
	if is_instance_valid(workshop) and is_instance_valid(workshop._detail):
		var panel: Label = workshop._detail
		if panel.text.contains("Click a body in the world"):
			panel.text = panel.text.get_slice("Click a body in the world", 0).strip_edges()

func _mount() -> void:
	if not process_frame.is_connected(_trial_inspector):
		process_frame.connect(_trial_inspector)
	var action := "Straight withdrawal" if config.has("withdraw_at") else "Lift"
	var label := OS.get_environment("CYBERSAND_P1_LABEL").strip_edges().left(64)
	root.title = "CyberSand Workbench | P1 | " + action
	# Only this controller may issue commands while the probe owns the scene.
	workshop.set_process_input(false)
	workshop.set_process_unhandled_input(false)
	workshop.set_process_unhandled_key_input(false)
	var column: VBoxContainer = workshop._control_column
	for child in column.get_children():
		child.visible = child.get_index() < 2
	column.get_child(0).text = "CYBERSAND   /   %s    %s" % [action.to_upper(), label]
	column.get_child(1).text = "P1 trial   •   Coupling %s   •   %d segments   •   1/60 s per interval   •   Positive Y points down" % [
		str({0:"off", 1:"on"}.get(evidence.player.coupling_readback, "unknown")),
		int(evidence.post_segments)]
	for item in workshop.find_children("*", "BaseButton", true, false):
		if item is BaseButton:
			item.disabled = true
	toolbar = PanelContainer.new()
	column.add_child(toolbar)
	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation", 8)
	toolbar.add_child(panel)
	var controls := HFlowContainer.new()
	controls.add_theme_constant_override("h_separation", 10)
	panel.add_child(controls)
	play_button = _button(controls, "Play", _toggle)
	next_button = _button(controls, "Next interval", func() -> void: one_step = true)
	pace = OptionButton.new()
	for rate: float in RATES:
		pace.add_item("Pace   " + str(rate) + "×")
	pace.select(1)
	controls.add_child(pace)
	reset_button = _button(controls, "Restart", _restart)
	reset_button.disabled = true
	_button(controls, "Close trial", _close_session)
	phase_label = Label.new()
	controls.add_child(phase_label)
	motion_label = _line(panel, Color("#83dfcf"))
	path_label = _line(panel, Color("#e7eff4"))
	trace_label = _line(panel, Color("#f2cc86"))
	workshop._selected = cargo_id
	workshop._set_renaissance_view(4)
	workshop._view_focus_world = Vector2(256, 170 if config.has("withdraw_at") else 156)
	workshop._layout()

func _present_interval(row: Dictionary) -> void:
	# All visible motion is read from the owner's current published snapshot.
	workshop._present()
	workshop._detail.text = workshop._detail.text.get_slice("Click a body in the world", 0).strip_edges()
	workshop._m5_details.text = workshop._m5_details.text.get_slice("Shift-click", 0).strip_edges()
	_status_line()
	var r: Dictionary = row.receiver
	var c: Dictionary = row.cargo
	var start: Dictionary = ready_pose
	var title := "from setup"
	var start_index: int = int(config.get("withdraw_at", 3)) - 1
	if start_index >= 0 and evidence.post.size() > start_index:
		start = evidence.post[start_index]
		title = "from removal" if config.has("withdraw_at") else "from sample %d" % (start_index+1)
	motion_label.text = "Accepted ΔY %s   ·   receiver %+.3f   ·   cargo %+.3f cells     |     Cargo angle %+.2f°   ·   peak %.2f°" % [
		title, r.y-start.receiver.y, c.y-start.cargo.y, rad_to_deg(c.rotation), tip_max]
	if evidence.post.is_empty():
		path_label.text = "The receiver starts below the RedBrick row. Follow the cargo above it."
		trace_label.text = "Play advances live physics. Step through the short measured sequence one interval at a time."
		return
	var x: Dictionary = witness[-1]
	var timing: Dictionary = costs[-1]
	path_label.text = "Vertical gap %+.3f cells   ·   path cells %d   ·   coupled pairs %d   ·   rewinds %d   ·   owner step %.2f ms (traced)" % [
		x.gap, x.rubble_cells, x.pairs, rewind_count, timing.step_usec / 1000.0]
	if config.has("withdraw_at"):
		trace_label.text = "Floor removal pending." if not evidence.has("withdraw") else "Floor removed. No clear path yet."
		if config.get("withdraw_sham", false):
			trace_label.text = "Sham trial. The receiver floor stays in place."
		if first_clear >= 0:
			trace_label.text = "First clear at solver %d   •   %d later pairs. Review the full receipt for sustained clearance and descent." % [
				first_clear, x.pairs-pairs_at_clear]
	else:
		trace_label.text = "Watch for tipping. Displacement uses body origins. Rewinds count rejected moves in the measurement window."

func _authority() -> Array:
	var state: Array = []
	for id in workshop._owner._material_bodies:
		var n: RigidBody2D = workshop._owner._material_bodies[id].node
		var rid := n.get_rid()
		state.append([id, rid, PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM),
			PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
			PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
			PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING),
			PhysicsServer2D.body_get_space(rid), PhysicsServer2D.body_get_shape_count(rid),
			PhysicsServer2D.body_get_mode(rid), PhysicsServer2D.body_get_collision_layer(rid),
			PhysicsServer2D.body_get_collision_mask(rid), PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_MASS),
			PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA),
			PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)])
	return state

func _isolate_render_nodes() -> bool:
	# Flush pending Node2D transform notifications exactly once, BEFORE
	# the setup steps. Even a same-pose visual write can round a rotated
	# basis on the next process frame. The manually stepped space owns all
	# transforms. The Workshop draws from its snapshots, not these nodes.
	var initial := _authority()
	for id in workshop._owner._material_bodies:
		var node: RigidBody2D = workshop._owner._material_bodies[id].node
		node.force_update_transform()
		node.set_notify_transform(false)
	return _authority() == initial

func _wait_for_input() -> bool:
	var initial := _authority()
	_present_interval(last_row)
	while not closing:
		await process_frame
		if one_step or (run_live and Time.get_ticks_usec() >= deadline):
			break
	if closing:
		_finish("OPERATOR_CANCELLED")
		return false
	if _authority() != initial:
		evidence["before_pause"] = initial
		evidence["after_pause"] = _authority()
		_finish("RENDER_AUTHORITY_DRIFT")
		return false
	one_step = false
	var now := Time.get_ticks_usec()
	var period := int(1000000.0 / (60.0 * RATES[pace.selected]))
	# Keep at most one frame of lateness. A slow frame must never skip a tick.
	deadline = maxi(now, deadline + period) if deadline > 0 else now + period
	return true

func _summarize() -> void:
	for index: int in range(observation_index, witness.size()):
		var x: Dictionary = witness[index]
		if x.phase != "native" or x.get("missing", false):
			continue
		# Match the strict J3 and W3 windows. Setup contact is excluded.
		if evidence.post.size() > int(config.get("withdraw_at", 3)):
			for response: Dictionary in x.get("responses", []):
				if response.rewind and response.id in [receiver_id, cargo_id]:
					rewind_count += 1
		if x.has("c_pose"):
			tip_max = maxf(tip_max, absf(rad_to_deg(x.c_pose[2])))
		if first_clear < 0 and x.solver > evidence.get("withdraw_solver", 2147483647) and x.gap >= 1.0 and x.rubble_cells == 0:
			first_clear = x.solver
			pairs_at_clear = x.pairs
	observation_index = witness.size()


func _timing_frontier() -> Dictionary:
	# Outside the measured owner-step window. Include actual custody at
	# both ends for comparison with the fully traced reference run.
	var roster: Array = []
	for item: Dictionary in workshop._owner.m5_presentation_status(true).get("motion", []):
		var cell := Vector2i(item.position[0], item.position[1])
		var inspected: Dictionary = workshop._world.object_shard_inspect_cell(cell)
		roster.append([int(item.serial), cell.x, cell.y, int(item.material),
			str(inspected.get("owner", "")), int(inspected.get("material", -1))])
	return {"solver":workshop._owner._manual_step_count, "tick":workshop._world.get_tick_index(),
		"receiver":_body(receiver_id), "cargo":_body(cargo_id), "custody":roster,
		"interval":workshop._last_interval_observation.duplicate(true),
		"stop":workshop._terminal_interval_failure.duplicate(true)}

func _finish_timing(verdict: String) -> void:
	# Stock main has no motion observer. Never synthesize a full probe receipt.
	evidence["schema"] = "cybersand.p1-owner-time.v1"
	evidence["classification"] = verdict
	var path := OS.get_environment("CYBERSAND_SUPPORT_OUT")
	var saved := false
	if not path.is_empty() and not FileAccess.file_exists(path):
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify(evidence, "", true, true))
			file.flush()
			saved = file.get_error() == OK
			file.close()
	print("P1_TIMING ", timing_mode, " ", verdict, " ", path, " saved=", saved)
	if is_instance_valid(workshop):
		workshop._retire_world()
		workshop.free()
	quit(0 if saved and verdict == "RECORDED_NOT_ADJUDICATED" else 1)

func _time_step(commands: Array[Dictionary], index: int) -> bool:
	# The cadence is an absolute 60 Hz schedule. Do not skip or invent
	# owner intervals if the host falls behind. No rendering or trace hooks.
	var target := timing_origin + roundi(index * 1000000.0 / 60.0)
	if timing_mode == "paced":
		var wait := target - Time.get_ticks_usec()
		if wait > 0:
			OS.delay_usec(wait)
	var started := Time.get_ticks_usec()
	var ok: bool = workshop._step(commands)
	var stop := Time.get_ticks_usec()
	var info: Dictionary = workshop._last_interval_observation
	var solver: int = workshop._owner._manual_step_count
	var tick: int = workshop._world.get_tick_index()
	var accepted: bool = ok and info.get("accepted", false) and info.get("reason") == "interval_completed" \
		and info.get("physics_step_after") == solver and info.get("native_tick_after") == tick \
		and solver == evidence.timing.start.solver + (index+1)*evidence.post_segments \
		and tick == evidence.timing.start.tick + index+1 and info.get("consumed_delta") == 1.0 / 60.0 \
		and info.get("native_consumed_delta") == 1.0 / 60.0
	costs.append({"step_usec":stop-started, "started":started, "accepted":accepted, "tick":tick,
		"solver":solver, "deadline_usec":target if timing_mode == "paced" else null,
		"pace":1.0 if timing_mode == "paced" else 0.0, "commands":commands})
	return accepted

func _finish(verdict: String) -> void:
	if not timing_mode.is_empty():
		_finish_timing(verdict)
		return
	if not interactive or not is_instance_valid(toolbar) or DisplayServer.get_name() == "headless":
		super._finish(verdict)
		return
	evidence["classification"] = verdict
	evidence["events"] = workshop._diagnostic_events.duplicate(true)
	evidence["motion_trace"] = workshop._owner.motion_trace()
	evidence["last"] = _sample()
	var save_path := OS.get_environment("CYBERSAND_SUPPORT_OUT")
	if save_path.is_empty():
		save_path = "user://p1-live.json"
	var base := save_path.get_basename()
	var copy := 0
	while FileAccess.file_exists(save_path):
		copy += 1
		save_path = "%s-%d.json" % [base, copy]
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(evidence, "\t", true, true))
		f.close()
		print("P1 trial ", verdict, " ", save_path)
	if closing:
		workshop._retire_world()
		quit()
		return
	finished = true
	play_button.disabled = true
	next_button.disabled = true
	reset_button.disabled = false
	pace.disabled = true
	phase_label.text = ("Recorded" if f else "Receipt write failed") + "   •   %d intervals" % evidence.post.size()
	phase_label.tooltip_text = save_path
	if verdict != "RECORDED_NOT_ADJUDICATED":
		phase_label.text = "Held   •   " + verdict
		trace_label.text = str(workshop._terminal_interval_failure.get("reason", "Inspect the saved refusal receipt."))

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var raw: Variant = JSON.parse_string(args[-1]) if not args.is_empty() else null
	var timed := not timing_mode.is_empty()
	if timed and (timing_mode not in ["paced", "unpaced"] or DisplayServer.get_name() != "headless"):
		push_error("Choose paced or unpaced timing in a headless process.")
		quit(1)
		return
	if not raw is Dictionary or (not timed and not raw.get("trace_relocations", false)) \
			or raw.has("kick_cargo") or raw.has("fork_cargo_angular") or raw.has("fork_cargo_pose"):
		push_error("Pass a traced lift or straight withdrawal fixture as the last JSON argument.")
		quit(1)
		return
	if int(raw.get("post_intervals", 12)) < 1 or int(raw.get("fork_index", 18)) < 0:
		push_error("A valid fork and at least one measurement interval are required.")
		quit(1)
		return
	config = raw
	evidence = {"schema":"cybersand.p1-rubble-coupling.v1","config":config,
		"engine":Engine.get_version_info(),"source":OS.get_environment("CYBERSAND_SOURCE"),
		"native_sha":FileAccess.get_sha256("res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"),
		"rapier_sha":FileAccess.get_sha256("res://addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"),
		"probe_sha":FileAccess.get_sha256("res://tests/p1_admission_player.gd"),
		"custody_probe_sha":FileAccess.get_sha256("res://tests/p1_stack_receipts.gd"),
		"rubble_probe_sha":FileAccess.get_sha256("res://tests/probe_object_shard_p1_rubble.gd"),
		"base_probe_sha":FileAccess.get_sha256("res://tests/probe_object_shard_p1_receiver.gd")}
	if OS.get_name() == "Linux":
		evidence.native_sha = FileAccess.get_sha256("res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so")
		evidence.rapier_sha = FileAccess.get_sha256("res://addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = 3
	workshop._workers = int(config.get("workers",1))
	workshop._jam_mode = int(config.get("jam",1))
	workshop._debris_sleep = false
	workshop._shared_acceleration_scene = bool(config.get("shared60",false))
	workshop._replace_world()
	workshop._segments = int(config.get("segments",8))
	await process_frame
	await process_frame
	var w: Object = workshop._world
	if workshop._stopped or workshop._owner == null or w == null:
		_finish("RUNTIME_OR_SCENE_REFUSED")
		return
	var stock_owner: bool = not workshop._owner.has_method("set_supported_rest")
	var stock_world: bool = not w.has_method("object_shard_set_support_reaction")
	if stock_owner != stock_world:
		_finish("RUNTIME_OR_SCENE_REFUSED")
		return
	if stock_owner:
		if not timed:
			_finish("STOCK_REQUIRES_TIMING_MODE")
			return
		for key in ["rest", "mode", "mode_initial", "pair", "coupling", "coupling_at_fork", "transit",
				"transit_at_fork", "rotation_slide", "subcell", "drain", "coupling_drain"]:
			if config.has(key):
				_finish("UNSUPPORTED_STOCK_MODE_" + key)
				return
	else:
		if not ("diagnostic_step_observer" in workshop._owner):
			_finish("RUNTIME_OR_SCENE_REFUSED")
			return
		evidence["set_rest"] = workshop._owner.set_supported_rest(int(config.get("rest",0)))
		evidence["set_mode_initial"] = w.object_shard_set_support_reaction(int(config.get("mode_initial",0)))
		if config.has("pair"):
			evidence["set_pair"] = w.object_shard_set_shared_wedge(int(config.pair))
		if config.has("coupling") and w.has_method("object_shard_set_rubble_coupling"):
			evidence["set_coupling"] = w.object_shard_set_rubble_coupling(int(config.coupling))
		elif config.has("coupling"):
			_finish("COUPLING_UNAVAILABLE")
			return
		# Opt-in P1 in-transit custody prototype (default off; inert when absent).
		if config.has("transit"):
			if not w.has_method("object_shard_set_rubble_transit"):
				_finish("TRANSIT_UNAVAILABLE")
				return
			evidence["set_transit"] = w.object_shard_set_rubble_transit(int(config.transit),1.0/(60.0*float(config.get("segments",8))))
		if bool(config.get("rotation_slide",false)):
			if not w.has_method("object_shard_set_rubble_rotation_slide"):
				_finish("ROTATION_SLIDE_UNAVAILABLE")
				return
			evidence["set_rotation_slide"] = w.object_shard_set_rubble_rotation_slide(true)
		if bool(config.get("subcell",false)):
			if not w.has_method("object_shard_set_rubble_subcell"):
				_finish("SUBCELL_UNAVAILABLE")
				return
			evidence["set_subcell"] = w.object_shard_set_rubble_subcell(true)
	if not await _prepare_stack():
		_finish("STACK_AUTHORING_REFUSED")
		return
	if not _isolate_render_nodes():
		_finish("SETUP_AUTHORITY_DRIFT")
		return
	evidence["ids"] = {"receiver":receiver_id,"cargo":cargo_id}
	if not timed:
		var trace: Array[int] = [receiver_id,cargo_id]
		workshop._owner.set_motion_trace(trace)
		workshop._owner.diagnostic_step_observer = _observe
	var rows: Array = []
	evidence["rows"] = rows
	var prewake := int(config.get("prewake",0))
	var fork_index: int = int(config.get("fork_index",18))
	for i: int in range(fork_index + 1):
		if i == prewake:
			evidence["prewake"] = workshop._wake_brick_region(Vector2i(248,160),Vector2i(263,166))
		if not workshop._step(_none()):
			if not timed:
				rows.append(_row(0))
			_finish("SETUP_HELD")
			return
		if not timed:
			rows.append(_row(0))
	if not timed:
		evidence["fork"] = rows[-1].duplicate(true)
	if config.has("chip_source"):
		evidence["census_fork"] = _census()
	if not stock_owner:
		var mode: int = int(config.get("mode",0))
		evidence["mode_set"] = w.object_shard_set_support_reaction(mode)
		evidence["mode_readback"] = int(w.object_shard_support_reaction_status(false).get("mode",-1))
		if bool(config.get("drain",false)) and not evidence.mode_set.get("accepted",false):
			evidence["drain_rest_off"] = workshop._owner.set_supported_rest(0)
			evidence["drain_step"] = workshop._step(_none())
			rows.append(_row(0))
			evidence["mode_retry"] = w.object_shard_set_support_reaction(mode)
			evidence["mode_readback"] = int(w.object_shard_support_reaction_status(false).get("mode",-1))
		# Coupling switched on at the fork: refusal while a movable seal is live is
		# evidence; with "drain", Rest off for one old-mode interval, then retry.
		if config.has("coupling_at_fork"):
			evidence["coupling_set"] = w.object_shard_set_rubble_coupling(int(config.coupling_at_fork))
			evidence["coupling_readback"] = int(w.object_shard_rubble_coupling_status(false).get("mode",-1))
			if bool(config.get("coupling_drain",false)) and not evidence.coupling_set.get("accepted",false):
				evidence["coupling_drain_rest_off"] = workshop._owner.set_supported_rest(0)
				evidence["coupling_drain_step"] = workshop._step(_none())
				rows.append(_row(0))
				evidence["coupling_retry"] = w.object_shard_set_rubble_coupling(int(config.coupling_at_fork))
				evidence["coupling_readback"] = int(w.object_shard_rubble_coupling_status(false).get("mode",-1))
		# Opt-in P1 transit prototype switched on at the fork (fork state stays stock).
		if config.has("transit_at_fork"):
			evidence["transit_set"] = w.object_shard_set_rubble_transit(int(config.transit_at_fork),1.0/(60.0*float(config.get("segments",8))))
	if config.has("post_segments"):
		workshop._segments = int(config.post_segments)
	evidence["post_segments"] = workshop._segments
	evidence["fork_post_switch"] = _timing_frontier() if timed else _row(0)
	var gnode: RigidBody2D = workshop._owner._material_bodies[receiver_id].node
	var gdirect: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(gnode.get_rid())
	evidence["gravity"] = [gdirect.total_gravity.x,gdirect.total_gravity.y]
	var drive := Vector2(float(config.get("drive",[0.0,0.0])[0]),float(config.get("drive",[0.0,0.0])[1]))
	var offset := Vector2(float(config.get("drive_offset",[0.0,0.0])[0]),float(config.get("drive_offset",[0.0,0.0])[1]))
	var com_local: Vector2 = PhysicsServer2D.body_get_param(gnode.get_rid(),PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	var basis: Transform2D = PhysicsServer2D.body_get_state(gnode.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	evidence["receiver_com_offset"] = [basis.basis_xform(com_local).x,basis.basis_xform(com_local).y]
	if offset != Vector2.ZERO:
		offset += basis.basis_xform(com_local)
	evidence["applied_offset"] = [offset.x,offset.y]
	witness_on = not timed
	if not timed:
		_observe("fork")
	evidence["witness"] = witness
	var post: Array = []
	evidence["post"] = post
	total_intervals = int(config.get("post_intervals",12))
	interactive = not timed and (DisplayServer.get_name() != "headless" or OS.get_environment("CYBERSAND_P1_SMOKE") == "1")
	ready_pose = evidence.fork_post_switch
	last_row = ready_pose
	tip_max = absf(rad_to_deg(ready_pose.cargo.rotation))
	evidence["player"] = {"steps":costs,"label":OS.get_environment("CYBERSAND_P1_LABEL"),
		"coupling_readback":int(w.object_shard_rubble_coupling_status(false).get("mode",-1)) if w.has_method("object_shard_rubble_coupling_status") else null,
		"display":DisplayServer.get_name(),"replay":replay_index}
	if interactive:
		_mount()
		if DisplayServer.get_name() == "headless" or OS.get_environment("CYBERSAND_P1_AUTOPLAY") == "1":
			pace.select(3)
			_toggle()
	if timed:
		evidence["timing"] = {"mode":timing_mode, "stock_owner":stock_owner,
			"start":ready_pose, "expected":total_intervals, "scope":"owner step only"}
		timing_origin = Time.get_ticks_usec()
	for i: int in range(total_intervals):
		if interactive and not await _wait_for_input():
			return
		# P1 support withdrawal (opt-in): at post interval withdraw_at, before
		# stepping, remove the floor support group (0) or, for the sham, an
		# equally sized remote ambient Wall strip, and scan the cells under the
		# receiver. Both use the same owner-visible gallery removal command.
		if config.has("withdraw_at") and i == int(config.withdraw_at):
			var group: int = 0
			if bool(config.get("withdraw_sham",false)):
				workshop._gallery_recipe.support_groups.append({"name":"remote sham Wall","rectangles":[Rect2i(32,224,40,2)]})
				group = workshop._gallery_recipe.support_groups.size() - 1
			evidence["withdraw_solver"] = workshop._owner._manual_step_count
			evidence["withdraw_ledger_total"] = int(w.object_shard_rubble_coupling_status(false).get("total",-1)) if w.has_method("object_shard_rubble_coupling_status") else -1
			evidence["withdraw"] = await _withdraw(group)
			evidence["withdraw_gap"] = _gap(Rect2i(248,170,16,2))
			if not evidence.withdraw.get("committed",false):
				_finish("WITHDRAWAL_REFUSED")
				return
		var commands: Array[Dictionary] = []
		if drive != Vector2.ZERO and i >= int(config.get("drive_from",0)):
			if offset == Vector2.ZERO:
				commands = [{"kind":"force","body_id":receiver_id,"force":drive,"torque":0.0}]
			else:
				commands = [{"kind":"force_at","body_id":receiver_id,"force":drive,"offset":offset}]
		if i >= int(config.get("drive_until",1000000)):
			commands = []
		if timed:
			if not _time_step(commands, i):
				evidence.timing["end"] = _timing_frontier()
				_finish("TIMING_INTERVAL_REFUSED")
				return
			continue
		var started := Time.get_ticks_usec()
		var ok: bool = workshop._step(commands)
		costs.append({"step_usec":Time.get_ticks_usec()-started, "started":started, "accepted":ok,
			"pace":RATES[pace.selected] if interactive else 0})
		post.append(_row(0))
		post[-1]["commands"] = commands.duplicate(true)
		if w.has_method("object_shard_rubble_coupling_status"):
			post[-1]["coupling"] = w.object_shard_rubble_coupling_status(true)
		if not ok:
			_finish("POST_HELD")
			return
		last_row = post[-1]
		_summarize()
	if timed:
		var last: Dictionary = costs[-1]
		evidence.timing["first_start_to_last_start_usec"] = last.started - costs[0].started
		evidence.timing["elapsed_usec"] = last.started + last.step_usec - timing_origin
		evidence.timing["end"] = _timing_frontier()
		if config.has("chip_source"):
			evidence["census_end"] = _census()
		if w.has_method("object_shard_rubble_coupling_status"):
			evidence["coupling_final"] = w.object_shard_rubble_coupling_status(true)
		_finish("RECORDED_NOT_ADJUDICATED")
		return
	if interactive:
		var terminal := _authority()
		_present_interval(last_row)
		await process_frame
		if _authority() != terminal:
			_finish("RENDER_AUTHORITY_DRIFT")
			return
	# This roster follows the World tick and can differ from the last
	# segment witness. Compare like frontiers with untraced timing.
	evidence.player["end"] = _timing_frontier()
	evidence.player["rewinds_in_window"] = rewind_count
	evidence.player["peak_cargo_degrees"] = tip_max
	evidence.player["first_clear_solver"] = first_clear
	witness_on = false
	if config.has("chip_source"):
		evidence["census_end"] = _census()
	if w.has_method("object_shard_rubble_coupling_status"):
		evidence["coupling_final"] = w.object_shard_rubble_coupling_status(true)
	_finish("RECORDED_NOT_ADJUDICATED")
