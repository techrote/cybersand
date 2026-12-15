extends Control

const Trial = preload("res://scripts/physical_actor_trial.gd")
const WebPlatform = preload("res://scripts/web_platform.gd")
const WebArchive = preload("res://scripts/web_profile_archive.gd")
const BoatConfig = preload("res://scripts/pixelboats_config.gd")
const FEATURE_SCENES := {
	"shared_workbench":"res://main.tscn", "play_session":"res://main.tscn",
	"blacksite":"res://main.tscn", "showcase":"res://main.tscn",
	"actors":"res://main.tscn", "sandbox":"res://main.tscn",
	"liquid_comparison":"res://main.tscn", "materials_lab":"res://materials_lab.tscn",
	"persistent_areas":"res://persistent_areas.tscn", "wave_flow":"res://wave_flow_evaluation.tscn",
	"persistent_expedition":"res://persistent_expedition.tscn",
	"flight_lab":"res://flight_lab.tscn", "thunderbowl":"res://examples/thunderbowl/thunderbowl.tscn",
	"physical_actors":"res://examples/thunderbowl/physical_thunderbowl.tscn",
	"physical_usables":"res://examples/thunderbowl/physical_thunderbowl.tscn",
	"worldgen":"res://worldgen_workbench.tscn", "semantic_depth":"res://semantic_depth.tscn",
	"depth":"res://depth_lab.tscn", "deepworks":"res://deepworks.tscn",
	"player_playground":"res://player_playground.tscn",
	"pixeltanks":"res://pixeltanks.tscn", "pixelboats":"res://main.tscn",
	"destruction_workshop":"res://object_shard_m5_destruction.tscn",
}
var _launch_pending := false
var launch_error := ""
var _launch_status: Label
var _launch_buttons: Array[Button] = []
var _web_launch_pending := false
var _web_import_pending := false

func _ready() -> void:
	if OS.has_feature("web"):
		WebPlatform.ensure(get_tree())
		get_window().gui_embed_subwindows = true
	# Read before Main constructs the next session's SimulationWorker, including
	# an ordinary return to this launcher. An already constructed worker keeps
	# its request; saving the preference never changes the active native pool.
	preload("res://scripts/workbench_worker_preferences.gd").apply_for_next_session()
	# Keep existing direct-launch arguments compatible with the desktop wrapper.
	var first_launch: bool = not get_tree().has_meta("cybersand_launch_args_consumed")
	get_tree().set_meta("cybersand_launch_args_consumed", true)
	if first_launch:
		preload("res://scripts/window_placement.gd").apply_at_launch(get_window())
	if first_launch and "--destruction-workshop" in OS.get_cmdline_user_args():
		launch.call_deferred("destruction_workshop")
		return
	if first_launch and "--pixeltanks-mechanogenesis" in OS.get_cmdline_user_args():
		launch.call_deferred("pixeltanks")
		return
	if first_launch and "--pixelboats" in OS.get_cmdline_user_args():
		var args: PackedStringArray = OS.get_cmdline_user_args()
		var index: int = args.find("--pixelboats-expedition")
		if index>=0:
			if index+1>=args.size() or args.count("--pixelboats-expedition")!=1 or not BoatConfig.EXPEDITIONS.has(args[index+1]):
				push_error("Refused unknown or ambiguous Pixelboats expedition")
				get_tree().quit(2)
				return
			launch.call_deferred("pixelboats:"+args[index+1])
		else: launch.call_deferred("pixelboats")
		return
	if first_launch and "--wave-flow" in OS.get_cmdline_user_args():
		launch.call_deferred("wave_flow")
		return
	if first_launch and "--materials-lab" in OS.get_cmdline_user_args():
		launch.call_deferred("materials_lab")
		return
	if first_launch and "--persistent-expedition" in OS.get_cmdline_user_args():
		launch.call_deferred("persistent_expedition")
		return
	if first_launch and "--persistent-areas" in OS.get_cmdline_user_args():
		launch.call_deferred("persistent_areas")
		return
	if first_launch and "--workbench" in OS.get_cmdline_user_args():
		# Retain the existing argument-routing receipt for its current consumers.
		# Strata qualification separately requires actual native World admission.
		print("SHARED_WORKBENCH_LAUNCH_READY")
		launch.call_deferred("shared_workbench")
		return
	if first_launch and "--semantic-depth" in OS.get_cmdline_user_args():
		get_tree().change_scene_to_file.call_deferred("res://semantic_depth.tscn")
		return
	if first_launch and "--flight-lab" in OS.get_cmdline_user_args():
		get_tree().change_scene_to_file.call_deferred("res://flight_lab.tscn")
		return
	if first_launch and "--player-playground" in OS.get_cmdline_user_args():
		get_tree().change_scene_to_file.call_deferred("res://player_playground.tscn")
		return
	if first_launch and "--deepworks" in OS.get_cmdline_user_args():
		get_tree().change_scene_to_file.call_deferred("res://deepworks.tscn")
		return
	if first_launch and "--depth-lab" in OS.get_cmdline_user_args():
		get_tree().set_meta("cybersand_depth_lab_visited", true)
		get_tree().change_scene_to_file.call_deferred("res://depth_lab.tscn")
		return
	if first_launch and ("--blacksite-nine" in OS.get_cmdline_user_args() or "--showcase" in OS.get_cmdline_user_args()):
		get_tree().change_scene_to_file.call_deferred("res://main.tscn")
		return
	_build_menu()


