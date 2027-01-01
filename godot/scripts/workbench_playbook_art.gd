extends RefCounted

## Playbook illustrations · cut-paper travel posters on a 168 × 64 pixel grid.
## These are motifs for choosing a map. They never inspect a World or imply
## a live view, completed objective or real-time vehicle position.
const SIZE := Vector2(168,64)
const INK := Color("10162c")
const HULL := Color("233150")
const STEEL := Color("566485")
const GLASS := Color("447ba3")
const AZURE := Color("296ab1")
const GULF := Color("175389")
const FOAM := Color("86eadd")
const ICE := Color("e0ffff")
const MILK := Color("fff3cd")
const CITRUS := Color("ffd164")
const BRONZE := Color("b45441")
const RUST := Color("763641")
const PEACH := Color("ff9860")
const CORAL := Color("fa6563")
const PINK := Color("f68caf")
const IRIS := Color("9363af")
const DUSK := Color("504f91")
const PLUM := Color("352944")
const TIDE := Color("286b79")

# Palette is read from zenith to horizon. Lower silhouette is the far shore.
const SKIES := {
	"lockflight":[DUSK,IRIS,PINK,PEACH,CITRUS,STEEL],
	"spillway":[TIDE,GLASS,FOAM,ICE,FOAM,GLASS],
	"copperlight":[HULL,DUSK,IRIS,PINK,PEACH,PLUM],
	"skyletter":[INK,HULL,DUSK,IRIS,PINK,HULL],
	"dispatch":[INK,PLUM,DUSK,IRIS,CORAL,PLUM],
	"airmail":[HULL,GLASS,FOAM,ICE,MILK,GLASS],
	"lifeline":[INK,HULL,STEEL,GLASS,FOAM,HULL],
	"recovery":[DUSK,IRIS,CORAL,PEACH,MILK,RUST],
	"tideworks":[HULL,GLASS,AZURE,FOAM,ICE,TIDE],
	"buckets":[PLUM,RUST,BRONZE,PEACH,CITRUS,RUST],
	"twins":[DUSK,GLASS,FOAM,MILK,CITRUS,STEEL],
	"quay":[PLUM,DUSK,IRIS,PEACH,FOAM,DUSK],
	"deck":[INK,HULL,GULF,TIDE,FOAM,HULL],
	"relay":[HULL,DUSK,IRIS,CORAL,PEACH,DUSK],
	"ferry":[GULF,GLASS,FOAM,MILK,PEACH,GLASS],
	"atlas":[PLUM,BRONZE,PEACH,CITRUS,MILK,RUST]
}


