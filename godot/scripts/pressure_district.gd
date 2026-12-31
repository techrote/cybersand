extends RefCounted

# The ship compiles to one ordinary 2048 by 1024 editable start. All geometry,
# bonds, stored material, gates and links continue to exist without the campaign.
const Plan = preload("res://scripts/industry_machine_layout.gd")
const Start = preload("res://scripts/deckwalker_start.gd")
const Industry = preload("res://scripts/industry_start.gd")
const Equipment = preload("res://scripts/workbench_liquid_equipment.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const Art = preload("res://scripts/pressure_district_art.gd")
const SIZE := Vector2i(2048,1024)
const VALVES := [[1514,724,1,58],[1403,683,24,1],[520,280,1,58],[1480,280,1,58],
	[458,216,1,30],[1544,216,1,30]]
const BALLAST := [708,784,52,30]
const CACHE := [548,430,6,8]
const SKIN := 58 | (1 << 16)
const DECK := 62 | (44 << 16)
const BEAM := 62 | (45 << 16)
const TEAL := 62 | (120 << 16)
const RUST := 62 | (121 << 16)
const RAIL := 62 | (7 << 16)
const GLASS := 35
const CHEMICAL_GLASS := 71
const ENAMEL := 322
const ACID := 12
const LAVA := 8
const SLUDGE := 32
const HARD := 58

# [left, walking level, right edge exclusive, depth]. The lift shafts
# between leaves are also flight lanes. Each short route has a longer bypass.
const FLOORS := [
	[393,246,584,10],[619,246,795,6],[823,246,1008,7],[1096,246,1298,6],[1346,246,1428,7],[1462,246,1718,10],
	[393,338,431,8],[462,338,610,8],[654,338,742,10],[794,338,938,8],
	[971,338,1058,8],[1130,338,1238,8],[1286,338,1428,10],[1462,338,1608,8],[1641,338,1718,8],
	[393,442,526,9],[542,442,711,8],[740,442,825,7],[864,442,917,8],[955,442,1107,8],
	[1158,442,1240,9],[1276,442,1396,7],[1432,442,1534,8],[1580,442,1718,8],
	[393,550,479,8],[523,550,704,10],[740,550,783,8],[830,550,912,8],[959,550,1122,10],
	[1162,550,1222,7],[1264,550,1362,8],[1402,550,1571,12],[1610,550,1718,8],
	[393,660,586,9],[630,660,773,9],[830,660,1030,10],[1070,660,1187,10],
	[1232,660,1337,9],[1480,660,1606,8],[1640,660,1718,9],
	[393,782,472,7],[522,782,592,10],[632,782,708,9],[760,782,916,11],
	[964,782,1072,10],[1110,782,1197,9],[1238,782,1718,11],
	[393,870,1718,16],
]

# At the top a through shaft has a narrow landing next to its ladder and
# a drop-through lip across the rest of the gap. Half-landings provide
# additional ways to cross, throw a line, or wait for a patrol.
const LIFTS := [
	[584,246,619,338,595],[1298,246,1346,338,1312],
	[431,338,462,384,438],[393,384,414,442,398,10],[610,338,654,442,642],[742,338,794,442,781],
	[938,338,971,442,959],[1058,338,1130,442,1099],[1238,338,1286,442,1276],
	[1428,338,1462,442,1446],[1608,338,1641,442,1631],
	[526,442,542,550,530],[711,442,740,550,717],[825,442,864,550,829],[917,442,955,550,945],
	[1107,442,1158,550,1113],[1240,442,1276,550,1266],[1396,442,1432,550,1401],[1534,442,1580,550,1566],
	[479,550,523,660,486],[704,550,740,660,729],[783,550,830,660,797],[912,550,959,660,921],
	[1122,550,1162,660,1146],[1222,550,1264,660,1229],[1362,550,1402,602,1380],[1571,550,1610,660,1588],
	[586,660,630,782,618],[773,660,830,782,808],[1030,660,1070,782,1044],[1187,660,1232,782,1195],
	[1337,660,1351,782,1341],[1460,660,1480,782,1468],
	[472,782,522,870,484],[592,782,632,870,606],[916,782,964,870,934],[1072,782,1110,870,1088],[1197,782,1238,870,1223],
]


static func plant() -> Dictionary:
	var layout := Plan.fresh()
	for part: Array in [
		# Cold Berths. A single original piece in store and another source
		# inside the insulated feedthrough on the floor below.
		["hopper",486,336,{"material":146,"flow":"in","stored":1}],
		# Cinder Mill. One switch starts three physical ports. Blocking
		# any of them backs up the line all the way to the source.
		["switch",1450,548,{"enabled":false}],
		["hopper",1474,548,{"flow":"out","material":35,"stored":36,"links":[2],"period":24}],
		["glass_reclaimer",1480,548,{"mode":"persistent","period":11}],
		["cement_finisher",1486,548,{"inputs":[2],"outputs":[31],"catalyst":0,"mode":"persistent","period":6}],
		["hopper",1492,548,{"material":31,"flow":"in","period":3}],
		["switch",788,780,{"enabled":false,"drive":"drain"}],
		["switch",512,244,{"enabled":false,"drive":"valve:4"}],
		["switch",1486,244,{"enabled":false,"drive":"valve:5"}],
		["hopper",442,244,{"material":28,"flow":"in","stored":48}],
		["hopper",1560,244,{"material":3,"flow":"in","stored":64}],
		# The released header wets a normally dry copper float well. The
		# wet contact starts the outlet, fed by the same closed pump.
		["sensor",1440,780,{"sensor":"material","material":3,"inlet":[-9,1],"drive":"nozzle"}],
		["hopper",1652,548,{"material":31,"flow":"in","stored":12}],
		["hopper",600,548,{"material":27,"flow":"in","stored":12}],
		["hopper",556,780,{"material":3,"flow":"in","stored":36}],
	]:
		var u := Plan.unit(layout.next_id,part[0],Vector2i(part[1],part[2]),part[3])
		u.existing = true
		layout.units.append(u)
		layout.next_id += 1
	return layout


static func _hull(s: Array) -> void:
	# Staggered prow, ribbed keel and a raised central spine.
	s.append_array([[380,153,1350,13,SKIN],[380,166,13,708,SKIN],[1718,166,12,708,SKIN],
		[393,166,1325,2,BEAM],[393,886,1325,5,BEAM],[375,275,5,436,BEAM],[1730,275,5,436,BEAM],
		[692,139,718,14,SKIN],[768,134,562,5,TEAL],[440,891,1180,5,DECK],[717,896,562,5,SKIN]])
	for i: int in 12:
		var w := (12-i)*6
		for x: int in [393,1718-w]:
			s.append_array([[x,166+i*6,w,6,SKIN],[x,870-(i+1)*6,w,6,SKIN]])
	for deck: Array in FLOORS:
		var x: int = deck[0]
		var y: int = deck[1]
		var w: int = deck[2]-x
		var d: int = deck[3]
		s.append_array([[x,y,w,d,SKIN],[x,y,w,2,DECK],[x,y+d-2,w,2,BEAM],
			[x,y+2,4,d-2,TEAL],[x+w-4,y+2,4,d-2,TEAL]])
		for at: int in range(x+20,x+w-5,48):
			s.append_array([[at,y+2,4,d-2,BEAM],[at+1,y+2,1,1,RAIL]])
	# Each outer relay has a flyable intake plenum.
	s.append_array([[574,168,8,60,SKIN],[570,225,16,4,TEAL],[1462,168,8,57,SKIN],[1458,223,16,5,TEAL],
		[610,194,117,34,SKIN],[610,228,117,2,BEAM],[755,168,19,46,BEAM],
		[920,196,86,30,SKIN],[920,226,86,5,TEAL],[1011,168,77,33,BEAM],
		[1118,190,18,40,TEAL],[1136,196,94,29,SKIN],[1255,168,17,55,BEAM],
		[1330,195,66,33,SKIN],[1330,228,66,2,BEAM],[1396,168,16,41,SKIN],
		[432,209,27,7,TEAL],[1543,209,41,7,TEAL],[1580,216,4,30,BEAM],
		[517,256,7,24,BEAM],[1477,256,7,24,BEAM]])


static func _berths(s: Array) -> void:
	s.append_array([
		# Frosted lockers with a recessed glass latch. A service gallery
		# below leads into the other side of the same occupied berth.
		[393,265,31,32,TEAL],[424,291,11,6,BEAM],[451,310,11,5,TEAL],
		[468,329,9,9,GLASS],[502,318,5,20,GLASS],[541,252,13,32,BEAM],
		[562,250,14,18,SKIN],[571,328,18,10,TEAL],[578,320,8,8,27],
		[657,252,22,56,SKIN],[650,303,33,5,BEAM],[712,252,30,33,SKIN],
		[739,315,21,4,TEAL],[810,252,17,52,SKIN],[815,304,12,8,BEAM],
		# A breach in either casing opens the spare Synaptech vein.
		[414,384,106,8,SKIN],[414,384,106,2,DECK],[510,346,10,38,BEAM],
		[462,430,10,12,GLASS],[486,392,13,25,SKIN],[500,421,11,21,29],
		[542,438,23,4,TEAL],[542,426,17,4,TEAL],[542,430,6,8,GLASS],[554,430,5,8,29],
		[CACHE[0],CACHE[1],CACHE[2],CACHE[3],146],[562,432,7,10,28],
		[598,346,12,49,SKIN],[566,390,57,5,BEAM],[656,348,31,42,SKIN],
		[679,390,16,21,BEAM],[704,433,7,9,27],[701,439,3,3,27],
		# An open bath under a supply return. Acid remains in inert lining.
		[406,450,26,73,SKIN],[426,486,43,6,TEAL],[432,457,22,29,16],
		[454,450,4,36,GLASS],[438,544,18,6,7],[440,539,15,5,7],
		[542,450,16,57,BEAM],[540,502,49,5,TEAL],[637,450,14,43,SKIN],
		[630,493,45,5,BEAM],[649,541,53,24,1],[652,541,47,21,ACID],
		[751,493,29,8,BEAM],[763,531,10,19,13],[750,542,13,8,13],
		[842,449,12,48,SKIN],[840,497,39,5,BEAM],[872,536,9,14,GLASS],
		# A lower refuge, bypassing the acid apron.
		[448,558,19,65,SKIN],[440,623,35,4,TEAL],[506,642,8,18,28],
		[505,626,34,4,BEAM],[532,630,7,30,GLASS],[514,647,18,13,16],
		# Seat the return in a five-cell inspection pane. These cells replace
		# the centre of the liner, including two rows inside the bath.
		[655,560,26,5,CHEMICAL_GLASS],[655,565,26,53,SKIN],
		# A broken pane exposes concrete. Catch the runoff above the walk
		# below, leaving both lift shafts and the passage under it open.
		[637,608,74,7,BEAM],[637,604,74,4,ENAMEL],
		[637,560,3,44,ENAMEL],[708,557,3,47,ENAMEL],[702,557,6,4,ENAMEL],
		[706,637,9,23,TEAL],
	])


static func _arrival(s: Array) -> void:
	s.append_array([
		# Crane and boss above the landing floor. Hookable steel, two
		# side galleries and an uninterrupted free launch lane.
		[872,252,9,27,BEAM],[854,279,44,4,TEAL],[968,279,14,33,TEAL],
		[973,308,53,4,BEAM],[1152,254,39,51,SKIN],[1148,303,49,5,TEAL],
		[880,346,20,49,SKIN],[864,389,53,6,BEAM],[862,430,18,12,28],
		[1008,346,6,35,BEAM],[972,377,77,6,TEAL],[1066,405,26,5,BEAM],
		[1170,346,12,44,BEAM],[1148,385,67,5,BEAM],[1210,431,18,11,13],
		[984,450,13,14,TEAL],[980,461,21,4,BEAM],[1032,450,32,9,BEAM],
		[1041,459,5,17,TEAL],[1039,474,9,5,BEAM],[1162,481,36,6,TEAL],
		[1190,451,8,30,SKIN],[1198,534,9,16,28],[1207,540,10,10,29],
		# A salt fuse releases a haulable timber cable drum.
		[969,560,18,64,BEAM],[961,624,34,5,TEAL],
		[974,635,7,3,3],[974,638,7,1,106],
		[970,642,15,7,7],[972,640,11,11,7],[974,639,7,13,7],[976,651,3,1,BEAM],
		[977,652,1,1,BEAM],[970,645,15,1,BEAM],
		[873,558,12,46,TEAL],[849,602,49,6,BEAM],[846,648,34,12,13],
		[898,655,9,5,27],[1086,560,12,54,BEAM],[1086,611,46,5,TEAL],
		[1112,653,30,7,28],[1158,639,8,21,GLASS],
	])


static func _mill(s: Array) -> void:
	s.append_array([
		# Overhead flues; the hot rooms are recognizable even when their
		# task lights have been destroyed. The kiln trough has no roof.
		[1196,252,19,40,RUST],[1189,292,33,4,BEAM],[1369,252,20,47,RUST],
		[1389,289,53,6,RUST],[1500,256,19,49,SKIN],[1493,305,32,5,RUST],
		[1549,315,14,23,13],[1563,320,11,18,28],[1574,328,16,10,29],
		[1683,256,15,33,RUST],[1657,284,54,6,BEAM],
		[1383,348,12,56,BEAM],[1380,404,42,6,RUST],[1462,346,32,38,SKIN],
		[1472,384,53,6,RUST],[1588,372,36,5,RUST],[1641,372,77,5,RUST],[1574,396,50,5,TEAL],
		[1594,416,9,26,GLASS],[1610,426,17,16,31],[1672,406,11,36,13],
		[1286,449,12,47,RUST],[1282,493,41,6,RUST],[1308,545,49,20,1],
		[1311,545,43,16,LAVA],[1311,543,43,2,0],[1412,448,10,53,BEAM],
		[1412,501,24,6,RUST],[1432,450,36,22,SKIN],[1457,472,11,18,RUST],
		[1504,450,23,51,SKIN],[1490,501,49,5,RUST],
		[1580,489,93,5,RUST],[1667,450,11,44,BEAM],[1679,526,12,24,31],
		[1640,558,19,42,TEAL],[1640,600,78,7,BEAM],[1698,633,20,27,28],
		[1665,652,33,8,27],[1240,609,37,6,RUST],[1256,615,9,45,GLASS],
		[1306,644,21,16,31],
		# Sealed header. Its bottom valve retains a gallery pin on its
		# west lip. Loss of that cell severs the gallery's last joint.
		[1374,602,80,10,TEAL],[1388,612,6,72,BEAM],[1436,612,6,72,BEAM],
		[1394,617,42,66,3],[1394,680,9,4,TEAL],[1427,680,9,4,TEAL],
		[1403,680,24,3,3],[1442,562,12,73,RUST],[1454,628,63,7,BEAM],
		[1510,562,7,66,BEAM],[1542,577,32,33,GLASS],[1545,580,26,27,16],
	])


static func _wells(s: Array) -> void:
	s.append_array([
		[404,669,18,65,SKIN],[418,730,36,6,TEAL],[443,760,19,22,28],
		[546,669,6,51,BEAM],[518,720,66,6,TEAL],[589,718,19,6,TEAL],
		[649,669,18,47,BEAM],[646,715,35,7,TEAL],
		# Ballast. The liner has a vulnerable lower left service blank.
		# Water escapes to the utility floor if that blank is removed.
		[703,782,5,37,TEAL],[760,782,6,37,TEAL],[703,814,63,5,BEAM],
		[703,800,5,14,GLASS],[BALLAST[0],BALLAST[1],BALLAST[2],BALLAST[3],3],
		[706,669,19,57,SKIN],[703,725,47,5,TEAL],
		[906,670,10,41,BEAM],[902,708,30,5,TEAL],[966,670,8,58,BEAM],
		[961,727,56,6,TEAL],[1003,758,15,24,GLASS],[1018,767,14,15,28],
		[1110,745,31,5,BEAM],[1136,670,11,80,SKIN],[1125,771,23,11,29],
		[1266,669,33,56,SKIN],[1252,724,51,6,RUST],
		# The last intact bulkhead encloses Transit on all three sides.
		[1508,668,210,56,SKIN],[1500,717,218,7,BEAM],[1510,789,208,81,SKIN],
		[1501,798,9,72,TEAL],[1533,751,14,5,BEAM],[1546,724,8,32,BEAM],
		[1598,724,6,23,TEAL],[1590,743,23,4,BEAM],[1652,724,66,9,TEAL],
		[1700,733,18,49,BEAM],[1480,775,4,7,TEAL],[1352,763,5,19,TEAL],
		# Emergency utility crosscut, with an open chemical sump.
		[520,849,60,21,1],[523,849,54,17,SLUDGE],[820,793,20,38,SKIN],
		[807,830,51,4,TEAL],[957,850,17,20,13],[973,837,19,33,28],
		[1063,792,9,50,TEAL],[1190,791,7,35,BEAM],[1245,826,49,5,BEAM],
		[1282,793,12,33,TEAL],[1335,857,47,13,GLASS],[1382,844,19,26,28],
		[1420,793,18,40,SKIN],[1445,854,57,16,3],[1441,843,4,27,TEAL],
	])


static func changes() -> Dictionary:
	# Use the same registered extent and material plane encoding as the
	# Annex. Replace the entire hull, including the old off-camera rooms.
	var s := [[0,0,SIZE.x,SIZE.y,0]]
	_hull(s)
	_berths(s)
	_arrival(s)
	_mill(s)
	_wells(s)
	for gate: Array in VALVES: s.append(gate+[HARD])
	for unit: Dictionary in plant().units: s.append(Plan.stamp(unit))
	return {"version":1,"id":"pressure","based_on":"greenglass",
		"title":"Pressure District","about":"Cold Berths · Cinder Mill · Ballast Wells · Transit",
		"view":[870,415,320,180],"stamps":s}


static func _bridge(doc: Dictionary, box: Array, pin := "", name := "") -> void:
	var id := name if name!="" else "leaf-%d-%d" % [box[0],box[1]]
	doc.foreground.append({"id":id,"box":box,"material":62,"physical":pin!="",
		"joins":[pin] if pin!="" else [],"traversal":"drop"})


static func _structure() -> Dictionary:
	var doc := Structures.fresh()
	for deck: Array in FLOORS:
		for x: int in range(deck[0],deck[2]-6,64):
			doc.regions.append({"id":"hull-%d-%d" % [x,deck[1]],"box":[x,deck[1],7,deck[3]],"fixed":true})
	for box: Array in [[380,153,1350,13],[380,166,13,708],[1718,166,12,708],[1374,602,80,10],[1394,680,9,4],[984,450,13,9],
			[1388,612,6,72],[1508,668,210,55],[703,814,63,5],[968,279,14,33],
			[1066,405,26,5],[739,315,21,4],[451,310,11,5],[1574,396,50,5],
			[1542,577,32,33],[1240,609,37,6],[589,718,19,6],[1110,745,31,5],
			[1118,190,18,40],[610,194,117,34],[920,196,86,30],[1588,372,36,5],[751,493,29,8],
			[842,449,12,5],[1412,448,10,5],
			# Independent studs at the right rim, tray and service deck.
			[699,551,3,9],[684,609,5,5],[717,660,7,7]]:
		doc.regions.append({"id":"rib-%d-%d" % [box[0],box[1]],"box":box,"fixed":true})
	for lift: Array in LIFTS:
		var x: int = lift[0]
		var y: int = lift[1]
		var end: int = lift[2]
		var at: int = lift[4]
		var width: int = lift[5] if lift.size()>5 else 6
		if at>x: _bridge(doc,[x,y,at-x,2])
		if at+width<end: _bridge(doc,[at+width,y,end-at-width,2])
		doc.foreground.append({"id":"lift-%d-%d" % [x,y],"box":[at,y-12,width,lift[3]-y+12],
			"material":268,"physical":false,"joins":[],"traversal":"ladder"})
	doc.joins = [
		{"id":"gallery-pin","a":[1402,683],"b":[1403,683],"ma":62,"mb":58},
		{"id":"crane-pin","a":[984,458],"b":[984,459],"ma":62,"mb":62}]
	_bridge(doc,[1353,727,48,3],"gallery-pin","header-gallery")
	_bridge(doc,[959,497,49,3],"crane-pin","cargo-gallery")
	for leaf: Array in [[465,407,18,2],[742,488,23,2],[781,608,14,2],[814,609,32,2],
			[1167,714,19,2],[1438,713,29,2],[1281,613,20,2],[1427,392,19,2]]:
		_bridge(doc,leaf)
	return doc


static func dress(map: Dictionary) -> void:
	map.actors = [{"model":"acrobat","x":1030,"y":536},{"model":"cw_pure","x":996,"y":536}]
	map.deckwalker = Start.fresh(1)
	map.deckwalker.industry = Industry.fresh()
	map.deckwalker.industry.machines = plant()
	map.equipment = Equipment.empty_config()
	map.equipment.valves = VALVES.duplicate(true)
	map.equipment.drain = [710,812,46,2,12]
	map.equipment.pump = true
	map.equipment.supply = 128
	map.equipment.nozzle = [1462,735,17.0,1.5,3]
	map.route = []
	map.structures = _structure()
	Art.decorate(map,FLOORS,LIFTS)
