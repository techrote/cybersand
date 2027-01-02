extends "res://scripts/workbench_test_boot.gd"

## Keep the actual editor and both history owners paused. Test play is an
## ordinary fresh Workbench in a disposable profile. Only the bounded authored
## document crosses this boundary, never runtime cells, leases or preferences.
const Setup = preload("res://scripts/workbench_setup.gd")
const Baseline = preload("res://scripts/workbench_material_baseline.gd")
const Layers = preload("res://scripts/depth/workbench_layer_document.gd")
var _survey := -1
var _interval := 0
var _target := {}
var _trial_started := false
var _trial_result := {}


var wb: Control
var child := false
var last_result := {}
var result_serial := 0
var _pid := -1
var _writer: Thread
var _started := 0
var _cancelled := false
var _stopping := false
var _ready_frame := -1
var _ready_sent := false
var _usable := false
var _root := ""
var _identity := ""
var _hold: AcceptDialog
var _return_button: Button
var _next_poll := 0
var _accepted := false
var _probe := false
var _deadline := 0
var _record := {}
var _serial := 0
var _next_report := 0
var _stages: Array = []
var _linked: Array = []
var _generation := 0
var _start_pilot := 0
var _closing := false
# A copy that breaks: Structures takes the World over after the start is accepted, and Again
# makes a new Main. What was accepted then waits in the tree for the Main that follows.
const REPLACED := 9
const RUN := &"workbench_test_play_run"
var _breaks := false
var _map := {}
var _eligible := true
var _requested_pilot := 0
# A kept version of the start to copy instead of the one on the canvas, and whose machines to expect back.
var _version := {}
var _sent := {}
# What a kept version is asked to do in its copy, and who watches it there.
const Witness = preload("res://scripts/worldsmith/witness.gd")
const REPORT_BYTES := 65536         # a measured try brings its time line and two small pictures of the map
var _witness: RefCounted


# Explicit replacement invalidates the entire attempt, even for another map
# with identical actors and jobs. Again alone carries the same attempt.
func replaced() -> void:
	if not child or not get_tree().has_meta(RUN): return
	_eligible = false
	get_tree().get_meta(RUN)["eligible"] = false


func mount(bench: Control) -> void:
	wb = bench
	name = "WorkbenchTestPlay"
	wb.add_child(self)
	set_process(false)
	child = get_tree().has_meta(META)
	if child:
		wb.actions.register_action("play.return","Return to editor","Discard this test copy and keep the original editor.",return_to_editor)
		if get_tree().has_meta(RUN): _resume.call_deferred(get_tree().get_meta(RUN))
	else:
		wb.actions.register_action("play.test","Test authored start…",
			"Open a disposable Workbench. Close it to resume painting. Uses saved-start settings, not live state.",request,reason)


func running() -> bool:
	return _writer != null or _pid > 0


func reason() -> String:
	if child or running(): return "A test is already open."
	if OS.get_name() not in ["Windows","Linux"] or not FileAccess.file_exists(_project().path_join("project.godot")):
		return "Test play needs the desktop project or its portable evaluator."
	if wb.busy() or wb.applied.is_empty() or wb.host.latest_snapshot == null:
		return "Wait for an installed, idle Workbench."
	if wb.breakable.wanted and not breaking(): return "Wait for Breakable to become active or switch it off."
	if not wb.host.paused or not wb.host.latest_snapshot.paused:
		return "Pause the editor and wait for its acknowledgement."
	if wb._camera_gesture_active() or wb._pan or wb._stream.button_pressed:
		return "Finish the gesture or stop the source first."
	# Breakable holds the World for the author too, but the test starts from the authored copy.
	if (wb.host.workbench_mechanical_active() and not breaking()) or wb._mechanical_owner_retired():
		return "Test play starts from a map without a Structures lease."
	if wb.host.physical_actor_session != null and wb.host.physical_actor_session.has_tracked_cargo():
		return "Deposit the tracked cargo before test play."
	if wb.paint_editor.recovery_required(): return "Undo the partial edit or Restore start first."
	if is_instance_valid(wb.strata) and (wb.strata.authoring_busy() or not wb.strata._pending.is_empty() or wb.strata._apply_serial > 0):
		return "Finish the current layer operation first."
	var draft: String = wb.course_draft_block_reason()
	if not draft.is_empty(): return draft
	var blocked: String = wb._save_block_reason()
	return wb.authored_world_change_block_reason() if blocked.is_empty() else blocked


func breaking() -> bool:
	return is_instance_valid(wb.breakable) and wb.breakable.wanted and wb.breakable.awake


