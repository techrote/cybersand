extends Control

const Menu = preload("res://scripts/web_start_menu.gd")
const WebPlatform = preload("res://scripts/web_platform.gd")
const WebArchive = preload("res://scripts/web_profile_archive.gd")
const BrowserPolicy = preload("res://scripts/web_execution_policy.gd")
const Presentation = preload("res://scripts/web_presentation_policy.gd")
const SESSION_KEYS := ["cybersand_feature","cybersand_pixelboats_start","cybersand_pixelboats_start_model",
	"pixelflyers_requested","cybersand_web_map","cybersand_web_restored_profile"]
const Trial = preload("res://scripts/physical_actor_trial.gd")
const BoatConfig = preload("res://scripts/pixelboats_config.gd")
const FEATURE_SCENES := {
	"shared_workbench":"res://main.tscn", "play_session":"res://main.tscn",
	"grey_area_51":"res://main.tscn", "blacksite":"res://main.tscn", "showcase":"res://main.tscn",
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
	"pixelflyers":"res://main.tscn",
}
var _launch_pending := false
var launch_error := ""
var _launch_status: Label

var _launch_buttons: Array[Button] = []
var _web_launch_pending := false
var _web_import_pending := false
var _map_choice: OptionButton


func _ready() -> void:
	if OS.has_feature("web"):
		get_window().gui_embed_subwindows = true
		WebPlatform.ensure(get_tree())
	# Validate a disposable test launch before reading player preferences.
	if preload("res://scripts/workbench_test_boot.gd").route(self): return
	# Read before Main constructs the next session's SimulationWorker, including
	# an ordinary return to this launcher. An already constructed worker keeps
	# its request; saving the preference never changes the active native pool.
	preload("res://scripts/workbench_worker_preferences.gd").apply_for_next_session()
	if OS.has_feature("web"):
		_build_menu()
		return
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
	if first_launch and "--pixelflyers" in OS.get_cmdline_user_args():
		launch.call_deferred("pixelflyers")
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
	if first_launch:
		for option: String in OS.get_cmdline_user_args():
			if option.begins_with("--frontier=") and option.trim_prefix("--frontier=") in load("res://scripts/workbench_frontier.gd").MODES:
				get_tree().set_meta("cybersand_frontier",option.trim_prefix("--frontier="))
				launch.call_deferred("shared_workbench")
				return

			if option.begins_with("--places="):
				launch.call_deferred("shared_workbench")
				return
			if option.begins_with("--mixed-yard=") and option.trim_prefix("--mixed-yard=") in load("res://scripts/workbench_mixed_yard.gd").Maps:
				get_tree().set_meta("cybersand_mixed_yard",option.trim_prefix("--mixed-yard="))
				launch.call_deferred("shared_workbench")
				return
	if first_launch and "--aviary" in OS.get_cmdline_user_args():
		get_tree().set_meta("cybersand_aviary",true)
		launch.call_deferred("shared_workbench")
		return
	if first_launch and "--kettle" in OS.get_cmdline_user_args():
		get_tree().set_meta("cybersand_kettle",true)
		launch.call_deferred("shared_workbench")
		return
	var world_modes := ["--overdue","--meridian","--meridian-play","--wideworld","--wideworld-buffered","--wideworld-signal"]
	if first_launch and world_modes.any(func(mode: String) -> bool: return mode in OS.get_cmdline_user_args()):
		get_tree().set_meta("cybersand_wideworld",true)
		launch.call_deferred("shared_workbench")
		return
	# An ordinary desktop start enters the shared editor. F2 still returns
	# to this launcher. Never replay the map chooser on recovery or Again.
	if first_launch and OS.get_name() in ["Windows","Linux","macOS"] and OS.get_cmdline_user_args().is_empty() and DisplayServer.get_name() != "headless":
		get_tree().set_meta("workbench_welcome",true)
		launch.call_deferred("shared_workbench")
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
	if first_launch and ("--grey-area-51" in OS.get_cmdline_user_args() or "--blacksite-nine" in OS.get_cmdline_user_args() or "--showcase" in OS.get_cmdline_user_args()):
		get_tree().change_scene_to_file.call_deferred("res://main.tscn")
		return
	# A direct map shortcut uses the same desktop simulation defaults as Maps.
	# Keep the separate --workbench launch policy above intact.
	var args := OS.get_cmdline_user_args()
	if first_launch and not args.is_empty() and args[0].begins_with("--map="):
		launch.call_deferred("shared_workbench")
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
	if OS.has_feature("web"):
		_build_browser_menu(column)
		return
	_label(column, "CYBERSAND / PLAY & EXPERIMENT", 30)
	_label(column, "Choose a feature. F2 returns here; returning closes the current session. Showcase maps start paused. F5 selects 47 articulated Rapier actors or sampled references in the sandbox and showcase maps.", 18)
	_launch_status = Label.new()
	_launch_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_launch_status.text = launch_error
	_launch_status.visible = not launch_error.is_empty()
	column.add_child(_launch_status)
	_button(column, "Development workbench — blank canvas, flyer fleet, materials and solver controls", "shared_workbench")
	_button(column, "Destruction Workshop (Experimental) — destructible matter, supports, fragments and native debris", "destruction_workshop")
	_button(column, "PixelTanks — tracked tanks, engineering vehicles, dry and wet terrain", "pixeltanks")
	_button(column, "PixelFlyers — aircraft, weather and Flight & Wind Lab in the Workbench", "pixelflyers")
	_button(column, "Pixelboats — pilot Inlet Runner through simulated waves in the Workbench", "pixelboats")
	for route: String in BoatConfig.EXPEDITIONS:
		_button(column,"Pixelboats expedition — "+str(BoatConfig.item(BoatConfig.SCENES,route).label)+" · 8192 × 1024","pixelboats:"+route)
	_button(column, "Persistent areas — experimental three-area Workbench, saved dynamics and bounded catch-up", "persistent_areas")
	_button(column, "Persistent expedition — seven connected areas, persistent edits and predictive travel", "persistent_expedition")
	_button(column, "Materials Lab — native inspector, candidate authoring and reproducible tests", "materials_lab")
	_button(column, "Play session — shared desktop course, five mechanical players and solver choices", "play_session")
	_button(column, "Player playground — stunt buggy, trials bike, acrobat, spacecraft, material swarms and jet barrel", "player_playground")
	_button(column, "Deepworks — 1024 × 1024 multilayer material exhibition", "deepworks")
	_button(column, "Grey Area 51 — five-tile concrete bunker", "grey_area_51")
	_button(column, "Blacksite Nine — connected industrial complex", "blacksite")
	_button(column, "Neon Reliquary — four showcase districts", "showcase")
	_button(column, "Actor sandbox — 47 articulated Rapier rigs / F5", "actors")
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
	if OS.has_feature("web"):
		Menu.skin(button)
		button.set_meta("cybersand_feature_destination",destination)
		button.tooltip_text = capability_refusal(destination)
		button.disabled = not button.tooltip_text.is_empty()
		_launch_buttons.append(button)
	button.pressed.connect(func() -> void: launch(destination))
	parent.add_child(button)

