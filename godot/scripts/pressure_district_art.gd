extends RefCounted

# Fixed near details, recesses on Effects and an orbital backdrop. All of
# these become ordinary editable Strata rectangles in the authored start.
const Light = preload("res://scripts/light_fixtures.gd")
const BLACK := 324 | (133 << 16)
const SOOT := 62 | (119 << 16)
const STEEL := 62 | (5 << 16)
const SEAM := 62 | (6 << 16)
const EDGE := 62 | (7 << 16)
const BONE := 63 | (20 << 16)
const PIPE := 62 | (33 << 16)
const SHEET := 114 | (32 << 16)
const NIGHT := 63 | (30 << 16)
const RIB := 319 | (127 << 16)
const RUST := 62 | (121 << 16)
const TEAL := 62 | (120 << 16)
const COPPER := 53 | (47 << 16)
const BRASS := 119 | (42 << 16)
const STRIPE := 63 | (122 << 16)
const OXIDE := 63 | (19 << 16)
const HOT := 63 | (31 << 16)
const CYAN := 63 | (111 << 16)
const GLASS := 72 | (14 << 16)
const JADE := 72 | (35 << 16)
const PALE := 72 | (29 << 16)
const GOLD := 72 | (28 << 16)
const HONEY := 72 | (15 << 16)
const MOSS := 97 | (22 << 16)
const FERN := 97 | (23 << 16)


static func _corner(t: Array, x: int, y: int, w: int, h: int, cut: int, ink: int) -> void:
	t.append([x,y+cut,w,h-cut*2,ink])
	for i: int in cut:
		var width := w-2*(cut-i)
		t.append([x+cut-i,y+i,width,1,ink])
		t.append([x+cut-i,y+h-1-i,width,1,ink])


static func _disc(t: Array, x: int, y: int, r: int, ink: int) -> void:
	for i: int in range(-r,r+1):
		var w := floori(sqrt(float(r*r-i*i)))
		t.append([x-w,y+i,2*w+1,1,ink])


static func _bolt_ring(t: Array, x: int, y: int, r: int, count: int, ink: int) -> void:
	for i: int in count:
		var a := TAU*float(i)/count
		var dx := x+roundi(r*cos(a))
		var dy := y+roundi(r*sin(a))
		t.append_array([[dx-1,dy-1,3,3,BLACK],[dx,dy-1,1,2,ink]])


static func _cable(t: Array, x: int, y: int, span: int, sag: int, ink: int) -> void:
	# Compress horizontal runs. The upper and lower points remain
	# independent of the traversable and hookable surfaces in Play.
	var previous := y
	var first := 0
	for i: int in range(1,span+1):
		var u := float(i)/span
		var at := y+roundi(sag*4.0*u*(1.0-u))
		if at==previous and i<span: continue
		t.append([x+first,previous,i-first,1,ink])
		first = i
		previous = at


static func _riser(t: Array, x: int, y: int, h: int, width: int, ink: int) -> void:
	t.append_array([[x-2,y,width+4,h,BLACK],[x,y,width,h,ink],[x+1,y,1,h,SEAM],[x+width-2,y,1,h,SOOT]])
	for at: int in range(y+12,y+h-4,31):
		t.append_array([[x-2,at,width+4,5,STEEL],[x-1,at,width+2,1,SEAM],[x-2,at+4,width+4,1,BLACK],
			[x,at+1,1,2,EDGE],[x+width,at+2,1,1,RUST]])


static func _orbit(back: Array) -> void:
	# Night side with narrow bands of reflected daylight. The farther
	# docking truss slips across the portholes as the camera changes.
	back.append([0,0,2048,1024,NIGHT])
	var stars := RandomNumberGenerator.new()
	stars.seed = 1921303
	for i: int in 1250:
		var x := stars.randi_range(2,2045)
		var y := stars.randi_range(2,1021)
		back.append([x,y,1,1,PALE if i%7==0 else EDGE])
		if i%43==0:
			back.append_array([[x-1,y,3,1,EDGE],[x,y-1,1,3,EDGE],[x,y,1,1,PALE]])
	for origin: Array in [[1090,505,1],[1580,305,-1],[820,735,-1],[1604,756,1]]:
		var x: int = origin[0]
		var y: int = origin[1]
		var direction: int = origin[2]
		for b: int in range(-56,57,2):
			var h := 42+roundi(b*direction*0.34)-roundi(b*b/540.0)
			back.append_array([[x+b,y+43-h,2,h,TEAL],[x+b,y+41-h,2,3,CYAN],
				[x+b,y+41-h,2,1,PALE],[x+b,y+45-h,2,3,RIB]])
		for i: int in 34:
			var bx := stars.randi_range(-47,47)
			var by := y+roundi(0.34*direction*bx)+stars.randi_range(10,22)
			back.append([x+bx,by,stars.randi_range(2,5),1,GOLD if i%5==0 else EDGE])
		back.append_array([[x-35,y-36,6,78,BLACK],[x-28,y-37,2,78,STEEL],[x-47,y-20,52,3,STEEL],
			[x+3,y-23,5,10,SOOT],[x+5,y-22,1,1,GOLD],[x+12,y-18,14,1,SEAM]])


