extends "res://tests/test_cumulative_mechanical_workbench.gd"

# -- --map=cableworks --cable-desk --desk --pilot-by-instance
# Exercise the actual Workbench modal and bank values via widget signals.
# Use a unique temporary catalogue. Never edit the user's named presets.
const Library = preload("res://scripts/cableworks_presets.gd")
const Settings = preload("res://scripts/cableworks_settings.gd")
var strip: Control
var panel: Window
var path := ""

func run() -> void:
	root.size = Vector2i(1280,720)
	set_meta("cybersand_feature","shared_workbench")
	change_scene_to_file("res://main.tscn")
	if not await until(func() -> bool: return current_scene != null and current_scene.get("shared_workbench") != null,"open Workbench"):
		finish()
		return
	host = current_scene
	bench = host.shared_workbench
	if await until(func() -> bool: return bench.breakable.awake and not bench.busy(),"district owner",120000):
		strip = bench.cableworks
		path = "user://cw-test-%d-%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
		if not FileAccess.file_exists(path) and check(strip.open_tuning(),"Open lab"):
			panel = strip.panel
			panel.library.path = path
			panel.library.refresh(strip)
			await exercise()
			if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	finish()

func choose(label: String) -> void:
	for i in panel._choices.item_count:
		if panel._choices.get_item_text(i) == label:
			panel._choices.select(i)
			panel._choices.item_selected.emit(i)
			return
	check(false,"Offer preset "+label)

func check_presets() -> void:
	for profile: String in Settings.IDS:
		for preset: String in Settings.lab_presets(profile):
			check(Settings.valid(Settings.preset(profile,preset)),profile+" bounds for "+preset)
	panel._select(0)
	var before: Dictionary = panel._values(strip.tuning)
	choose("Tight turns")
	check(panel._values(strip.tuning) == before and panel._load_button.text == "Load → A","Preview leaves A unchanged")
	panel.fields.reach.value = 67
	panel._name.text = "Tight turns"
	panel._save()
	panel.library.refresh(strip)
	panel._select(0)
	choose("• Tight turns")
	panel._load_choice()
	check(strip.tuning.cw_pure.reach == 76 and strip.tuning.cw_pure.rehook == 0,"Built-in short transfers")
	choose("Tight turns")
	panel._load_choice()
	check(strip.tuning.cw_pure.reach == 67,"A saved name overlapping a newer built-in still loads")
	for index in [2,3,4]:
		panel._select(index)
		var profile: String = Settings.IDS[index]
		var preset := "Roll" if index == 4 else "Steady lift"
		choose(preset)
		panel._load_choice()
		check(strip.tuning[profile] == Settings.preset(profile,preset) and strip.tuning[profile] != Settings.settings(profile),
			profile+" loads "+preset)

