extends RefCounted

# Finite ordinary Workbench starts. Every object is an authored rectangle;
# existing native compact-state kernels supply all motion, chemistry and life.
const Setup = preload("res://scripts/workbench_setup.gd")
const IDS := ["material-industrial-bench", "material-programmable-garden",
	"material-living-terrarium", "material-mixed-playground"]

static func create(id: String, policy: PackedInt32Array) -> Dictionary:
	if id not in IDS: return {}
	var data := Setup.fresh(policy,Vector2i(1024,512))
	data.material = Setup.SAND
	data.brush = 2
	var edits: Array = data.edits
	_frame(edits,79 if id == IDS[0] else 78 if id == IDS[2] else 77)
	match id:
		"material-industrial-bench": _foundry(edits)
		"material-programmable-garden": _programmable(edits)
		"material-living-terrarium": _terrarium(edits)
		"material-mixed-playground": _mixed(edits)
	return data

static func _r(e: Array, x: int, y: int, w: int, h: int, m: int) -> void:
	if w > 0 and h > 0: e.append([x,y,w,h,m])

static func _tray(e: Array, x: int, y: int, w: int, h: int, m: int = 58) -> void:
	_r(e,x,y,4,h,m)
	_r(e,x+w-4,y,4,h,m)
	_r(e,x,y+h-4,w,4,m)

static func _frame(e: Array, accent: int) -> void:
	e.append_array([[8,8,1008,4,62],[8,12,4,492,62],[1012,12,4,492,62],
		[8,500,1008,4,62],[16,16,992,2,accent],[16,490,992,6,100]])

static func _trellis(e: Array, x: int, y: int, w: int, h: int) -> void:
	for px: int in range(x,x+w,18): _r(e,px,y,1,h,82)
	for py: int in range(y,y+h,24):
		_r(e,x,py,w,1,82)
		# Clear a growing lane beside each vertical attachment bar. A solid
		# cross-rail would correctly exhaust a climber after two cells.
		for px: int in range(x,x+w,18): _r(e,px+1,py,3,1,0)

static func _foundry(e: Array) -> void:
	# Sealed buoyancy pair: pale fuel rises; violet vapour settles and expires.
	for x: int in [28,188]:
		_tray(e,x,40,144,172,71)
		_r(e,x,40,144,4,71)
		_r(e,x+5,212,134,3,79)
	e.append_array([[44,150,112,28,132],[204,66,112,28,133]])
	# Identical drops; the right dish has a cured contact seed.
	for x: int in [356,516]:
		_tray(e,x,126,144,86)
		_r(e,x+42,72,60,28,135)
	_r(e,522,202,132,6,136)
	_tray(e,684,94,142,118)
	e.append_array([[690,180,130,28,137],[706,126,96,26,16]])
	_tray(e,852,110,144,102)
	e.append_array([[870,156,106,48,138],[912,145,16,10,34],[860,207,128,1,53],
		[22,234,980,6,62],[22,241,980,2,76]])
	# Cold isolated pockets cannot mutually heat; the retained hot pool can.
	for index: int in range(12):
		var x := 38 + index*24
		_tray(e,x,284,14,26,131)
		_r(e,x+5,305,1,1,36)
	_tray(e,38,354,284,112,131)
	e.append_array([[46,424,268,34,8],[72,410,216,12,36]])
	_tray(e,356,270,144,196,71)
	e.append_array([[356,270,144,4,71],[374,390,108,44,22]])
	for row: Array in [[516,29],[684,32],[852,134]]:
		_tray(e,row[0],342,144,124)
		_r(e,row[0]+14,408,116,44,row[1])
	_r(e,350,478,650,6,81)
	for x: int in range(358,994,36): _r(e,x,468,3,10,50)

static func _programmable(e: Array) -> void:
	# Finite feed-backed architecture with a local inhibitor stop.
	_tray(e,28,180,282,50)
	_r(e,34,216,270,10,139)
	for x: int in range(48,300,28): _r(e,x,215,1,1,141)
	_r(e,178,140,2,76,148)
	for index: int in range(4):
		var x := 350+index*28
		e.append_array([[x,200,14,4,62],[x,190,4,10,62],[x+4,199,1,1,142],[x+5,198,2,2,139]])
		if index == 3: _r(e,x+3,198,1,1,148)
	# Four feed-backed repair slits and a feed-free control.
	for index: int in range(5):
		var x := 514+index*26
		e.append_array([[x,192,17,12,62],[x+8,192,1,10,0],[x+8,201,1,1,144]])
		if index < 4: _r(e,x+8,199,1,2,139)
	_tray(e,694,48,302,182,131)
	e.append_array([[702,180,286,42,87],[718,168,260,12,142],[760,158,18,8,149],
		[698,52,2,174,148],[990,52,2,174,148],[704,224,284,2,140],[26,248,972,4,62]])
	# Forked excitable wire and an inhibited branch; finite PulseCell fuel.
	e.append_array([[44,320,1,1,147],[45,320,240,1,146],[140,300,1,20,146],
		[140,300,144,1,146],[216,299,1,1,148],[40,338,252,3,77]])
	# Erase the right inhibitor after a wave has started to explore circulation.
	for x: int in [350,518]:
		e.append_array([[x,292,96,1,146],[x,388,97,1,146],[x,293,1,95,146],
			[x+96,292,1,96,146],[x-1,292,1,1,147]])
	e.append_array([[520,291,1,1,148],[694,292,302,3,63],[694,454,302,5,63],
		[44,422,250,4,145],[44,434,250,4,148],[44,446,250,4,136]])
	for x: int in range(704,990,24): _r(e,x,468,10,2,77)

