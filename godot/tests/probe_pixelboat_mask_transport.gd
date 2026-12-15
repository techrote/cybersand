extends "res://tests/observe_owner_playthrough_flotation.gd"

# HYDROMECHANICS-003/-004 lab probe (observation and diagnostic counterfactuals;
# never a qualification or a product behaviour).
# Same authored Mechanical Basin, real native World + Rapier owner and Wave Flow
# as the official flotation observer. One case per process. Per tick it logs
# hull state, the native response wrench split into buoyancy / resistance /
# legacy displacement, the mask-transport record (relocated Water quantity,
# lift, shift, refusals, spray), work proxies, Water gauges and the wall time of
# each stage of the synchronous step.
#
# Environment (all optional):
#   HYDRO3_VESSEL  pixelboat_motor | pixelboat_platform      (default motor)
#   HYDRO3_MODEL   wet-surface-v1 | maritime-v2              (default v1)
#   HYDRO3_TICKS   intervals (default 1200)
#   HYDRO3_X, HYDRO3_Y   start position (default 168, waterline-10)
#   HYDRO3_MASS    actor mass factor (default 1.0; "loaded" uses 1.6)
#   HYDRO3_BALLAST, HYDRO3_TRIM  authored ballast and its trim (offset cargo)
#   HYDRO3_DRIVE   "from:to:throttle" forward throttle window (propulsion/coast)
#   HYDRO3_KICK    "tick:fx:fy" one external impulse on the hull (disturbance)
#   HYDRO3_OPT_<key>=<value>  native Water option override (e.g. hybrid)
#   HYDRO3_CALM, HYDRO3_CALM_PITCH, HYDRO3_THRUST_PITCH  existing opt-in assists
#   HYDRO3_OUTPUT  JSON path
# HYDROMECHANICS-004 diagnostic counterfactuals (lab only; each is identified in
# the output and none is a product behaviour):
#   HYDRO4_FORCE   "amp:period:start" prescribed vertical motion of every rig part
#                  from tick start: y=y0+amp*sin(2*pi*(t-start)/period), x and
#                  rotation held. A controlled input that opens the feedback loop.
#   HYDRO4_RELOCATE=0  pass resolve_overlaps=false (no mask relocation; also skips
#                  contact sampling, which hydro Water owners do not use)
#   HYDRO4_CANCEL  g: lab-only adaptive pump canceller. Recursive least squares
#                  fits the buoyancy deviation to heave offset and heave velocity
#                  (forgetting 0.995, ~3 s); when the velocity coefficient b is
#                  positive (buoyancy feeding heave energy) it applies -g*b*vy,
#                  capped at half the heave momentum per step. Never applied for
#                  b<=0, so it removes only the measured anti-damping.
#   HYDRO4_GAUGE   n: lab native build only; Water gauge n cells beside each hull
#                  row instead of 1 (coherent-footprint sampling counterfactual)
#   HYDRO4_DELAY   k: replace each applied coupling wrench by the one applied k
#                  steps earlier (data-age counterfactual; bridge MAX_AGE is 1)
#
# Units: cells, seconds, Rapier mass units. Water mass per full cell is the hull
# hydro density (0.02); g is the coupled gravity. Spray launch speed is in
# cells/tick (x60 for cells/s). Quantities with no physical counterpart in the
# cellular model are named as proxies.

const GAUGES := [24, 96, 256, 416, 488]
const WATER_MATERIAL := 3
var probe_rows: Array = []
var probe_stage := {}
var force_spec := PackedFloat64Array()
var force_ref: Array = []
var delay_queue: Array = []
var cancel_theta := Vector2.ZERO
var cancel_p := [10.0,0.0,0.0,10.0]
var cancel_mean := Vector2.ZERO
var cancel_steps := 0
var cancel_last := 0.0


func _env(key: String, fallback: String) -> String:
	var text := OS.get_environment(key)
	return fallback if text.is_empty() else text


