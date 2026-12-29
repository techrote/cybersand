extends RefCounted

## The Hanging City. A tram viaduct between jade-tiled workshops, high
## ropeways and the drowned cellars below. Dimensions are in Play cells.
## Each bridge, sling and balcony is material. No play-time scene logic.
const EXTENT := Vector2i(960,1216)
const SPAWN := Vector2(213,594)
const STEEL := 62
const PAINT := 63
const BRICK := 57
const GLASS := 72
const CYAN := 77
const AMBER := 79
const BRASS := 119
const WARM := Color("ffad61")
const COOL := Color("7bdfff")
const ROSE := Color("ff866c")


static func build(k: RefCounted) -> void:
	_distance(k)
	k.play(0,1186,960,30,40,17)
	k.play(0,1182,960,4,40,18)
	_spine(k,30,72,1110,28)
	_spine(k,893,118,1064,32)
	_spine(k,468,425,544,22)
	_spine(k,503,952,230,24)
	_viaduct(k)
	_belfry(k)
	_spinners(k)
	_exchange(k)
	_glassworks(k)
	_low_tide(k)


static func _viaduct(k: RefCounted) -> void:
	# West abutment. From the workshop door the eaves are a short catch.
	_spine(k,135,424,285,18)
	_balcony(k,51,418,172)
	_studio(k,143,608,93,80,0)
	_balcony(k,46,608,191)
	_balcony(k,147,517,155)
	_parcel(k,291,529,569,27,11)
	_lamp(k,193,529,8)
	_buttress(k,152,620,37,1)
	_balcony(k,137,671,340)
	_balcony(k,316,608,34)
	_spine(k,321,620,51,11)
	_buttress(k,468,683,44,-1)
	# The signal box hangs over the missing span. Sunfall on the centre
	# rosette takes both straps. Small cuts can pick them off separately.
	_balcony(k,342,481,142)
	_sling(k,390,493,562)
	_sling(k,418,493,562)
	k.play(386,520,36,9,PAINT,31)
	k.play(399,518,10,13,AMBER)
	k.play(397,520,14,9,AMBER)
	k.play(401,522,6,5,BRASS,42)
	_car(k,361,562,86,39)
	_balcony(k,452,608,154)
	_buttress(k,490,620,47,1)
	_lamp(k,476,620,11)
	# The other half of the viaduct crosses the sky on a narrow line
	# of removable anchor teeth, with room to swing below the street.
	_balcony(k,709,608,203)
	_buttress(k,893,620,64,-1)
	_balcony(k,489,521,186)
	_neck(k,663,533,570)
	_balcony(k,647,570,37)
	_balcony(k,721,496,180)
	_studio(k,758,608,135,111,1)
	_window_row(k,523,562,5,16)
	_swags(k,Vector2i(606,608),Vector2i(709,608),10)
	k.light(229,537,134,COOL,1.25)
	k.light(376,500,176,WARM,1.35)
	k.light(822,518,168,ROSE,1.15)


static func _belfry(k: RefCounted) -> void:
	# The western ropeway carries a two-storey repair shop. Losing the
	# lower cart leaves the roof and the clock above it usable.
	_balcony(k,38,87,329)
	_studio(k,58,87,92,60,1)
	_mast(k,85,27)
	_pitched(k,189,191,133)
	for x: int in [209,302]: _sling(k,x,99,192)
	_car(k,203,204,105,44)
	_parcel(k,230,248,290,46,17)
	_spine(k,58,172,112,18)
	_balcony(k,41,166,97)
	_balcony(k,66,275,82)
	_studio(k,58,418,113,81,2)
	_balcony(k,52,331,137)
	_balcony(k,256,388,112)
	_spine(k,337,400,81,14)
	_balcony(k,333,481,42)
	_buttress(k,337,400,28,-1)
	_clock(k,111,218,34)
	_clock(k,255,148,28)
	_swags(k,Vector2i(121,275),Vector2i(254,248),27)
	_swags(k,Vector2i(189,331),Vector2i(256,388),11)
	k.light(190,104,182,WARM,1.05)
	k.light(125,349,138,COOL,0.95)


