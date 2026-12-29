extends RefCounted
## One continuous Workbench canvas. All landmarks, light strips, gates and
## spillways are ordinary material. Nothing spawns, draws or ticks here.
const Setup = preload("res://scripts/workbench_setup.gd")
const EXTENT := Vector2i(8192, 512)
const STOPS := [
	["Beacon Field", Vector2i(460,256), "Drive right over the shallow steps. Erase the amber hatch beneath the runway to drain the sand."],
	["Ochre Exchange", Vector2i(1500,256), "Open one or both amber hopper floors. Watch rust and sand meet in the sorting pit."],
	["Highwater Arcade", Vector2i(2490,256), "Cut the amber sluice under the elevated canal. Follow the water through the arches."],
	["Signal Reach", Vector2i(3490,256), "Take the Inlet Runner east past the sunken trawler. Try reversing before the shoal."],
	["Leviathan Strand", Vector2i(4570,256), "Trace the great rib cage. Break the amber seal in the jaw to bury its teeth in sand."],
	["Cinder Kilns", Vector2i(5580,256), "Ignite the timber between the tall chimneys. Cut a firebreak before the second shed."],
	["Prism Hollow", Vector2i(6610,256), "Open the amber floor of the glacial pool to feed the crystal cavern."],
	["The Orrery", Vector2i(7640,256), "Release the dust at the hub. Try catching it with a hand-drawn funnel between the rings."],
]

# Named catalogue entries outside the short Workbench brush list.
const BRICK := 43
const SLATE := 49
const IRON := 50
const COPPER := 53
const PATINA := 54
const BLUE := 55 # Stained glass
const DEEP := 60 # Wet asphalt
const STEEL := 63
const NIGHT := 72 # Dark glass
const CYAN := 77
const PINK := 78
const AMBER := 79
const MOSS := 97
const LIGHT := 80
const GOLD := 118
const BRASS := 119

static func make(policy: PackedInt32Array) -> Dictionary:
	var setup := Setup.fresh(policy, EXTENT)
	setup.brush = 6
	var edits: Array = setup.edits
	_bed(edits)
	_runway(edits)
	_exchange(edits)
	_arcade(edits)
	_reach(edits)
	_strand(edits)
	_kilns(edits)
	_hollow(edits)
	_orrery(edits)
	return setup

static func _box(e: Array, x: int, y: int, w: int, h: int, m: int) -> void:
	e.append([x,y,w,h,m])

# Stair-stepped struts with filled knees, so a single-cell diagonal
# never pretends to be a watertight surface.
static func _line(e: Array, x: int, y: int, dx: int, dy: int, weight: int, m: int) -> void:
	var steps := maxi(1, ceili(float(mini(absi(dx),absi(dy)))/weight))
	var last := Vector2i(x,y)
	for i: int in range(1,steps + 1):
		var tip := Vector2i(x + roundi(float(i)*dx/steps), y + roundi(float(i)*dy/steps))
		_box(e,mini(last.x,tip.x),mini(last.y,tip.y),absi(tip.x-last.x)+weight,absi(tip.y-last.y)+weight,m)
		last = tip

static func _bed(e: Array) -> void:
	# Offset strata tie the districts together, including under open water.
	_box(e,0,460,8192,52,Setup.OBSIDIAN)
	for x: int in range(0,8192,32):
		var y := roundi(466 + 7*sin(x*0.013) + 4*cos(x*0.081))
		_box(e,x,y,32,508-y,Setup.BASALT)
		_box(e,x,y+7,32,3,SLATE)
		if x % 96 == 0: _box(e,x+4,y+13,20,3,COPPER)
		if x % 224 == 0: _box(e,x+4,y+18,8,3,GOLD)
	# A common maintenance conduit gives the long cutaway a continuous datum.
	_box(e,0,494,8192,10,IRON)
	_box(e,0,497,8192,2,STEEL)
	for x: int in range(22,8192,64):
		_box(e,x,493,5,12,Setup.METAL)
		_box(e,x+7,497,8,2,CYAN)

