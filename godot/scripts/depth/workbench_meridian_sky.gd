extends RefCounted

## Meridian · eight vistas along one static 8K STRATA landscape. World-space
## stamps, with parallax off. The existing Wideworld landmarks sit in front.
## Colour names below denote opaque entries from the native material palette.
const WIDTH := 8192
const HEIGHT := 512
const INK := 101
const NIGHT := 60
const PLUM := 155
const IRON := 50
const SHALE := 49
const SEA := 63
const BLUE := 140
const SKY := 146
const LAKE := 169
const MIST := 21
const ICE := 9
const MINT := 172
const WATERLIGHT := 154
const LILAC := 180
const IRIS := 165
const ROSE := 181
const PINK := 19
const MULBERRY := 148
const CORAL := 182
const RUST := 57
const COPPER := 53
const APRICOT := 194
const GOLD := 139
const AMBER := 79
const CREAM := 125
const PEARL := 195
const LIGHT := 80

# Each column owns 1,024 cells of sky. The breaks lean across each nominal
# boundary in thin brush strokes, with one continuous valley floor below.
const BANDS := [0,39,74,103,126,147,166,188,208,234,260,286,314]
const WEATHER := [
	[BLUE,SKY,IRIS,LILAC,PINK,CORAL,APRICOT,GOLD,APRICOT,ROSE,IRIS,SKY],
	[PLUM,MULBERRY,COPPER,APRICOT,CORAL,APRICOT,GOLD,APRICOT,COPPER,RUST,PLUM,SHALE],
	[BLUE,SEA,LAKE,MIST,ICE,MIST,LILAC,PEARL,MIST,SKY,SEA,SHALE],
	[BLUE,SKY,MIST,ICE,PEARL,PINK,CORAL,APRICOT,GOLD,CORAL,SKY,SEA],
	[SEA,LAKE,MIST,ICE,PEARL,CREAM,APRICOT,CORAL,ROSE,MULBERRY,IRIS,SHALE],
	[INK,NIGHT,PLUM,RUST,MULBERRY,CORAL,APRICOT,COPPER,RUST,PLUM,IRON,SHALE],
	[NIGHT,BLUE,SEA,SKY,IRIS,LILAC,MIST,ICE,MIST,SKY,SEA,SHALE],
	[INK,INK,NIGHT,NIGHT,BLUE,BLUE,PLUM,BLUE,SEA,SHALE,IRON,NIGHT]
]


static func draw(background: Array, effects: Array, seed_value: int = 52243) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_sky(background,rng)
	_beacon(background,effects)
	_exchange(background,effects)
	_highwater(background,effects)
	_reach(background,effects,rng)
	_strand(background,effects)
	_kilns(background,effects,rng)
	_hollow(background,effects,rng)
	_orrery(background,effects,rng)
	_foothills(effects,rng)
	assert(background.size() <= 25000 and effects.size() <= 25000)


static func _r(p: Array, x: int, y: int, w: int, h: int, ink: int) -> void:
	var left := maxi(0,x)
	var top := maxi(0,y)
	var right := mini(WIDTH,x+w)
	var bottom := mini(HEIGHT,y+h)
	if right > left and bottom > top:
		p.append([left,top,right-left,bottom-top,ink])


# Join two points with a run per short-axis step, including steep lines.
static func _line(p: Array, x: int, y: int, u: int, v: int, weight: int, ink: int) -> void:
	var steps := maxi(1,mini(absi(x-u),absi(y-v)))
	var a := x
	var b := y
	for i: int in range(1,steps+1):
		var c := roundi(lerpf(x,u,float(i)/steps))
		var d := roundi(lerpf(y,v,float(i)/steps))
		_r(p,mini(a,c),mini(b,d),absi(c-a)+weight,absi(d-b)+weight,ink)
		a = c
		b = d


static func _oval(p: Array, x: int, y: int, rx: int, ry: int, ink: int) -> void:
	for i: int in range(-ry,ry+1):
		var w := roundi(rx*sqrt(1.0-float(i*i)/(ry*ry)))
		_r(p,x-w,y+i,w*2+1,1,ink)


