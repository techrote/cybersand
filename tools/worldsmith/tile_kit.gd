extends SceneTree
## The families of tiles that come with the program, drawn from a few rules and written as data.
## Every one repeats without a seam, because everything is drawn round the edges of its tile.
## godot --headless --path godot --script ../tools/worldsmith/tile_kit.gd
const Tiles := preload("res://scripts/worldsmith/tiles.gd")
const Foundry := preload("res://scripts/workbench_art_foundry.gd")
const FACET := 40 | 16 << 16
const DEEP := 40 | 17 << 16
const CUT := 40 | 18 << 16
const EARTH := 109 | 36 << 16
const IRON := 109 | 57 << 16
const LOAM := 214 | 58 << 16
const SLATE := 49 | 53 << 16
const MOSS := 97 | 22 << 16
const BLOOM := 97 | 23 << 16
const DRY := 97 | 24 << 16
const LEAF := 97 | 38 << 16
const BARK := 46 | 37 << 16
const TAR := 46 | 3 << 16
const SILVER := 46 | 11 << 16
const TRUNK := 83 | 56 << 16
const SALT := 245 | 75 << 16
const MATTE := 62 | 5 << 16
const SCORED := 62 | 6 << 16
const PALE := 62 | 7 << 16
const STUDS := 62 | 114 << 16
const SPLICE := 62 | 115 << 16
const GREASE := 62 | 119 << 16
const TEAL := 62 | 120 << 16
const BURNT := 62 | 121 << 16
const OXIDE := 63 | 19 << 16
const CHIPPED := 63 | 124 << 16
const HAZARD := 63 | 122 << 16
const SHEET := 64 | 105 << 16
const RUSTED := 64 | 106 << 16
const FLEMISH := 43 | 50 << 16
const SOAKED := 43 | 51 << 16
const GRIME := 57 | 125 << 16
const PLUM := 57 | 104 << 16
const SOOT := 57 | 8 << 16
const MESH := 311 | 93 << 16
const BONE := 68 | 108 << 16
const GRILLE := 68 | 109 << 16
const CABLE := 314 | 100 << 16
const AMBER := 314 | 99 << 16
const PORCELAIN := 70 | 59 << 16
const CELADON := 57 | 103 << 16

var dice := RandomNumberGenerator.new()
var bad := 0


class Pad:
	var w: int
	var h: int
	var v := PackedInt32Array()
	func _init(a: int, b: int, all := 0) -> void:
		w = a
		h = b
		v.resize(a*b)
		v.fill(all)
	# Round the edges, so that the right of one tile goes on in the left of the next.
	func put(x: int, y: int, value: int) -> void: v[posmod(y,h)*w+posmod(x,w)] = value
	func at(x: int, y: int) -> int: return v[posmod(y,h)*w+posmod(x,w)]
	func box(x: int, y: int, a: int, b: int, value: int) -> void: for j: int in b: for i: int in a: put(x+i,y+j,value)
	func line(a: Vector2, b: Vector2, wide: float, value: int) -> void:
		for s: int in int(a.distance_to(b)*1.5)+2:
			var p := a.lerp(b,s/(a.distance_to(b)*1.5+1.0))
			for j: int in range(floori(-wide/2),ceili(wide/2)): for i: int in range(floori(-wide/2),ceili(wide/2)): put(roundi(p.x+i),roundi(p.y+j),value)
	func rows(hole := -7) -> Array:
		# Foundry leaves nothing out but 0, so a hole is written as itself and named after.
		return Foundry.pack(v,Vector2i(w,h)).map(func(r: Array) -> Array: return [r[0],r[1],r[2],r[3],0 if r[4] == hole else r[4]])


func tile(role: String, state: String, weight: float, pads: Dictionary, mirror := true, turn := false) -> Dictionary:
	var cells := {}
	for id: String in pads:
		var rows: Array = pads[id].rows()
		if not rows.is_empty(): cells[id] = rows
	return {"role":role,"state":state,"weight":weight,"mirror":mirror,"turn":turn,"cells":cells}


func strip(side: String, state: String, weight: float, pad: Pad) -> Dictionary: return {"side":side,"state":state,"weight":weight,"cells":pad.rows()}
func band(deep := 0, long := 16, plane := "play", strips := []) -> Dictionary: return {"deep":deep,"long":long,"plane":plane,"strips":strips}