static func draw(canvas: Control, id: String) -> void:
	var unit := minf(canvas.size.x/SIZE.x,canvas.size.y/SIZE.y)
	if unit <= 0.0: return
	canvas.draw_rect(Rect2(Vector2.ZERO,canvas.size),INK)
	canvas.draw_set_transform(((canvas.size-SIZE*unit)*0.5).round(),0.0,Vector2.ONE*unit)
	match id:
		"cableworks","flooded-foundry","hanging-city","expedition","glasshouse":
			_gantry(canvas,id)
		"deckwalker","industry","equipment-lab","pressure","greenglass","matterworks":
			_district(canvas,id)
		"kiln","caldera":
			_sky(canvas,[INK,PLUM,RUST,BRONZE,PEACH,HULL],id)
			for x: int in 168:
				var y := 18 + mini(35,absi(x-39)) if x < 83 else 21 + mini(32,absi(x-132))
				_r(canvas,x,y,1,64-y,INK)
			_r(canvas,63,50,43,6,CORAL)
			_r(canvas,69,50,28,3,CITRUS)
			_r(canvas,44,20,85,6,RUST)
			for x: int in range(44,126,12):
				_line(canvas,x,20,x+6,25,PEACH)
				_line(canvas,x+6,25,x+12,20,PEACH)
			_r(canvas,36,16,18,4,FOAM)
			_line(canvas,50,20,68,40,AZURE,3)
			for x: int in [86,103]: _r(canvas,x,26,1,9,STEEL)
			_r(canvas,83,34,24,6,HULL)
			_r(canvas,87,35,11,2,CITRUS)
		"bunker":
			_r(canvas,0,0,168,64,HULL)
			_r(canvas,0,6,168,5,TIDE)
			_r(canvas,24,12,123,45,INK)
			_r(canvas,38,10,92,20,STEEL)
			for y: int in [12,21]:
				for x: int in range(41,128,17):
					_r(canvas,x,y,14,7,HULL)
					_r(canvas,x+1,y+3,8,2,BRONZE if x < 70 else CITRUS)
			for x: int in [56,70]: _r(canvas,x,30,5,28,STEEL)
			_r(canvas,27,56,117,4,GULF)
			for x: int in [87,97,107]: _r(canvas,x,30,1,11,BRONZE)
			_r(canvas,85,40,25,2,PEACH)
			_r(canvas,89,36,7,4,CITRUS)
			_r(canvas,114,5,6,5,STEEL)
		"tower":
			_sky(canvas,[INK,PLUM,HULL,STEEL,GLASS,INK],id)
			_r(canvas,52,44,64,17,STEEL)
			for x: int in range(55,111,8): _r(canvas,x,46,5,6,MILK)
			_r(canvas,64,18,41,25,HULL)
			_r(canvas,59,4,30,10,HULL)
			_line(canvas,59,13,65,18,ICE,1)
			for x: int in [71,84]: _r(canvas,x,14,2,4,STEEL)
			for y: int in [6,10,20,25,30,35,40]:
				for x: int in range(60 if y<14 else 65,87 if y<14 else 104,7):
					_r(canvas,x,y,5,2,FOAM if x%2 else GLASS)
			_r(canvas,81,3,4,57,INK)
			_r(canvas,108,17,4,26,HULL)
			for y: int in [23,40]: _r(canvas,104,y,8,1,ICE)
		"district":
			_sky(canvas,[INK,PLUM,BRONZE,PEACH,CITRUS,HULL],id)
			for x: int in [4,118]:
				_r(canvas,x,17,46,38,HULL)
				_r(canvas,x-2,16,50,3,INK)
				for y: int in [21,32]:
					for dx: int in range(3,42,8):
						_r(canvas,x+dx,y,6,8,FOAM if x>4 else CITRUS)
				_r(canvas,x+9,8,9,8,STEEL)
			_r(canvas,0,50,168,14,INK)
			for x: int in range(50,119):
				var y := 40+roundi(sin((x-50)*0.093)*3)
				_r(canvas,x,y,1,4,HULL)
				_r(canvas,x,y,1,1,FOAM)
				if x%6==0: _r(canvas,x,53,3,1,GULF)
		"tidemill":
			_sky(canvas,[INK,HULL,GULF,GLASS,FOAM,AZURE],id)
			for x: int in [21,68,111]:
				_r(canvas,x,12 if x==68 else 24,29,45,HULL)
				for y: int in range(26,53,7):
					_r(canvas,x+2,y,25,2,PEACH)
				_r(canvas,x+3,16,3,38,INK)
			_r(canvas,57,5,52,14,INK)
			_r(canvas,60,8,46,9,GLASS)
			_r(canvas,79,17,5,39,FOAM)
			_sun(canvas,48,44,12,BRONZE)
			_sun(canvas,48,44,8,HULL)
			_r(canvas,0,55,168,9,GULF)
		"foundry3","foundry2","foundry":
			# Eight bit slices, the addressable plus sign and the cullet hopper.
			_r(canvas,0,0,168,64,HULL)
			_r(canvas,4,6,160,51,INK)
			_r(canvas,4,4,99,2,FOAM)
			_r(canvas,110,4,54,2,CITRUS)
			for i: int in 8:
				var x := 8+i*7
				_r(canvas,x,11,5,39,TIDE if i<4 else RUST)
				_r(canvas,x+1,14,3,4,FOAM if i%3 else PEACH)
				_r(canvas,x+2,22,1,14,GLASS)
				_r(canvas,x+1,38,3,9,ICE if (171 & (1<<i))!=0 else INK)
			for y: int in [24,30]:
				_r(canvas,5,y,67,1,CITRUS if y==30 else FOAM)
			_r(canvas,68,11,35,39,STEEL)
			_r(canvas,70,13,31,35,INK)
			for i: int in 5:
				for j: int in 5:
					_r(canvas,72+i*6,17+j*6,4,4,FOAM if i==2 or j==2 else HULL)
			if id in ["foundry2","foundry3"]:
				for i: int in 5:
					for j: int in 5:
						var on := i==3 or (i==1 and j<3) or (i==2 and j==2)
						if id=="foundry3": on = i==3 or (i in [1,2] and j%2==0)
						_r(canvas,72+i*6,17+j*6,4,4,CITRUS if on else HULL)
				_r(canvas,6,53,156,2,FOAM)
				for i: int in 8:
					_r(canvas,9+i*8,52,5,5,CITRUS if i<4 else STEEL)
			_r(canvas,103,30,31,2,CITRUS)
			for i: int in 15:
				_r(canvas,112+i,13+i,46-2*i,1,BRONZE)
				_r(canvas,115+i,13+i,40-2*i,1,CITRUS if i<4 else PEACH)
			_r(canvas,125,28,20,5,STEEL)
			for i: int in 8:
				_r(canvas,131+(i*7)%9,33+i*2,2,2,FOAM)
			_r(canvas,112,49,46,5,STEEL)
			_r(canvas,115,47,40,3,TIDE)
			_r(canvas,121,46,28,2,FOAM)
		"stockworks":
			_sky(canvas,[INK,HULL,GULF,GLASS,FOAM,AZURE],id)
			_r(canvas,0,55,168,9,HULL)
			for i: int in 3:
				var left := 13+i*48
				var coat: Color = [IRIS,GLASS,CITRUS][i]
				_r(canvas,left,12,42,41,HULL)
				_r(canvas,left+3,14,36,36,INK)
				for n: int in 7:
					_r(canvas,left+4+n*5,27-n%3*2,4,4+n%3*2,coat)
					_r(canvas,left+4+n*5,32,4,2,STEEL)
					_r(canvas,left+5+n*5,36+(n*7)%10,2,2,coat)
				_r(canvas,left+13,4,16,14,BRONZE)
				_r(canvas,left+16,6,10,11,coat)
				_r(canvas,left+11,52,20,3,FOAM)
		"assay":
			for i: int in 6:
				var x := 8+i*26
				_r(canvas,x,7,22,47,HULL)
				_r(canvas,x+2,9,18,43,INK)
				_r(canvas,x+2,9,18,1,ICE)
				_r(canvas,x+5,15,12,19,[GLASS,BRONZE,FOAM,RUST,STEEL,CITRUS][i])
				_r(canvas,x+6,34,3,8,PEACH)
				_r(canvas,x+3,47,16,3,STEEL)
		"skyjack":
			_sky(canvas,[INK,PLUM,IRIS,CORAL,PEACH,CITRUS],id)
			_sun(canvas,121,17,11,MILK)
			for x: int in [39,104]:
				_r(canvas,x,19,14,45,HULL)
				for y: int in range(22,62,6): _r(canvas,x+2,y,10,2,FOAM)
			_r(canvas,0,56,168,8,INK)
			_r(canvas,53,25,51,4,INK)
			_r(canvas,64,23,6,8,CITRUS)
			_r(canvas,72,26,29,2,PEACH)
			_wisp(canvas,79,49,true)
		"lastlift":
			_sky(canvas,[INK,DUSK,PINK,PEACH,CITRUS,HULL],id)
			_sun(canvas,111,22,13,CITRUS)
			for x: int in [51,109]:
				_r(canvas,x,14,7,35,HULL)
				for y: int in range(16,46,6): _r(canvas,x+1,y,5,2,STEEL)
			_r(canvas,44,10,80,5,INK)
			_r(canvas,0,48,168,16,INK)
			_r(canvas,65,48,38,7,HULL)
			_r(canvas,83,44,3,11,CORAL)
			_r(canvas,66,38,36,7,INK)
			for x: int in range(68,100,5): _r(canvas,x,39,3,4,CITRUS)
			_r(canvas,27,41,15,5,FOAM)
			_r(canvas,31,38,8,3,ICE)
			for x: int in range(29,43,4): _sun(canvas,x,46,2,HULL)
		"overdue":
			_panorama(canvas,true)
			_sun(canvas,119,26,21,CITRUS)
			_sun(canvas,115,23,18,MILK)
			for x: int in [106,119]:
				_r(canvas,x,23,7,2,INK)
				_r(canvas,x+2,25,3,1,INK)
				_r(canvas,x-1,28,6,2,PEACH)
			_r(canvas,113,31,6,2,INK)
			for i: int in 4: _r(canvas,19-i*6,22+5*i,34,2,FOAM)
			_r(canvas,29,12,48,34,INK)
			_r(canvas,31,14,44,30,MILK)
			for i: int in 11:
				_r(canvas,31+i*2,15+i,2,3,RUST)
				_r(canvas,73-i*2,15+i,2,3,RUST)
			_sun(canvas,53,28,6,CORAL)
			_sun(canvas,53,28,3,CITRUS)
		"kettle":
			_kettle(canvas)
		"meridian","wideworld":
			_panorama(canvas,id=="meridian")
		_:
			if SKIES.has(id):
				_sky(canvas,SKIES[id],id)
				match id:
					"lockflight","spillway": _lock(canvas,id=="lockflight")
					"copperlight","skyletter": _copper(canvas,id=="skyletter")
					"lifeline","recovery": _salvage(canvas,id=="lifeline")
					"buckets","atlas": _works(canvas,id=="buckets")
					"twins","quay": _quay(canvas,id=="twins")
					_: _harbour(canvas,id)
	canvas.draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)