static func _terrarium(e: Array) -> void:
	# Six distinct habitats, sparse organisms, no hidden emitters.
	e.append_array([[24,462,976,22,56],[24,484,976,6,100],[28,238,276,8,88]])
	for x: int in range(44,292,28): _r(e,x,237,1,1,150)
	_trellis(e,354,90,102,150)
	_r(e,342,238,132,8,81)
	for x: int in [354,390,426]:
		_r(e,x+1,237,1,1,153)
		_r(e,x+2,237,1,1,158)
	# This small glass cloche retains one active pollen donor until the nearby
	# pollinator acts. The other two stems stay open; the right edge lets the
	# carrier escape diagonally and deliver a real spore onto a small soil bed.
	_r(e,354,236,3,1,71)
	# Pine Planks are structural timber, but only Wood/Oak Timber are fertile
	# native spore substrate. Keep the shelf outline and expose actual soil.
	_r(e,357,238,17,1,56)
	_tray(e,514,178,200,68,71)
	_r(e,520,216,188,26,3)
	for x: int in range(528,704,22): _r(e,x,215,1,1,151)
	_r(e,750,238,246,8,100)
	for x: int in range(766,988,28): _r(e,x,237,1,1,154)
	_tray(e,30,416,214,46,71)
	e.append_array([[36,430,202,28,3],[250,450,182,12,56]])
	for x: int in [252,310,370]: _r(e,x,449,1,1,152)
	e.append_array([[474,452,242,10,88],[484,450,220,2,140]])
	for x: int in range(488,704,32): _r(e,x,449,1,1,155)
	for x: int in [490,556,620,686]: _r(e,x,448,1,1,159)
	for x: int in range(760,988,24): _r(e,x,461,1,1,150)
	for x: int in [784,832,880,928]: _r(e,x,458,1,1,157)
	_r(e,940,458,1,1,160)
	for x: int in range(264,430,20): _r(e,x,360,1,1,156)
	for index: int in range(7): _r(e,50+index*32,266+index*25,40,4,88)
	_r(e,742,278,12,184,100)
	for y: int in range(300,450,28): _r(e,718,y,32,4,100)

static func _mixed(e: Array) -> void:
	# Flooded research ruin: accessible spill gate, growing scaffold, lit roof.
	_r(e,22,472,980,18,100)
	_tray(e,30,372,282,100,71)
	_r(e,36,416,270,52,3)
	for x: int in range(54,300,30): _r(e,x,415,1,1,151)
	_r(e,324,444,354,28,56)
	for x: int in range(342,666,36): _r(e,x,443,1,1,150)
	e.append_array([[690,454,304,18,88],[700,452,282,2,140]])
	for x: int in range(708,980,30): _r(e,x,451,1,1,155)
	for x: int in [722,812,902]: _r(e,x,450,1,1,159)
	_tray(e,48,48,202,134,71)
	e.append_array([[54,74,190,102,16],[140,178,18,4,73],[126,218,44,12,137]])
	for index: int in range(5): _r(e,116+index*24,252+index*17,56,4,62)
	e.append_array([[340,242,314,8,53],[346,236,302,6,139]])
	for x: int in range(356,646,30): _r(e,x,235,1,1,141)
	e.append_array([[498,188,2,48,148],[350,290,300,1,146],[349,290,1,1,147],
		[350,298,300,2,77],[700,190,286,8,81]])
	_trellis(e,710,44,98,146)
	for x: int in [710,746,782]: _r(e,x+1,189,1,1,153)
	for x: int in [852,892,932,972]: _r(e,x,189,1,1,154)
	for x: int in [712,748]: _r(e,x,189,1,1,158)
	_tray(e,840,260,146,118,71)
	e.append_array([[840,260,146,4,71],[852,324,122,40,132],[850,382,126,2,79]])
	for x: int in [380,448,516,584]: _r(e,x,438,1,1,157)
	_r(e,636,438,1,1,160)
	for x: int in [696,744,792]: _r(e,x,410,1,1,156)
	_tray(e,356,354,100,46)
	e.append_array([[368,368,76,18,135],[476,368,146,12,62],[546,368,1,10,0],
		[546,377,1,1,144],[546,375,1,2,139]])
