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
	_comparison(kit)


static func _comparison(k: RefCounted) -> void:
	# The apprentice hoist. The deck and the joist have independent posts,
	# so taking out the pulley doesn't collapse either recovery surface.
	_pier(k,106,230,372,14)
	_pier(k,298,221,381,14)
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
	# A single load-bearing neck. The brightly marked collar is 16 cells
	# above the load, outside the normal 14-cell Workbench blast radius.
	k.play(x-6,rail,12,5,STEEL,6)
	k.play(x-2,rail+5,4,top-rail-5,PAINT,31)
	k.play(x-4,top-19,8,6,AMBER)
	k.play(x-2,top-18,4,4,PAINT,31)
	k.play(x-5,top-4,10,4,COPPER,47)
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
