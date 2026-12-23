extends RefCounted

# Copperlight · the orbital railway. Every stroke is a native stamp on one of
# the two static STRATA planes. No Play geometry, sprites or custom shader.
const WIDTH := 1024
const HEIGHT := 512
const NIGHT := 60 # Wet asphalt
const IRON := 50 # Wrought iron
const STEEL := 140 # Nano waste
const HAZE := 146 # Synaptech
const INDIGO := 165 # Memory mesh
const VIOLET := 155 # Mycelium
const LILAC := 180 # Myco network
const PLUM := 148 # Inhibitor cell
const ROSE := 19 # Seed
const CORAL := 182 # Fan coral
const APRICOT := 194 # Shelf fungus
const GOLD := 139 # Nano feed
const HONEY := 79 # Neon amber
const BUTTER := 125 # Wax
const PEARL := 195 # Puffball colony
const LAMP := 80 # LED white


static func draw(background: Array, effects: Array, seed_value: int = 52107) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_sky(background,rng)
	_orbit(background)
	_aerostat(background,654,116)
	_horizon(background,rng)
	_stations(effects)
	assert(background.size() < 8000 and effects.size() < 8000)


static func _r(plane: Array, x: int, y: int, w: int, h: int, ink: int) -> void:
	var left := maxi(0,x)
	var top := maxi(0,y)
	var right := mini(WIDTH,x+w)
	var bottom := mini(HEIGHT,y+h)
	if right > left and bottom > top:
		plane.append([left,top,right-left,bottom-top,ink])


static func _sky(p: Array, rng: RandomNumberGenerator) -> void:
	# A solid base with ragged, wind-stretched colour breaks. The violet
	# afterglow below the city silhouettes the suspended counterweights.
	_r(p,0,0,WIDTH,36,IRON)
	for band: Array in [[36,HAZE,78],[78,INDIGO,102],[102,VIOLET,128],[128,LILAC,143],[143,ROSE,157],
			[157,CORAL,174],[174,APRICOT,190],[190,CORAL,208],[208,PLUM,225],[225,INDIGO,252],
			[252,HAZE,318],[318,STEEL,355],[355,HAZE,392],[392,INDIGO,432],[432,HAZE,465],[465,IRON,HEIGHT]]:
		var y: int = band[0]
		_r(p,0,y,WIDTH,band[2]-y,band[1])
		for x: int in range(-25,WIDTH,31):
			_r(p,x,y-rng.randi_range(1,3),rng.randi_range(12,61),3,band[1])
			_r(p,x+4,y-rng.randi_range(4,6),rng.randi_range(1,22),1,band[1])
	for i: int in 115:
		var x := rng.randi_range(2,WIDTH-3)
		var y := rng.randi_range(4,100)
		_r(p,x,y,1,1,LILAC)
		if i % 12 == 0:
			_r(p,x-1,y,3,1,BUTTER)
			_r(p,x,y-2,1,5,PEARL)
	# Horizontal scuds at different scales leave a round opening for the sun.
	for wisp: Array in [[14,77,104],[135,99,85],[245,65,121],[444,85,81],
			[568,55,150],[691,96,112],[902,69,97]]:
		_wisp(p,wisp[0],wisp[1],wisp[2],INDIGO,VIOLET,LILAC)
	for wisp: Array in [[-15,149,162],[194,129,86],[359,49,134],[479,156,151],
			[620,128,85],[769,157,183],[930,119,77]]:
		_wisp(p,wisp[0],wisp[1],wisp[2],VIOLET,ROSE,APRICOT)


static func _wisp(p: Array, x: int, y: int, width: int, dark: int, rim: int, light: int) -> void:
	# Paired billows swept into long, thin tails. Warm light hits the underside.
	for stroke: Array in [[0,0,67,2],[8,-2,71,2],[21,-5,40,3],[27,-7,23,2],
			[35,-9,10,2],[48,-8,8,3],[58,-4,11,2],[73,-3,22,1]]:
		_r(p,x+roundi(width*stroke[0]*0.01),y+stroke[1],roundi(width*stroke[2]*0.01),stroke[3],dark)
	_r(p,x+3,y+2,roundi(width*0.46),1,rim)
	_r(p,x+roundi(width*0.49),y+1,roundi(width*0.31),2,rim)
	_r(p,x+roundi(width*0.52),y+3,roundi(width*0.42),1,light)
	_r(p,x+roundi(width*0.83),y,roundi(width*0.17),1,rim)
	_r(p,x+roundi(width*0.25),y+6,roundi(width*0.18),1,rim)


