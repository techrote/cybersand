extends "res://tools/qualify_workbench_strata.gd"

## Growth in mid-air stays, falls, or clings to whatever a chosen Strata layer has
## drawn behind it, in the mounted Workbench: chosen, painted, turned off, saved
## and opened again.
const PLANT := 11
const WALL := 58


func patch(x: int, y: int, w: int, h: int, material: int) -> PackedInt32Array:
	var cells := PackedInt32Array()
	for j: int in range(y,y+h): for i: int in range(x,x+w): cells.append_array(PackedInt32Array([i,j,material]))
	return cells


func start_document() -> Dictionary:
	var doc: Dictionary = wb.applied.duplicate(true)
	doc.actors = []
	doc.edits = [[0,400,512,8,WALL],[100,100,12,5,PLANT],[300,100,12,5,PLANT],[200,395,12,5,PLANT]]
	return doc


# Plant cells within a box, in the World as it is.
func grown(box: Rect2i) -> int:
	var bytes := await play_bytes()
	var count := 0
	if bytes.is_empty(): return -1
	for y: int in range(box.position.y,box.end.y): for x: int in range(box.position.x,box.end.x): count += int(bytes.decode_u16((y*512+x)*2) == PLANT)
	return count


func turns(count: int) -> void:
	for _turn: int in count:
		var before: int = host.latest_snapshot.tick_index
		if not check(wb.step_once(),"one ordinary turn admitted: "+str(wb.message)): return
		if not await until(func() -> bool: return host.latest_snapshot.tick_index > before and idle(),"one ordinary turn"): return


func open(rule: String) -> bool:
	if not check(wb.apply(start_document(),false),"start installs: "+str(wb.message)): return false
	if not await until(idle,"start installed"): return false
	if not check(strata.set_presentation({"enabled":true,"active":"background","growth":rule}),"rule chosen: "+strata.status_text()): return false
	return check(strata.edit_cells("background",patch(90,80,40,60,100)),"background drawn behind the left patch: "+strata.status_text())


func run() -> void:
	root.size = Vector2i(1280,800)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	wb = host.shared_workbench
	for control: SpinBox in wb._extent: control.value = 512
	if not await until(idle,"ordinary Workbench startup",60000): finish(); return
	strata = wb.ensure_strata()
	var left := Rect2i(94,94,24,20)
	var right := Rect2i(294,94,24,20)
	var floor_patch := Rect2i(194,388,24,12)
	for rule: String in ["","falls","background"]:
		if not await open(rule): break
		await turns(32)
		var here := [await grown(left),await grown(right),await grown(floor_patch)]
		print("GROWTH ",rule if rule != "" else "stays"," ",here)
		check((here[0] > 40) == (rule != "falls"),"%s: the patch in front of the layer" % rule)
		check((here[1] > 40) == (rule == ""),"%s: the patch with nothing behind it" % rule)
		check(here[2] > 40,"%s: the patch on the floor stands" % rule)
	# Taken off the layer, the patch in front of it has nothing left to hold.
	check(strata.edit_cells("background",patch(90,80,40,60,0)),"background rubbed out: "+strata.status_text())
	await turns(32)
	check(await grown(left) == 0,"growth lets go once the layer behind it is gone")
	# Chosen again and saved, the rule comes back with the map.
	check(strata.set_growth("scripted"),"another layer can hold it")
	wb._name.text = "growth-rule"
	check(wb.save_setup(),"map saves: "+str(wb.message))
	check(strata.set_growth(""),"the rule can be put away")
	check(not strata.document().presentation.has("growth"),"a map without the rule is written as before")
	if check(wb.load_setup(),"map opens: "+str(wb.message)):
		await until(func() -> bool: return idle() and strata.has_document() and strata.document().presentation.get("growth","") == "scripted","the rule is back with the map")
	var bad: Dictionary = strata.document()
	bad.presentation.growth = "play"
	check(not Document.validate(bad).is_empty(),"an unknown rule is refused")
	finish()
