extends "res://scripts/worldsmith/brush.gd"

## Further brushes, drawn with the same few means as the first ones: the ground, one seed, one
## line. What each draws is chosen by its name; the numbers are in brush.gd with all the others.
const BONE := 68 | 108 << 16
const LOUVRE := 68 | 109 << 16


# ---- the surface -----------------------------------------------------------------------------

## The nearest open cell beside something solid, and the way out of it: [place, way] or [].
func _shore(p: Vector2, reach: int) -> Array:
	var best := []
	var far_ := 1e9
	for way: Vector2i in [Vector2i.DOWN,Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT]:
		var got: Variant = _surface(p,way,reach)
		if got == null: continue
		var d := (Vector2(got)+Vector2(0.5,0.5)).distance_to(p)
		if d >= far_: continue
		far_ = d
		best = [Vector2(got)+Vector2(0.5,0.5),-Vector2(way)]
	if best.is_empty(): return best
	# Out of the solid on the average, so that what grows on a slope stands square to it.
	var out := Vector2.ZERO
	for y: int in range(-5,6): for x: int in range(-5,6): if _solid(int(best[0].x)+x,int(best[0].y)+y): out -= Vector2(x,y)
	if out.length() > 4.0: best[1] = out.normalized()
	return best


func _tendrils() -> void:
	var next := 0.0
	var n := 0
	for row: Array in line:
		if row[2]*far < next: continue
		next = row[2]*far+maxf(3.0,_v("space",row[2])*dice.randf_range(0.5,1.5))
		n += 1
		if dice.randf() > _v("density",row[2])+0.15: continue
		var shore := _shore(row[0],72)
		if shore.is_empty(): continue
		var p: Vector2 = shore[0]
		var out: Vector2 = shore[1]
		var hand := 1.0 if dice.randf() < 0.72 else -1.0
		var turn: float = (row[3]*hand).angle()
		var long := maxi(6,int(_v("long",row[2])*lerpf(1.0,dice.randf_range(0.4,1.3),float(at.vary))*lerpf(0.4,1.0,row[1])*float(row[4])))
		var creeps := int(long*dice.randf_range(0.45,0.75))
		var wide := float(at.thick)
		var bend := 0.0
		var spin := 1.0 if dice.randf() < 0.5 else -1.0
		var leaf_at := 5+dice.randi_range(0,5)
		for s: int in long:
			var t := float(s)/long
			if s < creeps:
				# Along the surface: of the ways near its own, the one that stays beside something.
				var best := turn
				var score := -1e9
				for k: int in range(-4,5):
					var a := turn+k*0.32
					var q := p+Vector2.from_angle(a)*1.6
					if _solid(int(q.x),int(q.y)): continue
					var touch := 0.0
					for way: Vector2 in [Vector2(1.7,0),Vector2(-1.7,0),Vector2(0,1.7),Vector2(0,-1.7)]: if _solid(int((q+way).x),int((q+way).y)): touch = 1.0
					var mark := touch*2.2-absf(k)*0.22+_rough(s*3.0+k*40.0,n*70.0,20.0)*0.5*float(at.vary)
					if mark > score:
						score = mark
						best = a
				if score < -1e8: break
				turn = best
			else:
				# It lets go, lifts, and winds itself up.
				var free := float(s-creeps)/maxf(1.0,long-creeps)
				bend = lerpf(bend,spin*_v("curl",row[2])*free*free*0.75,0.3)
				turn += bend+angle_difference(turn,(out+Vector2.UP*0.6).angle())*0.06*(1.0-free)
			p += Vector2.from_angle(turn)
			if _solid(int(p.x),int(p.y)): break
			var w := maxf(0.0,wide*(1.0-t)-0.6)
			for k: int in range(-int(w*0.5),int(ceilf(w*0.5))+1):
				var q := p+Vector2.from_angle(turn+PI*0.5)*k
				if not _solid(int(q.x),int(q.y)): _put("scripted",int(q.x),int(q.y),TAR if k > 0 or (w < 1.0 and s%7 == 0) else BARK if t < 0.55 else MOSS)
			leaf_at -= 1
			if leaf_at > 0 or t > 0.93: continue
			leaf_at = 4+dice.randi_range(0,7)
			if dice.randf() > _v("leaf",row[2]): continue
			for way: int in ([-1,1] if dice.randf() < 0.45 else [1 if dice.randf() < 0.5 else -1]):
				var to := turn+way*dice.randf_range(0.7,1.2)
				var tip := p+Vector2.from_angle(to)*4.0
				if not _solid(int(tip.x),int(tip.y)): _leaf(p,to,dice.randf_range(3.5,7.0)*(1.15-t*0.5),LEAF if dice.randf() < 0.7 else MOSS,MOSS)