func _build_menu() -> void:
	var background := ColorRect.new()
	background.color = Color(0.025, 0.035, 0.055)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 48
	scroll.offset_top = 32
	scroll.offset_right = -48
	scroll.offset_bottom = -32
	add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	scroll.add_child(column)
	_label(column, "CYBERSAND / WEB WORKBENCH" if OS.has_feature("web") else "CYBERSAND / PLAY & EXPERIMENT", 30)
	if OS.has_feature("web"):
		_label(column,"The current native material engine and Workbench. Begin at 512 × 512; canvas sides up to 2048 remain available. Water controls stay in Water Lab.",18)
		_label(column,"Threaded browser runtime" if OS.has_feature("threads") else "Compatibility browser runtime · one native cellular worker",16)
		_label(column,"Authored starts can be saved in this browser or downloaded. Persistent areas provides separate evolved checkpoints. Use the same browser, hostname and port to return to local saves.",16)
		if not ClassDB.class_exists(&"RapierPhysicsServer2D"):
			_label(column,"Cellular evaluator: rigid actors, vehicles and mechanical scenes require a source-built Rapier runtime and are unavailable here.",16)
	var introduction := "Choose a feature. F2 returns here; returning closes the current session. Showcase maps start paused. F5 selects 46 articulated Rapier actors or sampled references in the sandbox and showcase maps."
	if OS.has_feature("web"):
		introduction = "Choose a feature. F2 returns here; returning closes the current session. Start in the Workbench to paint, explore materials, select Water solvers and create authored worlds. Disabled entries explain their runtime requirements."
	_label(column, introduction, 18)
	_launch_status = Label.new()
	_launch_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_launch_status.text = launch_error
	_launch_status.visible = not launch_error.is_empty()
	column.add_child(_launch_status)
	if OS.has_feature("web"):
		_build_browser_worker_control(column)
		_build_browser_presentation_control(column)
	var workbench_title := "Development workbench — blank canvas, flyer fleet, materials and solver controls"
	if OS.has_feature("web"): workbench_title = "Development workbench — paint, materials, Water and creative authoring"
	_button(column, workbench_title, "shared_workbench")
	_button(column, "Destruction Workshop (Experimental) — destructible matter, supports, fragments and native debris", "destruction_workshop")
	_button(column, "PixelTanks — tracked tanks, engineering vehicles, dry and wet terrain", "pixeltanks")
	_button(column, "Pixelboats — pilot Inlet Runner through simulated waves in the Workbench", "pixelboats")
	for route: String in BoatConfig.EXPEDITIONS:
		_button(column,"Pixelboats expedition — "+str(BoatConfig.item(BoatConfig.SCENES,route).label)+" · 8192 × 1024","pixelboats:"+route)
	_button(column, "Persistent areas — experimental three-area Workbench, saved dynamics and bounded catch-up", "persistent_areas")
	_button(column, "Persistent expedition — seven connected areas, persistent edits and predictive travel", "persistent_expedition")
	if OS.has_feature("web"):
		_button(column,"Open persistent checkpoint… — restore a download as an independent copy","persistent_checkpoint_import")
		if not _imported_checkpoint().is_empty():
			_button(column,"Continue imported profile — resume the last independent checkpoint copy","persistent_restored")
	_button(column, "Materials Lab — native inspector, candidate authoring and reproducible tests", "materials_lab")
	_button(column, "Play session — shared desktop course, five mechanical players and solver choices", "play_session")
	_button(column, "Player playground — stunt buggy, trials bike, acrobat, spacecraft, material swarms and jet barrel", "player_playground")
	_button(column, "Deepworks — 1024 × 1024 multilayer material exhibition", "deepworks")
	_button(column, "Blacksite Nine — connected industrial complex", "blacksite")
	_button(column, "Neon Reliquary — four showcase districts", "showcase")
	_button(column, "Actor sandbox — 46 articulated Rapier rigs / F5", "actors")
	_button(column, "Materials sandbox / Experiment Tower — F9", "sandbox")
	_button(column, "Liquid comparison — solver policies and protected Dam Break", "liquid_comparison")
	_button(column, "Wave Flow — experimental Water, waves, native workers and real Needle", "wave_flow")
	_button(column, "Thunderbowl — actor control arena", "thunderbowl")
	_button(column, "Physical Thunderbowl — articulated actors, tools and scripted pilots", "physical_actors")
	_button(column, "Physical usable course — 32 tools, payloads and processors", "physical_usables")
	_button(column, "4LY Flight Lab — four physical drones, real native/Rapier navigation", "flight_lab")
	_button(column, "World generation workbench — terrain authoring preview", "worldgen")
	_button(column, "Semantic depth — refinery service gallery and flooded cavern", "semantic_depth")
	_button(column, "Strata Theatre — layering and parallax depth lab", "depth")
	_label(column, "BLACKSITE COMPARISONS / fresh reset for each arm", 22)
	_label(column, "Original single-hull Rapier barrel and Ripper reference trials: A/D drive, Q/E torque, Space short upward pulse. The articulated actor versions and scripted pilots are available through F5 and Physical Thunderbowl.", 17)
	for arm: String in Trial.ARMS:
		_button(column, "Blacksite / " + arm, Trial.PREFIX + arm)

