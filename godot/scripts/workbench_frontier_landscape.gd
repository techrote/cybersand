extends RefCounted

## The Lantern Line. Pure integer recipes for an ordinary 4096 × 512 Play plane.
## A page owns exactly its columns. Only the heights at the two abutments
## depend on the adjoining span. No mutable generation state or scene access.
const S = preload("res://scripts/workbench_setup.gd")
const Format = preload("res://scripts/workbench_frontier_format.gd")
const WIDTH := Format.WIDTH
const COUNT := Format.COUNT
const FLOOR_Y := 496
const DISTRICTS := ["Copperhead", "Lumen Grove", "Dry Sluices", "Glacier Teeth",
	"Mirror Works", "Ash Exchange", "Signal Forest", "Last Light"]
const LEVELS := [316,316,316,316,316,303,289,274,259,267,280,294,304,318,332,343,
	346,334,322,308,293,278,265,254,260,273,289,301,313,302,288,282,274]
# Road surface, rock, structural shadow, facing, light.
const INKS := [
	[S.CHALK,S.ADOBE,S.BASALT,S.RAMMED_EARTH,S.GLASS_BLOCK],
	[S.PHOSPHOR,S.BARE_IRON,S.OBSIDIAN,S.POLYMER,S.QUARTZ],
	[S.MARBLE,S.RAMMED_EARTH,S.BASALT,S.ZINC,S.PHOSPHOR],
	[S.FROSTED_GLASS,S.POLYMER,S.BASALT,S.GLASS_BLOCK,S.QUARTZ],
	[S.GLASS_BLOCK,S.WALL,S.OBSIDIAN,S.ZINC,S.PHOSPHOR],
	[S.ADOBE,S.BASALT,S.OBSIDIAN,S.RAMMED_EARTH,S.CHALK],
	[S.QUARTZ,S.BARE_IRON,S.BASALT,S.PHOSPHOR,S.ADOBE],
	[S.PHOSPHOR,S.POLYMER,S.OBSIDIAN,S.FROSTED_GLASS,S.MARBLE],
]
const ARCHES := [[42,26,15,8,5,2],[47,33,19,9,4,2],[35,19,14,10,7,4]]


static func _pick(seed_value: int, span: int, stream: int, count: int) -> int:
	var n := ((seed_value & 0x7fffffff) + span*7919 + stream*47237) & 0x7fffffff
	n = ((n ^ (n >> 15))*48271) & 0x7fffffff
	return (n ^ (n >> 12)) % count


static func _level(i: int, seed_value: int) -> int:
	return int(LEVELS[i]) + (0 if i<=4 else _pick(seed_value,i,1,5)-2)


# 32 four-cell treads. Endpoint difference <= 20, bow <= 3, hence
# (20+2*3)/32 < 1 cell of rise per tread even across page boundaries.
static func _height(a: int, b: int, bow: int, tread: int) -> int:
	return (a*(32-tread)+b*tread+bow*2*mini(tread,32-tread)+16) >> 5


static func surface_y(x: int, seed_value: int) -> int:
	if x<0 or x>=WIDTH*COUNT: return -1
	var i := x >> 7
	return _height(_level(i,seed_value),_level(i+1,seed_value),
		0 if i<4 else _pick(seed_value,i,2,7)-3,(x%WIDTH) >> 2)


static func tile(index: int, seed_value: int) -> Array[Array]:
	var out: Array[Array] = []
	if index<0 or index>=COUNT: return out
	var x := index*WIDTH
	var district := index >> 2
	var ink: Array = INKS[district]
	var a := _level(index,seed_value)
	var b := _level(index+1,seed_value)
	var bow := 0 if index<4 else _pick(seed_value,index,2,7)-3
	var soffit := maxi(a,b)+6
	var start := 0
	while start<32:
		var y := _height(a,b,bow,start)
		var end := start+1
		while end<32 and _height(a,b,bow,end)==y: end += 1
		out.append([x+4*start,y,4*(end-start),2,ink[0]])
		out.append([x+4*start,y+2,4*(end-start),soffit-y-2,ink[1]])
		start = end
	out.append([x,soffit,WIDTH,1,ink[2]])
	_vault(out,x,soffit+1,ink,ARCHES[_pick(seed_value,index,3,3)])
	out.append([x,FLOOR_Y,WIDTH,2,ink[3]])
	var variant := _pick(seed_value,index,4,101)
	if index>=4 and index%4!=3:
		_sky(out,x,ink,district,variant)
	# Leave room for the dynamic charge until all fixed runs are present.
	if index in [2,8,10,21,23,30]:
		_hopper(out,x+64,soffit+1,ink,variant)
	elif index%4==3 or district==4:
		_wheel(out,x+49+variant%31,ink,variant)
	elif district in [1,6]:
		_grove(out,x,ink,variant)
	elif district in [3,7]:
		_spires(out,x,ink,variant)
	else:
		_stacks(out,x,ink,variant)
	return out