static func _rib(e: Array, x: int, y: int, w: int, h: int, material: int) -> void:
	_box(e,x,y,w,h,material)
	_box(e,x+2,y,2,h,Setup.METAL)
	_box(e,x-4,y,w+8,5,BRASS)
	_box(e,x-4,y+h-6,w+8,6,IRON)

static func _runway(e: Array) -> void:
	# A cantilevered control room and windsock leave the runway open to the east.
	_box(e,0,320,656,12,Setup.WALL)
	_box(e,0,332,656,132,DEEP)
	_box(e,28,205,62,115,SLATE)
	for y: int in range(218,308,22):
		_box(e,30,y,58,10,COPPER)
		_box(e,38,y,6,8,AMBER)
	_box(e,12,164,110,49,IRON)
	_box(e,6,156,122,8,Setup.MARBLE)
	_box(e,18,169,97,23,BLUE)
	for x: int in range(18,115,18):
		_box(e,x,169,3,24,STEEL)
		_box(e,x+4,171,10,3,CYAN)
	_box(e,8,198,120,5,BRASS)
	_box(e,30,105,4,51,Setup.METAL)
	_box(e,28,102,8,6,PINK)
	for i: int in 6:
		_box(e,34+10*i,110+i,10,16-i*2,BRICK if i%2 == 0 else LIGHT)
	for x: int in range(8,634,28):
		_box(e,x,325,17,3,LIGHT)
		_box(e,x,346,14,5,AMBER if x%56 == 8 else SLATE)
	# Section markers lit in sequence under the runway.
	for x: int in [163, 201, 239]:
		_line(e,x,383,14,12,4,BRASS)
		_line(e,x+14,395,-14,12,4,BRASS)
	for x: int in [570,596]:
		_box(e,x,375,13,69,STEEL)
		for y: int in range(381,440,13): _box(e,x,y,13,3,CYAN)
	# Sand trials beneath the hard deck.
	for x: int in range(44,636,100):
		_rib(e,x,360,10,105,SLATE)
		_line(e,x+7,362,82,88,4,IRON)
	_box(e,351,356,190,104,0)
	_box(e,351,356,190,38,Setup.SAND)
	_box(e,351,394,80,4,STEEL)
	_box(e,461,394,80,4,STEEL)
	_box(e,431,394,30,4,AMBER)
	_box(e,340,455,220,10,SLATE)
	# Four short risers and the return to flat. All tread is Hard Wall.
	for i: int in 9:
		var x := 656 + i*48
		var y := 320 - 3*mini(i+1,9-i)
		_box(e,x,y,48,465-y,Setup.BASALT)
		_box(e,x,y,48,10,Setup.WALL)
		_box(e,x+5,y+12,30,4,BRASS)
		_box(e,x+5,y+28,36,66,IRON)
		_box(e,x+8,y+32,25,55,DEEP)
		_box(e,x+10,y+35,4,31,STEEL)
		_box(e,x+5,y+103,36,4,CYAN)

