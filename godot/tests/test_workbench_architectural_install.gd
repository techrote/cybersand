extends "res://tests/test_workbench_gen_authoring.gd"

## A new Architectural proposal is not a reload of the named map underneath.
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const Store = preload("res://scripts/workbench_generated_map.gd")
const SIZE := Vector2i(2048,2048)


func exercise() -> bool:
	ui.display.start()
	if not ui.workspace_layout.apply_preset("Studio"): return false
	# Keep the ordinary Workbench owner so the previous named start and its
	# presentation are both present when the replacement is acknowledged.
	if not check(Maps._install(ui,"tower-xl","","",false),"Open Tower XL"): return false
	if not await until(func() -> bool: return installed() and not ui.presenting and ui._name.text=="tower-xl","Tower XL on canvas"): return false
	var previous: String = ui._name.text
	var original := Setup._path(previous)
	if not check(not FileAccess.file_exists(original),"Use a disposable profile for this Save test"): return false
	if not check(ui.save_setup(),"Save the prior named start · "+ui.message): return false
	var before := FileAccess.get_sha256(original)
	var ok := await propose(previous,before)
	var unchanged := FileAccess.get_sha256(original)==before and before.length()==64
	if unchanged: DirAccess.remove_absolute(ProjectSettings.globalize_path(original))
	return check(unchanged,"Prior named start remains byte-identical") and ok


func propose(previous: String, before: String) -> bool:
	var dialog: ConfirmationDialog = ui._generated_dialog
	dialog.open_new()
	dialog._architecture_button.pressed.emit()
	var form: ConfirmationDialog = dialog._architecture
	form._extent.select(form._extent.get_item_index(SIZE.x))
	form._extent.item_selected.emit(form._extent.selected)
	form._seed.value = 161803
	if not check(form.visible and form._zone_scale.get_selected_id()>=128,"2048² form ready"): return false
	form.confirmed.emit()
	form.hide()
	if not await until(func() -> bool: return dialog._phase=="ready" or dialog._status.text.begins_with("Refused"),"Architectural preview"): return false
	if not check(dialog._phase=="ready" and dialog._ready_packet.extent==SIZE,dialog._status.text): return false
	var sha: String = dialog._ready_packet.sha256
	if not check(ui._name.text==previous and FileAccess.get_sha256(Setup._path(previous))==before,"Preview preserves Tower XL"): return false
	await capture("01-verified",dialog)
	dialog.confirmed.emit()
	dialog.hide()
	if not await until(func() -> bool: return installed() and ui._generated_active.get("sha256","")==sha,"Acknowledged proposal"): return false
	for i: int in 8: await process_frame
	var label: String = ui._name.text
	print("ARCHITECTURE_INSTALL ",JSON.stringify({"label":label,"message":ui.message,"origin":host.camera_origin,
		"view":host.current_view_size,"camera":ui._applied_camera_mode,"pixels":host.view_cell_pixels,"sha256":sha}))
	await capture("02-installed")
	if not check(label!=previous and "161803" in label and ui.message.begins_with(label) and previous not in ui.message,"Fresh name and status"): return false
	if not check(host.camera_origin==Vector2.ZERO and host.current_view_size==SIZE and ui._applied_camera_mode==2,"Overview frames the complete proposal"): return false
	var target := Setup._path(label)
	if not check(not target.is_empty() and not FileAccess.file_exists(target),"Proposed Save name is available"): return false
	ui._name.text = previous
	if not check(not ui.save_setup() and "already exists" in ui.message and FileAccess.get_sha256(Setup._path(previous))==before,"Refuse overwrite of prior start"): return false
	ui._name.text = label
	saved = target
	if not check(ui.save_setup(),"Save the generated start · "+ui.message): return false
	var result := Store.read_named(label)
	if not check(result.get("generated",false) and result.generation.sha256==sha and int(result.generation.recipe.seed)==161803,"Saved 2048² source matches visible proposal"): return false
	if not check(ui.save_setup(),"The new start can keep saving under its own name"): return false
	var generation: int = ui.paint_editor._current().generation
	if not check(ui.load_setup() and dialog.visible,"Open the generated file for verification"): return false
	if not await until(func() -> bool: return dialog._phase=="ready" or dialog._status.text.begins_with("Refused"),"Reopen preview"): return false
	if not check(dialog._ready_packet.get("sha256","")==sha,"Saved recipe reproduces the installed map"): return false
	dialog.confirmed.emit()
	dialog.hide()
	if not await until(func() -> bool: return installed() and ui.paint_editor._current().generation!=generation,"Reinstall verified save"): return false
	for i: int in 8: await process_frame
	if not check(ui._name.text==label,"Reopening retains the generated document's name"): return false
	if not check(ui.message.begins_with("Loaded authored start · "+label),"Reopened status · "+ui.message): return false
	if not check(ui.save_setup(),"Save after reopen · "+ui.message): return false
	ui._name.text = previous
	var variant: String = ui._unused_generated_name("architecture",161803)
	return check(variant!=label and not FileAccess.file_exists(Setup._path(variant)),"A second proposal with this seed gets an unused name")