func _cover() -> void:
	var half := float(at.width)*0.5
	var seen := {}
	var drawn := []
	for row: Array in line:
		for side: int in [0,-1,1]:
			var x: int = int(row[0].x)+roundi(side*half*dice.randf())
			if seen.has(x): continue
			seen[x] = true
			var foot: Variant = _surface(Vector2(x+0.5,row[0].y),Vector2i.DOWN,int(half)+30)
			if foot == null: continue
			# Drifts: thick in places, and open ground between them.
			var thick := _rough(x,40.0,58.0)*0.55+0.5+_rough(x,90.0,15.0)*0.2-(1.0-_v("density",row[2]))
			if thick > 0.0: drawn.append([x,foot.y,thick,row])
	# From the far ones to the near ones, so that near leaves lie over far ones.
	for pass_: int in 2:
		for spot: Array in drawn:
			if (spot[0]+pass_)%2 == 0 and dice.randf() < 0.35: continue
			var row: Array = spot[3]
			var tall := _v("tall",row[2])*clampf(spot[2]*1.7,0.25,1.0)*lerpf(1.0,dice.randf_range(0.5,1.25),float(at.vary))*lerpf(0.5,1.0,row[1])*(1.0 if pass_ == 0 else 0.72)
			if dice.randf() < 0.5:
				# A blade.
				var lean := deg_to_rad(_v("lean",row[2]))+_rough(spot[0],700.0,24.0)*0.9+dice.randf_range(-0.25,0.25)
				for s: int in int(tall):
					var t := s/maxf(1.0,tall)
					var p := Vector2(spot[0]+0.5+sin(lean*(0.3+t))*s,spot[1]+0.5-s)
					if _solid(int(p.x),int(p.y)): break
					_put("scripted",int(p.x),int(p.y),MOSS if t < 0.45 or pass_ == 0 else LEAF)
			elif spot[0]%3 == pass_:
				# A broad leaf on a short stem.
				var a := -PI*0.5+dice.randf_range(-1.0,1.0)+deg_to_rad(_v("lean",row[2]))
				_leaf(Vector2(spot[0]+0.5,spot[1]+0.5-tall*dice.randf_range(0.1,0.45)),a,maxf(2.5,tall*dice.randf_range(0.45,0.8)),[MOSS,LEAF,LEAF,MOSS][dice.randi_range(0,3)] if pass_ == 1 else MOSS,MOSS if pass_ == 1 else TAR)
			if pass_ == 1 and dice.randf() < _v("bloom",row[2])*0.09*(1.0+spot[2]):
				var c := Vector2i(spot[0],spot[1]-int(tall*dice.randf_range(0.75,1.15)))
				for way: Vector2i in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]: if not _solid(c.x+way.x,c.y+way.y): _put("scripted",c.x+way.x,c.y+way.y,BLOOM)


const CRUST := {46:[11,11],40:[18,16],58:[3,2],57:[9,125],49:[53],43:[50],83:[56],62:[7],109:[57],97:[24,23]}