func family(title: String, category: String, note: String, mode: String, size: Vector2i, tiles: Array, rim := band(), over := band(0,16,"effects"), more := {}) -> void:
	var f := {"format":Tiles.FORMAT,"version":1,"looks":CyberMaterialFinish.VERSION,"title":title,"note":note,"category":category,"tags":[category.to_lower(),mode],"mode":mode,"tile":[size.x,size.y],"stagger":0.0,"soft":false,"tiles":tiles,"rim":rim,"over":over}.merged(more,true)
	if mode == "behind" and f.rim.plane == "play": f.rim.plane = "scripted"
	var why := Tiles.problem(f)
	if not why.is_empty():
		push_error("TILES %s: %s" % [title,why])
		bad += 1
		return
	var path := Tiles.FOLDER+title.to_lower().replace(" ","-").replace(",","")+Tiles.SUFFIX
	var text := JSON.stringify(Tiles.canonical(f))
	FileAccess.open(path,FileAccess.WRITE).store_string(text)
	var rows := 0
	for t: Dictionary in tiles: for id: String in t.cells: rows += t.cells[id].size()
	print("TILES %s: %d tiles, %d strips, %d boxes, %d kB" % [title,tiles.size(),rim.strips.size()+over.strips.size(),rows,text.length()/1024])


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Tiles.FOLDER))
	for path: String in DirAccess.get_files_at(Tiles.FOLDER): if path.ends_with(Tiles.SUFFIX): DirAccess.remove_absolute(ProjectSettings.globalize_path(Tiles.FOLDER+path))
	rock()
	strata()
	slate()
	bark()
	roots()
	canopy()
	panels()
	brick()
	corrugated()
	vents()
	cables()
	glazed()
	looks()
	print("TILES done, %d failed" % bad)
	quit(1 if bad > 0 else 0)


# Cells of a broken plane: whichever middle is nearest, counted round the edges.
# Near the edges they are the same ones in every tile of a family, so any two go together.
func facets(size: int, count: int, inks: Array, family_ := 7) -> Pad:
	var out := Pad.new(size,size)
	var spots := []
	var own := dice.seed
	dice.seed = family_
	var margin := 11.0
	for i: int in 500:
		var p := Vector2(dice.randf()*size,dice.randf()*size)
		if p.x > margin and p.x < size-margin and p.y > margin and p.y < size-margin: continue
		if spots.any(func(s: Array) -> bool:
			var d: Vector2 = (s[0]-p).abs()
			return Vector2(minf(d.x,size-d.x),minf(d.y,size-d.y)).length() < 9.0): continue
		spots.append([p,[DEEP,DEEP,DEEP,FACET,DEEP,DEEP,DEEP][dice.randi()%7]])
	var rim := spots.size()
	dice.seed = own
	for i: int in 900:
		if spots.size() >= rim+count: break
		var p := Vector2(dice.randf_range(margin+6.0,size-margin-6.0),dice.randf_range(margin+6.0,size-margin-6.0))
		if spots.any(func(s: Array) -> bool: return s[0].distance_to(p) < 7.5): continue
		spots.append([p,inks[dice.randi()%inks.size()]])
	for y: int in size: for x: int in size:
		var best := 1e9
		var ink := 0
		for s: Array in spots:
			var d: Vector2 = (Vector2(x,y)-s[0]).abs()
			d = Vector2(minf(d.x,size-d.x),minf(d.y,size-d.y))
			if d.length_squared() < best:
				best = d.length_squared()
				ink = s[1]
		out.put(x,y,ink)
	return out


