extends "modular_kit.gd"
## Two families one can be inside of, and what joins them to each other and to those that were there
## before. A hollow trunk: fifty-two clear between walls of living wood, with doorways the size of a
## root passage. A gallery: forty clear between steel plates, with shafts to climb, a floor that
## gives way, and a collar that grips a trunk. Needs no source maps.
const LICHENED := 46 | 11 << 16
const FLOWER := 97 | 23 << 16
const GLASS := 72 | 13 << 16
const BONE := 68 | 108 << 16
const LOUVRE := 68 | 109 << 16
const WALL := 62 | 5 << 16
const HAZARD := 63 | 122 << 16
const TRUNK := 52                   # clear across, inside a trunk
const HALL := 40                    # and inside a gallery


func run() -> void:
	await begin()
	trunks()
	galleries()
	end()


# ---- living wood -----------------------------------------------------------------------------

# Long fibres that run with the trunk, in plaits that part and meet. Dark in the clefts.
func _bark(v: float, along: float, free: float, seed_: float) -> int:
	var lane := v*6.0+free*(sin(along*0.045+seed_)*1.1+sin(along*0.11+seed_*1.9+v*4.0)*0.5)
	var inside := fposmod(lane,1.0)
	var deep := sin(along*0.05+floorf(lane)*1.7+seed_*2.0)
	if inside < 0.16+0.12*maxf(0.0,deep)*free or v > 0.965: return TAR
	if inside > 0.74 and free > 0.2 and sin(along*0.13+floorf(lane)*2.9+seed_) > 0.35: return LICHENED
	return BARK


func _hollow(title: String, role: String, long: int, seed_: float, more: Callable = Callable()) -> Dictionary:
	var shape := carried(44,role,long)
	var s := Sheet.new(shape.size.x,shape.size.y)
	var bore := PackedInt32Array()
	bore.resize(shape.size.x*shape.size.y)
	for y: int in shape.size.y:
		for x: int in shape.size.x:
			var p := Vector2(x+0.5,y+0.5)
			var got := nearest(shape.path,p)
			var d := absf(got[0])
			var free := calm(shape.ends,p,18.0)
			var hand := signf(got[0])
			var inner: float = TRUNK*0.5+free*(sin(got[1]*0.06+seed_+hand*2.2)*2.8+sin(got[1]*0.17+seed_*2.0+hand)*1.2)
			var outer: float = 43.9-free*(1.2+absf(sin(got[1]*0.043+seed_*1.3+hand))*4.5)
			if d < inner: bore[y*shape.size.x+x] = 1; continue
			if d < outer: s.put("play",x,y,_bark((d-inner)/maxf(5.0,outer-inner),got[1],free,seed_+hand))
	if more.is_valid(): more.call(s,bore,shape)
	_within(s,bore,shape.size)
	# A few fibres hang across the hollow, thin and far apart.
	dice.seed = int(seed_*100)
	for n: int in long/40:
		var a := Vector2(dice.randf_range(8,shape.size.x-8),dice.randf_range(20,shape.size.y-20))
		for j: int in dice.randi_range(14,40):
			var q := Vector2i((a+Vector2(j,sin(j*0.13+n)*3.0)).floor())
			if Rect2i(Vector2i.ZERO,shape.size).has_point(q) and bore[q.y*shape.size.x+q.x]:
				s.put("scripted",q.x,q.y,BARK)
				if j < 16: s.put("scripted",q.x,q.y+1,TAR)
	var carve := Capture.Foundry.pack(bore,shape.size).map(func(row: Array) -> Array: return row.slice(0,4))
	return finished(title,s,sockets_of(shape,"pipe","trunk",TRUNK,"any"),carve)


# The far side of the hollow: old dark wood, with the fibres only just to be seen.
func _within(s: Sheet, bore: PackedInt32Array, size: Vector2i) -> void:
	for y: int in size.y: for x: int in size.x:
		if not bore[y*size.x+x]: continue
		var lane := fposmod((y if size.x >= size.y else x)*0.16+sin((x if size.x >= size.y else y)*0.05)*0.6,1.0)
		s.put("background",x,y,BARK if lane < 0.14 and sin(x*0.21+y*0.17) > 0.1 else TAR)