static func _shell(t: Array) -> void:
	t.append([379,151,1354,741,BLACK])
	# Recessed hull plating. Each panel uses a different rhythm of
	# latches, recesses and pipe collars, leaving gaps for set pieces.
	var rng := RandomNumberGenerator.new()
	rng.seed = 100409
	for y: int in [161,249,341,446,557,665,791]:
		var h := 82 if y==161 or y==249 or y==791 else 104
		if y==665: h=118
		var x := 384
		while x<1708:
			var w := rng.randi_range(36,89)
			var ink := [STEEL,SOOT,NIGHT,RIB,RUST if x>1250 else TEAL][rng.randi_range(0,4)] as int
			_corner(t,x,y,w-2,h,4,ink)
			t.append_array([[x+5,y+1,w-14,1,SEAM],[x+6,y+4,w-17,1,BLACK],
				[x+3,y+7,1,h-13,BLACK],[x+w-6,y+6,1,h-11,BLACK],[x+4,y+h-7,w-11,2,SOOT]])
			for j: int in range(y+12,y+h-7,17):
				t.append_array([[x+3,j,1,2,SEAM],[x+w-6,j,1,2,SEAM]])
			if w>54:
				var air := y+rng.randi_range(13,h-31)
				t.append([x+10,air,17,13,BLACK])
				for j: int in 5: t.append([x+11,air+2+j*2,15,1,SEAM if j==0 else STEEL])
			x += w
	for x: int in [393,437,522,604,681,764,879,942,1144,1226,1315,1387,1502,1576,1694]:
		_riser(t,x,164,711,10,PIPE if x<1200 else COPPER)
		_riser(t,x+14,164,714,4,RUST if x%3 else TEAL)


static func _oculus(t: Array, x: int, y: int, r: int, viewport: bool) -> void:
	_disc(t,x,y+2,r+2,BLACK)
	_disc(t,x,y,r+1,SEAM)
	_disc(t,x,y,r,STEEL)
	_disc(t,x,y,r-2,PIPE if viewport else BRASS)
	_disc(t,x,y,r-6,BLACK)
	_bolt_ring(t,x,y,r-4,16,EDGE)
	_disc(t,x,y,r-8,0 if viewport else RUST)
	if viewport:
		t.append_array([[x-r+3,y-3,6,6,SEAM],[x+r-8,y-3,6,6,SEAM],[x-3,y-r+2,6,6,TEAL],
			[x-6,y+r-8,12,6,STEEL],[x-3,y+r-6,6,1,PALE]])
		return
	# Swept impeller blades around a copper hub.
	for i: int in 10:
		for j: int in range(7,r-8):
			var a := TAU*i/10.0+0.016*j
			var bx := x+roundi(cos(a)*j)
			var by := y+roundi(sin(a)*j)
			t.append_array([[bx-2,by-2,4,4,SOOT],[bx-2,by-2,3,3,STEEL],[bx-2,by-2,2,1,COPPER]])
	_disc(t,x,y,9,BLACK)
	_disc(t,x,y,7,BRASS)
	_disc(t,x,y,5,SOOT)
	_disc(t,x,y,2,GOLD)