static func _exchange(e: Array) -> void:
	_box(e,1088,320,128,146,SLATE)
	_box(e,1088,320,128,9,Setup.WALL)
	_box(e,1216,442,618,25,Setup.BASALT)
	_box(e,1834,352,216,116,SLATE)
	for x: int in [1144,1866]:
		_rib(e,x,150,22,210,BRICK)
		for y: int in range(168,318,20): _box(e,x+5,y,12,4,GOLD)
	_box(e,1120,137,800,16,IRON)
	_box(e,1120,137,800,4,BRASS)
	for x: int in range(1144,1890,44):
		_line(e,x,136,20,-21,4,COPPER)
		_line(e,x+20,115,20,21,4,COPPER)
	_box(e,1144,113,752,4,GOLD)
	for side: int in 2:
		var cx := 1370 + side*304
		var fill := Setup.SAND if side == 0 else Setup.RUST
		_box(e,cx-104,151,208,102,IRON)
		_box(e,cx-95,156,190,14,STEEL)
		_box(e,cx-95,170,190,83,fill)
		# Loose charges settle onto each approach ramp. Ribs carry the chutes.
		for k: int in [-1,1]:
			_box(e,cx+k*62-5,150,10,16,BRASS)
			_box(e,cx+k*62-4,154,8,6,CYAN)
		for j: int in 7:
			_box(e,cx-95,174+j*11,28 if j%3==0 else 12,2,IRON)
		for i: int in 11:
			var width := 104-i*8
			var y := 253+i*7
			_box(e,cx-width,y,width*2,7,COPPER)
			_box(e,cx-width+9,y,2*width-18,7,fill)
		_box(e,cx-24,330,48,6,IRON)
		_box(e,cx-15,330,30,6,AMBER)
		for k: int in [-1,1]:
			_rib(e,cx+104*k-5,153,10,99,BRASS)
			for y: int in range(187,245,14): _box(e,cx+104*k-5,y,10,3,LIGHT)
		var dir := 1 if side == 0 else -1
		for i: int in 3:
			var xx := cx + (i*52-43)*dir
			var yy := 356+i*22
			_box(e,xx,yy,8,442-yy,IRON)
			_line(e,xx,yy+6,35*dir,41,4,COPPER)
		_line(e,cx-50*dir,350,160*dir,69,7,STEEL)
		_line(e,cx-50*dir,355,160*dir,69,3,CYAN)
	for x: int in range(1230,1812,24): _box(e,x,448,12,4,BRASS)

static func _arch(e: Array, cx: int, top: int, half: int, depth: int) -> void:
	for i: int in 12:
		var width := maxi(5,roundi(half*sqrt(1.0-pow(1.0-(i+1)/12.0,2))))
		_box(e,cx-width,top+i*5,2*width,depth-i*5,0)
		for side: int in [-1,1]: _box(e,cx+side*(width+3)-3,top+i*5,6,5,Setup.MARBLE)

static func _arcade(e: Array) -> void:
	_box(e,2048,432,960,33,STEEL)
	_box(e,1996,267,892,165,PATINA)
	for x: int in range(2080,2880,146):
		_arch(e,x,278,58,154)
		_rib(e,x-77,332,10,102,STEEL)
	_box(e,1984,248,916,19,IRON)
	_box(e,1980,254,926,6,BRASS)
	_box(e,2000,261,888,3,CYAN)
	_box(e,2116,204,680,44,STEEL)
	_box(e,2126,204,660,44,Setup.WATER)
	_box(e,2354,248,36,30,AMBER)
	for x: int in [2048,2840]:
		# Turquoise lantern domes and narrow stained-glass ribs.
		_box(e,x-41,174,82,74,SLATE)
		for dx: int in [-28,-8,12]:
			_box(e,x+dx,190,15,53,BLUE)
			_box(e,x+dx,190,3,39,CYAN)
		for i: int in 11:
			var w := roundi(48*sqrt(1.0-pow(i/11.0,2)))
			_box(e,x-w,170-i*4,2*w,4,PATINA)
			_box(e,x-w+5,170-i*4,5,4,Setup.QUARTZ)
		_box(e,x-52,174,104,7,BRASS)
		_box(e,x-3,108,6,25,GOLD)
		_box(e,x-5,106,10,6,AMBER)
	for x: int in range(2160,2760,62): _box(e,x,250,5,11,LIGHT)
	_box(e,1990,382,12,50,STEEL)
	_box(e,2898,412,226,52,Setup.BASALT)
	# Flow-height marks on the pier, with a recessed spill basin.
	for y: int in range(355,426,9):
		_box(e,2430,y,10 if y%18==13 else 6,2,BRASS)
	_box(e,2306,412,12,20,Setup.MARBLE)
	_box(e,2428,412,12,20,Setup.MARBLE)
	# A physical breakwater separates the arcade and shore.
	for i: int in 12:
		_box(e,2898+i*16,380+i*3,16,36-i*3,PATINA)