static func _spinners(k: RefCounted) -> void:
	# A high dye loft over the clock court. Three bales have different
	# lengths and mass, with a wide clear fall between the receiving arms.
	_balcony(k,514,133,394)
	_buttress(k,893,145,78,-1)
	_studio(k,783,133,111,81,2)
	_mast(k,829,52)
	_pitched(k,521,67,104)
	_spine(k,536,80,53,10)
	_spine(k,599,80,53,10)
	_window_row(k,546,91,4,27)
	_parcel(k,554,145,192,31,14)
	_parcel(k,631,145,234,43,29)
	_parcel(k,704,145,202,24,42)
	_balcony(k,746,252,150)
	_studio(k,765,252,128,71,0)
	_balcony(k,474,292,111)
	_spine(k,477,304,121,13)
	_balcony(k,667,337,229)
	_studio(k,759,337,134,73,2)
	_parcel(k,706,349,397,69,25)
	_balcony(k,445,419,127)
	_buttress(k,490,431,38,1)
	_neck(k,531,431,476)
	_balcony(k,515,476,45)
	_clock(k,428,359,40)
	_swags(k,Vector2i(367,89),Vector2i(514,134),19)
	_swags(k,Vector2i(553,293),Vector2i(698,338),19)
	_swags(k,Vector2i(565,420),Vector2i(707,397),16)
	k.light(603,156,212,COOL,1.25)
	k.light(755,362,181,WARM,1.2)


static func _exchange(k: RefCounted) -> void:
	# The goods exchange is slung beneath the bridge. A porcelain crate
	# hangs from the exchange itself. Its drop is into a tiled cistern.
	_sling(k,205,683,752)
	_sling(k,281,683,752)
	_car(k,188,752,112,36)
	_parcel(k,245,788,842,28,17)
	_balcony(k,38,725,104)
	_balcony(k,51,824,126)
	_studio(k,58,824,89,86,1)
	_balcony(k,356,766,118)
	_studio(k,378,766,90,66,2)
	_pitched(k,375,699,106)
	_balcony(k,379,858,98)
	_neck(k,393,870,931)
	_balcony(k,364,931,61)
	_balcony(k,42,938,298)
	k.play(161,906,6,32,BRICK,10)
	k.play(304,906,6,32,BRICK,10)
	k.play(167,915,137,23,3)
	_lamp(k,134,836,12)
	_lamp(k,457,778,12)
	_clock(k,114,882,31)
	_swags(k,Vector2i(142,727),Vector2i(208,751),8)
	k.light(260,706,225,WARM,1.1)
	k.light(78,834,163,COOL,1.0)


static func _glassworks(k: RefCounted) -> void:
	# The glass couriers' suspended tram carries actual panes. One tram
	# has its own undercarriage to catch or lose independently.
	_sling(k,753,620,701)
	_sling(k,802,620,701)
	_car(k,725,701,105,40)
	_neck(k,749,741,790)
	_balcony(k,729,790,45)
	_balcony(k,474,704,133)
	_studio(k,490,704,91,61,0)
	_balcony(k,482,820,181)
	_parcel(k,624,832,886,53,16)
	_spine(k,544,832,120,15)
	_balcony(k,733,854,164)
	_studio(k,805,854,88,78,1)
	_pitched(k,799,774,104)
	_balcony(k,463,953,171)
	_clock(k,599,756,39)
	_swags(k,Vector2i(607,705),Vector2i(725,704),32)
	_swags(k,Vector2i(663,821),Vector2i(747,854),14)
	k.light(701,699,187,COOL,1.25)
	k.light(858,797,122,WARM,1.2)


static func _low_tide(k: RefCounted) -> void:
	# Cellars and the post barge landing. Enough low stone remains for
	# another catch even after the three stores above it come down.
	_balcony(k,49,1052,151)
	_studio(k,58,1052,112,92,0)
	_pitched(k,316,1032,140)
	_spine(k,439,1045,137,13)
	_balcony(k,325,1126,119)
	_studio(k,332,1126,107,81,1)
	_parcel(k,275,950,1012,67,20)
	_balcony(k,526,1087,159)
	_studio(k,527,1087,102,86,2)
	_spine(k,604,965,36,10)
	_balcony(k,739,958,164)
	_parcel(k,772,970,1036,72,33)
	_balcony(k,823,1102,74)
	_balcony(k,689,1140,92)
	_spine(k,724,1152,30,21)
	_buttress(k,893,970,42,-1)
	k.play(58,1170,381,12,3)
	k.play(527,1163,197,19,3)
	k.play(745,1163,148,19,3)
	_clock(k,698,984,46)
	_swags(k,Vector2i(198,1052),Vector2i(315,1034),17)
	k.light(297,1045,194,ROSE,1.0)


static func _spine(k: RefCounted, x: int, y: int, h: int, w: int) -> void:
	k.play(x,y,w,h,BRICK,8)
	k.play(x,y,3,h,40,18)
	k.play(x+w-3,y,3,h,40,18)
	if w >= 18: k.play(x+5,y,w-10,h,BRICK,41)
	for at: int in range(y+9,y+h-6,34):
		k.play(x,at,w,6,40,16)
		k.play(x+2,at+1,w-4,1,BRASS,49)