# The worker owns only these detached values and its unique output file.
# Keep the live layer owner, host, renderer and all UI on the main thread.
static func _write_start(root: String, start: Dictionary, generated: Dictionary,
		baseline: Dictionary, document: Dictionary) -> Dictionary:
	var label := "test-" + root.get_file()
	var path := ProjectSettings.globalize_path(Setup._path(label))
	if FileAccess.file_exists(path): return {"error":"Temporary name is already in use."}
	if FileAccess.file_exists(root.path_join(CLOSE)): return {}
	var kind := "ordinary"
	var error := ""
	if not document.is_empty():
		kind = "layered"
		error = Layers.write_named(label,start,generated,baseline,document)
	elif not generated.is_empty():
		# Transport the exact generated bytes without regenerating the map.
		kind = "generated"
		error = Layers.write_named(label,start,generated,{},Layers.default_document(Setup.extent_of(start)))
	elif not baseline.is_empty():
		kind = "baseline"
		error = Baseline.write_named(label,start,baseline)
	else:
		error = Setup.write_named(label,start)
	if not error.is_empty(): return {"error":error}
	var destination := root.path_join(START)
	if DirAccess.rename_absolute(path,destination) != OK:
		DirAccess.remove_absolute(path)
		return {"error":"Could not transfer the isolated authored document."}
	var digest := FileAccess.get_sha256(destination)
	if digest.length() != 64: return {"error":"Could not verify the test copy."}
	return {"digest":digest,"kind":kind}


func _stage() -> bool:
	var start: Dictionary = (_version.setup if not _version.is_empty() else wb.authored_start()).duplicate(true)
	_sent = start
	_requested_pilot = int(start.get("start_pilot",0))
	if _requested_pilot == 0 and not start.has(Setup.ROUTE_EVENTS) and wb.pilot_id() > 0 and not wb.actor(start,wb.pilot_id()).is_empty():
		_requested_pilot = wb.pilot_id()
		start.start_pilot = _requested_pilot
	_stages = start.get(Setup.ROUTE_EVENTS,[])
	var document: Dictionary = wb.strata.layer_owner.document() if is_instance_valid(wb.strata) and wb.strata.has_document() else {}
	if not _version.is_empty(): document = _version.document
	var look := FileAccess.open(_root.path_join(LOOK),FileAccess.WRITE)
	if look == null: return false
	var settings := {"driver":RenderingServer.get_current_rendering_driver_name(),
		"method":RenderingServer.get_current_rendering_method(),"light":wb.lighting.values,"breakable":_version.get("breaks",breaking()),
		"water":Marshalls.variant_to_base64(wb.host.accepted_water_settings()),"tools":wb.breakable.choices()}
	if not _probe: settings.window = _window_plan(get_window())
	if _version.has("plan"): settings.plan = _version.plan
	var stored := look.store_string(JSON.stringify(settings,"",true,true))
	look.close()
	if not stored: return false
	_writer = Thread.new()
	return _writer.start(_write_start.bind(_root,start,_version.get("generated",wb._generated_active).duplicate(true),
		_version.get("baseline",wb._material_baseline).duplicate(true),document)) == OK


func _spawn(staged: Dictionary) -> bool:
	_identity = ".".join([_root.get_file(),staged.digest,staged.kind,"verify" if _probe else "play"])
	if _survey>=0: _identity += ".%d.%d" % [_survey,_interval]
	var args := _process_args(_root.path_join("boot.log"))
	args.append_array(PackedStringArray(["--headless","--",BOOT+_identity]))
	if Panorama.admits(Setup.extent_of(wb.applied)): args.append("--panorama")
	_pid = OS.create_process(OS.get_executable_path(),args)
	return _pid > 0


func request() -> bool:
	_version = {}
	return _launch(-1,0)


## The same disposable copy, made from a kept version instead of the canvas. What happened to its
## ties and hung pieces comes back as `last_result.seen`: numbers to read, never a changed start.
##
## `plan` is what the copy does by itself and what it looks at (see worldsmith/witness.gd).
func try_version(record: Dictionary, breaks: bool, plan := {}) -> bool:
	_version = {"setup":record.setup,"generated":record.generated,"baseline":record.baseline,"document":record.document,"breaks":breaks}
	if not plan.is_empty():
		if not Witness.plan_ok(plan,Setup.extent_of(record.setup)):
			_version = {}
			return wb.refuse("The plan for this try cannot be read.")
		_version.plan = plan
		if not plan.acts.is_empty() or not plan.watch.is_empty(): _version.breaks = true
	if _launch(-1,0): return true
	_version = {}
	return false


static func seen_ok(value: Variant) -> bool:
	if not value is Dictionary or not Setup._keys(value,["tick","breaks","ties","held","hung","hanging","loose","cut","fell"]+(["told"] if value.has("told") else [])) or (value.has("told") and not Witness.report_ok(value.told)) or not value.breaks is bool: return false
	for key: String in ["tick","ties","held","hung","hanging","loose"]: if not Setup._integer(value[key],0,2147483647): return false
	return value.held <= value.ties and value.hanging <= value.hung and [value.cut,value.fell].all(func(rows: Variant) -> bool:
		return rows is Array and rows.size() <= 8 and rows.all(func(id: Variant) -> bool: return id is String and id.length() <= 64))


