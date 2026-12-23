extends "res://tests/test_workbench_session_lifetime.gd"

# One scene, the real Workbench, the shared Structures space and key presses.
# JOB (json): doc edits, actors, drive steps, segments. OUT: folder for receipts and pictures.
# Nothing here moves a body, writes a cell or answers for the physics.
var job: Dictionary = JSON.parse_string(OS.get_environment("JOB"))
var out := OS.get_environment("OUT")
var ctl: Node
var rows: Array = []
var notes: Array = []
var _last_tick := -1
var _held := {}
var _name_of := {}

func note(kind: String, data: Variant = "") -> void:
	notes.append({"tick":physical_tick(),"kind":kind,"data":data})
	print("PROBE ",kind," t",physical_tick()," ",str(data).left(400))

func build() -> Dictionary:
	if job.has("scene"): return load(str(job.scene)).build(ui.applied.liquid_policy,job.get("options",{}))
	var size: Array = job.get("extent",[768,512])
	var doc: Dictionary = Setup.fresh(PackedInt32Array(ui.applied.liquid_policy),Vector2i(size[0],size[1]))
	for e: Array in job.edits: doc.edits.append(e.map(func(v: Variant) -> int: return int(v)))
	for a: Array in job.actors: doc.actors.append(Setup.instance(str(a[0]),int(a[1]),Vector2(a[2],a[3])))
	doc.brush = int(job.get("brush",doc.brush))
	doc.next_id = doc.actors.size()+1
	doc.selected = 1
	return doc

func bodies() -> Array:
	var r := []
	for s: Dictionary in ctl.material._frame.get("shards",[]):
		if not s.get("has_body",false): continue
		r.append([int(s.id),snappedf(s.position_x,.01),snappedf(s.position_y,.01),snappedf(s.rotation,.001),snappedf(s.vx,.1),snappedf(s.vy,.1),1 if s.sleeping else 0,int(s.get("structural",0))])
	return r

# Who is touching whom now, read from the solver's own contact list.
func contacts() -> Array:
	var owner: RefCounted = ctl.material._owner
	var session: Node = host.physical_actor_session
	var by_rid := {}
	for id: int in owner._logical_slots: by_rid[owner._body_rids[owner._logical_slots[id]]] = int(id)
	var r := []
	for a: Dictionary in ui.applied.actors:
		var slot: int = session.slot_for_instance(int(a.id))
		if slot < 0: continue
		var part := 0
		for body: RigidBody2D in session._rigs[slot].bodies():
			var d := PhysicsServer2D.body_get_direct_state(body.get_rid())
			for i: int in (d.get_contact_count() if d != null else 0):
				var other: RID = d.get_contact_collider(i)
				var n: Vector2 = d.get_contact_local_normal(i)
				r.append([int(a.id),part,by_rid.get(other,0),snappedf(n.x,.01),snappedf(n.y,.01),snappedf(d.get_contact_impulse(i).length(),.1),snappedf(d.get_contact_local_position(i).x,.1),snappedf(d.get_contact_local_position(i).y,.1)])
			part += 1
	return r

# Each track station: the body its ray rests on (0 = terrain), the load it carries and the same load pushed back.
func stations() -> Array:
	var r := []
	for a: Dictionary in ui.applied.actors:
		var slot: int = host.physical_actor_session.slot_for_instance(int(a.id))
		if slot < 0: continue
		for w: Dictionary in host.physical_actor_session._rigs[slot]._observation.get("pixeltanks",{}).get("wheels",[]):
			if not w.get("contact",false): continue
			var under := 0
			if w.get("dynamic_support",false): under = int(ctl.material.inspect(Vector2i((Vector2(w.point)-Vector2(w.normal)*0.75).floor())).get("body_id",-1))
			r.append([int(a.id),under,snappedf(w.normal_load,.1),snappedf(w.normal.x,.01),snappedf(w.normal.y,.01),snappedf(w.point.x,.1),snappedf(w.point.y,.1)])
	return r

func identity() -> Dictionary:
	var session: Node = host.physical_actor_session
	var rigs := []
	for a: Dictionary in ui.applied.actors:
		var slot: int = session.slot_for_instance(int(a.id))
		if slot >= 0: rigs.append([int(a.id),str(a.model),session._rigs[slot].bodies().map(func(b: RigidBody2D) -> int: return b.get_rid().get_id())])
	return {"generation":host.last_uploaded_world_generation,"epoch":session.epoch,"actor_tick":session.tick,"native":native_tick(),"rigs":rigs,"space":ctl.material._owner._space.get_id() if ctl != null and ctl.active() else 0,
		"bodies":bodies() if ctl != null and ctl.active() else [],"lease":ctl.lease_id if ctl != null else 0,"accepted":ctl.completed_intervals if ctl != null else 0,"skipped":ctl.throttled_callbacks if ctl != null else 0,
		"fault":ctl.fault if ctl != null else "","recoveries":ui.holds.recoveries,"automatic":ui.holds.automatic,"cells":cells_hash()}

func _focus_new_main(n: Node) -> void:
	if n.name == "Main" and n.get_script() != null and not n is FocusHost: n.set_script(FocusHost)

func cells_hash() -> int:
	var h := 0
	for q: Array in job.get("watch",[]):
		for y: int in range(q[1],q[1]+q[3],2):
			for x: int in range(q[0],q[0]+q[2],2): h = hash([h,ctl.material.inspect(Vector2i(x,y)).get("material",-1) if ctl != null and ctl.active() else -1])
	return h

