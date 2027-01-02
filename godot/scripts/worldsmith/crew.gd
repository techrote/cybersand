extends RefCounted

## Machines as part of a piece. Each is one actor of the map's own cast, under the number the map
## gave it, and only the cast's owner builds or removes one: every change of the cast is a new
## machine session holding the same cells. That takes some frames and may be refused, so it is a
## stage of its own. First the drawing goes in as always, then the cast changes, and only when the
## new session stands is it one step of Undo. If either is refused, the other is taken back and
## nothing has changed.
##
## The session's owner forgets PAINT's history whenever the World is replaced, since it cannot
## know what was replaced. Here it is known: paused, the same authored record, no tick run. So the
## history is set aside and given back. Undo still checks every cell it takes back against the
## World, as it always does; were this ever wrong, it would refuse and not repair.
const Setup = preload("res://scripts/workbench_setup.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const ActorCopy = preload("res://scripts/workbench_actor_copy.gd")
const Kit = preload("res://scripts/workbench_cast_kit.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const CAST := ["actors","next_id","selected"]
const MOST := Kit.MAX_ACTORS
const PATIENCE := 20000             # ms one session may take to come up

signal finished(ok: bool)

var wb: Control
var active := false
var stepping := false               # the next edit is this one's own
var _heard := {}


func _init(bench: Control) -> void:
	wb = bench
	var editor: Control = bench.paint_editor
	editor.crew = self
	editor.cells_operation_finished.connect(func(token: int, receipt: Dictionary) -> void: _heard[token] = receipt)


func busy() -> bool: return active and not stepping


# ---- which machines, and why not -------------------------------------------------------------

## Who stands where, for telling one cast from another. An aircraft's owner fills in and keeps up
## its flight state by itself, so that says nothing about whether it is the same one.
static func still(rows: Array) -> Array:
	return rows.map(func(a: Dictionary) -> Dictionary:
		if not a.has("pixelflyers") and not a.has("pixelflyers_motion"): return a
		var out := a.duplicate()
		for key: String in ["pixelflyers","pixelflyers_motion"]: out.erase(key)
		return out)


## Why an actor cannot be taken as it was authored. "" when it can.
static func lived(actor: Dictionary) -> String:
	return "It has flown, and what it has now is not how it was made. Restore the start first." if float(actor.get("pixelflyers",{}).get("elapsed",0.0)) > 0.0 else ""


## "" for a model that can be part of a piece. Aircraft, boats and riders can: each is a row of the
## same cast, judged by the same rules. What they carry while they run is never part of one.
static func refusal(model: String) -> String:
	if not Catalog.has_model(model): return "This build has no “%s”." % model
	return ""


static func title_of(model: String) -> String: return str(Catalog.entry(model).get("name",model))


## What else on the map names a machine: the reason it cannot simply go.
static func bound(setup: Dictionary, id: int) -> String:
	if int(setup.get("start_pilot",0)) == id: return "The map starts with it as its pilot."
	for event: Dictionary in setup.get(Setup.ROUTE_EVENTS,[]):
		if int(event.get("actor",0)) == id or (event.get("target") is int and int(event.target) == id) or (event.get("target") is float and int(event.target) == id): return "The course step “%s” names it." % event.label
	if _names(setup.get("deckwalker",{}),id): return "Deckwalker is built around it."
	for other: Dictionary in setup.get("actors",[]): if int(other.get("control",{}).get("ambient",{}).get("relations",{}).get("peer_id",-1)) == id: return "#%d looks to it." % other.id
	return ""


static func _names(value: Variant, id: int) -> bool:
	if value is Dictionary: return value.keys().any(func(k: Variant) -> bool: return (str(k) in ["actor","id","actor_id"] and (value[k] is int or value[k] is float) and int(value[k]) == id) or _names(value[k],id))
	return value is Array and value.any(func(v: Variant) -> bool: return _names(v,id))


# ---- as part of a piece ----------------------------------------------------------------------

## Machines of a map as a piece keeps them: numbered from one, measured from the piece's corner.
## {"crew"} or {"error"}.
static func taken(setup: Dictionary, ids: Array, area: Rect2i) -> Dictionary:
	if ids.size() > MOST: return {"error":"A piece carries up to %d machines." % MOST}
	var out := []
	for id: int in ids:
		for actor: Dictionary in setup.actors:
			if int(actor.id) != id: continue
			var why := refusal(actor.model)
			if why.is_empty(): why = lived(actor)
			if not why.is_empty(): return {"error":"%s #%d: %s" % [title_of(actor.model),id,why]}
			var copy: Dictionary = actor.duplicate(true)
			copy.erase("pixelflyers_motion")
			copy.id = out.size()+1
			copy.spawn = [float(actor.spawn[0])-area.position.x,float(actor.spawn[1])-area.position.y]
			var links: Dictionary = copy.get("control",{}).get("ambient",{}).get("relations",{})
			if int(links.get("peer_id",-1)) != -1:
				if int(links.peer_id) not in ids: return {"error":"#%d looks to #%d, which is not in this piece. Take both, or clear that in Behaviour." % [id,int(links.peer_id)]}
				links.peer_id = ids.find(int(links.peer_id))+1
			Setup.canonical_actor_numbers(copy)
			out.append(copy)
	return {"crew":out}


## "" for a sound list, as the cast's own rules judge it.
static func problem(crew: Variant, size: Vector2i) -> String:
	if not crew is Array or crew.is_empty(): return "An empty list of machines."
	var room := Vector2i(maxi(512,ceili(size.x/64.0)*64),maxi(512,ceili(size.y/64.0)*64))
	var why := Kit.valid({"version":1,"extent":[room.x,room.y],"actors":crew})
	if not why.is_empty(): return "Machines · "+why
	for actor: Dictionary in crew:
		if not Rect2(Vector2.ZERO,size).has_point(Setup.point(actor.spawn)): return "A machine stands outside the piece."
		why = refusal(actor.model)
		if not why.is_empty(): return why
	return ""


## Turned with the piece. Cells are mapped by their middles and machines by where they are.
static func turned(crew: Array, size: Vector2i, turns: int) -> Array:
	var out := crew.duplicate(true)
	for actor: Dictionary in out:
		var p := Setup.point(actor.spawn)
		var box := Vector2(size)
		for i: int in turns:
			p = Vector2(box.y-p.y,p.x)
			box = Vector2(box.y,box.x)
		actor.spawn = [p.x,p.y]
		if turns > 0: actor.spawn_rotation_degrees = wrapf(float(actor.get("spawn_rotation_degrees",0.0))+90.0*turns,-180.0,180.0)
		if is_zero_approx(float(actor.get("spawn_rotation_degrees",0.0))): actor.erase("spawn_rotation_degrees")
	return out


static func boxes(actor: Dictionary, by := Vector2.ZERO) -> Array[Dictionary]:
	var at := actor.duplicate(true)
	at.spawn = [float(actor.spawn[0])+by.x,float(actor.spawn[1])+by.y]
	return ActorCopy._authored_masks(at,Catalog.definition(actor.model))


static func bounds(actor: Dictionary, by := Vector2.ZERO) -> Rect2:
	var out := Rect2()
	for box: Dictionary in boxes(actor,by): out = box.bounds if not out.has_area() else out.merge(box.bounds)
	return out


## The cells a machine fills, by the middles of them.
static func cells(actor: Dictionary, by := Vector2.ZERO) -> Array:
	var seen := {}
	for box: Dictionary in boxes(actor,by):
		var area: Rect2 = box.bounds
		for y: int in range(floori(area.position.y),ceili(area.end.y)): for x: int in range(floori(area.position.x),ceili(area.end.x)):
			var d: Vector2 = Vector2(x+0.5,y+0.5)-box.center
			if absf(d.dot(box.x)) < box.half.x-0.3 and absf(d.dot(box.y)) < box.half.y-0.3: seen[Vector2i(x,y)] = true
	return seen.keys()


# ---- what the cast would be ------------------------------------------------------------------

## The cast with some of it gone, and these put in. `keep`: local number -> the map's own, for
## those that stay who they are. {"cast","anew","names"} or {"error"}; the map is not touched.
func planned(gone: Array, arriving: Array, corner: Vector2i, keep := {}, from := {}) -> Dictionary:
	# `from`: a cast that is already planned, when several changes are to be one.
	var now: Dictionary = wb.applied if from.is_empty() else wb.applied.merged(from,true)
	var next := {"actors":[],"next_id":int(now.next_id),"selected":int(now.selected)}
	var names := {}
	for actor: Dictionary in arriving:
		if keep.has(int(actor.id)): names[int(actor.id)] = int(keep[int(actor.id)])
		else:
			names[int(actor.id)] = next.next_id
			next.next_id += 1
	var placed := {}
	for actor: Dictionary in arriving:
		var copy: Dictionary = actor.duplicate(true)
		copy.id = names[int(actor.id)]
		copy.spawn = [float(actor.spawn[0])+corner.x,float(actor.spawn[1])+corner.y]
		var links: Dictionary = copy.get("control",{}).get("ambient",{}).get("relations",{})
		if int(links.get("peer_id",-1)) != -1: links.peer_id = names[int(links.peer_id)]
		placed[copy.id] = copy
	# Who stays keeps the place in the roster, since the roster is what others go by.
	for actor: Dictionary in now.actors:
		if placed.has(int(actor.id)):
			next.actors.append(placed[int(actor.id)])
			placed.erase(int(actor.id))
			continue
		if int(actor.id) in gone:
			var why := bound(now,int(actor.id))
			if not why.is_empty(): return {"error":"%s #%d stays: %s" % [title_of(actor.model),actor.id,why]}
			continue
		next.actors.append(actor)
	next.actors.append_array(placed.values())
	if not next.actors.any(func(a: Dictionary) -> bool: return int(a.id) == next.selected): next.selected = int(names.values()[0]) if not names.is_empty() else int(next.actors[0].id) if not next.actors.is_empty() else 0
	var whole: Dictionary = now.duplicate()
	whole.merge(next,true)
	var why := Setup.validate(whole,false)
	if not why.is_empty(): return {"error":why}
	return {"cast":next,"anew":names.values(),"names":names}


## Which of the machines that stood there the new ones are: by model and turn. {local: the map's own}
func same(ids: Array, arriving: Array) -> Dictionary:
	var out := {}
	var left := ids.duplicate()
	for actor: Dictionary in arriving:
		for id: int in left:
			if wb.actor(wb.applied,id).get("model","") != actor.model: continue
			out[int(actor.id)] = id
			left.erase(id)
			break
	return out


## Why no machine can come or go now. "" when one can.
func obstacle() -> String:
	if not wb.host.paused: return "Pause the World first."
	if active or wb.busy(): return "Wait for the edit that is under way."
	if wb.host.has_method("workbench_mechanical_active") and wb.host.workbench_mechanical_active(): return "End Breakable first. It holds the World this would rebuild."
	if not wb.pixel_flight.pending.is_empty(): return "Wait for the aircraft edit that is under way."
	# Water in a hull is in no cell of the World, and a new session would lose it.
	var session: Node = wb.host.physical_actor_session
	if session != null: for rig: Variant in session._rigs: if rig != null and rig.has_method("pixelboat_owns_water") and rig.pixelboat_owns_water(): return "A boat has water in its hull, which a new machine session would lose. Bilge it, or restore the start."
	return ""


## One that has moved in play is not where the map says it starts.
func strayed(ids: Array) -> String:
	for actor: Dictionary in wb.applied.actors:
		if int(actor.id) not in ids: continue
		var state: Dictionary = wb.body_state(int(actor.id))
		if not state.is_empty() and Vector2(state.position).distance_to(Setup.point(actor.spawn)) > 1.5: return "%s #%d has moved since play began. Restore the start first." % [title_of(actor.model),actor.id]
	return ""


# ---- changing it -----------------------------------------------------------------------------

func _settled(after: Callable) -> bool:
	var limit := Time.get_ticks_msec()+PATIENCE
	while Time.get_ticks_msec() < limit:
		if after.call(): return true
		await wb.get_tree().process_frame
	return false


# A new session with this cast. "" when it stands, else why not, and then the old one does.
func _change(cast: Dictionary, anew: Array) -> String:
	var editor: Control = wb.paint_editor
	var held: Dictionary = editor.history_out()
	var next: Dictionary = wb.applied.duplicate()
	next.merge(cast,true)
	stepping = true
	wb.apply_anew = anew
	var before: int = wb._pending_request_serial
	var ok: bool = wb.apply(next,true,0,false,false,{},{},false)
	# With aircraft on the map the change waits until their flight has been noted, and is made then.
	var flew: bool = ok and not wb.pixel_flight.pending.is_empty()
	if flew:
		await _settled(func() -> bool: return wb.pixel_flight.pending.is_empty() and not wb.pixel_flight.applying)
		ok = wb._pending_request_serial != before or still(wb.applied.actors) == still(cast.actors)
	wb.apply_anew = []
	stepping = false
	if not ok:
		editor.history_back(held)
		return str(wb.message).trim_prefix("Refused · ")
	var serial: int = wb._pending_request_serial
	var came: bool = await _settled(func() -> bool: return wb._pending_request_serial != serial and wb.host.pending_microscenario_apply.is_empty())
	var stands: bool = came and still(wb.applied.actors) == still(cast.actors) and int(wb.applied.next_id) == int(cast.next_id)
	var why := "" if stands else str(wb.message).trim_prefix("Refused · ") if came else "The machines did not come up in time."
	# The worker lets go of the replacement a little after it is shown.
	await _settled(func() -> bool:
		var state: Dictionary = wb.host.simulation_worker.paint_state()
		return not bool(state.get("transition_busy",false)) and not bool(state.get("busy",false)) and bool(state.get("paused",false)))
	if not editor.history_back(held) and why.is_empty() and not (held.undo.is_empty() and held.redo.is_empty()): wb.message = "The machines are in. What was drawn before can no longer be undone, since the World ran."
	return why


# One edit of the editor's own, waited for. "" when it is done.
func _drawn(go: Callable, token: int) -> String:
	var editor: Control = wb.paint_editor
	_heard.erase(token)
	stepping = true
	var ok: bool = go.call()
	stepping = false
	if not ok and not _heard.has(token): return str(editor._message)
	await _settled(func() -> bool: return _heard.has(token))
	var receipt: Dictionary = _heard.get(token,{"status":"refused","reason":"The drawing was not answered."})
	_heard.erase(token)
	return "" if receipt.get("status") == "completed" and receipt.get("recorded",true) else str(receipt.get("reason","The map refused it."))


# The cast with only those who are the same before and after. Nobody may draw under a body, so who
# leaves or moves is out of the way while the drawing changes. {} when nobody has to be, or when
# the map cannot do without them for a moment; then it is tried as it stands.
func _between(now: Dictionary, after: Dictionary) -> Dictionary:
	var then := still(after.actors)
	var stay: Array = now.actors.filter(func(a: Dictionary) -> bool: return still([a])[0] in then)
	if stay.size() == now.actors.size(): return {}
	var out := {"actors":stay.duplicate(true),"next_id":maxi(now.next_id,after.next_id),"selected":0 if stay.is_empty() else int(stay[0].id)}
	var whole: Dictionary = wb.applied.duplicate()
	whole.merge(out,true)
	return out if Setup.validate(whole,false).is_empty() else {}


static func _news(now: Dictionary, after: Dictionary) -> Array:
	var then := still(now.actors)
	return after.actors.filter(func(a: Dictionary) -> bool: return still([a])[0] not in then).map(func(a: Dictionary) -> int: return int(a.id))


## The drawing, then the machines: one step, or nothing. `token` is answered like any other edit.
func commit(parts: RefCounted, drawn: PackedInt32Array, expected: PackedInt32Array, label: String, plan: Dictionary, token: int) -> bool:
	var why := obstacle()
	if not why.is_empty():
		wb.paint_editor._say(why)
		return false
	_run(parts,drawn,expected,label,plan,token)
	return true


func _run(parts: RefCounted, drawn: PackedInt32Array, expected: PackedInt32Array, label: String, plan: Dictionary, token: int) -> void:
	var editor: Control = wb.paint_editor
	active = true
	var was := {}
	for key: String in CAST: was[key] = wb.applied[key].duplicate(true) if wb.applied[key] is Array else wb.applied[key]
	var mine := (1 << 40)+int(Time.get_ticks_usec())
	var out := _between(was,plan.cast) if not expected.is_empty() else {}
	var why := await _change(out,[]) if not out.is_empty() else ""
	# The machine session is another one now. The map that was looked at is the same.
	if why.is_empty() and not out.is_empty() and not parts.fence.is_empty(): parts.fence = parts.check.call()
	if why.is_empty():
		why = await _drawn(func() -> bool: return editor.commit_assembly(parts,drawn,expected,label,mine),mine)
		if not why.is_empty() and not out.is_empty():
			var again := await _change(was,_news(out,was))
			if not again.is_empty(): why += " The machines could not be put back: "+again
	if why.is_empty():
		editor._say("Setting up the machines…")
		why = await _change(plan.cast,plan.anew if out.is_empty() else _news(out,plan.cast))
		if why.is_empty():
			if not editor._undo_stack.is_empty() and editor._undo_stack.back().get("parts") == parts:
				editor._undo_stack.back().crew = {"before":was,"after":plan.cast.duplicate(true)}
		else:
			var back := await _reversed("undo")
			if back.is_empty():
				editor._redo_stack.pop_back()
				if not out.is_empty(): back = await _change(was,_news(out,was))
				if not back.is_empty(): why += " The machines could not be put back: "+back
			else: why += " What was drawn could not be taken back: "+back
	active = false
	editor._say(label+" placed." if why.is_empty() else why)
	editor.cells_operation_finished.emit(token,{"status":"completed" if why.is_empty() else "refused","applied":expected.size(),"reason":why,"recorded":why.is_empty()})
	finished.emit(why.is_empty())


# The editor's own half of a step back or forth.
func _reversed(action: String) -> String:
	var editor: Control = wb.paint_editor
	var said := [{}]
	var hear := func(receipt: Dictionary) -> void: if not receipt.remaining_group: said[0] = receipt
	editor.history_action_finished.connect(hear)
	stepping = true
	var ok: bool = editor._start_reverse(action)
	stepping = false
	if ok or not said[0].is_empty(): await _settled(func() -> bool: return not said[0].is_empty())
	editor.history_action_finished.disconnect(hear)
	return "" if said[0].get("status","") == "completed" else str(said[0].get("reason",editor._message))


## Undo and Redo of such a step. Back: the machines first, then the drawing they stood on.
func reverse(action: String, record: Dictionary) -> bool:
	var why := obstacle()
	if why.is_empty() and action == "undo": why = strayed(_news(record.crew.before,record.crew.after))
	if not why.is_empty():
		wb.paint_editor._say(why)
		return false
	_go_back(action,record)
	return true


func _go_back(action: String, record: Dictionary) -> void:
	var editor: Control = wb.paint_editor
	active = true
	var crew: Dictionary = record.crew
	var from: Dictionary = crew.after if action == "undo" else crew.before
	var to: Dictionary = crew.before if action == "undo" else crew.after
	var other := "redo" if action == "undo" else "undo"
	# Out of the way, then the drawing, then who belongs there.
	var out := _between(from,to)
	var why := await _change(out,[]) if not out.is_empty() else ""
	if why.is_empty():
		why = await _reversed(action)
		if why.is_empty() and (out.is_empty() or still(out.actors) != still(to.actors) or out.next_id != to.next_id or out.selected != to.selected):
			why = await _change(to,_news(from if out.is_empty() else out,to))
			if not why.is_empty():
				var again := await _reversed(other)
				if not again.is_empty(): why += " What was drawn could not be taken back: "+again
		if not why.is_empty() and not out.is_empty():
			var back := await _change(from,_news(out,from))
			if not back.is_empty(): why += " The machines could not be put back: "+back
	active = false
	editor._say("%s %s." % [action.capitalize(),record.label] if why.is_empty() else why)
	editor._notify_history({"history_action":action,"history_record":record,"label":action.capitalize()+" "+str(record.label)},{"status":"completed" if why.is_empty() else "refused","reason":why,"recorded":true},false)
	finished.emit(why.is_empty())