func _seen() -> Dictionary:
	var doc: Dictionary = wb.applied.get("structures",{"joins":[],"foreground":[]})
	var ctl: Node = wb.host.workbench_mechanics
	var live: bool = is_instance_valid(ctl) and ctl.active()
	var out := {"tick":wb.host.latest_snapshot.tick_index,"breaks":live,"ties":doc.joins.size(),"held":doc.joins.size(),"hung":doc.foreground.size(),"hanging":doc.foreground.size(),"loose":0,"cut":[],"fell":[]}
	if _witness != null and live: out.told = _witness.report()
	if not live: return out
	for join: Dictionary in doc.joins:
		if ctl.structures._attached.get(join.id,false): continue
		out.held -= 1
		if out.cut.size() < 8: out.cut.append(join.id)
	for front: Dictionary in doc.foreground:
		if wb.foreground.state(front.id).get("phase","attached") == "attached": continue
		out.hanging -= 1
		if out.fell.size() < 8: out.fell.append(front.id)
	out.loose = ctl.material._frame.get("shards",[]).filter(func(shard: Dictionary) -> bool: return shard.get("has_body",false)).size()
	return out


func try_survey(index: int, ticks: int) -> bool:
	_version = {}
	if index<0 or index>=wb.applied.get(Setup.SURVEYS,[]).size() or ticks not in [60,180,360,720]:
		return wb.refuse("Pick a survey and a fixed interval.")
	return _launch(index,ticks)


func _launch(index: int, ticks: int) -> bool:
	var blocked := reason()
	if not blocked.is_empty(): return wb.refuse(blocked)
	if wb.modal_input_blocked(): return wb.refuse("Close the current dialog first.")
	if not wb.paint_editor.save_allowed(): return false
	var token := Crypto.new().generate_random_bytes(16).hex_encode()
	if token.length() != 32: return wb.refuse("Cannot reserve a unique test profile.")
	_root = _folder(token)
	if DirAccess.make_dir_recursive_absolute(_root.get_base_dir()) != OK or DirAccess.make_dir_absolute(_root) != OK:
		_root = ""
		return wb.refuse("Cannot create an isolated test profile.")
	last_result = {}
	_probe = DisplayServer.get_name() == "headless"
	_survey = index
	_interval = ticks
	_target = wb.applied[Setup.SURVEYS][index].duplicate(true) if index>=0 else {}
	_started = Time.get_ticks_msec()
	_cancelled = false
	_stopping = false
	_usable = false
	_identity = ""
	if not _stage():
		_writer = null
		_cleanup()
		return wb.refuse("Could not stage the test copy.")
	if wb.host.workbench_toggle_hold: wb._cancel()
	_hold = AcceptDialog.new()
	_hold.title = "Test play"
	_hold.dialog_text = "Copying the authored start…\nYour editor is paused. Test changes are discarded."
	_hold.ok_button_text = "Cancel"
	_hold.exclusive = true
	_hold.dialog_hide_on_ok = false
	_hold.confirmed.connect(_stop_guest)
	_hold.canceled.connect(_stop_guest)
	add_child(_hold)
	_hold.popup_centered(Vector2i(490,130))
	_next_poll = 0
	set_process(true)
	return true


func _stop_guest() -> void:
	if not running(): return
	var sent := _signal_close()
	if sent:
		_stopping = true
		_cancelled = not _usable
	_hold.dialog_text = "Returning to your editor…" if sent else "Close the test window to return. The return request could not be written."
	if _cancelled: _hold.dialog_text = "Cancelling Test…\nWaiting for the private copy to close."
	_hold.get_ok_button().disabled = sent
	_retain_modal.call_deferred()


func _retain_modal() -> void:
	# The title-bar close and Escape both hide AcceptDialog. Keep it modal
	# until the independent World has actually retired.
	if running() and is_instance_valid(_hold) and not _hold.visible:
		_hold.popup_centered(Vector2i(490,130))


func _signal_close() -> bool:
	if FileAccess.file_exists(_root.path_join(CLOSE)): return true
	var file := FileAccess.open(_root.path_join(CLOSE),FileAccess.WRITE)
	if file == null: return false
	file.close()
	return true


func _exit_tree() -> void:
	if child or not running(): return
	# No UI polling after the editor retires. Request a normal exit and allow
	# a bounded join here only. Never delete a live profile or kill a process.
	_signal_close()
	if _writer != null:
		_writer.wait_to_finish()
		_writer = null
		_cleanup()
		return
	# A cold desktop helper may still be loading the engine before it can
	# see CLOSE, particularly on a contended Windows runner. Give only
	# unacknowledged startup the longer bounded cooperative join; a ready
	# guest keeps the normal four-second exit budget. Never remove a live profile.
	var grace_ms := 15000 if _receipt().is_empty() else 4000
	var until := Time.get_ticks_msec()+grace_ms
	while OS.is_process_running(_pid) and Time.get_ticks_msec()<until:
		OS.delay_msec(25)
	if OS.is_process_running(_pid):
		push_warning("Test copy still closing. Its private profile was retained.")
		return
	OS.get_process_exit_code(_pid)
	_pid = -1
	if not _cleanup(): push_warning("Private test files could not all be removed.")


func _receipt(filename: String = ACK) -> Dictionary:
	if _root.is_empty(): return {}
	var file := FileAccess.open(_root.path_join(filename),FileAccess.READ)
	if file == null or file.get_length() > (2048 if filename == ACK else REPORT_BYTES): return {}
	var data: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if data is Dictionary and data.get("identity") == _identity: return data
	return {}