func actor(mass: float = 1.0, position: Vector2 = Vector2(168,287), angle: float = 0.0) -> Dictionary:
	var value: Dictionary = super.actor(mass,position,angle)
	if not OS.get_environment("HYDRO3_CALM").is_empty(): value.workbench_options.flotation_damping = float(OS.get_environment("HYDRO3_CALM"))
	if not OS.get_environment("HYDRO3_CALM_PITCH").is_empty(): value.workbench_options.flotation_pitch_damping = float(OS.get_environment("HYDRO3_CALM_PITCH"))
	# Authored boat settings: ballast trim (offset cargo) and bow-rise gain.
	if not OS.get_environment("HYDRO3_THRUST_PITCH").is_empty() or not OS.get_environment("HYDRO3_TRIM").is_empty() or not OS.get_environment("HYDRO3_BALLAST").is_empty():
		var boat: Dictionary = Boat.boat_defaults()
		if not OS.get_environment("HYDRO3_THRUST_PITCH").is_empty(): boat.thrust_pitch = float(OS.get_environment("HYDRO3_THRUST_PITCH"))
		if not OS.get_environment("HYDRO3_TRIM").is_empty(): boat.trim = float(OS.get_environment("HYDRO3_TRIM"))
		if not OS.get_environment("HYDRO3_BALLAST").is_empty(): boat.ballast = float(OS.get_environment("HYDRO3_BALLAST"))
		value.workbench_options.boat = boat
	return value


func prepare(sample: Dictionary, wave: bool = true) -> bool:
	# The parent's exact route plus HYDRO3_OPT_<key> native option overrides.
	var generic := PackedFloat32Array()
	for member: Dictionary in sample.bodies:
		var offset := (int(member.first_proxy)-1)*17
		var values: PackedFloat64Array = sample.states
		var center := Vector2(values[offset+12],values[offset+13])-Vector2(member.get("hydromechanical_com_offset",Vector2.ZERO)).rotated(values[offset+3])
		generic.append_array(PackedFloat32Array([member.id,center.x,center.y,values[offset+3],values[offset+4],values[offset+5],values[offset+6],values[offset+7],values[offset+8],values[offset+9],values[offset+10]]))
	var options: Dictionary = ClassDB.class_call_static(&"CyberNativeCellWorld",&"gameplay_water_options")
	options.merge({"workbench_extent":BASIN,"workbench_response":"LA-SELECTIVE","workbench_sample":sample,
		"region":PackedInt32Array([0,0,BASIN.x,BASIN.y]),"intent":"exploratory","definition_hash":checked.hash,
		"initial_bodies":generic,"workbench_worker_threads":selected_workers,"workbench_wave_flow":wave,"workbench_wave_substeps":2,"workbench_ballistic":true},true)
	for key: String in _env("HYDRO3_OPT_KEYS","").split(",",false):
		var text := OS.get_environment("HYDRO3_OPT_"+key)
		var old: Variant = options.get(key,null)
		options[key] = (text == "true") if (old is bool or text in ["true","false"]) else (int(text) if (old is int or text.is_valid_int()) else float(text))
		print("HYDRO3_OPTION ",key," ",old," -> ",options[key])
	var recipe := Scenes.create("mechanical_basin",bridge.default_liquid_policy(),BASIN)
	var cells: PackedInt32Array = Setup.rectangles(recipe).runs
	var token: int = bridge.prepare_liquid_world(world,cells,checked.transport.packed,
		PackedInt32Array(checked.definition.water_semantics),PackedInt32Array(),bridge.default_liquid_policy(),options)
	if token <= 0 or not bridge.commit_liquid_world(world,token):
		printerr("HYDRO3_PREPARATION_REFUSAL: ",bridge.get_last_error())
		return false
	var settings := {"enabled":selected_spray != "disabled","launch_scale":1.4,"threshold":0.25,"budget":96,
		"upward_bias":0.65,"reaction_gain":0.0,"jet_enabled":false,"submerged_lift":selected_spray != "impact-only"}
	return bool(world.set_water_spray(settings).get("accepted",false))


func _surface(cells: PackedByteArray, column: int) -> float:
	for y: int in range(200,BASIN.y):
		if cells[y*BASIN.x+column] == WATER_MATERIAL: return float(y)
	return -1.0


