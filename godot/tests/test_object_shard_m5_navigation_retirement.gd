extends "res://tests/test_object_shard_m5_compact_ui_cancel.gd"

## Actual global F2 and ordinary-workshop navigation around retained compact
## transactions. The process-disabled fixture exposes each frontier without
## advancing it implicitly; only real Lab controls complete or cancel it.
var navigation_records: Array[Dictionary] = []
var navigation_inputs: Array[Dictionary] = []
const NAV_LEASES: StringName = &"_cybersand_physics_space_leases_v1"


func navigation_button(node: Node, label: String) -> BaseButton:
	if node is BaseButton and node.text == label:
		return node
	for child: Node in node.get_children():
		var found: BaseButton = navigation_button(child,label)
		if found != null:
			return found
	return null


func navigation_metadata() -> Dictionary:
	return {"feature_present":has_meta("cybersand_feature"),"feature":get_meta("cybersand_feature","") as String,
		"recovery_present":has_meta("cybersand_playable_recovery"),
		"recovery":get_meta("cybersand_playable_recovery",{}).duplicate(true)}


func navigation_leases() -> Array[String]:
	var result: Array[String] = []
	for key: Variant in (get_meta(NAV_LEASES,{}) as Dictionary):
		result.append(str(key))
	result.sort()
	return result


func navigation_state() -> Dictionary:
	return {"authority":pump_state(),"scene_id":str(workshop.get_instance_id()),
		"scene_path":workshop.scene_file_path,"current_scene_id":str(current_scene.get_instance_id()) if current_scene != null else "0",
		"owner_id":str(workshop._owner.get_instance_id()),"helper_id":str(workshop._owner._m5_micro_destination.get_instance_id()),
		"leases":navigation_leases(),"metadata":navigation_metadata(),"processing":workshop.is_processing()}


func navigation_press(label: String, case_id: String) -> bool:
	var button: BaseButton = navigation_button(workshop._control_column,label)
	if not check(button != null and not button.disabled,"actual enabled navigation/recovery button: "+label):
		return false
	navigation_inputs.append({"case":case_id,"kind":"button","label":label,"button_id":str(button.get_instance_id()),
		"process_frame":Engine.get_process_frames(),"scene_id":str(workshop.get_instance_id())})
	button.pressed.emit()
	return true


func navigation_f2(case_id: String) -> void:
	for pressed: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_F2
		event.pressed = pressed
		navigation_inputs.append({"case":case_id,"kind":"key","key":"F2","pressed":pressed,
			"process_frame":Engine.get_process_frames(),"scene_id":str(current_scene.get_instance_id()) if current_scene != null else "0"})
		Input.parse_input_event(event)


func navigation_wait() -> void:
	for frame: int in range(4):
		await process_frame