static func _reach(e: Array) -> void:
	_box(e,3092,316,124,150,SLATE)
	_box(e,3216,330,1136,92,Setup.WATER)
	_box(e,3216,422,1136,44,Setup.BASALT)
	# Daymark with a shaded lee and open pilot's gallery.
	for i: int in 28:
		var half := 27+(i>>1)
		var y := 148+i*6
		_box(e,3150-half,y,half*2,6,Setup.MARBLE if i%10 < 5 else BRICK)
		_box(e,3150+half-6,y,6,6,Setup.METAL if i%10 < 5 else COPPER)
		if i%6 == 4: _box(e,3144,y-7,12,12,STEEL)
	_box(e,3107,143,86,7,IRON)
	_box(e,3125,116,50,27,AMBER)
	for x: int in range(3125,3176,12): _box(e,x,116,3,27,IRON)
	for i: int in 6: _box(e,3118+4*i,112-i*3,64-8*i,3,COPPER)
	_box(e,3148,85,4,14,LIGHT)
	_box(e,3190,313,121,6,Setup.OAK_TIMBER)
	for x: int in [3218,3294]:
		_box(e,x,304,6,10,IRON)
		_box(e,x-1,302,8,4,GOLD)
	for x: int in range(3224,3310,36): _box(e,x,308,5,65,Setup.OAK_TIMBER)
	# The submerged trawler's cutaway stays well below the launch lane.
	for i: int in 6:
		_box(e,3770+i*7,392+i*5,212-i*13,5,IRON if i%2==0 else COPPER)
	for x: int in range(3796,3956,20): _box(e,x,398,8,6,NIGHT)
	_box(e,3810,374,65,18,BRICK)
	_box(e,3804,370,77,4,IRON)
	for x: int in range(3814,3870,14): _box(e,x,378,10,8,BLUE)
	_line(e,3918,391,14,-31,4,Setup.WOOD)
	# A low reef and a stepped beach at the far shore.
	for i: int in 23:
		var y := 422 - roundi(52*sin(PI*i/23.0))
		if y < 422:
			_box(e,4032+i*6,y,6,422-y,SLATE)
			_box(e,4032+i*6,y,6,3,PATINA)
	for i: int in 18:
		_box(e,4172+10*i,411-5*i,10,11+5*i,Setup.ADOBE)
		_box(e,4172+10*i,407-5*i,10,4,Setup.ROCK_SALT)

static func _strand(e: Array) -> void:
	_box(e,4352,316,162,149,Setup.ADOBE)
	_box(e,4514,390,536,75,Setup.RAMMED_EARTH)
	_box(e,5050,320,100,146,BRICK)
	for x: int in range(4364,5140,32):
		var y := 405+roundi(9*sin(x*0.018))
		_box(e,x,y,29,6,COPPER)
		_box(e,x+4,y+13,11,3,BRASS)
	# Vertebrae and recurved ribs under an arched spine.
	for i: int in 32:
		var x := 4340+i*15
		var y := 284-roundi(69*sin(PI*i/32.0))
		_box(e,x,y,16,14,Setup.ROCK_SALT)
		_box(e,x+2,y+2,9,5,Setup.MARBLE)
		if i%2 == 0 and i > 1:
			var h := mini(292-y+i*2,113)
			_line(e,x,y+10,18,h,5,Setup.MARBLE)
			_line(e,x+18,y+10+h,-18,18,5,Setup.ROCK_SALT)
	_line(e,4340,284,-23,-56,9,Setup.MARBLE)
	_line(e,4340,284,-61,-15,8,Setup.ROCK_SALT)
	# Long mandible, contrasting eye socket, exposed sand-filled skull.
	for i: int in 13:
		_box(e,4806+i*4,276-i*4,220-i*10,6,Setup.ROCK_SALT)
	_box(e,4810,252,210,36,Setup.MARBLE)
	_box(e,4826,245,35,29,Setup.BASALT)
	_box(e,4834,249,17,16,Setup.OBSIDIAN)
	_box(e,4874,239,108,43,Setup.SAND)
	_box(e,4908,282,32,6,AMBER)
	_line(e,4806,279,9,75,12,Setup.MARBLE)
	_line(e,4814,351,200,-11,10,Setup.MARBLE)
	for i: int in 9:
		_box(e,4840+i*20,323-i,6,31,Setup.ROCK_SALT)
		_box(e,4841+i*20,316-i,4,7,Setup.MARBLE)
	# Two windswept palms rooted in the saltbank.
	for x: int in [4410,4490]:
		var y := 156 if x == 4410 else 199
		_line(e,x,313,23,y-313,8,Setup.OAK_TIMBER)
		for side: int in [-1,1]:
			_line(e,x+23,y,31*side,-22,7,MOSS)
			_line(e,x+23+31*side,y-22,33*side,7,7,PATINA)
			_line(e,x+23,y,35*side,-7,9,MOSS)
			_line(e,x+23+35*side,y-7,20*side,16,7,MOSS)
			_line(e,x+23,y,8*side,-34,5,PATINA)
		_box(e,x+19,y+4,8,7,COPPER)
		_box(e,x+28,y+7,7,6,BRASS)
	# A dig cut shows alternating pale salts and rusty subsoil.
	for x: int in range(4520,5020,42):
		_box(e,x,432,34,4,Setup.ROCK_SALT)
		_box(e,x+14,441,21,3,BRICK)

