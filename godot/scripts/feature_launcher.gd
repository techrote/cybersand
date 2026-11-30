extends Control

const Trial = preload("res://scripts/physical_actor_trial.gd")
const WebPlatform = preload("res://scripts/web_platform.gd")
const WebArchive = preload("res://scripts/web_profile_archive.gd")

var _launch_status: Label
var _launch_buttons: Array[Button] = []
var _web_launch_pending := false
var _web_import_pending := false


func _ready() -> void:
	if OS.has_feature("web"):
		WebPlatform.ensure(get_tree())
		get_window().gui_embed_subwindows = true
		if preload("res://goblin/web_goblin_profile.gd").requested():
			# Even a refused bootstrap opens only the developer refusal panel.
			# Normal owner data is never mounted in this disposable instance.
			preload("res://goblin/web_goblin_profile.gd").prepare()
			get_tree().set_meta("cybersand_feature","web_goblin")
			get_tree().change_scene_to_file.call_deferred("res://goblin/goblin.tscn")
			return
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
	# The compatibility export must not inherit a desktop worker preference.
	if OS.has_feature("web") and not OS.has_feature("threads"):
		ProjectSettings.set_setting("cybersand/native_worker_threads", 1)
	# Keep existing direct-launch arguments compatible with the desktop wrapper.
	var first_launch: bool = not get_tree().has_meta("cybersand_launch_args_consumed")
	get_tree().set_meta("cybersand_launch_args_consumed", true)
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
	_label(column, "CYBERSAND / WEB WORKBENCH" if OS.has_feature("web") else "CYBERSAND / PLAY & EXPERIMENT", 30)
	if OS.has_feature("web"):
		_label(column, "The shared CyberSand Workbench in your browser. Begin with a 512 × 512 canvas; 1024 and 2048 are available in Details. Use Save start for this browser and Download start for a portable copy.", 18)
		_label(column, "Threaded browser runtime" if OS.has_feature("threads") else "Compatibility browser runtime · one native cellular worker", 16)
		_label(column, "Native inspection, painting, generation, actors and local Art JSON use the current engine. Material compilation, external reciprocal executables and model-service requests require the desktop Workbench.", 16)
	_launch_status = Label.new()
	_launch_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_launch_status)
	_label(column, "Choose a feature. F2 returns here; returning closes the current session. Showcase maps start paused. F5 selects 46 articulated Rapier actors or sampled references in the sandbox and showcase maps.", 18)
	_button(column, "Development workbench — blank canvas, flyer fleet, materials and solver controls", "shared_workbench")
	_button(column, "Persistent areas — experimental three-area Workbench, saved dynamics and bounded catch-up", "persistent_areas")
	if OS.has_feature("web"):
		_button(column,"Open persistent checkpoint… — restore a download as an independent copy", "persistent_checkpoint_import")
		if not _imported_checkpoint().is_empty():
			_button(column,"Continue imported profile — resume the last independent checkpoint copy", "persistent_restored")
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
	if OS.has_feature("web"):
		_button(column,"Developer Goblin — opt-in laboratory in a disposable memory profile", "web_goblin")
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
	button.pressed.connect(func() -> void: launch(destination))
	parent.add_child(button)
	_launch_buttons.append(button)

func capability_refusal(destination: String) -> String:
	if not OS.has_feature("web"): return ""
	if not ClassDB.class_exists(&"CyberNativeCellWorld") or not ClassDB.class_exists(&"CyberDemoBridge"):
		return "The native Web runtime did not load. Reload this complete export from its preview server; a script-only simulation is not substituted."
	if destination in ["worldgen", "semantic_depth"] and not ClassDB.class_exists(&"CyberWorldGenerator"):
		return "This export is missing the current native generator."
	if destination not in ["worldgen", "materials_lab", "semantic_depth", "deepworks", "depth"] and not ClassDB.class_exists(&"RapierPhysicsServer2D"):
		return "This feature requires the packaged Rapier2D Web runtime, which did not load."
	return ""