static func _glint(p: Array, x: int, y: int, ray: int, ink: int) -> void:
	_r(p,x-ray,y,ray*2+1,1,ink)
	_r(p,x,y-ray-1,1,ray*2+3,ink)
	_r(p,x,y,1,1,LIGHT)


static func _sky(p: Array, rng: RandomNumberGenerator) -> void:
	for j: int in range(0,BANDS.size()-1):
		var y: int = BANDS[j]
		var h: int = BANDS[j+1]-y
		var left := 0
		for zone: int in 8:
			var ink: int = WEATHER[zone][j]
			var right := (zone+1)*1024
			if right != WIDTH:
				right += roundi(73*sin(zone*2.3+j*0.6))
			_r(p,left,y,right-left,h,ink)
			# Alternate streaks of neighbouring shades through each transition.
			if zone > 0:
				for dy: int in range(0,h-1,4):
					_r(p,left,y+dy,rng.randi_range(18,97),2,WEATHER[zone-1][j])
					var w := rng.randi_range(18,94)
					_r(p,left-w,y+dy+2,w,2,ink)
			if j > 0:
				for x: int in range(left+17,right-39,53):
					_r(p,x,y-rng.randi_range(1,4),rng.randi_range(19,78),4,ink)
					_r(p,x-6,y-rng.randi_range(5,7),rng.randi_range(2,26),1,ink)
			left = right
	_r(p,0,314,WIDTH,45,IRON)
	_r(p,0,359,WIDTH,63,PLUM)
	_r(p,0,422,WIDTH,90,NIGHT)
	for x: int in range(0,WIDTH,19):
		var foot := 374+roundi(sin(x*0.027)*11+cos(x*0.007)*24)+rng.randi_range(-5,4)
		_r(p,x,foot,20,422-foot,NIGHT)
		_r(p,x,foot,18,1,SHALE)
	for x: int in [72,854,967,1715,1950,2936,3035,3970,4058,5048,6055,6991]:
		_wisp(p,x,rng.randi_range(61,106),177,SKY,LILAC)
	for i: int in 245:
		var x := rng.randi_range(2,WIDTH-3)
		var y := rng.randi_range(4,60)
		_r(p,x,y,1,1,PEARL)
		if i%17 == 0: _glint(p,x,y,2,PEARL)
	# Tall clouds drift across breaks in the weather.
	for cloud: Array in [[881,57,233,IRIS],[913,122,247,MULBERRY],[1820,93,227,IRIS],[1913,123,241,SKY],
			[3946,64,285,SKY],[4073,142,227,MIST],[4910,103,282,IRIS],[5034,135,270,RUST],
			[5953,88,201,PLUM],[6013,148,290,IRIS],[6960,97,286,BLUE],[7087,155,216,SKY]]:
		_wisp(p,cloud[0],cloud[1],cloud[2],cloud[3],LILAC)


static func _wisp(p: Array, x: int, y: int, w: int, ink: int, rim: int) -> void:
	for row: Array in [[0,1,56,2],[11,-1,75,2],[16,-5,29,4],[21,-8,17,3],[33,-4,24,3],
			[51,-6,15,5],[57,-8,6,2],[64,-4,14,3],[82,0,18,1]]:
		_r(p,x+roundi(w*row[0]*0.01),y+row[1],roundi(w*row[2]*0.01),row[3],ink)
	_r(p,x+4,y+3,roundi(w*0.45),1,rim)
	_r(p,x+roundi(w*0.52),y+1,roundi(w*0.28),1,rim)
	_r(p,x+roundi(w*0.71),y+4,roundi(w*0.22),1,rim)


static func _foothills(p: Array, rng: RandomNumberGenerator) -> void:
	# Soft ridges behind the road. The marine stretch drops below the glints.
	for x: int in range(0,WIDTH,8):
		var sea := maxi(0,50-roundi(absi(x-3530)*0.1))
		var y := 244+sea+roundi(11*sin(x*0.02)+19*cos(x*0.009))+rng.randi_range(-4,4)
		_r(p,x,y,8,330-y,SHALE)
		var near := 292+roundi(9*sin(x*0.012)+7*cos(x*0.037))+rng.randi_range(-3,3)
		_r(p,x,near,8,336-near,IRON)
		if x%48 == 0: _r(p,x+1,near-3,4,3,IRON)


