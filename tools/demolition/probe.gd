extends "res://tests/test_workbench_session_lifetime.gd"

# One scene, the real Workbench, the shared Structures space and key presses.
# JOB (json): doc edits, actors, drive steps, segments. OUT: folder for receipts and pictures.
# Nothing here moves a body, writes a cell or answers for the physics.
var job: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("JOB")))
var out := OS.get_environment("OUT")
var ctl: Node
var rows: Array = []
var notes: Array = []
var _last_tick := -1
var _held := {}
var _name_of := {}

func note(kind: String, data: Variant = "") -> void:
	notes.append({"tick":physical_tick(),"kind":kind,"data":data})
	print("PROBE ",kind," t",physical_tick()," ",str(data).left(700))

func build() -> Dictionary:
	if job.has("scene"): return load(str(job.scene)).build(ui.applied.liquid_policy,job.get("options",{}))
	var size: Array = job.get("extent",[768,512])
	var doc: Dictionary = Setup.fresh(PackedInt32Array(ui.applied.liquid_policy),Vector2i(size[0],size[1]))
	for e: Array in job.get("edits",[]): doc.edits.append(e.map(func(v: Variant) -> int: return int(v)))
	for a: Array in job.actors:
		# A third number stands the machine on that row, whatever its size.
		var box: Rect2 = Setup.ActorCatalog.bounds(str(a[0]))
		var actor: Dictionary = Setup.instance(str(a[0]),int(a[1]),Vector2(a[2],float(a[3])-(box.end.y+1 if job.get("stand",false) else 0.0)))
		preload("res://scripts/workbench_exemplar_maps.gd").hand_over(actor)
		if job.get("hot",false) and preload("res://scripts/workbench_power_tune.gd").offers(str(a[0])): actor.options["tune"] = "hot"
		doc.actors.append(actor)
	Setup.stamp_looks(doc,job.has("play"))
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
			if w.get("dynamic_support",false): under = ctl.material._member_at(Vector2i((Vector2(w.point)-Vector2(w.normal)*0.75).floor()),ctl.material._poses()).x
			r.append([int(a.id),under,snappedf(w.normal_load,.1),snappedf(w.normal.x,.01),snappedf(w.normal.y,.01),snappedf(w.point.x,.1),snappedf(w.point.y,.1)])
	return r

# The loose body a hook or clamp holds, its anchor and the line's tension.
func holding() -> Array:
	var rig: Node = host.physical_actor_session._rigs[0]
	if not rig.has_method("held_body"): return []
	var body: RigidBody2D = rig.held_body()
	if not "anchor" in rig: return [ui.demolition._body_id(body)]
	if rig.get("_equipment") is Node and is_instance_valid(rig._equipment): return [-1 if body != null else 0]
	return [ui.demolition._body_id(body) if body != null else 0,rig.rope_attached,rig.gripped,snappedf(rig.anchor.x,.1),snappedf(rig.anchor.y,.1),snappedf(rig.tension,.1)]

func power() -> float:
	var rig: Node = host.physical_actor_session._rigs[0]
	return snappedf(float(rig.power_state().get("heat",0.0)),.01) if rig.has_method("power_state") else 0.0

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
		rows.append({"t":_last_tick,"n":native_tick(),"a":actors,"b":bodies(),"c":contacts() if not job.get("ledger",false) else [],"w":stations() if not job.get("ledger",false) else [],"h":holding(),"p":power(),"us":int(ctl.last_interval.get("public_turn_usec",0)),"ms":snappedf(host.frame_time_ms,.01),"keys":_held.keys(),"q":ctl.throttled_callbacks,"k":costs() if job.get("ledger",false) else {},"ok":ctl.completed_intervals,"wall":Time.get_ticks_usec()})
	if rows.size() > 0 and rows.size() % 1500 == 0: save()
	return false

func turns(n: int) -> bool:
	var from: int = ctl.completed_intervals
	return await until(func() -> bool: return ctl.completed_intervals >= from+n or not ctl.active() or host.paused,"turns")

func ticks_done() -> int: return ui.demolition.ticks()

# Time the pieces of one turn on the live site, between two turns. Read-only calls only.
func timed(label: String, call: Callable, times: int = 12) -> void:
	var all: Array = []
	for i: int in times:
		var from := Time.get_ticks_usec(); call.call(); all.append(Time.get_ticks_usec()-from)
	all.sort()
	note("cost",[label,all[times/2],all[-1]])