func navigation_case(phase: String, destination: String) -> void:
	var case_id: String = phase.to_lower()+"-"+destination
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
		await navigation_wait()
	if not pump_fixture():
		return
	current_scene = workshop
	set_meta("cybersand_feature","object_shard_destruction")
	set_meta("cybersand_playable_recovery",{"test_only_navigation_marker":case_id})
	var row: Dictionary = {"case":case_id,"phase":phase,"destination":destination,"interval_blocks":tool_evidence.interval_blocks.duplicate(true),
		"selected":ui_select_neck(),"before":navigation_state(),"preparation_frames":[],"refusals":[],"completion_frames":[]}
	navigation_records.append(row)
	if not check(not row.selected.is_empty(),"navigation uses actual occupied compact selection"):
		return
	if not navigation_press("Cut compact cell",case_id):
		return
	row["prepared"] = navigation_state()
	if not await cancellation_phase("Reserved" if phase=="Cancelled" else phase,row.preparation_frames):
		return
	var prior_binding: WeakRef
	if phase=="Cancelled":
		row["native_cancelled"] = workshop._owner._m5_split_operation("micro_split_cancel")
		prior_binding = workshop._owner._m5_micro_destination._owner
		workshop._owner._m5_micro_destination._owner = null
		row["test_only_fault"] = {"kind":"detached_helper_owner_binding","prior_live":prior_binding.get_ref()==workshop._owner}
		if not navigation_press("Cancel pending cut",case_id):
			return
		check(row.native_cancelled.get("accepted",false) and workshop._owner._m5_pending
			and workshop._owner.m5_status().compact_split.phase=="Cancelled",
			"native acknowledgement preserves held physical cleanup before navigation")
	row["held"] = navigation_state()
	var old_scene: WeakRef = weakref(workshop)
	for repeat: int in range(2):
		for route: String in ["ordinary","f2"]:
			var refusal: Dictionary = {"repeat":repeat,"route":route,"before":navigation_state()}
			row.refusals.append(refusal)
			if route=="ordinary":
				if not navigation_press("Ordinary material workshop",case_id):
					return
			else:
				navigation_f2(case_id)
			await navigation_wait()
			refusal["original_scene_alive"] = old_scene.get_ref()!=null
			refusal["current_scene_path"] = current_scene.scene_file_path if current_scene != null else ""
			if not check(is_instance_valid(workshop) and current_scene==workshop,
				"pending navigation retains original Lab: "+case_id+" "+route):
				return
			refusal["after"] = navigation_state()
			check(refusal.before==refusal.after,"repeated refused navigation preserves authority, resources, clocks and tree metadata")
	if phase=="Cancelled":
		workshop._owner._m5_micro_destination._owner = prior_binding
		row["restored"] = navigation_state()
		if not navigation_press("Cancel pending cut",case_id):
			return
	elif phase=="Prepared":
		if not navigation_press("Cancel pending cut",case_id):
			return
	else:
		if not navigation_press("Complete pending transfer",case_id):
			return
		if not await cancellation_complete(row.completion_frames):
			return
	row["ready"] = navigation_state()
	if not check(not workshop._owner._m5_pending and not workshop._owner._m5_split_pending,
		"navigation requires explicit completed native and physical acknowledgement"):
		return
	# Keep detached owner/helper observers only after pending refusal is proved.
	# Successful navigation must explicitly retire their resources before these
	# observation references are released; their destruction cannot mask it.
	var owner: RefCounted = workshop._owner
	var helper: RefCounted = owner._m5_micro_destination
	var owner_weak: WeakRef = weakref(owner)
	var helper_weak: WeakRef = weakref(helper)
	if destination=="ordinary":
		if not navigation_press("Ordinary material workshop",case_id):
			return
	else:
		navigation_f2(case_id)
	await navigation_wait()
	if current_scene != null and current_scene.has_method("_single_interval"):
		current_scene._paused = true
		current_scene.set_process(false)
	row["exit"] = {"scene_path":current_scene.scene_file_path if current_scene != null else "",
		"scene_id":str(current_scene.get_instance_id()) if current_scene != null else "0","old_scene_alive":old_scene.get_ref()!=null,
		"leases":navigation_leases(),"metadata":navigation_metadata(),"native_retirement":owner._native_retirement_receipt.duplicate(true),
		"owner_initialized":owner._initialized,"owner_native_world_present":owner._native_world!=null,
		"owner_material_retirement_pending":owner._material_retirement_pending,
		"helper_empty":helper._slots.is_empty() and helper._shapes.is_empty(),"helper_diagnostics":helper.diagnostics()}
	check(row.exit.scene_path==("res://object_shard_workshop.tscn" if destination=="ordinary" else "res://feature_launcher.tscn")
		and not row.exit.old_scene_alive and row.exit.native_retirement.get("accepted",false) and row.exit.helper_empty,
		"acknowledged scene exit physically retires its old native owner and compact resources")
	owner = null
	helper = null
	workshop = null
	await navigation_wait()
	row["observer_release"] = {"owner_alive":owner_weak.get_ref()!=null,"helper_alive":helper_weak.get_ref()!=null}
	check(not row.observer_release.owner_alive and not row.observer_release.helper_alive,"old owner and helper have no retained lifetime after acknowledged exit")
	if destination=="ordinary":
		var ordinary_weak: WeakRef = weakref(current_scene)
		navigation_f2(case_id)
		await navigation_wait()
		row["legacy_return"] = {"scene_path":current_scene.scene_file_path if current_scene != null else "",
			"ordinary_scene_alive":ordinary_weak.get_ref()!=null,"leases":navigation_leases(),"metadata":navigation_metadata()}
		check(row.legacy_return.scene_path=="res://feature_launcher.tscn" and not row.legacy_return.ordinary_scene_alive
			and row.legacy_return.leases.is_empty(),"ordinary scene without the optional hook retains successful legacy F2 navigation")
	row["final"] = {"leases":navigation_leases(),"metadata":navigation_metadata()}
	check(row.final.leases.is_empty() and not row.final.metadata.feature_present and not row.final.metadata.recovery_present,
		"navigation leaves no selected-space lease or recovery metadata")


func run() -> void:
	root.size = Vector2i(1920,1080)
	for phase: String in ["Prepared","Frozen","Cancelled"]:
		for destination: String in ["f2","ordinary"]:
			await navigation_case(phase,destination)
	var final_leases: Array[String] = navigation_leases()
	check(final_leases.is_empty(),"all six navigation cases release their selected-space leases")
	print("M5_RENAISSANCE_NAVIGATION_RETIREMENT_RESULT ",JSON.stringify({
		"schema":"cybersand.m5.navigation-retirement.actual-engine.v1","ok":failures.is_empty(),"checks":checks,"failures":failures,
		"records":navigation_records,"inputs":navigation_inputs,"final_leases":final_leases,"engine":Engine.get_version_info().string,
		"engine_version_info":Engine.get_version_info(),"platform":OS.get_name(),"display":DisplayServer.get_name(),
		"project_path":ProjectSettings.globalize_path("res://"),"executable_path":OS.get_executable_path(),
		"scope":"Actual F2 and ordinary-workshop navigation, explicit pending refusal and acknowledged physical disposal; no physical owner acceptance"},"",true,true))
	quit(0 if failures.is_empty() else 1)