static func _gantry(c: Control, id: String) -> void:
	var wet := id == "flooded-foundry"
	var city := id in ["hanging-city","glasshouse"]
	_sky(c,[INK,HULL,GULF,GLASS,FOAM,STEEL] if wet else [HULL,DUSK,IRIS,CORAL,PEACH,PLUM],id)
	for i: int in 22:
		_r(c,(i*71)%168,1+(i*13)%20,1,1,FOAM if i%2==0 else PEACH)
	for x: int in [2,23,130,154]:
		var height := 10+x%9 if city else 5+x%6
		_r(c,x,44-height,13,height+5,HULL)
		for y: int in range(46-height,44,4):
			for dx: int in [2,6,10]: _r(c,x+dx,y,2,2,PEACH if (x+dx+y)%5 else GLASS)
	_pier(c,0,44,43)
	_pier(c,128,40,40)
	for x: int in [9,143]:
		_r(c,x,11,8,44,INK)
		_r(c,x+1,13,1,33,STEEL)
		for y: int in range(13,41,7):
			_line(c,x+2,y,x+6,y+5,GLASS)
			_line(c,x+6,y,x+2,y+5,HULL)
		_r(c,x+2,6,3,4,INK)
		_r(c,x+2,5,3,2,CORAL)
	_r(c,5,9,154,3,INK)
	_r(c,5,18,154,2,INK)
	for x: int in range(6,151,12):
		_line(c,x,12,x+6,17,INK)
		_line(c,x+6,17,x+12,12,INK)
	for x: int in [34,99]:
		_r(c,x,19,10,2,PEACH)
		for dx: int in [1,8]: _r(c,x+dx,21,1,9,INK)
		_r(c,x-3,30,16,10,INK)
		_r(c,x-2,31,14,8,GLASS if city else BRONZE)
		for dx: int in [0,3,6,9]: _r(c,x+dx,32,1,6,FOAM if city else PEACH)
	# Suspended pilot swinging from the middle truss.
	_r(c,76,18,5,3,CITRUS)
	_line(c,78,21,64,38,ICE)
	_line(c,64,38,60,41,INK,2)
	_r(c,56,38,6,5,INK)
	_r(c,57,37,5,3,CITRUS)
	_r(c,60,39,3,1,ICE)
	_r(c,57,43,4,5,PEACH)
	_line(c,58,47,54,50,INK,2)
	_line(c,60,47,65,45,INK,2)
	_r(c,0,61,168,3,INK)


