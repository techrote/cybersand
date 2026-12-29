extends "res://tests/probe_object_shard_p1_receiver.gd"

# P1 rubble coupling qualification (2026-12-18). One process per arm.
# Fixtures: bare receiver (no rubble, cargo parked), rubble-only (rubble on
# the receiver, cargo parked), loaded (cargo on rubble on receiver), direct
# (cargo directly on receiver). Witnesses are taken by an evidence-only
# session observer after every solver step and every accepted native
# segment: Rapier shape geometry of cargo and receiver, native occupancy of
# the rubble cells between them, and actual Rapier contacts (direct bypass).
# Exit 0 = recorded, not adjudicated.

var witness: Array = []
var witness_on: bool = false
var chip_source_id: int = -1
# Isolated Workbench operator controls. They cannot write a pose or claim.
var demo_layer: CanvasLayer
var demo_label: Label
var demo_next: Button
var demo_select: Button
var demo_pause: Button
var demo_step_btn: Button
var demo_step_once:=false
var demo_stop: Button
var demo_ready := false
var demo_paused := false
var demo_quit := false
var demo_finished := false
var demo_need_select := false

func _demo_present() -> void:
	workshop._present()
	if demo_layer!=null:
		workshop._detail.text=workshop._detail.text.get_slice("Click a body in the world",0).strip_edges()

# Layout and inspection can republish the ordinary shortcut hint after
# presentation. Keep the trial's own controls authoritative on redraw.
func _trial_inspector() -> void:
	if is_instance_valid(workshop) and is_instance_valid(workshop._detail):
		var panel: Label = workshop._detail
		if panel.text.contains("Click a body in the world"):
			panel.text = panel.text.get_slice("Click a body in the world", 0).strip_edges()

func _demo_mount() -> void:
	if not process_frame.is_connected(_trial_inspector):
		process_frame.connect(_trial_inspector)
	demo_layer=CanvasLayer.new()
	demo_layer.layer=99
	root.add_child(demo_layer)
	var panel:=PanelContainer.new()
	demo_layer.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	panel.offset_left=12
	panel.offset_right=-12
	panel.offset_top=142
	panel.offset_bottom=226
	# Keep trial controls separate from ordinary authoring and clear of the viewport.
	var column: VBoxContainer=workshop._control_column
	for child in column.get_children():
		child.visible=child.get_index()<2
	column.get_child(0).text="CYBERSAND / TILT AND RECENTER"
	column.get_child(1).text="Guided trial   /   8 segments   /   Coupling on   /   Temporary cargo hold   /   Straight pull tested separately"
	workshop._detail_scroll.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var stack:=VBoxContainer.new()
	panel.add_child(stack)
	demo_label=Label.new()
	demo_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(demo_label)
	var buttons:=HBoxContainer.new()
	stack.add_child(buttons)
	demo_select=Button.new()
	demo_select.text="Select receiver"
	buttons.add_child(demo_select)
	demo_select.pressed.connect(func():
		workshop._selected=receiver_id
		_demo_present()
		if DisplayServer.get_name()!="headless":
			workshop._set_renaissance_view(4)
			workshop._view_focus_world=Vector2(256,188)
			workshop._layout()
		demo_next.disabled=false
	)
	demo_next=Button.new()
	buttons.add_child(demo_next)
	demo_next.pressed.connect(func(): demo_ready=true)
	demo_pause=Button.new()
	demo_pause.text="Pause"
	buttons.add_child(demo_pause)
	demo_pause.pressed.connect(func():
		demo_paused=not demo_paused
		demo_pause.text="Resume" if demo_paused else "Pause"
	)
	demo_step_btn=Button.new()
	demo_step_btn.text="Advance one native interval"
	buttons.add_child(demo_step_btn)
	demo_step_btn.pressed.connect(func():
		if demo_paused and not demo_finished: demo_step_once=true
	)
	demo_stop=Button.new()
	demo_stop.text="Close isolated trial"
	buttons.add_child(demo_stop)
	demo_stop.pressed.connect(func():
		demo_quit=true
		if demo_finished:
			workshop._retire_world()
			quit()
	)
	root.title="CyberSand Workbench | Tilt and recenter | P1 trial"
	# Ordinary fixture has exclusive command ownership. Freeze the underlying
	# input handlers while leaving its actual renderer and native APIs intact.
	workshop.set_process_input(false)
	workshop.set_process_unhandled_input(false)
	workshop.set_process_unhandled_key_input(false)
	var buttons_under: Array[Node]=workshop.find_children("*","BaseButton",true,false)
	for item in buttons_under:
		if item is BaseButton:
			item.disabled=true


func _demo_sync_render_nodes() -> bool:
	for id in workshop._owner._material_bodies:
		var n: RigidBody2D=workshop._owner._material_bodies[id].node
		var rid: RID=n.get_rid()
		var t: Transform2D=PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var v: Vector2=PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var om: float=PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		if n.global_transform!=t:
			n.global_transform=t
			n.force_update_transform()
		if PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)!=t or PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)!=v or PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)!=om:
			return false
	return true