func scene_for_feature(destination: String) -> String:
	if OS.has_feature("web"):
		if destination == "persistent_restored": return FEATURE_SCENES.persistent_areas
		if destination.begins_with("map:"): return FEATURE_SCENES.shared_workbench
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
	var tree: SceneTree = get_tree()
	if tree.current_scene != self: return false
	var bookmark := {}
	if OS.has_feature("web"):
		var reason := capability_refusal(destination)
		if not reason.is_empty(): return _refuse_launch(reason)
		var problem := BrowserPolicy.worker_request_error(int(ProjectSettings.get_setting("cybersand/native_worker_threads",0)))
		if not problem.is_empty(): return _refuse_launch(problem)
		if destination == "persistent_checkpoint_import":
			_choose_checkpoint()
			return true
		if destination == "persistent_restored":
			bookmark = _imported_checkpoint()
			if bookmark.is_empty(): return _refuse_launch("Open a downloaded checkpoint matching this native build first.")
	var scene := scene_for_feature(destination)
	if scene.is_empty(): return _refuse_launch("Unknown feature; choose one of the available entries.")
	var previous: Dictionary = {}
	for key: String in SESSION_KEYS:
		if tree.has_meta(key): previous[key] = tree.get_meta(key)
	var feature: String = destination
	tree.remove_meta("cybersand_pixelboats_start")
	tree.remove_meta("cybersand_pixelboats_start_model")
	tree.remove_meta("pixelflyers_requested")
	if OS.has_feature("web"):
		tree.remove_meta("cybersand_web_map")
		if destination.begins_with("map:"):
			feature = "shared_workbench"
			tree.set_meta("cybersand_web_map",destination.trim_prefix("map:"))
		if not bookmark.is_empty(): tree.set_meta("cybersand_web_restored_profile",bookmark)
	if destination == "pixelflyers":
		feature = "shared_workbench"
		tree.set_meta("pixelflyers_requested",true)
	if destination == "pixelboats" or destination.begins_with("pixelboats:"):
		feature = "shared_workbench"
		var route: String = "inlet" if destination == "pixelboats" else destination.trim_prefix("pixelboats:")
		tree.set_meta("cybersand_pixelboats_start",route)
		if BoatConfig.EXPEDITIONS.has(route):
			tree.set_meta("cybersand_pixelboats_start_model",BoatConfig.EXPEDITIONS[route])
	_launch_pending = true
	launch_error = ""
	tree.set_meta("cybersand_feature",feature)
	if OS.has_feature("web") and _launch_status != null:
		_launch_status.text = "Opening " + destination.replace("_"," ") + "…"
		_launch_status.show()
		for button: Button in _launch_buttons: button.disabled = true
		if _map_choice != null: _map_choice.disabled = true
		_change_after_draw(scene,previous)
		return true
	return _change(scene,previous)