# Cuts a round way through a wall and lines it, from one side of a length out to its edge.
func _mouth(s: Sheet, bore: PackedInt32Array, size: Vector2i, x: int, half: int, down: bool, rim: int) -> PackedInt32Array:
	for y: int in range(size.y/2,size.y) if down else range(0,size.y/2):
		for dx: int in range(-half-rim,half+rim):
			var i := y*size.x+x+dx
			var inside: bool = absf(dx+0.5) < half
			if inside:
				bore[i] = 1
				s.put("play",x+dx,y,0)
			elif not bore[i]: s.put("play",x+dx,y,TAR if absf(dx+0.5) < half+1.5 else BARK if (y+absi(dx))%5 else LICHENED)
	return bore


func trunks() -> void:
	var note := "A hollow in living wood, fifty-two clear. Laid down it is a fallen trunk, and stood up a shaft."
	add(_hollow("Hollow trunk","run",80,1.3),"Hollow trunk",["trunk","hollow","organic"],note)
	add(_hollow("Hollow trunk, twisted","run",96,4.6),"Hollow trunk",["trunk","hollow","organic"],note)
	add(_hollow("Hollow trunk, short","run",24,2.1),"Hollow trunk",["trunk","hollow","organic"],note)
	# A knot that has fallen out: light and air come in by it.
	var window := _hollow("Hollow trunk, knothole","run",96,6.2,func(s: Sheet, bore: PackedInt32Array, shape: Dictionary) -> void:
		for y: int in range(0,30): for x: int in range(20,76):
			var v := Vector2((x-47.5)/15.0,(y-10.0)/14.0)
			var d := v.length()
			if d < 1.0:
				bore[y*shape.size.x+x] = 1
				s.put("play",x,y,0)
			elif d < 1.38 and s.at("play")[y*shape.size.x+x]: s.put("play",x,y,TAR if fposmod(d*9.0+v.angle()*0.3,1.0) < 0.36 else BARK))
	add(window,"Hollow trunk",["trunk","hollow","organic","accent"],"A knothole. Light and air come in by it, and so does water.")
	add(_hollow("Hollow trunk, elbow","corner",70,3.4),"Hollow trunk",["trunk","hollow","organic","corner"])
	add(_hollow("Hollow trunk, crotch","tee",150,5.5),"Hollow trunk",["trunk","hollow","organic","junction"],"Where two boles were one.")
	add(_hollow("Hollow trunk, healed","end",72,7.3),"Hollow trunk",["trunk","hollow","organic","end"],"Grown over. It closes either end.")
	# The way out into a root passage, whose section is its own.
	var door := _hollow("Trunk doorway","run",116,2.8,func(s: Sheet, bore: PackedInt32Array, shape: Dictionary) -> void:
		_mouth(s,bore,shape.size,58,22,true,8))
	door.sockets.append(socket("passage",57,87,"down","pipe","root passage",44))
	add(door,"Hollow trunk",["trunk","passage","organic","junction","by hand"],"A root passage begins here. Place it by hand, where the way should leave.")
	_ends()
	_collar()