func _lichen() -> void:
	# Rings about scattered middles. Each has its own size, and may not be there at all.
	var half := float(at.width)*0.5
	var ring := float(at.ring)
	var tried := {}
	for i: int in range(0,line.size(),maxi(2,int(ring*0.4))):
		var row: Array = line[i]
		var reach := half*float(row[4])*lerpf(0.5,1.0,row[1])
		for gy: int in range(floori((row[0].y-reach)/ring),ceili((row[0].y+reach)/ring)+1):
			for gx: int in range(floori((row[0].x-reach)/ring),ceili((row[0].x+reach)/ring)+1):
				var g := Vector2i(gx,gy)
				if tried.has(g): continue
				var h := hash([g,dice.seed])
				var middle := (Vector2(g)+Vector2((h >> 10 & 1023)/1023.0,(h >> 20 & 1023)/1023.0))*ring
				if middle.distance_to(row[0]) > reach: continue
				tried[g] = true
				# They come in colonies, and a few stand alone.
				if (h & 1023)/1023.0 > _v("density",row[2])*clampf(1.0+_rough(middle.x,middle.y,80.0)*1.4,0.1,1.9): continue
				var r := ring*lerpf(0.55,0.16+pow(((h >> 5) & 255)/255.0,2.0)*1.1,float(at.vary))
				for y: int in range(floori(middle.y-r*1.2),ceili(middle.y+r*1.2)+1):
					for x: int in range(floori(middle.x-r*1.2),ceili(middle.x+r*1.2)+1):
						if x < 0 or y < 0 or x >= size.x or y >= size.y: continue
						var d := Vector2(x,y).distance_to(middle)/r+_rough(x*2.0,y*2.0,9.0)*0.2
						if d >= 1.0: continue
						var speck := _rough(x*3.0,y*3.0,7.0)
						var rim := d > 0.72
						if not rim and (d > 0.5 or speck < 0.12): continue
						var c := Vector2i(x,y)
						if _solid(x,y):
							if not _airy(c,int(at.air)): continue
						elif _there("scripted",y*size.x+x) == 0: continue
						_tone(c,CRUST,0 if rim and speck > -0.3 else 1)


# Whether there is open air within reach, looked for up and to the sides and then below.
func _airy(c: Vector2i, reach: int) -> bool:
	for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]:
		for s: int in range(1,reach+1):
			var q := c+way*s
			if q.x < 0 or q.y < 0 or q.x >= size.x or q.y >= size.y: break
			if not _solid(q.x,q.y): return true
	return false


# ---- hollows and stone -----------------------------------------------------------------------

