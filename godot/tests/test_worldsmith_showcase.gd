extends "res://tests/test_worldsmith_slice.gd"
## Tailrace Yard in native play: pieces that were cut from other maps still do what they did, and
## the versions that were changed do something else. -- --part=ties|slabs|sluice|wood|labyrinth|shaft|mere|revise


func exercise() -> bool:
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	if not host.paused: ui.toggle_pause()
	var part: String = (CasePart.of(["ties","slabs","sluice","wood","labyrinth","shaft","mere","revise"])+[""])[0]
	for argument: String in OS.get_cmdline_user_args(): if argument.begins_with("--part="): part = argument.trim_prefix("--part=")
	if part == "wood": return await wood()
	if part == "labyrinth": return await labyrinth()
	if part == "shaft": return await shaft()
	if part == "mere": return await mere()
	if part == "revise": return await revise()
	if not await open(Maps.make(Maps.read("tailrace-yard"),ui._liquids.bridge.default_liquid_policy()),"Tailrace Yard"): return false
	planes = Planes.new(ui)
	var doc: Dictionary = ui.applied.structures
	check(doc.joins.size() == 11 and doc.foreground.size() == 6 and ui.strata.placed_lights().size() == 16,"every part came through / %d %d %d" % [doc.joins.size(),doc.foreground.size(),ui.strata.placed_lights().size()])
	check(doc.joins.all(func(j: Dictionary) -> bool: return CyberMaterialFinish.material_of(planes.at("play",Structures.point(j.a))) == int(j.ma) and CyberMaterialFinish.material_of(planes.at("play",Structures.point(j.b))) == int(j.mb)),"every tie has its steel at both ends")
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,"Breakable / "+str(ui.message)): return false
	ctl = host.workbench_mechanics
	if host.paused: ui.toggle_pause()
	await spend(20)
	check(doc.joins.all(func(j: Dictionary) -> bool: return ctl.structures._attached.get(j.id,false)),"all hold while nobody cuts them / %s" % [doc.joins.filter(func(j: Dictionary) -> bool: return not ctl.structures._attached.get(j.id,false)).map(func(j: Dictionary) -> String: return j.id)])
	match part:
		"ties":
			var carriers: Array = doc.foreground.filter(func(f: Dictionary) -> bool: return str(f.id).begins_with("repair-west-carrier"))
			for carrier: Dictionary in carriers: check(ctl.structures.cut_join(carrier.joins[0]),"cut one tie of "+carrier.id)
			await spend(50)
			var went := carriers.map(func(f: Dictionary) -> String: return ui.foreground.state(f.id).phase)
			print("WS carriers ",carriers.map(func(f: Dictionary) -> int: return f.joins.size())," ties -> ",went)
			var seen: Dictionary = ui.test_play._seen()
			print("WS seen ",seen)
			check(ui.test_play.seen_ok(JSON.parse_string(JSON.stringify(seen))) and seen.ties == 11 and seen.held == 9 and seen.hung == 6 and seen.hanging == 5 and carriers[0].id in seen.fell,"a try would report just that / %s" % seen)
			check(went[0] != "attached" and went[1] == "attached","the one on a single tie falls, the one with its spare linked stays / %s" % [went])
		"slabs":
			var slabs: Array = doc.regions.filter(func(r: Dictionary) -> bool: return str(r.id).begins_with("screen-drop-catch"))
			var ties: Array = doc.joins.filter(func(j: Dictionary) -> bool: return str(j.id).begins_with("screen-drop-join"))
			for tie: Dictionary in ties: check(ctl.structures.cut_join(tie.id),"let a weight go")
			await spend(110)
			var whole := slabs.map(func(r: Dictionary) -> float:
				var n := 0
				for x: int in range(r.box[0],r.box[0]+r.box[2]):
					var hit: Dictionary = ctl.material.inspect(Vector2i(x,int(r.box[1])+3))
					if int(hit.get("material",0)) == CyberMaterialFinish.material_of(planes.at("play",Vector2i(r.box[0]+4,int(r.box[1])+3))) and not hit.has("body"): n += 1
				return float(n)/float(r.box[2]))
			print("WS slabs ",slabs.map(func(r: Dictionary) -> float: return float(r.impact_threshold))," left standing ",whole)
			check(whole[0] < 0.9 and whole[1] > 0.95,"the first slab breaks, the one made to take it does not / %s" % [whole])
		"sluice":
			# The first hopper's gate, by its stripes.
			var gate := Rect2i(Vector2i(20,20)+Vector2i(177,128),Vector2i(50,16))
			var basin := Rect2i(135,250,246,146)
			var dry := water(basin)
			var hopper := water(Rect2i(20,20,424,140))
			for y: int in range(gate.position.y-2,gate.end.y+2,4):
				for x: int in range(gate.position.x-4,gate.end.x+4,4): if int(ctl.material.inspect(Vector2i(x,y)).get("material",0)) == 76: ctl.cut(Vector2i(x,y))
			await spend(200)
			print("WS water above ",hopper," -> ",water(Rect2i(20,20,424,140)),", basin ",dry," -> ",water(basin))
			check(hopper > 50 and water(Rect2i(20,20,424,140)) < hopper*0.7,"the hopper drains through the gate")
			check(water(basin) > dry,"and the basin takes it")
	return check(ctl.fault.is_empty(),"no fault / "+ctl.fault)