# Reconstruct labels, roles and elapsed times from the staged course and
# authenticated split boundaries. Never import the child's edited document.
func _returned(ack: Dictionary) -> Dictionary:
	var data := _receipt(RESULT)

	if not data.has_all(["pid","generation","start_pilot","pilot","ticks","seconds","origin","splits","reason"]) \
			or not Setup._integer(data.pid,1,4294967295) or data.pid == OS.get_process_id() or data.pid != ack.get("pid") \
			or not Setup._integer(data.generation,1,9007199254740991) or data.generation != ack.get("generation") \
			or data.start_pilot != ack.get("start_pilot") or not Setup._integer(data.ticks,0,2147483647) \
			or not Setup._number(data.seconds,0.0,float(data.ticks)) or not Setup._integer(data.origin,0,int(data.ticks)) \
			or not data.splits is Array or data.splits.size() > _stages.size() \
			or not data.reason is String or data.reason.length() > 160: return {}
	for id: Variant in [data.start_pilot,data.pilot]:
		if not Setup._integer(id,0,2147483646) or (id != 0 and wb.actor(_sent,int(id)).is_empty()): return {}
	if _requested_pilot > 0:
		if data.start_pilot != _requested_pilot: return {}
	elif not _stages.is_empty() and _stages[0].actor != 0 and data.start_pilot != _stages[0].actor: return {}
	if _survey>=0:
		var trial: Dictionary = wb.fieldwork.validate_return(data.get("trial"),_survey,_target,_interval,ack)
		if trial.is_empty(): return {}
		return {"trial":trial,"setup_sha256":_identity.get_slice(".",1),"pid":int(data.pid),
			"generation":int(data.generation),"pilot":int(data.pilot),"ticks":int(data.ticks),
			"seconds":float(data.seconds),"course":{}}
	var ticks := int(data.ticks)
	var delta := float(data.seconds) / ticks if ticks > 0 else 0.0
	if ticks > 0 and delta <= 0.0: return {}
	var splits: Array[Dictionary] = []
	var previous := int(data.origin)
	for index: int in data.splits.size():
		var row: Variant = data.splits[index]
		var stage: Dictionary = _stages[index]
		if not row is Dictionary or not row.has_all(["actor","action","target","tick","steps"]) \
				or row.action != stage.action or row.target != stage.target \
				or (row.action=="survey" and row.actor!=0) \
				or (row.action!="survey" and (not Setup._integer(row.actor,1,2147483646) or wb.actor(_sent,int(row.actor)).is_empty())) \
				or (stage.actor != 0 and row.actor != stage.actor) \
				or not Setup._integer(row.tick,previous+1,ticks) or row.steps != row.tick-previous: return {}
		previous = int(row.tick)
		splits.append({"label":stage.label, "action":stage.action, "actor":int(row.actor),
			"target":stage.target, "tick":previous, "steps":int(row.steps), "seconds":row.steps*delta})
	var course := {}
	if not _stages.is_empty():
		var complete := splits.size() == _stages.size()
		if complete != data.reason.is_empty(): return {}
		# The final accepted action stops the course clock even if the guest
		# keeps driving. Unfinished attempts include time on the current leg.
		var steps := (previous if complete else ticks) - int(data.origin)
		course = {"complete":complete, "progress":splits.size(), "total":_stages.size(),
			"reason":data.reason, "steps":steps, "seconds":steps*delta, "splits":splits}
	return {"setup_sha256":_identity.get_slice(".",1), "pid":int(data.pid), "generation":int(data.generation),
		"start_pilot":int(data.start_pilot), "pilot":int(data.pilot), "ticks":ticks,
		"seconds":float(data.seconds), "course":course, "seen":data.seen if seen_ok(data.get("seen")) else {}}


func _progress(now: int) -> void:
	if _stopping or _usable: return
	var phase := "Copying the authored start"
	if FileAccess.file_exists(_root.path_join(READY)):
		var receipt := _receipt(READY)
		if not receipt.has("frames"): return
		_usable = true
		_hold.ok_button_text = "Return to editor"
		_hold.dialog_text = "Test ready · click inside the copy to play.\nReturn discards changes and resumes your editor."
		print("WORKBENCH_TEST_PLAY_READY elapsed_ms=",now-_started," frames=",receipt.frames)
		return
	if FileAccess.file_exists(_root.path_join(ACK)): phase = "Activating Breakable" if breaking() else "Preparing play controls"
	elif FileAccess.file_exists(_root.path_join(PROGRESS)): phase = "Waiting for the first simulation frames"
	elif FileAccess.file_exists(_root.path_join(DECODING)): phase = "Opening the authored world"
	elif FileAccess.file_exists(_root.path_join(WORKBENCH)): phase = "Loading Workbench"
	elif FileAccess.file_exists(_root.path_join(LOADING)): phase = "Loading the simulation"
	elif DirAccess.dir_exists_absolute(_root.path_join("profile")): phase = "Starting the renderer"
	elif _pid > 0: phase = "Starting the isolated copy"
	_hold.dialog_text = "%s…  %.1f s\nYour editor is paused. Test changes are discarded." % [phase,(now-_started)/1000.0]