func _label(parent: Node, text: String, size: int) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	parent.add_child(label)

func _button(parent: Node, text: String, destination: String) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 44
	button.tooltip_text = text
	button.set_meta("cybersand_feature_destination",destination)
	var reason := capability_refusal(destination)
	button.disabled = not reason.is_empty()
	if not reason.is_empty(): button.tooltip_text = reason
	_launch_buttons.append(button)
	button.pressed.connect(func() -> void: launch(destination))
	parent.add_child(button)

func scene_for_feature(destination: String) -> String:
	if OS.has_feature("web") and destination == "persistent_restored": return "res://persistent_areas.tscn"
	if Trial.contains(destination): return "res://main.tscn"
	if destination.begins_with("pixelboats:"):
		return "res://main.tscn" if BoatConfig.EXPEDITIONS.has(destination.trim_prefix("pixelboats:")) else ""
	return str(FEATURE_SCENES.get(destination,""))


func _request_scene_change(scene: String) -> Error:
	return get_tree().change_scene_to_file(scene)


func _refuse_launch(reason: String) -> bool:
	launch_error = reason
	# A direct launch can fail before the menu was built. Keep the same
	# recovery choices available instead of leaving an empty scene.
	if _launch_status == null: _build_menu()
	_launch_status.text = reason
	_launch_status.show()
	return false


func launch(destination: String) -> bool:
	# Keep feature and vehicle route metadata in the same scene transaction.
	# A refused or duplicate click must not poison a later ordinary Workbench.
	if _launch_pending or _web_launch_pending or not is_inside_tree(): return false
	if OS.has_feature("web"):
		var worker_reason: String = preload("res://scripts/web_execution_policy.gd").worker_request_error(int(ProjectSettings.get_setting("cybersand/native_worker_threads",0)))
		if not worker_reason.is_empty(): return _refuse_launch(worker_reason + " Choose a supported worker request in the launcher.")
	var reason := capability_refusal(destination)
	if not reason.is_empty(): return _refuse_launch(reason)
	if OS.has_feature("web") and destination == "persistent_checkpoint_import":
		_choose_checkpoint()
		return true
	if OS.has_feature("web") and destination == "persistent_restored":
		var bookmark := _imported_checkpoint()
		if bookmark.is_empty(): return _refuse_launch("No imported checkpoint matches this exact native runtime. Open its downloaded file first.")
		get_tree().set_meta("cybersand_web_restored_profile",bookmark)
	var tree: SceneTree = get_tree()
	if tree.current_scene != self: return false
	var scene := scene_for_feature(destination)
	if scene.is_empty(): return _refuse_launch("Unknown feature; choose one of the available entries.")
	var previous: Dictionary = {}
	for key: String in ["cybersand_feature","cybersand_pixelboats_start","cybersand_pixelboats_start_model"]:
		if tree.has_meta(key): previous[key] = tree.get_meta(key)
	var feature: String = destination
	tree.remove_meta("cybersand_pixelboats_start")
	tree.remove_meta("cybersand_pixelboats_start_model")
	if destination == "pixelboats" or destination.begins_with("pixelboats:"):
		feature = "shared_workbench"
		var route: String = "inlet" if destination == "pixelboats" else destination.trim_prefix("pixelboats:")
		tree.set_meta("cybersand_pixelboats_start",route)
		if BoatConfig.EXPEDITIONS.has(route):
			tree.set_meta("cybersand_pixelboats_start_model",BoatConfig.EXPEDITIONS[route])
	_launch_pending = true
	launch_error = ""
	tree.set_meta("cybersand_feature",feature)
	if OS.has_feature("web"):
		if _launch_status == null: _build_menu()
		_launch_status.text = "Opening %s… Preparing the shared scene and native runtime." % destination.replace("_"," ")
		_launch_status.show()
		for button: Button in _launch_buttons: button.disabled = true
		_complete_web_launch.call_deferred(scene,previous)
		return true
	var error := _request_scene_change(scene)
	if error == OK: return true
	_launch_pending = false
	for key: String in ["cybersand_feature","cybersand_pixelboats_start","cybersand_pixelboats_start_model"]:
		if previous.has(key): tree.set_meta(key,previous[key])
		else: tree.remove_meta(key)
	return _refuse_launch("Could not open this feature (%s). The current selection is unchanged; choose an entry to retry." % error_string(error))