static func _sleeper(t: Array, x: int, y: int, light: int, skin: int) -> void:
	_corner(t,x,y,43,18,4,BLACK)
	_corner(t,x+1,y+1,41,15,4,skin)
	_corner(t,x+4,y+3,29,11,3,SOOT)
	_corner(t,x+6,y+4,26,9,3,light)
	# Rim and head-end duct. The green and amber slits belong to the
	# sealed pod. There are no occupant silhouettes in the glass.
	t.append_array([[x+9,y+4,18,1,SEAM],[x+7,y+7,1,3,EDGE],[x+8,y+11,14,1,TEAL],
		[x+23,y+6,2,7,STEEL],[x+25,y+6,1,7,SEAM],[x+34,y+4,5,9,BLACK],
		[x+35,y+4,3,1,GOLD if light==HONEY else PALE],[x+35,y+8,3,1,SEAM],
		[x+35,y+10,3,1,SEAM],[x+6,y+15,30,1,STEEL],[x+15,y+16,9,1,SEAM]])


static func _berth_bank(t: Array, x: int, y: int, cols: int, rows: int) -> void:
	var w := 45*cols+6
	var h := 20*rows+7
	t.append_array([[x-2,y-2,w+4,h+4,BLACK],[x,y,w,h,TEAL],[x,y,w,1,SEAM],
		[x+2,y+2,w-4,h-4,SOOT],[x+4,y+h-4,w-8,2,BLACK]])
	for i: int in cols:
		for j: int in rows:
			var n := (x+i*7+y+j*23)%11
			_sleeper(t,x+4+i*45,y+3+j*20,[GLASS,TEAL,JADE,GLASS,NIGHT,HONEY][n%6],SEAM if n<9 else EDGE)


static func _vessel(t: Array, x: int, y: int, w: int, h: int, skin: int, lens: int) -> void:
	# Rounded sidewall ribs, pressure glass and the joint flanges.
	_corner(t,x-1,y+2,w+3,h,8,BLACK)
	_corner(t,x,y,w,h,7,skin)
	t.append_array([[x+4,y+7,3,h-14,SEAM],[x+7,y+8,1,h-16,EDGE],
		[x+w-6,y+7,4,h-14,SOOT],[x+w-7,y+7,1,h-14,STEEL],
		[x+10,y-4,w-20,5,BRASS],[x+11,y-3,w-22,2,BLACK],
		[x+11,y+h-2,w-22,8,STEEL],[x+12,y+h-1,w-24,2,PIPE]])
	for yy: int in [y+8,y+h-14]:
		t.append_array([[x-2,yy,w+4,6,BLACK],[x-2,yy,w+4,4,PIPE],[x,yy,w,1,EDGE]])
		for bx: int in range(x+3,x+w-3,5): t.append([bx,yy+2,1,1,BLACK])
	var col := x+floori(w/2.0)-5
	t.append_array([[col,y+15,10,h-30,BLACK],[col+1,y+16,8,h-32,TEAL],[col+3,y+17,5,h-34,lens],
		[col+3,y+18,1,h-36,EDGE]])
	for at: int in range(y+20,y+h-18,6): t.append([col+6,at,2,1,STEEL])


static func _garden(t: Array, x: int, y: int, w: int, h: int) -> void:
	_corner(t,x,y,w,h,4,STEEL)
	t.append_array([[x+4,y+4,w-8,h-7,NIGHT],[x+5,y+5,w-10,2,PALE],[x+6,y+h-7,w-12,4,TEAL]])
	for dx: int in range(7,w-6,6):
		var top := y+9+(dx*67+x)%18
		t.append([x+dx,top,1,y+h-7-top,MOSS])
		for at: int in range(top,y+h-8,4):
			var dir := 2 if at%8<4 else -2
			t.append_array([[x+dx+dir-1,at,3,3,MOSS],[x+dx+dir,at,2,1,FERN]])
	for dx: int in range(18,w-6,20):
		t.append_array([[x+dx,y+4,2,h-7,BLACK],[x+dx,y+6,1,h-12,SEAM]])


static func _rooms(t: Array) -> void:
	for bay: Array in [[420,257,2,3],[529,257,3,3],[714,258,2,3],[855,267,2,2],
			[407,353,2,3],[544,355,3,3],[407,464,3,2],[724,459,2,3],[841,456,2,3],
			[969,466,2,3],[1136,459,2,2],[976,355,3,3],[464,687,2,2],[872,571,2,3],
			[514,174,1,3],[1384,353,2,3],[1110,260,2,3]]:
		_berth_bank(t,bay[0],bay[1],bay[2],bay[3])
	for bay: Array in [[436,585,105,53],[564,466,76,44],[658,263,55,61],[629,366,83,58],[885,182,154,48]]:
		_garden(t,bay[0],bay[1],bay[2],bay[3])
	for port: Array in [[1091,498,39],[1584,297,35],[817,732,39],[1604,754,31]]:
		_oculus(t,port[0],port[1],port[2],true)
	for rotor: Array in [[1318,486,36],[1373,301,30],[1021,723,43],[1461,602,35],[692,724,43],[475,735,29]]:
		_oculus(t,rotor[0],rotor[1],rotor[2],false)


