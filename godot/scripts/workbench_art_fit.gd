extends RefCounted
## Geometry on a single captured material plane. Mark only the part the
## guard will let through. An unrelated wall cannot bridge two pieces.
const LEFT := 0
const RIGHT := 1
const STEP := 1
const LOOSE := 2
const HELD := 3
const LATE := 4
const MISSED := 5
const SEATED := 6
const CLEAR := 7
const OBSTRUCTED := 8
const INK := [Color.TRANSPARENT,Color("ff9446"),Color("c889ff"),Color("ff5977"),
	Color("ff5977"),Color("ffe865"),Color("55e8cf"),Color("4bbecf"),Color("ff5e51")]
const LEGEND := "Orange · edge mismatch    Violet · detached    Pink · held out    Yellow · missed pin    Mint · seated"
const LIMIT := "Four-way material contact only. No strength, support or traversal test."


static func measure(cells: PackedInt32Array, shape: Vector2i) -> Array:
	var result := []
	for right: bool in [false,true]:
		var start := -1
		var depth := shape.x
		for y: int in shape.y+1:
			var n := 0
			if y<shape.y:
				while n<shape.x and not cells[y*shape.x+(shape.x-1-n if right else n)]: n+=1
			if n:
				if start<0: start = y
				depth = mini(depth,n)
			elif start>=0:
				result.append({"right":right,"first":start,"last":y-1,"depth":depth})
				start = -1
				depth = shape.x
	return result


# Side measurements describe the fitted picture, including existing work.
# Mark a seam only on sides with a sampled neighbour to match.
static func sides(shape: Vector2i, at: Vector2i, cut: Rect2i, host: PackedInt32Array,
		plane: PackedInt32Array, marks: PackedByteArray) -> Array:
	var out := []
	for side: int in [LEFT,RIGHT]:
		var x := shape.x-1 if side==RIGHT else 0
		var p := at+Vector2i(shape.x if side==RIGHT else -1,0)
		var data := {"sampled":cut.has_point(p),"contacts":0,"rows":[],"rim":0,"reverse":0}
		out.append(data)
		if not data.sampled: continue
		for y: int in shape.y:
			var h := bool(host[(p.y-cut.position.y+y)*cut.size.x+p.x-cut.position.x])
			var here := bool(plane[y*shape.x+x])
			if h: data.rim += 1
			if h and here: data.contacts += 1
			if h!=here: data.rows.append(y)
			if h!=bool(plane[y*shape.x+shape.x-1-x]): data.reverse += 1
		if data.rim:
			for y: int in data.rows: marks[y*shape.x+x] = STEP
	return out


static func _touches(p: Vector2i, shape: Vector2i, at: Vector2i, cut: Rect2i,
		host: PackedInt32Array, body: PackedInt32Array) -> bool:
	var edge := p.x==0 or p.y==0 or p.x==shape.x-1 or p.y==shape.y-1
	for d: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var local := p+d
		if Rect2i(Vector2i.ZERO,shape).has_point(local):
			if edge or body[local.y*shape.x+local.x]: continue
		var spot := at+local
		if cut.has_point(spot) and host[(spot.y-cut.position.y)*cut.size.x+spot.x-cut.position.x]:
			return true
	return false


static func _flood(shape: Vector2i, body: PackedInt32Array, reached: PackedByteArray, start: int) -> void:
	var stack: Array[int] = [start]
	reached[start] = 1
	while not stack.is_empty():
		var i: int = stack.pop_back()
		for j: int in [i-1,i+1,i-shape.x,i+shape.x]:
			if j<0 or j>=body.size() or not body[j] or reached[j]: continue
			if absi(j/shape.x-i/shape.x)+absi(j%shape.x-i%shape.x)!=1: continue
			reached[j] = 1
			stack.append(j)