func _change_after_draw(scene: String, previous: Dictionary) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if is_inside_tree() and get_tree().current_scene == self: _change(scene,previous)


func _change(scene: String, previous: Dictionary) -> bool:
	var tree := get_tree()
	var error := _request_scene_change(scene)
	if error == OK: return true
	_launch_pending = false
	if OS.has_feature("web"): _restore_browser_controls()
	for key: String in SESSION_KEYS:
		if previous.has(key): tree.set_meta(key,previous[key])
		else: tree.remove_meta(key)
	return _refuse_launch("Could not open this feature (%s). The current selection is unchanged; choose an entry to retry." % error_string(error))


func capability_refusal(destination: String) -> String:
	if not OS.has_feature("web"): return ""
	if not CyberWebCapabilities.native_available():
		return "Native Web runtime unavailable. Restart from a complete evaluator."
	if destination.begins_with("map:"):
		var maps := load("res://scripts/workbench_exemplar_maps.gd")
		if not maps.offered(destination.trim_prefix("map:")): return "This map is unavailable in the current browser profile. Choose a listed start."
		return ""
	if destination in ["shared_workbench","materials_lab","persistent_areas","persistent_restored","persistent_checkpoint_import"]: return ""
	if destination in ["worldgen","semantic_depth","depth","deepworks"]:
		return "" if ClassDB.class_exists(&"CyberWorldGenerator") else "Native generator unavailable."
	return "This feature needs the desktop evaluator."


func _restore_browser_controls() -> void:
	if _map_choice != null: _map_choice.disabled = false
	for button: Button in _launch_buttons:
		button.disabled = not capability_refusal(str(button.get_meta("cybersand_feature_destination",""))).is_empty()


func _build_browser_menu(column: VBoxContainer) -> void:
	var physics := CyberWebCapabilities.physics()
	var route := "Threaded" if OS.has_feature("threads") else "Compatibility"
	var status := "Rapier2D · manual step verified" if physics.ok else "Cellular only · "+str(physics.reason)
	Menu.header(column,route,status)
	var maps: Array = load("res://scripts/workbench_exemplar_maps.gd").available()
	if maps.is_empty(): _button(column,"New Workbench","shared_workbench")
	else: Menu.picker(self,column,maps)
	_launch_status = Menu.note(column,launch_error,16,Menu.GOLD,true)
	_launch_status.visible = not launch_error.is_empty()
	Menu.note(column,"P   Play or pause        ·        Maps   Change start        ·        Play view   Hide tools        ·        F2   Return here",16,Menu.PAPER,true)
	if not physics.ok:
		Menu.note(column,"Actors, Cableworks, Deckwalker and Breakable need Rapier2D. Paint, Water and material reactions remain available.",15,Menu.GOLD,true)
	var session := VBoxContainer.new()
	Menu.section(column).add_child(session)
	session.add_theme_constant_override("separation",9)
	var settings := Menu.row(session)
	_build_browser_worker_control(settings)
	_build_browser_presentation_control(settings)
	Menu.note(session,"WebGL 2   /   "+str(Presentation.browser_graphics().get("renderer","Renderer not reported"))+"   ·   2,097,152 cell limit",14,Menu.DIM,true)
	Menu.note(column,"LABS   /   SAVED WORLDS",14,Menu.MINT)
	var more := Menu.row(column)
	_button(more,"Materials Lab","materials_lab")
	_button(more,"World generator","worldgen")
	_button(more,"Depth Lab","depth")
	_button(more,"Persistent areas","persistent_areas")
	_button(more,"Import checkpoint…","persistent_checkpoint_import")
	if not _imported_checkpoint().is_empty(): _button(more,"Continue imported copy","persistent_restored")
	Menu.note(column,"Reopen saves in the same browser, host and port. Download a backup before clearing browser data.",15,Menu.DIM,true)