static func _tanks(t: Array) -> void:
	for vessel: Array in [[431,172,44,64],[668,571,36,71],[723,571,44,71],[839,561,36,89],
			[1142,573,58,73],[1062,687,45,79],[604,694,42,66],[738,699,35,65],
			[918,686,41,84],[518,788,48,75],[574,788,40,75],[698,793,48,64],[859,798,39,65],
			[1210,264,42,61],[1249,263,36,68],[1297,355,56,72],[1358,356,30,59],
			[1414,451,38,78],[1454,451,54,78],[1510,451,32,78],[1557,474,50,59],
			[1634,451,54,76],[1532,256,36,60],[1244,554,51,91],[1303,554,37,91],
			[1380,559,68,99],[1462,666,30,86],[1314,672,36,75],[1356,672,36,75]]:
		var hot: bool = vessel[0]>1200
		_vessel(t,vessel[0],vessel[1],vessel[2],vessel[3],BRASS if hot else PIPE,
			HONEY if hot else GLASS)


static func _rail(t: Array, x: int, y: int, w: int, enamel: int) -> void:
	t.append_array([[x,y-11,w,2,SOOT],[x,y-11,w,1,enamel],[x,y-5,w,1,STEEL],[x,y-2,w,2,SOOT]])
	for at: int in range(x,x+w-1,18):
		t.append_array([[at,y-12,2,12,STEEL],[at,y-11,1,10,SEAM],[at,y-12,2,1,EDGE]])


static func _trim(t: Array, deck: Array) -> void:
	var x: int = deck[0]
	var w: int = deck[2]-x
	var y: int = deck[1]
	var d: int = deck[3]
	var ink := HOT if x>1200 else TEAL
	if (x+y)%4!=2: _rail(t,x+3,y,w-6,ink)
	t.append_array([[x,y+d,w,2,BLACK],[x,y+d+2,w,2,PIPE],[x+3,y+d+4,w-6,1,BLACK],
		[x+2,y-4,5,4,STEEL],[x+w-7,y-4,5,4,STEEL],[x+w-6,y-4,3,1,ink]])
	for at: int in range(x+6,x+w-6,25):
		t.append_array([[at,y+d,5,6,SOOT],[at,y+d+1,4,3,SEAM],[at+1,y+d+2,1,1,BLACK]])
	if w>=50:
		_cable(t,x+7,y+d+4,mini(67,w-12),6+(x%9),BLACK)
		_cable(t,x+9,y+d+4,mini(67,w-12),4+(x%9),STEEL)


static func _rack(t: Array, x: int, y: int, w: int, color: int) -> void:
	# Buried housings. The final three rows are the Metal frame in Play.
	_corner(t,x-2,y-24,w+4,24,3,BLACK)
	_corner(t,x,y-23,w,22,2,PIPE)
	t.append_array([[x+1,y-21,w-2,1,EDGE],[x+1,y-19,w-2,12,STEEL],
		[x+2,y-18,w-4,9,BLACK],[x+1,y-6,w-2,1,SOOT],[x+2,y-4,w-4,4,BLACK]])
	for at: int in range(x+3,x+w-4,6):
		t.append_array([[at,y-17,4,5,GLASS],[at+1,y-16,2,3,color],[at,y-11,3,1,SEAM],[at,y-8,4,1,BRASS]])


static func _pad(t: Array, x: int, y: int) -> void:
	for at: int in [x-20,x+15]:
		t.append_array([[at,y-13,5,13,BLACK],[at+1,y-10,3,10,STRIPE],[at,y-15,5,2,SEAM],
			[at+1,y-16,3,1,PALE],[at,y-1,5,1,BONE]])
	t.append_array([[x-15,y-3,30,3,SOOT],[x-14,y-3,28,1,CYAN],[x-6,y-3,12,1,BLACK]])