static func _district(c: Control, id: String) -> void:
	var amber := id in ["industry","equipment-lab","matterworks"]
	var accent := CITRUS if amber else FOAM
	_sky(c,[INK,PLUM,RUST,BRONZE,PEACH,HULL] if amber else [INK,HULL,DUSK,IRIS,PINK,PLUM],id)
	_r(c,0,0,168,4,INK)
	for x: int in [0,44,118,154]:
		var y := 7+x%17
		_r(c,x,y,24,54-y,INK)
		for shelf: int in range(y+2,48,8):
			_r(c,x+2,shelf,19,6,HULL)
			for j: int in 4: _r(c,x+3+j*5,shelf+1,3,2,accent if (j+shelf)%3 else GLASS)
		_r(c,x+1,y-5,2,5,INK)
		_r(c,x+1,y-6,2,2,CORAL)
	for x: int in [27,102]:
		_r(c,x,4,3,12,STEEL)
		_r(c,x-5,15,13,3,INK)
		_r(c,x-4,17,11,1,accent)
	for x: int in [4,51,94,149]:
		_r(c,x,40,4,24,INK)
		_line(c,x+3,55,x+13,45,INK)
	_r(c,0,40,168,5,INK)
	_r(c,0,40,168,1,accent)
	for i: int in 12: _r(c,i*14,42,6,1,BRONZE)
	_r(c,68,0,3,26,INK)
	_r(c,70,0,1,26,CITRUS)
	_r(c,66,24,10,4,INK)
	_r(c,72,27,2,4,INK)
	_r(c,69,30,7,6,INK)
	_r(c,69,30,7,3,CITRUS)
	_r(c,74,32,3,1,ICE)
	_r(c,75,34,9,2,INK)
	_line(c,71,36,68,39,INK,2)
	_line(c,73,36,76,39,INK,2)
	if id == "pressure": _wisp(c,94,24,true)
	if amber:
		for x: int in range(83,118,9):
			_r(c,x,34,7,6,HULL)
			_r(c,x+1,35,5,4,CITRUS)
	_r(c,0,60,168,4,INK)


## Night on the left, breakfast on the right, one large kettle in the way.
static func _kettle(c: Control) -> void:
	var sky := [INK,HULL,DUSK,IRIS,PINK,PEACH,CITRUS]
	for i: int in 7: _r(c,i*24,0,24,64,sky[i])
	for p: Array in [[9,7],[21,16],[33,5],[44,12],[60,8]]: _star(c,p[0],p[1],MILK)
	_sun(c,150,44,11,MILK)
	# Tram works, crane and cistern under a steady rain.
	for p: Array in [[0,30,16],[18,24,8],[30,34,14],[62,14,3],[46,36,10]]: _r(c,p[0],p[1],p[2],64-p[1],PLUM)
	for y: int in [34,40,46]:
		for x: int in [3,8,20,34,39]: _r(c,x,y,2,2,CITRUS)
	_r(c,44,12,34,3,CITRUS)
	_r(c,48,15,1,12,CITRUS)
	_r(c,82,12,20,9,BRONZE)
	_r(c,84,14,16,5,AZURE)
	for x: int in [86,91,96]: _r(c,x,24,1,20,FOAM)
	# The kettle.
	_sun(c,122,40,17,RUST)
	_sun(c,120,38,15,BRONZE)
	_r(c,108,33,4,8,PEACH)
	_line(c,136,38,146,28,BRONZE,3)
	_r(c,113,20,16,3,INK)
	_r(c,119,16,4,4,CITRUS)
	for i: int in 3: _r(c,119+i*3,12-i*4,5,2,MILK)
	_line(c,106,28,113,12,RUST,2)
	_line(c,131,12,137,28,RUST,2)
	_r(c,0,55,168,9,INK)
	_r(c,0,54,168,1,CITRUS)
	_r(c,58,57,46,3,AZURE)