static func _vault(out: Array[Array], x: int, roof: int, p: Array, profile: Array) -> void:
	# Thin vertical piers and a stepped two-tone intrados frame the void.
	for edge: int in [x,x+125]:
		out.append([edge,roof,3,FLOOR_Y-roof,p[2]])
	var y := roof
	for i: int in profile.size():
		var w: int = profile[i]
		var h := 3+i
		if w>2:
			out.append([x+3,y,w-2,h,p[3]])
			out.append([x+127-w,y,w-2,h,p[3]])
		out.append([x+1+w,y,2,h,p[0]])
		out.append([x+125-w,y,2,h,p[0]])
		y += h


static func _sky(out: Array[Array], x: int, p: Array, district: int, v: int) -> void:
	if district in [1,3,6,7]:
		# Pendant prisms. Long cables leave the main passage open.
		for i: int in 3:
			var cx := x+22+39*i+(v*(i+2))%9-4
			var h := 48+(v*5+i*29)%72
			out.append([cx,0,1,h,p[2]])
			out.append([cx-2,h,5,6,p[3]])
			out.append([cx-6,h+6,13,7,p[1]])
			out.append([cx-3,h+13,7,7,p[3]])
			out.append([cx-1,h+20,3,8,p[4]])
	else:
		var h := 56+v%42
		var car := x+25+(v*7)%55
		for mast: int in [x+21,x+104]:
			out.append([mast,0,2,h,p[2]])
		out.append([x+13,h,102,3,p[3]])
		out.append([car,h+3,22,5,p[1]])
		out.append([car+3,h+8,16,3,p[4]])
		out.append([car+10,h+11,1,32,p[3]])
		out.append([car+4,h+43,13,3,p[0]])
		for fork: int in [car+4,car+15]:
			out.append([fork,h+46,2,8,p[3]])


static func _hopper(out: Array[Array], cx: int, roof: int, p: Array, v: int) -> void:
	var y := roof+40
	for cable: int in [cx-8,cx+6]:
		out.append([cable,roof,2,40,p[3]])
	out.append([cx-26,y,52,3,p[0]])
	for wall: int in [cx-26,cx+23]:
		out.append([wall,y+3,3,49,p[3]])
	for i: int in 4:
		var w := (i+1)*4
		out.append([cx-23,y+32+i*5,w,5,p[1]])
		out.append([cx+23-w,y+32+i*5,w,5,p[1]])
	out.append([cx-26,y+52,19,3,p[2]])
	out.append([cx+7,y+52,19,3,p[2]])
	out.append([cx-7,y+52,14,3,S.PHOSPHOR])
	# Erasing the luminous slide discharges the hopper onto the lower rail.
	out.append([cx-18+v%7,y+6,30,8,S.SAND])


static func _stacks(out: Array[Array], x: int, p: Array, v: int) -> void:
	var base := FLOOR_Y-3
	out.append([x+14,base,99,3,p[2]])
	for i: int in 3:
		var left := x+20+34*i+v%7
		var h := 28+(v+i*31)%49
		out.append([left,base-h,5,h,p[3]])
		out.append([left+5,base-h,2,h,p[2]])
		out.append([left-2,base-h-3,11,3,p[4]])
		out.append([left,base-h-8,7,5,p[1]])
		out.append([left+2,base-h-20,1,12,p[0]])


static func _grove(out: Array[Array], x: int, p: Array, v: int) -> void:
	for i: int in 3:
		var cx := x+22+41*i+(v+i)%5
		var h := 37+(v*7+27*i)%39
		var y := FLOOR_Y-h
		out.append([cx-1,y,3,h,p[1]])
		out.append([cx-8,y-4,17,4,p[3]])
		out.append([cx-15,y-7,31,3,p[0]])
		out.append([cx-9,y-10,19,3,p[3]])
		out.append([cx-3,y-13,7,3,p[4]])
		for edge: int in [cx-15,cx+14]:
			out.append([edge,y-4,2,9,p[3]])
			out.append([edge,y+5,2,3,p[4]])


static func _spires(out: Array[Array], x: int, p: Array, v: int) -> void:
	for i: int in 4:
		var cx := x+15+30*i+(v*i)%9
		var h := 18+(v*11+17*i)%41
		var y := FLOOR_Y-h
		out.append([cx-4,y,6,h,p[1]])
		out.append([cx+2,y,3,h,p[3]])
		out.append([cx-3,y-6,7,6,p[3]])
		out.append([cx-1,y-13,4,7,p[0]])
		out.append([cx,y-18,2,5,p[4]])


static func _wheel(out: Array[Array], cx: int, p: Array, v: int) -> void:
	# Thin scalloped rim surrounding an open lens on a raised instrument.
	var h := 19+v%23
	var y := FLOOR_Y-h-52
	var radii := [9,16,21,24,26,27,27,27,26,24,21,16,9]
	for i: int in radii.size():
		var r: int = radii[i]
		if i==0 or i==12:
			out.append([cx-r,y+4*i,r*2,4,p[0]])
			continue
		var edge: int = mini(radii[i-1],radii[i+1])-2
		out.append([cx-r,y+4*i,r-edge,4,p[3]])
		out.append([cx+edge,y+4*i,r-edge,4,p[1]])
		if i==6:
			out.append([cx-edge,y+4*i,edge-5,4,p[2]])
			out.append([cx+5,y+4*i,edge-5,4,p[2]])
			out.append([cx-5,y+4*i,10,4,p[4]])
	out.append([cx-3,y+52,6,h,p[3]])
