class_name CyberCueLight
extends RefCounted
## Light that aims, tools and their work give off: a fine line along a tool's own muzzle, a soft mark where it ends, and a short
## glow where something was done. Everything is read from what the game already decided this turn: the muzzle and its direction,
## the head's own range, the target it has found, the effects it has published. Nothing here picks a target, and nothing it
## shows is asked about by anything else. `strength` 0 draws none of it.
const Heads = preload("res://scripts/usable_catalog.gd")
const MISS := Color(1.0,0.38,0.30)
const MOST := 20


## Where the line of a tool ends: the first cell a collider fills, or its range. {from, to, hit, colour, ready}, or nothing.
static func line_of(actor: Dictionary, solid: Image) -> Dictionary:
	if not actor.get("rack",false) or actor.get("state","") not in ["none","held"] or int(actor.get("usable_index",-1)) < 0: return {}
	var head: Dictionary = Heads.entry(int(actor.usable_index))
	if head.is_empty(): return {}
	var from: Vector2 = actor.muzzle
	var way: Vector2 = Vector2(actor.direction).normalized()
	if way == Vector2.ZERO or not from.is_finite(): return {}
	var far := clampf(float(head.get("range",40.0)),6.0,120.0)
	var to := from+way*far
	var hit := false
	if solid != null:
		var size_ := Vector2(solid.get_size())
		for i: int in range(2,int(far)+1):
			var at := from+way*float(i)
			if at.x < 0.0 or at.y < 0.0 or at.x >= size_.x or at.y >= size_.y: break
			if solid.get_pixelv(Vector2i(at)).r > 0.5:
				to = at-way*0.5
				hit = true
				break
	return {"from":from,"to":to,"hit":hit,"colour":head.get("color",Color(0.6,0.9,0.95)),"target":not Dictionary(actor.get("interaction",{})).is_empty()}


## Rows for CyberActorShadows: small lamps of the room for as long as the cue lasts.
static func streaks(usables: Dictionary, parts: Array, solid: Image, strength: float) -> Array:
	var out: Array = []
	if strength <= 0.0: return out
	for actor: Variant in usables.get("actors",[]):
		if not actor is Dictionary: continue
		var line := line_of(actor,solid)
		if line.is_empty(): continue
		if line.hit: out.append(CyberActorShadows.streak(line.to,line.to,1.4,line.colour,0.55*strength))
		if line.target:
			var cell := Vector2(actor.interaction.cell)+Vector2(0.5,0.5)
			out.append(CyberActorShadows.streak(cell,cell,2.0,Color(0.4,1.0,0.86),0.8*strength))
	for p: Variant in usables.get("projectiles",[]):
		if p is Dictionary and p.get("position") is Vector2:
			out.append(CyberActorShadows.streak(p.position,p.position-Vector2(p.get("velocity",Vector2.ZERO)).limit_length(40.0)*0.08,1.3,p.get("color",Color.WHITE),1.1*strength))
	for effect: Variant in usables.get("effects",[]):
		if not effect is Dictionary or not effect.get("position") is Vector2: continue
		var life := 1.0-clampf(float(effect.get("age",0.0))/maxf(0.001,float(effect.get("ttl",0.2))),0.0,1.0)
		if life > 0.03: out.append(CyberActorShadows.streak(effect.position,effect.position,clampf(float(effect.get("radius",2.0)),1.5,7.0),effect.get("color",Color.WHITE),1.6*life*life*strength))
	for part: Dictionary in parts:
		if not part.has("cue"): continue
		var cue: Dictionary = part.cue
		if cue.has("cable"):
			var line: Dictionary = cue.cable
			if float(line.get("event_time",0.0)) > 0.0 and line.get("event","") not in ["jet","wrap","unwrap"] and line.get("event_point") is Vector2:
				var failed: bool = line.event in ["miss","broken","empty"]
				out.append(CyberActorShadows.streak(line.event_point,line.event_point,2.6,MISS if failed else Color(1.0,0.72,0.40),clampf(float(line.event_time)*6.0,0.0,1.0)*(0.7 if failed else 1.5)*strength))
			if line.get("next") is Vector2 and line.next.is_finite(): out.append(CyberActorShadows.streak(line.next,line.next,1.2,Color(0.78,0.90,1.0),0.35*strength))
			if float(line.get("jet",0.0)) != 0.0: out.append(CyberActorShadows.streak(part.transform.origin,part.transform.origin+Vector2.LEFT*float(line.jet)*5.0,2.0,Color(0.53,0.79,1.0),1.2*strength))
		if cue.has("grip") and cue.grip.has("hit"):
			var age := clampf(float(cue.grip.age)/14.0,0.0,1.0)
			out.append(CyberActorShadows.streak(cue.grip.hit,cue.grip.hit,2.0+3.0*age,Color(1.0,0.72,0.38),2.0*(1.0-age)*(1.0-age)*strength))
		if out.size() >= MOST: break
	return out.slice(0,MOST)


## The line itself, over the lit picture. canvas: the overlay that draws it; place: World cells to its pixels; unit: pixels a cell.
static func draw(canvas: CanvasItem, line: Dictionary, place: Callable, unit: float, strength: float) -> void:
	var from: Vector2 = place.call(line.from)
	var to: Vector2 = place.call(line.to)
	if from.distance_to(to) < 3.0: return
	var ink: Color = line.colour
	var way := from.direction_to(to)
	var start := from+way*unit*2.0
	# Brightest at the tool and at what it has found. Past its range it simply fades out.
	var points := PackedVector2Array([start,start.lerp(to,0.35),start.lerp(to,0.8),to])
	var last := 0.85 if line.hit else 0.0
	for layer: Array in [[3.4,0.10],[1.5,0.30],[0.7,0.80]]:
		var a: float = layer[1]*strength
		canvas.draw_polyline_colors(points,PackedColorArray([Color(ink,a*0.75),Color(ink,a*0.45),Color(ink,a*lerpf(0.25,0.7,last)),Color(ink,a*last)]),maxf(layer[0]*clampf(unit*0.35,0.8,1.6),0.8),true)
	if not line.hit: return
	for ring: Array in [[2.6,0.10],[1.5,0.22],[0.6,0.95]]: canvas.draw_circle(to,ring[0]*clampf(unit*0.6,1.4,3.2),Color(ink if ring[0] > 1.0 else ink.lightened(0.5),ring[1]*strength))