func profile() -> void:
	var m: RefCounted = ctl.material; var o: RefCounted = m._owner; var w: Object = m._world
	var shapes := 0
	for id: Variant in o._material_terrain: shapes += o._material_terrain[id].node.get_child_count()
	note("size",{"chunks":o._material_terrain.size(),"terrain_shapes":shapes,"bodies":o._material_bodies.size(),"awake":bodies().filter(func(b: Array) -> bool: return b[6] == 0).size(),"body_shapes":o._material_shape_count()})
	var native: Dictionary = w.object_shard_snapshot(false,true).get("lifetime_metrics",{})
	note("native",native)
	timed("sync snapshot",func() -> void: w.object_shard_sync_snapshot())
	timed("frame readback",func() -> void: o.material_snapshot(false))
	timed("terrain check",func() -> void: o._install_material_terrain(false))
	timed("discovery census",func() -> void: w.object_shard_prepare_next())
	timed("synchronize all",func() -> void: o.synchronize_population(true))
	timed("synchronize, no discovery",func() -> void: o.synchronize_population(false))
	timed("identity check",func() -> void: o._shared_actors.current(o))

func costs() -> Dictionary: return ctl.material._owner.segment_cost_status(true)

func _brief(r: Dictionary) -> Dictionary:
	var b := {}
	for k: String in ["accepted","reason","message","body_id","material","at","from","to","removed_cells","new_body_ids","native_edit_usec","cut_usec"]: if r.has(k): b[k] = r[k]
	return b

# Keys the probe did not send. Someone at the desk can reach a focused window.
var _stray: Array = []

func _on_window_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and not _held.has(OS.get_keycode_string(event.keycode)): _stray.append([physical_tick(),OS.get_keycode_string(event.keycode)])
	elif event is InputEventMouseButton and event.pressed: _stray.append([physical_tick(),"mouse %d" % event.button_index])

# TAKE_FOCUS=1 only when nobody else is using this desktop. Focus must arrive
# before a key is pressed, or the game rightly waits for a fresh press.
func take_focus() -> void:
	if OS.get_environment("TAKE_FOCUS") != "1" or DisplayServer.get_name() == "headless" or root.has_focus(): return
	root.always_on_top = true
	for i: int in 120:
		if root.has_focus(): return
		if i % 30 == 0: root.grab_focus()
		await process_frame

func hold(keys: Array) -> void:
	if not root.window_input.is_connected(_on_window_input): root.window_input.connect(_on_window_input)
	for k: String in _held.keys():
		if k not in keys: key(OS.find_keycode_from_string(k),false); _held.erase(k)
	for k: String in keys:
		# A window that loses focus drops every held key. Say so, then press again as a person would.
		if _held.has(k) and not Input.is_key_pressed(OS.find_keycode_from_string(k)):
			note("key dropped",{"key":k,"window_focus":root.has_focus(),"rearm":host._actor_input_rearm})
			key(OS.find_keycode_from_string(k),false); _held.erase(k)
		if not _held.has(k): _held[k] = true; key(OS.find_keycode_from_string(k),true)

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
	var old := host.get_instance_id()
	if not ui.restore_start(): note("restart refused",ui.message); return false
	if not await until(func() -> bool: return current_scene != null and is_instance_valid(current_scene) and current_scene.get_instance_id() != old and current_scene.get("shared_workbench") != null,"new main"): return false
	host = current_scene; ui = host.shared_workbench; ctl = null; _last_tick = -1
	if not await until(paused_publication,"restored"): return false
	if not await enable(): return false
	ctl.segment_count = int(job.get("segments",4))
	note("after",identity())
	return ui.toggle_pause()

