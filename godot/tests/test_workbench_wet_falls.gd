extends "res://tests/test_workbench_session_lifetime.gd"

# Slabs that fall into deep liquid, from the 24 December 2026 review: this used
# to stop the World a few turns after they went under. Each case opens an
# ordinary start with a Scout, enables Structures and plays. Every slab must stay
# the same whole body, no cell or liquid may be lost, a later cut must work, and
# the same start must give the same poses again.
#   -- --case=NAME   (default: all single slabs and the shut boxes)
const HARD := 31
const FLOOR := [[0,400,768,60,1],[0,0,4,460,1],[764,0,4,460,1]]
const POOL := [204,327,539,72]
const ONE := [[371,130]]
const EIGHT := [[241,130],[371,130],[501,130],[631,130],[252,200],[382,200],[512,200],[642,200]]
const TWELVE := [[230,60],[360,60],[490,60],[620,60],[241,130],[371,130],[501,130],[631,130],[252,200],[382,200],[512,200],[642,200]]
const CASES := {
	"dry":{"slabs":ONE,"liquid":0,"turns":160}, "water":{"slabs":ONE,"liquid":3,"turns":160},
	"oil":{"slabs":ONE,"liquid":16,"turns":160}, "acid":{"slabs":ONE,"liquid":12,"turns":160},
	"eight":{"slabs":EIGHT,"liquid":3,"turns":260}, "twelve":{"slabs":TWELVE,"liquid":3,"turns":260},
	# Shut in a full box with no air: what the slab pushes away can only go where it
	# just was. (That a truly jammed piece stops instead of the World is native: see
	# test_object_shard_displacement_block.inc.)
	"packed-sand":{"slabs":[[371,341]],"liquid":2,"pool":[340,330,120,69],"lid":[336,320,128,10],"walls":[[336,330,4,70,1],[460,330,4,70,1]],"turns":120},
	"packed-water":{"slabs":[[371,341]],"liquid":3,"pool":[340,330,120,69],"lid":[336,320,128,10],"walls":[[336,330,4,70,1],[460,330,4,70,1]],"turns":120},
	# Off the bottom of the canvas: it rests on the World's own edge.
	"edge":{"slabs":[[371,430]],"liquid":0,"floor":[[0,0,4,512,1],[764,0,4,512,1],[60,400,180,60,1]],"turns":160}}
const ALONE := ["dry","water","oil","acid","packed-sand","packed-water","edge"]
var ctl: Node

func document(row: Dictionary) -> Dictionary:
	var doc: Dictionary = Setup.fresh(PackedInt32Array(ui.applied.liquid_policy),Vector2i(768,512))
	for e: Array in row.get("floor",FLOOR)+row.get("walls",[]): doc.edits.append(e.duplicate())
	if row.has("lid"): doc.edits.append(row.lid+[1])
	for at: Array in row.slabs: doc.edits.append([at[0],at[1],60,14,HARD])
	if row.liquid > 0:
		# Around a slab that starts inside it, in strips.
		var pool: Array = row.get("pool",POOL)
		var slab: Rect2i = Rect2i(row.slabs[0][0],row.slabs[0][1],60,14)
		if row.has("pool"):
			for r: Rect2i in [Rect2i(pool[0],pool[1],pool[2],slab.position.y-pool[1]),Rect2i(pool[0],slab.position.y,slab.position.x-pool[0],14),
					Rect2i(slab.end.x,slab.position.y,pool[0]+pool[2]-slab.end.x,14),Rect2i(pool[0],slab.end.y,pool[2],pool[1]+pool[3]-slab.end.y)]: doc.edits.append([r.position.x,r.position.y,r.size.x,r.size.y,row.liquid])
		else: doc.edits.append(pool+[row.liquid])
	var box: Rect2 = Setup.ActorCatalog.bounds("pixeltank_scout_virtual")
	doc.actors.append(Setup.instance("pixeltank_scout_virtual",1,Vector2(140,400-box.end.y-1)))
	doc.next_id = 2
	doc.selected = 1
	return doc

func rows() -> Array:
	var out: Array = []
	for s: Dictionary in ctl.material._frame.get("shards",[]):
		if s.get("has_body",false): out.append([int(s.id),int(s.generation),int(s.structural),snappedf(s.position_x,.001),snappedf(s.position_y,.001),snappedf(s.rotation,.0001),bool(s.sleeping)])
	return out

func counts() -> Dictionary:
	var seen: PackedInt64Array = ctl.material._world.object_shard_snapshot(false,true).get("world_material_counts",PackedInt64Array())
	return {"slab":seen[HARD] if seen.size() > HARD else -1,"liquid":seen}