func _process(_delta: float) -> void:
	if child:
		_update_guest()
		return
	var now := Time.get_ticks_msec()
	if now < _next_poll: return
	_next_poll = now + (50 if not _usable else 150)
	if not running(): return
	if _writer != null and not _writer.is_alive():
		var staged: Variant = _writer.wait_to_finish()
		_writer = null
		if _cancelled or not staged is Dictionary or not staged.has("digest"):
			_finish(-1,str(staged.get("error","")) if staged is Dictionary else "Could not write the test copy.")
			return
		if not _spawn(staged):
			_finish(-1,"Test process could not start.")
			return
	if _writer != null or OS.is_process_running(_pid):
		_progress(now)
		return
	_finish(OS.get_process_exit_code(_pid))


func _finish(code: int, failure: String = "") -> void:
	_pid = -1
	set_process(false)
	if wb.host.workbench_toggle_hold: wb._cancel()
	_hold.hide()
	_hold.queue_free()
	last_result = _receipt()
	last_result["exit"] = code
	var returned := _returned(last_result) if not _cancelled and code == 0 and last_result.get("accepted",false) == true else {}
	last_result["ok"] = not returned.is_empty()
	last_result.merge(returned,true)
	if not last_result.ok:
		var report := FileAccess.open(_root.path_join(PROGRESS),FileAccess.READ)
		if report != null and report.get_length() <= 2048:
			last_result["startup"] = JSON.parse_string(report.get_as_text())
			report.close()
	last_result["cleaned"] = _cleanup()
	result_serial += 1
	wb.message = "Editor resumed · test copy discarded." if last_result.ok else "Test closed without a verified result. Your editor is unchanged."
	if code == REPLACED: wb.message = "Map changed in Test · no run credited. Editor unchanged."
	if not failure.is_empty(): wb.message = failure
	if _cancelled or code == CANCELLED: wb.message = "Test cancelled · editor unchanged."
	if not last_result.cleaned: wb.message += " Private test files could not all be removed."
	if _survey>=0:
		if last_result.ok: wb.fieldwork.receive_trial(_survey,returned.trial)
		else: wb.fieldwork.trial_stopped()



# Delete only the scratch directory created by this launch. Never follow links
# or enumerate sibling saves. A busy or unexpected tree is left in place.
static func _remove(path: String, remaining: Array[int], depth: int) -> bool:
	if depth > 12 or remaining[0] <= 0: return false
	var directory := DirAccess.open(path)
	if directory == null: return false
	directory.include_hidden = true
	if directory.list_dir_begin() != OK: return false
	var name := directory.get_next()
	while not name.is_empty():
		if directory.is_link(name) or remaining[0] <= 0: return false
		remaining[0] -= 1
		var item := path.path_join(name)
		if directory.current_is_dir():
			if not _remove(item,remaining,depth+1): return false
		elif DirAccess.remove_absolute(item) != OK: return false
		name = directory.get_next()
	directory.list_dir_end()
	return DirAccess.remove_absolute(path) == OK


func _cleanup() -> bool:
	var token := _root.get_file()
	var parent := DirAccess.open(_root.get_base_dir())
	if not _hex(token,32) or _folder(token) != _root \
			or parent == null or parent.is_link(token): return false
	var remaining: Array[int] = [4096]
	var cleaned := _remove(_root,remaining,0)
	_root = ""
	return cleaned


func _resume(run: Dictionary) -> void:
	_identity = str(get_tree().get_meta(META))
	_root = _guest_folder(_identity.get_slice(".",0))
	_stages = run.stages
	_linked = run.linked
	_generation = run.generation
	_start_pilot = run.start_pilot
	_accepted = true
	_ready_sent = true
	_breaks = run.breaks # An ordinary copy rebuilt by hand can be closed, but its result is not the start's.
	_map = run.map
	_eligible = run.get("eligible",true)
	_dress()
	if not _probe:
		wb.workspace_layout.apply_preset("Play")
		wb.navigator.set_compact(true)
	set_process(true)


# What makes a start this start: its size, machines, jobs and surveys. Not the paint, which a
# test is free to change, and not who flies, which the jobs change.
static func _map_of(setup: Dictionary) -> Dictionary:
	var machines: Array = setup.actors.map(func(row: Dictionary) -> Dictionary:
		var kept := row.duplicate(true)
		kept.erase("control")
		return kept)
	var start: Dictionary = setup.get("deckwalker",{}).duplicate(true)
	# Live tuning is a pilot control. Retain the actor, loadout and failure
	# policy in the identity while allowing a handling comparison.
	start.erase("handling")
	return {"extent":Setup.extent_of(setup),"deckwalker":start,"actors":machines,"jobs":setup.get(Setup.ROUTE_EVENTS,[]).duplicate(true),"surveys":setup.get(Setup.SURVEYS,[]).duplicate(true)}


