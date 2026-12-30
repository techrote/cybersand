extends RefCounted

## Per-Workbench foreground index. Only the attached top lip meets walkers.
## Play, structural load, equipment and the ordinary terrain ray layer stay
## independent. Index changes happen at the same boundaries as the pictures.
const LAYER := 1 << 18 # ObjectShard uses 1 << 19 for the canvas frame.
const STRIDE := 64.0
const MARGIN := 18.0
var surfaces := {}
var _columns := {}
var _owner := 0


func sync(parent: Node, fronts: Dictionary) -> void:
	var owner := parent.get_instance_id() if is_instance_valid(parent) else 0
	if _owner != owner:
		# A replacement session gets a new private space and fresh contacts.
		for id: String in surfaces.keys(): retire(id)
		_owner = owner
	if owner == 0: return
	for id: String in surfaces.keys():
		var front: Dictionary = fronts.get(id,{})
		if front.get("phase") != "attached" or front.source.get("traversal","") != surfaces[id].role \
				or Rect2(front.box) != surfaces[id].box:
			retire(id)
	for id: String in fronts:
		var front: Dictionary = fronts[id]
		if surfaces.has(id) or front.phase != "attached" or not front.source.has("traversal"):
			continue
		var box := Rect2(front.box)
		var entry := {"id":id,"role":front.source.traversal,"box":box,
			"first":floori((box.position.x-MARGIN)/STRIDE),"last":floori((box.end.x+MARGIN)/STRIDE)}
		if entry.role != "ladder":
			var body := StaticBody2D.new()
			body.top_level = true
			body.collision_layer = LAYER
			body.collision_mask = 0
			body.set_meta(&"deckwalker",id)
			body.position = Vector2(box.get_center().x,box.position.y+0.5)
			var lip := CollisionShape2D.new()
			var shape := RectangleShape2D.new()
			shape.size = Vector2(box.size.x,1.0)
			lip.shape = shape
			lip.one_way_collision = true
			lip.one_way_collision_margin = 1.0
			body.add_child(lip)
			parent.add_child(body)
			entry.body = body
		surfaces[id] = entry
		for column: int in range(entry.first,entry.last+1):
			if not _columns.has(column): _columns[column] = []
			_columns[column].append(entry)


func retire(id: String) -> void:
	var entry: Dictionary = surfaces.get(id,{})
	if entry.is_empty(): return
	for column: int in range(entry.first,entry.last+1):
		_columns[column].erase(entry)
		if _columns[column].is_empty(): _columns.erase(column)
	if entry.has("body") and is_instance_valid(entry.body):
		# Withdraw before attempting foreground -> Play admission, even when
		# the actor still overlaps and the physical transfer must wait.
		entry.body.collision_layer = 0
		entry.body.queue_free()
	surfaces.erase(id)


func near(x: float) -> Array:
	return _columns.get(floori(x/STRIDE),[])
