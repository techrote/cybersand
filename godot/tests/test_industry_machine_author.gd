extends "res://tests/test_deckwalker_play.gd"

# -- --map=industry --pilot-by-instance --desk --lighting
# The same paused editor, Play material baseline and owner restart as the
# ordinary lab. No actor injection or pointer movement.
const Frames = preload("res://scripts/industry_machine_frames.gd")
const Plan = Frames.Plan


func _button(panel: Node, caption: String) -> Button:
	for b: Button in panel.find_children("*","Button",true,false):
		if b.text==caption: return b
	return null


func _select(panel: Control, id: int) -> void:
	for index: int in panel._plan.units.size():
		if panel._plan.units[index].id!=id: continue
		panel._picker.select(index)
		panel._picker.item_selected.emit(index)
		return
	check(false,"missing selection %d" % id)


func _set_period(panel: Control, ticks: int) -> void:
	for spin: SpinBox in panel._fields.find_children("*","SpinBox",true,false):
		if spin.get_line_edit().accessibility_name.begins_with("Ticks"):
			spin.get_line_edit().grab_focus()
			spin.get_line_edit().text = str(ticks)
			spin.apply()
			spin.get_line_edit().release_focus()
			return
	check(false,"missing period field")


func _plan() -> Dictionary:
	return bench.applied.deckwalker.industry.machines


func _state(id: int) -> Dictionary:
	for row: Dictionary in bench.actor_observation(1).equipment.machines.units:
		if row.id==id: return row
	return {}


func _painted(box: Rect2i, value: int) -> bool:
	var world: Object = controller.material._world
	for y: int in range(box.position.y,box.end.y):
		for x: int in range(box.position.x,box.end.x):
			if world.stored_material_at(x,y)!=value: return false
	return true


func _guards() -> void:
	var authored := Setup.fresh(bench.session_policy(),Vector2i(512,512))
	var plan := Plan.fresh()
	plan.units = [Plan.unit(1,"switch",Vector2i(110,100),{"existing":true})]
	plan.next_id = 2
	authored["deckwalker"] = {"industry":{"machines":plan}}
	var frame := Plan.stamp(plan.units[0])
	authored.edits = [[100,102,50,3,58],frame]
	var before := authored.duplicate(true)
	var next := authored.duplicate(true)
	next.deckwalker.industry.machines.units[0].cell = [111,100]
	var why := Frames.stage(authored,next,{},{},{})
	check(why=="" and authored==before and next.edits==authored.edits+[[108,99,5,3,0],[109,99,5,3,28]],
		"overlapping move appends ordered edits to the draft only")
	var blocked := authored.duplicate(true)
	blocked.deckwalker.industry.machines.units[0].cell = [120,100]
	blocked.edits.append([120,100,1,1,13])
	var original := blocked.duplicate(true)
	check(not Frames.stage(authored,blocked,{},{},{}).is_empty() and blocked==original,
		"blocked move neither erases the source nor overwrites the destination")
	var removed := authored.duplicate(true)
	removed.deckwalker.industry.machines.units = []
	removed.edits.append([110,100,2,13])
	var saved := removed.duplicate(true)
	check(not Frames.stage(authored,removed,{},{},{}).is_empty() and removed==saved,
		"foreign paint over a frame cannot be erased")
	check(Frames.stage(authored,removed,{},{},{1:true})=="" and removed==saved,"explicit Keep old Metal")
	var dressed := authored.duplicate(true)
	dressed.deckwalker.industry.machines.units = []
	dressed.edits.append([111,100,1,1,CyberMaterialFinish.value(72,28)])
	check(not Frames.stage(authored,dressed,{},{},{}).is_empty(),"finished paint protected")
	var full := authored.duplicate(true)
	full.deckwalker.industry.machines.units = []
	full.edits.resize(Setup.MAX_STAMPS)
	full.edits.fill(frame)
	check(not Frames.stage(authored,full,{},{},{}).is_empty() and full.edits.size()==Setup.MAX_STAMPS,
		"stamp limit refuses before appending")
	var bare := authored.duplicate(true)
	bare.edits.clear()
	var unused := bare.duplicate(true)
	unused.deckwalker.industry.machines.units.clear()
	check(not Frames.stage(bare,unused,{},{},{}).is_empty() and unused.edits.is_empty(),"no erase inferred from empty history")
	var generated := PackedByteArray()
	generated.resize(512*512)
	for x: int in range(108,113):
		for y: int in range(99,102): generated[y*512+x] = 28
	check(Frames.stage(bare,unused,{},{"cells":generated},{})=="" and unused.edits==[[108,99,5,3,0]]
		and generated[100*512+110]==28,"generated plane remains unchanged beneath an empty overlay")