static func _r(c: Control, x: int, y: int, w: int, h: int, ink: Color) -> void:
	if w > 0 and h > 0: c.draw_rect(Rect2(x,y,w,h),ink)


static func _line(c: Control, x: int, y: int, u: int, v: int, ink: Color, weight: int = 1) -> void:
	var steps := maxi(1,mini(absi(x-u),absi(y-v)))
	var a := x
	var b := y
	for i: int in range(1,steps+1):
		var d := roundi(lerpf(x,u,float(i)/steps))
		var e := roundi(lerpf(y,v,float(i)/steps))
		_r(c,mini(a,d),mini(b,e),absi(a-d)+weight,absi(b-e)+weight,ink)
		a = d
		b = e


static func _sun(c: Control, x: int, y: int, radius: int, ink: Color) -> void:
	for dy: int in range(-radius,radius+1):
		var w := roundi(sqrt(radius*radius-dy*dy))
		_r(c,x-w,y+dy,2*w+1,1,ink)


static func _star(c: Control, x: int, y: int, ink: Color) -> void:
	_r(c,x-1,y,3,1,ink)
	_r(c,x,y-2,1,5,ink)


static func _sky(c: Control, pal: Array, id: String) -> void:
	_r(c,0,0,168,15,pal[0])
	for i: int in 4:
		var y := 15+8*i
		_r(c,0,y,168,8,pal[i+1])
		for j: int in 3:
			_r(c,6+j*51+i*3,y-1,17+4*i,1,pal[i+1])
	if id in ["dispatch","deck","skyletter","copperlight","lockflight","lifeline"]:
		for i: int in 24:
			_r(c,3+(i*43)%163,2+(i*13)%21,1,1,MILK)
		_star(c,51,8,ICE)
		_star(c,146,13,ICE)
	else:
		_sun(c,123,21,10,MILK)
		_r(c,100,25,26,1,pal[2])
		_r(c,111,28,37,1,pal[3])
	for x: int in range(0,168,7):
		var h := 3+roundi(3*sin(x*0.13))+x%4
		_r(c,x,47-h,7,h,pal[5])
	_r(c,0,47,168,17,GULF)
	_r(c,0,47,168,2,FOAM)
	_r(c,0,49,168,5,AZURE)
	for i: int in 19:
		var x := (i*43)%154
		_r(c,x,49+i*3%14,4+i%10,1,GLASS if i%3 != 0 else FOAM)


static func _pier(c: Control, x: int, y: int, w: int) -> void:
	_r(c,x,y,w,4,INK)
	_r(c,x,y,w,1,MILK)
	for i: int in range(x+3,x+w-4,12):
		_r(c,i,y+4,4,60-y,INK)
		_r(c,i,y+5,1,10,STEEL)
		_r(c,i,y+2,4,1,PEACH)


static func _scout(c: Control, x: int, y: int, paint: Color = CITRUS) -> void:
	# x is the cab centre, y the top of the surface under the tracks.
	_r(c,x-12,y-6,24,4,INK)
	_r(c,x-10,y-2,20,2,INK)
	for i: int in range(-9,10,4):
		_r(c,x+i,y-4,2,2,STEEL)
	_r(c,x-11,y-9,23,3,paint)
	_r(c,x-6,y-13,10,4,INK)
	_r(c,x-6,y-13,10,1,MILK)
	_r(c,x-1,y-12,4,3,FOAM)
	_r(c,x-8,y-12,2,4,paint)
	_r(c,x-11,y-15,1,6,INK)
	_r(c,x+8,y-8,4,1,MILK)
	_r(c,x-11,y-7,6,1,BRONZE)


static func _wisp(c: Control, x: int, y: int, flying: bool) -> void:
	# Centre cockpit, paired nacelles and the vertical thrust of Wisp.
	for side: int in [-1,1]:
		var foot := x+side*8
		_r(c,foot-2,y-10,5,8,HULL)
		_r(c,foot-2,y-10,5,2,FOAM)
		_r(c,foot-2,y-3,5,1,PEACH)
		_r(c,foot-1,y-2,3,2,INK)
		if flying:
			_r(c,foot-1,y,3,5,FOAM)
			_r(c,foot,y,1,8,ICE)
	_r(c,x-7,y-7,15,3,INK)
	_r(c,x-5,y-11,11,8,FOAM)
	_r(c,x-3,y-13,7,2,ICE)
	_r(c,x-3,y-11,7,5,HULL)
	_r(c,x,y-10,3,3,GLASS)
	_r(c,x-3,y-4,7,2,STEEL)
	_r(c,x-1,y-4,3,1,MILK)