func play(steps: Array) -> bool:
	for s: Dictionary in steps:
		await take_focus()
		if s.has("shot"): await capture(str(s.shot))
		if s.has("pilot"): note("pilot",[s.pilot,ui.pilot_instance(int(s.pilot)),ui.message])
		if s.has("split"):
			if not host.paused: ui.toggle_pause(); await until(func() -> bool: return host.paused and not ui.busy(),"pause")
			note("inspect",ctl.inspect(Vector2i(int(s.split[0]),int(s.split[1]))).get("body_id",0)); ctl.material.split_in_one = not s.get("old_split",false); var from := Time.get_ticks_usec(); var cut: Dictionary = ctl.action("split"); note("split usec",[Time.get_ticks_usec()-from,cut.get("committed_cells"),cut.get("new_body_ids"),cut.get("structural_after")]); note("split",cut.get("split_outcome",ctl.last_action)); ui.toggle_pause()
		if s.has("withdraw"):
			if not host.paused: ui.toggle_pause(); await until(func() -> bool: return host.paused and not ui.busy(),"pause")
			ctl.select_support(); var q: Array = s.withdraw; ui.paint_editor.set_selection(Rect2i(q[0],q[1],q[2],q[3])); note("withdraw",ctl.withdraw_support().get("reason","")); ui.toggle_pause()
		if s.has("erase"):
			for q: Array in s.erase: note("erase",[q,ui.paint(Vector2i(int(q[0]),int(q[1])),0),ui.message])
		# The player's torch, live, between two turns.
		if s.has("torch"):
			for q: Array in s.torch:
				if job.has("shift"): note("torch",{"at":q,"ok":ui.demolition.cut(Vector2i(int(q[0]),int(q[1]))),"said":ui.demolition._notice,"cut":ui.demolition.cuts.back() if not ui.demolition.cuts.is_empty() else {}})
				else: note("torch",_brief(ctl.cut(Vector2i(int(q[0]),int(q[1])))))
		if s.has("again"):
			hold([]); job["old_host"] = host.get_instance_id()
			if not await again(): return false
		# A live cut through the same guarded native edit as the brush, not recorded in the start.
		if s.has("cut"):
			for q: Array in s.cut:
				var at := Vector2i(int(q[0]),int(q[1])); var free: Dictionary = ctl.brush_admission(at,int(q[2]))
				note("cut",[q,free.get("accepted",false) and host.queue_brush_mutation(at.x,at.y,int(q[2]),0)])
		if s.has("restart"):
			hold([])
			note("before",identity())
			if not await restart(): return false
		if s.has("profile"): note("before",ctl.material._world.object_shard_snapshot(false,true).get("lifetime_metrics",{})); costs(); await turns(120); note("120 turns",costs()); profile()
		# Every local cell of every body, looked up at its authored origin, must be the material the start put there.
		if s.has("origins"):
			var sheet: Dictionary = ui.demolition.cells(ui.demolition.site,ui.demolition.job); var wide: int = sheet.extent.x
			for row: Dictionary in ctl.material.presentation_bodies():
				var shard: Dictionary = ctl.material._shard(row.id); var wrong := 0; var seen := 0
				for i: int in shard.materials.size():
					if int(shard.roles[i]) != 1 or not row.has("authored_origin"): continue
					var at: Vector2i = row.authored_origin+Vector2i(i%int(shard.width),i/int(shard.width)); seen += 1
					if sheet.cells[2*(at.y*wide+at.x)] != int(shard.materials[i]): wrong += 1
				note("origin",{"body":row.id,"origin":row.get("authored_origin","none"),"cells":seen,"wrong":wrong})
		if s.has("identity"): note("identity",identity())
		hold(s.get("keys",[]))
		# The first drive key starts the shift, exactly as it does for a player.
		if job.has("shift") and not _held.is_empty() and ui.demolition.phase == ui.demolition.Phase.READY and not await until(func() -> bool: return not host.paused,"first key"): return false
		# No pointer exists without a window, so a test states the aim the mouse would give.
		if s.has("aim"):
			var rig: Node = host.physical_actor_session._rigs[host.physical_actor_session.slot_for_instance(ui.pilot_id())]
			# "core" points where a player would put the mouse: on the core.
			var from: Vector2 = rig._equipment._gear.tether_mount_point() if rig.get("_equipment") is Node and is_instance_valid(rig._equipment) else rig.centre()
			rig._aim = (ui.demolition._position(2)-from).normalized() if s.aim is String else Vector2(s.aim[0],s.aim[1]).normalized()
			rig._observation = rig._observation.merged({"aim":rig._aim},true)
		# Burn every small loose piece in reach, one click each.
		if s.has("scrap"):
			for b: Array in bodies():
				if b[7] > 240: continue
				var shard: Dictionary = ctl.material._shard(b[0])
				var spot := Transform2D(shard.rotation,Vector2(shard.position_x,shard.position_y))*Vector2(shard.com_x,shard.com_y)
				note("scrap",{"body":b[0],"cells":b[7],"at":spot,"ok":ui.demolition.cut(Vector2i(spot.floor())),"said":ui.demolition._notice})
				await turns(3)
		# Stop on a column with the same three keys a player has.
		if s.has("park"):
			if job.has("shift") and ui.demolition.phase == ui.demolition.Phase.READY:
				hold(["D"])
				if not await until(func() -> bool: return not host.paused,"first key"): return false
			for i: int in int(s.get("ticks",700)):
				var state: Dictionary = ui.body_state(ui.pilot_id())
				var off: float = float(s.park)-state.position.x
				var speed: float = state.linear_velocity.x
				if absf(off) < 3.0 and absf(speed) < 1.5: break
				var want := signf(off)
				if absf(speed) > 6.0 and speed*off > 0.0 and absf(off) < absf(speed)*0.55: want = -want if absf(speed) > 14.0 else 0.0
				hold(["D"] if want > 0.0 else ["A"] if want < 0.0 else [])
				if job.has("shift") and absf(off) < 70.0 and not _held.is_empty(): hold(_held.keys()+["Shift"])
				if absf(off) < 26.0 and i%4 > 2: hold([])
				if not await turns(1) or host.paused: break
			hold([])
		# Drive like a person: throttle to a speed, lean to stay level, hop on cue. Keys only.
		if s.has("ride"):
			var hops: Array = s.get("hops",[]).duplicate()
			if job.has("shift") and ui.demolition.phase == ui.demolition.Phase.READY:
				hold([str(s.go)])
				if not await until(func() -> bool: return not host.paused,"first key"): return false
			var calm := 0
			for i: int in int(s.get("ticks",900)):
				var state: Dictionary = ui.body_state(ui.pilot_id())
				var way: float = float(s.get("way",1.0))
				if (state.position.x-float(s.ride))*way >= 0.0: break
				var tilt := wrapf(state.rotation,-PI,PI); var spin: float = state.angular_velocity
				var now: Array = [str(s.go)] if state.linear_velocity.x*way < float(s.speed) else []
				if bool(s.get("lean",true)):
					if tilt+spin*0.12 > 0.28: now.append("A")
					elif tilt+spin*0.12 < -0.34: now.append("D")
				if not hops.is_empty() and state.position.x*way >= float(hops[0])*way-float(s.get("early",0.0)): now.append("Space")
				if not hops.is_empty() and state.position.x*way >= float(hops[0])*way: hops.pop_front(); now.erase("Space")
				calm = calm+1 if absf(tilt) > 1.2 and state.linear_velocity.length() < 14.0 else 0
				if calm%60 > 24: now = ["C"]
				hold(now)
				if not await turns(1) or host.paused: break
			hold([])
			s["ticks"] = 1
		if s.has("to"):
			# Hold the keys until the pilot passes a column, or give up after this many turns.
			var start: float = ui.body_state(ui.pilot_id()).position.x
			var began: int = ctl.completed_intervals
			var still := Vector3(start,0.0,began)
			while ctl.active() and ctl.completed_intervals < began+int(s.get("ticks",600)):
				# Feather the throttle, as a careful driver would.
				if s.has("speed"): hold(s.get("keys",[]) if absf(ui.body_state(ui.pilot_id()).linear_velocity.x) < float(s.speed) else [])
				if not await turns(1) or host.paused: break
				var now: Vector2 = ui.body_state(ui.pilot_id()).position
				if Vector2(still.x,still.y).distance_to(now) > 2.0: still = Vector3(now.x,now.y,ctl.completed_intervals)
				elif ctl.completed_intervals-int(still.z) > 150:
					note("stuck",{"at":now,"wanted":s.to})
					if job.get("stop_when_stuck",true): return true
					break
				if (float(s.to)-start)*(float(s.to)-ui.body_state(ui.pilot_id()).position.x) <= 0.0: break
		elif not s.has("park") and not await turns(int(s.get("ticks",60))): return false
		if job.has("shift") and ui.demolition.phase == ui.demolition.Phase.DONE: note("done",ticks_done()); return true
		if s.has("aim") and host.physical_actor_session._rigs[0].get("_equipment") is Node:
			var gear: Node = host.physical_actor_session._rigs[0]._equipment
			note("line",{"gear":gear._gear != null,"tether":gear._gear._tether if gear._gear != null else {},"why":gear._gear._last_tether_reason if gear._gear != null else "","aim":host.physical_actor_session._rigs[0]._aim,"action":host.physical_actor_session._rigs[0]._action})
		# The game rightly ignores keys while another window is in front, so such a run proves nothing.
		if DisplayServer.get_name() != "headless" and not root.has_focus(): note("window not in front: driving input was ignored")
		note("step",{"ticks":s.get("ticks",60),"keys":s.get("keys",[]),"actor":ui.body_state(ui.pilot_id()).position if ui.pilot_id()>0 else 0,"held":ctl.fault,"frame":host._workbench_frame_error,"focus":root.has_focus(),"rearm":host._actor_input_rearm})
		if not ctl.active(): return false
	return true