# One sample in sixteen.
# With a display the World is often in the middle of a step, and then neither reads nor takes a cut.
func spend(turns: int) -> void:
	if host.paused: ui.toggle_pause()
	await super(turns)
	if not host.paused: ui.toggle_pause()
	await until(func() -> bool: return not ctl.fault.is_empty() or ctl.material._boundary(),"the World at rest")


func water(area: Rect2i) -> int:
	var n := 0
	for y: int in range(area.position.y,area.end.y,4): for x: int in range(area.position.x,area.end.x,4): if int(ctl.material.inspect(Vector2i(x,y)).get("material",0)) == 3: n += 1
	return n


func wood() -> bool:
	if not await open(Maps.make(Maps.read("rustleaf-hollow"),ui._liquids.bridge.default_liquid_policy()),"Rustleaf Hollow"): return false
	planes = Planes.new(ui)
	placement = Placement.new(ui,planes)
	# Still a map like any other: take a piece of it, and put it back in somewhere else.
	var got := Capture.take(ui,planes,Rect2i(1236,92,280,150),PackedByteArray(),["background","play","lights"],"A bit of bough")
	check(got.has("asset") and got.asset.rear.has("scripted"),"taken from the finished wood")
	placement.use(got.asset)
	var before := state()
	if not await place(Vector2i(1000,400),Placement.POLICY.merged({"rear":"keep"},true),"completed"): return false
	if not await step("undo",before): return false
	if not ui.toggle_pause(): return check(false,"plays")
	var from := native_tick()
	return await until(func() -> bool: return native_tick() > from+30,"the wood runs / %d" % native_tick())


const Groups = preload("res://scripts/worldsmith/groups.gd")
const Brush = preload("res://scripts/worldsmith/brush.gd")


## Everything a bundled map says it is made of has to be there: cells, names and links.
func made_of(least: int) -> Array:
	var rows: Array = ui.applied.get("assemblies",[])
	check(rows.size() >= least and Groups.problem(rows,Setup_.extent_of(ui.applied)).is_empty(),"the map remembers its pieces / %d" % rows.size())
	var gone := 0
	for row: Dictionary in rows:
		if not row.parent.is_empty(): continue
		var own := 0
		var here := 0
		for layer: String in row.masks:
			var mask := Groups.mask(row,layer)
			var raw := planes.bytes(layer,Groups.rect(row))
			for i: int in mask.size(): if mask[i]: own += 1; here += 1 if raw[i*3] or raw[i*3+1] else 0
		if own > 0 and here*2 < own: gone += 1
	check(gone*10 <= rows.size(),"and nearly all of them still stand / %d gone" % gone)
	return rows