static func _platform(c: Control, x: int) -> void:
	_r(c,x-23,43,46,6,INK)
	_r(c,x-20,49,40,3,HULL)
	_r(c,x-23,43,46,1,MILK)
	_r(c,x-24,45,48,1,PEACH)
	for i: int in range(-18,21,6): _r(c,x+i,47,3,1,GLASS)
	_r(c,x+16,40,4,3,INK)
	_r(c,x+16,39,4,1,CORAL)
	_r(c,x-27,52,18,1,FOAM)
	_r(c,x+15,51,12,1,ICE)


static func _lock(c: Control, flight: bool) -> void:
	var drop := 36 if flight else 61
	# Supported tank, split timber leaves and the fan below the opening.
	_r(c,0,6,drop+32,4,INK)
	_r(c,0,6,drop+32,1,CITRUS)
	for x: int in [5,drop+27]:
		_r(c,x,8,5,56,HULL)
		_r(c,x,9,1,41,STEEL)
		_line(c,x+1,16,x+8 if x == 5 else x-6,10,INK,2)
		_r(c,x-2,30,9,2,INK)
		_r(c,x,10,4,1,BRONZE)
	_r(c,11,15,drop+14,11,AZURE)
	_r(c,11,15,drop+14,2,ICE)
	_r(c,16,18,drop-6,1,FOAM)
	_r(c,drop-7,23,14,30,AZURE)
	_r(c,drop-4,24,7,31,FOAM)
	_r(c,drop,29,1,19,ICE)
	_r(c,drop-6,34,2,9,FOAM)
	for side: int in [-1,1]:
		var x := 10 if side < 0 else drop+24
		_r(c,x,13,3,16,RUST)
		_r(c,x,13,1,14,PEACH)
		_line(c,x,26,drop+side*9,28,BRONZE,3)
		_line(c,x,26,drop+side*9,28,PEACH)
		_line(c,drop+side*9,29,drop+side*4,38,RUST,2)
		_line(c,drop,51,drop+side*11,45,FOAM,2)
		_r(c,drop+side*14,42,2,2,ICE)
	_r(c,drop-16,52,34,2,ICE)
	_r(c,drop-13,55,18,1,FOAM)
	var foot := drop+35
	for i: int in 7:
		_r(c,foot+i*4,55-i*2,5,9+i*2,HULL)
		_r(c,foot+i*4,55-i*2,5,1,MILK)
	_r(c,foot+26,43,20,21,HULL)
	_r(c,foot+26,43,20,1,MILK)
	_scout(c,foot+29,43)
	if flight:
		_platform(c,141)
		_wisp(c,141,43,false)
		_sun(c,125,17,8,MILK)
		_r(c,119,21,22,1,PINK)
	else:
		_r(c,0,53,drop-20,11,HULL)
		_r(c,1,50,drop-21,3,Color("badd61"))
		_r(c,16,43,1,3,Color("badd61"))


static func _copper(c: Control, air: bool) -> void:
	var sun := 53 if air else 110
	_line(c,sun-28,22,sun+27,11,PEACH)
	_sun(c,sun,18,13,CITRUS)
	_sun(c,sun,17,11,MILK)
	_r(c,sun-16,23,24,1,PEACH)
	_sun(c,sun+6,13,2,DUSK)
	_line(c,sun-28,23,sun-3,22,BRONZE)
	_line(c,sun-3,22,sun+27,11,BRONZE)
	_line(c,sun-28,22,sun-3,21,MILK)
	_line(c,sun-3,21,sun+27,10,MILK)
	for x: int in [12,81,154]:
		_r(c,x-1,9,3,23,PLUM)
		_r(c,x,5,1,6,INK)
		_r(c,x,5,1,1,CITRUS)
		_r(c,x-4,12,9,2,INK)
		_r(c,x-3,14,6,1,MILK)
		_r(c,x-6,24,13,5,HULL)
		_r(c,x-10,29,22,3,INK)
		_r(c,x-6,32,13,3,PLUM)
		_r(c,x,35,1,4,PEACH)
		for j: int in range(-5,7,3): _r(c,x+j,26,1,1,CITRUS)
	for i: int in [12,81]:
		_line(c,i,10,i+18,29,HULL)
		_line(c,i+18,29,i+36,34,HULL)
		_line(c,i+36,34,i+53,29,HULL)
		_line(c,i+53,29,i+69,10,HULL)
	if air:
		_platform(c,116)
		_wisp(c,116,24,true)
	else:
		_pier(c,0,44,58)
		_scout(c,38,44)
		_platform(c,86)


