extends RefCounted

# An ordered subset of Setup-v2 actors. The first spawn is the anchor.
# No session, terrain, navigation, live motion or authority crosses canvases.
const Setup = preload("res://scripts/workbench_setup.gd")
const Files = preload("res://scripts/workbench_file_transaction.gd")
const MAX_ACTORS := 16
const MAX_KITS := 256
const DIRECTORY := "user://workbench-kits"
const PREFIX := "kit-"
const FILE := "cast.json"


static func _result(reason: String, kit: Dictionary = {}) -> Dictionary:
	return {"ok":reason.is_empty(),"error":reason,"kit":kit if reason.is_empty() else {}}


static func _relations(actor: Dictionary) -> Dictionary:
	return actor.get("control",{}).get("ambient",{}).get("relations",{})


static func valid(kit: Variant) -> String:
	if not Setup._keys(kit,["version","extent","actors"]) or not Setup._integer(kit.version,1,1):
		return "Unsupported cast kit format."
	if not kit.extent is Array or kit.extent.size()!=2:
		return "Missing source canvas dimensions."
	for side: Variant in kit.extent:
		if not Setup._integer(side,Setup.CanvasLimits.MIN_SIDE,Setup.CanvasLimits.MAX_SIDE):
			return "Invalid source canvas dimensions."
	var size := Setup.extent_of(kit)
	if not Setup.CanvasLimits.valid(size): return Setup.CanvasLimits.error(size)
	if not kit.actors is Array or kit.actors.is_empty() or kit.actors.size()>MAX_ACTORS:
		return "Choose 1–%d actors for a cast kit." % MAX_ACTORS
	for i: int in kit.actors.size():
		var actor: Variant = kit.actors[i]
		if not actor is Dictionary or actor.has("pixelflyers_motion") or not Setup._integer(actor.get("id"),i+1,i+1):
			return "Kit members need consecutive local IDs and no saved motion."
		var problem := Setup._actor_error(actor,size,Setup.RESPONSES[0])
		if not problem.is_empty(): return "Member %d · %s" % [i+1,problem]
		var peer := int(_relations(actor).get("peer_id",-1))
		if peer != -1 and (peer < 1 or peer > kit.actors.size()):
			return "The preferred peer must be a member of this kit."
	# Admission on the destination must additionally include existing actors.
	var limits := Setup.SandboxCapacity.defaults()
	limits.logical_limit = MAX_ACTORS
	limits.body_limit = Setup.SandboxCapacity.MAX_BODIES
	limits.proxy_limit = Setup.SandboxCapacity.MAX_BODIES
	return Setup.ActorCatalog.capacity_error(kit.actors,limits)


static func build(doc: Dictionary, ids: Array, anchor_id: int) -> Dictionary:
	if ids.is_empty() or ids.size()>MAX_ACTORS: return _result("Choose 1–%d actors." % MAX_ACTORS)
	var reason := Setup.validate(doc,false)
	if not reason.is_empty(): return _result(reason)
	var members := {}
	for actor: Dictionary in doc.actors: members[int(actor.id)] = actor
	var order: Array[int] = [anchor_id]
	var chosen := {}
	for id: Variant in ids:
		if not id is int or not members.has(id) or chosen.has(id):
			return _result("Select each installed actor once.")
		chosen[id] = true
		if id != anchor_id: order.append(id)
	if not chosen.has(anchor_id): return _result("Include the anchor in the selection.")
	var actors: Array[Dictionary] = []
	for id: int in order:
		var copy: Dictionary = members[id].duplicate(true)
		copy.erase("pixelflyers_motion")
		copy.id = actors.size()+1
		var links := _relations(copy)
		var peer := int(links.get("peer_id",-1))
		if peer != -1:
			if not chosen.has(peer): return _result("Include preferred peer #%d or clear that controller link." % peer)
			links.peer_id = order.find(peer)+1
		Setup.canonical_actor_numbers(copy)
		actors.append(copy)
	var kit := {"version":1,"extent":Array(PackedInt32Array(doc.extent)),"actors":actors}
	return _result(valid(kit),kit)


# Used by the cursor preview and the final stamp. Keep fractional spacing,
# including exact right-angle offsets even on the widest canvases.
static func pose(actor: Dictionary, anchor: Vector2, point: Vector2, angle: float) -> Dictionary:
	var offset := Setup.point(actor.spawn)-anchor
	var turn := wrapf(angle,-180.0,180.0)
	if turn == 90.0: offset = Vector2(-offset.y,offset.x)
	elif turn == -90.0: offset = Vector2(offset.y,-offset.x)
	elif turn == -180.0: offset = -offset
	elif turn != 0.0: offset = offset.rotated(deg_to_rad(turn))
	var heading := float(actor.get("spawn_rotation_degrees",0.0))
	if turn != 0.0: heading = wrapf(heading+turn,-180.0,180.0)
	return {"position":point+offset,"rotation_degrees":heading}