func _ends() -> void:
	# The foot, that spreads and goes into the ground. It stands, and so it is not turned.
	var foot := Sheet.new(196,86)
	var hollow := PackedInt32Array()
	hollow.resize(196*86)
	for y: int in 86: for x: int in 196:
		var c := x+0.5-98.0
		var t := y/86.0
		# The hollow narrows and ends in a bowl above the ground.
		var inner := (26.0+sin(y*0.08)*1.5*smoothstep(0.0,18.0,y))*sqrt(maxf(0.0,1.0-pow(maxf(0.0,y-34.0)/34.0,2.0)))
		var spread := 43.9+pow(t,1.6)*50.0+sin(c*0.23)*2.0*t
		if absf(c) < inner: hollow[y*196+x] = 1; continue
		# Under the great roots there is room, and the earth shows.
		var under := false
		for arch: Array in [[-56.0,11.0,17.0],[-27.0,8.0,10.0],[31.0,9.0,12.0],[58.0,12.0,20.0]]: under = under or Vector2((c-arch[0])/arch[1],(86.0-y)/arch[2]).length() < 1.0
		if absf(c) > spread or under: continue
		var along := y+absf(c)*t*0.7
		foot.put("play",x,y,_bark(clampf((absf(c)-inner)/maxf(9.0,spread-inner),0.0,0.96),along,smoothstep(0.0,18.0,y),2.0+signf(c)))
	for x: int in range(6,190): if sin(x*0.19)+sin(x*0.071) > 0.2:
		for y: int in range(34,84): if foot.at("play")[y*196+x] and not foot.at("play")[(y-1)*196+x] and not hollow[(y-1)*196+x] and absf(x-98.0) > 46.0:
			foot.put("scripted",x,y-1,MOSS)
			if x%3: foot.put("scripted",x,y-2,CANOPY)
	_within(foot,hollow,Vector2i(196,86))
	var made := finished("Trunk foot",foot,[socket("bole",97,0,"up","pipe","trunk",TRUNK)],Capture.Foundry.pack(hollow,Vector2i(196,86)).map(func(r: Array) -> Array: return r.slice(0,4)))
	made.fixed = ["turn"]
	add(made,"Hollow trunk",["trunk","organic","end"],"It stands on the ground, and a hollow goes down into it.",{"sockets":[["ground",98,85,"down","mount"]]})
	# The crown: it forks, and holds its leaves up.
	var crown := Sheet.new(260,190)
	var top := PackedInt32Array()
	top.resize(260*190)
	dice.seed = 77
	var limb := func(a: Vector2, b: Vector2, wide: float, thin: float, bow: float) -> void:
		for i: int in 60:
			var t := i/59.0
			var p := a.lerp(b,t)+(b-a).orthogonal().normalized()*sin(t*PI)*bow
			var r := lerpf(wide,thin,t)
			for y: int in range(floori(p.y-r),ceili(p.y+r)+1): for x: int in range(floori(p.x-r),ceili(p.x+r)+1):
				var v := (Vector2(x+0.5,y+0.5)-p)
				if v.length() < r: crown.put("play",x,y,_bark(clampf(v.dot((b-a).orthogonal().normalized())/r*0.5+0.5,0.0,0.95),t*a.distance_to(b),1.0,wide))
	for it: Array in [[Vector2(112,120),Vector2(34,52),17.0,3.0,-16.0],[Vector2(150,120),Vector2(228,40),18.0,3.0,14.0],[Vector2(130,110),Vector2(140,22),15.0,2.5,-10.0],[Vector2(70,78),Vector2(62,26),7.0,1.5,6.0],[Vector2(196,70),Vector2(244,82),7.0,1.5,-8.0]]: limb.callv(it)
	for y: int in range(108,190): for x: int in range(84,178):
		var c := x+0.5-130.0
		var t := (190.0-y)/82.0
		var inner := 26.0*sqrt(maxf(0.0,1.0-pow(maxf(0.0,t-0.25)/0.62,2.0)))
		if absf(c) < inner:
			top[y*260+x] = 1
			crown.put("play",x,y,0)
		elif absf(c) < 43.9-maxf(0.0,t-0.6)*20.0: crown.put("play",x,y,_bark((absf(c)-inner)/maxf(6.0,44.0-inner),y,smoothstep(0.0,18.0,189.0-y),3.0+signf(c)))
	# Leaves in masses, the far ones dark and the near ones lit from above.
	for pass_: int in 3:
		for mass: Array in [[40,46,40],[92,34,44],[142,22,40],[196,36,46],[226,60,32],[64,70,30]]:
			for n: int in 46:
				var a := dice.randf()*TAU
				var at := Vector2(mass[0],mass[1])+Vector2(cos(a),sin(a)*0.55)*float(mass[2])*sqrt(dice.randf())
				var high: float = (mass[1]-at.y)/(float(mass[2])*0.55)
				var ink: int = [MOSS,CANOPY if high > -0.3 else MOSS,FLOWER if high > 0.45 and dice.randf() < 0.35 else CANOPY][pass_]
				if pass_ == 2 and high < 0.1: continue
				var way := Vector2.from_angle(PI*0.5+(at.x-mass[0])/float(mass[2])*-0.9+dice.randf_range(-0.5,0.5))
				var long := dice.randf_range(5.0,10.0)
				for y: int in range(-11,12): for x: int in range(-11,12):
					var q := Vector2(x,y)
					var t := q.dot(way)/long
					if t >= 0.0 and t <= 1.0 and absf(way.cross(q)) <= long*0.24*sin(pow(t,0.7)*PI): crown.put("background" if pass_ == 0 else "scripted",int(at.x)+x,int(at.y)+y,ink)
	for y: int in 190: for x: int in 260: if top[y*260+x]: crown.put("background",x,y,BARK if (x+y/5)%11 == 0 else TAR)
	made = finished("Trunk crown",crown,[socket("bole",129,189,"down","pipe","trunk",TRUNK)],Capture.Foundry.pack(top,Vector2i(260,190)).map(func(r: Array) -> Array: return r.slice(0,4)))
	made.fixed = ["turn"]
	add(made,"Hollow trunk",["trunk","organic","end"],"It closes the hollow and carries the leaves.")