func play(row: Dictionary, label: String) -> Array:
	host.open_workbench_mechanics()
	ctl = host.workbench_mechanics
	ctl._panel.hide()
	ctl._mixed.button_pressed = true
	var opened: Dictionary = ctl.enable()
	if opened.get("pending",false) and not await until(func() -> bool: return not ctl._enable_pending,"enable "+label): return []
	if not check(ctl.active(),"Structures on / "+label+" / "+str(ui.message)): return []
	var began := counts()
	var first := rows()
	check(first.size() == row.slabs.size(),"%d slabs loose at the start / %s" % [row.slabs.size(),label])
	check(ui.toggle_pause(),"play / "+label)
	var goal: int = ctl.completed_intervals+int(row.turns)
	await until(func() -> bool: return ctl.completed_intervals >= goal or not ctl.active(),label)
	if not check(ctl.active() and ctl.fault.is_empty(),"no hold in %d turns / %s / %s" % [row.turns,label,ctl.fault]): return []
	var now := rows()
	var after := counts()
	var known: Array = first.map(func(r: Array) -> Array: return [r[0],r[1]])
	var still: Array = now.map(func(r: Array) -> Array: return [r[0],r[1]])
	# Acid may eat a slab in two. The first piece keeps its name; the rest are new.
	check(still == known or (row.liquid == 12 and still.slice(0,known.size()) == known),"the same bodies, in the same order / "+label+" / "+str(still))
	if row.liquid != 12: check(now.map(func(r: Array) -> int: return r[2]) == first.map(func(r: Array) -> int: return r[2]),"every slab whole / "+label)
	else: check(now[0][2] < first[0][2],"the Acid ate into it / "+label)
	check(after.slab == began.slab,"no slab cell left behind in the World / "+label)
	if row.liquid in [2,16]: check(after.liquid[row.liquid] == began.liquid[row.liquid],"every grain and drop still there / "+label)
	if row.has("pool"): check(absf(now[0][4]-385.0) < 1.0 and now[0][6],"it sinks through what shares its box and comes to rest on the floor / "+label)
	elif row.liquid > 0: check(now.any(func(r: Array) -> bool: return r[4] > 360.0),"it reached the bottom of the pool / "+label)
	check(host._workbench_frame_error.is_empty() and ui.holds.recoveries == 0,"no rebuild behind the player's back / "+label)
	return now

func exercise() -> bool:
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	var wanted: Array = ALONE
	for word: String in OS.get_cmdline_user_args(): if word.begins_with("--case="): wanted = Array(word.trim_prefix("--case=").split(","))
	for name_: String in wanted:
		if not check(CASES.has(name_),"known case / "+name_): return false
		var row: Dictionary = CASES[name_]
		var seen: Array = []
		for go: int in 2: # The second time from a rebuilt World.
			var old := host.get_instance_id()
			var doc := document(row)
			if host.workbench_mechanical_active():
				if not host.paused: ui.toggle_pause()
				if not await until(func() -> bool: return host.paused and not ui.busy(),"pause"): return false
				if not check(host.workbench_restart(doc),"reset / "+name_+" / "+str(host.microscenario_error)): return false
				host = null
				if not await until(func() -> bool: return is_instance_valid(current_scene) and current_scene.get_instance_id() != old and current_scene.get("shared_workbench") != null,"new World"): return false
				host = current_scene
				ui = host.shared_workbench
			elif not check(ui.apply(doc),"install / "+name_+" / "+str(ui.message)): return false
			if not await until(paused_publication,"ready / "+name_): return false
			seen.append(await play(row,name_+(" again" if go == 1 else "")))
			if seen[-1].is_empty(): return false
		check(seen[0] == seen[1],"the same start gives the same poses / "+name_)
		# Play carries on: a cut through the slab where it lies, and what follows.
		var lies: Dictionary = ctl.material._frame.shards.filter(func(s: Dictionary) -> bool: return s.get("has_body",false))[0]
		var middle := Transform2D(float(lies.rotation),Vector2(lies.position_x,lies.position_y))*Vector2(lies.com_x,lies.com_y)
		var count: int = ctl.material._body_count()
		var cut: Dictionary = ctl.cut(Vector2i(middle.floor()))
		check(cut.get("accepted",false) and ctl.material._body_count() >= count,"a later cut goes through / "+name_+" / "+str(cut.get("reason","")))
		var goal: int = ctl.completed_intervals+30
		await until(func() -> bool: return ctl.completed_intervals >= goal or not ctl.active(),"after the cut")
		if not check(ctl.active(),"play goes on after the cut / "+name_+" / "+ctl.fault): return false
		evidence.append({"case":name_,"turns":row.turns,"poses":seen[0]})
	return true