func capability_refusal(destination: String) -> String:
	if not OS.has_feature("web"): return ""
	if not ClassDB.class_exists(&"CyberNativeCellWorld") or not ClassDB.class_exists(&"CyberDemoBridge"):
		return "The native Web runtime did not load. Reload the complete evaluator from its preview server."
	if destination == "persistent_expedition":
		return "The seven-area expedition remains desktop-only. Browser checkpoints retain the separate three-area profile."
	if destination.begins_with("pixelboats:"):
		return "This expedition exceeds the browser 2048-side canvas envelope. Use the desktop evaluator."
	if destination in ["worldgen","semantic_depth"] and not ClassDB.class_exists(&"CyberWorldGenerator"):
		return "This evaluator does not include the current native generator."
	var cellular_features := ["shared_workbench","materials_lab","worldgen","semantic_depth","deepworks","depth","persistent_areas","persistent_restored","persistent_checkpoint_import"]
	if destination not in cellular_features and not ClassDB.class_exists(&"RapierPhysicsServer2D"):
		return "This feature requires a qualified source-built Rapier Web runtime. Native painting, Water and cellular authoring remain available in Development workbench."
	return ""

func _complete_web_launch(scene: String, previous: Dictionary) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or get_tree().current_scene != self: return
	var error := _request_scene_change(scene)
	if error == OK: return
	_launch_pending = false
	for key: String in ["cybersand_feature","cybersand_pixelboats_start","cybersand_pixelboats_start_model"]:
		if previous.has(key): get_tree().set_meta(key,previous[key])
		else: get_tree().remove_meta(key)
	for button: Button in _launch_buttons:
		button.disabled = not capability_refusal(str(button.get_meta("cybersand_feature_destination",""))).is_empty()
	_refuse_launch("Could not open this feature (%s). The current selection is retained; choose an entry to retry." % error_string(error))


func _imported_checkpoint() -> Dictionary:
	var identity := WebArchive.runtime_identity()
	if not identity.get("ok",false): return {}
	var active: Variant = get_tree().get_meta("cybersand_web_restored_profile",{})
	if WebArchive.valid_bookmark(active,identity): return active
	return WebArchive.read_bookmark(identity)


func _choose_checkpoint() -> void:
	var platform := WebPlatform.ensure(get_tree())
	if platform==null: return
	if _launch_status == null: _build_menu()
	_launch_status.show()
	_web_launch_pending = true
	_web_import_pending = true
	for button: Button in _launch_buttons: button.disabled = true
	_launch_status.text = "Choose a persistent checkpoint (maximum 64 MiB). It opens as a separate copy; existing profiles are retained."
	platform.file_imported.connect(_checkpoint_selected)
	platform.import_failed.connect(_checkpoint_import_failed)
	var error: Error = platform.request_file_import(".cyspbackup",WebArchive.MAX_BYTES)
	if error!=OK: _checkpoint_import_failed("Could not open the browser file picker: "+error_string(error))


func _disconnect_checkpoint_picker() -> void:
	if not _web_import_pending: return
	_web_import_pending = false
	var platform := WebPlatform.ensure(get_tree())
	if platform!=null:
		if platform.file_imported.is_connected(_checkpoint_selected): platform.file_imported.disconnect(_checkpoint_selected)
		if platform.import_failed.is_connected(_checkpoint_import_failed): platform.import_failed.disconnect(_checkpoint_import_failed)


