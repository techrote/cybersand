extends RefCounted

# Compile both starts into normal editable Greenglass documents. The only
# runtime state machines are the ones available in the ordinary editors.
const Annex = preload("res://scripts/deckwalker_annex.gd")
const Plan = preload("res://scripts/industry_machine_layout.gd")
const Industry = preload("res://scripts/industry_start.gd")
const CAST := 58
const STEEL := 62
const LIP := 268
const BRICK := 57


static func plant() -> Dictionary:
	var layout := Plan.fresh()
	# The two consumers share the same real Sand port. Throwing the
	# selector redirects new output into the eastern transfer.
	for part: Array in [
		["switch",1192,658,{}],
		["hopper",1216,658,{"flow":"out","material":13,"stored":52,"period":20}],
		["stone_grinder",1222,658,{"mode":"persistent","period":10}],
		["hopper",1228,658,{"flow":"in","links":[1],"period":4}],
		["transfer",1236,658,{"inlet":[-11,1],"links":[1],"when":"none","period":4}],
		["hopper",1242,658,{"flow":"in","period":4}],
		# Local belt and sampling chamber. An actor or a loose part can
		# ride the same physical strip that carries the cellular packet.
		["hopper",1060,658,{"flow":"out","stored":28,"outlet":[4,-2],"period":22}],
		["conveyor",1068,658,{"period":2}],
		["hopper",1076,658,{"flow":"in","inlet":[-3,-2],"period":1}],
		# The dormant line is started by closing a local switch. A
		# second stage consumes its actual output as a recipe input.
		["switch",971,746,{"enabled":false}],
		["hopper",991,746,{"flow":"out","material":35,"stored":36,"links":[10],"period":17}],
		["glass_reclaimer",997,746,{"mode":"extended","period":11}],
		["cement_finisher",1003,746,{"inputs":[2],"outputs":[31],"catalyst":0,"mode":"persistent","period":6}],
		["transfer",1009,746,{"material":31,"period":3,"outlet":[6,1]}],
		# The service shaft controls the existing Water owner. A wet
		# sensing pad at the bottom gates another supply of Seed.
		["switch",1330,750,{"drive":"nozzle"}],
		["sensor",1450,750,{"sensor":"material","material":3,"inlet":[-10,12]}],
		["hopper",1468,750,{"material":19,"flow":"out","outlet":[8,-3],"stored":18,"links":[16],"period":64}],
		["hopper",1516,750,{"material":3,"flow":"out","outlet":[-10,-2],"stored":32,"period":21}],
		["sensor",1322,658,{"sensor":"near","drive":"valve:1"}],
		["hopper",1301,658,{"material":28,"stored":18,"flow":"in"}],
		["firewarden",893,746,{"mode":"persistent","stored":24}],
		["sensor",1136,824,{"sensor":"lamp","inlet":[-7,1]}],
		["hopper",1145,824,{"outlet":[10,1],"links":[22],"material":3,"stored":28,"flow":"out","period":2}],
		["hopper",1110,824,{"material":3,"flow":"out","outlet":[9,0],"stored":1}],
	]:
		var u := Plan.unit(layout.next_id,part[0],Vector2i(part[1],part[2]),part[3])
		u.existing = true
		layout.units.append(u)
		layout.next_id += 1
	return layout


static func _floor(stamps: Array, trim: Array, x: int, y: int, width: int, depth := 10) -> void:
	stamps.append_array([[x,y,width,depth,CAST],[x,y,width,2,STEEL]])
	trim.append_array([[x,y-10,width,1,STEEL],[x,y-9,width,1,LIP],[x,y-4,width,1,STEEL]])
	for post: int in range(x,x+width-3,20):
		trim.append_array([[post,y-11,2,11,STEEL],[post,y-11,2,1,LIP]])


