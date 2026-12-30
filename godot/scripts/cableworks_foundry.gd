extends RefCounted

## A gravity-fed quench yard. The ram, the lids over the two races and the
## loads above the casting pits are continuous Play cells until their pins
## are severed. No mechanism depends on a player position or timer.
const EXTENT := Vector2i(1024, 704)
const SPAWN := Vector2(164, 276)
const WATER := 3
const LAVA := 8
const STEEL := 62
const OXIDE := 63
const BRASS := 119
const BRICK := 57
const CAST := 58
const CYAN := 77
const AMBER := 79
const DEEP := Color("489bff")
const MINT := Color("65ffe1")
const FIRE := Color("ffaa5c")


static func build(k: RefCounted) -> void:
	k.play(0,672,1024,32,40,17)
	k.play(0,662,1024,10,CAST,52)
	_pier(k,4,76,662,12)
	_pier(k,1008,164,662,12)
	_receiving(k)
	_ram_house(k)
	_cast_house(k)
	_tailrace(k)
	_clerestory(k)


static func _receiving(k: RefCounted) -> void:
	# Ninety-six cells of bridge hang over sixty-eight cells of open water.
	# Both ends have fourteen cells to land on if released straight.
	_pier(k,116,0,202,20)
	_pier(k,116,202,290,12)
	_pier(k,116,290,662,24)
	_pier(k,177,290,662,31)
	_pier(k,280,290,662,28)
	_deck(k,14,114,114)
	_deck(k,132,577,56)
	k.play(126,300,84,9,CAST,4)
	for course in 5:
		k.play(115,309+course*5,84-course*14,5,BRICK,10)
		k.play(275,300+course*6,92-course*14,6,BRICK,8)
	_deck(k,116,290,94)
	_deck(k,278,290,124)
	_deck(k,116,190,266)
	k.play(124,182,232,8,STEEL,6)
	for beam in range(134,352,22): k.play(beam,184,12,4,STEEL,5)
	_load(k,244,200,246,96,8)
	# Upper header, western sluice and its grated bypass. The amber sill
	# opens down into the trench, even with the bridge on its seats.
	k.play(16,195,100,71,WATER)
	k.play(16,266,100,8,CAST,39)
	_plug(k,90,266,16,8)
	_deck(k,92,106,96)
	_deck(k,305,122,77)
	# The travelling crane runs from a separate roof head. Sending the
	# upper sluice away must not sever the only load path to the pump.
	_pier(k,352,0,198,30)
	for ledge in [35,78,154]:
		k.play(349,ledge,36,6,STEEL,45)
		k.play(350,ledge+1,34,1,BRASS,42)
	# A spillway lip feeds the adjacent cistern when the header comes down.
	k.play(116,337,24,27,0)
	k.play(116,364,24,3,70,59)
	_plug(k,177,345,31,16)
	k.play(16,385,374,14,BRICK,8)
	k.play(16,385,374,3,CAST,39)
	k.play(16,367,100,18,WATER)
	k.play(140,367,37,18,WATER)
	k.play(208,367,72,18,WATER)
	k.play(308,367,82,18,WATER)
	_plug(k,318,385,18,14)
	_plug(k,80,385,18,14)
	_plug(k,232,385,18,14)
	# Dry shoulders in the collection pit can be reached from the water.
	_deck(k,16,330,52)
	_deck(k,340,345,53)
	k.light(168,203,137,MINT,1.6)
	k.light(290,204,148,FIRE,1.3)
	k.light(84,283,124,DEEP,1.6)


static func _ram_house(k: RefCounted) -> void:
	# One-stroke displacement pump. The left bank is high. The right one
	# is a weir spilling into the annealing bath. There is no liquid device
	# or independent source in this World while Structures holds its lease.
	_deck(k,379,163,121)
	_pier(k,390,290,662,12)
	_pier(k,478,321,421,12)
	k.play(402,410,88,44,CAST,39)
	_pier(k,402,454,662,22)
	_pier(k,464,454,662,26)
	for i in 3:
		k.play(424,454+i*6,18-i*5,6,BRICK,8)
		k.play(446+i*5,454+i*6,18-i*5,6,BRICK,8)
	k.play(402,326,76,84,WATER)
	_load(k,435,173,245,56,37)
	for x: int in [411,452]:
		k.play(x,249,7,27,BRASS,42)
		k.play(x+2,253,3,19,STEEL,40)
	k.play(409,277,52,3,STEEL,7)
	# The spill tray drains into the deep gallery under the pumps.
	k.play(490,410,148,11,CAST,39)
	_plug(k,562,410,16,11)
	_pier(k,626,272,662,12)
	_deck(k,555,272,95)
	_deck(k,610,352,20)
	_deck(k,622,201,98)
	_pier(k,624,201,272,14)
	for at: int in range(328,394,13):
		k.play(479,at,5,2,70,59)
	k.light(464,175,193,MINT,1.5)
	k.light(571,288,158,DEEP,1.55)