# Beacon Field · turbine line, sunrise and an eastbound mail plane.
static func _beacon(bg: Array, fx: Array) -> void:
	_oval(bg,353,159,63,63,APRICOT)
	_oval(bg,353,159,55,55,GOLD)
	_oval(bg,353,159,48,48,CREAM)
	_oval(bg,353,159,44,44,PEARL)
	for row: Array in [[245,145,92],[328,176,98],[303,182,39],[255,188,132],[284,194,99],[311,199,127]]:
		_r(bg,row[0],row[1],row[2],2,APRICOT)
	for cloud: Array in [[75,132,180],[154,163,121],[378,132,158],[587,180,224],[781,153,159]]:
		_wisp(bg,cloud[0],cloud[1],cloud[2],IRIS,CREAM)
	# Long parallel contrails. The small silhouette is well east of Wisp.
	_line(bg,485,111,683,75,1,CREAM)
	_line(bg,568,101,681,81,1,PEARL)
	_r(fx,680,74,51,6,PLUM)
	_r(fx,688,72,39,2,PLUM)
	_r(fx,678,75,57,2,PLUM)
	_r(fx,685,72,42,1,CREAM)
	_line(fx,687,75,678,62,3,PLUM)
	_line(fx,707,75,695,60,3,PLUM)
	_line(fx,713,77,694,91,3,PLUM)
	_r(fx,718,74,8,1,CREAM)
	_r(fx,727,78,5,1,AMBER)
	for tower: Array in [[155,177,24],[226,155,38],[467,195,16],[542,183,25],[787,118,45],[859,170,28],[919,198,16]]:
		var x: int = tower[0]
		var y: int = tower[1]
		var r: int = tower[2]
		_r(fx,x-1,y,3,263-y,SHALE)
		_r(fx,x-2,y+35,5,248-y,SHALE)
		_r(fx,x-1,y,1,236-y,SKY)
		for i: int in 3:
			var a := x*0.025+i*2.0944
			_line(fx,x,y,x+roundi(r*sin(a)),y+roundi(r*cos(a)),1,SHALE)
			_line(fx,x-1,y-1,x+roundi(r*0.55*sin(a)),y+roundi(r*0.55*cos(a)),2,SHALE)
		_r(fx,x-2,y-2,5,5,IRON)
		_r(fx,x,y,2,2,GOLD)