func _dress() -> void:
	get_window().title = "CyberSand · Disposable Test · Return discards changes"
	if not get_window().close_requested.is_connected(return_to_editor): get_window().close_requested.connect(return_to_editor)
	var row: HFlowContainer = wb.workspace_layout.quick_actions
	_return_button = wb._button(row,"Return · discard copy",return_to_editor)
	_return_button.tooltip_text = "Discard this test copy and return to the editor"
	wb.workspace_layout.fit_quick_caption(_return_button,"Return")
	row.move_child(_return_button,0)


func start_child() -> bool:
	if not child: return false
	_identity = str(get_tree().get_meta(META))
	var parts := _identity.split(".")
	if not _valid(parts):
		get_tree().quit(2)
		return true
	_root = _guest_folder(parts[0])
	_probe = parts[3] == "verify"
	if _root.is_empty() or FileAccess.file_exists(_root.path_join(CLOSE)) or not _match(_root.path_join(START),parts[1]):
		get_tree().quit(2)
		return true
	if get_tree().has_meta(SPLASH):
		var splash: LoadingScreen = get_tree().get_meta(SPLASH)
		splash.resources.clear()
	_mark(_root,DECODING)
	match parts[2]:
		"layered","generated": _record = Layers.read_path(_root.path_join(START))
		"baseline": _record = Baseline.read_path(_root.path_join(START))
		"ordinary": _record = Setup.read_path(_root.path_join(START))
	if not _record.has("setup") or _record.has("error"):
		get_tree().quit(2)
		return true
	wb._name.text = "disposable-test"
	var look := _look(_root)
	if not look.is_empty():
		# Preserve integer, float and bool switches exactly. Objects are disabled.
		if look.get("water") is String:
			var water: Variant = Marshalls.base64_to_variant(look.water)
			if water is Dictionary: wb.host.workbench_water_options = water
		if look.get("tools") is Dictionary:
			var tools: Dictionary = look.tools
			if Setup._integer(tools.get("tool"),0,2) and Setup._integer(tools.get("radius"),2,60) and tools.get("growth_clings") is bool and tools.get("back_walls") is bool:
				tools.tool = int(tools.tool)
				tools.radius = int(tools.radius)
				wb.breakable.choose(tools)
		wb.lighting.take(look.light)
		wb.lighting.apply() # Kept in this copy's own profile, where Again finds it.
		var plan: Variant = look.get("plan")
		if plan != null and Witness.plan_ok(plan,Setup.extent_of(_record.setup)): _witness = Witness.new(wb,plan)
		_breaks = look.breakable and (not _probe or _witness != null)
	_stages = _record.setup.get(Setup.ROUTE_EVENTS,[]).duplicate(true)
	if _stages.any(func(r: Dictionary) -> bool: return r.action=="survey"):
		_linked = _record.setup[Setup.SURVEYS].duplicate(true)
	if parts.size()==6:
		_survey = int(parts[4])
		_interval = int(parts[5])
		if _survey>=_record.setup.get(Setup.SURVEYS,[]).size():
			get_tree().quit(2)
			return true
		_target = _record.setup[Setup.SURVEYS][_survey].duplicate(true)

	print("WORKBENCH_TEST_PLAY_STAGE decoded ",parts[2])
	_dress()
	_open.call_deferred()
	return true


func _open() -> void:
	if FileAccess.file_exists(_root.path_join(CLOSE)):
		get_tree().quit(2)
		return
	var accepted := false
	if _identity.get_slice(".",2) == "layered":
		accepted = wb.ensure_strata().load_document(_record)
	else:
		accepted = wb.apply(_record.setup,false,0,false,false,_record.get("generated",{}),_record.get("baseline",{}))
	if not accepted:
		get_tree().quit(3)
		return
	if get_tree().has_meta(SPLASH):
		get_tree().get_meta(SPLASH).status.text = "Waiting for the first simulation frames…"
	_serial = wb._pending_request_serial
	_deadline = Time.get_ticks_msec() + 90000
	print("WORKBENCH_TEST_PLAY_STAGE submitted ",_serial)
	_report_startup(wb.host,Time.get_ticks_msec())
	set_process(true)


func _report_startup(host: Control, now: int) -> void:
	# Bounded, temporary diagnosis of a stalled child. No map contents, paths
	# or settings are collected. Successful play discards the whole scratch.
	if now < _next_report: return
	_next_report = now+5000
	var file := FileAccess.open(_root.path_join(PROGRESS),FileAccess.WRITE)
	if file == null: return
	var snapshot: Variant = host.latest_snapshot
	file.store_string(JSON.stringify({"serial":_serial,"elapsed_ms":now+90000-_deadline,
		"frames":Engine.get_frames_drawn(),"installed":not wb.applied.is_empty(),
		"busy":wb.busy(),"paused":host.paused,"drawn":host._initial_workbench_world_drawn,
		"starting":not _record.is_empty(),"generation":host.last_uploaded_world_generation,
		"physics":snapshot.physics_world_generation if snapshot != null else -1,
		"tick":snapshot.tick_index if snapshot != null else -1,
		"snapshot_paused":snapshot.paused if snapshot != null else false,
		"worker_error":host.simulation_worker.has_failed(),"frame_error":not host._workbench_frame_error.is_empty()}))
	file.close()