static func _balcony(k: RefCounted, x: int, y: int, w: int) -> void:
	# A continuous cool edge with cyan ceramic squares at the tie points.
	k.play(x,y,w,12,PAINT,43)
	k.play(x,y,w,2,STEEL,7)
	k.play(x,y+9,w,3,STEEL,6)
	for i: int in range(x+7,x+w-9,18):
		k.play(i,y+3,9,5,BRICK,10)
		k.play(i+3,y+3,3,3,BRASS,42)
	for edge: int in [x,x+w-6]:
		k.play(edge,y+2,6,7,STEEL,5)
		k.play(edge+1,y+3,4,4,CYAN)


static func _buttress(k: RefCounted, x: int, y: int, w: int, side: int) -> void:
	for i: int in 6:
		var span := roundi(w*pow(1.0-i/6.0,2.0))+4
		var left := x if side == 1 else x-span
		k.play(left,y+i*5,span,5,BRICK,10)
		k.play(left if side < 0 else left+span-3,y+i*5,3,5,BRASS,49)


static func _pitched(k: RefCounted, x: int, y: int, w: int) -> void:
	k.play(x,y+9,w,4,PAINT,20)
	for i: int in 3:
		var margin := (3-i)*5
		k.play(x+margin,y+i*3,w-2*margin,3,BRICK,10)
		k.play(x+margin,y+i*3,3,3,BRASS,42)
		k.play(x+w-margin-3,y+i*3,3,3,BRASS,42)
	k.play(x,y+8,6,2,CYAN)
	k.play(x+w-6,y+8,6,2,CYAN)


static func _lamp(k: RefCounted, x: int, y: int, l: int) -> void:
	k.play(x-1,y,2,l,BRASS,42)
	k.play(x-4,y+l,8,2,PAINT,19)
	k.play(x-3,y+l+2,6,7,GLASS,28)
	k.play(x-3,y+l+9,6,2,BRASS,49)


static func _sling(k: RefCounted, x: int, y: int, end: int) -> void:
	k.play(x-2,y,4,end-y,PAINT,31)
	for at: int in range(y+6,end-6,12):
		k.play(x-3,at,6,3,BRASS,49)
	k.play(x-4,end-6,8,6,AMBER)


static func _neck(k: RefCounted, x: int, y: int, end: int) -> void:
	_sling(k,x,y,end)
	k.play(x-5,end-19,10,6,AMBER)
	k.play(x-3,end-18,6,4,PAINT,31)


static func _parcel(k: RefCounted, x: int, y: int, top: int, w: int, h: int) -> void:
	_neck(k,x,y,top)
	var left := x-floori(w*0.5)
	k.play(left,top,w,h,PAINT,19)
	k.play(left,top,w,3,53,47)
	k.play(left,top+h-3,w,3,65)
	for at: int in [left+3,left+w-6]:
		k.play(at,top,3,h,BRASS,49)
	if h >= 18:
		k.play(left+7,top+5,w-14,h-10,81,55)
		k.play(x-2,top+5,4,h-10,PAINT,19)


static func _car(k: RefCounted, x: int, y: int, w: int, h: int) -> void:
	# Glass and enamel remain on Play. The falling room takes its lit
	# windows with it, leaving an empty opening between the abutments.
	k.play(x,y,w,6,PAINT,19)
	k.play(x,y,w,2,53,47)
	k.play(x+4,y+6,w-8,h-14,PAINT,19)
	k.play(x,y+h-8,w,8,PAINT,19)
	k.play(x,y+h-3,w,3,BRASS,49)
	for at: int in range(x+7,x+w-12,12):
		k.play(at,y+9,9,h-20,GLASS,28)
		k.play(at,y+14,9,2,BRASS,42)
		k.play(at+4,y+9,1,h-20,PAINT,19)
	for at: int in [x+2,x+w-6]:
		k.play(at,y,4,h,BRASS,49)


static func _studio(k: RefCounted, x: int, floor_y: int, w: int, h: int, trade: int) -> void:
	# Rear walls vary by occupation. Counters and products are shallow
	# dressing, keeping the pilot's working area clear all the way through.
	var top := floor_y-h
	_pitched(k,x,top-13,w)
	k.play(x+8,top,5,h,83,56)
	k.rear(x+4,top,w-9,h,63|(30<<16))
	k.rear(x+4,top+5,w-9,2,52)
	var col_count := floori((w-22)*0.05)
	_window_row(k,x+17,top+12,col_count,23)
	k.rear(x+14,top+37,w-24,3,52)
	for i: int in range(x+15,x+w-10,12):
		k.rear(i,top,8,6,63|(19<<16) if trade != 1 else 52)
		k.rear(i+1,top+6,6,2,119)
	k.rear(x+19,floor_y-11,w-32,4,65)
	k.rear(x+21,floor_y-7,4,7,52)
	k.rear(x+w-18,floor_y-7,4,7,52)
	match trade:
		0: # spools of wire and a compact winding rack
			for at: int in range(x+22,x+w-24,13):
				k.rear(at,floor_y-24,10,13,52)
				k.rear(at-1,floor_y-23,12,2,49)
				k.rear(at-1,floor_y-15,12,2,49)
				k.rear(at+2,floor_y-21,2,6,119)
		1: # glass lanterns and cooling flasks
			for at: int in range(x+22,x+w-24,18):
				k.rear(at,floor_y-22,11,11,72|(35<<16))
				k.rear(at+3,floor_y-26,5,4,72|(35<<16))
				k.rear(at+2,floor_y-20,2,5,114)
		2: # timber loom, hanging dyed cloth and bobbins
			for at: int in range(x+22,x+w-21,12):
				k.rear(at,top+42,8,h-55,63|(43<<16) if at%5 else 65)
				k.rear(at,floor_y-17,8,2,119)
				k.rear(at+2,floor_y-15,4,4,84)