static func _kilns(e: Array) -> void:
	_box(e,5148,362,890,103,Setup.BASALT)
	_box(e,5148,362,890,10,IRON)
	for x: int in [5240,5890]:
		_box(e,x-38,190,76,172,IRON)
		_box(e,x-28,112,56,250,BRICK)
		_box(e,x-24,113,7,249,COPPER)
		_box(e,x-35,110,70,10,IRON)
		for y: int in range(129,331,33):
			_box(e,x-31,y,62,6,BRASS)
			_box(e,x+10,y+12,8,12,AMBER)
		for y: int in range(142,280,23):
			_box(e,x-17,y,14,6,IRON)
			_box(e,x-15,y+2,10,2,AMBER)
	# Sawtooth roofs and a real, narrow oak fire path between the dry stores.
	for x: int in [5318,5622]:
		_box(e,x,263,210,12,Setup.PINE_PLANKS)
		_box(e,x,259,210,4,BRICK)
		for i: int in 3:
			var xx := x+i*70
			_box(e,xx,226,8,37,Setup.OAK_TIMBER)
			_line(e,xx,222,65,36,5,COPPER)
			_line(e,xx,228,54,30,4,AMBER)
			for y: int in range(282,349,13):
				_box(e,xx+10,y,51,9,Setup.PINE_PLANKS)
				_box(e,xx+10,y,6,9,Setup.OAK_TIMBER)
		for j: int in 4: _box(e,x+68*j,273,7,89,Setup.WOOD)
	_box(e,5528,263,94,9,Setup.WOOD)
	for x: int in range(5534,5618,24): _box(e,x,265,7,4,AMBER)
	for x: int in range(5200,5970,112):
		_box(e,x,386,82,60,IRON)
		_box(e,x+5,392,72,48,Setup.OBSIDIAN)
		for i: int in 5:
			_box(e,x+13+i*12,402,5,26,BRICK)
			_box(e,x+13+i*12,414,5,14,AMBER)

static func _crystal(e: Array, x: int, y: int, width: int, h: int, lean: int, face: int) -> void:
	for i: int in 24:
		var dy := roundi(i*h/24.0)
		var dh := roundi((i+1)*h/24.0)-dy
		var mid := x + roundi(i*lean/24.0)
		var radius := maxi(4,roundi(width*minf(1.0,(24-i)/6.0)))
		_box(e,mid-radius,y-dy-dh,2*radius,dh,face)
		_box(e,mid-radius,y-dy-dh,radius,dh,Setup.FROSTED_GLASS)
		_box(e,mid-radius,y-dy-dh,3,dh,LIGHT)

