extends RefCounted
## Cableworks. Dimensions in Play cells, with the suspended lengths measured
## down from the underside of each rail. All load paths are drawn on Play.
## The cable drums, idlers and inspection lamps behind them are scenery.

const EXTENT := Vector2i(1024, 640)
const SPAWN := Vector2(150, 216)
const STEEL := 62
const PAINT := 63
const CONCRETE := 58
const AMBER := 79
const CYAN := 77
const COPPER := 53
const COOL := Color("7ad5ff")
const WARM := Color("ffa460")


static func build(kit: RefCounted) -> void:
	kit.play(0,606,EXTENT.x,34,40,17)
	kit.play(0,602,EXTENT.x,4,CONCRETE,52)
	_pier(kit,6,64,538,12)
	_skyline(kit)
	_comparison(kit)
	_headstocks(kit)
	_balance_press(kit)
	_drawing_hall(kit)
	_splice_pit(kit)
	_wet_winder(kit)


static func _comparison(k: RefCounted) -> void:
	# The apprentice hoist. The deck and the joist have independent posts,
	# so taking out the pulley doesn't collapse either recovery surface.
	_pier(k,106,230,141,14)
	_pier(k,298,221,235,14)
	_deck(k,18,230,148)
	_deck(k,258,221,67)
	_deck(k,118,284,184)
	_rail(k,16,76,106)
	_pier(k,108,76,121,14)
	_rail(k,108,158,170)
	# The first bend is a real square lip. The rightward cast to the load
	# travels below it. A cast just to its left can wrap under it.
	k.play(192,158,10,18,STEEL,6)
	k.play(192,173,10,3,STEEL,7)
	k.play(195,171,4,2,CYAN)
	_hang(k,228,158,202,30,8)
	# A short 23-cell maintenance throat opens onto a 154-cell shaft.
	k.play(72,197,50,10,STEEL,5)
	k.play(72,204,50,3,STEEL,7)
	k.play(78,207,6,2,STEEL,7)
	k.play(87,228,5,2,STEEL,44)
	k.play(72,199,5,2,CYAN)
	# Wet loam in the catch deck. A Seed Pod can find the Water directly.
	k.play(166,284,40,12,CONCRETE,39)
	k.play(168,284,36,3,3)
	k.play(168,287,36,6,214,58)
	for x: int in [164,204]:
		k.play(x,281,4,5,63,43)
		k.play(x,281,4,1,97,23)
		k.rear(x,273,4,8,97)
		k.rear(x-2,275,8,3,97)
	# Inside the bay the cable race is set behind the pilot and the moving
	# line. No imitation cross-braces cut through the player's swing.
	for x: int in [34,94,140,254,293]:
		k.rear(x,76,9,208,50,"effects")
		k.rear(x+2,76,2,208,49,"effects")
	for x: int in [124,253]:
		_window(k,x,180,3,2)
	_drum(k,57,132,19)
	_drum(k,157,111,26)
	for x: int in [34,77]: k.rear(x,82,2,141,68)
	k.rear(45,225,56,2,69)
	_drum(k,228,145,11)
	k.light(149,162,116,COOL,1.2)
	k.light(250,165,117,WARM,1.3)
	k.light(44,88,123,WARM,0.8)


static func _pier(k: RefCounted, x: int, y: int, h: int, w: int) -> void:
	k.play(x,y,w,h,CONCRETE,4)
	k.play(x,y,2,h,STEEL,5)
	k.play(x+w-2,y,2,h,STEEL,6)
	for at: int in range(y+12,y+h-4,36):
		k.play(x,at,w,4,STEEL,45)


static func _deck(k: RefCounted, x: int, y: int, w: int) -> void:
	k.play(x,y,w,10,STEEL,5)
	k.play(x,y,w,3,STEEL,44)
	k.play(x,y,w,1,STEEL,7)
	k.play(x,y+8,w,2,STEEL,6)
	for edge: int in [x,x+w-6]: k.play(edge,y+2,6,3,CYAN)
	for at: int in range(x+10,x+w-8,12):
		k.play(at,y+4,3,3,STEEL,7)