func _timed_step(action: Dictionary) -> bool:
	var t0 := Time.get_ticks_usec()
	if not session.submit_workbench_action(101,action,{"q":false,"e":false,"s":false,"boost":false},false):
		check(false,"human control lease accepted")
		return false
	session.advance(DT)
	_force_pose()
	var t1 := Time.get_ticks_usec()
	var sample:=session.pack_workbench_sample()
	var t2 := Time.get_ticks_usec()
	if not world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,sample.session,sample.epoch,_env("HYDRO4_RELOCATE","1")!="0"):
		check(false,"native coupling accepted at step %d" % session.tick)
		return false
	var t3 := Time.get_ticks_usec()
	world.water_driver_before_tick()
	if not world.simulation_tick():
		check(false,"native tick completed")
		return false
	var t4 := Time.get_ticks_usec()
	session.apply_workbench_results(session.tick,world.workbench_coupling_results())
	var delay := int(_env("HYDRO4_DELAY","0"))
	if delay > 0 and session.bridge.last_application.accepted:
		# Diagnostic data-age counterfactual. The bridge refuses packets older
		# than one sample, so the probe replaces each applied wrench by the one
		# applied k steps earlier: apply (old - current) to the same body.
		var applied := {}
		for done: Dictionary in session.bridge.last_application.bodies:
			if not done.has("refusal"): applied[int(done.id)] = [Vector2(done.impulse),float(done.torque)]
		delay_queue.append(applied)
		if delay_queue.size() > delay:
			var old: Dictionary = delay_queue.pop_front()
			for id: int in applied.keys():
				if not old.has(id): continue
				var rid: RID = session.bridge._body_rids[id-1]
				PhysicsServer2D.body_apply_central_impulse(rid,Vector2(old[id][0])-Vector2(applied[id][0]))
				PhysicsServer2D.body_apply_torque_impulse(rid,float(old[id][1])-float(applied[id][1]))
	if not session.bridge.last_application.accepted:
		check(false,"response consumed / "+str(session.bridge.last_application))
		return false
	var t5 := Time.get_ticks_usec()
	session.bridge.step()
	session.complete_step()
	var t6 := Time.get_ticks_usec()
	probe_stage = {"rapier_controller":t1-t0,"pack":t2-t1,"coupling_prepare":t3-t2,"native_tick":t4-t3,
		"apply_response":t5-t4,"bridge_complete":t6-t5,"total":t6-t0}
	return true


func _cancel_update(y: float, vy: float, force: float) -> void:
	# Two-parameter RLS on de-meaned buoyancy: F' = a*y' + b*vy.
	cancel_steps += 1
	cancel_mean += (Vector2(y,force)-cancel_mean)/120.0 if cancel_steps > 1 else Vector2(y,force)-cancel_mean
	var x := Vector2(y-cancel_mean.x,vy)
	var e := force-cancel_mean.y-cancel_theta.dot(x)
	var px := Vector2(cancel_p[0]*x.x+cancel_p[1]*x.y,cancel_p[2]*x.x+cancel_p[3]*x.y)
	var lam := 0.995
	var gain := px/(lam+x.dot(px))
	cancel_theta += gain*e
	var p00: float = (cancel_p[0]-gain.x*px.x)/lam
	var p01: float = (cancel_p[1]-gain.x*px.y)/lam
	var p10: float = (cancel_p[2]-gain.y*px.x)/lam
	var p11: float = (cancel_p[3]-gain.y*px.y)/lam
	cancel_p = [p00,p01,p10,p11]


func _force_pose() -> void:
	if force_spec.size() != 3 or session.tick < int(force_spec[2]): return
	var parts: Array = session._rigs[0]._parts
	if force_ref.is_empty():
		for part: RigidBody2D in parts:
			force_ref.append(PhysicsServer2D.body_get_state(part.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM))
	var omega := TAU/force_spec[1]
	var phase := omega*float(session.tick-int(force_spec[2]))
	var offset := Vector2(0.0,force_spec[0]*sin(phase))
	var velocity := Vector2(0.0,force_spec[0]*omega*cos(phase)/DT)
	for index: int in parts.size():
		var rid: RID = parts[index].get_rid()
		var pose: Transform2D = force_ref[index]
		PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM,Transform2D(pose.get_rotation(),pose.origin+offset))
		PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,velocity)
		PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,0.0)