func _cavity() -> void:
	var flat_ := float(at.flat)
	var spots := []
	var step_ := maxi(4,int(float(at.width)*0.08))
	for i: int in range(0,line.size()+step_-1,step_):
		var row: Array = line[mini(i,line.size()-1)]
		# The ends close like the ends of any hollow, and do not stop at a wall of their own width.
		spots.append([row[0],float(at.width)*0.5*float(row[4])*lerpf(0.4,1.0,row[1])*lerpf(0.72,1.0,smoothstep(0.0,0.3,minf(row[2],1.0-row[2])*2.0) if far > float(at.width) else 1.0),row[2]])
	var tops := {}
	# Which of them matter to a part of the area, eight cells at a time: the nearest, and those that
	# another cell of that part could be nearer to.
	var measure := func(p: Vector2, spot: Array) -> float:
		var off: Vector2 = p-spot[0]
		# A floor is flatter than a vault.
		off.y /= flat_*(0.8 if off.y > 0.0 else 1.0)
		return off.length()-spot[1]
	var near := {}
	for by: int in ceili(size.y/8.0): for bx: int in ceili(size.x/8.0):
		var all := spots.map(func(spot: Array) -> float: return measure.call(Vector2(bx*8+4,by*8+4),spot))
		var least: float = all.min()
		if least > float(at.wall)*2.2+float(at.width)*0.5*0.4*2.0+16.0/flat_: continue
		near[Vector2i(bx,by)] = range(spots.size()).filter(func(i: int) -> bool: return all[i] <= least+14.0/flat_).map(func(i: int) -> Array: return spots[i])
	for y: int in size.y:
		for x: int in size.x:
			var some: Array = near.get(Vector2i(x/8,y/8),[])
			if some.is_empty(): continue
			var p := Vector2(x+0.5,y+0.5)
			var d := 1e9
			var t := 0.0
			var r := 1.0
			for spot: Array in some:
				var off: Vector2 = p-spot[0]
				off.y /= flat_*(0.8 if off.y > 0.0 else 1.0)
				var e: float = off.length()-spot[1]
				if e < d:
					d = e
					t = spot[2]
					r = spot[1]
			if d > float(at.wall)*2.2+r*0.4: continue
			var rough := _v("rough",t)
			d += (_rough(p.x,p.y,62.0)*0.30+_rough(p.x+700.0,p.y,23.0)*0.11)*r*rough
			if _open_way(p): continue
			if d < 0.0:
				if _solid(x,y): layers.play[y*size.x+x] = 0 if not (shut.has("play") and shut.play[y*size.x+x]) else -1
				if _solid(x,y) and not tops.has(x): tops[x] = y
				continue
			var wall := _v("wall",t)*(1.0+_rough(p.x*1.3,p.y*1.3,30.0)*0.5*rough)
			if d < wall and _solid(x,y): _put("play",x,y,_bark(d/maxf(wall,1.0)*0.9,p.x+p.y*0.6,floorf(p.angle_to_point(spots[spots.size()/2][0])*2.0)+2.0))
	if float(at.bare) <= 0.0: return
	var keys := tops.keys()
	keys.sort()
	var next: float = keys[0]+6.0 if not keys.is_empty() else 0.0
	for x: int in keys:
		if x < next: continue
		next = x+lerpf(44.0,7.0,float(at.bare))*dice.randf_range(0.4,1.6)
		# From a roof of its own. Where the hollow was open air before, there is nothing to hang from.
		if _rough(x,20.0,50.0) < -0.25 or not _solid(x,tops[x]-1): continue
		var long := float(at.width)*flat_*dice.randf_range(0.12,0.5)
		var wide := dice.randf_range(1.0,3.4)
		var phase := dice.randf()*TAU
		for s: int in int(long):
			var q := x+sin(phase+s*0.07)*2.4*s/long
			var w := maxf(0.5,wide*(1.0-s/long))
			for dx: int in range(floori(q-w*0.5),floori(q+w*0.5)+1): if layers.play[clampi(tops[x]+s,0,size.y-1)*size.x+clampi(dx,0,size.x-1)] == 0 or not _solid(dx,tops[x]+s): _put("scripted",dx,tops[x]+s-1,TAR if dx == floori(q-w*0.5) else BARK)


func _crystals() -> void:
	var next := 0.0
	for row: Array in line:
		if row[2]*far < next: continue
		next = row[2]*far+maxf(4.0,_v("space",row[2])*dice.randf_range(0.55,1.6))
		var shore := _shore(row[0],72)
		if shore.is_empty(): continue
		# Druses: large in the middle of one, small and sparse between two.
		var druse := _rough(row[2]*far,300.0,95.0)*0.9+0.55
		if druse < 0.12 and float(at.vary) > 0.2: continue
		var size_ := lerpf(1.0,clampf(druse,0.15,1.5)*dice.randf_range(0.55,1.35),float(at.vary))*lerpf(0.4,1.0,row[1])
		# The tall one stands behind and its neighbours lean away from it.
		for k: int in [0,2,1]:
			var off: float = [0.0,-1.0,1.0][k]
			var axis: Vector2 = shore[1].rotated(off*dice.randf_range(0.28,0.62)+deg_to_rad(_v("lean",row[2]))+dice.randf_range(-0.14,0.14))
			var wide := _v("thick",row[2])*0.5*size_*(1.0 if k == 0 else dice.randf_range(0.5,0.85))
			_prism(shore[0]-shore[1]*3.0+axis.orthogonal()*off*wide*0.7,axis,_v("long",row[2])*size_*(1.0 if k == 0 else dice.randf_range(0.35,0.7))+3.0,maxf(1.2,wide),k == 0)