func labyrinth() -> bool:
	if not await open(Maps.make(Maps.read("rootlight-labyrinth"),ui._liquids.bridge.default_liquid_policy()),"Rootlight Labyrinth"): return false
	planes = Planes.new(ui)
	placement = Placement.new(ui,planes)
	var rows := made_of(80)
	var strokes: Array = rows.filter(func(r: Dictionary) -> bool: return r.get("recipe",{}).get("kind","") == "brush")
	check(strokes.size() > 40 and strokes.all(func(r: Dictionary) -> bool: return Brush.problem(r.recipe).is_empty()),"its strokes can be taken up again / %d" % strokes.size())
	# The ways are open from cave to cave for something eight cells wide, in air or water.
	var image := planes.image("play")
	var size := image.get_size()/8
	var raw := image.get_data()
	var open_ := PackedByteArray()
	open_.resize(size.x*size.y)
	for y: int in size.y: for x: int in size.x:
		var free := true
		for dy: int in 8: for dx: int in 8:
			var i := ((y*8+dy)*size.x*8+x*8+dx)*3
			if free and (raw[i+1] != 0 or (raw[i] != 0 and raw[i] != 3)): free = false
		open_[y*size.x+x] = 1 if free else 0
	var todo := PackedInt32Array([((440+96)/8)*size.x+1262/8])
	while not todo.is_empty():
		var at := todo[-1]
		todo.resize(todo.size()-1)
		if at < 0 or at >= open_.size() or open_[at] != 1: continue
		open_[at] = 2
		todo.append_array([at+1,at-1,at+size.x,at-size.x])
	for place_: Array in [["the grotto",400,620],["the deep gallery",1180,860],["the loft",1640,300],["the west mouth",250,150],["the sky",1262,40]]: check(open_[((int(place_[2])+96)/8)*size.x+int(place_[1])/8] == 2,"one can get from the hall to "+place_[0])
	if not ui.toggle_pause(): return check(false,"plays")
	var from := native_tick()
	return await until(func() -> bool: return native_tick() > from+30,"the caves run / %d" % native_tick())


func shaft() -> bool:
	if not await open(Maps.make(Maps.read("verdigris-shaft"),ui._liquids.bridge.default_liquid_policy()),"Verdigris Shaft"): return false
	planes = Planes.new(ui)
	var rows := made_of(150)
	var named := func(title: String) -> Array: return rows.filter(func(r: Dictionary) -> bool: return r.title == title and r.parent.is_empty())
	var carriers: Array = named.call("Hanging carrier")
	var tank: Array = named.call("Header tank")
	var chamber: Array = named.call("Settling chamber")
	if not check(carriers.size() == 2 and tank.size() == 1 and chamber.size() == 1,"its works are there / %d %d %d" % [carriers.size(),tank.size(),chamber.size()]): return false
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,"Breakable / "+str(ui.message)): return false
	ctl = host.workbench_mechanics
	if host.paused: ui.toggle_pause()
	await spend(20)
	check(ui.applied.structures.joins.all(func(j: Dictionary) -> bool: return ctl.structures._attached.get(j.id,false)),"every tie holds")
	# One plug, and the water of the tank goes down the main into the chamber.
	var box: Array = ui.applied.structures.regions.filter(func(r: Dictionary) -> bool: return r.id in tank[0].zones and str(r.id).begins_with("plug"))[0].box
	var tub := Rect2i(chamber[0].area[0]+8,chamber[0].area[1],int(chamber[0].area[2])-16,76)
	var before := [water(Rect2i(tank[0].area[0]+8,tank[0].area[1],200,72)),water(tub)]
	for y: int in range(box[1]-1,box[1]+box[3]+2,3): for x: int in range(box[0]-1,box[0]+box[2]+2,3): if int(ctl.material.inspect(Vector2i(x,y)).get("material",0)) == 76: ctl.cut(Vector2i(x,y))
	for carrier: Dictionary in carriers: check(ctl.structures.cut_join(carrier.ties[0]),"cut one tie of each carrier")
	await spend(420)
	var after := [water(Rect2i(tank[0].area[0]+8,tank[0].area[1],200,72)),water(tub)]
	print("WS  tank and chamber ",before," -> ",after," by height ",range(170,1310,60).map(func(y: int) -> int: return water(Rect2i(600,y,420,60))))
	check(after[0] < before[0]*0.6 and after[1] > before[1]*1.3,"the tank runs down the main into the chamber / %s %s" % [before,after])
	var went := carriers.map(func(c: Dictionary) -> String: return ui.foreground.state(c.hung[0]).get("phase","attached"))
	check((went[0] == "attached") != (went[1] == "attached"),"of two carriers alike but for one link, one falls and one stays / %s" % [went])
	return check(ctl.fault.is_empty(),"no fault / "+ctl.fault)