static func _rail(k: RefCounted, x: int, y: int, w: int) -> void:
	k.play(x,y-14,w,14,STEEL,5)
	k.play(x,y-14,w,3,STEEL,44)
	k.play(x,y-3,w,3,STEEL,7)
	for at: int in range(x+5,x+w-5,18):
		k.play(at,y-11,3,8,STEEL,6)
		k.play(at,y-8,3,2,CYAN)


static func _hang(k: RefCounted, x: int, rail: int, top: int, w: int, h: int) -> void:
	_neck(k,x,rail,top)
	var left := x-floori(w*0.5)
	k.play(left,top,w,h,PAINT,19)
	k.play(left,top,w,2,COPPER,47)
	k.play(left,top+h-2,w,2,65)
	for at: int in [left+2,left+w-5]:
		k.play(at,top,3,h,119,49)


static func _drum(k: RefCounted, x: int, y: int, r: int) -> void:
	# Turned rims with staggered bolt holes and a stepped cross-shaped hub.
	for ring: Array in [[r,50],[r-2,65],[r-4,52],[r-5,50]]:
		var radius: int = ring[0]
		for row: int in range(-radius,radius):
			var half := roundi(sqrt(radius*radius-pow(row+0.5,2.0)))
			k.rear(x-half,y+row,2*half,1,ring[1])
	for dir: Vector2i in [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]:
		var bolt := Vector2i(x,y)+dir*(r-4)
		k.rear(bolt.x-1,bolt.y-1,2,2,119)
	k.rear(x-r+4,y-2,2*r-8,4,65)
	k.rear(x-2,y-r+4,4,2*r-8,65)
	k.rear(x-5,y-5,10,10,52)
	k.rear(x-3,y-3,6,6,50)
	k.rear(x-1,y-1,2,2,119)


static func _window(k: RefCounted, x: int, y: int, cols: int, rows: int) -> void:
	k.rear(x-2,y-2,cols*9+2,rows*11+2,50,"effects")
	for i: int in cols:
		for j: int in rows:
			var glass := 72 if (i*2+j+x)%5 != 0 else 52
			k.rear(x+i*9,y+j*11,7,9,glass,"effects")
			k.rear(x+i*9,y+j*11,7,1,51,"effects")


static func _neck(k: RefCounted, x: int, rail: int, top: int) -> void:
	# A single load-bearing neck. The brightly marked collar is 16 cells
	# above the load, outside the normal 14-cell Workbench blast radius.
	k.play(x-6,rail,12,5,STEEL,6)
	k.play(x-2,rail+5,4,top-rail-5,PAINT,31)
	k.play(x-4,top-19,8,6,AMBER)
	k.play(x-2,top-18,4,4,PAINT,31)
	k.play(x-5,top-4,10,4,COPPER,47)


static func _skyline(k: RefCounted) -> void:
	# Old furnace stacks behind the north wall. Keep these well back.
	# A distant chimney mustn't read as a catch.
	k.rear(0,122,1024,518,50,"background")
	for j: int in 17:
		var x := j*60
		var y := 55+(j*43)%61
		k.rear(x,y,55,250,49,"background")
		for i: int in 6:
			k.rear(x+i*8,y-i*3,8,i*3+4,49,"background")
			k.rear(x+i*8,y-i*3,8,2,51,"background")
		for row: int in 6:
			for col: int in 5:
				var pane := 51 if (j*3+row+col*7)%11 else 52
				k.rear(x+4+col*10,y+9+row*18,6,12,pane,"background")
	for x: int in [104,145,458,732,778,952]:
		var y := 19+x%37
		k.rear(x,y,21,204,50,"background")
		k.rear(x+3,y,3,204,49,"background")
		for i: int in 3: k.rear(x-2,y+i*14,25,5,65,"background")
		k.rear(x-1,y-3,3,3,52,"background")


static func _headstocks(k: RefCounted) -> void:
	# The winding gallery above the small hoist.
	_deck(k,108,54,92)
	_deck(k,232,100,62)
	_pier(k,264,110,34,12)
	_cable(k,Vector2i(157,85),Vector2i(277,65),16)
	_cable(k,Vector2i(157,137),Vector2i(277,99),16)
	_drum(k,277,82,17)
	_window(k,56,40,6,2)
	_pier(k,408,68,176,16)
	_rail(k,358,68,97)
	_deck(k,393,137,31)
	_deck(k,309,282,60)
	_rail(k,274,361,123)
	_hang(k,364,68,127,23,35)
	_drum(k,364,59,14)
	# A winch socket below the eaves, just inside stock casting range of
	# the east end of the bay. A much smaller catch than the fixed rail.
	k.play(377,196,31,5,STEEL,7)
	k.play(377,201,6,6,STEEL,6)
	k.play(377,202,6,2,CYAN)
	_window(k,308,159,6,3)
	_truss(k,311,302,6)
	k.light(337,120,160,COOL,1.0)