static func _salvage(c: Control, storm: bool) -> void:
	_r(c,0,43,42,21,HULL)
	_r(c,8,38,26,5,INK)
	for i: int in 6: _r(c,13,14+i*4,15,4,MILK if i%2 != 0 else CORAL)
	_r(c,9,13,23,3,INK)
	_r(c,14,7,13,6,CITRUS)
	_r(c,18,8,6,4,ICE)
	_r(c,12,5,17,2,INK)
	_r(c,17,3,7,2,INK)
	if storm:
		for i: int in 8:
			_r(c,28+i*9,10-i,9,2*i+1,STEEL)
		_line(c,124,4,113,18,ICE,2)
		_line(c,113,18,124,17,ICE,2)
		_line(c,124,17,111,31,ICE,2)
		for x: int in range(41,161,13): _line(c,x,25+x%7,x-3,31+x%7,FOAM)
	# Slack between the red skiff and the capstan.
	_line(c,77,44,96,48,INK)
	_line(c,96,48,114,39,INK)
	_r(c,49,43,28,6,RUST)
	_r(c,47,42,32,2,CORAL)
	_r(c,52,46,23,1,MILK)
	_r(c,53,40,4,4,INK)
	_r(c,110,41,42,8,INK)
	_r(c,108,41,47,2,CITRUS)
	_r(c,119,35,20,6,PEACH)
	_r(c,123,29,14,6,MILK)
	_r(c,121,28,18,2,INK)
	_r(c,125,31,10,3,HULL)
	_r(c,114,31,4,10,INK)
	_r(c,114,31,4,2,CORAL)
	for i: int in 3:
		_r(c,113+i*11,44,4,4,STEEL)
		_r(c,114+i*11,45,2,2,INK)
	_r(c,100,51,29,1,FOAM)
	_r(c,146,48,13,2,ICE)


static func _works(c: Control, pair: bool) -> void:
	for i: int in 5:
		_r(c,i*7,26+i*4,7,23-i*4,BRONZE)
		_r(c,162-i*6,29+i*3,6,20-i*3,BRONZE)
	_r(c,0,49,85,15,HULL)
	_r(c,0,49,85,2,PEACH)
	if pair:
		_r(c,83,49,85,15,HULL)
		_r(c,83,49,85,2,PEACH)
		for i: int in 7:
			_r(c,54+4*i,49-2*i,60-8*i,3+2*i,CITRUS)
			_r(c,55+4*i,49-2*i,15,1,MILK)
		for side: int in [-1,1]:
			var x := 84-side*51
			_scout(c,x,49,CITRUS if side>0 else FOAM)
			_line(c,x,37,x+15*side,14,INK,4)
			_line(c,x,37,x+15*side,14,PEACH,2)
			_line(c,x+15*side,14,x+30*side,29,HULL,4)
			_r(c,x+30*side-4,28,10,6,INK)
			_r(c,x+30*side-2,33,6,2,STEEL)
	else:
		_scout(c,39,49)
		_r(c,26,33,9,7,HULL)
		_line(c,37,37,85,8,INK,5)
		_line(c,37,37,85,8,CITRUS,2)
		_line(c,85,10,76,29,INK)
		_r(c,76,27,3,4,HULL)
		_r(c,72,31,11,14,RUST)
		_r(c,73,31,7,14,CORAL)
		for y: int in [32,40]: _r(c,72,y,11,2,MILK)
		_r(c,107,41,42,8,HULL)
		_r(c,104,41,49,2,MILK)
		_r(c,126,36,12,5,GLASS)
		_r(c,126,36,12,1,ICE)


static func _quay(c: Control, twins: bool) -> void:
	_pier(c,54,43,114)
	_r(c,10,41,34,8,HULL)
	_r(c,8,41,39,2,MILK)
	_r(c,20,36,10,5,GLASS)
	_r(c,20,36,10,1,ICE)
	_scout(c,85,43)
	if twins:
		_scout(c,123,43,FOAM)
		_wisp(c,55,20,true)
		for x: int in [76,82,114,120]:
			_r(c,x,48,1,7,CITRUS)
	else:
		_wisp(c,130,25,true)
		_r(c,77,16,16,8,BRONZE)
		_r(c,77,16,16,2,PEACH)
		_r(c,79,16,2,8,CITRUS)
		_r(c,89,16,2,8,CITRUS)
		_r(c,76,12,1,7,MILK)
		_r(c,94,8,1,9,MILK)
		_r(c,80,5,1,7,MILK)