func _demo_backend_signature() -> Array:
	var out: Array=[]
	for id in workshop._owner._material_bodies:
		var n: RigidBody2D=workshop._owner._material_bodies[id].node
		var r: RID=n.get_rid()
		out.append([id,r,PhysicsServer2D.body_get_state(r,PhysicsServer2D.BODY_STATE_TRANSFORM),
			PhysicsServer2D.body_get_state(r,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
			PhysicsServer2D.body_get_state(r,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
			PhysicsServer2D.body_get_state(r,PhysicsServer2D.BODY_STATE_SLEEPING),
			PhysicsServer2D.body_get_space(r),PhysicsServer2D.body_get_shape_count(r),
			PhysicsServer2D.body_get_mode(r),PhysicsServer2D.body_get_collision_layer(r),PhysicsServer2D.body_get_collision_mask(r),
			PhysicsServer2D.body_get_param(r,PhysicsServer2D.BODY_PARAM_MASS),PhysicsServer2D.body_get_param(r,PhysicsServer2D.BODY_PARAM_INERTIA),
			PhysicsServer2D.body_get_param(r,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)])
	return out

func _demo_gate(title: String, detail: String, require_selection: bool) -> bool:
	demo_ready=false
	demo_paused=false
	demo_pause.text="Pause"
	demo_pause.disabled=true
	demo_step_btn.disabled=true
	demo_need_select=require_selection
	demo_select.disabled=not require_selection
	demo_next.text=title
	demo_next.disabled=require_selection
	demo_label.text=detail
	if not require_selection and DisplayServer.get_name()!="headless":
		workshop._set_renaissance_view(2)
		workshop._view_focus_world=Vector2(256,194)
		workshop._layout()
	_demo_present()
	var same_accepted_backend: Array=_demo_backend_signature()
	if not _demo_sync_render_nodes():
		evidence["operator_render_fault"]="same-pose visual mirror changed verified backend"
		return false
	if bool(config.get("operator_validation",false)) and DisplayServer.get_name()=="headless":
		await process_frame
		if require_selection: demo_select.pressed.emit()
		demo_next.pressed.emit()
	while not demo_ready and not demo_quit:
		await process_frame
	if _demo_backend_signature()!=same_accepted_backend:
		evidence["operator_render_fault"]="backend drift while paused"
		return false
	demo_select.disabled=true
	demo_next.disabled=true
	demo_pause.disabled=false
	demo_step_btn.disabled=false
	if not evidence.has("operator_actions"): evidence["operator_actions"]=[]
	evidence["operator_actions"].append({"action":title,"accepted_at_solver":workshop._owner._manual_step_count,
		"selection":workshop._selected,"clicked":demo_ready})
	return demo_ready and not demo_quit and (not require_selection or workshop._selected==receiver_id)

func _finish(verdict: String) -> void:
	if not bool(config.get("operator_mode",false)):
		super._finish(verdict)
		return
	evidence["classification"]=verdict
	evidence["events"]=workshop._diagnostic_events.duplicate(true)
	evidence["motion_trace"]=workshop._owner.motion_trace()
	evidence["last"]=_sample() if target_id!=-1 else {}
	var output: String=OS.get_environment("CYBERSAND_SUPPORT_OUT")
	if not output.is_empty():
		var f:=FileAccess.open(output,FileAccess.WRITE)
		if f!=null: f.store_string(JSON.stringify(evidence,"\t",true,true)); f.close()
	print("W4 operator fixture ",verdict," ",output)
	if bool(config.get("operator_validation",false)) or demo_quit or demo_layer==null:
		workshop._retire_world()
		quit(0 if verdict=="RECORDED_NOT_ADJUDICATED" else 1)
		return
	demo_finished=true
	demo_select.disabled=true
	demo_next.disabled=true
	demo_pause.disabled=true
	demo_step_btn.disabled=true
	demo_label.text="Trial paused for inspection. "+verdict+". See the saved receipt for verification."
	_demo_present()




# Opt-in mirrored fixture (P1 mirrored torque): every local stack rectangle
# is reflected about x = 256 (the receiver centre); the far cut dummy is not.
func _mx(r: Rect2i) -> Rect2i:
	if not bool(config.get("mirror",false)):
		return r
	return Rect2i(512 - r.position.x - r.size.x,r.position.y,r.size.x,r.size.y)

func _prepare_stack() -> bool:
	var loaded: bool = bool(config.get("loaded",true))
	var floor := _mx(Rect2i(236,170,40,2))
	# Opt-in rest_paint (P1 mirrored torque): the stack is authored already at
	# rest (receiver on the floor, cargo on the grain row), so no landing impact
	# chooses a tilt; the floor is painted after promotion so the receiver is
	# not discovered as part of the anchored terrain.
	var rest_paint: bool = bool(config.get("rest_paint",false))
	if not rest_paint and (not await _paint(1,_mx(Rect2i(235,170,1,54))) or not await _paint(1,floor)):
		return false
	if not await _paint(7,_mx(Rect2i(248,167 if rest_paint else 166,16,3))):
		return false
	# Parked cargo rests on the floor beside the receiver, clear of its lift path.
	var cx: int = int(config.get("cargo_x",252))
	var cargo_rect := _mx((Rect2i(cx,162,8,4) if rest_paint else Rect2i(cx,157,8,4)) if loaded else Rect2i(266,165,8,4))
	if not await _paint(7,cargo_rect):
		return false
	# Optional static Wall obstacle (P1 wall-blocked slide control): Wall
	# rectangles that must connect to the anchored floor and touch no body.
	for wr: Array in config.get("wall",[]):
		if not await _paint(1,_mx(Rect2i(int(wr[0]),int(wr[1]),int(wr[2]),int(wr[3])))):
			return false
	# Opt-in joint test (P1 x fine rubble): a RedBrick source body resting on
	# the cargo, later cut and released as native debris (chips when enabled).
	# A cut needs a one-cell neck, as for the far dummy: rectangles list.
	for cs: Array in config.get("chip_source",[]):
		if not await _paint(43,_mx(Rect2i(int(cs[0]),int(cs[1]),int(cs[2]),int(cs[3])))):
			return false
	for r: Rect2i in [Rect2i(110,140,7,7),Rect2i(118,140,7,7),Rect2i(117,143,1,1)]:
		if not await _paint(43,r):
			return false
	evidence["promotion"] = workshop._owner.synchronize_population()
	var expected_bodies: int = 4 if config.has("chip_source") else 3
	if not evidence.promotion.get("accepted",false) or workshop._owner._material_bodies.size()!=expected_bodies:
		evidence["bodies"] = workshop._owner._material_bodies.size()
		return false
	var dummy := -1
	for body: Dictionary in workshop._owner.material_snapshot().shards:
		if not body.get("has_body",false):
			continue
		if float(body.position_x) < 200.0:
			dummy = int(body.id)
		elif int(body.mass) == 48:
			receiver_id = int(body.id)
		elif config.has("chip_source") and int(body.mass) != 32:
			chip_source_id = int(body.id)
		else:
			cargo_id = int(body.id)
	target_id = cargo_id
	if rest_paint and (not await _paint(1,_mx(Rect2i(235,170,1,54))) or not await _paint(1,floor)):
		return false
	var bw: int = int(config.get("brick_w",8))
	if bw > 0 and not await _paint(43,_mx(Rect2i(int(config.get("brick_x",252)),166 if rest_paint else 165,bw,1))):
		return false
	# Opt-in test-only support geometry (P1 mirrored torque apparatus): extra
	# grain cells, reflected with the rest of the stack under "mirror".
	for eg: Array in config.get("extra_grains",[]):
		if not await _paint(43,_mx(Rect2i(int(eg[0]),int(eg[1]),1,1))):
			return false
	workshop._gallery_recipe = {"key":"p1-rubble","title":"P1 rubble","hold_sources":false,
		"domain":"Qualification-only stacked plates.","instructions":"Scripted P1 fixture; no gameplay defaults changed.",
		"support_groups":[{"name":"floor","rectangles":[floor]}]}
	if receiver_id < 0 or cargo_id < 0 or dummy < 0:
		var seen: Array = []
		for body: Dictionary in workshop._owner.material_snapshot().shards:
			seen.append([body.get("id"),body.get("has_body"),body.get("position_x"),body.get("mass")])
		evidence["bodies_seen"] = seen
	if receiver_id < 0 or cargo_id < 0 or dummy < 0 or not await cut_and_release(dummy,false):
		evidence["route_refusal"] = report.get("route_refusal",{})
		return false
	# Joint test: native releases are admitted before stepping only, so the
	# chip source above the stack is released right after the dummy; its
	# fragments fall onto the stack and settle during setup.
	if config.has("chip_source"):
		var o: RefCounted = workshop._owner
		var flags: Dictionary = {}
		for key: String in ["inertial_chips","material_grip","release_kick"]:
			if config.has(key):
				if not (key in o):
					evidence["chip_flags_unavailable"] = key
					return false
				o.set(key,config[key])
			if key in o:
				flags[key] = o.get(key)
		evidence["chip_flags"] = flags
		evidence["census_before_release"] = _census()
		evidence["chip_release"] = await cut_and_release(chip_source_id,false)
		evidence["census_after_release"] = _census()
		if not evidence.chip_release:
			evidence["chip_route_refusal"] = report.get("route_refusal",{})
			return false
	return true

func _bounds(id: int) -> Dictionary:
	if not workshop._owner._material_bodies.has(id):
		return {}
	var rid: RID = workshop._owner._material_bodies[id].node.get_rid()
	var t: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var lo := Vector2(INF,INF)
	var hi := Vector2(-INF,-INF)
	for i: int in range(PhysicsServer2D.body_get_shape_count(rid)):
		var shape: RID = PhysicsServer2D.body_get_shape(rid,i)
		var h: Vector2 = PhysicsServer2D.shape_get_data(shape)
		var st: Transform2D = t * PhysicsServer2D.body_get_shape_transform(rid,i)
		for c: Vector2 in [Vector2(-h.x,-h.y),Vector2(-h.x,h.y),Vector2(h.x,-h.y),h]:
			var q: Vector2 = st * c
			lo = Vector2(minf(lo.x,q.x),minf(lo.y,q.y))
			hi = Vector2(maxf(hi.x,q.x),maxf(hi.y,q.y))
	return {"rid":rid,"lo":lo,"hi":hi}

func _case_transform(t: Transform2D) -> Array:
	return [t.origin.x,t.origin.y,t.x.x,t.x.y,t.y.x,t.y.y]

func _capture_body(id: int) -> Dictionary:
	var body: Dictionary = workshop._owner._material_bodies[id]
	var rid: RID = body.node.get_rid()
	var t: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var shapes: Array = []
	for i in range(PhysicsServer2D.body_get_shape_count(rid)):
		var shape: RID = PhysicsServer2D.body_get_shape(rid,i)
		var h: Vector2 = PhysicsServer2D.shape_get_data(shape)
		shapes.append({"kind":PhysicsServer2D.shape_get_type(shape),"slot":i,"half":[h.x,h.y],
			"xform":_case_transform(PhysicsServer2D.body_get_shape_transform(rid,i))})
	return {"id":id,"t":_case_transform(t),"shapes":shapes}

func _observe(phase: String) -> void:
	if not witness_on or witness.size() >= 4096:
		return
	var o: RefCounted = workshop._owner
	var w: Object = workshop._world
	var c: Dictionary = _bounds(cargo_id)
	var r: Dictionary = _bounds(receiver_id)
	if c.is_empty() or r.is_empty():
		witness.append({"phase":phase,"solver":o._manual_step_count,"missing":true})
		return
	var row: Dictionary = {"phase":phase,"solver":o._manual_step_count,"segment":o._completed_segments,
		"interval":o._interval_id,"tick":w.get_tick_index(),
		"c_bottom":c.hi.y,"r_top":r.lo.y,"gap":r.lo.y - c.hi.y,"c_x":[c.lo.x,c.hi.x],"r_x":[r.lo.x,r.hi.x]}
	var cs: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(c.rid)
	var rs: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(r.rid)
	row["c_v"] = [cs.linear_velocity.x,cs.linear_velocity.y,cs.angular_velocity]
	row["r_v"] = [rs.linear_velocity.x,rs.linear_velocity.y,rs.angular_velocity]
	# Manifold points within the prediction distance are reported even across
	# a full rubble cell, so only a non-zero solved impulse counts as contact.
	var direct: int = 0
	var direct_impulse := Vector2.ZERO
	var near: int = 0
	var other: Array = []
	for i: int in range(cs.get_contact_count()):
		var hit: RID = cs.get_contact_collider(i)
		var imp: Vector2 = cs.get_contact_impulse(i)
		if hit == r.rid:
			near += 1
			if imp.length() > 1.0e-6:
				direct += 1
				direct_impulse += imp
		elif other.size() < 4:
			other.append([str(hit.get_id()),imp.x,imp.y])
	row["direct_contacts"] = direct
	row["direct_impulse"] = [direct_impulse.x,direct_impulse.y]
	row["near_manifold_points"] = near
	row["cargo_other_contacts"] = other
	if phase == "native":
		var x0: int = floori(maxf(c.lo.x,r.lo.x))
		var x1: int = ceili(minf(c.hi.x,r.hi.x))
		var y0: int = floori(c.hi.y)
		var y1: int = ceili(r.lo.y)
		var cells: int = 0
		var cols: Dictionary = {}
		for y: int in range(y0,maxi(y1,y0+1)):
			for x: int in range(x0,x1):
				var q: Dictionary = w.object_shard_inspect_cell(Vector2i(x,y))
				if int(q.get("material",0)) != 0 and w.rigid_body_id_at(x,y) == 0:
					cells += 1
					cols[x] = true
		row["path_rect"] = [x0,y0,x1 - x0,maxi(y1,y0+1) - y0]
		row["rubble_cells"] = cells
		row["rubble_columns"] = cols.size()
		row["arrests"] = int(w.object_shard_status().get("contact_arrests_total",-1))
		row["reactions"] = int(w.object_shard_support_reaction_status(false).get("total",0))
		# Diagnostic (opt-in): every M5 moving rubble cell near the stack, so a
		# cell leaving the cargo-receiver path can be followed to where it went.
		if bool(config.get("trace_rubble",false)):
			var rubble_near: Array = []
			var reg: Array = config.get("trace_rubble_region",[236,150,276,172])
			for mc: Dictionary in workshop._owner.m5_status().get("motion",[]):
				var mp: Array = mc.position
				if float(mp[0]) >= float(reg[0]) and float(mp[0]) < float(reg[2]) and float(mp[1]) >= float(reg[1]) and float(mp[1]) < float(reg[3]):
					var entry: Array = [int(mp[0]),int(mp[1]),mc.get("velocity_q",[]),str(mc.get("serial",""))]
					# Opt-in: the rigid mask id in the cell directly below the grain.
					if config.has("trace_rubble_region"):
						entry.append(w.rigid_body_id_at(int(mp[0]),int(mp[1])+1))
						entry.append(mc.get("subcell_position_q",[]))
					rubble_near.append(entry)
			row["rubble_motion"] = rubble_near
		# Diagnostic (opt-in): this segment's native contact law decisions as
		# the owner received them (no decision reads them): every chain
		# relocation (claim, from, to, signed normal, fraction, impulse) and
		# every owner response (rewind, pose, velocities, impulses).
		if bool(config.get("trace_relocations",false)):
			var rec: Dictionary = o._last_native_receipt
			var rel: Array = []
			for m: Dictionary in rec.get("claim_relocations",[]):
				rel.append([int(m.get("claim_serial",-1)),int(m.get("from_x",0)),int(m.get("from_y",0)),
					int(m.get("to_x",0)),int(m.get("to_y",0)),float(m.get("normal_x",0.0)),float(m.get("normal_y",0.0)),
					float(m.get("contact_fraction",0.0)),float(m.get("impulse_x",0.0)),float(m.get("impulse_y",0.0)),
					str(m.get("owner_representation",""))])
			row["relocations"] = rel
			var resp: Array = []
			for q: Dictionary in rec.get("contact_responses",[]):
				resp.append({"id":int(q.get("id",-1)),"rewind":bool(q.get("pose_rewind",false)),
					"pose":[float(q.get("x",0.0)),float(q.get("y",0.0)),float(q.get("rotation",0.0))],
					"before":[float(q.get("before_vx",0.0)),float(q.get("before_vy",0.0)),float(q.get("before_angular_velocity",0.0))],
					"after":[float(q.get("vx",0.0)),float(q.get("vy",0.0)),float(q.get("angular_velocity",0.0))],
					"impulse":[float(q.get("native_impulse_x",0.0)),float(q.get("native_impulse_y",0.0)),float(q.get("native_angular_impulse",0.0))],
					"arrest_impulse":float(q.get("arrest_impulse",0.0)),
					"arrest_source":[int(q.get("arrest_source_x",0)),int(q.get("arrest_source_y",0))]})
			row["responses"] = resp
			row["receipt_reason"] = str(rec.get("reason",""))
			var ct: Transform2D = PhysicsServer2D.body_get_state(c.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
			var rt: Transform2D = PhysicsServer2D.body_get_state(r.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
			row["c_pose"] = [ct.origin.x,ct.origin.y,ct.get_rotation()]
			row["r_pose"] = [rt.origin.x,rt.origin.y,rt.get_rotation()]
		if w.has_method("object_shard_rubble_coupling_status"):
			var cs_status: Dictionary = w.object_shard_rubble_coupling_status(false)
			row["pairs"] = int(cs_status.get("total",0))
			row["pair_separating"] = int(cs_status.get("separating",0))
			row["pair_energy_refusals"] = int(cs_status.get("energy_refusals",0))
	witness.append(row)
	if int(row.solver)>=180 and int(row.solver)<=1480:
		var qs: int=int(row.solver)
		if qs in [184, 672, 673, 812, 813, 900, 1000, 1080, 1200, 1300, 1400, 1480] or (1094<=qs and qs<=1128):
			var obs_lane: Array=workshop._owner.m5_presentation_status(true).get("motion",[])
			var cellset := {}
			for yy in range(floori(c.hi.y)-1,ceili(r.lo.y)+2):
				for xx in range(floori(maxf(c.lo.x,r.lo.x))-1,ceili(minf(c.hi.x,r.hi.x))+2):
					cellset[Vector2i(xx,yy)] = true
			for xx in range(252,260):
				cellset[Vector2i(xx,166)] = true
			for q: Dictionary in obs_lane:
				if int(q.serial)>=50 and int(q.serial)<=57:
					cellset[Vector2i(int(q.position[0]),int(q.position[1]))] = true
			var cells: Array=[]
			var observations: Array=[]
			for pos: Vector2i in cellset:
				var info: Dictionary=w.object_shard_inspect_cell(pos)
				cells.append([pos.x,pos.y,int(info.get("material",-1)),int(w.rigid_body_id_at(pos.x,pos.y))])
				observations.append([pos.x,pos.y,info])
			if not evidence.has("certificate_capture"): evidence["certificate_capture"]=[]
			evidence["certificate_capture"].append({"phase":phase,"solver":qs,"native_tick":w.get_tick_index(),
				"cargo":_capture_body(cargo_id),"receiver":_capture_body(receiver_id),
				"cells":cells,"observations":observations,"lane":obs_lane})
	if phase=="native" and int(row.solver)>=184:
		if not evidence.has("egress_roster"): evidence["egress_roster"]=[]
		evidence["egress_roster"].append({"solver":row.solver,"lane":workshop._owner.m5_presentation_status(true).get("motion",[])})

# Joint-test custody evidence: RedBrick cells in a fixed window, by owner, and
# the M5 motion population (serials, chip flags).
func _census() -> Dictionary:
	var world_cells := 0
	var body_cells := 0
	for y: int in range(100,240):
		for x: int in range(200,320):
			var q: Dictionary = workshop._world.object_shard_inspect_cell(Vector2i(x,y))
			if int(q.get("material",-1)) == 43:
				if str(q.get("owner","")) == "World":
					world_cells += 1
				else:
					body_cells += 1
	var serials: Array = []
	var chips := 0
	var grip := 0
	for mc: Dictionary in workshop._owner.m5_status().get("motion",[]):
		serials.append(str(mc.get("serial","")))
		if bool(mc.get("inertial_chip",false)):
			chips += 1
		if bool(mc.get("material_grip",false)):
			grip += 1
	serials.sort()
	return {"world_redbrick":world_cells,"body_redbrick":body_cells,"motion":serials.size(),
		"motion_unique":serials.size() == _unique(serials),"chips":chips,"grip":grip}

func _unique(a: Array) -> int:
	var seen: Dictionary = {}
	for v in a:
		seen[v] = true
	return seen.size()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var raw: Variant = JSON.parse_string(args[-1]) if not args.is_empty() else null
	if raw is Dictionary:
		config = raw
	evidence = {"schema":"cybersand.p1-rubble-coupling.v1","config":config,
		"engine":Engine.get_version_info(),"source":OS.get_environment("CYBERSAND_SOURCE"),
		"native_sha":FileAccess.get_sha256("res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"),
		"rapier_sha":FileAccess.get_sha256("res://addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"),
		"probe_sha":FileAccess.get_sha256("res://tests/p1_tilt_workbench.gd"),
		"base_probe_sha":FileAccess.get_sha256("res://tests/probe_object_shard_p1_receiver.gd")}
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = 3
	workshop._workers = int(config.get("workers",1))
	workshop._jam_mode = int(config.get("jam",1))
	workshop._debris_sleep = false
	workshop._shared_acceleration_scene = bool(config.get("shared60",false))
	workshop._replace_world()
	workshop._segments = int(config.get("segments",8))
	await process_frame
	await process_frame
	var w: Object = workshop._world
	if workshop._stopped or not workshop._owner.has_method("set_supported_rest") \
			or not w.has_method("object_shard_set_support_reaction") or not ("diagnostic_step_observer" in workshop._owner):
		_finish("RUNTIME_OR_SCENE_REFUSED")
		return
	evidence["set_rest"] = workshop._owner.set_supported_rest(int(config.get("rest",0)))
	evidence["set_mode_initial"] = w.object_shard_set_support_reaction(int(config.get("mode_initial",0)))
	if config.has("pair"):
		evidence["set_pair"] = w.object_shard_set_shared_wedge(int(config.pair))
	if config.has("coupling") and w.has_method("object_shard_set_rubble_coupling"):
		evidence["set_coupling"] = w.object_shard_set_rubble_coupling(int(config.coupling))
	elif config.has("coupling"):
		_finish("COUPLING_UNAVAILABLE")
		return
	if bool(config.get("rotation_slide",false)):
		if not w.has_method("object_shard_set_rubble_rotation_slide"):
			_finish("ROTATION_SLIDE_UNAVAILABLE")
			return
		evidence["set_rotation_slide"] = w.object_shard_set_rubble_rotation_slide(true)
	if bool(config.get("subcell",false)):
		if not w.has_method("object_shard_set_rubble_subcell"):
			_finish("SUBCELL_UNAVAILABLE")
			return
		evidence["set_subcell"] = w.object_shard_set_rubble_subcell(true)
	if not await _prepare_stack():
		_finish("STACK_AUTHORING_REFUSED")
		return
	evidence["ids"] = {"receiver":receiver_id,"cargo":cargo_id}
	var trace: Array[int] = [receiver_id,cargo_id]
	workshop._owner.set_motion_trace(trace)
	workshop._owner.diagnostic_step_observer = _observe
	var rows: Array = []
	evidence["rows"] = rows
	var prewake := int(config.get("prewake",0))
	var fork_index: int = int(config.get("fork_index",18))
	for i: int in range(fork_index + 1):
		if i == prewake:
			evidence["prewake"] = workshop._wake_brick_region(Vector2i(248,160),Vector2i(263,166))
		if not workshop._step(_none()):
			rows.append(_row(0))
			_finish("SETUP_HELD")
			return
		rows.append(_row(0))
	evidence["fork"] = rows[-1].duplicate(true)
	if config.has("chip_source"):
		evidence["census_fork"] = _census()
	var mode: int = int(config.get("mode",0))
	evidence["mode_set"] = w.object_shard_set_support_reaction(mode)
	evidence["mode_readback"] = int(w.object_shard_support_reaction_status(false).get("mode",-1))
	if bool(config.get("drain",false)) and not evidence.mode_set.get("accepted",false):
		evidence["drain_rest_off"] = workshop._owner.set_supported_rest(0)
		evidence["drain_step"] = workshop._step(_none())
		rows.append(_row(0))
		evidence["mode_retry"] = w.object_shard_set_support_reaction(mode)
		evidence["mode_readback"] = int(w.object_shard_support_reaction_status(false).get("mode",-1))
	# Coupling switched on at the fork: refusal while a movable seal is live is
	# evidence; with "drain", Rest off for one old-mode interval, then retry.
	if config.has("coupling_at_fork"):
		evidence["coupling_set"] = w.object_shard_set_rubble_coupling(int(config.coupling_at_fork))
		evidence["coupling_readback"] = int(w.object_shard_rubble_coupling_status(false).get("mode",-1))
		if bool(config.get("coupling_drain",false)) and not evidence.coupling_set.get("accepted",false):
			evidence["coupling_drain_rest_off"] = workshop._owner.set_supported_rest(0)
			evidence["coupling_drain_step"] = workshop._step(_none())
			rows.append(_row(0))
			evidence["coupling_retry"] = w.object_shard_set_rubble_coupling(int(config.coupling_at_fork))
			evidence["coupling_readback"] = int(w.object_shard_rubble_coupling_status(false).get("mode",-1))
	if config.has("post_segments"):
		workshop._segments = int(config.post_segments)
	evidence["post_segments"] = workshop._segments
	evidence["fork_post_switch"] = _row(0)
	var gnode: RigidBody2D = workshop._owner._material_bodies[receiver_id].node
	var gdirect: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(gnode.get_rid())
	evidence["gravity"] = [gdirect.total_gravity.x,gdirect.total_gravity.y]
	var drive := Vector2(float(config.get("drive",[0.0,0.0])[0]),float(config.get("drive",[0.0,0.0])[1]))
	var offset := Vector2(float(config.get("drive_offset",[0.0,0.0])[0]),float(config.get("drive_offset",[0.0,0.0])[1]))
	var com_local: Vector2 = PhysicsServer2D.body_get_param(gnode.get_rid(),PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	var basis: Transform2D = PhysicsServer2D.body_get_state(gnode.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	evidence["receiver_com_offset"] = [basis.basis_xform(com_local).x,basis.basis_xform(com_local).y]
	if offset != Vector2.ZERO:
		offset += basis.basis_xform(com_local)
	evidence["applied_offset"] = [offset.x,offset.y]
	# Diagnostic interventions (opt-in, P1 relocation trace). A pose set here
	# bypasses native custody: native still holds the previous accepted pose,
	# so the next segment sees it as motion and may arrest/rewind it. The
	# readback below and the first native row show whether it held.
	var crid: RID = workshop._owner._material_bodies[cargo_id].node.get_rid()
	if config.has("fork_cargo_pose"):
		var fp: Array = config.fork_cargo_pose
		PhysicsServer2D.body_set_state(crid,PhysicsServer2D.BODY_STATE_TRANSFORM,
			Transform2D(float(fp[2]),Vector2(float(fp[0]),float(fp[1]))))
		var got: Transform2D = PhysicsServer2D.body_get_state(crid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		evidence["fork_pose_set"] = [got.origin.x,got.origin.y,got.get_rotation()]
	# Spin set through the session's own velocity command at the first
	# post step; the cargo keeps its actual linear velocity.
	var spin_command: Array[Dictionary] = []
	if config.has("fork_cargo_angular"):
		var lin: Vector2 = PhysicsServer2D.body_get_state(crid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		spin_command = [{"kind":"velocity","body_id":cargo_id,"linear":lin,"angular":float(config.fork_cargo_angular)}]
		evidence["fork_spin_command"] = {"linear":[lin.x,lin.y],"angular":float(config.fork_cargo_angular),
			"angular_before":float(PhysicsServer2D.body_get_state(crid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))}
	witness_on = true
	_observe("fork")
	evidence["witness"] = witness
	var post: Array = []
	evidence["post"] = post
	var operator: bool=bool(config.get("operator_mode",false))
	if operator:
		_demo_mount()
		if not await _demo_gate("Arm tilt trial","Select the receiver. Eight RedBrick grains carry the cargo. This route uses a temporary cargo hold.",true):
			_finish("OPERATOR_CANCELLED")
			return
	var cargo_mass: float = PhysicsServer2D.body_get_param(crid,PhysicsServer2D.BODY_PARAM_MASS)
	evidence["egress_cargo_mass"]=cargo_mass
	evidence["egress_receiver_mass"]=PhysicsServer2D.body_get_param(gnode.get_rid(),PhysicsServer2D.BODY_PARAM_MASS)
	for i: int in range(int(config.get("post_intervals",12))):
		if operator and i in [4,66,118]:
			var labels: Dictionary={4:["Withdraw and tilt","Remove the marked floor. Offset forces tip the receiver under the held cargo."],66:["Recenter","Steer the receiver back using force and angular damping."],118:["Release cargo","End the temporary lift force. Watch the cargo fall through the cleared opening."]}
			if not await _demo_gate(labels[i][0],labels[i][1],false):
				_finish("OPERATOR_CANCELLED")
				return
		# P1 support withdrawal (opt-in): at post interval withdraw_at, before
		# stepping, remove the floor support group (0) or, for the sham, an
		# equally sized remote ambient Wall strip, and scan the cells under the
		# receiver. Both use the same owner-visible gallery removal command.
		if config.has("support_schedule"):
			for planned: Array in config.support_schedule:
				if int(planned[0]) != i or planned.size() != 5:
					continue
				var support_rect := Rect2i(int(planned[1]),int(planned[2]),int(planned[3]),int(planned[4]))
				# All writes go through the existing ambient-Wall-only owner command.
				# Native lab rejects motion/foreign ownership and invalid witnesses.
				var gidx: int = workshop._gallery_recipe.support_groups.size()
				workshop._gallery_recipe.support_groups.append({"name":"scratch witness-custody strip","rectangles":[support_rect]})
				var events: Array = evidence.get("support_events",[])
				var before_step: int = workshop._owner._manual_step_count
				var before_tick: int = w.get_tick_index()
				var before: Dictionary = workshop._owner.m5_presentation_status(true)
				var before_cargo: Dictionary = _bounds(cargo_id)
				var before_receiver: Dictionary = _bounds(receiver_id)
				var gone_before: Dictionary = _gap(support_rect)
				var removed: Dictionary = await _withdraw(gidx)
				var after: Dictionary = workshop._owner.m5_presentation_status(true)
				events.append({"post":i,"rect":planned,"step_before":before_step,"step_after":workshop._owner._manual_step_count,
					"tick_before":before_tick,"tick_after":w.get_tick_index(),"before_roster":before.get("motion",[]),
					"after_roster":after.get("motion",[]),"cargo_before_bottom":before_cargo.hi.y,"cargo_after_bottom":_bounds(cargo_id).hi.y,
					"receiver_before_top":before_receiver.lo.y,"receiver_after_top":_bounds(receiver_id).lo.y,
					"support_before":gone_before,"support_after":_gap(support_rect),"withdraw":removed})
				evidence["support_events"]=events
				if not evidence.has("withdraw_solver"):
					evidence["withdraw_solver"]=before_step
				if not removed.get("committed",false):
					_finish("WITHDRAWAL_REFUSED")
					return
		if not config.has("support_schedule") and config.has("withdraw_at") and i == int(config.withdraw_at):
			var group: int = 0
			if bool(config.get("withdraw_sham",false)):
				workshop._gallery_recipe.support_groups.append({"name":"remote sham Wall","rectangles":[Rect2i(32,224,40,2)]})
				group = workshop._gallery_recipe.support_groups.size() - 1
			evidence["withdraw_solver"] = workshop._owner._manual_step_count
			evidence["withdraw_ledger_total"] = int(w.object_shard_rubble_coupling_status(false).get("total",-1)) if w.has_method("object_shard_rubble_coupling_status") else -1
			evidence["withdraw"] = await _withdraw(group)
			evidence["withdraw_gap"] = _gap(Rect2i(248,170,16,2))
			if not evidence.withdraw.get("committed",false):
				_finish("WITHDRAWAL_REFUSED")
				return
		var commands: Array[Dictionary] = []
		if drive != Vector2.ZERO and i >= int(config.get("drive_from",0)):
			if offset == Vector2.ZERO:
				commands = [{"kind":"force","body_id":receiver_id,"force":drive,"torque":0.0}]
			else:
				commands = [{"kind":"force_at","body_id":receiver_id,"force":drive,"offset":offset}]
		if i >= int(config.get("drive_until",1000000)):
			commands = []
		if i == 0 and not spin_command.is_empty():
			var merged: Array[Dictionary] = spin_command.duplicate()
			merged.append_array(commands)
			commands = merged

		if config.has("egress_hold_until") and i>=4 and i<int(config.egress_hold_until):
			commands.append({"kind":"force","body_id":cargo_id,"force":Vector2(0,-cargo_mass*evidence.gravity[1]),"torque":0.0})
		if config.has("egress_actuation"):
			for action: Array in config.egress_actuation:
				if i<int(action[0]) or i>=int(action[1]): continue
				var f := Vector2(float(action[2]),float(action[3]))
				if action.size()==6:
					var rt: Transform2D = PhysicsServer2D.body_get_state(gnode.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
					var cm: Vector2=rt.basis_xform(com_local)
					commands.append({"kind":"force_at","body_id":receiver_id,"force":f,"offset":cm+Vector2(float(action[4]),float(action[5]))})
				else:
					commands.append({"kind":"force","body_id":receiver_id,"force":f,"torque":0.0})
		if config.has("egress_return") and i>=int(config.egress_return[0]):
			var rr: PhysicsDirectBodyState2D=PhysicsServer2D.body_get_direct_state(gnode.get_rid())
			var tx: float=float(config.egress_return[1])
			var fback: float=float(evidence.egress_receiver_mass)*clampf((tx-rr.transform.origin.x)*60.0-rr.linear_velocity.x*15.0,-300.0,300.0)
			var moment: float=PhysicsServer2D.body_get_param(gnode.get_rid(),PhysicsServer2D.BODY_PARAM_INERTIA)
			var tq: float=moment*clampf(-rr.transform.get_rotation()*80.0-rr.angular_velocity*18.0,-65.0,65.0)
			commands.append({"kind":"force","body_id":receiver_id,"force":Vector2(fback,0),"torque":tq})
		var ok: bool = workshop._step(commands)
		post.append(_row(0))
		post[-1]["commands"] = commands.duplicate(true)
		if w.has_method("object_shard_rubble_coupling_status"):
			post[-1]["coupling"] = w.object_shard_rubble_coupling_status(true)
		if not ok:
			_finish("POST_HELD")
			return
		if operator:
			demo_label.text="Solver %d. %s. Live physics stops on any refused step." % [workshop._owner._manual_step_count,("cargo hold active" if i<int(config.egress_hold_until) else "cargo hold released")]
			if DisplayServer.get_name()!="headless" or bool(config.get("operator_pacing_test",false)):
				_demo_present()
				var held_backend: Array=_demo_backend_signature()
				if not _demo_sync_render_nodes():
					_finish("OPERATOR_RENDER_MIRROR_REFUSED")
					return
				await process_frame
				while demo_paused and not demo_step_once and not demo_quit: await process_frame
				demo_step_once=false
				if _demo_backend_signature()!=held_backend:
					_finish("OPERATOR_RENDER_AUTHORITY_DRIFT")
					return
			if demo_quit:
				_finish("OPERATOR_CANCELLED")
				return
	# Remobilisation: after the drive stops and the stack settles, a gameplay
	# impulse on the cargo must still move it (not stuck or sealed).
	if config.has("kick_cargo"):
		var mass_c: float = float(PhysicsServer2D.body_get_param(workshop._owner._material_bodies[cargo_id].node.get_rid(),PhysicsServer2D.BODY_PARAM_MASS))
		var kick: Array[Dictionary] = [{"kind":"impulse","body_id":cargo_id,"impulse":Vector2(float(config.kick_cargo)*mass_c,0.0),"torque":0.0}]
		evidence["kick_before"] = _row(0)
		evidence["kick_accepted"] = workshop._step(kick)
		var after: Array = []
		evidence["kick_after"] = after
		for i: int in range(4):
			after.append(_row(0))
			if i < 3 and not workshop._step(_none()):
				break
	witness_on = false
	if config.has("chip_source"):
		evidence["census_end"] = _census()
	if w.has_method("object_shard_rubble_coupling_status"):
		evidence["coupling_final"] = w.object_shard_rubble_coupling_status(true)
	_finish("RECORDED_NOT_ADJUDICATED")