func _update_guest() -> void:
	if _closing: return
	var now := Time.get_ticks_msec()
	if now >= _next_poll:
		_next_poll = now + 150
		if FileAccess.file_exists(_root.path_join(CLOSE)):
			return_to_editor()
			return
	if _accepted:
		if _witness != null and _breaks:
			if _witness.step(): return_to_editor(); return
			if _probe and now >= _deadline: get_tree().quit(4)
		if _ready_sent or _probe or _survey >= 0: return
		if _breaks and not wb.breakable.controls_ready():
			if now >= _deadline: get_tree().quit(4)
			return
		# Only acknowledge a frame drawn with the requested controls in place.
		if _ready_frame < 0:
			if get_tree().has_meta(SPLASH):
				var splash: LoadingScreen = get_tree().get_meta(SPLASH)
				splash.hide()
				splash.queue_free()
				get_tree().remove_meta(SPLASH)
			get_viewport().gui_release_focus()
			_ready_frame = Engine.get_frames_drawn()
		elif Engine.get_frames_drawn() > _ready_frame:
			_ready_sent = _publish(READY,{"frames":Engine.get_frames_drawn(),"breakable":_breaks})
			if not _ready_sent:
				get_tree().quit(7)
			elif not get_window().has_focus(): DisplayServer.window_request_attention()
		return
	var host: Control = wb.host
	_report_startup(host,now)
	if now >= _deadline or host.simulation_worker.has_failed() or not host._workbench_frame_error.is_empty():
		get_tree().quit(4)
		return
	if _serial <= 0 or host._microscenario_request_serial != _serial:
		get_tree().quit(5)
		return
	if not _record.is_empty():
		if not host.pending_microscenario_apply.is_empty() or wb.busy(): return
		if wb.applied != _record.setup or (_identity.get_slice(".",2) == "layered" and not wb.strata.has_document()):
			get_tree().quit(5)
			return
		if host.latest_snapshot == null or not host.latest_snapshot.paused \
				or host.last_uploaded_world_generation != host.latest_snapshot.physics_world_generation: return
		# A rendered title or loading label is insufficient. Wait for Main's
		# actual submission and return of the requested World before unpausing.
		if not _probe and (not host._initial_workbench_world_drawn \
				or host._initial_workbench_draw_generation != host.last_uploaded_world_generation): return
		print("WORKBENCH_TEST_PLAY_STAGE installed ",host.last_uploaded_world_generation)
		var itinerary := not _linked.is_empty() and _survey<0 and not _probe
		if not wb.workspace_layout.apply_preset("Studio" if itinerary else "Play"):
			get_tree().quit(6)
			return
		var first := int(wb.applied.get("start_pilot",_stages[0].actor if not _stages.is_empty() else 0))
		if first != 0 and wb.pilot_id() != first and not wb.pilot_instance(first):
			get_tree().quit(6)
			return
		_start_pilot = wb.pilot_id()
		if not _probe: wb.navigator.set_compact(true)
		_generation = host.last_uploaded_world_generation
		_record = {}
		if _survey>=0:
			if not wb.fieldwork.prepare_trial(_survey,_interval): get_tree().quit(6)
		else:
			if itinerary:
				wb.workspace_layout.studio.show_tools(false)
				wb.navigator.set_compact(true)
				if wb.applied.has("start_pilot"):
					if not wb.districts.frame_driver(): wb.focus_selected()
				else: wb.route.radio.focus_job()
			elif wb.applied.has("deckwalker"):
				wb._set_view(Vector2.ZERO,Vector2i(320,180).min(Setup.extent_of(wb.applied)))
				wb.set_camera(1)
			else:
				wb.set_camera(2)
			DisplayServer.window_set_title("CyberSand · Disposable Test · Return discards changes")
			# Release GUI navigation without activating a background window.
			get_viewport().gui_release_focus()
			if not wb.toggle_pause(): get_tree().quit(6)
		return
	if host.latest_snapshot == null: return
	if _survey>=0:
		if not _trial_started:
			if wb.busy() or wb.paint_editor.art_context_state().busy: return
			_trial_started = true
			if not wb.fieldwork.begin(not _target.gate.is_empty()): get_tree().quit(6)
			return
		if not wb.fieldwork._phase.is_empty(): return
		if not wb.fieldwork.results.has(_survey):
			get_tree().quit(6)
			return
		_trial_result = wb.fieldwork.results[_survey].duplicate(true)
		if _trial_result.steps < _interval:
			get_tree().quit(6)
			return
	# A very short first stage can pause the World before its third
	# native tick. An accepted course action already proves play then.
	if host.latest_snapshot.tick_index < 3 and not (host.paused and not _stages.is_empty() and wb.route.progress > 0):
		return
	# A short headless course probe can observe real gravity/contact work
	# before returning. Normal interactive guests stay open until closed.
	if _probe and not _stages.is_empty() and not host.paused and is_instance_valid(host.physical_actor_session) \
			and host.physical_actor_session.tick < 30: return
	var back := _return_button
	if wb.navigator.compact: back = wb.navigator._playtest
	var ack := {"accepted":true,"tick":host.latest_snapshot.tick_index,"actors":wb.applied.actors.size(),
		"edits":wb.applied.edits.size(),"layered":is_instance_valid(wb.strata) and wb.strata.has_document(),
		"display":DisplayServer.get_name(),"frames":Engine.get_frames_drawn(),"drawn":host._initial_workbench_world_drawn,
		"overview":wb._camera.selected == 2 and host.current_view_size == Setup.extent_of(wb.applied),
		"collapsed":wb.workspace_layout.collapsed and wb.workspace_layout.preset == "Play",
		"can_return":is_instance_valid(back) and back.is_visible_in_tree() and not back.disabled,
		"water":wb.applied_water_label(),"renderer":RenderingServer.get_current_rendering_driver_name(),"lit":bool(wb.lighting.values.on),
		"isolated":true}
	if not _publish(ACK,ack):
		get_tree().quit(7)
		return
	_accepted = true
	print("WORKBENCH_TEST_PLAY_STAGE tick ",host.latest_snapshot.tick_index)
	_map = _map_of(wb.applied)
	get_tree().set_meta(RUN,{"stages":_stages,"linked":_linked,"generation":_generation,"start_pilot":_start_pilot,"breaks":_breaks,"map":_map})
	if _breaks:
		wb.breakable.want(true)
		if get_tree().has_meta(SPLASH):
			get_tree().get_meta(SPLASH).status.text = "Activating Breakable…"
	if _witness != null and _witness.plan.has("view"):
		wb._select_camera_mode(0)
		wb._set_view(Vector2(_witness.plan.view[0],_witness.plan.view[1]),Vector2i(_witness.plan.view[2],_witness.plan.view[3]))
	if (_probe and _witness == null) or _survey>=0: return_to_editor()


