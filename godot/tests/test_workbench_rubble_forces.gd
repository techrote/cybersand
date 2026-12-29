extends "res://tests/test_workbench_session_lifetime.gd"

# Machines against loose pieces, in the one shared space, with the drivers of the
# Collapse Theatre's crew. Every case is played with and without its other half:
# a machine that pushes must move the wreck and be held back by it, and wreck that
# falls on a machine must shove it and be turned aside by it.
#   -- --case=NAME   (default: all)
const Crew = preload("res://scripts/workbench_collapse_crew.gd")
const HARD := 31
const GROUND := 400
const ALWAYS := 99999
const HOT_SCOUT := {"model":"pixeltank_scout_virtual","kind":"tracks","tune":"hot","at":[180,GROUND],"stands":true}
const HEAVY_WISP := {"model":"pxf_wisp","kind":"lander","heavier":40,"stronger":60,"at":[180,372]}
const CASES := {
	# Drives a loose slab along the ground.
	"shove":{"member":HOT_SCOUT,"do":{"way":[1,0]},"slabs":[[300,376,10,18]],"turns":150,"wreck":"x"},
	# Sustained thrust against a slab standing on its end.
	"thrust":{"member":HEAVY_WISP,"do":{"to":[900,366],"force":460},"slabs":[[320,284,12,110]],"turns":190,"wreck":"any"},
	# Sustained torque under a slab that lies on it.
	"torque":{"member":{"model":"gyrocrate","kind":"flywheel","tune":"hot","at":[320,GROUND],"stands":true},"do":{"way":[1,0]},"slabs":[[290,340,60,10]],"turns":170,"from":70,"wreck":"any"},
	# Hit while it holds its post, by something many times its weight.
	"struck":{"member":{"model":"surveyor","kind":"hover","at":[330,250]},"do":{"to":[330,250]},"slabs":[[320,170,16,6]],"turns":110,"wreck":"any","hit":true},
	# Digs itself out from under a heap.
	"buried":{"member":HOT_SCOUT,"do":{"way":[1,0]},"grains":[[150,250,110,70,2]],"slabs":[[640,60,20,10]],"turns":240,"from":110,"wreck":"grains"}}
var ctl: Node
var crew: RefCounted

func document(row: Dictionary, manned: bool, wreck: bool) -> Dictionary:
	var doc: Dictionary = Setup.fresh(PackedInt32Array(ui.applied.liquid_policy),Vector2i(768,512))
	for e: Array in [[0,GROUND,768,60,1],[0,0,4,460,1],[764,0,4,460,1]]: doc.edits.append(e.duplicate())
	if wreck:
		for at: Array in row.slabs: doc.edits.append(at+[HARD])
		for heap: Array in row.get("grains",[]): doc.edits.append(heap.duplicate())
	else: doc.edits.append([640,60,20,10,HARD]) # Structures needs something loose. This falls far away.
	# Without its machine the same place holds one that nobody drives, well clear.
	var member: Dictionary = row.member.duplicate(true)
	if not manned: member.at = [60,GROUND if member.get("stands",false) else 330]
	member["program"] = [{"from":int(row.get("from",0)),"until":ALWAYS,"do":"push"}.merged(row.do)] if manned else []
	if not member.kind in ["tracks","flywheel"] and not manned: member.program = [{"from":0,"until":ALWAYS,"do":"stay","to":member.at}]
	Crew.enlist(doc,[member])
	doc.selected = 1
	crew = Crew.new()
	crew.muster([member])
	return doc

func rows() -> Array:
	return ctl.material._frame.get("shards",[]).filter(func(s: Dictionary) -> bool: return s.get("has_body",false))

# The heap as it lies.
func heap() -> PackedByteArray:
	var world: Object = ctl.material._world
	var cells := PackedByteArray()
	for y: int in range(280,GROUND): for x: int in range(100,400): cells.append(1 if int(world.stored_material_at(x,y)) == 2 else 0)
	return cells

static func differ(a: PackedByteArray, b: PackedByteArray) -> int:
	var count := 0
	for at: int in a.size(): count += int(a[at] != b[at])
	return count

