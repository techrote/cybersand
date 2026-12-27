extends "res://tests/test_workbench_gen_authoring.gd"

# Start with a blank Workbench. Only use the recipes the dialog itself found.
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")

func exercise() -> bool:
	root.size = Vector2i(1440,900)
	current_scene = host
	var dialog: ConfirmationDialog = ui._generated_dialog
	dialog.open_new()
	var picker: OptionButton = dialog._profile
	if not check(picker.item_count >= 2 and picker.get_item_text(picker.selected) == "gen007-deepworks","Deepworks in Generate"): return false
	for i: int in picker.item_count:
		var path: String = picker.get_item_metadata(i)
		if not OS.has_feature("editor") and not check(path.begins_with("res://authoring/worldgen/"), "Packaged recipe"): return false
		if not check(JSON.parse_string(FileAccess.get_file_as_string(path)) is Dictionary,"Readable "+path): return false
	dialog._extent.select(0)
	dialog._preview_button.pressed.emit()
	if not await until(func() -> bool: return dialog._phase == "ready" or dialog._status.text.begins_with("Refused"),"Preview generated"): return false
	if not check(dialog._phase == "ready",dialog._status.text): return false
	var packet: Dictionary = dialog._ready_packet.duplicate(true)
	if not check(packet.cells.size() == 512*512 and not packet.receipt_hashes.is_empty(),"Deepworks native receipts"): return false
	await capture("01-deepworks",dialog)
	dialog.confirmed.emit()
	dialog.hide()
	if not await until(func() -> bool: return installed() and not ui._generated_active.is_empty(),"Install generated Play"): return false
	if not check(host.tower_context.liquid_construction_receipt.generated_source_sha256 == packet.sha256,"Generated Play matches preview"): return false
	await capture("02-installed")
	if not check(Maps._install(ui,"tidemill",""),"Open mill"): return false
	if not await until(func() -> bool: return installed() and ui._name.text == "tidemill" and ui.breakable.awake,"Mill starts Breakable"): return false
	await capture("03-mill")
	if not check(Maps.open(ui,"assay"),"Offer Assay Hall"): return false
	var modes := ui.find_child("StartingPhysics",true,false) as OptionButton
	if not check(modes != null and modes.get_selected_id() == 0 and modes.get_item_text(1).contains("keep current"),"Reactions by default, explicit carry"): return false
	var prompt := modes.get_window() as ConfirmationDialog
	await capture("04-modes",prompt)
	prompt.confirmed.emit()
	prompt.hide()
	var old: int = host.get_instance_id()
	if not await until(func() -> bool: return is_instance_valid(current_scene) and current_scene.get_instance_id() != old and current_scene.get("shared_workbench") != null, "Retire the mechanical world"): return false
	host = current_scene
	ui = host.shared_workbench
	if not await until(func() -> bool: return installed() and ui._name.text == "assay" and not ui.presenting,"Named Assay Hall"): return false
	if not check(not ui.breakable.wanted and not host.workbench_mechanical_active() and host.paused, "Supports fixed at start"): return false
	ui.toggle_pause()
	if not await until(func() -> bool: return native_tick() > 48,"Run reactions"): return false
	ui.toggle_pause()
	if not check(not ui.breakable.awake and not host.workbench_mechanical_active(),"Acid runs without global collapse"): return false
	await capture("05-reactions")
	if not check(ui.breakable.want(true),"Explicit structural mode"): return false
	return await until(func() -> bool: return ui.breakable.awake,"Breakable still available")