# Runs before the nodes, so it reads the turn that finished in the last physics frame.
func _physics_process(delta: float) -> bool:
	if ctl != null and ctl.active() and physical_tick() != _last_tick:
		_last_tick = physical_tick()
		var actors := []
		for a: Dictionary in ui.applied.actors:
			var b: Dictionary = ui.body_state(int(a.id))
			actors.append([int(a.id),snappedf(b.position.x,.01),snappedf(b.position.y,.01),snappedf(b.rotation,.001),snappedf(b.linear_velocity.x,.1),snappedf(b.linear_velocity.y,.1)])
		rows.append({"t":_last_tick,"n":native_tick(),"a":actors,"b":bodies(),"c":contacts(),"w":stations(),"us":int(ctl.last_interval.get("public_turn_usec",0)),"ms":snappedf(host.frame_time_ms,.01),"keys":_held.keys(),"q":ctl.throttled_callbacks,"ok":ctl.completed_intervals})
	return false

func turns(n: int) -> bool:
	var from: int = ctl.completed_intervals
	return await until(func() -> bool: return ctl.completed_intervals >= from+n or not ctl.active() or host.paused,"turns")

func hold(keys: Array) -> void:
	for k: String in _held.keys():
		if k not in keys: key(OS.find_keycode_from_string(k),false); _held.erase(k)
	for k: String in keys:
		if not _held.has(k): key(OS.find_keycode_from_string(k),true); _held[k] = true

func enable() -> bool:
	host.open_workbench_mechanics()
	ctl = host.workbench_mechanics
	ctl._panel.hide()
	ctl._mixed.button_pressed = true
	var r: Dictionary = ctl.enable()
	if r.get("pending",false) and not await until(func() -> bool: return not ctl._enable_pending,"first tick"): return false
	note("enable",{"ok":ctl.active(),"message":ui.message,"bodies":bodies().size() if ctl.active() else -1,"fault":ctl.fault})
	return ctl.active()

# The player's own Restore start, then the same Enable and Play again. The old World and actors are gone.
func restart() -> bool:
	if not host.paused: ui.toggle_pause(); await until(func() -> bool: return host.paused and not ui.busy(),"pause")
	var old_host: Object = host
	if not ui.restore_start(): note("restart refused",ui.message); return false
	if not await until(func() -> bool: return current_scene != null and is_instance_valid(current_scene) and current_scene != old_host and current_scene.get("shared_workbench") != null,"new main"): return false
	host = current_scene; ui = host.shared_workbench; ctl = null; _last_tick = -1
	if not await until(paused_publication,"restored"): return false
	if not await enable(): return false
	ctl.segment_count = int(job.get("segments",4))
	note("after",identity())
	return ui.toggle_pause()

func play(steps: Array) -> bool:
	for s: Dictionary in steps:
		if s.has("shot"): await capture(str(s.shot))
		if s.has("pilot"): note("pilot",[s.pilot,ui.pilot_instance(int(s.pilot)),ui.message])
		if s.has("split"):
			if not host.paused: ui.toggle_pause(); await until(func() -> bool: return host.paused and not ui.busy(),"pause")
			note("inspect",ctl.inspect(Vector2i(int(s.split[0]),int(s.split[1]))).get("shard",{}).get("id",0)); note("split",ctl.action("split").get("split_outcome",ctl.last_action)); ui.toggle_pause()
		if s.has("withdraw"):
			if not host.paused: ui.toggle_pause(); await until(func() -> bool: return host.paused and not ui.busy(),"pause")
			ctl.select_support(); var q: Array = s.withdraw; ui.paint_editor.set_selection(Rect2i(q[0],q[1],q[2],q[3])); note("withdraw",ctl.withdraw_support().get("reason","")); ui.toggle_pause()
		if s.has("erase"):
			for q: Array in s.erase: note("erase",[q,ui.paint(Vector2i(int(q[0]),int(q[1])),0),ui.message])
		# A live cut through the same guarded native edit as the brush, not recorded in the start.
		if s.has("cut"):
			for q: Array in s.cut:
				var at := Vector2i(int(q[0]),int(q[1])); var free: Dictionary = ctl.brush_admission(at,int(q[2]))
				note("cut",[q,free.get("accepted",false) and host.queue_brush_mutation(at.x,at.y,int(q[2]),0)])
		if s.has("restart"):
			hold([])
			note("before",identity())
			if not await restart(): return false
		if s.has("identity"): note("identity",identity())
		hold(s.get("keys",[]))
		if not await turns(int(s.get("ticks",60))): return false
		note("step",{"ticks":s.get("ticks",60),"keys":s.get("keys",[]),"actor":ui.body_state(ui.pilot_id()).position if ui.pilot_id()>0 else 0,"held":ctl.fault,"frame":host._workbench_frame_error})
		if not ctl.active(): return false
	return true

func exercise() -> bool:
	output = out
	current_scene = host # Restore start reloads the current scene, as it does for a player.
	node_added.connect(_focus_new_main)
	if not check(ui.apply(build()),"install / "+str(ui.message)): return false
	if not await until(paused_publication,"installed"): return false
	if job.has("view"): ui.set_camera(0); ui._set_view(Vector2(job.view[0],job.view[1]),Vector2i(job.view[2],job.view[3]))
	elif job.get("follow",true): ui.set_camera(1)
	if not await enable(): return check(false,"shared space / "+str(ui.message))
	ctl.segment_count = int(job.get("segments",4))
	if not check(ui.toggle_pause(),"play"): return false
	var ok := await play(job.drive)
	hold([])
	var f := FileAccess.open(out.path_join("run.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"rows":rows,"notes":notes,"fault":ctl.fault,"recoveries":ui.holds.recoveries,"strict":not ui.holds.automatic,"frame_error":host._workbench_frame_error,"last_interval":str(ctl.last_interval).left(3000)}))
	f.close()
	return ok