static func _gates(t: Array) -> void:
	# Mechanical tracks sit behind the sliding wall. The release
	# gallery is slung directly under its copper-capped header pin.
	for gate: Array in [[520,280,58],[1480,280,58],[1514,724,58],[458,216,30],[1544,216,30]]:
		var x: int = gate[0]
		var y: int = gate[1]
		var h: int = gate[2]
		t.append_array([[x-6,y,13,h,BLACK],[x-5,y,2,h,RUST],[x+4,y,2,h,RUST],
			[x-7,y,15,4,STRIPE],[x-7,y+h-4,15,4,STRIPE],[x-7,y+5,15,2,HOT]])
		for i: int in range(y+10,y+h-6,7):
			t.append_array([[x-5,i,2,3,BRASS],[x+4,i,2,3,BRASS]])
	for x: int in [1355,1397]:
		t.append_array([[x,683,2,44,BLACK],[x,683,1,44,COPPER],[x-2,723,6,4,STRIPE]])
	t.append_array([[1351,680,53,4,SOOT],[1353,678,49,2,SEAM],[1397,678,12,5,STRIPE],
		[968,465,1,32,COPPER],[998,465,1,32,COPPER],[963,462,39,3,STRIPE],
		[951,653,7,7,SEAM],[989,653,7,7,SEAM]])


static func _lintel(t: Array, x: int, y: int, span: int, color: int) -> void:
	t.append_array([[x-2,y,span+4,7,BLACK],[x-1,y,span+2,4,PIPE],[x+1,y+1,span-2,1,SEAM],
		[x+1,y+4,span-2,3,SOOT],[x+3,y+5,span-6,2,color],
		[x-2,y+2,3,6,STEEL],[x+span-1,y+2,3,6,STEEL]])
	for at: int in range(x+10,x+span-5,10): t.append([at,y+4,1,3,STEEL])


static func _install(t: Array, decks: Array, lifts: Array) -> void:
	for deck: Array in decks: _trim(t,deck)
	_gates(t)
	# Short paired collar lights distinguish a climbable opening from
	# the pipes and mullions on the same plane. Leave the rungs clear.
	for lift: Array in lifts:
		var width: int = lift[5] if lift.size()>5 else 6
		for x: int in [lift[4]-3,lift[4]+width]:
			t.append_array([[x,lift[1]-5,3,8,BLACK],[x,lift[1]-4,3,2,CYAN],[x+1,lift[1],1,3,PALE]])
	# Wide shoes for the loaded Helix, fasteners on the sump and two
	# recessed contact coils in the upper relay alcoves.
	t.append_array([[832,243,52,3,SOOT],[838,243,40,1,CYAN]])
	for x: int in [831,880]:
		t.append_array([[x,229,5,17,STEEL],[x+1,232,3,13,STRIPE],[x,228,5,1,PALE]])
	for x: int in [650,681]:
		t.append_array([[x,560,5,5,PIPE],[x,561,5,2,STRIPE],[x+2,564,1,1,BONE]])
	for x: int in [484,1514]:
		_corner(t,x-13,213,26,22,4,BLACK)
		_corner(t,x-11,215,22,18,4,COPPER)
		_corner(t,x-9,217,18,14,3,SOOT)
		for i: int in [-5,0,5]:
			t.append_array([[x+i-1,219,3,10,TEAL],[x+i,220,1,8,CYAN]])
	# Slewed docking booms, cast shadows and task strips.
	for lamp: Array in [[466,256,43,PALE],[423,395,24,PALE],[546,452,31,GOLD],[615,255,24,PALE],
			[709,560,47,PALE],[855,560,34,GOLD],[880,451,34,PALE],[953,451,28,GOLD],
			[1049,453,38,PALE],[1028,348,44,PALE],[1028,168,40,GOLD],[864,346,30,GOLD],
			[726,350,31,PALE],[469,169,29,GOLD],[1493,169,36,GOLD],[1450,256,34,PALE],
			[1179,456,38,GOLD],[1200,346,27,PALE],[1306,348,45,GOLD],[1492,451,33,GOLD],
			[1571,447,27,GOLD],[1627,559,36,PALE],[1274,559,31,GOLD],[1094,673,44,PALE],
			[1241,672,26,GOLD],[551,671,30,PALE],[783,670,30,PALE],[680,670,20,GOLD],
			[848,671,44,GOLD],[1381,684,38,PALE],[1630,724,44,PALE],[1380,795,54,GOLD]]:
		_lintel(t,lamp[0],lamp[1],lamp[2],lamp[3])
	for pad: Array in [[1086,550],[760,442],[1330,442],[872,782]]: _pad(t,pad[0],pad[1])
	for rack: Array in [[477,338,18,PALE],[1442,550,16,GOLD],[1467,550,33,GOLD],[1432,782,16,PALE],
			[780,782,17,PALE],[506,246,13,GOLD],[1481,246,13,GOLD],[436,246,13,PALE],
			[1554,246,13,PALE],[1645,550,15,GOLD],[593,550,15,GOLD],[549,782,15,PALE]]:
		_rack(t,rack[0],rack[1],rack[2],rack[3])
	# The vulnerable glass feedthrough and cross-drain are picked out
	# by the same fastener plates used by the physical gate casings.
	t.append_array([[538,419,22,7,BLACK],[539,420,20,5,STRIPE],[544,418,10,1,PALE],
		[697,798,6,16,BLACK],[698,798,4,3,STRIPE],[698,810,4,4,STRIPE],
		[708,818,52,4,PIPE],[718,821,3,13,SEAM],[746,821,3,13,SEAM]])