# ---- steel one walks in ----------------------------------------------------------------------

# A shell of plate. `open` are the places inside it, `box` all of it.
func _shell(w: int, h: int, open: Array) -> Array:
	var s := Sheet.new(w,h)
	var bore := PackedInt32Array()
	bore.resize(w*h)
	for r: Array in open: for y: int in range(r[1],r[1]+r[3]): for x: int in range(r[0],r[0]+r[2]): bore[y*w+x] = 1
	for y: int in h: for x: int in w:
		if bore[y*w+x]: continue
		# How far into the plate, seen from the hall.
		var near := 9
		for way: Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT,Vector2i(1,1),Vector2i(-1,1),Vector2i(1,-1),Vector2i(-1,-1)]:
			for k: int in range(1,near):
				var q := Vector2i(x,y)+way*k
				if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h: break
				if bore[q.y*w+q.x]: near = k; break
		if near > 6: continue
		s.put("play",x,y,[0,TREAD,WALL,WALL,OXIDE,WALL,SCORED][near])
	return [s,bore]


# What is behind the hall: sheet with seams, a duct under the roof, a tray with cables in it.
func _behind(s: Sheet, bore: PackedInt32Array, w: int, h: int, roof: int, plain := false) -> void:
	for y: int in h: for x: int in w:
		if not bore[y*w+x]: continue
		var v := TEAL
		if x%24 == 0 or (y+2)%24 == 0: v = GREASE
		elif x%24 == 1: v = SCORED if (y+x)%3 else TEAL
		elif x%24 in [4,20] and (y+2)%24 in [4,20]: v = PALE
		if not plain:
			if y >= roof+3 and y < roof+12: v = PALE if y == roof+3 else GREASE if y == roof+11 else STUDS if x%24 < 2 else LOUVRE if x%48 in range(8,20) and y in range(roof+5,roof+10) else BONE
			if y in [roof+16,roof+18]: v = ORANGE if y == roof+16 else SERVICE
			if x%24 == 12 and y in range(roof+14,roof+21): v = GREASE
			if y >= roof+33 and y < roof+35: v = OXIDE
		s.put("scripted",x,y,v)


func _hall(title: String, w: int, h: int, open: Array, sockets: Array, roof := 6, plain := false) -> Dictionary:
	var got := _shell(w,h,open)
	_behind(got[0],got[1],w,h,roof,plain)
	return finished(title,got[0],sockets,Capture.Foundry.pack(got[1],Vector2i(w,h)).map(func(r: Array) -> Array: return r.slice(0,4)))