static func changes(lab: bool) -> Dictionary:
	var patch := Annex.changes()
	patch.id = "equipment-lab" if lab else "industry"
	patch.title = "Equipment Lab · maintenance deck" if lab else "Industry · Greenglass exchange"
	patch.about = "P play · Equipment for tools, supply, machines and contracts · G grip · I operate"
	patch.view = [796,536,320,180] if lab else [1016,546,320,180]
	var s: Array = patch.stamps
	var trim := []
	patch.rear = {"scripted":trim}
	# Open the service floor to the original well and the shutter
	# bypass overhead. Restore the hull at the two severed boundaries.
	s.append_array([[838,573,720,287,0],[1094,526,38,49,0],[1314,556,34,20,0],
		[838,573,14,224,CAST],[1544,573,14,287,CAST],[838,860,720,10,CAST],
		[850,573,244,9,CAST],[1132,573,182,9,CAST],[1348,573,200,9,CAST]])
	for floor_spec: Array in [[850,660,254],[1132,660,136],[1294,660,112],[1438,640,108],
			[850,748,161],[1042,748,135],[1207,752,218],[1444,752,102],
			[958,826,114],[1105,826,142],[1284,829,129],[1442,826,102]]:
		_floor(s,trim,floor_spec[0],floor_spec[1],floor_spec[2])
	# Local cutaway. The hangers belong to Play. The floor-level
	# obstruction and the rusted strut can be cut from either side.
	s.append_array([[1030,582,3,44,STEEL],[1030,604,3,4,29],[1012,626,35,5,STEEL],
		[1015,620,10,6,28],[1015,610,10,10,13],[1037,614,7,12,28],
		[992,645,10,15,BRICK],[995,633,7,12,BRICK],[975,654,17,6,13],
		[915,653,8,7,13],[903,648,12,12,13],[890,640,13,20,35],
		[864,647,7,13,STEEL],[871,652,19,8,27],
		# A service shutter with reclaimable Rust between two glass skins.
		[1253,638,6,22,35],[1255,638,2,22,29],[1253,631,6,7,28],
		[1272,582,5,25,STEEL],[1264,607,24,4,STEEL],[1349,602,1,58,58],
		[1370,651,12,9,35],[1382,644,12,16,35],[1384,624,6,20,35],
		[1224,734,20,18,28],[1244,742,12,10,29],[1296,737,10,15,13],
		[1011,748,6,4,STEEL],[905,738,6,10,STEEL],[911,742,44,6,27],[955,738,6,10,STEEL],
		[931,735,3,7,7],[930,732,5,3,6],[1153,738,8,10,35],[1141,727,12,21,28]])
	# Wet undercroft and nursery. All stock and roots are in Play.
	s.append_array([[1352,744,6,8,STEEL],[1358,752,86,14,0],[1358,766,86,7,CAST],
		[1358,756,86,10,3],[1436,746,8,10,3],[1444,742,3,10,STEEL],
		[1472,752,40,5,214],[1471,747,2,5,STEEL],[1511,747,2,5,STEEL],
		[1474,750,36,2,3],[1479,748,6,2,19],[1493,751,1,1,236],
		[1490,748,2,4,35],[1494,748,2,4,35],[1492,748,2,3,0],
		[1492,751,1,1,3],[1499,751,1,1,216],[1504,751,1,1,236],
		[1528,724,8,28,11],[1523,734,5,8,11],
		# A full drop from the small hopper wakes a Moist Cell.
		# Its Synaptech trace terminates at a Signal Lamp watched by #22.
		[1116,820,3,6,35],[1120,820,3,5,35],[1119,825,1,1,224],
		[1120,825,9,1,146],[1129,825,1,1,231],[1160,824,3,2,233],
		[1166,820,4,6,STEEL],[1169,830,4,30,STEEL],[1188,846,8,14,29],
		[1196,837,8,23,28],[1350,848,9,12,STEEL],[1359,850,62,10,3],[1421,848,9,12,STEEL]])
	# Bevelled pipe collars, suspension cables and inspection windows
	# on the same depth plane as the other service rails.
	for x: int in [882,976,1110,1208,1316,1416,1532]:
		for y: int in [582,674,770]:
			var h := 71 if y<770 else 46
			trim.append_array([[x,y,6,h,STEEL],[x+1,y,1,h,LIP],[x+4,y,1,h,51]])
			for offset: int in range(6,h-5,23):
				trim.append_array([[x-2,y+offset,10,4,STEEL],[x-2,y+offset,10,1,LIP]])
	for x: int in [894,1040,1142,1300,1444]:
		trim.append_array([[x,582,36,4,STEEL],[x+4,586,28,2,LIP],[x+2,582,1,11,51],[x+32,582,1,11,51]])
	# A wire trellis on the wall behind the live growth bed.
	trim.append_array([[1493,701,1,51,28],[1504,701,1,51,28]])
	for y: int in range(701,748,7):
		trim.append_array([[1484,y,30,1,STEEL],[1491,y,5,1,LIP],[1502,y,5,1,LIP]])
	# A bank of meters on each service line. The actual frame and
	# accepted port indicators remain on Play in front of the housing.
	for bank: Array in [[1056,660,25],[1212,660,34],[987,748,26],[1463,752,12],[1512,752,10],[1105,826,13]]:
		var x: int = bank[0]
		var y: int = bank[1]
		var w: int = bank[2]
		trim.append_array([[x,y-19,w,16,51],[x+1,y-18,w-2,15,STEEL],[x+1,y-17,w-2,1,LIP],
			[x+2,y-14,w-4,9,51],[x+2,y-5,w-4,1,LIP]])
		for a: int in range(x+3,x+w-3,6):
			trim.append_array([[a,y-13,4,6,35],[a+1,y-13,1,6,LIP],[a,y-7,4,1,28]])
	if lab: s.append_array([[959,642,15,7,7],[961,640,11,11,7],[963,639,7,13,7],[965,651,3,1,STEEL],[966,652,1,1,STEEL],[959,645,15,1,STEEL],[963,638,7,1,106],[963,635,7,3,3]]) # A salt collar releases the timber spool.
	for row: Dictionary in plant().units: s.append(Plan.stamp(row))
	return patch