## Heartwood Mere, played: its tree stands by itself, its water waits for one plug, and its pod for
## one tie. Then changed, saved, opened, and changed again.
func mere() -> bool:
	if not await open(Maps.make(Maps.read("heartwood-mere"),ui._liquids.bridge.default_liquid_policy()),"Heartwood Mere"): return false
	planes = Planes.new(ui)
	var rows := made_of(140)
	var marks := rows.filter(func(r: Dictionary) -> bool: return r.get("recipe",{}).has("under")).size()
	var linked := rows.filter(func(r: Dictionary) -> bool: return r.has("link"))
	check(marks >= 3 and linked.size() >= 10 and linked.any(func(r: Dictionary) -> bool: return not r.link.swaps.is_empty()) and rows.filter(func(r: Dictionary) -> bool: return r.get("recipe",{}).has("curves")).size() >= 12,"marks, linked pieces in the colours of their place, and strokes with curves / %d %d" % [marks,linked.size()])
	var pod: Dictionary = rows.filter(func(r: Dictionary) -> bool: return r.title == "Hanging carrier")[0]
	var sap: Dictionary = rows.filter(func(r: Dictionary) -> bool: return r.title == "Drainage chamber")[0]
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,"Breakable / "+str(ui.message)): return false
	ctl = host.workbench_mechanics
	if host.paused: ui.toggle_pause()
	await spend(60)
	var fallen: int = ctl.material._frame.get("shards",[]).filter(func(s: Dictionary) -> bool: return s.get("has_body",false)).size()
	print("WS  loose by itself ",fallen)
	var lake := Rect2i(690,1180,440,60)
	var tub := Rect2i(sap.area[0]+8,sap.area[1],int(sap.area[2])-16,int(sap.area[3])-40)
	var before := [water(tub),water(lake)]
	var box: Array = ui.applied.structures.regions.filter(func(r: Dictionary) -> bool: return r.id in sap.zones and str(r.id).begins_with("plug"))[0].box
	for y: int in range(box[1]-1,box[1]+box[3]+2,3): for x: int in range(box[0]-1,box[0]+box[2]+2,3): if int(ctl.material.inspect(Vector2i(x,y)).get("material",0)) == 46: ctl.cut(Vector2i(x,y))
	check(ctl.structures.cut_join(pod.ties[0]),"the pod's one tie")
	await spend(360)
	var after := [water(tub),water(lake)]
	var body := int(ui.foreground.state(pod.hung[0]).get("body_id",0))
	var at: Dictionary = ctl.material.body_summary(body) if body > 0 else {}
	var hung: Dictionary = ui.applied.structures.foreground.filter(func(f: Dictionary) -> bool: return f.id == pod.hung[0])[0]
	print("WS  by height ",range(930,1230,12).map(func(y: int) -> Array: return [y,water(Rect2i(700,y,300,12))]))
	print("WS  sap and under-mere ",before," -> ",after," pod ",hung.box," now ",at.get("position_y",-1))
	check(after[0] < before[0]*0.5 and after[1] > before[1]+200,"the sap goes down to the water under the tree / %s %s" % [before,after])
	check(at.get("position_y",0.0) > hung.box[1]+300,"and the pod falls down the hollow / %s" % [at.get("position_y")])
	return check(ctl.fault.is_empty(),"no fault / "+ctl.fault)