static func _lights() -> Array:
	var result := []
	# The two mounted lights immediately beside the gate cells depend on
	# their actual support. The cold light inside Transit survives either cut.
	for spec: Array in [
		["Arrival flood",1052,463,"b6fafa",90.0,145.0,164,1.7,"strip","none"],
		["Cargo hoist",974,464,"ffc48a",72.0,78.0,121,1.8,"projector","bars"],
		["Cold Berths",481,264,"8df8ff",75.0,136.0,158,1.7,"strip","none"],
		["Condenser",618,454,"c4fc89",70.0,83.0,151,1.5,"projector","caustic"],
		["Upper duct",765,349,"8bddeb",89.0,121.0,128,1.6,"spot","none"],
		["Cinder Mill",1465,492,"ffb766",68.0,128.0,141,2.0,"strip","none"],
		["Kiln rake",1339,407,"ff7247",106.0,60.0,162,2.5,"projector","fan"],
		["Ballast intake",786,674,"6bedff",102.0,111.0,176,2.2,"projector","caustic"],
		["Transfer crane",982,573,"ffd897",93.0,98.0,126,1.4,"spot","none"],
		["Spill lamp",1415,684,"83efff",90.0,105.0,142,2.7,"spot","none"],
		["Interlock",1513,749,"ff6233",174.0,154.0,97,2.8,"spot","none"],
		["Transit",1652,735,"bcf5ff",140.0,120.0,210,2.0,"projector","grid"],
	]:
		var lamp := Light.fresh(spec[8],Vector2(spec[1],spec[2]))
		lamp.merge({"name":spec[0],"colour":spec[3],"aim":spec[4],"spread":spec[5],
			"reach":spec[6],"strength":spec[7],"pattern":spec[9],"length":38.0,
			"drift":0.22 if spec[9] in ["fan","caustic"] else 0.0,"mounted":spec[0] in ["Spill lamp","Interlock"]},true)
		result.append(lamp)
	return result


static func decorate(map: Dictionary, decks: Array, lifts: Array) -> void:
	map.planes = {"scripted":[],"effects":[],"background":[]}
	_orbit(map.planes.background)
	_shell(map.planes.effects)
	_rooms(map.planes.effects)
	_tanks(map.planes.effects)
	_install(map.planes.scripted,decks,lifts)
	map.fog = 0.18
	map.parallax = 0.075
	map.depths = {"effects":0.08,"background":0.35}
	map.lights = _lights()
	# Cold and deep where the sleepers lie, hot dust at the mill, spray over the ballast, hard light at the lock.
	map.air = {"version":1,"preset":"industrial","values":{"area":1.15,"air":0.62,"depth":0.7,"rim":0.85},"zones":[
		{"box":[393,246,262,304],"edge":110.0,"preset":"recess","values":{"area":1.1,"depth":0.85,"tint_r":0.06,"tint_g":0.12,"tint_b":0.17}},
		{"box":[1290,442,428,218],"edge":120.0,"preset":"steam","values":{"air":0.95,"area":1.25,"tint_r":0.19,"tint_g":0.13,"tint_b":0.10}},
		{"box":[600,660,360,210],"edge":110.0,"preset":"steam","values":{"air":1.05,"tint_r":0.09,"tint_g":0.16,"tint_b":0.19}},
		{"box":[1470,690,248,180],"edge":90.0,"preset":"containment","values":{"area":1.2}}]}
	map.lighting.merge({"ambient":0.46,"shadow":0.77,"bloom":0.31,"shafts":0.66},true)