static func dress(map: Dictionary, lab: bool) -> void:
	Annex.dress(map)
	map.actors = [{"model":"acrobat","x":950 if lab else 1178,"y":646},{"model":"cw_pure","x":1152,"y":646}]
	map.route = []
	map.equipment.valves.append([1349,602,1,58])
	map.equipment.drain = [1364,762,22,4,4]
	map.equipment.nozzle = [1438,728,-18.0,1.5,3]
	map.equipment.supply = 300
	map.deckwalker.industry = Industry.fresh()
	map.deckwalker.industry.machines = plant()
	var tools: Dictionary = map.deckwalker.industry.tools
	tools.stock.start = {"28":42,"27":5,"3":64,"2":32,"31":45,"19":12,"13":12}
	for preset: Dictionary in Industry.Heads.presets():
		if preset.id in ["bridge","sump","snap","brace","seed","fuel","replant","rust"]:
			tools.heads[preset.base] = preset.values.duplicate(true)
	map.deckwalker.kit.items = ["rotary_borer","cement_extruder","sticky_delay_charge","water_lance","liquid_drain","water_capsule"]
	if lab: map.deckwalker.kit.items = ["powder_vacuum","rotary_borer","cement_blob","line_cutter","seed_duster","stone_grinder"]
	var doc: Dictionary = map.structures
	# Anchor cut edges locally. Leave the hanging pallet free to fall.
	for xy: Array in [[850,573],[1056,573],[1160,573],[1310,573],[1460,573],[1540,573],
			[852,661],[1070,661],[1170,661],[1230,661],[1320,661],[1392,661],[1510,641],
			[885,750],[995,750],[1128,750],[1224,754],[1330,754],[1450,754],[1520,754],
			[977,828],[1132,828],[1212,828],[1340,832],[1497,828],[1272,582]]:
		doc.regions.append({"id":"rib-%d-%d" % xy,"box":[xy[0],xy[1],10,5],"fixed":true})
	doc.regions.append({"id":"crane-head","box":[1272,586,5,18],"fixed":true})
	doc.joins.append({"id":"crane-pin","a":[1273,603],"b":[1273,604],"ma":62,"mb":62,"strength":25.0,"bending":25.0})
	for part: Array in [
		["crane-walk",1229,607,34,3,"drop"],["crane-step",1198,634,36,3,"drop"],
		["walkway",1104,660,28,2,"drop"],["lift",1112,518,6,139,"ladder"],
		["winch",1104,682,6,66,"ladder"],["landing",1104,679,29,3,"drop"],
		["plant-rise",1277,616,6,136,"ladder"],["plant-pass",1267,660,10,2,"drop"],
		["mill-rise",1019,644,6,181,"ladder"],["west-step",1025,707,53,3,"drop"],
		["hopper-pit",1186,720,6,140,"ladder"],["sump",1426,636,6,224,"ladder"],
		["glass-step",1395,685,28,3,"drop"],["glass-landing",1432,704,54,3,"drop"],
		["salvage",1078,808,6,52,"ladder"],["lower-lift",1254,808,6,52,"ladder"],
		["east-side",1459,618,6,84,"ladder"],["west-service",857,638,6,109,"ladder"]]:
		var bonded: bool = part[0]=="crane-walk"
		doc.foreground.append({"id":part[0],"box":part.slice(1,5),"material":268 if part[5]=="ladder" else 62,
			"physical":bonded,"joins":["crane-pin"] if bonded else [],"traversal":part[5]})
	for lamp: Array in [[913,582,"ffd493"],[1189,582,"fff5dc"],[1352,582,"8fcff2"],
			[991,670,"ffaa69"],[1242,670,"fcb278"],[1486,650,"9df5cb"],[1135,758,"8ad7f3"]]:
		var spot: Dictionary = map.lights[0].duplicate(true)
		spot.name = "Task lamp %d" % lamp[0]
		spot.at = [lamp[0],lamp[1]]
		spot.colour = lamp[2]
		spot.strength = 2.0
		spot.reach = 123.0
		spot.mounted = false
		map.lights.append(spot)