## The same map changed by its author: a limb and a mark taken up, a linked tree in another form of
## itself, saved under another name, opened, and taken up once more.
func revise() -> bool:
	if not await open(Maps.make(Maps.read("heartwood-mere"),ui._liquids.bridge.default_liquid_policy()),"Heartwood Mere"): return false
	ui.actions.invoke("studio.worldsmith")
	var smith: Control = ui.worldsmith
	planes = smith.planes
	await process_frame
	var find := func(title: String) -> Dictionary: return ui.applied.assemblies.filter(func(r: Dictionary) -> bool: return r.title == title)[0]
	var took := {}
	var timed := func(what: String, from: int) -> void: took[what] = (Time.get_ticks_usec()-from)/1000
	var settle := func(what: String) -> bool: return await until(func() -> bool: return not ui.paint_editor.busy() and not ui.busy(),what)
	# A limb: its curve is another, and the leaves that were drawn over it stay.
	var limb: Dictionary = find.call("Upper east limb")
	var t := Time.get_ticks_usec()
	smith.parts_list.choose([limb.id])
	timed.call("choose",t)
	t = Time.get_ticks_usec()
	smith.parts_list.rework()
	timed.call("take up",t)
	if not check(smith.brushes.editing == limb.id and smith.brushes.made.has("asset"),"the limb is taken up / %s %s" % [smith._note.text,smith.brushes.made.get("error","")]): return false
	smith.brushes.shape("width","Swells")
	t = Time.get_ticks_usec()
	smith.brushes.redraw()
	timed.call("redraw",t)
	t = Time.get_ticks_usec()
	smith._process(0.01)
	check(smith.place_now(),"changed / %s %s" % [smith._note.text,smith.found.get("conflicts",[]).slice(0,2)])
	if not await settle.call("limb"): return false
	timed.call("place",t)
	check(find.call("Upper east limb").recipe.curves.width.size() == 3,"and it keeps its new curve")
	# A mark: the veins in the rock, off and on again.
	var vein: Dictionary = find.call("Veins")
	var before := planes.image("play").get_data()
	smith.parts_list.choose([vein.id])
	check(smith.parts_list.take_off(),"the veins off / "+smith._note.text)
	if not await settle.call("off"): return false
	check(planes.image("play").get_data() != before,"gone from the rock")
	ui.paint_editor.undo()
	if not await settle.call("undo"): return false
	check(planes.image("play").get_data() == before,"and back with one Undo")
	# Saved as one's own, opened, taken up again.
	while not ui._save_block_reason().is_empty(): await process_frame
	ui._name.text = "my-mere"
	t = Time.get_ticks_usec()
	check(ui.save_setup(),"saved / "+str(ui.message))
	timed.call("save",t)
	var rows: Array = ui.applied.assemblies.duplicate(true)
	if not await open(Document_.read_named("my-mere"),"my-mere"): return false
	check(ui.applied.assemblies == rows,"opened with every piece it had")
	ui.actions.invoke("studio.worldsmith")
	planes = smith.planes
	await process_frame
	smith.parts_list.choose([limb.id])
	smith.parts_list.rework()
	check(smith.brushes.editing == limb.id and smith.brushes.recipe.curves.width.size() == 3,"and the limb can be taken up with the curve it was given / "+smith._note.text)
	print("WS  took, ms ",took)
	return failures.is_empty()