func rock() -> void:
	var size := 112
	var tiles := []
	for n: int in 4:
		dice.seed = 11+n
		tiles.append(tile("fill","sound",1.0,{"play":facets(size,70,[DEEP,DEEP,FACET,DEEP,DEEP,DEEP,FACET,DEEP,DEEP])},false))
	for n: int in 2:
		dice.seed = 31+n
		var pad := facets(size,70,[DEEP,FACET,DEEP,DEEP,DEEP,FACET,DEEP,DEEP,DEEP,CUT,DEEP,DEEP,DEEP])
		for k: int in 5:
			var p := Vector2(dice.randf_range(14,98),dice.randf_range(12,60))
			for s: int in 6:
				var q := p+Vector2(dice.randf_range(-8,8),dice.randf_range(5,9))
				pad.line(p,q,1.0,57 | 8 << 16)
				p = q
		tiles.append(tile("fill","aged",1.0,{"play":pad},false))
	# Broken: pores that go right through, each with a pale lip.
	for n: int in 3:
		dice.seed = 51+n
		var pad := facets(size,70,[DEEP,DEEP,FACET,DEEP,DEEP])
		var back := Pad.new(size,size)
		for k: int in 10+n*2:
			var c := Vector2(dice.randf_range(12,100),dice.randf_range(12,100))
			var r := Vector2(dice.randf_range(3.0,7.5),dice.randf_range(2.5,5.0))
			for y: int in range(-9,10): for x: int in range(-11,12):
				var d := (Vector2(x,y)/r).length()
				if d < 1.0:
					pad.put(int(c.x)+x,int(c.y)+y,-7)
					back.put(int(c.x)+x,int(c.y)+y,DEEP)
				elif d < 1.35 and pad.at(int(c.x)+x,int(c.y)+y) != -7: pad.put(int(c.x)+x,int(c.y)+y,CUT if y > 0 else FACET)
		tiles.append(tile("fill","broken",1.0,{"play":pad,"scripted":back},false))
	for n: int in 2:
		dice.seed = 71+n
		var pad := facets(size,70,[DEEP,DEEP,FACET,DEEP,DEEP])
		for k: int in 18:
			var x := dice.randi_range(8,102)
			var y := dice.randi_range(6,80)
			for s: int in dice.randi_range(8,26): pad.box(x+int(sin(s*0.3)*1.5),y+s,2 if s < 8 else 1,1,MOSS)
		tiles.append(tile("fill","wet",1.0,{"play":pad},false))
	var rim := []
	for n: int in 2:
		dice.seed = 91+n
		rim.append(strip("up",["sound","wet"][n],1.0,_crust(64,7,[[MOSS,2.2,0.72 if n == 0 else 1.0],[CUT,1.6,1.0],[FACET,2.4,1.0]])))
		rim.append(strip("left","sound" if n == 0 else "aged",1.0,_crust(64,6,[[CUT,1.1,0.75],[FACET,3.0,1.0]])))
		rim.append(strip("right","sound" if n == 0 else "aged",1.0,_crust(64,5,[[FACET,2.6,0.8]])))
		rim.append(strip("down","sound" if n == 0 else "wet",1.0,_crust(64,5,[[DEEP,2.0,1.0],[FACET,1.5,0.6]])))
	var over := []
	dice.seed = 99
	over.append(strip("up","sound",1.0,_tufts(64,7,[LEAF,MOSS,BLOOM],0.55)))
	over.append(strip("up","wet",1.0,_tufts(64,7,[LEAF,MOSS,LEAF],0.9)))
	over.append(strip("down","sound",1.0,_tufts(64,12,[BARK,TAR],0.12)))
	family("Porous rock","Stone","Broken planes of deep rock with a lit crust, moss on what faces up and pores where it is old.","stock",Vector2i(size,size),tiles,band(7,64,"play",rim),band(12,64,"effects",over),{"soft":true})


# An edge in layers, each so deep and so often there, uneven along it.
func _crust(long: int, deep: int, layers: Array) -> Pad:
	var out := Pad.new(long,deep)
	var phase := dice.randf()*TAU
	for x: int in long:
		var y := 0.0
		var t := x*TAU/long
		var swell := sin(t*3.0+phase)*0.5+sin(t*7.0+phase*2.0)*0.35
		for l: Array in layers:
			if l[2] < 1.0 and sin(t*5.0+phase*3.0)*0.5+0.5+dice.randf()*0.25 > l[2]: continue
			var to := y+maxf(0.0,l[1]*(1.0+swell*0.7))
			for k: int in range(roundi(y),mini(deep,roundi(to))): out.put(x,k,l[0])
			y = to
	return out


# What grows out of an edge: blades of uneven length, in clumps.
func _tufts(long: int, high: int, inks: Array, dense: float) -> Pad:
	var out := Pad.new(long,high)
	var phase := dice.randf()*TAU
	for x: int in long:
		var clump := sin(x*TAU/long*4.0+phase)*0.5+0.5
		if dice.randf() > dense*(0.35+clump): continue
		var tall := maxi(1,roundi(high*clump*dice.randf_range(0.4,1.0)))
		var ink: int = inks[dice.randi()%inks.size()]
		for y: int in tall: out.put(x,y,ink)
	return out