func _checkpoint_import_failed(reason: String) -> void:
	_disconnect_checkpoint_picker()
	_web_launch_pending = false
	_launch_status.text = "Checkpoint refused: "+reason
	for button: Button in _launch_buttons:
		button.disabled = not capability_refusal(str(button.get_meta("cybersand_feature_destination",""))).is_empty()


func _checkpoint_selected(_filename: String, data: PackedByteArray) -> void:
	_disconnect_checkpoint_picker()
	_launch_status.text = "Checking the original checkpoint bytes and exact native identity, then saving an independent copy…"
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var restored: Dictionary = await WebArchive.import_as_copy(data)
	if not is_inside_tree() or get_tree().current_scene != self: return
	if not restored.get("ok",false):
		_checkpoint_import_failed(str(restored.get("error","The checkpoint could not be restored")))
		return
	get_tree().set_meta("cybersand_web_restored_profile",restored.bookmark)
	_web_launch_pending = false
	launch("persistent_restored")


func _exit_tree() -> void:
	if not _web_import_pending: return
	var platform := get_tree().root.get_node_or_null("CyberWebPlatform")
	_disconnect_checkpoint_picker()
	if platform != null: platform.cancel_file_import()

func _build_browser_worker_control(parent: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = "Native workers for next session"
	row.add_child(label)
	var choice := OptionButton.new()
	var requested := int(ProjectSettings.get_setting("cybersand/native_worker_threads",0))
	var allowed: Array[int] = preload("res://scripts/web_execution_policy.gd").allowed_worker_requests()
	for count: int in allowed: choice.add_item("Automatic" if count == 0 else str(count),count)
	if requested not in allowed:
		choice.add_item("Unsupported saved request: %d — choose a supported value" % requested,requested)
		choice.set_item_disabled(choice.item_count-1,true)
	choice.select(choice.get_item_index(requested))
	choice.tooltip_text = "Worker request for each native World. Compatibility builds allow Automatic or 1; threaded builds allow Automatic, 1, 2, 4 or 6. Concurrent private Worlds share the browser's thread resources."
	choice.item_selected.connect(func(index: int) -> void:
		if _launch_pending or _web_launch_pending: return
		var count := choice.get_item_id(index)
		var reason: String = preload("res://scripts/web_execution_policy.gd").worker_request_error(count)
		if not reason.is_empty(): _refuse_launch(reason); return
		var saved: Dictionary = preload("res://scripts/workbench_worker_preferences.gd").save_request(count)
		if not saved.get("ok",false): _refuse_launch(str(saved.get("error","Could not save worker request."))); return
		ProjectSettings.set_setting("cybersand/native_worker_threads",count)
		WebPlatform.ensure(get_tree()).flush_user_storage()
		launch_error = ""
		_launch_status.text = "Native worker request selected for the next session; browser storage synchronization requested."
		_launch_status.show())
	row.add_child(choice)
	if OS.has_feature("threads"):
		_label(parent,"Overlapping resident, Batch, Architecture and Materials Lab workloads still require browser qualification. Use the compatibility profile or request 1 for serial native pools; browser contention remains under investigation.",14)


func _build_browser_presentation_control(parent: VBoxContainer) -> void:
	var policy = preload("res://scripts/web_presentation_policy.gd")
	var selected: Dictionary = policy.capture()
	var row := HFlowContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = "Presentation for next Workbench"
	row.add_child(label)
	var choice := OptionButton.new()
	choice.name = "BrowserPresentationRoute"
	choice.add_item("Reference · full shader",0)
	choice.add_item("Experimental · desktop ANGLE contract",1)
	choice.select(1 if selected.experimental else 0)
	choice.tooltip_text = "Explicit comparison using the existing desktop ANGLE presentation path. Native materials and simulation are unchanged. Browser appearance and performance still require qualification."
	choice.item_selected.connect(func(index: int) -> void:
		if _launch_pending or _web_launch_pending: return
		ProjectSettings.set_setting(policy.SETTING,policy.DESKTOP_ANGLE if choice.get_item_id(index) == 1 else policy.REFERENCE)
		_launch_status.text = "Presentation selected for the next Workbench session."
		_launch_status.show())
	row.add_child(choice)
	var graphics: Dictionary = selected.get("actual_graphics",{})
	_label(parent,"Actual browser renderer: " + str(graphics.get("renderer","unavailable")),14)
	_label(parent,"Reference is the default. The experimental choice selects a presentation contract; it does not change or identify the browser graphics backend.",14)


func browser_presentation_observation() -> Dictionary:
	return preload("res://scripts/web_presentation_policy.gd").capture().duplicate(true)
