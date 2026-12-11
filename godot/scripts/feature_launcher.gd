extends Control

const Trial = preload("res://scripts/physical_actor_trial.gd")
const FEATURE_SCENES := {
	"shared_workbench":"res://main.tscn", "play_session":"res://main.tscn",
	"blacksite":"res://main.tscn", "showcase":"res://main.tscn",
	"actors":"res://main.tscn", "sandbox":"res://main.tscn",
	"liquid_comparison":"res://main.tscn", "materials_lab":"res://materials_lab.tscn",
	"persistent_areas":"res://persistent_areas.tscn", "wave_flow":"res://wave_flow_evaluation.tscn",
	"flight_lab":"res://flight_lab.tscn", "thunderbowl":"res://examples/thunderbowl/thunderbowl.tscn",
	"physical_actors":"res://examples/thunderbowl/physical_thunderbowl.tscn",
	"physical_usables":"res://examples/thunderbowl/physical_thunderbowl.tscn",
	"worldgen":"res://worldgen_workbench.tscn", "semantic_depth":"res://semantic_depth.tscn",
	"depth":"res://depth_lab.tscn", "deepworks":"res://deepworks.tscn",
	"player_playground":"res://player_playground.tscn",
}
var _launch_pending := false
var launch_error := ""
var _launch_status: Label

func _ready() -> void:
	# Read before Main constructs the next session's SimulationWorker, including
	# an ordinary return to this launcher. An already constructed worker keeps
	# its request; saving the preference never changes the active native pool.
	preload("res://scripts/workbench_worker_preferences.gd").apply_for_next_session()
	# Keep existing direct-launch arguments compatible with the desktop wrapper.
	var first_launch: bool = not get_tree().has_meta("cybersand_launch_args_consumed")
	get_tree().set_meta("cybersand_launch_args_consumed", true)
	if first_launch:
		preload("res://scripts/window_placement.gd").apply_at_launch(get_window())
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
	_label(column, "Choose a feature. F2 returns here; returning closes the current session. Showcase maps start paused. F5 selects 46 articulated Rapier actors or sampled references in the sandbox and showcase maps.", 18)
	_launch_status = Label.new()
	_launch_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_launch_status.text = launch_error
	_launch_status.visible = not launch_error.is_empty()
	column.add_child(_launch_status)
	_button(column, "Development workbench — blank canvas, flyer fleet, materials and solver controls", "shared_workbench")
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

func scene_for_feature(destination: String) -> String:
	if Trial.contains(destination): return "res://main.tscn"
	return str(FEATURE_SCENES.get(destination,""))


func _request_scene_change(scene: String) -> Error:
	return get_tree().change_scene_to_file(scene)


func _refuse_launch(reason: String) -> bool:
	launch_error = reason
	# A direct --workbench launch can fail before the menu was built. Keep
	# the same recovery choices available instead of leaving an empty scene.
	if _launch_status == null: _build_menu()
	_launch_status.text = reason
	_launch_status.show()
	return false


func launch(destination: String) -> bool:
	# change_scene_to_file removes this menu immediately, then adds the new
	# scene at the end of the frame. A second click must not change the accepted
	# destination or try to reach the SceneTree through a detached menu.
	if _launch_pending or not is_inside_tree(): return false
	var tree: SceneTree = get_tree()
	if tree.current_scene != self: return false
	var scene := scene_for_feature(destination)
	if scene.is_empty(): return _refuse_launch("Unknown feature; choose one of the available entries.")
	var had_feature := tree.has_meta("cybersand_feature")
	var previous_feature: Variant = tree.get_meta("cybersand_feature") if had_feature else null
	_launch_pending = true
	launch_error = ""
	tree.set_meta("cybersand_feature",destination)
	var error := _request_scene_change(scene)
	if error == OK: return true
	_launch_pending = false
	if had_feature: tree.set_meta("cybersand_feature",previous_feature)
	else: tree.remove_meta("cybersand_feature")
	return _refuse_launch("Could not open this feature (%s). The current selection is unchanged; choose an entry to retry." % error_string(error))