func _prism(foot: Vector2, axis: Vector2, long: float, half: float, behind: bool) -> void:
	var side := axis.orthogonal()
	var tip := minf(long*0.45,half*dice.randf_range(1.3,2.2))
	var ridge := dice.randf_range(-0.35,0.35)
	# The faces that look up and to the left are the lit ones.
	var lit := side.dot(Vector2(-0.45,-0.89)) > 0.0
	var box := Rect2(foot,Vector2.ZERO).expand(foot+axis*long).grow(half+1.0)
	for y: int in range(floori(box.position.y),ceili(box.end.y)):
		for x: int in range(floori(box.position.x),ceili(box.end.x)):
			var q := Vector2(x+0.5,y+0.5)-foot
			var u := q.dot(axis)
			var v := q.dot(side)/half
			if u < 0.0 or u > long or _solid(x,y): continue
			var room := 1.0-maxf(0.0,(u-(long-tip))/tip)
			# The point leans to the ridge, as such points do.
			if absf(v-ridge*(1.0-room)) > room: continue
			var bright: bool = (v > ridge) == lit
			var value := CUT if bright else FACET
			if absf(v-ridge) < 0.9/half and room > 0.9: value = FACET if bright else CUT
			if behind and not bright: value = ROCK
			if u > long-tip and bright and not behind: value = CUT
			if absf(v-ridge*(1.0-room)) > room-0.8/half and not bright: value = ROCK
			_put("play",x,y,value)


# ---- sheet and lattice -----------------------------------------------------------------------

## Every cell beside the line within `half`, once: cell -> [how far across, how far along, row].
func _strip(half: float) -> Dictionary:
	var out := {}
	for i: int in line.size():
		var row: Array = line[i]
		var wide := half*float(row[4])
		var side: Vector2 = row[3].orthogonal()
		for k: int in range(-ceili(wide*1.5),ceili(wide*1.5)+1):
			var q: Vector2 = row[0]+side*k/1.5
			for dx: int in [0,1]:
				var c := Vector2i(floori(q.x)+dx,floori(q.y))
				if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y: continue
				var p := Vector2(c)+Vector2(0.5,0.5)
				var d: float = absf(row[3].cross(p-row[0]))
				if d > wide or (out.has(c) and absf(out[c][0]) <= d): continue
				out[c] = [row[3].cross(p-row[0]),row[2]*far+(p-row[0]).dot(row[3]),row]
	return out


func _duct() -> void:
	var half := float(at.width)*0.5
	var step_ := maxf(12.0,float(at.space))
	# Straps first: the duct hangs in front of them.
	var n := 0
	var on := step_*0.5
	while on < far:
		n += 1
		var row: Array = line[mini(line.size()-1,int(on))]
		on += step_
		if n%2 == 0 or float(at.hang) < 1.0: continue
		for way: int in [-1,1]:
			var x := int(row[0].x)+way*int(half*0.55)
			var top: Variant = _surface(Vector2(x+0.5,row[0].y-half),Vector2i.UP,int(at.hang))
			if top == null: continue
			for y: int in range(top.y,int(row[0].y)): _put("scripted",x,y,GREASE if y%9 else PALE)
	var cells_ := _strip(half+2.0)
	for c: Vector2i in cells_:
		var it: Array = cells_[c]
		var wide := half*float(it[2][4])
		var up: float = it[0] if it[2][3].x >= 0.0 else -it[0]
		if absf(it[2][3].x) < 0.35: up = it[0]*(-1.0 if it[2][3].y > 0.0 else 1.0)
		var along := fposmod(it[1],step_)
		var flange := along < 3.0
		if absf(it[0]) > wide and not flange: continue
		var panel := floori(it[1]/step_)
		var value := BONE
		if flange: value = PALE if along < 1.0 else STUDS if absf(it[0]) > wide-3.0 or int(absf(it[0]))%7 < 2 else GREASE
		elif up < -wide+1.5: value = PALE
		elif up > wide-2.5: value = GREASE
		elif posmod(panel*7+int(dice.seed),5) == 0 and absf(it[0]) < wide-4.0 and along > 7.0 and along < step_-5.0: value = LOUVRE
		elif _rough(it[1],it[0]*2.0,24.0)*0.5+0.5+up/wide*0.3 > 1.15-_v("rust",it[2][2])*0.8: value = RUSTED
		elif absf(up-wide*0.15) < 0.6: value = LOUVRE
		_put("scripted",c.x,c.y,value)