# Ochre Exchange · a freight train silhouetted on the upper viaduct.
static func _exchange(bg: Array, fx: Array) -> void:
	for mesa: Array in [[1057,126,93],[1256,156,143],[1509,183,103],[1662,157,232],[1895,130,77]]:
		var x: int = mesa[0]
		var y: int = mesa[1]
		var w: int = mesa[2]
		_r(bg,x-60,y+75,w+120,209-y,RUST)
		for i: int in 15:
			_r(bg,x-i*4,y+i*5,w+i*8,5,RUST)
		_r(bg,x+2,y+1,w-4,5,COPPER)
		_r(bg,x+8,y-6,w-27,7,RUST)
		for i: int in range(0,w,19):
			_r(bg,x+i,y+9,6,12+i%40,COPPER)
		_r(bg,x+9,y-19,11,16,RUST)
	for cloud: Array in [[1005,69,154],[1490,124,119],[1701,67,149],[1832,91,106]]:
		_wisp(bg,cloud[0],cloud[1],cloud[2],MULBERRY,APRICOT)
	_r(fx,1064,95,925,6,PLUM)
	_r(fx,1064,95,925,1,GOLD)
	for x: int in range(1081,1980,79):
		_r(fx,x,101,5,181,PLUM)
		_line(fx,x+2,123,x-26,100,2,PLUM)
		_line(fx,x+2,123,x+30,100,2,PLUM)
		_r(fx,x-1,126,7,3,COPPER)
		_r(fx,x+2,130,2,79,RUST)
	for x: int in range(1249,1539,42):
		_r(fx,x,78,40,13,PLUM)
		_r(fx,x+2,76,36,2,PLUM)
		_r(fx,x+1,79,2,11,RUST)
		for i: int in 5:
			_r(fx,x+6+i*6,80,4,3,GOLD)
		_r(fx,x+3,91,34,4,PLUM)
	_r(fx,1542,79,63,12,PLUM)
	_r(fx,1545,70,18,11,PLUM)
	_r(fx,1541,68,25,3,PLUM)
	_r(fx,1548,72,6,6,CREAM)
	_r(fx,1592,68,6,14,PLUM)
	_r(fx,1590,66,10,4,PLUM)
	_r(fx,1575,74,8,6,PLUM)
	_r(fx,1563,79,41,1,GOLD)
	for i: int in 5:
		_oval(fx,1553+i*11,90,5,5,PLUM)
		_r(fx,1553+i*11,90,2,2,COPPER)
	for roll: Array in [[1594,59,5],[1584,53,8],[1571,50,11],[1547,45,17],
			[1516,39,22],[1489,46,15],[1468,42,10],[1450,48,6]]:
		_oval(fx,roll[0],roll[1],roundi(1.55*roll[2]),roll[2],CORAL)
		_oval(fx,roll[0],roll[1]-3,roll[2],roll[2]-3,CREAM)
	_wisp(fx,1321,40,145,CORAL,GOLD)


# Highwater · copper cupolas rise through a misty bank beyond the canal.
static func _highwater(bg: Array, fx: Array) -> void:
	for cloud: Array in [[2004,77,186],[2256,64,200],[2504,122,124],[2870,96,202]]:
		_wisp(bg,cloud[0],cloud[1],cloud[2],MIST,ICE)
	for roof: Array in [[2140,178,22],[2196,157,24],[2272,169,34],[2361,124,28],
			[2442,138,52],[2534,159,19],[2594,129,32],[2670,180,23],[2776,157,21],[2966,181,41]]:
		var x: int = roof[0]
		var y: int = roof[1]
		var r: int = roof[2]
		_r(fx,x-r,y,2*r+1,272-y,SEA)
		_r(fx,x-r+4,y+3,3,59,LAKE)
		for dy: int in range(-r,1):
			var w := roundi(sqrt(r*r-dy*dy))
			_r(fx,x-w,y+dy,w*2+1,1,LAKE)
			_r(fx,x-w,y+dy,2,1,ICE)
			_r(fx,x+roundi(w*0.54),y+dy,2,1,SEA)
		_r(fx,x-1,y-r-24,3,26,SEA)
		_r(fx,x-3,y-r-13,7,5,GOLD)
		_r(fx,x-r-4,y,2*r+8,4,SEA)
		_r(fx,x-r-1,y+3,r+6,1,CREAM)
		for dx: int in range(8,2*r-6,8):
			_r(fx,x-r+dx,y+10,4,14,LAKE)
			_r(fx,x-r+dx,y+11,1,9,ICE)
		_r(fx,x-r-2,y+28,2*r+4,3,SEA)
	_wisp(fx,2188,186,195,MIST,ICE)
	_wisp(fx,2390,169,161,SKY,MIST)
	_wisp(fx,2580,179,153,LAKE,ICE)
	_flock(fx,2638,72,SEA)


static func _flock(p: Array, x: int, y: int, ink: int) -> void:
	for bird: Array in [[0,0,11],[27,-9,9],[49,-14,6],[81,-13,5],[44,5,6],[61,15,9],[113,8,5]]:
		var a: int = x+bird[0]
		var b: int = y+bird[1]
		var w: int = bird[2]
		for side: int in [-1,1]:
			_line(p,a,b,a+side*w,b-(w>>1),1,ink)
			_r(p,a+side*w-1,b-(w>>1),4,1,ink)