func shift_ready() -> bool:
	if Engine.get_process_frames() % 240 == 0: print("PROBE opening ",[ui.demolition.phase,ui.demolition._tries,ui.busy(),host.paused,ui.message,host.workbench_mechanics.fault if host.workbench_mechanics != null else "-"])
	return ui.demolition.phase == ui.demolition.Phase.READY

# The whole shift through its own entry: job, ride, first key, clicks, fuse, debrief and Backspace.
func shift() -> bool:
	ui.demolition.site = ui.demolition.read()
	if job.has("spawn"): ui.demolition.site.spawn.pilot = job.spawn # A later part of the route, tested on its own.
	if not check(ui.demolition.start(str(job.shift[0]),str(job.shift[1]),false,bool(job.get("stock",false))),"shift / "+str(ui.message)): return false
	if not await until(shift_ready,"site ready"): return false
	ctl = host.workbench_mechanics
	note("ready",identity())
	if job.has("view"): ui.set_camera(0); ui._set_view(Vector2(job.view[0],job.view[1]),Vector2i(job.view[2],job.view[3]))
	var ok := await play(job.drive)
	hold([])
	note("report",ui.demolition.report)
	if DisplayServer.get_name() != "headless" and not ui.demolition.report.is_empty():
		for i in 30: await process_frame
		await capture("debrief")
	note("ended",{"phase":ui.demolition.phase,"said":ui.message,"paused":host.paused,"fault":ctl.fault if is_instance_valid(ctl) else "controller gone","live":is_instance_valid(ctl) and ctl.active(),"failed":host.simulation_worker.has_failed(),"stray":_stray})
	if ui.demolition != null: note("shift events",ui.demolition.events)
	return ok