func play(row: Dictionary, label: String) -> Dictionary:
	host.open_workbench_mechanics()
	ctl = host.workbench_mechanics
	ctl._panel.hide()
	ctl._mixed.button_pressed = true
	var opened: Dictionary = ctl.enable()
	if opened.get("pending",false) and not await until(func() -> bool: return not ctl._enable_pending,"enable "+label): return {}
	if not check(ctl.active(),"Structures on / "+label+" / "+str(ui.message)): return {}
	var track: Array = []
	var each := func() -> void:
		var tick: int = ctl.completed_intervals
		if is_instance_valid(host.physical_actor_session): crew.step(host.physical_actor_session,tick)
		var pieces := rows()
		if not pieces.is_empty(): track.append([pieces[0].position_x,pieces[0].position_y,pieces[0].rotation,pieces[0].vx,pieces[0].vy,pieces[0].structural])
	ctl.turn_finished.connect(each)
	ui.release_pilot() # The idle keyboard would hold it still.
	check(ui.toggle_pause(),"play / "+label)
	var goal: int = ctl.completed_intervals+int(row.turns)
	await until(func() -> bool: return ctl.completed_intervals >= goal or not ctl.active(),label)
	ctl.turn_finished.disconnect(each)
	if not check(ctl.active() and ctl.fault.is_empty(),"no hold in %d turns / %s / %s" % [row.turns,label,ctl.fault]): return {}
	check(crew.refused.is_empty(),"every command taken / "+label+" / "+str(crew.refused))
	return {"machine":crew.log.map(func(line: Array) -> Array: return line[1]),"wreck":track,"heap":heap()}

func open(row: Dictionary, manned: bool, wreck: bool, label: String) -> Dictionary:
	# Structures owns its World until the start is put back, so every run gets a new one.
	var old := host.get_instance_id()
	var doc := document(row,manned,wreck)
	if host.workbench_mechanical_active():
		if not host.paused: ui.toggle_pause()
		if not await until(func() -> bool: return host.paused and not ui.busy(),"pause"): return {}
		if not check(host.workbench_restart(doc),"reset / "+label+" / "+str(host.microscenario_error)): return {}
		host = null
		if not await until(func() -> bool: return is_instance_valid(current_scene) and current_scene.get_instance_id() != old and current_scene.get("shared_workbench") != null,"new World"): return {}
		host = current_scene
		ui = host.shared_workbench
	elif not check(ui.apply(doc),"install / "+label+" / "+str(ui.message)): return {}
	if not await until(paused_publication,"ready / "+label): return {}
	return await play(row,label)

func exercise() -> bool:
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	var wanted: Array = CASES.keys()
	for word: String in OS.get_cmdline_user_args(): if word.begins_with("--case="): wanted = Array(word.trim_prefix("--case=").split(","))
	for name_: String in wanted:
		if not check(CASES.has(name_),"known case / "+name_): return false
		var row: Dictionary = CASES[name_]
		var both: Dictionary = await open(row,true,true,name_)
		var machine: Dictionary = await open(row,true,false,name_+", machine alone")
		var wreck: Dictionary = await open(row,false,true,name_+", wreck alone")
		if both.is_empty() or machine.is_empty() or wreck.is_empty(): return false
		var at := func(run: Dictionary, who: String) -> Vector2: return Vector2(run[who][-1][0],run[who][-1][1])
		var held: float = at.call(both,"machine").distance_to(at.call(machine,"machine"))
		# From the machine to the wreck.
		if row.wreck == "grains":
			check(differ(both.heap,wreck.heap) > 200,"%s: %d cells of the heap lie otherwise than when nobody drives" % [name_,differ(both.heap,wreck.heap)])
		else:
			var shifted: float = absf(both.wreck[-1][0]-wreck.wreck[-1][0]) if row.wreck == "x" else at.call(both,"wreck").distance_to(at.call(wreck,"wreck"))
			var turned: float = absf(angle_difference(both.wreck[-1][2],wreck.wreck[-1][2]))
			# A light machine may only nudge what hits it: then the blow shows in its speed.
			var nudged := 0.0
			for turn: int in mini(both.wreck.size(),wreck.wreck.size()): nudged = maxf(nudged,Vector2(both.wreck[turn][3]-wreck.wreck[turn][3],both.wreck[turn][4]-wreck.wreck[turn][4]).length())
			check(shifted > 6.0 or turned > 0.25 or nudged > 8.0,"%s: the piece of %d cells goes %.0f cells and %.2f rad from where it would have been, at most %.0f cells a second off" % [name_,both.wreck[-1][5],shifted,turned,nudged])
		# And from the wreck to the machine.
		check(held > 12.0,"%s: the machine ends %.0f cells from where it would have been" % [name_,held])
		if row.get("hit",false):
			var worst := 0.0
			for turn: int in range(1,both.machine.size()): worst = maxf(worst,Vector2(both.machine[turn][3]-both.machine[turn-1][3],both.machine[turn][4]-both.machine[turn-1][4]).length())
			check(worst > 20.0,"%s: one blow changes its speed by %.0f cells a second" % [name_,worst])
		evidence.append({"case":name_,"machine":[both.machine[-1],machine.machine[-1]],"wreck":[both.wreck[-1],wreck.wreck[-1]],"heap":differ(both.heap,wreck.heap)})
	return true