func strata() -> void:
	var w := 64
	var h := 48
	var tiles := []
	for n: int in 5:
		dice.seed = 111
		var state: String = ["sound","sound","aged","broken","wet"][n]
		var pad := Pad.new(w,h)
		# The beds meet at the edges of every tile of the family, whatever happens between.
		var beds := [[0,9,DEEP],[9,4,EARTH],[13,7,FACET],[20,3,CUT],[23,8,DEEP],[31,6,IRON],[37,5,DEEP],[42,2,LOAM],[44,4,FACET]]
		dice.seed = 120+n
		var phase := dice.randf()*TAU
		for b: Array in beds:
			for x: int in w:
				var edge := sin(x*PI/w)
				var own: bool = b[0] > 0 and b[0] < 42
				var by := roundi((sin(x*TAU/w*2.0+(phase if own else 1.0)+b[0])*1.6+sin(x*TAU/w*5.0+b[0]*2.0)*0.7)*edge)
				for y: int in b[1]+2: pad.put(x,b[0]+y+by,b[2])
		if state == "aged":
			for k: int in 3: pad.line(Vector2(dice.randf()*w,dice.randf()*h),Vector2(dice.randf()*w,dice.randf()*h),1.0,40)
		if state == "broken":
			for k: int in 2:
				var x := dice.randi_range(8,w-24)
				var y := dice.randi_range(4,h-14)
				var long := dice.randi_range(10,22)
				for i: int in long: for j: int in maxi(2,roundi(6.0*sin(i*PI/long))): pad.put(x+i,y+j,-7)
		if state == "wet":
			for k: int in 5: pad.box(dice.randi()%w,dice.randi()%h,1+dice.randi()%2,dice.randi_range(6,20),MOSS)
		tiles.append(tile("fill",state,1.0,{"play":pad},false,false))
	dice.seed = 131
	var rim := [strip("up","sound",1.0,_crust(64,6,[[LOAM,1.8,1.0],[MOSS,1.0,0.5],[CUT,1.2,1.0]])),strip("left","sound",1.0,_crust(64,4,[[CUT,1.3,0.7]])),strip("right","sound",1.0,_crust(64,4,[[40,1.0,0.6]])),strip("down","sound",1.0,_crust(64,4,[[40,1.4,0.9]]))]
	family("Banded strata","Stone","Beds of rock, earth and iron soil. Give it a dip, and the beds break into faults.","stock",Vector2i(w,h),tiles,band(6,64,"play",rim),band(8,64,"effects",[strip("up","sound",1.0,_tufts(64,8,[DRY,MOSS,DRY],0.4)),strip("up","wet",1.0,_tufts(64,8,[LEAF,MOSS],0.7))]),{"soft":true})


func slate() -> void:
	var tiles := []
	for n: int in 4:
		dice.seed = 140+n
		var pad := Pad.new(48,32,SLATE)
		for row: int in 4:
			var x := dice.randi()%12
			while x < 60:
				var w := dice.randi_range(12,22)
				pad.box(x,row*8+7,w,1,40)
				pad.box(x+w-1,row*8+2,1,6,40)
				if n == 1 and dice.randf() < 0.4: pad.box(x+1,row*8+1,w-3,2,DEEP)
				if n == 2 and dice.randf() < 0.3: pad.box(x+1,row*8+1,mini(w-3,10),6,-7)
				if n == 3 and dice.randf() < 0.5: pad.box(x+2,row*8+6,w-5,2,MOSS)
				x += w
		tiles.append(tile("fill",["sound","aged","broken","wet"][n],1.0,{"play":pad},false))
	dice.seed = 150
	family("Slate shelves","Stone","Lapped shelves of slate. Broken ones have gaps one can see through.","stock",Vector2i(48,32),tiles,band(4,48,"play",[strip("up","sound",1.0,_crust(48,4,[[CUT,1.0,0.8],[SLATE,2.0,1.0]])),strip("down","sound",1.0,_crust(48,4,[[40,1.5,1.0]]))]),band(5,48,"effects",[strip("up","wet",1.0,_tufts(48,5,[MOSS,LEAF],0.6))]))