static func inspect(shape: Vector2i, at: Vector2i, cut: Rect2i, host: PackedInt32Array,
		plane: PackedInt32Array, body: PackedInt32Array, held: PackedByteArray, pins: Array) -> Dictionary:
	var marks := PackedByteArray()
	marks.resize(body.size())
	var edges := sides(shape,at,cut,host,plane,marks)
	var steps := 0
	var reverse := 0
	for index: int in 2:
		# A wall behind a diagonal brace or a ceiling lamp is context.
		# Pins express point contacts. Only infer a face join where an
		# unpinned component reaches a sampled populated edge.
		var side: Dictionary = edges[index]
		var x := shape.x-1 if index==RIGHT else 0
		var face := false
		if pins.is_empty() and side.rim:
			for y: int in shape.y:
				if body[y*shape.x+x]:
					face = true
					break
		if face:
			steps += side.rows.size()
			reverse += side.reverse
		else:
			for y: int in side.rows: marks[y*shape.x+x] = 0
	var reached := PackedByteArray()
	reached.resize(body.size())
	var gaps := []
	var contacts := 0
	var covered := 0
	var groups := 0
	var interior := false
	for pin: Array in pins:
		var p := Vector2i(pin[0],pin[1])
		if p.x>0 and p.y>0 and p.x<shape.x-1 and p.y<shape.y-1: interior = true
		var i := p.y*shape.x+p.x
		if body[i]: covered += 1
		if body[i] and _touches(p,shape,at,cut,host,body):
			contacts += 1
			marks[i] = SEATED
			if not reached[i]:
				_flood(shape,body,reached,i)
				groups += 1
		else:
			marks[i] = MISSED
			gaps.append(p)
	var loose := 0
	var locked := 0
	var late := 0
	var occupied := 0
	var example := Vector2i(-1,-1)
	for i: int in body.size():
		if held[i]:
			if held[i]==2: late += 1
			elif held[i]==1: locked += 1
			else: occupied += 1
			if marks[i]!=MISSED: marks[i] = LATE if held[i]==2 else HELD
		elif not pins.is_empty() and body[i] and not reached[i]:
			loose += 1
			if not marks[i]: marks[i] = LOOSE
		if example.x<0 and marks[i] and marks[i]!=SEATED: example = Vector2i(i%shape.x,i/shape.x)
	var title := "No pins"
	if not pins.is_empty():
		title = "%d/%d covered · %d %s contacts"%[covered,pins.size(),contacts,"anchor" if interior else "rim"]
		if loose: title += " · %d cells separate"%loose
		if groups>1: title += " · %d pin groups"%groups
	var alerts := []
	var hint := ""
	if not gaps.is_empty():
		alerts.append("%d missed pin%s"%[gaps.size(),"" if gaps.size()==1 else "s"])
		hint = "Seat the mount at local %s against existing material."%gaps[0]
		example = gaps[0]
	if late+locked+occupied:
		alerts.append("%d held out"%(late+locked+occupied))
		if hint.is_empty(): hint = "Move the overlap or skip that part. Keep the host edit."
	if loose:
		alerts.append("%d detached"%loose)
		if hint.is_empty(): hint = "Bridge violet cells to a seated pin or turn that part off."
	if groups>1:
		alerts.append("%d pin groups"%groups)
		if hint.is_empty(): hint = "Add a continuous link if these pins should join."
	if steps:
		alerts.append("%d unmatched"%steps)
		if hint.is_empty():
			hint = "Try Flip mix. Opposite edges match more rows." if reverse<steps else "Refit the stepped edge to the marked rows."
	if hint.is_empty(): hint = "No marked seam conflicts. Check the required clear depth."
	var label: String = alerts[0] if not alerts.is_empty() else ("%d seated"%contacts if not pins.is_empty() else "Inspect edges")
	var note := title+"\n"+" · ".join(alerts)
	if not alerts.is_empty():
		note += "\n"+hint
		if example.x>=0: note += "\nMap %s   /   local %s"%[at+example,example]
	if late+locked+occupied:
		note += "\nHeld out · %d protected · %d changed · %d occupied"%[locked,late,occupied]
	if not gaps.is_empty(): note += "\nMissed pins (local) "+str(gaps)
	return {"marks":marks,"edges":edges,"contacts":contacts,"covered":covered,"steps":steps,"loose":loose,
		"gaps":gaps,"held":locked+late+occupied,"late":late,"locked":locked,"occupied":occupied,"groups":groups,
		"label":label,"title":title,"hint":hint,"note":note.strip_edges(),"warning":not alerts.is_empty()}


# Re-test the same requested band against each fitted take, even when a
# proposed wall closes the recess completely. Never change the write mask.
static func probe(report: Dictionary, shape: Vector2i, fitted: PackedInt32Array, band: Dictionary) -> void:
	if band.is_empty(): return
	var minimum: int = band.depth
	for y: int in range(band.first,band.last+1):
		for dx: int in band.depth:
			var i := y*shape.x+(shape.x-1-dx if band.right else dx)
			if fitted[i]: minimum = mini(dx,minimum)
			if report.marks[i] in [HELD,LATE,MISSED]: continue
			report.marks[i] = OBSTRUCTED if fitted[i] else CLEAR
	report.clear = minimum
	var label := "%d/%d clear"%[minimum,band.depth]
	var hint := "Blue · empty band. Red · material in the probe."
	if minimum<band.depth:
		hint = "Move the red obstruction or try another take."
		report.warning = true
	report.label = label
	report.hint = hint
	report.note = "%s · rows %d–%d\n%s\n%s"%[label,band.first,band.last,hint,report.note]


static func tint(image: Image, marks: PackedByteArray, shape: Vector2i, offset := 0) -> void:
	for i: int in marks.size():
		var mark := marks[i]
		if not mark: continue
		var x := i%shape.x+offset
		var y := i/shape.x
		var strength := 0.35 if mark in [LOOSE,CLEAR] else (1.0 if mark>=MISSED else 0.8)
		image.set_pixel(x,y,image.get_pixel(x,y).lerp(INK[mark],strength))


static func texture(marks: PackedByteArray, shape: Vector2i) -> ImageTexture:
	var image := Image.create(shape.x,shape.y,false,Image.FORMAT_RGBA8)
	for i: int in marks.size():
		if not marks[i]: continue
		var ink: Color = INK[marks[i]]
		ink.a = 0.4 if marks[i] in [LOOSE,CLEAR] else 0.92
		image.set_pixel(i%shape.x,i/shape.x,ink)
	return ImageTexture.create_from_image(image)


static func draw(overlay: Control, rect: Rect2, content: Rect2, picture: ImageTexture, gaps: Array) -> void:
	var shown := rect.intersection(content)
	if not shown.has_area(): return
	var scale := picture.get_size()/rect.size
	overlay.draw_texture_rect_region(picture,shown,Rect2((shown.position-rect.position)*scale,shown.size*scale))
	for gap: Vector2i in gaps:
		var point := rect.position+(Vector2(gap)+Vector2(0.5,0.5))/scale
		if not shown.has_point(point): continue
		overlay.draw_arc(point,6,0,TAU,16,Color("382700"),3.0)
		overlay.draw_arc(point,6,0,TAU,16,INK[MISSED],1.5)