func _imported_checkpoint() -> Dictionary:
	var identity := WebArchive.runtime_identity()
	if not identity.get("ok",false): return {}
	var active: Variant = get_tree().get_meta("cybersand_web_restored_profile",{})
	if WebArchive.valid_bookmark(active,identity): return active
	return WebArchive.read_bookmark(identity)


func _choose_checkpoint() -> void:
	var platform := WebPlatform.ensure(get_tree())
	if platform==null: return
	if _map_choice != null: _map_choice.disabled = true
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
	_restore_browser_controls()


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
	_restore_browser_controls()
	launch("persistent_restored")


func _exit_tree() -> void:
	if not _web_import_pending: return
	var platform := get_tree().root.get_node_or_null("CyberWebPlatform")
	_disconnect_checkpoint_picker()
	if platform != null: platform.cancel_file_import()

func _build_browser_worker_control(parent: HFlowContainer) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = "Native workers"
	row.add_child(label)
	var choice := OptionButton.new()
	choice.name = "BrowserWorkers"
	Menu.skin(choice)
	var requested := int(ProjectSettings.get_setting("cybersand/native_worker_threads",0))
	var allowed: Array[int] = BrowserPolicy.allowed_worker_requests()
	for count: int in allowed: choice.add_item(("Automatic" if OS.has_feature("threads") else "Automatic · 1") if count == 0 else str(count),count)
	if requested not in allowed:
		choice.add_item("Unsupported saved request: %d — choose a supported value" % requested,requested)
		choice.set_item_disabled(choice.item_count-1,true)
	choice.select(choice.get_item_index(requested))
	choice.tooltip_text = "Worker request for each native World. Compatibility builds allow Automatic or 1; threaded builds allow Automatic, 1, 2, 4 or 6. Concurrent private Worlds share the browser's thread resources."
	choice.item_selected.connect(func(index: int) -> void:
		if _launch_pending or _web_launch_pending: return
		var count := choice.get_item_id(index)
		var reason: String = BrowserPolicy.worker_request_error(count)
		if not reason.is_empty(): _refuse_launch(reason); return
		var saved: Dictionary = preload("res://scripts/workbench_worker_preferences.gd").save_request(count)
		if not saved.get("ok",false): _refuse_launch(str(saved.get("error","Could not save worker request."))); return
		ProjectSettings.set_setting("cybersand/native_worker_threads",count)
		WebPlatform.ensure(get_tree()).flush_user_storage()
		launch_error = ""
		_launch_status.text = "Native worker request selected for the next session; browser storage synchronization requested."
		_launch_status.show())
	row.add_child(choice)


func _build_browser_presentation_control(parent: HFlowContainer) -> void:
	var selected: Dictionary = Presentation.capture()
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = "Presentation"
	row.add_child(label)
	var choice := OptionButton.new()
	choice.name = "BrowserPresentationRoute"
	Menu.skin(choice)
	var contracts := [Presentation.BALANCED,Presentation.DESKTOP_ANGLE,Presentation.REFERENCE,Presentation.FAST]
	choice.add_item("Balanced · lighter finishes",0)
	choice.add_item("Desktop ANGLE · slow compile",1)
	choice.add_item("Reference · slow compile",2)
	choice.add_item("Fast · flat finishes",3)
	choice.select(maxi(0,contracts.find(selected.selected_contract)))
	choice.tooltip_text = "Balanced keeps surface detail. Fast uses flat finishes, fixed Water coverage patterns and no ambient particles or piece shadows. Try it for large maps or software graphics. ANGLE and Reference can take minutes to compile. Simulation stays the same."
	choice.item_selected.connect(func(index: int) -> void:
		if _launch_pending or _web_launch_pending: return
		ProjectSettings.set_setting(Presentation.SETTING,contracts[index])
		_launch_status.text = "Presentation selected for the next Workbench session."
		_launch_status.show())
	row.add_child(choice)


func browser_presentation_observation() -> Dictionary:
	return Presentation.capture().duplicate(true)