static func _mast(k: RefCounted, x: int, y: int) -> void:
	k.play(x-1,y-26,3,26,BRASS,42)
	k.play(x-5,y-25,11,3,BRASS,49)
	k.play(x-2,y-27,5,5,GLASS,28)
	k.play(x+2,y-18,17,7,PAINT,19)
	k.play(x+19,y-16,6,4,PAINT,19)


static func _window_row(k: RefCounted, x: int, y: int, n: int, height: int) -> void:
	for i: int in n:
		var at := x+20*i
		var glass := 72|(28<<16) if (x+i)%5 < 2 else 72|(14<<16)
		k.rear(at,y+4,15,height-4,glass)
		k.rear(at+2,y+1,11,4,glass)
		k.rear(at+4,y,7,1,glass)
		k.rear(at+6,y,2,height,50)
		k.rear(at,y+7,15,2,50)


static func _clock(k: RefCounted, x: int, y: int, radius: int) -> void:
	# Recessed clock faces keep the civic skyline visible through a breach.
	for ring: Array in [[radius,50],[radius-3,52],[radius-6,63|(30<<16)]]:
		var r: int = ring[0]
		for dy: int in range(-r,r):
			var span := roundi(sqrt(r*r-pow(dy+0.5,2.0)))
			k.rear(x-span,y+dy,2*span,1,ring[1],"effects")
	for i: int in 12:
		var at := Vector2i((Vector2.UP.rotated(i*PI/6.0)*(radius-10)).round())
		k.rear(x+at.x-1,y+at.y-1,3,3,52,"effects")
	for i: int in radius-11:
		k.rear(x+i,y-floori(i*0.5),2,2,119,"effects")
		k.rear(x-floori(i*0.6),y-i,2,2,52,"effects")
	k.rear(x-3,y-3,6,6,119,"effects")


static func _swags(k: RefCounted, a: Vector2i, b: Vector2i, dip: int) -> void:
	var row := a.y
	var start := a.x
	for x: int in range(a.x+1,b.x+2):
		var t := float(x-a.x)/(b.x-a.x)
		var y := roundi(lerpf(a.y,b.y,t)+4*dip*t*(1-t))
		if (x-a.x)%19 == 0:
			k.rear(x-1,y,2,7,52)
			k.rear(x-2,y+6,4,6,72|(28<<16))
		if y == row and x <= b.x: continue
		k.rear(start,row,x-start+1,2,51)
		start = x
		row = y


static func _distance(k: RefCounted) -> void:
	# A receding skyline in three heights. Closely spaced clock houses
	# disappear into narrow shade at cellar level.
	for i: int in 18:
		var x := 5+i*53
		var top := 74+(i*137)%378
		k.rear(x,top,47,1216-top,63|(30<<16),"background")
		k.rear(x+5,top-8,37,8,49,"background")
		k.rear(x+11,top-15,25,7,49,"background")
		k.rear(x+22,top-45,3,33,52,"background")
		for j: int in range(top+12,1195,32):
			k.rear(x,j-6,47,3,50,"background")
			for col: int in 3:
				var lit := (i*3+col*7+floori(j/32.0))%13 < 2
				k.rear(x+5+13*col,j,9,15,52 if lit else 49,"background")
	# Tall silhouettes in the middle distance, staggered to leave small
	# glimpses of sky between the workshops and the neighbouring towers.
	for x: int in [12,260,436,615,844]:
		var y := 417+(x*31)%345
		k.rear(x,y,67,1216-y,50,"effects")
		k.rear(x+8,y-13,51,13,51,"effects")
		k.rear(x+30,y-53,5,40,52,"effects")
		for j: int in range(y+8,1189,41):
			k.rear(x+6,j,55,3,51,"effects")
			for col: int in 5:
				k.rear(x+7+11*col,j+9,6,14,49,"effects")