func galleries() -> void:
	var g := func(id: String, x: int, y: int, facing: String) -> Dictionary: return socket(id,x,y,facing,"pipe","gallery",HALL,"any")
	var two := func(w: int) -> Array: return [g.call("left",0,25,"left"),g.call("right",w-1,25,"right")]
	var strap := func(asset: Dictionary, x: int, w: int) -> void:
		for y: int in [0,46]: asset.structures.regions.append({"id":"strap %d %d" % [x,y],"box":[x,y,w,6],"fixed":true})
	var bay := _hall("Gallery bay",72,52,[[0,6,72,40]],two.call(72))
	strap.call(bay,30,12)
	bay.fixed = ["turn"]
	bay.fit = {"axis":"x","from":24,"to":48,"least":1,"most":8}
	add(bay,"Gallery",["gallery","corridor","steel"],"A hall of plate, forty clear. One length makes up to eight bays.")
	var short := _hall("Gallery bay, short",24,52,[[0,6,24,40]],two.call(24))
	short.fixed = ["turn"]
	strap.call(short,8,8)
	add(short,"Gallery",["gallery","corridor","steel"])
	# A bay with a lamp and a long pane, to look out of.
	var lit := _hall("Gallery bay, glazed",96,52,[[0,6,96,40]],two.call(96))
	lit.fixed = ["turn"]
	strap.call(lit,4,8)
	strap.call(lit,84,8)
	var sheet := Sheet.new(96,52)
	sheet.box("scripted",18,20,60,18,GREASE)
	sheet.box("scripted",20,22,56,14,GLASS)
	for x: int in [38,57]: sheet.box("scripted",x,20,2,18,STUDS)
	sheet.box("scripted",42,7,12,3,STUDS)
	sheet.box("scripted",43,10,10,2,CAGE)
	lit = _over(lit,sheet)
	lit.lights = Lights.canonical([Lights.fresh("spot",Vector2(48,13)).merged({"name":"Gallery lamp","aim":90.0,"spread":128.0,"reach":150.0,"strength":1.7,"soft":0.5,"falloff":0.6,"colour":"ffd9a0"},true)])
	add(lit,"Gallery",["gallery","corridor","steel","accent"],"A pane to look out of, and a lamp over it.")
	# Up and down. The rungs are the map's own ladder, so it is climbed.
	var shaft := _hall("Gallery shaft",52,72,[[6,0,40,72]],[g.call("up",25,0,"up"),g.call("down",25,71,"down")],0,true)
	shaft.fixed = ["turn"]
	var rungs := Sheet.new(52,72)
	_rungs(rungs,18,0,72)
	shaft = _over(shaft,rungs)
	shaft.structures.foreground = [{"id":"ladder","box":[18,0,16,72],"material":STEEL,"physical":false,"joins":[],"traversal":"ladder"}]
	for x: int in [0,46]: shaft.structures.regions.append({"id":"strap %d" % x,"box":[x,30,6,12],"fixed":true})
	add(shaft,"Gallery",["gallery","shaft","steel","ladder"],"The same hall stood up, with a ladder in it.")
	var step_ := _hall("Gallery shaft, short",52,24,[[6,0,40,24]],[g.call("up",25,0,"up"),g.call("down",25,23,"down")],0,true)
	step_.fixed = ["turn"]
	var few := Sheet.new(52,24)
	_rungs(few,18,0,24)
	step_ = _over(step_,few)
	step_.structures.foreground = [{"id":"ladder","box":[18,0,16,24],"material":STEEL,"physical":false,"joins":[],"traversal":"ladder"}]
	for x: int in [0,46]: step_.structures.regions.append({"id":"strap %d" % x,"box":[x,8,6,8],"fixed":true})
	add(step_,"Gallery",["gallery","shaft","steel","ladder"])
	# Corners and forks are the same whichever way they are turned.
	add(_hall("Gallery elbow",72,72,[[0,6,66,40],[26,6,40,66]],[g.call("left",0,25,"left"),g.call("down",45,71,"down")],6,true),"Gallery",["gallery","steel","corner"])
	add(_hall("Gallery fork",92,72,[[0,6,92,40],[26,6,40,66]],two.call(92)+[g.call("down",45,71,"down")],6,true),"Gallery",["gallery","steel","junction"])
	add(_hall("Gallery crossing",92,92,[[0,26,92,40],[26,0,40,92]],[g.call("left",0,45,"left"),g.call("right",91,45,"right"),g.call("up",45,0,"up"),g.call("down",45,91,"down")],26,true),"Gallery",["gallery","steel","junction"])
	var door := _hall("Gallery bulkhead",40,52,[[0,6,28,40]],[g.call("open side",0,25,"left")],6,true)
	var leaf := Sheet.new(40,52)
	leaf.box("play",28,6,6,40,WALL)
	leaf.box("play",28,6,1,40,HAZARD)
	leaf.box("play",33,6,1,40,GREASE)
	leaf.box("play",29,22,4,8,STUDS)
	door = _over(door,leaf)
	add(door,"Gallery",["gallery","steel","end"],"Shut. It closes an end either way.")
	_trap(g)


# One piece with what another sheet has drawn over it.
func _over(asset: Dictionary, sheet: Sheet) -> Dictionary:
	var size := Assembly.size_of(asset)
	for layer: String in sheet.layers:
		var was := Assembly.raster({"cells":asset.play.cells if layer == "play" else asset.rear[layer].cells,"carve":[]},size)
		for i: int in was.size(): was[i] = sheet.layers[layer][i] if sheet.layers[layer][i] > 0 else maxi(0,was[i])
		var rows: Array = Capture.Foundry.pack(was,size)
		if layer == "play": asset.play.cells = rows
		else: asset.rear[layer].cells = rows
	return asset


