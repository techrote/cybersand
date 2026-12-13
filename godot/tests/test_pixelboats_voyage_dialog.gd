extends "res://tests/test_pixelboats_voyage.gd"

# The portable launcher deletes its runnable project after exit. Exercise the
# actual Main/Workbench dialogs so an implicit res:// save cannot be lost.
var dialog_receipt: Dictionary = {}
var chosen_directory := ""
var chosen_file := ""

func directory_key(value: String) -> String:
	var result := value.replace("\\","/").simplify_path().trim_suffix("/")
	return result.to_lower() if OS.get_name()=="Windows" else result

func inspect_dialog(saving: bool,expected: String,label: String) -> bool:
	var persistence: RefCounted = ui.pixelboats.persistence
	if saving: persistence.choose_save()
	else: persistence.choose_open()
	await process_frame
	var picker: FileDialog = persistence.dialog
	if not check(is_instance_valid(picker) and picker.visible,label+" opens the actual file chooser"): return false
	var selected := ProjectSettings.globalize_path(picker.current_dir)
	check(directory_key(selected)==directory_key(expected),label+" uses the expected persistent or user-selected directory")
	check(DirAccess.dir_exists_absolute(selected),label+" directory exists")
	check(picker.file_mode==(FileDialog.FILE_MODE_SAVE_FILE if saving else FileDialog.FILE_MODE_OPEN_FILE),label+" retains the requested operation")
	check(picker.access==FileDialog.ACCESS_FILESYSTEM,label+" retains ordinary filesystem selection")
	check(picker.filters==PackedStringArray(["*.cyboat ; Pixelboats live voyage"]),label+" retains the voyage filter")
	dialog_receipt.dialogs.append({"label":label,"saving":saving,"directory":selected,"current_path":picker.current_path})
	return true

func run() -> void:
	dialog_receipt.dialogs = []
	if not await make_host():
		await finish()
		return
	var project := ProjectSettings.globalize_path("res://")
	var documents := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	var expected := documents if not documents.is_empty() and DirAccess.dir_exists_absolute(documents) else OS.get_user_data_dir()
	var legacy := FileDialog.new()
	legacy.access = FileDialog.ACCESS_FILESYSTEM
	dialog_receipt = {"project":project,"documents":documents,"user_data":OS.get_user_data_dir(),
		"legacy_unconfigured_directory":ProjectSettings.globalize_path(legacy.current_dir),
		"initial_directory":expected,"uses_documents":not documents.is_empty() and expected==documents,"dialogs":[]}
	legacy.free()
	var owner_id: int = host.physical_actor_session.get_instance_id()
	if not await inspect_dialog(true,expected,"fresh Save voyage"):
		await finish()
		return
	check(not directory_key(expected).begins_with(directory_key(project)+"/") and directory_key(expected)!=directory_key(project),"implicit save location is outside the disposable application project")
	check(ui.pixelboats.persistence.dialog.current_file=="pixelboats-voyage.cyboat","default voyage filename is retained")
	ui.pixelboats.persistence.dialog.hide()
	if not await inspect_dialog(false,expected,"fresh Open voyage"):
		await finish()
		return
	check(host.physical_actor_session.get_instance_id()==owner_id and host.paused,"opening file dialogs preserves the paused physical owner")
	chosen_directory = OS.get_user_data_dir().path_join("pixelboats/dialog-"+process_nonce)
	if not check(DirAccess.make_dir_recursive_absolute(chosen_directory)==OK,"create an isolated persistent user-choice folder"):
		await finish()
		return
	# Navigation in the real chooser survives cancel/reopening. The selected
	# folder and filename reach save/open unchanged.
	ui.pixelboats.persistence.dialog.current_dir = chosen_directory
	ui.pixelboats.persistence.dialog.hide()
	if not await inspect_dialog(true,chosen_directory,"Save after user navigation"):
		await finish()
		return
	chosen_file = chosen_directory.path_join("my retained voyage.cyboat")
	var persistence: RefCounted = ui.pixelboats.persistence
	persistence.dialog.current_file = chosen_file.get_file()
	check(directory_key(persistence.dialog.current_path)==directory_key(chosen_file),"selected custom filename remains unchanged")
	persistence.dialog.file_selected.emit(chosen_file)
	persistence.dialog.hide()
	if not await until(func() -> bool: return persistence.last_report.get("status","") in ["saved","failed"],"ordinary dialog save completes"):
		await finish()
		return
	if not check(persistence.last_report.get("status")=="saved" and persistence.last_report.get("path")==chosen_file,"ordinary selected path reaches actual voyage save unchanged"):
		await finish()
		return
	check(FileAccess.file_exists(chosen_file),"chosen persistent voyage exists")
	var packet := read_voyage(chosen_file)
	var saved_hash := FileAccess.get_sha256(chosen_file)
	dialog_receipt.selected_file = chosen_file
	dialog_receipt.saved_sha256 = saved_hash
	dialog_receipt.saved_native_tick = packet.get("capsule",{}).get("completed_tick",-1)
	await release_host()
	check(FileAccess.file_exists(chosen_file) and FileAccess.get_sha256(chosen_file)==saved_hash,"saved voyage survives ordinary application-owner teardown")
	if not await make_host():
		await finish()
		return
	if not await inspect_dialog(false,expected,"Open in a new application owner"):
		await finish()
		return
	persistence = ui.pixelboats.persistence
	persistence.dialog.current_path = chosen_file
	persistence.dialog.file_selected.emit(chosen_file)
	persistence.dialog.hide()
	if not await until(func() -> bool: return persistence.last_report.get("status","") in ["restored","failed"],"ordinary dialog reopen completes"):
		await finish()
		return
	check(persistence.last_report.get("status")=="restored","ordinary Open restores the selected persistent voyage")
	check(host.paused and host.physical_actor_session.bodies().size()==5,"reopened real vessel retains its complete paused roster")
	check(FileAccess.get_sha256(chosen_file)==saved_hash,"opening leaves selected voyage bytes unchanged")
	dialog_receipt.restored = persistence.last_report.get("status")=="restored"
	await finish()

func finish() -> void:
	await release_host()
	if failures.is_empty() and not chosen_file.is_empty():
		check(DirAccess.remove_absolute(chosen_file)==OK,"remove only the fixture's own voyage")
		check(DirAccess.remove_absolute(chosen_directory)==OK,"remove only the fixture's own empty directory")
	print("PIXELBOATS_VOYAGE_DIALOG_RESULT ",JSON.stringify({"suite":"pixelboats_voyage_dialog",
		"checks":checks,"passed":failures.is_empty(),"failures":failures,"completed":bool(dialog_receipt.get("restored",false)),
		"source_revision":source_revision,"native_sha256":native_sha256,"platform":OS.get_name(),
		"headless":DisplayServer.get_name()=="headless","fresh_process":false,"dialog":dialog_receipt}))
	print("PIXELBOATS_VOYAGE_DIALOG: %d checks, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