static func _harbour(c: Control, id: String) -> void:
	var air := id in ["deck","airmail"]
	var night := id=="dispatch"
	if id=="tideworks" or night:
		# Gantries, rail and the open shape of a second berth.
		for x: int in [13,152]:
			_r(c,x,11,4,32,INK)
			_r(c,x-9,10,21,4,HULL)
			_r(c,x-7,10,16,1,PEACH)
			_line(c,x+2,21,x+11,12,INK)
			_line(c,x+2,21,x-8,12,INK)
			_r(c,x-1,6,6,3,MILK)
			_r(c,x-1,5,6,1,CORAL)
		if night:
			_sun(c,98,15,8,MILK)
			_sun(c,102,13,8,INK)
			_r(c,27,16,34,10,HULL)
			for i: int in 6: _r(c,29+i*5,18,3,4,CITRUS)
		else:
			_platform(c,124)
			_wisp(c,124,43,false)
	if air:
		if id=="deck":
			_sun(c,73,21,15,DUSK)
			_sun(c,73,21,13,HULL)
			_star(c,43,20,FOAM)
			_star(c,134,9,MILK)
		else:
			for i: int in 3:
				_r(c,9+8*i,16+i*4,38-5*i,1,MILK)
		_platform(c,77)
		_wisp(c,82,25,true)
		for side: int in [-1,1]:
			_r(c,77+side*24,38,2,4,CITRUS)
			_r(c,77+side*24,37,2,1,MILK)
		return
	_pier(c,0,43,54)
	if id in ["ferry","relay"]:
		_pier(c,137,43,31)
		_r(c,8,23,4,20,HULL)
		_r(c,23,23,3,20,HULL)
		_r(c,7,21,21,4,INK)
		_r(c,6,21,24,1,CORAL)
		_r(c,145,21,2,22,INK)
		_r(c,147,21,12,5,CORAL)
		_r(c,147,21,6,2,MILK)
	if id=="relay" or night:
		_platform(c,91)
		_scout(c,89,43)
		for i: int in 4: _r(c,38+i*10,50+i%2,7,1,FOAM)
	else:
		_scout(c,40,43)
		_platform(c,83)


static func _panorama(c: Control, sunset: bool) -> void:
	# Eight adjacent 21-pixel silhouettes on the same continuous section.
	var sky := [DUSK,RUST,GLASS,IRIS,TIDE,PLUM,GULF,INK]
	var glow := [PEACH,CORAL,FOAM,PEACH,CITRUS,CORAL,FOAM,DUSK]
	_r(c,0,0,168,64,HULL)
	for i: int in 8:
		var x := i*21
		if sunset:
			_r(c,x,0,21,31,sky[i])
			_r(c,x,22,21,17,glow[i])
			if i>0:
				_r(c,x-4,13,9,1,sky[i-1])
				_r(c,x-3,16,8,1,sky[i])
		_r(c,x,38,21,13,INK)
		_r(c,x,52,21,3,STEEL)
		_r(c,x+3,56,16,3,INK)
		_r(c,x+6,57,2,1,CITRUS)
	_sun(c,12,18,7,MILK)
	_r(c,0,23,10,15,STEEL)
	_r(c,0,22,12,4,INK)
	_r(c,4,15,1,7,INK)
	_r(c,5,15,5,2,CORAL)
	for x: int in [21,32]:
		_r(c,x,25,10,8,BRONZE)
		_r(c,x+1,26,8,5,CITRUS)
		_r(c,x+2,33,6,2,BRONZE)
		_r(c,x+4,35,2,5,PEACH)
	for x: int in [42,51]:
		_r(c,x,28,3,14,GLASS)
		_r(c,x,26,11,4,TIDE)
		_r(c,x,26,11,1,ICE)
		_r(c,x+3,27,8,1,AZURE)
	_r(c,61,37,26,10,AZURE)
	_r(c,67,17,7,20,MILK)
	for y: int in [22,29]: _r(c,67,y,7,3,CORAL)
	_r(c,66,15,9,3,INK)
	_r(c,69,12,3,3,CITRUS)
	_r(c,76,40,9,1,FOAM)
	for i: int in 6:
		var y := 34-roundi(6*sin(i*0.55))
		_r(c,87+i*3,y,2,39-y,MILK)
		_r(c,87+i*3,y,4,2,ICE)
	_r(c,102,31,7,5,MILK)
	_r(c,103,32,2,2,INK)
	for x: int in [110,121]:
		_r(c,x,19,5,23,RUST)
		_r(c,x,19,5,2,PEACH)
		_r(c,x+1,24,1,12,CORAL)
		_r(c,x+1,13,1,3,CITRUS)
		_r(c,x+3,10,1,1,CORAL)
	for i: int in 3:
		var x := 130+i*6
		_line(c,x-4,37,x,21+i*3,GLASS,3)
		_line(c,x-3,35,x,21+i*3,ICE)
	_sun(c,157,28,10,CITRUS)
	_sun(c,157,28,8,HULL)
	_sun(c,157,28,5,FOAM)
	_sun(c,157,28,4,INK)
	_r(c,146,27,22,2,PEACH)
	_r(c,155,25,5,6,CITRUS)
	_star(c,152,11,ICE)
	_star(c,164,7,FOAM)
