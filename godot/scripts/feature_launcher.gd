extends Control

const Trial = preload("res://scripts/physical_actor_trial.gd")
const BoatConfig = preload("res://scripts/pixelboats_config.gd")

func _ready() -> void:
	# A worker-count request only applies at the next new Workbench process.
	# Read before Main constructs its SimulationWorker; defaults are unchanged.
	var lab_path: String = "user://cybersand-engine-lab-workers.json"
	if FileAccess.file_exists(lab_path):
		var candidate: Variant = JSON.parse_string(FileAccess.get_file_as_string(lab_path))
		if candidate is Dictionary:
			var saved: Variant = candidate.get("native_threads")
			# JSON numbers are floats after parsing, including values saved by
			# Engine Lab as integers. Refuse fractional, non-finite and invalid
			# values before conversion instead of silently truncating them.
			if saved is int or saved is float:
				var requested: float = float(saved)
				if is_finite(requested) and requested >= 0.0 and requested <= 32.0 \
						and requested == floor(requested):
					ProjectSettings.set_setting("cybersand/native_worker_threads",int(requested))
	# Keep existing direct-launch arguments compatible with the desktop wrapper.
	var first_launch: bool = not get_tree().has_meta("cybersand_launch_args_consumed")
	get_tree().set_meta("cybersand_launch_args_consumed", true)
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
	_label(column, "Choose a feature. F2 returns here; returning closes the current session. Showcase maps start paused. F5 selects 46 articulated Rapier actors or sampled references in the sandbox and showcase maps.", 18)
	_button(column, "Development workbench — blank canvas, flyer fleet, materials and solver controls", "shared_workbench")
	_button(column, "Pixelboats — pilot Inlet Runner through simulated waves in the Workbench", "pixelboats")
	for route: String in BoatConfig.EXPEDITIONS:
		_button(column,"Pixelboats expedition — "+str(BoatConfig.item(BoatConfig.SCENES,route).label)+" · 8192 × 1024","pixelboats:"+route)
	_button(column, "Persistent areas — experimental three-area Workbench, saved dynamics and bounded catch-up", "persistent_areas")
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
	button.pressed.connect(func() -> void: launch(destination))
	parent.add_child(button)

func launch(destination: String) -> void:
	if destination.begins_with("pixelboats:"):
		var route := destination.trim_prefix("pixelboats:")
		if not BoatConfig.EXPEDITIONS.has(route):
			push_error("Unknown Pixelboats expedition")
			return
		get_tree().set_meta("cybersand_pixelboats_start",route)
		get_tree().set_meta("cybersand_pixelboats_start_model",BoatConfig.EXPEDITIONS[route])
		destination="shared_workbench"
	elif destination == "pixelboats":
		get_tree().set_meta("cybersand_pixelboats_start","inlet")
		get_tree().remove_meta("cybersand_pixelboats_start_model")
		destination = "shared_workbench"
	var scene: String = "res://main.tscn"
	if destination == "materials_lab": scene = "res://materials_lab.tscn"
	elif destination == "persistent_areas": scene = "res://persistent_areas.tscn"
	elif destination == "wave_flow": scene = "res://wave_flow_evaluation.tscn"
	elif destination == "flight_lab": scene = "res://flight_lab.tscn"
	elif destination == "thunderbowl": scene = "res://examples/thunderbowl/thunderbowl.tscn"
	elif destination in ["physical_actors", "physical_usables"]: scene = "res://examples/thunderbowl/physical_thunderbowl.tscn"
	elif destination == "worldgen": scene = "res://worldgen_workbench.tscn"
	elif destination == "semantic_depth": scene = "res://semantic_depth.tscn"
	elif destination == "depth": scene = "res://depth_lab.tscn"
	elif destination == "deepworks": scene = "res://deepworks.tscn"
	elif destination == "player_playground": scene = "res://player_playground.tscn"
	get_tree().set_meta("cybersand_feature", destination)
	get_tree().change_scene_to_file(scene)