func bark() -> void:
	var tiles := []
	for n: int in 5:
		dice.seed = 160+n
		var state: String = ["sound","sound","aged","broken","wet"][n]
		var pad := Pad.new(40,64,BARK)
		dice.seed = 160          # the grain is one, whatever is in it
		for k: int in 7:
			var x := k*40/7+dice.randi_range(0,2)
			var phase := dice.randf()*TAU
			for y: int in 64: pad.box(x+roundi(sin(y*TAU/64.0+phase)*2.0),y,2 if (y/8+k)%3 else 1,1,TAR if k%3 else TRUNK)
		dice.seed = 165+n
		if n == 1:
			# A knot, and the grain that goes round it.
			for r: int in range(7,1,-1): for a: int in 48: pad.put(20+roundi(cos(a*TAU/48)*r*0.8),30+roundi(sin(a*TAU/48)*r*1.3),TAR if r%3 == 0 else TRUNK)
		if state == "aged": for k: int in 4: pad.box(dice.randi()%40,dice.randi()%64,3,dice.randi_range(8,22),SILVER)
		if state == "broken":
			for k: int in 2:
				var x := dice.randi()%30
				var y := dice.randi()%40
				for j: int in 20: pad.box(x+roundi(sin(j*0.4)*1.5),y+j,maxi(1,roundi(5.0*sin(j*PI/20))),1,-7)
		if state == "wet": for k: int in 5: pad.box(dice.randi()%40,dice.randi()%64,2,dice.randi_range(5,14),MOSS)
		tiles.append(tile("fill",state,0.25 if n == 1 else 1.0,{"play":pad},false))
	dice.seed = 170
	family("Living bark","Wood","Upright grain with knots. For great trunks and the walls of hollows.","stock",Vector2i(40,64),tiles,band(5,64,"play",[strip("left","sound",1.0,_crust(64,5,[[SILVER,1.0,0.6],[TRUNK,2.2,1.0]])),strip("right","sound",1.0,_crust(64,5,[[TAR,2.2,1.0]])),strip("up","sound",1.0,_crust(64,5,[[MOSS,1.6,0.7],[SILVER,1.2,1.0]])),strip("down","sound",1.0,_crust(64,5,[[TAR,2.0,1.0]]))]),
		band(14,64,"effects",[strip("down","sound",1.0,_tufts(64,14,[BARK,TAR],0.22)),strip("up","sound",1.0,_tufts(64,6,[MOSS,LEAF],0.35)),strip("left","wet",1.0,_tufts(64,5,[DRY,MOSS],0.3))]),{"soft":true})


func roots() -> void:
	var size := 56
	var tiles := []
	for n: int in 5:
		dice.seed = 180+n
		var state: String = ["sound","sound","aged","broken","wet"][n]
		dice.seed = 180
		var pad := Pad.new(size,size,EARTH if state != "broken" else -7)
		var back := Pad.new(size,size,LOAM if state == "broken" else 0)
		for k: int in 8:
			var y := k*size/8.0
			var wide := dice.randf_range(3.0,7.0)
			var phase := dice.randf()*TAU
			var ink: int = [BARK,TRUNK,BARK,TAR][k%4] if state != "aged" else [SILVER,BARK,SILVER,TAR][k%4]
			for x: int in size:
				# The weave is one; only the middle of each tile goes its own way.
				var free := sin(x*PI/size)*(0.0 if k in [0,7] else 1.0)
				var c := y+sin(x*TAU/size+phase)*6.0+sin(x*TAU/size*2.0+phase*2.0)*2.5+sin(x*TAU/size*1.5+n*1.7+k)*3.5*free
				for j: int in int(wide): pad.put(x,roundi(c)+j,(TAR if j == int(wide)-1 else SILVER if j == 0 and k%2 == 0 else ink))
		if state == "wet": for k: int in 7: pad.box(dice.randi()%size,dice.randi()%size,dice.randi_range(3,9),2,MOSS)
		tiles.append(tile("fill",state,1.0,{"play":pad}.merged({"scripted":back} if state == "broken" else {}),false))
	dice.seed = 190
	family("Root mat","Wood","Woven roots over earth. Where it is broken one sees through the weave.","stock",Vector2i(size,size),tiles,band(6,64,"play",[strip("up","sound",1.0,_crust(64,6,[[MOSS,1.4,0.6],[BARK,2.6,1.0]])),strip("left","sound",1.0,_crust(64,5,[[SILVER,1.0,0.5],[BARK,2.5,1.0]])),strip("right","sound",1.0,_crust(64,5,[[TAR,2.5,1.0]])),strip("down","sound",1.0,_crust(64,5,[[TAR,2.5,1.0]]))]),
		band(20,64,"effects",[strip("down","sound",1.0,_tufts(64,20,[BARK,TAR,BARK],0.35)),strip("up","sound",1.0,_tufts(64,6,[LEAF,MOSS],0.5))]),{"soft":true})


