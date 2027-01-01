extends SceneTree

class MenuHost extends "res://scripts/feature_launcher.gd":
	var opened := ""
	var column := VBoxContainer.new()
	func _ready() -> void:
		add_child(column)
		_build_browser_menu(column)
	func launch(destination: String) -> bool:
		opened = destination
		return true

var failures := 0
var checks := 0


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var menu := MenuHost.new()
	root.add_child(menu)
	var choice: OptionButton = menu._map_choice
	var workers: OptionButton = menu.find_child("BrowserWorkers",true,false)
	var presentation: OptionButton = menu.find_child("BrowserPresentationRoute",true,false)
	var artwork: Control = menu.find_child("MapIllustration",true,false)
	expect(is_instance_valid(workers) and workers.item_count>1,"Visible worker request selector")
	expect(is_instance_valid(presentation) and presentation.item_count==4,"Four presentation choices")
	for index: int in 4:
		var name: String = ["Balanced", "Desktop ANGLE", "Reference", "Fast"][index]
		expect(presentation.get_item_text(index).begins_with(name),"Presentation choice " + name)
	expect(is_instance_valid(choice) and choice.item_count>0,"Maps selectable")
	for width: int in [1184,900,680,1184]:
		menu.column.size = Vector2(width,10)
		for frame in 6: await process_frame
		expect(menu.column.size.x<=width,"Menu width %d" % width)
		expect(artwork.size.y>=120 and artwork.size.x>=300,"Illustration at %d" % width)
		expect(not artwork.get_global_rect().intersects(choice.get_global_rect()),"Split layout at %d" % width)
		expect(not workers.get_global_rect().intersects(presentation.get_global_rect()),"Distinct preferences at %d" % width)
		if width>=900: expect(menu.column.get_combined_minimum_size().y<=730,"Core controls above fold at %d" % width)
	var index := -1
	for row in choice.item_count:
		if choice.get_item_metadata(row)=="deckwalker": index = row
	expect(index>=0,"Annex is discoverable")
	choice.select(index)
	choice.item_selected.emit(index)
	menu._launch_buttons[0].pressed.emit()
	expect(menu.opened=="map:deckwalker","Open the selected authored start")
	menu.queue_free()
	await process_frame
	print("WEB START MENU ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
