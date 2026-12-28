extends "res://tests/test_workbench_worlds.gd"
## What the breakable worlds are made of does something: each hazard is set off in a live World under the
## shared collapse settings, and the matter itself is counted before and after. -- --world=ID runs one of them.
const FIRE := 6
const LAVA := 8
const WATER := 3
const ACID := 12
const SAND := 2
# kind, where, and for a pour what: a hole is cut as the player cuts, a pour replaces what is there.
# Then what must have happened: [material, at most this share of it left] over the World, or
# [material, at least this many cells, in a place], or bursts, or pieces loose.
const HAZARDS := {
	"chemworks":[
		{"name":"gas sphere","pour":FIRE,"at":Rect2i(288,1036,12,12),"turns":120,"left":[132,0.7],"bursts":5,"loose":1},
		{"name":"acid tank","hole":Rect2i(715,1130,20,30),"turns":120,"arrives":[ACID,300,Rect2i(560,1172,260,120)]}],
	"arsenal":[
		{"name":"ladle","hole":Rect2i(530,866,20,14),"turns":90,"arrives":[LAVA,700,Rect2i(440,930,240,70)]},
		{"name":"shell on the line","pour":FIRE,"at":Rect2i(1136,966,6,6),"turns":120,"left":[26,0.96],"bursts":1}],
	"freight":[
		{"name":"sand hopper","hole":Rect2i(2100,676,40,20),"turns":120,"arrives":[SAND,100,Rect2i(2040,693,180,170)]},
		{"name":"dust silo","pour":FIRE,"at":Rect2i(2350,480,12,12),"turns":120,"left":[14,0.8],"bursts":3}],
	"greenhouse":[
		{"name":"irrigation tank","hole":Rect2i(1141,496,18,22),"turns":120,"arrives":[WATER,300,Rect2i(1147,520,260,700)],"transit_turns":3},
		{"name":"potting bench","pour":FIRE,"at":Rect2i(1240,1360,20,6),"turns":150,"left":[46,0.8]}],
	"smartlab":[
		{"name":"fusible plate","pour":LAVA,"at":Rect2i(664,846,24,4),"turns":120,"left":[206,0.6],"loose":1}],
	"hydrofarm":[
		{"name":"digester","pour":FIRE,"at":Rect2i(640,1290,10,10),"turns":120,"left":[132,0.8],"bursts":1},
		{"name":"reservoir wall","hole":Rect2i(1508,1290,78,40),"turns":150,"arrives":[WATER,500,Rect2i(1040,1200,466,200)]}],
	"tidemill":[
		{"name":"header drain","hole":Rect2i(1012,494,24,16),"turns":80,"arrives":[WATER,300,Rect2i(853,516,342,150)]},
		{"name":"west mill pin","hole":Rect2i(773,814,16,26),"turns":60,"loose":1}],
}


func exercise() -> bool:
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	var wanted: Array = CasePart.of(HAZARDS.keys())
	for argument: String in OS.get_cmdline_user_args(): if argument.begins_with("--world="): wanted = [argument.trim_prefix("--world=")]
	for id: String in wanted: if not await reacts(id): return false
	return true


func matter() -> PackedByteArray:
	ctl.settle_for_pause()
	return ctl.material._world.cells


func within(cells: PackedByteArray, wide: int, material: int, place: Rect2i) -> int:
	var found := 0
	for y: int in range(place.position.y,place.end.y): found += cells.slice(y*wide+place.position.x,y*wide+place.end.x).count(material)
	return found


func spread(area: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in range(area.position.y,area.end.y): for x: int in range(area.position.x,area.end.x): cells.append(Vector2i(x,y))
	return cells


# A drain can pass through the observation area and then leave it. Witness
# sustained simultaneous occupancy on native turns, not an end-of-window
# snapshot or an accumulation that could count the same Water repeatedly.
func transit_witness(before: PackedByteArray, wide: int, hazard: Dictionary) -> bool:
	var material_id: int = hazard.arrives[0]
	var threshold: int = hazard.arrives[1]
	var catch_area: Rect2i = hazard.arrives[2]
	var initial := within(before,wide,material_id,catch_area)
	var start: int = ctl.completed_intervals
	var progress := {"previous":start,"streak":0,"longest":0,"peak":0}
	var observe := func() -> void:
		var tick: int = ctl.completed_intervals
		if tick <= start or tick > start+int(hazard.turns): return
		var arrived := within(ctl.material._world.cells,wide,material_id,catch_area)-initial
		if arrived < threshold: progress.streak = 0
		elif tick == int(progress.previous)+1: progress.streak += 1
		else: progress.streak = 1
		progress.previous = tick
		progress.longest = maxi(int(progress.longest),int(progress.streak))
		progress.peak = maxi(int(progress.peak),arrived)
	ctl.turn_finished.connect(observe)
	await spend(int(hazard.turns))
	ctl.turn_finished.disconnect(observe)
	return check(initial == 0 and int(progress.longest) >= int(hazard.transit_turns),
		"greenhouse irrigation: dry with tank closed, then at least %d Water cells for %d consecutive native turns within %d; initial %d, peak %d, streak %d" %
		[threshold,hazard.transit_turns,hazard.turns,initial,progress.peak,progress.longest])


func reacts(id: String) -> bool:
	if not await awake_in(id): return false
	await spend(60)
	check(ctl.fault.is_empty() and ctl.bursts == 0 and ctl.gave == 0,"%s keeps its hazards while nobody touches it: %d bursts, %d gave %s" % [id,ctl.bursts,ctl.gave,ctl.fault])
	var wide: int = host.world_extent.x
	for hazard: Dictionary in HAZARDS[id]:
		var title: String = id+", "+hazard.name
		var before := matter()
		var bursts: int = ctl.bursts
		var hit := 0
		if hazard.has("hole"): hit = int(ctl.sever(spread(hazard.hole),true).get("removed_cells",0))
		else:
			for cell: Vector2i in spread(hazard.at): if ctl.material._world.object_shard_edit_cell(cell,int(hazard.pour),40 if hazard.pour == FIRE else 0,0,200).get("ok",false): hit += 1
		check(hit > 0,title+" is set off")
		if hazard.has("transit_turns"): await transit_witness(before,wide,hazard)
		else: await spend(int(hazard.turns))
		var after := matter()
		check(ctl.fault.is_empty(),title+" leaves the World running "+ctl.fault)
		if hazard.has("left"): check(after.count(hazard.left[0]) <= before.count(hazard.left[0])*float(hazard.left[1]),"%s is used up: %d of %d left" % [title,after.count(hazard.left[0]),before.count(hazard.left[0])])
		if hazard.has("arrives") and not hazard.has("transit_turns"):
			var came: int = within(after,wide,hazard.arrives[0],hazard.arrives[2])-within(before,wide,hazard.arrives[0],hazard.arrives[2])
			check(came >= int(hazard.arrives[1]),"%s runs out: %d cells arrived" % [title,came])
		if hazard.has("bursts"): check(ctl.bursts-bursts >= int(hazard.bursts),"%s goes off: %d bursts" % [title,ctl.bursts-bursts])
		if hazard.has("loose"): check(loose() >= int(hazard.loose),"%s breaks what is around it: %d loose" % [title,loose()])
	return await lets_go(id)