func canopy() -> void:
	var size := 56
	var tiles := []
	for n: int in 5:
		dice.seed = 200+n
		var state: String = ["sound","sound","aged","broken","wet"][n]
		var pad := Pad.new(size,size)
		for k: int in {"sound":62,"aged":44,"broken":26,"wet":70}[state]:
			var c := Vector2(dice.randf()*size,dice.randf()*size)
			var turn := dice.randf_range(-0.7,0.7)+(PI if dice.randf() < 0.5 else 0.0)
			var long := dice.randf_range(6.0,11.0)
			var ink: int = [LEAF,MOSS,LEAF,BLOOM if dice.randf() < 0.2 else LEAF][k%4] if state != "aged" else [DRY,LEAF,DRY,MOSS][k%4]
			for s: int in int(long):
				var wide := sin((s+0.5)*PI/long)*long*0.32
				var p := c+Vector2.from_angle(turn)*s
				var side := Vector2.from_angle(turn+PI/2.0)
				for j: int in range(-ceili(wide),ceili(wide)+1): if absf(j) <= wide: pad.put(roundi(p.x+side.x*j),roundi(p.y+side.y*j),ink if j < 1 else (MOSS if ink == LEAF else ink))
		tiles.append(tile("fill",state,1.0,{"effects":pad},true,true))
	dice.seed = 210
	family("Canopy mass","Leaves","Leaf on leaf with gaps the light comes through. Holds nothing.","behind",Vector2i(size,size),tiles,band(0,64,"effects"),band(16,64,"effects",[strip("down","sound",1.0,_tufts(64,16,[LEAF,MOSS],0.3)),strip("up","sound",1.0,_tufts(64,8,[LEAF,LEAF,BLOOM],0.5))]),{"soft":true})


func panels() -> void:
	var w := 48
	var h := 36
	var tiles := []
	var one := func(body: int, state: String, n: int) -> Dictionary:
		dice.seed = 220+n
		var pad := Pad.new(w,h,body)
		var back := Pad.new(w,h)
		pad.box(0,0,w,1,SCORED)
		pad.box(0,h-1,w,1,GREASE)
		pad.box(0,0,1,h,SCORED)
		pad.box(w-1,0,1,h,GREASE)
		for x: int in range(4,w-2,10): for y: int in [3,h-5]: pad.box(x,y,2,2,PALE)
		if state == "aged":
			for k: int in 4:
				var x := 4+dice.randi_range(0,3)*10
				pad.box(x,6,dice.randi_range(1,3),dice.randi_range(8,24),OXIDE if k%2 else BURNT)
			pad.box(18,12,14,10,SPLICE)
		if state == "broken":
			# Torn open: what is behind shows, and the edge is bent back.
			for j: int in 18:
				var a := 12+roundi(sin(j*0.9)*2.0)+dice.randi()%2
				var b := 36+roundi(cos(j*0.7)*2.0)-dice.randi()%2
				pad.box(a-1,8+j,1,1,PALE)
				pad.box(b,8+j,1,1,BURNT)
				for x: int in range(a,b):
					pad.put(x,8+j,-7)
					back.put(x,8+j,GREASE if (x+j)%9 else OXIDE)
		if state == "wet": for k: int in 5: pad.box(6+dice.randi_range(0,36),2,1,dice.randi_range(14,32),TEAL if body != TEAL else GREASE)
		return tile("fill",state,1.0,{"play":pad}.merged({"scripted":back} if state == "broken" else {}),state != "sound")
	tiles.append_array([one.call(MATTE,"sound",0),one.call(MATTE,"sound",1),one.call(TEAL,"sound",2),one.call(MATTE,"aged",3),one.call(CHIPPED,"aged",4),one.call(MATTE,"broken",5),one.call(TEAL,"wet",6)])
	tiles[2].weight = 0.35
	# Ends: a bolted strip, and a hazard band where a floor begins.
	for role: String in ["top","bottom","left","right","top left","top right","bottom left","bottom right"]:
		var pad := Pad.new(w,h,MATTE)
		pad.box(0,0,w,1,SCORED)
		pad.box(w-1,0,1,h,GREASE)
		if "top" in role:
			pad.box(0,0,w,5,STUDS)
			pad.box(0,5,w,1,GREASE)
		if "bottom" in role:
			pad.box(0,h-6,w,6,HAZARD)
			pad.box(0,h-7,w,1,SCORED)
		if "left" in role: pad.box(0,0,5,h,STUDS)
		if "right" in role: pad.box(w-5,0,5,h,STUDS)
		tiles.append(tile(role,"sound",1.0,{"play":pad},false))
	family("Riveted panels","Industrial","Plates of steel with a bolted border. Torn ones are open, and show what is behind.","stock",Vector2i(w,h),tiles,band(),band(0,16,"effects"),{"pieces":[{"piece":"bundled:bulkhead-lamp","side":"left","every":192}]})