func run() -> void:
	if not check(ClassDB.class_exists("CyberDemoBridge") and ClassDB.class_exists("RapierPhysicsServer2D"),"native and Rapier runtime available"):
		quit(1)
		return
	checked = Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	host = Node2D.new()
	root.add_child(host)
	selected_spray = _env("HYDRO3_SPRAY","full")
	selected_ticks = int(_env("HYDRO3_TICKS","1200"))
	selected_vessel = StringName(_env("HYDRO3_VESSEL","pixelboat_motor"))
	selected_model = _env("HYDRO3_MODEL","wet-surface-v1")
	var start := Vector2(float(_env("HYDRO3_X","168")),float(_env("HYDRO3_Y",str(Scenes.waterline(BASIN)-10))))
	var mass := float(_env("HYDRO3_MASS","1.0"))
	var trim := float(_env("HYDRO3_TRIM","0.0"))
	var drive := _env("HYDRO3_DRIVE","").split(":")
	var kick := _env("HYDRO3_KICK","").split(":")
	var forced := _env("HYDRO4_FORCE","").split(":")
	if forced.size() == 3: force_spec = PackedFloat64Array([float(forced[0]),float(forced[1]),float(forced[2])])
	var density := 0.02
	if not start_boat(mass,start):
		quit(1)
		return
	if not _env("HYDRO4_GAUGE","").is_empty():
		if not check(world.has_method("diagnostic_set_hydro_gauge_offset") and world.diagnostic_set_hydro_gauge_offset(int(_env("HYDRO4_GAUGE","1"))),"lab gauge offset accepted"):
			quit(1)
			return
	var start_water: String = world.get_wave_flow_status().water_quantity
	var hull: RigidBody2D = session._rigs[0]._parts[0]
	var gravity := 156.0
	var previous_energy := NAN
	var started := Time.get_ticks_usec()
	for tick: int in selected_ticks:
		var throttle := 0.0
		if drive.size() == 3 and tick >= int(drive[0]) and tick < int(drive[1]): throttle = float(drive[2])
		if kick.size() == 3 and tick == int(kick[0]):
			PhysicsServer2D.body_apply_central_impulse(hull.get_rid(),Vector2(float(kick[1]),float(kick[2])))
		var action := {"move":Vector2(0,-throttle),"boat":{"pump":false},"effort":1.0}
		var before: Dictionary = session.observation(0)
		if not _timed_step(action):
			break
		var o: Dictionary = session.observation(0)
		var packet: Dictionary = world.workbench_coupling_results()
		var v := Vector2(o.velocity)
		var w := float(o.angular_velocity)
		var v_mid := (v+Vector2(before.velocity))*0.5
		var w_mid := (w+float(before.angular_velocity))*0.5
		var j_total := Vector2.ZERO
		var j_buoy := Vector2.ZERO
		var j_resist := Vector2.ZERO
		var torque := 0.0
		var wet := 0.0
		var t := {"relocations":0,"relocated_quantity":0.0,"lift":0.0,"shift_x":0.0,"distance":0.0,"targets_refused":0,
			"spray_launches":0,"spray_quantity":0.0,"spray_lift":0.0,"spray_energy":0.0}
		var spray_p := Vector2.ZERO
		var disp_applied := Vector2.ZERO
		var disp_excluded := Vector2.ZERO
		var m_total := 0.0
		var unresolved := 0
		for row: Dictionary in packet.rows:
			j_total += Vector2(row.impulse)
			torque += float(row.torque)
			m_total += float(row.mass)
			unresolved += int(row.unresolved)
			var water: Dictionary = row.get("hydromechanics",{})
			j_buoy += Vector2(water.get("buoyancy_impulse",Vector2.ZERO))
			j_resist += Vector2(water.get("resistance_impulse",Vector2.ZERO))
			wet += float(water.get("wet_area",0.0))
			var mt: Dictionary = row.get("mask_transport",{})
			for key: String in t.keys(): t[key] += mt.get(key,0)
			spray_p += Vector2(mt.get("spray_momentum",Vector2.ZERO))
			disp_applied += Vector2(mt.get("displacement_applied",Vector2.ZERO))
			disp_excluded += Vector2(mt.get("displacement_excluded",Vector2.ZERO))
		var cancel_gain := float(_env("HYDRO4_CANCEL","0"))
		if cancel_gain > 0.0:
			_cancel_update(Vector2(o.position).y,v.y,j_buoy.y/DT)
			cancel_last = 0.0
			if cancel_steps > 120 and cancel_theta.y > 0.0:
				var rig_mass := 0.0
				for row: Dictionary in packet.rows: rig_mass += float(row.mass)
				var impulse := -cancel_gain*cancel_theta.y*v.y*DT
				impulse = clampf(impulse,-0.5*rig_mass*absf(v.y),0.5*rig_mass*absf(v.y))
				PhysicsServer2D.body_apply_central_impulse(hull.get_rid(),Vector2(0.0,impulse))
				cancel_last = impulse
		var inertia := float(PhysicsServer2D.body_get_param(hull.get_rid(),PhysicsServer2D.BODY_PARAM_INERTIA))
		var hull_mass := float(PhysicsServer2D.body_get_param(hull.get_rid(),PhysicsServer2D.BODY_PARAM_MASS))
		var pos := Vector2(o.position)
		var energy := 0.5*hull_mass*v.length_squared()+0.5*inertia*w*w-hull_mass*gravity*pos.y*float(session._rigs[0].pixelboat_state().get("gravity_multiplier",1.0))
		var water_moment := {"quantity":0.0,"y_moment":0.0}
		if tick % 2 == 0 and world.has_method("diagnostic_water_moment"):
			water_moment = world.diagnostic_water_moment(Rect2i(0,0,BASIN.x,BASIN.y))
		var gauges := []
		if tick % 4 == 0:
			var cells: PackedByteArray = world.get_cells()
			for column: int in GAUGES: gauges.append(_surface(cells,column))
		probe_rows.append([session.tick,pos.x,pos.y,float(o.rotation),v.x,v.y,w,
			j_total.x,j_total.y,torque,j_buoy.x,j_buoy.y,j_resist.x,j_resist.y,disp_applied.x,disp_applied.y,disp_excluded.x,disp_excluded.y,
			int(t.relocations),float(t.relocated_quantity),float(t.lift),float(t.shift_x),float(t.distance),int(t.targets_refused),
			int(t.spray_launches),float(t.spray_quantity),float(t.spray_lift),float(t.spray_energy),spray_p.x,spray_p.y,
			wet,unresolved,j_total.dot(v_mid)+torque*w_mid,j_buoy.dot(v_mid),j_resist.dot(v_mid),disp_applied.dot(v_mid),
			density*gravity*float(t.lift),density*gravity*float(t.spray_lift)+density*float(t.spray_energy)*3600.0,
			energy if is_finite(energy) else 0.0,hull_mass,inertia,
			probe_stage.rapier_controller,probe_stage.pack,probe_stage.coupling_prepare,probe_stage.native_tick,probe_stage.apply_response,probe_stage.bridge_complete,probe_stage.total,
			gauges,float(water_moment.get("quantity",0.0)),float(water_moment.get("y_moment",0.0))])
		previous_energy = energy
	var columns := ["tick","x","y","rotation","vx","vy","w","jx","jy","torque","buoy_x","buoy_y","resist_x","resist_y",
		"disp_applied_x","disp_applied_y","disp_excluded_x","disp_excluded_y","relocations","relocated_quantity","lift","shift_x","distance","targets_refused",
		"spray_launches","spray_quantity","spray_lift","spray_energy","spray_px","spray_py","wet_area","unresolved",
		"work_total","work_buoyancy","work_resistance","work_displacement","water_pe_relocation","water_energy_spray",
		"hull_energy","hull_mass","inertia","us_rapier_controller","us_pack","us_coupling_prepare","us_native_tick","us_apply_response","us_bridge_complete","us_total","gauges","water_quantity","water_y_moment"]
	var result := {"schema":"hydromechanics-003-mask-transport-probe-v1","vessel":str(selected_vessel),"model":selected_model,
		"ticks":session.tick,"start":[start.x,start.y],"mass":mass,"trim":trim,"drive":_env("HYDRO3_DRIVE",""),"kick":_env("HYDRO3_KICK",""),
		"calm":_env("HYDRO3_CALM",""),"force":_env("HYDRO4_FORCE",""),"relocate":_env("HYDRO4_RELOCATE","1"),"delay":_env("HYDRO4_DELAY","0"),"cancel":_env("HYDRO4_CANCEL","0"),"gauge":_env("HYDRO4_GAUGE","1"),"calm_pitch":_env("HYDRO3_CALM_PITCH",""),"thrust_pitch":_env("HYDRO3_THRUST_PITCH",""),
		"water_start":start_water,"water_end":world.get_wave_flow_status().water_quantity,"water_status":world.get_wave_flow_status(),
		"elapsed_usec":Time.get_ticks_usec()-started,"physical_hash":world.get_physical_state_hash() if world.has_method("get_physical_state_hash") else "",
		"density":density,"gravity":gravity,"columns":columns,"rows":probe_rows,"checks":checks,"failures":failures,
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+("cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"))}
	var output := _env("HYDRO3_OUTPUT","")
	if not output.is_empty():
		var file := FileAccess.open(output,FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(plain(result)))
			file.close()
	print("HYDRO3_PROBE ",JSON.stringify({"vessel":result.vessel,"model":result.model,"ticks":result.ticks,"water_equal":start_water==result.water_end,
		"hash":result.physical_hash,"failures":failures,"elapsed_ms":result.elapsed_usec/1000}))
	if session != null:
		session.close()
		session.free()
	host.free()
	quit(1 if failures else 0)