# Signal Reach · copper dusk and distant headlands well above the playable inlet.
static func _reach(bg: Array, fx: Array, rng: RandomNumberGenerator) -> void:
	_oval(bg,3550,171,63,63,CORAL)
	_oval(bg,3550,171,53,53,APRICOT)
	_oval(bg,3550,171,44,44,CREAM)
	_oval(bg,3550,171,41,41,LIGHT)
	for cloud: Array in [[3170,127,211],[3410,151,142],[3591,136,92],[3680,159,212],[3884,118,179]]:
		_wisp(bg,cloud[0],cloud[1],cloud[2],IRIS,CREAM)
	_r(bg,3494,179,71,2,APRICOT)
	_r(bg,3537,187,112,2,CORAL)
	_r(bg,3040,197,1110,92,SKY)
	_r(bg,3040,197,1110,6,LILAC)
	_r(bg,3040,207,1110,2,MIST)
	for i: int in 173:
		var x := rng.randi_range(3040,4042)
		var y := rng.randi_range(197,264)
		_r(bg,x,y,rng.randi_range(2,53),1,MIST)
	for i: int in 107:
		var y := rng.randi_range(197,258)
		var x := 3550+rng.randi_range(-65,61)
		var ink := APRICOT
		if i%2 == 0: ink = CREAM
		if absi(x-3550) > 40: ink = ROSE
		_r(bg,x-12,y,rng.randi_range(5,37),1,ink)
		if i%11 == 0: _glint(bg,x,y,3,CREAM)
	for side: int in [-1,1]:
		for i: int in 64:
			var x := 3550+side*(163+i*7)
			var top := 199-roundi(mini(63-i,16)*0.0625*(0.72*i+12*sin(i*0.21)+7*sin(i*0.35)))
			_r(fx,x,top,8,201-top,SEA)
			_r(fx,x,top,6,1,ROSE)
			_r(fx,x,201,8,i%4+1,LAKE)
			_r(fx,x+side*37,top+24,8,197-top,SHALE)
			if i > 7:
				_r(fx,x+side*37,221,8,mini(83,(i-7)*4),SHALE)
			if i%2 == 0: _r(fx,x+side*35,222+i%9,11,1,SEA)
	_flock(fx,3280,103,SEA)
	_flock(fx,3700,74,BLUE)


# Leviathan Strand · a whale-shaped bank of cloud echoes the fossil below.
static func _strand(bg: Array, fx: Array) -> void:
	for rock: Array in [[4154,121,82],[4248,99,31],[4313,178,57],[4768,184,151],[4975,101,59],[5058,124,27]]:
		var x: int = rock[0]
		var y: int = rock[1]
		var w: int = rock[2]
		for i: int in range(0,283-y,6):
			var taper := roundi(i*0.21+sin(i*0.08)*6)
			_r(fx,x-taper,y+i,w+2*taper,6,MULBERRY)
			_r(fx,x+w+taper-7,y+i,8,6,CORAL)
			if i%24 == 0: _r(fx,x-taper-5,y+i,w+17,2,ROSE)
		_r(fx,x-5,y-1,w+10,3,APRICOT)
		_r(fx,x+5,y-4,w-18,5,CORAL)
		_r(fx,x+7,y+8,6,48,RUST)
	for cloud: Array in [[4120,102,109],[4325,76,113],[4718,84,177],[4935,130,126]]:
		_wisp(bg,cloud[0],cloud[1],cloud[2],SKY,CREAM)
	# Swept back, blunt nose and forked fluke, broken into drifting threads.
	for i: int in range(-51,92):
		var x := 4660+i*2
		var center := 88+roundi(i*0.19+13*sin(i*0.032))
		var extent := roundi(sqrt(1.0-float((i-20)*(i-20))/5184.0)*(29-i*0.32))
		_r(bg,x,center-extent,2,2*extent+2,SKY)
		_r(bg,x,center+extent-4,2,6,PEARL)
		_r(bg,x,center-extent,2,2,LAKE)
	for i: int in 14:
		_r(bg,4837+i*3,104-i*2,6,9+i,SKY)
		_r(bg,4848+i*4,100+i,6,15-i,SKY)
		_r(bg,4675+i*4,121+i*2,16-i,8,SKY)
	_r(bg,4600,78,5,2,PEARL)
	_r(bg,4571,87,45,1,MIST)
	for i: int in 5:
		_r(bg,4576+i*12,47-i*5,2,8,MIST)
	_wisp(bg,4482,90,192,MIST,ICE)
	_wisp(bg,4672,115,132,MIST,PEARL)
	_wisp(bg,4731,135,171,PEARL,CREAM)
	_flock(fx,4568,161,SEA)