func brick() -> void:
	var w := 48
	var h := 32
	var tiles := []
	for n: int in 6:
		dice.seed = 240+n
		var state: String = ["sound","sound","aged","aged","broken","wet"][n]
		var pad := Pad.new(w,h,GRIME)
		var back := Pad.new(w,h)
		for row: int in 4:
			for k: int in 4:
				var x := k*12+(6 if row%2 else 0)
				var ink: int = FLEMISH if dice.randf() < 0.75 else SOAKED
				if state == "aged" and dice.randf() < 0.45: ink = [PLUM,SOOT,SOAKED][dice.randi()%3]
				if state == "wet" and dice.randf() < 0.6: ink = SOAKED
				if state == "broken" and Vector2(x-24,row*8-14).length() < 17.0+dice.randf()*7.0:
					pad.box(x,row*8,12,8,-7)
					back.box(x,row*8,12,8,MESH if dice.randf() < 0.5 else SOOT)
					continue
				pad.box(x,row*8,11,7,ink)
		if state == "wet": for k: int in 3: pad.box(dice.randi()%w,dice.randi()%h,dice.randi_range(4,10),1,MOSS)
		tiles.append(tile("fill",state,1.0,{"play":pad}.merged({"scripted":back} if state == "broken" else {}),false))
	dice.seed = 250
	family("Weathered brick","Industrial","Courses in bond, sooted and soaked. Where it is broken bricks are gone and the mesh shows.","stock",Vector2i(w,h),tiles,band(4,48,"play",[strip("up","sound",1.0,_crust(48,4,[[CUT,2.4,1.0],[40,0.8,1.0]])),strip("down","wet",1.0,_crust(48,4,[[SOAKED,2.0,1.0]]))]),band(5,48,"effects",[strip("up","wet",1.0,_tufts(48,5,[MOSS,DRY],0.5))]))


func corrugated() -> void:
	var tiles := []
	for n: int in 5:
		dice.seed = 260+n
		var state: String = ["sound","sound","aged","broken","wet"][n]
		var pad := Pad.new(32,56)
		for x: int in range(0,32,4):
			var top := 0 if state != "broken" else dice.randi_range(0,18)
			var ink: int = RUSTED if (state == "aged" and dice.randf() < 0.6) or (state == "wet" and dice.randf() < 0.3) else SHEET
			pad.box(x,top,3,52-top,ink)
			pad.box(x+3,top,1,52-top,GREASE)
		pad.box(0,52,32,2,SCORED)
		for x: int in range(2,32,8): pad.box(x,52,2,2,PALE)
		tiles.append(tile("fill",state,1.0,{"scripted":pad},true))
	family("Corrugated skin","Industrial","Sheets behind Play, rusted and short where they are old.","behind",Vector2i(32,56),tiles)


func vents() -> void:
	var w := 72
	var h := 56
	var tiles := []
	for n: int in 6:
		dice.seed = 280+n
		var state: String = ["sound","sound","sound","aged","broken","wet"][n]
		var pad := Pad.new(w,h,MATTE)
		pad.box(0,0,w,1,SCORED)
		pad.box(0,0,1,h,GREASE)
		if n in [0,3,4]:
			pad.box(12,10,48,34,BONE if state == "sound" else OXIDE)
			for y: int in range(14,40,5): pad.box(16,y,40,3,GRILLE if state != "broken" or dice.randf() < 0.5 else GREASE)
		elif n == 1:
			pad.box(0,20,w,14,BONE)
			pad.box(0,20,w,1,PALE)
			pad.box(0,33,w,1,GREASE)
			for x: int in [18,54]: pad.box(x,18,4,18,STUDS)
		elif n == 2:
			for x: int in [14,26,50]:
				pad.box(x,0,6,h,TEAL if x != 26 else OXIDE)
				pad.box(x,0,1,h,PALE)
				pad.box(x+5,0,1,h,GREASE)
				pad.box(x-1,24,8,4,STUDS)
		else:
			for k: int in 6: pad.box(dice.randi()%w,0,2,dice.randi_range(20,h),GREASE)
			pad.box(20,16,30,20,SPLICE)
		if state == "aged": for k: int in 5: pad.box(14+dice.randi_range(0,44),44,2,dice.randi_range(4,11),BURNT)
		tiles.append(tile("fill",state,1.0 if n != 2 else 0.5,{"scripted":pad},true))
	family("Vent wall","Industrial","Louvres, ducts and risers on plate, behind Play.","behind",Vector2i(w,h),tiles)