# Both halves of the ellipse, the sun and the transiting moon belong to the
# same plane. Parallax must never detach a ring from the body it encircles.
static func _orbit(p: Array) -> void:
	_ring(p,-1)
	for dy: int in range(-32,33):
		var radius := floori(sqrt(32*32-dy*dy))
		var shade := BUTTER
		if dy < -14: shade = PEARL
		if dy >= 6: shade = GOLD
		if dy >= 13: shade = HONEY
		if dy >= 21: shade = APRICOT
		_r(p,360-radius,136+dy,2*radius+1,1,shade)
		_r(p,360-radius,136+dy,1,1,BUTTER)
		_r(p,360+radius,136+dy,1,1,BUTTER)
	_r(p,302,140,52,1,ROSE)
	_r(p,310,142,35,1,ROSE)
	_r(p,353,144,62,2,APRICOT)
	_r(p,376,147,50,1,BUTTER)
	_r(p,320,156,46,1,CORAL)
	_r(p,353,162,61,1,ROSE)
	_r(p,323,165,34,1,CORAL)
	_ring(p,1)
	# A small companion, dark against the planet, catches the last edge of light.
	for dy: int in range(-5,6):
		var radius := floori(sqrt(25-dy*dy))
		_r(p,374-radius,124+dy,2*radius+1,1,INDIGO)
		_r(p,374-radius,124+dy,1,1,HONEY)
	_r(p,409,135,7,1,BUTTER)
	_r(p,412,132,1,7,PEARL)
	_r(p,412,135,1,1,LAMP)


static func _ring(p: Array, side: int) -> void:
	# Two concentric, oblique rails. Join neighbouring samples vertically
	# at the tips to prevent a break where the tangent becomes steep.
	var prev := 0
	for dx: int in range(-73,74):
		var y := 136 + roundi(-0.22*dx + side*12.0*sqrt(1.0-dx*dx/5329.0))
		if dx == -73: prev = y
		var top := mini(y,prev)
		var h := absi(prev-y)+1
		if side > 0:
			_r(p,360+dx,top+1,1,h+1,PLUM)
		_r(p,360+dx,top,1,h,BUTTER)
		prev = y
		if absi(dx) <= 65:
			var inner := 136 + roundi(-0.22*dx + side*9.0*sqrt(1.0-dx*dx/4225.0))
			_r(p,360+dx,inner,1,1,HONEY)

static func _horizon(p: Array, rng: RandomNumberGenerator) -> void:
	# The outlying chimneys fade to two broad shadow bands across the route.
	# Seed changes only the distant roofline, stars and atmospheric streaks.
	for x: int in range(-8,WIDTH,9):
		var height := rng.randi_range(6,24)
		height += roundi(6*sin(x*0.031)+5*cos(x*0.054))
		var roof := 204-height
		var width := rng.randi_range(6,16)
		_r(p,x,roof,width,210-roof,PLUM)
		_r(p,x+2,roof-3,width-5,3,PLUM)
		if height > 19:
			_r(p,x+4,roof-10,1,8,PLUM)
			_r(p,x+4,roof-10,1,1,BUTTER)
			_r(p,x+2,roof+5,3,1,APRICOT)
		var near := rng.randi_range(199,216)
		_r(p,x-3,near,11,229-near,INDIGO)
		_r(p,x,near-4,4,4,INDIGO)
		if x%5 == 0: _r(p,x-2,near+2,6,1,VIOLET)
	for x: int in range(-10,WIDTH,17):
		var edge := 229+roundi(sin(x*0.039)*8)+rng.randi_range(-3,9)
		_r(p,x,edge,20,262-edge,HAZE)
		_r(p,x+2,edge-3,7,3,HAZE)
		# Sparse shafts and vents appear again below the Water line.
		var foot := 416+rng.randi_range(-18,35)
		_r(p,x,foot,18,468-foot,IRON)
		_r(p,x+4,foot-7,6,7,IRON)
		if x%3 == 0: _r(p,x+5,foot+4,6,1,STEEL)