# A bay whose floor is one plate on two ties. What is on it goes down when they go.
func _trap(g: Callable) -> void:
	var s := _hall("Gallery trap bay",120,78,[[0,6,120,40],[24,46,72,32]],[g.call("left",0,25,"left"),g.call("right",119,25,"right")])
	var more := Sheet.new(120,78)
	# The floor: one block, and the lugs its ties hold it by.
	more.box("play",26,46,68,8,WALL)
	more.box("play",26,46,68,2,TREAD)
	for x: int in range(28,92,10): more.box("play",x,49,5,2,HAZARD)
	more.box("play",26,53,68,1,GREASE)
	for x: int in [34,85]:
		more.box("play",x-1,42,3,5,STUDS)
		more.box("scripted",x,6,1,37,PALE)
		more.box("scripted",x-2,6,5,3,STUDS)
	s = _over(s,more)
	s.structures.regions = [{"id":"roof","box":[24,0,72,6],"fixed":true},{"id":"west jamb","box":[0,46,24,6],"fixed":true},{"id":"east jamb","box":[96,46,24,6],"fixed":true},{"id":"trap","box":[26,42,68,12],"fixed":false,"strength":12.0}]
	s.structures.joins = []
	for side: Array in [["west tie",34],["east tie",85]]: s.structures.joins.append({"id":side[0],"a":[side[1],4],"b":[side[1],44],"ma":62,"mb":62,"strength":40.0})
	s.fixed = ["turn"]
	s.clearance = [[26,54,68,24]]
	s.knobs = [{"label":"Tie strength","part":"joins","ids":["west tie","east tie"],"field":"strength","least":0.1,"most":100.0,"value":40.0},{"label":"Floor strength","part":"regions","ids":["trap"],"field":"strength","least":0.1,"most":100.0,"value":12.0}]
	add(s,"Gallery",["gallery","steel","mechanism","by hand"],"Its floor hangs on two ties. Cut both and it goes, with whatever stands on it.")


# Steel that grips wood: a gallery on the one side and a trunk on the other.
func _collar() -> void:
	var shape := carried(44,"run",64)
	var s := Sheet.new(64,88)
	var bore := PackedInt32Array()
	bore.resize(64*88)
	for y: int in 88: for x: int in 64:
		var d := absf(y+0.5-44.0)
		var steel := x < 30
		var inner := 20.0 if x < 24 else lerpf(20.0,26.0,clampf((x-24)/20.0,0.0,1.0))
		if d < inner: bore[y*64+x] = 1; continue
		if steel:
			var outer := 26.0 if x < 12 else 32.0 if x < 18 else 42.0
			if d >= outer: continue
			var v := TREAD if d < inner+1.0 else WALL
			if x in [12,13,18,19]: v = PALE
			if x >= 20: v = STUDS if int(d)%7 < 2 and x in [23,24,25] else OXIDE if d > 27.0 else WALL
			if d > outer-1.0: v = SCORED
			s.put("play",x,y,v)
		elif d < 43.9-smoothstep(63.0,44.0,x)*3.0: s.put("play",x,y,_bark((d-inner)/maxf(5.0,44.0-inner),x,smoothstep(0.0,14.0,63.0-x),1.7+signf(y-44.0)))
	# Claws of the collar lie over the bark.
	for y: int in [6,20,62,76]:
		s.box("play",28,y,16,6,OXIDE)
		s.box("play",28,y,16,1,SCORED)
		s.box("play",39,y+2,3,2,PALE)
	for y: int in 88: for x: int in 64: if bore[y*64+x]: s.put("scripted",x,y,GREASE if x < 24 and x%8 == 0 else TEAL if x < 24 else TAR if (x+y/3)%9 else BARK)
	var made := finished("Trunk collar",s,[socket("gallery",0,43,"left","pipe","gallery",HALL),socket("trunk",63,43,"right","pipe","trunk",TRUNK)],Capture.Foundry.pack(bore,Vector2i(64,88)).map(func(r: Array) -> Array: return r.slice(0,4)))
	made.structures.regions = [{"id":"collar over","box":[14,2,14,14],"fixed":true},{"id":"collar under","box":[14,72,14,14],"fixed":true}]
	add(made,"Gallery",["gallery","trunk","junction","by hand"],"A gallery on one side, a hollow trunk on the other.")