const TRIM := {62:[7,114],63:[20,122],58:[2,118],57:[9,103],64:[105,106],43:[50],46:[11,37],40:[18,16],311:[94,92],53:[47],69:[48],119:[49,42],114:[32,46],49:[53],322:[130,131],319:[128,127],68:[108,109]}

func _trim() -> void:
	var half := float(at.width)*0.5
	var done := {}
	for i: int in range(0,line.size(),maxi(2,int(half/4.0))):
		var row: Array = line[i]
		for y: int in range(floori(row[0].y-half),ceili(row[0].y+half)+1):
			for x: int in range(floori(row[0].x-half),ceili(row[0].x+half)+1):
				var c := Vector2i(x,y)
				if done.has(c) or x < 1 or y < 1 or x >= size.x-1 or y >= size.y-1 or not _solid(x,y) or Vector2(c).distance_to(row[0]) > half: continue
				done[c] = true
				var deep := roundi(_v("deep",row[2]))
				var near := 99
				for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]:
					for s: int in range(1,mini(near,deep+1)):
						var q := c+way*s
						if q.x < 0 or q.y < 0 or q.x >= size.x or q.y >= size.y: break
						if not _solid(q.x,q.y): near = s; break
				if near <= deep: _tone(c,TRIM,1 if float(at.band) >= 0.5 and near > 1 else 0 if near == 1 or deep < 3 else 1)


func _truss() -> void:
	var half := float(at.width)*0.5
	var thick := float(at.thick)
	var step_ := maxf(8.0,float(at.space))
	var cells_ := _strip(half*1.0+1.0)
	for c: Vector2i in cells_:
		if _solid(c.x,c.y): continue
		var it: Array = cells_[c]
		var wide := half*float(it[2][4])
		var off: float = it[0]
		if absf(off) > wide: continue
		var cell := fposmod(it[1],step_*2.0)
		# The web goes from one chord to the other and back.
		var at_web := lerpf(-wide,wide,cell/step_) if cell < step_ else lerpf(wide,-wide,(cell-step_)/step_)
		var slope := sqrt(1.0+pow(2.0*wide/step_,2.0))
		var web := absf(off-at_web)/slope
		var chord := wide-absf(off)
		# Where the web meets this chord.
		var node_ := fposmod(it[1]-(0.0 if off < 0.0 else step_)+step_,step_*2.0)-step_
		node_ = absf(node_)
		var value := -1
		if chord < thick: value = PALE if (off < 0.0) == (it[2][3].x >= 0.0) and chord < 1.2 else GREASE if chord > thick-1.0 else MATTE
		elif web < thick*0.5: value = SCORED if off < at_web else GREASE
		if chord < thick+2.0 and node_ < thick*1.4 and value < 0: value = STUDS
		elif chord < thick and node_ < thick and chord > 1.0: value = STUDS
		if value < 0: continue
		if _rough(c.x,c.y,26.0)*0.5+0.5 > 1.05-float(at.rust)*0.8: value = OXIDE if value != GREASE else BURNT
		_put("play",c.x,c.y,value)
