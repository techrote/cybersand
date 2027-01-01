extends "res://tests/test_worldsmith_slice.gd"
## Tailrace Yard in native play: pieces that were cut from other maps still do what they did, and
## the versions that were changed do something else. -- --part=ties|slabs|sluice|wood


func exercise() -> bool:
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	if not host.paused: ui.toggle_pause()
	var part: String = (CasePart.of(["ties","slabs","sluice","wood"])+[""])[0]
	for argument: String in OS.get_cmdline_user_args(): if argument.begins_with("--part="): part = argument.trim_prefix("--part=")
	if part == "wood": return await wood()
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
