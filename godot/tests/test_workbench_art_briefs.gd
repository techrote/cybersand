extends SceneTree
## Profile-only brief controls with no dispatcher connection.
var failures := []
var checks := 0


class Selection:
	extends Control
	var plane := "play"
	func target_plane() -> String: return plane


class Sheet:
	extends "res://scripts/workbench_art_batch_window.gd"
	func _check() -> bool: return true


func check(ok: bool, name: String) -> void:
	checks += 1
	if not ok: failures.append(name)


func _initialize() -> void:
	drive.call_deferred()


func drive() -> void:
	var sheet := Sheet.new()
	var selection := Selection.new()
	root.add_child(selection)
	root.add_child(sheet)
	sheet.area = Rect2i(12,10,60,50)
	sheet.frozen = [[12,10,2,2]]
	sheet.source = {"parent":"private material input"}
	sheet.mount(selection)
	sheet.engine_choice.select(3)
	sheet._engine(3)
	var tools: RefCounted = sheet.inbox
	tools.mount_point.reset([[5,6]])
	tools.mount_point.vary = "Only vent shape"
	tools.retry_of = "unrelated-job"
	tools.series = "source"
	var previous: String = tools.batch.text
	var briefs: RefCounted = tools.briefs
	check(briefs.menu.visible and sheet.model_row.get_combined_minimum_size().x<742,"Fits compact window")
	briefs.path = "user://parts-test-%d-%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
	sheet.role.select(3)
	sheet.palette.select(2)
	sheet.seed_picker.value = 68
	sheet.clear_rows.value = 3
	sheet.reverse.button_pressed = true
	tools.edge.select(2)
	tools.count.value = 5
	tools.role_name.text = "Winder"
	tools.part_names.text = "shell, spool"
	var direction := "Heavy steel bracket.\nSpool faces left."
	briefs._populate()
	briefs._choose(1)
	briefs.title.text = "Roof winder"
	briefs.words.text = direction
	briefs.editor.get_ok_button().pressed.emit()
	check(FileAccess.file_exists(briefs.path) and sheet.direction.text==direction,"Multiline save")
	var stored := FileAccess.get_file_as_string(briefs.path)
	check(not "private material" in stored and not "unrelated-job" in stored and not "frozen" in stored,"No parent, lock or job")
	briefs.templates.clear()
	briefs._populate()
	var index: int = briefs.menu.get_popup().item_count-1
	check(index==3 and not briefs.menu.get_popup().is_item_disabled(index),"Named profile entry")
	tools.mount_point.reset()
	tools.role_name.text = ""
	tools.part_names.text = ""
	tools.count.value = 1
	sheet.direction.text = ""
	sheet.engine_choice.select(2)
	sheet._engine(2)
	sheet.area.position += Vector2i(20,2)
	briefs._choose(index)
	briefs.editor.get_ok_button().pressed.emit()
	check(sheet.direction.text==direction and tools.role_name.text=="Winder" and tools.part_names.text=="shell, spool","Recalled custom parts")
	check(int(tools.count.value)==5 and sheet.engine_choice.selected==3 and tools.mount_point.vary=="Only vent shape","Recalled queue controls")
	check(tools.mount_point.sockets.size()==1 and tools.batch.text!=previous and tools.series.is_empty() and tools.retry_of.is_empty(),"Fresh identity and matching pins")
	sheet.frozen = [[37,18,1,1]]
	briefs._choose(index)
	briefs.editor.get_ok_button().pressed.emit()
	check(tools.mount_point.sockets.is_empty(),"Current lock wins")
	sheet.frozen.clear()
	selection.plane = "scripted"
	briefs._choose(index)
	briefs.editor.get_ok_button().pressed.emit()
	check(tools.mount_point.sockets.is_empty(),"Plane change drops custom pins")
	selection.plane = "play"
	sheet.area.size.x += 1
	briefs._choose(index)
	briefs.editor.get_ok_button().pressed.emit()
	check(tools.mount_point.sockets.is_empty(),"New footprint drops custom pins")
	briefs._choose(0)
	briefs.words.text = direction+"\nOne small beacon."
	briefs.editor.get_ok_button().pressed.emit()
	check(sheet.direction.text==direction+"\nOne small beacon." and briefs.templates["Roof winder"].direction==direction,"Edit without overwriting template")
	print("WORKBENCH_ART_BRIEFS ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