# Cinder Kilns · the last red of the west, silhouetted by the caldera.
static func _kilns(bg: Array, fx: Array, rng: RandomNumberGenerator) -> void:
	for cloud: Array in [[5110,63,176],[5301,110,165],[5617,129,212],[5790,107,214],[5934,165,157]]:
		_wisp(bg,cloud[0],cloud[1],cloud[2],RUST,CORAL)
	# Ash spreads sideways into the stratosphere. Lit folds stop well short
	# of the two working stacks at x5240 and x5890.
	for ash: Array in [[5562,80,35,38],[5519,59,47,28],[5477,43,77,31],[5376,37,55,16],
			[5603,44,68,36],[5690,38,66,24],[5786,34,65,16],[5850,29,55,11]]:
		_oval(bg,ash[0],ash[1]+4,ash[2]+2,ash[3],MULBERRY)
		_oval(bg,ash[0],ash[1],ash[2],ash[3],PLUM)
		_oval(bg,ash[0],ash[1]-8,ash[2]-3,ash[3]-3,NIGHT)
	for i: int in 232:
		var x := rng.randi_range(5290,5880)
		var y := rng.randi_range(10,168)
		_r(bg,x,y,1,rng.randi_range(1,3),CORAL)
		if i%13 == 0: _glint(bg,x,y,1,AMBER)
	for side: int in [-1,1]:
		for i: int in 161:
			var offset := roundi(i*1.56 + maxf(0.0,i-49.0)*1.65 + 6*sin(i*0.12))
			var x := 5562+side*(24+offset)
			_r(fx,mini(5562,x),106+i,absi(x-5562)+1,1,PLUM)
			_r(fx,x-3,106+i,7,1,RUST)
			_r(fx,x,106+i,2,1,COPPER)
		_line(fx,5562,110,5562+side*9,61,2,CORAL)
		_line(fx,5562+side*12,109,5562+side*48,74,1,APRICOT)
		_line(fx,5562+side*15,105,5562+side*30,84,3,AMBER)
	for flow: Array in [[5546,106,5522,147],[5522,147,5529,160],[5529,160,5460,195],
			[5460,195,5412,210],[5561,107,5570,135],[5570,135,5557,168],[5570,135,5624,164],
			[5624,164,5631,192],[5631,192,5680,211],[5576,107,5605,132],[5605,132,5628,139]]:
		_line(fx,flow[0]-2,flow[1],flow[2]-2,flow[3],5,RUST)
		_line(fx,flow[0],flow[1],flow[2],flow[3],2,CORAL)
		_line(fx,flow[0],flow[1],flow[2],flow[3],1,AMBER)
	_oval(fx,5562,107,31,5,APRICOT)
	_oval(fx,5562,106,24,3,LIGHT)
	_wisp(fx,5290,201,215,RUST,MULBERRY)
	_wisp(fx,5658,182,132,RUST,CORAL)