func again() -> bool:
	note("before",identity())
	var asked := Time.get_ticks_msec()
	key(KEY_BACKSPACE,true); key(KEY_BACKSPACE,false)
	if not await until(func() -> bool: return current_scene != null and is_instance_valid(current_scene) and current_scene.get_instance_id() != job.old_host and current_scene.get("shared_workbench") != null,"new main"): return false
	host = current_scene; ui = host.shared_workbench; ctl = null; _last_tick = -1
	if not await until(func() -> bool: return ui.demolition.phase == ui.demolition.Phase.PLAYING,"playing again"): return false
	ctl = host.workbench_mechanics
	note("after",identity())
	note("restart_ms",Time.get_ticks_msec()-asked)
	return true

func exercise() -> bool:
	output = out
	current_scene = host # Restore start reloads the current scene, as it does for a player.
	node_added.connect(_focus_new_main)
	if job.has("shift"):
		var ok := await shift()
		save()
		return ok
	var sheet := {}
	if job.has("play"):
		var raw := FileAccess.get_file_as_bytes(str(job.play))
		var digest := HashingContext.new(); digest.start(HashingContext.HASH_SHA256); digest.update(raw)
		sheet = {"schema":1,"extent":Vector2i(job.extent[0],job.extent[1]),"cells":raw,"sha256":digest.finish().hex_encode()}
	if not check(ui.apply(build(),false,0,false,false,{},sheet,false),"install / "+str(ui.message)): return false
	if not await until(paused_publication,"installed"): return false
	if job.has("view"): ui.set_camera(0); ui._set_view(Vector2(job.view[0],job.view[1]),Vector2i(job.view[2],job.view[3]))
	elif job.get("follow",true): ui.set_camera(1)
	if not await enable(): return check(false,"shared space / "+str(ui.message))
	ctl.segment_count = int(job.get("segments",4))
	if not check(ui.toggle_pause(),"play"): return false
	var ok := await play(job.drive)
	hold([])
	save()
	return ok

func save() -> void:
	var f := FileAccess.open(out.path_join("run.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"rows":rows,"notes":notes,"fault":ctl.fault,"recoveries":ui.holds.recoveries,"strict":not ui.holds.automatic,"frame_error":host._workbench_frame_error,"last_interval":str(ctl.last_interval).left(3000)}))
	f.close()
