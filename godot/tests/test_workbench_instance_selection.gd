extends SceneTree

const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
const Launcher = preload("res://feature_launcher.tscn")
const Setup = preload("res://scripts/workbench_setup.gd")

var checks := 0
var failures: Array[String] = []
var observations: Array[Dictionary] = []


func _initialize() -> void:
	# This fixture qualifies owner/selection acknowledgement, not Auto pool
	# scaling. Keep its actual native owner bounded; the cumulative lifecycle
	# campaign separately exercises the admitted 1/2/4/6 worker populations.
	ProjectSettings.set_setting("cybersand/native_worker_threads",1)
	run.call_deferred()


func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("WORKBENCH_INSTANCE_SELECTION: " + label)
	return value


func until(predicate: Callable, label: String) -> bool:
	print("WORKBENCH_INSTANCE_SELECTION_WAIT ",label)
	var deadline := Time.get_ticks_msec() + Watchdogs.milliseconds("main_ack_seconds")
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return check(predicate.call(),label)


func installed() -> bool:
	return current_scene != null and current_scene.scene_file_path == "res://main.tscn" \
		and current_scene.shared_workbench != null \
		and not current_scene.shared_workbench.applied.is_empty() \
		and current_scene.pending_microscenario_apply.is_empty() \
		and not current_scene.shared_workbench.busy()


func choose_instance(panel, id: int) -> void:
	# An OptionButton has already changed its visible choice when it emits
	# item_selected. Exercise the mounted control's normal connected callback.
	var index: int = panel._instances.get_item_index(id)
	panel._instances.select(index)
	panel._instances.item_selected.emit(index)


func refused_selection(operation: String, requested_id: int) -> bool:
	var desktop: Control = current_scene
	var panel = desktop.shared_workbench
	var admitted_id: int = panel.selected_id()
	var before: Dictionary = panel.applied.duplicate(true)
	var accepted: bool = panel.reset_selected() if operation == "Reset" else panel.restore_start()
	if not check(accepted,operation + ": ordinary replacement request is accepted"): return false
	if not check(not desktop.pending_microscenario_apply.is_empty() and panel.busy(),
		operation + ": a real replacement is awaiting owner acknowledgement"): return false
	var pending_serial: int = desktop.pending_microscenario_apply.serial
	choose_instance(panel,requested_id)
	check(panel.selected_id() == admitted_id and panel.applied == before,
		operation + ": refused selection preserves the admitted setup and selected actor")
	check(panel._instances.get_selected_id() == admitted_id,
		operation + ": refused selection restores the visible Instance choice")
	check(panel.message == "Refused · Wait for owner acknowledgement.",
		operation + ": the existing refusal explains when selection can be retried")
	check(int(desktop.pending_microscenario_apply.serial) == pending_serial,
		operation + ": refused selection does not replace or duplicate the pending request")
	observations.append({"operation":operation,"phase":"refused_selection",
		"admitted_id":admitted_id,"requested_id":requested_id,
		"visible_id":panel._instances.get_selected_id(),"selected_id":panel.selected_id(),
		"pending_request_serial":pending_serial,"message":panel.message})
	if not await until(installed,operation + ": the original replacement completes normally"): return false
	check(panel.selected_id() == admitted_id and panel._instances.get_selected_id() == admitted_id,
		operation + ": acknowledged replacement keeps visible and admitted selection consistent")
	choose_instance(panel,requested_id)
	check(panel.selected_id() == requested_id and panel._instances.get_selected_id() == requested_id,
		operation + ": the same selection succeeds through the control after acknowledgement")
	check(desktop.pending_microscenario_apply.is_empty() and not panel.busy(),
		operation + ": successful selection does not reconstruct the native World")
	observations.append({"operation":operation,"phase":"selection_retry",
		"visible_id":panel._instances.get_selected_id(),"selected_id":panel.selected_id(),
		"pending":not desktop.pending_microscenario_apply.is_empty(),"message":panel.message})
	return true


func exercise() -> void:
	root.size = Vector2i(1920,1080)
	set_meta("cybersand_launch_args_consumed",true)
	var launcher: Control = Launcher.instantiate()
	root.add_child(launcher)
	current_scene = launcher
	if not check(launcher.launch("shared_workbench"),"ordinary Workbench launch is accepted"): return
	if not await until(installed,"ordinary paused Workbench is admitted"): return
	var desktop: Control = current_scene
	var panel = desktop.shared_workbench
	check(desktop.paused and panel.applied.actors.is_empty(),"a new session starts paused without actors")
	for position: Vector2 in [Vector2(180,140),Vector2(260,140)]:
		if not check(panel.place(Setup.BARREL,position),"ordinary barrel placement is accepted"): return
		if not await until(installed,"barrel placement receives its native acknowledgement"): return
	check(panel.applied.actors.size() == 2 and desktop.physical_actor_session.bodies().size() == 2,
		"two ordinary actors are admitted by the native application")
	check(panel.selected_id() == 2 and panel._instances.get_selected_id() == 2,
		"the last placed actor is initially selected in state and control")
	if not await refused_selection("Reset",1): return
	if not await refused_selection("Restore",0): return
	check(panel.selected_id() == 0 and panel.message == "Observer selected.",
		"Observer selection remains available after a refused request")
	check(desktop.paused and panel.applied.actors.size() == 2,
		"selection refusal and retry preserve paused session actors")


func run() -> void:
	await exercise()
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
	await process_frame
	await process_frame
	print("WORKBENCH_INSTANCE_SELECTION_RESULT ",JSON.stringify({"checks":checks,
		"ok":failures.is_empty(), "failures":failures,"observations":observations,"real_native_workbench":true,
		"physical_input_qualified":false,"display":DisplayServer.get_name()}))
	print("WORKBENCH_INSTANCE_SELECTION: %d checks, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