# Prism Hollow · long folded curtains of polar light, with a broken hem.
static func _hollow(bg: Array, fx: Array, rng: RandomNumberGenerator) -> void:
	for sheet: int in 2:
		for i: int in 338:
			var x := 6135+i*3
			var t := 0.032*i+1.3*sheet
			var y := 73+sheet*27+roundi(26*sin(t)+13*cos(t*2.9))
			var span := mini(i,337-i)
			y -= maxi(0,19-span)*2
			var h := 12+roundi(24*sin(i*0.09)*sin(i*0.09))+rng.randi_range(2,18)
			h = mini(h,span*2)
			var rim := MIST
			var body := LAKE
			if sheet == 1:
				rim = MINT
				body = SEA
			_r(bg,x,y-h,3,h,body)
			_r(bg,x,y-roundi(h*0.42),3,roundi(h*0.43),rim)
			_r(bg,x,y,3,2,WATERLIGHT)
			if i%3 == 0 and span > 8: _r(bg,x,y-8,1,10,ICE)
	for i: int in 164:
		var x := rng.randi_range(6100,7270)
		var y := rng.randi_range(5,166)
		_r(bg,x,y,1,1,LIGHT)
		if i%11 == 0: _glint(bg,x,y,3,ICE)
	for shard: Array in [[6133,122,63],[6287,147,52],[6373,112,86],[6460,165,62],
			[6613,175,78],[6707,129,62],[6841,96,107],[6940,138,64],[7050,159,93]]:
		var x: int = shard[0]
		var top: int = shard[1]
		var w: int = shard[2]
		for i: int in range(0,280-top,3):
			var left := roundi(i*w*0.008)
			var right := roundi(i*w*0.006)
			_r(fx,x-left,top+i,left+1,3,SKY)
			_r(fx,x,top+i,right+1,3,SEA)
			if i < 36:
				_r(fx,x-left,top+i,left+1,3,ICE)
				_r(fx,x,top+i,right+1,3,MIST)
			_r(fx,x-left,top+i,2,3,WATERLIGHT)
		_r(fx,x,top+7,1,76,MIST)
	_wisp(fx,6334,184,152,MIST,ICE)
	_wisp(fx,6706,169,211,MIST,PEARL)


# The Orrery · an oblique spiral high over the balance. Starfields frame
# the playable rings with a deliberate break where the dust falls.
static func _orrery(bg: Array, fx: Array, rng: RandomNumberGenerator) -> void:
	for i: int in 720:
		var x := rng.randi_range(7168,WIDTH-2)
		var y := rng.randi_range(1,219)
		_r(bg,x,y,1,1,SKY)
		if i%4 == 0: _r(bg,x,y,1,1,PEARL)
		if i%29 == 0: _glint(bg,x,y,2,ICE)
	for i: int in 440:
		var x := rng.randi_range(7168,WIDTH-2)
		var y := 176+roundi((7168-x)*0.18)+rng.randi_range(-18,18)
		_r(bg,x,y,1,1,LILAC)
	for side: int in [-1,1]:
		for i: int in 370:
			var t := 0.021*i
			var dx := roundi(cos(t)*(370-i)*0.53)*side
			var dy := roundi(sin(t)*(370-i)*0.079)*side
			var x := 7679+dx
			var y := 51+dy-roundi(dx*0.14)
			_r(bg,x-4,y-3,9,7,BLUE)
			_r(bg,x-2,y-1,5,3,IRIS)
			_r(bg,x,y,3,1,ROSE)
			_r(bg,x+rng.randi_range(-7,7),y+rng.randi_range(-6,6),1,1,PEARL)
	_oval(bg,7679,51,42,12,LILAC)
	_oval(bg,7679,51,27,8,PEARL)
	_oval(bg,7679,51,15,5,CREAM)
	_r(bg,7648,51,74,1,LIGHT)
	_r(bg,7679,35,1,30,LIGHT)
	_oval(bg,7421,123,29,29,ICE)
	_oval(bg,7431,117,28,28,BLUE)
	_glint(bg,7390,133,4,LIGHT)
	_line(bg,7925,133,8049,70,1,SKY)
	_line(bg,7925,133,7978,106,1,ICE)
	_glint(bg,7925,133,5,CREAM)
	_line(bg,7987,86,8038,60,1,PEARL)
	for x: int in range(7210,WIDTH-14,22):
		var h := 243+rng.randi_range(-36,14)
		_r(fx,x,h,19,280-h,NIGHT)
		_r(fx,x+5,h-5,9,5,NIGHT)
		if x%3 == 0:
			_r(fx,x+9,h-22,1,23,NIGHT)
			_r(fx,x+9,h-22,1,2,MIST)
		_r(fx,x+4,h+6,2,4,SKY)