static func _stations(p: Array) -> void:
	# The long catenary leaves the face of the sun free of cables.
	var pylons := [[32,167],[196,106],[526,123],[716,140],[864,88],[988,169]]
	for i: int in range(1,pylons.size()):
		var start: Array = pylons[i-1]
		var finish: Array = pylons[i]
		_span(p,start[0],start[1],finish[0],finish[1],75 if i == 2 else 35)
	_terminal(p,32,195,56,28)
	_terminal(p,196,185,93,79)
	_terminal(p,526,192,119,69)
	_terminal(p,716,174,64,34)
	_terminal(p,864,179,104,91)
	_terminal(p,988,204,49,35)
	_dome(p,526,158)
	_wheel(p,864,123)
	# A few bridges hang in the haze below the pilot's travel band.
	for foundation: Array in [[46,365],[278,402],[608,382],[924,362]]:
		var x: int = foundation[0]
		var y: int = foundation[1]
		_r(p,x-32,y,143,4,IRON)
		_r(p,x-24,y+4,109,3,IRON)
		_r(p,x-8,y-12,16,147,IRON)
		_r(p,x+66,y-21,9,149,IRON)
		_r(p,x+5,y-13,2,31,STEEL)
		_r(p,x+72,y-19,1,18,APRICOT)
		_r(p,x+69,y-25,2,4,IRON)
		for i: int in 5:
			_r(p,x+8+i*4,y+7,4,15-3*i,IRON)
			_r(p,x+62-i*4,y+7,4,15-3*i,IRON)


static func _span(p: Array, x0: int, y0: int, x1: int, y1: int, sag: int) -> void:
	var left := x0
	var last := y0
	for x: int in range(x0+1,x1+1):
		var t := float(x-x0)/(x1-x0)
		var y := roundi(lerpf(y0,y1,t)+4*sag*t*(1.0-t))
		if y != last or x == x1:
			var h := maxi(1,absi(y-last))
			var top := mini(last,y+1)
			_r(p,left,top,x-left,h,IRON)
			_r(p,left,top+4,x-left,h,IRON)
			left = x
			last = y
		if (x-x0)%25 == 0:
			_r(p,x,y,1,5,IRON)
		if x == x0+47 or x == x1-53:
			_r(p,x,y+4,1,5,IRON)
			_r(p,x-5,y+9,11,5,IRON)
			_r(p,x-4,y+10,4,1,GOLD)
			_r(p,x-3,y+14,7,1,NIGHT)


static func _terminal(p: Array, x: int, y: int, width: int, rise: int) -> void:
	var left := x-floori(width*0.5)
	var tip := y-rise
	var sun := 1 if x < 360 else -1
	# Tapered ballast underneath the freight apron.
	for i: int in 8:
		var inset := i*3
		_r(p,left+inset,y+i*3,width-2*inset,3,IRON)
	_r(p,left-3,y,width+6,2,NIGHT)
	_r(p,left+2,y-1,width-4,1,PLUM)
	if width > 65:
		_r(p,left+14,y+5,width-28,1,STEEL)
		for i: int in range(22,width-20,6):
			_r(p,left+i,y+6,1,11,NIGHT)
	_r(p,x-5,y+14,10,21,IRON)
	_r(p,x-1,y+34,2,13,IRON)
	for dx: int in [-14,12]:
		_r(p,x+dx,y+16,2,12,IRON)
		_r(p,x+dx,y+27,2,1,GOLD)
	# Three terraces step to a watch house, framed by two articulated spars.
	for i: int in 3:
		var inset := 3+i*6
		_r(p,left+inset,y-5-i*5,width-2*inset,5,IRON)
		_r(p,left+inset,y-5-i*5,width-2*inset,1,STEEL)
	for i: int in range(8,width-10,7):
		if i%3 != 0: _r(p,left+i,y-3,3,1,GOLD)
	_r(p,x-5,tip+6,11,rise-14,IRON)
	_r(p,x+sun*5,tip+8,1,rise-24,PLUM)
	_r(p,x,tip-7,1,17,IRON)
	_r(p,x,tip-8,1,1,HONEY)
	_r(p,x-3,tip+1,7,3,IRON)
	_r(p,x-9,tip+4,19,2,IRON)
	_r(p,x-6,tip+6,13,3,NIGHT)
	_r(p,x-5,tip+6,11,1,HONEY)
	_r(p,x-8,tip+9,17,1,IRON)
	if rise < 56: return
	_r(p,x-8,y-36,17,25,IRON)
	for side: int in [-1,1]:
		var tower := x + side*22
		var roof := y-31
		if side == sun: roof -= 10
		_r(p,tower-4,roof,9,y-roof-7,IRON)
		_r(p,tower+sun*4,roof,1,y-roof-17,PLUM)
		_r(p,tower-5,roof,11,2,NIGHT)
		_r(p,tower-2,roof-5,5,5,IRON)
		_r(p,tower,roof-16,1,12,IRON)
		_r(p,tower,roof-17,1,1,BUTTER)
		for i: int in 3:
			_r(p,tower-3,roof+3+3*i,2,1,GOLD)
		for i: int in 17:
			var a := roundi(lerpf(tip+10,roof,i/17.0))
			var b := roundi(lerpf(tip+10,roof,(i+1)/17.0))
			_r(p,x+side*(5+i),a,1,b-a+1,IRON)
			_r(p,x+side*(24+i),y-4,1,5+roundi(0.4*i),IRON)
		_r(p,x+side*38,y-20,2,18,IRON)
		_r(p,x+side*38,y-21,2,1,APRICOT)
	# Small bright oculus, crossed by a shadowed upright.
	for dy: int in range(-5,6):
		var radius := roundi(sqrt(25-dy*dy))
		_r(p,x-radius,y-27+dy,radius*2+1,1,APRICOT)
		if radius >= 3: _r(p,x-radius+2,y-27+dy,radius*2-3,1,NIGHT)
	_r(p,x,y-33,1,13,IRON)