static func _hollow(e: Array) -> void:
	_box(e,6038,438,1140,29,SLATE)
	_box(e,6038,316,252,126,STEEL)
	_box(e,6900,330,278,116,STEEL)
	for i: int in 16:
		var y := 324 + roundi(45*sin(i*0.91))
		_box(e,6010+15*i,y,15,438-y,SLATE)
		_box(e,6010+15*i,y,15,10,Setup.PACKED_SNOW)
	for i: int in 9:
		var x := 6092+i*26
		var h := 60+roundi(121*sin(PI*i/9))
		_crystal(e,x,346,17,h,9*i-38,BLUE if i%2==0 else CYAN)
	_box(e,6306,242,572,20,Setup.PACKED_SNOW)
	_box(e,6306,251,572,7,STEEL)
	_box(e,6306,202,572,40,Setup.FROSTED_GLASS)
	_box(e,6320,203,544,39,Setup.WATER)
	_box(e,6580,242,30,20,AMBER)
	for x: int in [6320,6840]:
		_rib(e,x,260,16,180,STEEL)
		_line(e,x+5,340,74 if x==6320 else -74,-74,6,Setup.PACKED_SNOW)
	for i: int in 15:
		var x := 6352+i*34
		if absi(x-6594)<38: continue
		var h := 24+roundi(48*absf(sin(i*1.32)))
		_crystal(e,x,442,13,h,12,STEEL)
		_line(e,x,262,-4,h>>1,6,Setup.FROSTED_GLASS)
	for i: int in 6:
		_crystal(e,6900+i*43,352,23,96+i*17,11*i,BLUE if i%2==0 else STEEL)

static func _orrery(e: Array) -> void:
	_box(e,7176,418,1016,47,IRON)
	for side: int in [-1,1]:
		for i: int in 8:
			var x := 7680 + side*(135+i*41)-21
			var h := 19 + i*9
			_box(e,x,418-h,42,h,SLATE)
			_box(e,x,418-h,42,4,BRASS)
		var tower := 7680 + side*358
		_rib(e,tower-30,189,60,220,SLATE)
		for dx: int in [-17,0,17]:
			_box(e,tower+dx-5,206,10,100,NIGHT)
			_box(e,tower+dx-4,208,4,80,BLUE)
		for i: int in 14:
			_box(e,tower-42+i*3,182-i*6,84-i*6,6,BRASS if i%3==0 else PATINA)
		_box(e,tower-3,90,6,17,CYAN)
		_line(e,tower,205,-side*210,38,7,COPPER)
		_line(e,7680+side*174,401,-side*94,-101,9,BRASS)
	# Concentric meridian arcs leave a gap down the centre for a real dust fall.
	for i: int in range(-30,31):
		var y := 231+i*4
		var half := roundi(150*sqrt(1.0-pow(i/31.0,2)))
		for side: int in [-1,1]:
			var x := 7680+side*half
			var thickness := 23 if absi(i)>=28 else 14
			_box(e,x-6,y,thickness,4,BRASS)
			_box(e,x,y,4,4,AMBER)
			_box(e,7680+side*roundi(half*0.55),y,8,4,PATINA)
			if i%5==0: _box(e,x-11,y,23,4,LIGHT)
	_box(e,7632,107,96,8,GOLD)
	_box(e,7677,91,6,22,GOLD)
	_box(e,7529,228,305,8,COPPER)
	for x: int in [7512,7828]:
		_box(e,x,221,22,22,Setup.MARBLE)
		_box(e,x+4,225,14,14,PINK)
	for i: int in range(-12,13):
		var w := roundi(63*sqrt(1-pow(i/13.0,2)))
		_box(e,7680-w,230+4*i,w*2,4,GOLD)
		_box(e,7686-w,230+4*i,w*2-12,4,Setup.DUST)
	_box(e,7650,176,60,6,BRASS)
	# Quarter ticks around the keeper's balance.
	for side: int in [-1,1]:
		for i: int in range(1,5):
			var x := 7680 + side*(90+i*10)
			_box(e,x,226-i,4,i*2+7,GOLD)
	_box(e,7652,282,56,6,BRASS)
	_box(e,7668,278,24,10,AMBER)
	# Open receiving bowl.
	_line(e,7570,378,68,35,5,GOLD)
	_line(e,7790,378,-68,35,5,GOLD)
	_box(e,7638,413,84,5,GOLD)
	for x: int in range(7208,8164,38): _box(e,x,438,15,5,CYAN)