static func _balance_press(k: RefCounted) -> void:
	# One broad plate, two bridles. Cutting a single bridle leaves a hold.
	# Cut both and the plate can sit across the pit or seesaw on its nose.
	_rail(k,420,105,264)
	_deck(k,403,234,100)
	_deck(k,601,234,105)
	_pier(k,656,105,236,16)
	_rail(k,478,352,194)
	_pier(k,547,234,104,10)
	k.play(546,229,12,5,119,49)
	k.play(549,226,6,3,STEEL,7)
	for x: int in [541,563]:
		_neck(k,x,105,171)
		_drum(k,x,94,10)
	k.play(492,171,120,12,PAINT,19)
	k.play(492,171,120,2,COPPER,47)
	k.play(492,181,120,2,65)
	for x: int in range(497,612,17):
		k.play(x,171,3,12,119,49)
	for x: int in [437,612]:
		_window(k,x,120,4,3)
	_truss(k,425,76,12)
	_drum(k,500,293,35)
	_cable(k,Vector2i(500,258),Vector2i(612,274),5)
	_cable(k,Vector2i(500,328),Vector2i(612,316),5)
	_drum(k,612,295,21)
	k.light(521,110,164,WARM,1.25)


static func _drawing_hall(k: RefCounted) -> void:
	# Three different loads over the drawbench. One light keeper, a square
	# die and a great coil. Each has its own clear drop to a different seat.
	_pier(k,996,58,544,20)
	_rail(k,711,83,295)
	_truss(k,714,52,13)
	_cable(k,Vector2i(729,38),Vector2i(953,36),19)
	for x: int in [729,953]: _drum(k,x,52,16)
	for load: Array in [[744,121,28,6],[808,157,28,26],[922,139,74,38]]:
		_hang(k,load[0],83,load[1],load[2],load[3])
		_drum(k,load[0],77,12)
	# Copper tube wound round an actual hollow aperture. A hit on its rim
	# and a hit through the middle do very different things.
	k.play(896,145,52,26,COPPER,47)
	k.play(908,150,28,16,0)
	for x: int in [889,949]: k.play(x,142,6,32,119,49)
	_deck(k,719,212,70)
	_pier(k,733,222,82,14)
	_deck(k,825,256,58)
	_pier(k,850,266,38,12)
	_deck(k,931,217,65)
	_rail(k,696,318,204)
	k.play(681,304,15,12,PAINT,31)
	k.play(672,304,9,12,AMBER)
	_window(k,769,102,6,3)
	_window(k,951,93,5,3)
	_drum(k,882,204,24)
	_cable(k,Vector2i(882,180),Vector2i(731,149),8)
	_cable(k,Vector2i(882,228),Vector2i(731,187),8)
	_drum(k,731,168,19)
	k.light(773,90,159,COOL,1.0)
	k.light(866,116,180,WARM,1.1)