static func stamp(kit: Dictionary, point: Vector2, next_id: int, angle: float = 0.0) -> Array[Dictionary]:
	var actors: Array[Dictionary] = []
	if not point.is_finite() or not is_finite(angle) or not valid(kit).is_empty() \
			or next_id<1 or next_id>2147483647-kit.actors.size(): return actors
	var anchor := Setup.point(kit.actors[0].spawn)
	for source: Dictionary in kit.actors:
		var at := pose(source,anchor,point,angle)
		var actor := source.duplicate(true)
		actor.id = next_id+actors.size()
		actor.spawn = [at.position.x,at.position.y]
		if actor.has("spawn_rotation_degrees") or at.rotation_degrees != 0.0:
			actor.spawn_rotation_degrees = at.rotation_degrees
		var links := _relations(actor)
		if links.get("peer_id",-1) != -1: links.peer_id = next_id+int(links.peer_id)-1
		actors.append(actor)
	return actors


static func _title_ok(title: String) -> bool:
	if title.is_empty() or title.length()>48 or title.strip_edges()!=title: return false
	for c: String in title:
		if c not in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_ ": return false
	return true


static func _directory(create: bool = false) -> DirAccess:
	var user := DirAccess.open("user://")
	if user == null or user.is_link("workbench-kits"): return null
	if create and not user.dir_exists("workbench-kits"):
		if user.make_dir("workbench-kits") != OK: return null
	return DirAccess.open(DIRECTORY)


static func _path(root: DirAccess, title: String) -> String:
	if root == null or not _title_ok(title): return ""
	var folder := PREFIX+title
	if not root.dir_exists(folder) or root.is_link(folder): return ""
	var path := DIRECTORY.path_join(folder)
	var sub := DirAccess.open(path)
	if sub == null or sub.is_link(FILE): return ""
	return path.path_join(FILE)


static func names() -> Array[String]:
	var result: Array[String] = []
	var root := _directory()
	if root == null or root.list_dir_begin()!=OK: return result
	var folder := root.get_next()
	while not folder.is_empty() and result.size()<MAX_KITS:
		if root.current_is_dir() and folder.begins_with(PREFIX):
			var title := folder.trim_prefix(PREFIX)
			var path := _path(root,title)
			if not path.is_empty() and FileAccess.file_exists(path): result.append(title)
		folder = root.get_next()
	root.list_dir_end()
	result.sort()
	return result


static func _refused(reason: String) -> Dictionary:
	return {"ok":false,"error":reason}


static func save(title: String, kit: Dictionary) -> Dictionary:
	if not _title_ok(title): return _refused("Use 1–48 letters, digits, internal spaces, underscores or hyphens.")
	var reason := valid(kit)
	if not reason.is_empty(): return _refused(reason)
	var text := JSON.stringify(kit,"",true,true)
	if text.to_utf8_buffer().size()>Setup.BYTE_LIMIT: return _refused("Cast kit exceeds 1 MiB.")
	var root := _directory(true)
	if root == null: return _refused("Cannot open the cast kit library.")
	if names().size()>=MAX_KITS: return _refused("The cast kit library is full.")
	# A new directory reserves this title before the transactional file write.
	# Two editors cannot both obtain the same slot.
	var folder := PREFIX+title
	if root.dir_exists(folder) or root.file_exists(folder) or root.is_link(folder) or root.make_dir(folder)!=OK:
		return _refused("Title already used or unavailable. Choose another name.")
	var path := _path(root,title)
	if path.is_empty() or FileAccess.file_exists(path): return _refused("Unavailable cast kit location.")
	var result := Files.write_text(path,text,Setup.BYTE_LIMIT)
	if not result.ok: root.remove(folder) # Only succeeds for an empty reservation.
	return {"ok":result.ok,"error":result.error}


static func load_kit(title: String) -> Dictionary:
	var path := _path(_directory(),title)
	if path.is_empty(): return _result("Choose an existing cast kit.")
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null: return _result("Cannot open the cast kit.")
	if file.get_length()>Setup.BYTE_LIMIT: return _result("Cast kit exceeds 1 MiB.")
	var parser := JSON.new()
	if parser.parse(file.get_as_text())!=OK: return _result("Invalid cast kit JSON.")
	var reason := valid(parser.data)
	if not reason.is_empty(): return _result(reason)
	var kit: Dictionary = parser.data
	kit.version = 1
	kit.extent = Array(PackedInt32Array(kit.extent))
	for actor: Dictionary in kit.actors: Setup.canonical_actor_numbers(actor)
	return _result("",kit)