# Weather balloon far above the eastern viaduct. The gondola stays on the
# same static plane as its envelope, high above the playable approach.
static func _aerostat(p: Array, x: int, y: int) -> void:
	for dy: int in range(-8,9):
		var radius := floori(30*sqrt(1.0-dy*dy/64.0))
		var ink := INDIGO
		if dy >= 3: ink = PLUM
		if dy == 7: ink = APRICOT
		_r(p,x-radius,y+dy,2*radius+1,1,ink)
		if absi(dy) < 8:
			_r(p,x-radius,y+dy,2,1,ROSE)
			_r(p,x+roundi(0.52*radius),y+dy,2,1,VIOLET)
	_r(p,x+23,y-6,8,13,INDIGO)
	_r(p,x+29,y-8,4,17,INDIGO)
	_r(p,x+25,y,10,1,ROSE)
	_r(p,x-9,y+6,1,6,INDIGO)
	_r(p,x+7,y+6,1,6,INDIGO)
	_r(p,x-12,y+11,22,3,INDIGO)
	_r(p,x-10,y+12,6,1,BUTTER)
	_r(p,x+40,y+3,21,1,LILAC)
	_r(p,x+46,y+6,29,1,LILAC)


static func _dome(p: Array, x: int, y: int) -> void:
	# Burnished stepped copper and a thin arc of lit gallery windows.
	for dy: int in range(-17,1):
		var radius := roundi(sqrt(289-dy*dy))
		_r(p,x-radius,y+dy,radius*2+1,1,IRON)
		_r(p,x-radius,y+dy,2,1,PLUM)
		_r(p,x-roundi(radius*0.60),y+dy,1,1,STEEL)
	_r(p,x-21,y,43,2,NIGHT)
	_r(p,x-17,y+2,35,17,IRON)
	for i: int in range(-4,5):
		_r(p,x+4*i-1,y+4,2,3,APRICOT)
	_r(p,x-20,y+8,41,2,NIGHT)
	_r(p,x-18,y+9,19,1,STEEL)


static func _wheel(p: Array, x: int, y: int) -> void:
	# A static counterwheel on the freight station's tallest suspension mast.
	for dy: int in range(-21,22):
		var radius := roundi(sqrt(441-dy*dy))
		var gap := 0
		if absi(dy) < 18: gap = roundi(sqrt(324-dy*dy))
		_r(p,x-radius,y+dy,radius-gap+1,1,IRON)
		_r(p,x+gap,y+dy,radius-gap+1,1,IRON)
		if dy < 12: _r(p,x-radius,y+dy,1,1,GOLD)
	_r(p,x-21,y,43,2,IRON)
	for dx: int in range(-14,15):
		_r(p,x+dx,y+dx,1,2,IRON)
		_r(p,x+dx,y-dx,1,2,IRON)
	_r(p,x-4,y-4,9,9,NIGHT)
	_r(p,x-2,y-2,5,5,GOLD)