static func _splice_pit(k: RefCounted) -> void:
	# Shunt rail, a bank shot under the return lip and a second hanging
	# gate behind a service chase. The chase is open on the left.
	_deck(k,694,468,131)
	_pier(k,785,478,124,15)
	_deck(k,869,451,127)
	k.play(842,318,16,49,STEEL,5)
	k.play(814,360,44,7,STEEL,7)
	k.play(814,361,6,3,CYAN)
	_hang(k,793,318,400,40,14)
	_hang(k,877,318,389,25,19)
	k.play(928,461,10,63,CONCRETE,4)
	k.play(862,509,66,15,CONCRETE,1)
	k.play(890,495,38,14,STEEL,45)
	_hang(k,961,461,552,60,22)
	k.play(800,539,108,25,CONCRETE,4)
	k.play(825,564,21,38,STEEL,5)
	k.play(800,531,63,8,STEEL,7)
	_window(k,942,346,5,6)
	_window(k,864,531,6,2)
	_truss(k,699,449,6)
	_drum(k,719,385,43)
	k.light(880,330,138,WARM,1.25)
	k.light(912,536,115,COOL,1.1)
	# West of the shunt rail there is room for a full arc. Two independent
	# anchor teeth, then an open return over the sump.
	_pier(k,419,456,146,20)
	_deck(k,350,450,119)
	_rail(k,294,456,68)
	_rail(k,591,413,145)
	_pier(k,664,352,250,16)
	_hang(k,510,352,419,25,20)
	_hang(k,637,413,469,22,9)
	_deck(k,463,546,74)
	_pier(k,503,556,46,14)
	# Service saddle in the drawbench pit. The small casting can come off
	# its one riser, slide into the gap or hang below the edge of the walk.
	# Everything including the side seat is an ordinary cuttable Play cell.
	k.play(484,481,4,65,STEEL,6)
	k.play(483,490,6,5,AMBER)
	k.play(474,474,24,7,PAINT,19)
	k.play(474,479,24,2,COPPER,47)
	k.play(483,471,6,3,STEEL,7)
	k.play(485,471,2,1,AMBER)
	for x: int in [476,493]: k.play(x,474,3,7,119,49)
	k.play(437,546,9,8,STEEL,6)
	k.play(437,546,9,2,STEEL,44)
	k.play(443,548,3,2,CYAN)
	_drum(k,448,491,16)
	_cable(k,Vector2i(448,475),Vector2i(481,459),5)
	_deck(k,574,521,106)
	_drum(k,576,444,47)
	_drum(k,466,401,20)
	_cable(k,Vector2i(466,381),Vector2i(576,397),6)
	_cable(k,Vector2i(466,421),Vector2i(576,491),6)
	_truss(k,477,321,8)
	k.light(544,362,192,COOL,1.1)


static func _wet_winder(k: RefCounted) -> void:
	# Abandoned greenhouse beneath the hoist. A process tank hangs by one
	# orange eye. Its contents are native Water, even while it falls.
	_rail(k,18,371,134)
	_hang(k,191,294,355,55,39)
	k.play(170,360,42,27,0)
	k.play(170,363,42,24,3)
	_deck(k,18,482,92)
	_deck(k,196,453,102)
	# Less than a normal cast below the comparison landing, an orange
	# inspection hatch exposes the old tank to a close downward cut.
	k.play(259,284,26,10,PAINT,31)
	for at: int in [259,281]: k.play(at,284,4,10,AMBER)
	_pier(k,246,463,139,14)
	_deck(k,113,551,83)
	k.play(18,595,228,7,214,58)
	k.play(18,587,228,8,3)
	_pier(k,137,561,41,13)
	for x: int in [21,29,62,181,223]:
		k.play(x,582,4,20,97,38)
		k.play(x-2,578,9,5,97,23)
	_drum(k,64,426,33)
	_drum(k,199,519,26)
	_cable(k,Vector2i(64,393),Vector2i(199,493),9)
	_cable(k,Vector2i(64,459),Vector2i(199,545),9)
	_window(k,39,283,6,6)
	_window(k,193,320,9,5)
	_window(k,28,511,7,3)
	k.light(179,402,205,Color("83ffbe"),1.2)


static func _cable(k: RefCounted, a: Vector2i, b: Vector2i, sag: int) -> void:
	# Group consecutive cells into rows to keep the layer easy to edit.
	var from := a.x
	var row := a.y
	for x: int in range(a.x+1,b.x+2):
		var t := float(x-a.x)/(b.x-a.x)
		var at := roundi(lerpf(a.y,b.y,t) + 4*sag*t*(1.0-t))
		if at == row and x <= b.x: continue
		k.rear(from,row,x-from+1,3,50)
		k.rear(from,row,x-from,1,52)
		from = x
		row = at


static func _truss(k: RefCounted, x: int, y: int, bays: int) -> void:
	k.rear(x,y,bays*20,3,50)
	k.rear(x,y+14,bays*20,3,50)
	for i: int in bays:
		var at := x+i*20
		for j: int in 10:
			var step := roundi(j*1.4)
			k.rear(at+j*2,y+(step if i%2 == 0 else 13-step),3,4,51)
		k.rear(at-1,y+(0 if i%2 == 0 else 13),4,4,52)