func _publish(filename: String, data: Dictionary) -> bool:
	data.merge({"identity":_identity,"pid":OS.get_process_id(),"generation":_generation,"start_pilot":_start_pilot})
	var bytes := JSON.stringify(data).to_utf8_buffer()
	if bytes.size() > (2048 if filename == ACK else REPORT_BYTES): return false
	var temporary := _root.path_join(filename+".writing")
	var file := FileAccess.open(temporary,FileAccess.WRITE)
	if file == null: return false
	var stored := file.store_buffer(bytes)
	file.close()
	return stored and DirAccess.rename_absolute(temporary,_root.path_join(filename)) == OK


func _handback() -> bool:
	if not _eligible: return false
	var host: Control = wb.host
	# The World that breaks is another one than was accepted, but it has to be the same map.
	if (_map_of(wb.applied) != _map if _breaks else host._microscenario_request_serial != _serial or host.last_uploaded_world_generation != _generation) \
			or host.simulation_worker.has_failed() or not host._workbench_frame_error.is_empty() \
			or wb.applied.get(Setup.ROUTE_EVENTS,[]) != _stages \
			or (not _linked.is_empty() and wb.applied.get(Setup.SURVEYS,[])!=_linked): return false
	var session: Node = host.physical_actor_session
	var ticks: int = session.tick if is_instance_valid(session) else 0
	var seconds: float = session._completed_time_seconds if is_instance_valid(session) else 0.0
	if _survey>=0:
		if _trial_result.is_empty(): return false
		return _publish(RESULT,{"pilot":wb.pilot_id(),"ticks":ticks,"seconds":seconds,
			"origin":0,"splits":[],"reason":"","trial":_trial_result})
	var splits: Array[Dictionary] = []
	var reason := ""
	var origin := ticks
	if not _stages.is_empty():
		var course: Control = wb.route
		if (course.progress > 0 and not is_instance_valid(session)) or course.progress > _stages.size() \
				or course.progress > course.receipts.size(): return false
		if course._origin >= 0: origin = course._origin
		# Jobs done before the World was taken over belong to machines that are no more.
		var counted: int = course.progress
		if _breaks and course.receipts.slice(0,counted).any(func(row: Dictionary) -> bool: return row.epoch != session.epoch): counted = 0; origin = ticks
		for index: int in counted:
			var row: Dictionary = course.receipts[index]
			if not row.accepted or row.epoch != session.epoch: return false
			splits.append({"actor":row.actor,"action":row.action,"target":row.target,"tick":row.tick,"steps":row.steps})
		if counted < _stages.size():
			reason = ("Returned before " + str(_stages[counted].label))
			if not course._queue.is_empty(): reason += " · action pending"
			elif not course._held.is_empty(): reason += " · " + str(course._held)
			elif wb.pilot_id() == 0: reason += " · no pilot"
			reason = reason.left(160)
	return _publish(RESULT,{"pilot":wb.pilot_id(),"ticks":ticks,"seconds":seconds,
		"origin":origin,"splits":splits,"reason":reason,"seen":_seen()})


func return_to_editor() -> void:
	if not child or _closing: return
	_closing = true
	if wb.host.workbench_toggle_hold: wb._cancel()
	if not _eligible:
		get_tree().quit(REPLACED)
		return
	get_tree().quit(8 if _accepted and not _handback() else 0)
