extends Control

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

func _ready() -> void:
	# Validate a disposable test launch before reading player preferences.
	if preload("res://scripts/workbench_test_boot.gd").route(self): return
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
	button.pressed.connect(func() -> void: launch(destination))
	parent.add_child(button)

func scene_for_feature(destination: String) -> String:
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
	if _launch_pending or not is_inside_tree(): return false
	var tree: SceneTree = get_tree()
	if tree.current_scene != self: return false
	var scene := scene_for_feature(destination)
	if scene.is_empty(): return _refuse_launch("Unknown feature; choose one of the available entries.")
	var previous: Dictionary = {}
	for key: String in ["cybersand_feature","cybersand_pixelboats_start","cybersand_pixelboats_start_model","pixelflyers_requested"]:
		if tree.has_meta(key): previous[key] = tree.get_meta(key)
	var feature: String = destination
	tree.remove_meta("cybersand_pixelboats_start")
	tree.remove_meta("cybersand_pixelboats_start_model")
	tree.remove_meta("pixelflyers_requested")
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
	var error := _request_scene_change(scene)
	if error == OK: return true
	_launch_pending = false
	for key: String in ["cybersand_feature","cybersand_pixelboats_start","cybersand_pixelboats_start_model","pixelflyers_requested"]:
		if previous.has(key): tree.set_meta(key,previous[key])
		else: tree.remove_meta(key)
	return _refuse_launch("Could not open this feature (%s). The current selection is unchanged; choose an entry to retry." % error_string(error))
