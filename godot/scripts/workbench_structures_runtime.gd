extends Control

## The controller calls this facade only after collecting the exclusive World.
## No live ID, break, or partially consumed release goes into a saved start.
const Setup = preload("res://scripts/workbench_setup.gd")
const Document = preload("res://scripts/workbench_structures_document.gd")
var ctl: Node
var doc := {}
var authored := false
var last_event := {}
var _native_event := {}
var _attached := {}
var _retired := {}
var _joined := {}

func mount(owner: Node) -> void:
	ctl = owner
	name = "StructuralTies"
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 43
	ctl.host.world_view.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	set_process(false)


func _boundary() -> bool:
	return ctl.active() and not ctl.material.pending() and ctl.material._boundary()


func apply(next: Dictionary) -> Dictionary:
	var problem := Document.problem(next,Setup.extent_of(ctl.bench.applied),Setup._stamp_material)
	if not problem.is_empty(): return {"accepted":false,"reason":problem}
	if not ctl.host.paused or ctl.bench.busy():
		return {"accepted":false,"reason":"Pause and finish the current edit first."}
	var live: bool = ctl.active()
	if live:
		if not _boundary(): return {"accepted":false,"reason":"Wait for the completed turn."}
		var world: Object = ctl.material._world
		if not world.has_method("object_shard_set_structure"):
			return {"accepted":false,"reason":"This start needs the Structures native library."}
		for front: Dictionary in next.foreground:
			if _retired.has(front.id) and front != _retired[front.id]:
				return {"accepted":false,"reason":"Restore the start before replacing a released piece."}
			for id: String in front.joins:
				if _retired.has(front.id) and not _retired[front.id].joins.has(id):
					return {"accepted":false,"reason":"A released piece cannot carry new bonds."}
		if not world.object_shard_set_structure(next):
			return {"accepted":false,"reason":"Native support update refused. Check bounds and the current turn."}
	doc = next.duplicate(true)
	authored = doc != Document.fresh()
	ctl.bench.foreground.install(doc.foreground)
	_attached.clear()
	_joined.clear()
	for row: Dictionary in doc.joins: _attached[row.id] = true
	for front: Dictionary in doc.foreground:
		for id: String in front.joins: _joined[id] = front.id
	set_process(not doc.joins.is_empty())
	if live: _observe()
	queue_redraw()
	return {"accepted":true,"reason":""}


func inspect(cell: Vector2i) -> Dictionary:
	if not _boundary():
		return {"material":Document.material_at(ctl.bench,cell),"last_event":last_event}
	var info := {}
	if ctl.material._world.has_method("object_shard_structure_at"):
		info = ctl.material._world.object_shard_structure_at(cell.x,cell.y)
	var pick: Dictionary = ctl.material.inspect(cell)
	info.material = pick.get("material",0)
	if pick.has("body"): info.body = pick.body
	info.last_event = last_event
	for front: Dictionary in doc.get("foreground",[]):
		if Document.rect(front).has_point(cell):
			info.foreground = ctl.bench.foreground.state(front.id)
	return info


func _event(kind: String, id: String, cell: Vector2i) -> void:
	last_event = {"kind":kind,"id":id,"x":cell.x,"y":cell.y,"turn":ctl.completed_intervals}


func _observe() -> void:
	if not _boundary(): return
	var info: Dictionary = ctl.material._world.object_shard_structure_at(-1,-1)
	if info.is_empty():
		return
	var event: Dictionary = info.get("last_event",{})
	if not event.is_empty() and event != _native_event:
		_native_event = event.duplicate(true)
		last_event = event.duplicate(true)
		last_event.turn = ctl.completed_intervals
	for row: Dictionary in info.get("joins",[]):
		_attached[row.id] = row.active


func fractured(cell: Vector2i) -> void:
	if not doc.is_empty(): _observe()
	if last_event.get("turn",-1) != ctl.completed_intervals:
		_event("strain fracture · trigger unknown","",cell)


func cut_join(id: String) -> bool:
	if not ctl.active() or not ctl.settle_for_pause() or not _boundary(): return false
	if not _attached.get(id,false) or not ctl.material._world.object_shard_cut_join(id): return false
	_attached[id] = false
	for row: Dictionary in doc.joins:
		if row.id == id: _event("support removed",id,Document.point(row.b))
	_drop_unheld()
	queue_redraw()
	return true


func _detach(front: Dictionary) -> void:
	_retired[front.id] = front.duplicate(true)
	ctl.bench.foreground.release(front.id,ctl)
	if front.joins.is_empty() or front.physical:
		_event("physical release" if front.physical else "cosmetic fallout",front.id,Document.rect(front).position)


func release(id: String) -> bool:
	if not ctl.active() or not ctl.settle_for_pause() or not _boundary() or _retired.has(id): return false
	for front: Dictionary in doc.get("foreground",[]):
		if front.id != id: continue
		# Constraints retire before the presentation can ask for collision.
		for bond: String in front.joins:
			if not _attached.get(bond,false): continue
			if not ctl.material._world.object_shard_cut_join(bond): return false
			_attached[bond] = false
			_event("support removed",bond,Document.rect(front).position)
		_detach(front)
		queue_redraw()
		return true
	return false


func _drop_unheld() -> void:
	for front: Dictionary in doc.foreground:
		if _retired.has(front.id) or front.joins.is_empty(): continue
		if not front.joins.any(func(id: String) -> bool: return _attached.get(id,false)):
			_detach(front)


func completed() -> void:
	if not _boundary(): return
	_observe()
	_drop_unheld()
	if not _retired.is_empty(): ctl.bench.foreground.step(ctl)


func cut_at(cell: Vector2i, reach: int) -> bool:
	if doc.is_empty(): return false
	for front: Dictionary in doc.foreground:
		if not _retired.has(front.id) and Document.rect(front).has_point(cell):
			return release(front.id)
	for row: Dictionary in doc.joins:
		if not _attached.get(row.id,false): continue
		var a := Vector2(Document.point(row.a))
		var b := Vector2(Document.point(row.b))
		var p := Vector2(cell)
		# Let a direct hit on material damage the real anchor or deck.
		if minf(a.distance_to(p),b.distance_to(p)) <= reach: continue
		if Geometry2D.get_closest_point_to_segment(p,a,b).distance_to(p) <= reach:
			return cut_join(row.id)
	return false


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if doc.is_empty() or not ctl.active(): return
	var mapping: Transform2D = ctl._overlay._mapping()
	if not mapping.is_finite(): return
	var width := maxf(1.5,mapping.x.x*1.25)
	for row: Dictionary in doc.joins:
		if not _attached.get(row.id,false): continue
		var a := mapping*(Vector2(Document.point(row.a))+Vector2.ONE*0.5)
		var b := mapping*(Vector2(Document.point(row.b))+Vector2.ONE*0.5)
		var colour := Color("7fffd0") if _joined.has(row.id) else Color("ffbe54")
		draw_line(a,b,Color("151a20"),width*2.4)
		draw_line(a,b,colour,width)
		for pt: Vector2 in [a,b,a.lerp(b,0.5)]:
			draw_rect(Rect2(pt-Vector2.ONE*width*2,Vector2.ONE*width*4),colour)
			draw_rect(Rect2(pt-Vector2.ONE*width,Vector2.ONE*width*2),Color("313332"))