static func _plug(k: RefCounted,x: int,y: int,w: int,h: int) -> void:
	k.play(x,y,w,h,OXIDE,31)
	k.play(x+3,y+1,w-6,h-2,AMBER)
	k.play(x+4,y+2,w-8,h-4,BRASS,42)


static func _pier(k: RefCounted,x: int,y: int,end: int,w: int) -> void:
	k.play(x,y,w,end-y,BRICK,8)
	k.play(x,y,3,end-y,CAST,39)
	k.play(x+w-2,y,2,end-y,STEEL,40)
	for line in range(y+7,end-4,36):
		k.play(x,line,w,3,BRICK,10)
		k.play(x+2,line,w-5,1,BRASS,42)


static func _deck(k: RefCounted,x: int,y: int,w: int) -> void:
	k.play(x,y,w,10,STEEL,5)
	k.play(x,y,w,3,STEEL,44)
	k.play(x,y+7,w,3,STEEL,40)
	k.play(x,y+8,w,1,STEEL,7)
	for edge: int in [x,x+w-6]: k.play(edge,y+2,6,3,CYAN)
	for bolt in range(x+11,x+w-10,15): k.play(bolt,y+4,2,2,BRASS,42)


static func _load(k: RefCounted,x: int,rail: int,y: int,w: int,h: int) -> void:
	k.play(x-7,rail,14,4,STEEL,6)
	k.play(x-2,rail+4,4,y-rail-4,OXIDE,31)
	var collar := floori((rail+y)*0.5)
	k.play(x-5,collar-3,10,6,AMBER)
	k.play(x-3,collar-2,6,4,BRASS,42)
	k.play(x-8,y-4,16,4,BRASS,49)
	var left := x-floori(w*0.5)
	k.play(left,y,w,h,OXIDE,19)
	k.play(left,y,w,2,53,47)
	k.play(left,y+h-2,w,2,65)
	for rivet in range(left+3,left+w-3,15):
		k.play(rivet,y+2,3,h-4,BRASS,49)


static func _cast_house(k: RefCounted) -> void:
	# An old firebrick-lined ironworks built up against the dry side of
	# the pump. Its roof is open over the ladle, with stairs of corbels
	# under the stacks rather than a second straight gantry.
	_stack(k,647,57,201)
	_stack(k,930,39,164)
	_deck(k,825,164,191)
	_load(k,856,174,243,57,28)
	_deck(k,648,277,61)
	_deck(k,909,277,99)
	_pier(k,661,211,277,13)
	_pier(k,964,174,277,12)
	_deck(k,625,402,383)
	# The two crucibles drain toward each other. Neither needs to be opened.
	# A slug of real Lava can be quenched here or spilled into the moulds.
	_crucible(k,653,304,114,false)
	_crucible(k,812,304,134,true)
	_deck(k,724,424,144)
	_pier(k,786,412,424,14)
	_load(k,761,434,486,51,10)
	_load(k,830,434,501,44,10)
	_deck(k,638,529,115)
	_deck(k,881,527,127)
	for x: int in [725,753,781,809,837,865]:
		k.play(x,590,20,72,104)
		k.play(x,590,20,7,BRICK,41)
		k.play(x+5,590,10,21,0)
		k.play(x+7,611,6,3,53,47)
	k.play(717,615,175,47,BRICK,41)
	_deck(k,923,589,85)
	# Filter barrel in the tall seam between the chimneys.
	_deck(k,650,94,127)
	_load(k,749,104,153,32,24)
	k.light(725,213,163,FIRE,1.35)
	k.light(933,182,169,MINT,1.35)
	k.light(795,443,182,FIRE,1.7)


static func _stack(k: RefCounted,x: int,y: int,end: int) -> void:
	for row in range(y,end,8):
		var half := 8+floori((row-y)/13.0)
		k.play(x-half,row,half*2,mini(8,end-row),43,50)
		k.play(x-half+4,row,4,mini(8,end-row),BRICK,8)
		if (row-y)%40 == 0: k.play(x-half-2,row,2*half+4,3,STEEL,40)
	k.play(x-14,y,28,6,CAST,2)
	k.play(x-9,y,18,3,STEEL,5)