func cables() -> void:
	var tiles := []
	for n: int in 4:
		dice.seed = 300+n
		var state: String = ["sound","sound","aged","broken"][n]
		var pad := Pad.new(64,40)
		for k: int in 4:
			if state == "broken" and k == 2: continue
			var y := 6+k*8
			var sag := dice.randf_range(1.0,4.0)*(1.6 if state != "sound" else 1.0)
			var wide := 3 if k%2 else 2
			for x: int in 64: pad.box(x,y+roundi(sin(x*PI/64.0)*sag),1,wide,AMBER if k == 3 and x%16 < 3 else CABLE)
		for x: int in [0,1,62,63]: pad.box(x,3,1,32,SCORED)
		tiles.append(tile("fill",state,1.0,{"scripted":pad},true))
	family("Cable runs","Industrial","Lines in clips, one to a tile. Draws nothing between them.","behind",Vector2i(64,40),tiles)


func glazed() -> void:
	var tiles := []
	for n: int in 5:
		dice.seed = 320+n
		var state: String = ["sound","sound","aged","broken","wet"][n]
		var pad := Pad.new(40,40,GRIME)
		var back := Pad.new(40,40)
		for y: int in 4: for x: int in 4:
			var ink: int = PORCELAIN if (x+y*3+n)%7 else CELADON
			if state == "aged" and dice.randf() < 0.3: ink = CELADON
			if state == "broken" and dice.randf() < 0.4:
				pad.box(x*10,y*10,10,10,-7)
				back.box(x*10,y*10,10,10,MESH)
				continue
			pad.box(x*10,y*10,9,9,ink)
			if state == "wet" and dice.randf() < 0.3: pad.box(x*10+2,y*10+4,2,5,SOOT)
		tiles.append(tile("fill",state,1.0,{"play":pad}.merged({"scripted":back} if state == "broken" else {}),false))
	family("Glazed tile","Industrial","Porcelain on brick, with celadon among it. Gone ones show the mesh.","stock",Vector2i(40,40),tiles,band(3,40,"play",[strip("up","sound",1.0,_crust(40,3,[[CELADON,2.0,1.0]]))]))


# Families that only change looks. 1 dark, 2 middle, 3 light or rusted, 4 the strongest.
func looks() -> void:
	var table := {"62":[119,6,121,114],"63":[19,19,124,31],"64":[106,105,106,106],"57":[8,125,104,9],"43":[51,50,51,51],"58":[1,117,39,2],"40":[17,17,16,18],"46":[3,37,11,11],"49":[0,53,53,53],"109":[36,36,57,57],"69":[48,48,48,48],"97":[22,38,24,23]}
	var tiles := []
	for n: int in 3:
		dice.seed = 340+n
		var pad := Pad.new(56,56)
		for k: int in [5,11,18][n]:
			var x := dice.randi()%56
			var y := dice.randi()%56
			var wide := dice.randi_range(1,4)
			for s: int in dice.randi_range(8,30): if dice.randf() < 0.9: pad.box(x,y+s,maxi(1,wide-s/9),1,3 if k%3 else 1)
		tiles.append(tile("fill",["sound","aged","broken"][n],1.0,{"play":pad},true))
	family("Rust and runs","Looks","Changes looks only. Runs down steel, brick, stone and boards, each in its own way.","finish",Vector2i(56,56),tiles,band(),band(0,16,"effects"),{"table":table,"soft":true})
	dice.seed = 350
	var damp := []
	for side: String in ["down","left","right"]: damp.append(strip(side,"sound",1.0,_crust(64,16 if side == "down" else 7,[[1,7.0 if side == "down" else 2.5,1.0],[2,5.0 if side == "down" else 2.0,0.8]])))
	family("Damp edge","Looks","Changes looks only. Dark and soaked along undersides and sides.","finish",Vector2i(16,16),[],band(16,64,"play",damp),band(0,16,"effects"),{"table":table})
	var worn := []
	for side: String in ["up","left"]: worn.append(strip(side,"sound",1.0,_crust(64,4,[[4,1.4,0.75],[3,1.2,0.6]])))
	family("Worn edge","Looks","Changes looks only. Rubbed bright where hands and feet go.","finish",Vector2i(16,16),[],band(4,64,"play",worn),band(0,16,"effects"),{"table":table})
	var age := []
	for side: String in ["up","right","down","left"]: age.append(strip(side,"sound",1.0,_crust(64,26,[[2,2.0,1.0],[1,10.0,1.0],[2,9.0,1.0]])))
	family("Old skin","Looks","Changes looks only. Deep shade in from every edge, so that large bodies turn away from the light.","finish",Vector2i(16,16),[],band(26,64,"play",age),band(0,16,"effects"),{"table":table})