func exercise() -> void:
	_guards()
	if not check(host.paused and bench.deckwalker.open_lab(),"open paused Equipment Lab"): return
	var lab: Window = bench.deckwalker.lab
	lab.tabs.current_tab = 2
	await process_frame
	await process_frame
	var panel: Control = lab.machines
	var before := _plan().duplicate(true)
	var start: Dictionary = bench.authored_start().duplicate(true)
	check(panel.value()==before and not lab._save.disabled,"loaded machine plan")
	_select(panel,1)
	_button(panel,"Remove").pressed.emit()
	check(panel.value()==before and "Unlink" in panel._notice.text,"linked source protected")
	_button(panel,"On").button_pressed = false
	check(not panel.value().units[0].enabled and _plan()==before and lab._save.disabled,"off staged on copy")
	_select(panel,20)
	var old := Plan.box(before.units[19])
	var removed := Plan.box(before.units[20])
	panel._y.value = 620
	_button(panel,"Move").pressed.emit()
	check(not lab.apply_start() and lab.visible and "solid Play" in lab._message.text
		and bench.authored_start()==start,"unsupported destination leaves the installed start untouched")
	bench.paint_editor.selection = Rect2i(1307,658,1,1)
	_button(panel,"From Paint").pressed.emit()
	_button(panel,"Move").pressed.emit()
	var moved := Plan.box(panel.value().units[19])
	if not check(moved.get_center()==Vector2i(1307,658),"move from Paint selection"): return
	_select(panel,21)
	_button(panel,"Remove").pressed.emit()
	_select(panel,2)
	_set_period(panel,1)
	_select(panel,3)
	_set_period(panel,1)
	for field: OptionButton in panel._fields.find_children("*","OptionButton",true,false):
		if field.accessibility_name=="Life":
			field.select(0)
			field.item_selected.emit(0)
	await process_frame
	var page: Control = lab.tabs.get_child(2).get_child(0)
	records.append({"machine_panel":str(panel.get_combined_minimum_size()),"page":str(page.get_combined_minimum_size()),
		"available":str(page.get_parent().size)})
	check(panel.get_combined_minimum_size().x<=870 and page.get_combined_minimum_size().x<=page.get_parent().size.x,
		"compact preinstalled recipe editor")
	_select(panel,1)
	check(not _button(panel,"On").button_pressed and panel.value().units[2].mode=="finite"
		and panel.value().units[1].period==1,"selection retains off, wear and rate")
	panel._kind.select(Plan.KINDS.find("sensor"))
	panel._x.value = 1203
	panel._y.value = 658
	_button(panel,"Add").pressed.emit()
	var staged: Dictionary = panel.value()
	check(staged.units.back().id==before.next_id and "New #" in panel._live.text,"new sensor readback")
	var previous: int = host.get_instance_id()
	if not check(lab.apply_start(),"Apply + restart / "+lab._message.text): return
	if not await replacement(previous): return
	if not check(_plan()==staged and _painted(old,0) and _painted(moved,28) and _painted(removed,0),
			"preinstalled Metal moves and clears with its definition"): return
	var label := "Industry-frame-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	var saved: Dictionary = bench.authored_start().duplicate(true)
	var error := Doc.write_named(label,saved,{},bench._material_baseline,bench.strata.document(),false)
	if not check(error=="","save machine edits / "+error): return
	var loaded := Doc.read_named(label)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Setup._path(label)))
	if not check(loaded.get("layered",false) and loaded.setup.deckwalker.industry.machines==staged
			and loaded.setup.edits==saved.edits and loaded.baseline.cells==bench._material_baseline.cells,
			"load retains frame edits, setup and baseline exactly"): return
	if not check(host.paused and bench.toggle_pause(),"play restart"): return
	if not await turns(92): return
	if not check(_state(20).damage==0 and _state(20).built and _state(21).is_empty() and _state(before.next_id).built,
			"healthy relocation, removal and fresh frame"): return
	check(not _state(1).enabled and _state(3).stock==0 and _state(3).cycles==16 and _state(3).state=="exhausted",
		"authored switch state and 16-cycle grinder allowance")
	check(bench.deckwalker.open_lab(),"opening Lab pauses automation")
	lab = bench.deckwalker.lab
	lab.tabs.current_tab = 2
	panel = lab.machines
	await process_frame
	_select(panel,3)
	check(host.paused and "exhausted" in panel._live.text and "16 cycles" in panel._live.text,
		"applied readback on reselect")
	_select(panel,1)
	_button(panel,"On").button_pressed = true
	check("start on" in panel._live.text and not _state(1).enabled and _plan()==staged,"live off versus staged on")
	tap(KEY_I)
	await process_frame
	_button(lab,"Done").pressed.emit()
	if not check(not lab.visible and bench.toggle_pause(),"discard staged change"): return
	if not await turns(5): return
	check(not _state(1).enabled and _state(3).stock==0,"no editor key leaks or wear reset")
	tap(KEY_I)
	if not await turns(6): return
	check(_state(1).enabled and _state(3).cycles==16 and _plan()==staged,"fresh play input toggles only live state")
	records.append({"moved":str(moved),"frames":_plan().units.size(),"grinder":_state(3).cycles})