static func _crucible(k: RefCounted,x: int,y: int,w: int,hot: bool) -> void:
	var liner := 104 if hot else 70
	var sill := x+4 if hot else x+w-12
	k.play(x,y,w,98,BRICK,41 if hot else 10)
	k.play(x+6,y,w-12,90,liner)
	k.play(x+12,y,w-24,84,0)
	k.play(x+12,y+23,w-24,61,LAVA if hot else WATER)
	for edge: int in [x,x+w-14]:
		k.play(edge,y-2,14,6,STEEL,45)
		k.play(edge+1,y+1,4,2,CYAN)
	# Stepped lining keeps the bath clear of the casting plugs below.
	for i in 5:
		k.play(x+12,y+64+i*4,4+i*4,4,liner)
		k.play(x+w-16-i*4,y+64+i*4,4+i*4,4,liner)
	_plug(k,sill-4,y+43,12,13)


static func _tailrace(k: RefCounted) -> void:
	# Lower wheel room and two connected sumps. The narrow neck over
	# the west grate admits a probe where a chassis cannot follow it.
	_deck(k,16,503,122)
	_deck(k,210,503,180)
	_pier(k,16,593,662,14)
	_deck(k,16,583,214)
	_pier(k,221,593,662,9)
	_deck(k,322,579,68)
	_load(k,158,399,451,26,17)
	_load(k,247,399,457,41,9)
	# The west inspection door opens onto two sealed maintenance ports.
	# Breaking a port cuts into the load path of the landing directly above.
	k.play(116,464,24,39,0)
	_plug(k,177,535,31,16)
	_plug(k,280,554,28,16)
	k.play(116,460,24,4,STEEL,45)
	k.play(184,520,24,4,STEEL,45)
	k.play(280,541,24,4,STEEL,45)
	# An outlet recess with a painted cap and a buried pocket of sand.
	k.play(30,543,69,40,43,51)
	k.play(30,550,60,33,2)
	k.play(87,555,12,15,OXIDE,31)
	k.play(95,558,4,9,AMBER)
	# A timber boom drops free if its two hangers go. A partial cut
	# leaves a useful edge for a rope above the race.
	k.play(502,523,107,12,46,12)
	k.play(507,531,97,4,STEEL,6)
	for x: int in [516,595]:
		k.play(x-2,421,4,102,STEEL,5)
		k.play(x-5,462,10,8,AMBER)
		k.play(x-8,517,16,6,BRASS,49)
	_deck(k,487,584,29)
	_deck(k,543,583,83)
	k.play(490,626,136,36,WATER)
	k.play(424,636,40,26,WATER)
	k.play(230,637,50,25,WATER)
	k.play(308,637,82,25,WATER)
	k.play(30,647,86,15,WATER)
	k.play(140,647,37,15,WATER)
	k.play(208,647,13,15,WATER)
	_plug(k,390,632,34,14)
	k.light(164,410,173,MINT,1.4)
	k.light(300,521,167,DEEP,1.6)
	k.light(507,442,215,MINT,1.3)
	k.light(689,545,122,FIRE,1.4)