func launch(destination: String) -> void:
	if _web_launch_pending: return
	var reason := capability_refusal(destination)
	if not reason.is_empty():
		if _launch_status != null: _launch_status.text = reason
		return
	if destination=="persistent_checkpoint_import" and OS.has_feature("web"):
		_choose_checkpoint()
		return
	if destination=="persistent_restored" and OS.has_feature("web"):
		var bookmark := _imported_checkpoint()
		if bookmark.is_empty():
			_launch_status.text = "No imported checkpoint for this exact native runtime. Open its downloaded file first."
			return
		get_tree().set_meta("cybersand_web_restored_profile",bookmark)
	if destination == "web_goblin" and OS.has_feature("web"):
		preload("res://goblin/web_goblin_profile.gd").open_developer_entry()
		return
	var scene: String = "res://main.tscn"
	if destination == "materials_lab": scene = "res://materials_lab.tscn"
	elif destination in ["persistent_areas","persistent_restored"]: scene = "res://persistent_areas.tscn"
	elif destination == "wave_flow": scene = "res://wave_flow_evaluation.tscn"
	elif destination == "flight_lab": scene = "res://flight_lab.tscn"
	elif destination == "thunderbowl": scene = "res://examples/thunderbowl/thunderbowl.tscn"
	elif destination in ["physical_actors", "physical_usables"]: scene = "res://examples/thunderbowl/physical_thunderbowl.tscn"
	elif destination == "worldgen": scene = "res://worldgen_workbench.tscn"
	elif destination == "semantic_depth": scene = "res://semantic_depth.tscn"
	elif destination == "depth": scene = "res://depth_lab.tscn"
	elif destination == "deepworks": scene = "res://deepworks.tscn"
	elif destination == "player_playground": scene = "res://player_playground.tscn"
	if OS.has_feature("web") and _launch_status != null:
		# Parsing the shared scene dependency graph is synchronous on Web. Show
		# the requested transition before that work and accept only one request;
		# this does not move World or scene-tree ownership to another thread.
		_web_launch_pending = true
		var label := destination.replace("_"," ").capitalize()
		for button: Button in _launch_buttons:
			button.disabled = true
			if str(button.get_meta("cybersand_feature_destination","")) == destination:
				label = button.text.get_slice("—",0).strip_edges()
		_launch_status.text = "Opening %s… Preparing the shared scene and native runtime." % label
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if not is_inside_tree(): return
	var had_feature := get_tree().has_meta("cybersand_feature")
	var previous_feature: Variant = get_tree().get_meta("cybersand_feature") if had_feature else null
	get_tree().set_meta("cybersand_feature", destination)
	var error := get_tree().change_scene_to_file(scene)
	if error != OK and _launch_status != null:
		if had_feature: get_tree().set_meta("cybersand_feature",previous_feature)
		else: get_tree().remove_meta("cybersand_feature")
		_web_launch_pending = false
		_launch_status.text = "Could not open this feature (%s). Reload the complete evaluator, or choose another feature." % error_string(error)
		for button: Button in _launch_buttons:
			button.disabled = not capability_refusal(str(button.get_meta("cybersand_feature_destination",""))).is_empty()


func _imported_checkpoint() -> Dictionary:
	var identity := WebArchive.runtime_identity()
	if not identity.get("ok",false): return {}
	var active: Variant = get_tree().get_meta("cybersand_web_restored_profile",{})
	if WebArchive.valid_bookmark(active,identity): return active
	return WebArchive.read_bookmark(identity)


func _choose_checkpoint() -> void:
	var platform := WebPlatform.ensure(get_tree())
	if platform==null: return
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
	if not restored.get("ok",false):
		_checkpoint_import_failed(str(restored.get("error","The checkpoint could not be restored")))
		return
	get_tree().set_meta("cybersand_web_restored_profile",restored.bookmark)
	_web_launch_pending = false
	launch("persistent_restored")