func exercise() -> void:
	await process_frame
	check(bench.modal_input_blocked(),"Modal input isolation")
	check(panel.fields.size() == Settings.BOUNDS.size(),"Bounded control for every motor parameter")
	check_presets()
	panel._select(1)
	choose("Blended")
	panel._load_choice()
	panel._boost.pressed.emit()
	check(strip.tuning.cw_sidejet.pump > 0 and strip.tuning.cw_sidejet.jet == 75,"Blended pump with independent jet strength")
	panel.fields.assist.value = 8
	panel.fields.reach.value = 132
	var original: Dictionary = strip.tuning.cw_sidejet.duplicate()
	panel._fork()
	panel._activate(true)
	check(strip.bank_b and strip.tuning.cw_sidejet == original and strip.tuning.cw_pure == Settings.preset("cw_pure","Physical"),"Fork only one ride")
	panel.fields.reach.value = 82
	check(strip.alternate.cw_sidejet.reach == 132,"Banks independent")
	panel._revert()
	check(strip.tuning.cw_sidejet == Settings.preset("cw_sidejet","Physical"),"Revert pre-fork values")
	panel._activate(false)
	await process_frame
	await capture("lab-sidejet",panel)
	panel._tabs.current_tab = 1
	panel.keys[KEY_SPACE].pressed.emit()
	var event := InputEventKey.new()
	event.keycode = KEY_I
	event.pressed = true
	panel.window_input.emit(event)
	panel._latch.button_pressed = true
	panel._quick.button_pressed = false
	check(strip.bindings.get(KEY_SPACE) == KEY_I and not strip.quick and strip.latch,"Edited pilot actions")
	check("Tap I to latch." in panel._release_hint.text,"Latch help follows the cast binding")
	panel._name.text = "High wire"
	panel._save()
	if not check(FileAccess.file_exists(path),"Save named handling · " + panel._hint.text): return
	var old := FileAccess.get_file_as_string(path)
	panel.fields.assist.value = 0
	panel._save()
	check(FileAccess.get_file_as_string(path) == old,"Overwrite requires a second press")
	panel._default_keys()
	panel._latch.button_pressed = false
	panel.hide()
	strip.open_tuning()
	panel._select(1)
	choose("High wire")
	panel._load_choice()
	check(strip.tuning.cw_sidejet == original and strip.bindings.is_empty() and not strip.latch,"Reload without changing pilot keys")
	panel._with_keys.button_pressed = true
	panel._load_choice()
	check(strip.bindings.get(KEY_SPACE) == KEY_I and strip.latch and not strip.quick,"Opt into key snapshot")
	panel._tabs.current_tab = 1
	await process_frame
	await capture("lab-keys",panel)
	panel._name.text = "Crosswind"
	panel._rename_choice()
	check(panel._saved().has("Crosswind") and not panel._saved().has("High wire"),"Rename in place")
	panel.fields.assist.value = 0
	panel._revert()
	check(strip.tuning.cw_sidejet.assist == 8,"Revert to last load")
	var refused: Dictionary = panel._saved().duplicate(true)
	refused.Crosswind.input.codes[str(KEY_SPACE)] = KEY_P
	check(not panel.library.write(strip,"cw_sidejet",refused).is_empty(),"No reserved editor keys on disk")
	refused = panel._saved().duplicate(true)
	refused.Crosswind.tune.reel = 12345
	check(not panel.library.write(strip,"cw_sidejet",refused).is_empty(),"No unbounded preset values on disk")
	panel._delete_choice()
	check(panel._saved().has("Crosswind"),"Delete requires a second press")
	panel._delete_choice()
	check(panel._saved().is_empty() and strip.tuning.cw_sidejet == original,"Delete retains physical settings")
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string("[]")
	file.close()
	panel.library.refresh(strip)
	check(not panel.library.error.is_empty() and not panel.library.write(strip,"cw_pure",{}).is_empty() and FileAccess.get_file_as_string(path) == "[]","Corrupt library retained")
	panel._tabs.current_tab = 0
	panel._select(4)
	choose("Catch assist")
	panel._load_choice()
	check(panel.fields.leap.visible and not panel.fields.jet.visible and strip.tuning.cw_trihex.assist == 6,"Tripod controls and catch assist")
	# The dummy display reports no usable desktop, so popup_centered_clamped
	# opens at the scrollable minimum. Exercise the normal desktop size here.
	if DisplayServer.get_name() == "headless":
		panel.size = panel.get_node("WorkbenchLabWindowPolicy").preferred_physical
	await process_frame
	await process_frame
	print("CW_LAB ",panel.size," last field ",panel.fields.grab.get_global_rect()," population ",panel.fields.size())
	check(Rect2(Vector2.ZERO,Vector2(panel.size)).encloses(panel.fields.grab.get_global_rect()),"Tripod layout")
	await capture("lab-trihex",panel)
	panel.hide()
	await process_frame
	var old_host := host.get_instance_id()
	if not check(bench.breakable.again(),"Again after tuning"): return
	if not await until(func() -> bool:
		return is_instance_valid(current_scene) and current_scene.get_instance_id() != old_host \
			and current_scene.get("shared_workbench") != null and current_scene.shared_workbench.breakable.awake \
			and not current_scene.shared_workbench.busy(),"Rebuilt owner",120000): return
	host = current_scene
	bench = host.shared_workbench
	strip = bench.cableworks
	check(strip.tuning.get("cw_sidejet") == original and strip.alternate.get("cw_sidejet") == Settings.preset("cw_sidejet","Physical"),"Live banks survive Again")
	check(strip.bindings.get(KEY_SPACE) == KEY_I and strip.latch and not strip.quick,"Key preferences survive Again")
	check(not host.physical_actor_session._rigs[0].rope_attached,"No physical state in preferences")