# On the far plane the sawtooth roofs turn to red glass above the heat.
# The dark glass in the nave is deliberately dimmer than a cyan deck lip.
static func _clerestory(k: RefCounted) -> void:
	var iron := CyberMaterialFinish.value(STEEL,5)
	var shadow := CyberMaterialFinish.value(BRICK,8)
	for tooth in 8:
		var x := tooth*128
		var h := 36+(tooth%3)*12
		var pane := CyberMaterialFinish.value(72,61 if tooth>=5 else 35)
		k.rear(x,h+52,128,606-h,shadow,"background")
		for i in 16:
			k.rear(x+i*8,h+45-i*3,8,7+i*3,iron,"background")
			k.rear(x+i*8,h+45-i*3,8,2,54,"background")
			if i>2 and i%4!=0: k.rear(x+i*8,h+50-i*3,8,i*3-2,pane,"background")
		for bay in 2:
			_arch(k,x+32+bay*64,h+86,294,pane)
		_arch(k,x+64,370,568,CyberMaterialFinish.value(72,14))
		k.rear(x,298,128,7,iron,"effects")
		k.rear(x,441,128,7,iron,"background")
		for post: int in [x+4,x+118]:
			k.rear(post,h+56,6,606-h,iron,"effects")
			for band in range(h+56,650,81):
				k.rear(post-2,band,10,6,51,"effects")
	for row: Array in [[44,174,226],[96,303,311],[350,334,398],[537,211,376],
			[572,219,379],[684,124,261],[706,128,261],[961,193,264],
			[535,417,623],[243,420,623],[938,438,653],[676,428,652]]:
		_pipe(k,row[0],row[1],row[2])
	for trunk: Array in [[44,171,70],[52,310,312],[529,206,197],[942,256,75],
			[195,624,373],[650,638,324]]:
		k.rear(trunk[0],trunk[1],trunk[2],6,68)
		k.rear(trunk[0],trunk[1]+1,trunk[2],1,54)
	# A paired switchgear housing at the rim of the reservoir. The copper
	# conduit follows the drain down to the cross-race.
	for x: int in [36,65]:
		k.rear(x,126,18,36,iron)
		k.rear(x+3,130,12,15,72)
		for slot in 3: k.rear(x+4,149+slot*3,10,1,65)
	_pipe(k,90,134,263)
	_wheel(k,91,158,13)
	_wheel(k,436,132,32)
	_wheel(k,505,354,14)
	_wheel(k,326,552,35)
	_wheel(k,125,563,21)
	_wheel(k,688,494,27)
	# Rams run on a pair of enamel guide rails. Glazed bands on the
	# pressure well echo the changing free surface.
	for x: int in [405,463]:
		k.rear(x,173,6,238,CyberMaterialFinish.value(OXIDE,43))
		for y in range(188,400,37): k.rear(x-1,y,8,3,52)
	for x: int in [102,469,616]:
		var top := 196 if x==102 else 324
		var end := 266 if x==102 else 410
		k.rear(x,top,6,end-top,iron)
		for i in range(top+3,end,7):
			k.rear(x,i,5 if i%2 else 3,1,114)
	# Flue dampers and ladders over the ceramic vats.
	for x: int in [675,831,967]:
		k.rear(x,182,16,124,50)
		for slot in range(185,300,8): k.rear(x+2,slot,12,4,64)
		k.rear(x-3,239,22,3,65)


static func _arch(k: RefCounted,x: int,cap: int,end: int,pane: int) -> void:
	var iron := CyberMaterialFinish.value(STEEL,5)
	k.rear(x-25,cap,50,end-cap,iron,"effects")
	k.rear(x-21,cap,42,end-cap-5,pane,"effects")
	for row in range(-25,0):
		var outer := roundi(sqrt(625.0-row*row))
		k.rear(x-outer,cap+row,2*outer,1,iron,"effects")
		if row > -21:
			var inner := roundi(sqrt(441.0-row*row))
			k.rear(x-inner,cap+row,inner*2,1,pane,"effects")
	for bar: int in [-10,0,10]: k.rear(x+bar-1,cap-18,2,end-cap+18,50,"effects")
	for beam in range(cap,end,24): k.rear(x-21,beam,42,3,iron,"effects")
	k.rear(x-27,end-4,54,4,51,"effects")


static func _pipe(k: RefCounted,x: int,y: int,end: int) -> void:
	k.rear(x-4,y,8,end-y,CyberMaterialFinish.value(69,48))
	k.rear(x-2,y,1,end-y,54)
	for band in range(y+2,end-5,39):
		k.rear(x-6,band,12,5,52)
		k.rear(x-6,band+1,12,1,69)


static func _wheel(k: RefCounted,x: int,y: int,r: int) -> void:
	var iron := CyberMaterialFinish.value(STEEL,5)
	var patina := CyberMaterialFinish.value(69,48)
	for ring: Array in [[r,iron],[r-2,patina],[r-4,iron]]:
		var radius: int = ring[0]
		for row in range(-radius,radius):
			var half := roundi(sqrt(radius*radius-pow(row+0.5,2.0)))
			k.rear(x-half,y+row,half*2,1,ring[1])
	# Eight swept vanes and stepped bearings.
	for blade in 8:
		for step in range(3,r-3,2):
			var angle := blade*PI/4.0+step*0.6/r
			k.rear(x+roundi(cos(angle)*step)-2,y+roundi(sin(angle)*step)-2,4,4,54)
	k.rear(x-6,y-4,12,8,52)
	k.rear(x-4,y-6,8,12,52)
	k.rear(x-3,y-3,6,6,iron)
	k.rear(x-1,y-1,2,2,BRASS)
