extends "res://tests/test_pixelboats_large_world.gd"

# Read-only diagnostic around the unchanged Main transaction; no native,
# force, pose, input or ownership path is replaced.
class ReadbackHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool:
		return DisplayServer.get_name()=="headless" or super._actor_window_has_focus()
	func _complete_physics_callback(delta: float,single_step: bool,snapshot: CyberSimulationSnapshot) -> void:
		var tree: Variant=get_tree()
		var active: bool=tree.recording and physical_actor_session!=null
		var tick: int=physical_actor_session.tick if active else -1
		var before: Vector2=tree.assembly_momentum() if active else Vector2.ZERO
		super._complete_physics_callback(delta,single_step,snapshot)
		if active and physical_actor_session!=null and physical_actor_session.tick>tick:
			tree.capture_completed(tick,before,snapshot)
	func _process(delta: float) -> void:
		super._process(delta)
		if get_tree().recording:get_tree().capture_water_snapshot(latest_snapshot)

var recording: bool=false
var force_samples: Array=[]
var force_sums: Dictionary={}
var force_count: int=0
var completed_count: int=0
var water_initial: int=-1
var water_count: int=0
var water_last_serial: int=-1
var water_records: Array=[]
var last_capture: Dictionary={}

func assembly_momentum() -> Vector2:
	var value:=Vector2.ZERO
	for part: RigidBody2D in host.physical_actor_session._rigs[0]._parts:
		value+=part.mass*Vector2(PhysicsServer2D.body_get_state(part.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY))
	return value

func capture_water_snapshot(snapshot: CyberSimulationSnapshot) -> void:
	if snapshot==null or snapshot.serial==water_last_serial:return
	var context: Dictionary=snapshot.lab_context
	if not context.has("water_spray") or not context.has("workbench_gcr"):return
	var packet: Dictionary=context.workbench_gcr
	if not bool(packet.get("valid",false)):return
	water_last_serial=snapshot.serial
	var seen: Dictionary={}
	var internal: int=0
	for row: Dictionary in packet.rows:
		if row.has("flooding"):
			var f: Dictionary=row.flooding
			if not seen.has(f.instance_id):internal+=int(f.quantity);seen[f.instance_id]=true
	var outside: Dictionary=context.water_spray.water
	var total: int=int(outside.total)+internal
	if water_initial<0:water_initial=total
	check(total==water_initial,"matched native snapshot conserves all exterior, parcel and two vessel reservoirs")
	check(seen.size()==2,"native Water ledger retains both original vessel owners")
	water_count+=1
	if water_count%60==1:water_records.append({"serial":snapshot.serial,"tick":snapshot.tick_index,"external":outside,"internal":internal,"total":total,"owners":seen.keys()})

func capture_completed(before_tick: int,before_momentum: Vector2,snapshot: CyberSimulationSnapshot) -> void:
	var tick: int=host.physical_actor_session.tick
	check(tick==before_tick+1,"each readback wraps exactly one ordinary completed Main step")
	completed_count+=1
	var state: Dictionary=ui.body_state(1)
	var obs: Dictionary=ui.actor_observation(1)
	var boat: Dictionary=obs.boat
	var p: Vector2=state.position
	furthest_x=maxf(furthest_x,p.x)
	var native_force:=Vector2.ZERO
	var rows: Array=[]
	var application: Dictionary=host.physical_actor_session.bridge.last_application
	var raw_rows: Array=snapshot.lab_context.workbench_gcr.rows
	var parts: Array=host.physical_actor_session._rigs[0]._parts
	for index: int in 5:
		var part: RigidBody2D=parts[index]
		var action: Dictionary=application.bodies[index]
		var hydro: Dictionary=action.get("hydromechanics",{})
		var direct:=PhysicsServer2D.body_get_direct_state(part.get_rid())
		var contacts: Array=[]
		for contact: int in direct.get_contact_count():
			contacts.append({"rid":direct.get_contact_collider(contact).get_id(),"collider_id":direct.get_contact_collider_id(contact),"impulse":direct.get_contact_impulse(contact)})
		var applied: Vector2=Vector2(action.get("impulse",Vector2.ZERO))*60.0
		native_force+=applied
		rows.append({"part":index,"rid":part.get_rid().get_id(),"mass":part.mass,"position":direct.transform.origin,"velocity":direct.linear_velocity,
			"contacts":contacts,"applied_force":applied,"hydro_force":Vector2(hydro.get("impulse",Vector2.ZERO))*60.0,
			"resistance_force":Vector2(hydro.get("resistance_impulse",Vector2.ZERO))*60.0,"mean_flow":hydro.get("mean_flow",Vector2.ZERO),
			"model":hydro.get("model","missing"),"wet_area":hydro.get("wet_area",0.0),"area":hydro.get("area",0.0),"age":action.get("age",-1),
			"refusal":action.get("refusal",""),"correction":action.get("correction",Vector2.ZERO)})
	var prop: Vector2=boat.force
	var kick: Vector2=Vector2(boat.get("last_kick",Vector2.ZERO))*60.0
	var gravity:=Vector2(0,float(boat.attached_mass)*156.0)
	var momentum_rate: Vector2=(assembly_momentum()-before_momentum)*60.0
	var residual: Vector2=momentum_rate-native_force-prop-kick-gravity
	var others: Array=[]
	var slot: int=5
	for rig_index: int in range(1,host.physical_actor_session._rigs.size()):
		var rig: Variant=host.physical_actor_session._rigs[rig_index]
		for part: RigidBody2D in rig._parts:
			var direct:=PhysicsServer2D.body_get_direct_state(part.get_rid())
			var row: Dictionary=raw_rows[slot]
			others.append({"actor":rig_index,"rid":part.get_rid().get_id(),"mass":part.mass,"position":direct.transform.origin,"velocity":direct.linear_velocity,
				"contacts":direct.get_contact_count(),"native_force":Vector2(row.impulse)*60.0,"hydro":row.get("hydromechanics",{}),"flooding":row.get("flooding",{})})
			slot+=1
	last_capture={"tick":tick,"position":p,"velocity":state.linear_velocity,"angle":state.rotation,"omega":state.angular_velocity,
		"propulsion_force":prop,"kick_force":kick,"momentum_rate":momentum_rate,"native_force":native_force,"residual_force":residual,
		"wetness":boat.wetness,"gravity":gravity,"parts":rows,"others":others}
	if tick%30==0:force_samples.append(last_capture)
	if tick-start_physical>=2400:
		force_count+=1
		force_sums.velocity_x+=Vector2(state.linear_velocity).x;force_sums.propulsion_x+=prop.x;force_sums.kick_x+=kick.x
		force_sums.native_x+=native_force.x;force_sums.momentum_rate_x+=momentum_rate.x;force_sums.residual_x+=residual.x
		force_sums.wetness+=float(boat.wetness);force_sums.hull_resistance_x+=Vector2(rows[0].resistance_force).x
		for index: int in range(1,5):force_sums.gear_resistance_x+=Vector2(rows[index].resistance_force).x
		for row: Dictionary in rows:
			force_sums.contact_count+=row.contacts.size()

func traverse() -> void:
	first_x=float(ui.body_state(1).position.x);furthest_x=first_x
	start_native=native_tick();start_physical=physical_tick();begun_usec=Time.get_ticks_usec()
	initial_counts=counts();initial_memory=memory()
	force_sums={"velocity_x":0.0,"propulsion_x":0.0,"kick_x":0.0,"native_x":0.0,"momentum_rate_x":0.0,"residual_x":0.0,"wetness":0.0,"hull_resistance_x":0.0,"gear_resistance_x":0.0,"contact_count":0.0}
	recording=true
	var last_tick:=physical_tick()
	var last_report:=Time.get_ticks_msec()
	var progress_tick:=last_tick
	var progress_x:=first_x
	var recovery_until: int=-1
	while Time.get_ticks_msec()<started_ms+WALL_LIMIT_MS and physical_tick()-start_physical<3600:
		var tick:=physical_tick()
		if tick==last_tick:await process_frame;continue
		last_tick=tick
		var state: Dictionary=ui.body_state(1)
		if tick-progress_tick>=180:
			if Vector2(state.position).x-progress_x<12.0:recovery_until=tick+120
			progress_tick=tick;progress_x=Vector2(state.position).x
		var heading: float=wrapf(float(state.rotation),-PI,PI)+0.18*float(state.angular_velocity)
		key(KEY_W,true);key(KEY_A,heading>0.045);key(KEY_D,heading< -0.045);key(KEY_SHIFT,true)
		key(KEY_SPACE,tick<recovery_until);key(KEY_F,(tick-start_physical)%180<2)
		if Time.get_ticks_msec()-last_report>=30000:
			print("REEF_CORRECTED_PROGRESS ",JSON.stringify({"tick":tick,"position":state.position,"velocity":state.linear_velocity,"water_checks":water_count}))
			last_report=Time.get_ticks_msec()
		await process_frame
	recording=false;release_keys()
	final_counts=counts();final_memory=memory()
	check(initial_counts==final_counts and final_counts.actors==3 and final_counts.bodies==11 and final_counts.joints==16,"all original actors, bodies and constraints retained")
	check(completed_count>=3600,"at least3600 real completed Main physical transactions")
	check(water_count>100,"matched all-owner Water population recorded")
	if force_count>0:
		for k: String in force_sums:force_sums[k]/=force_count

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var index: int = args.find("--expedition")
	if index>=0:
		if not check(index+1<args.size() and args.count("--expedition")==1 and Config.EXPEDITIONS.has(args[index+1]),"explicit valid expedition request"):
			finish()
			return
		expedition_route=args[index+1]
		expedition_model=StringName(Config.EXPEDITIONS[expedition_route])
	root.size=Vector2i(1920,1080)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start","mechanical_basin")
	host=load("res://main.tscn").instantiate()
	host.set_script(ReadbackHost)
	# Qualification may compare the same complete scene under an explicit
	# execution count. Production admission and all physical thresholds remain
	# unchanged; omission exercises the ordinary scenario selection.
	var worker_comparison := OS.get_environment("CYBERSAND_PIXELBOATS_QUALIFICATION_WORKERS")
	if not worker_comparison.is_empty():
		if not check(worker_comparison in ["1","4"],"explicit supported worker comparison"):
			await finish()
			return
		host.workbench_water_options["workbench_worker_threads"] = int(worker_comparison)
	root.add_child(host)
	if not await until(func() -> bool: return host.shared_workbench!=null,"ordinary Workbench startup"):
		finish()
		return
	ui=host.shared_workbench
	host.world_view.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton: paint_events+=1)
	if not await until(installed,"compact baseline acknowledged"):
		finish()
		return
	var settings := Config.defaults(expedition_route)
	settings.enabled=false
	var selected: bool = ui.pixelboats.load_scene(expedition_route,settings,Vector2i(WIDTH,HEIGHT),expedition_model if expedition_route!="long_coast" else &"")
	if not check(selected,"principal "+expedition_route+" selected through normal UI / "+str(ui.message)):
		finish()
		return
	if not await until(installed,"principal world and physical roster acknowledged",180000):
		finish()
		return
	check(host.world_extent==Vector2i(WIDTH,HEIGHT),"actual owner principal dimensions")
	check(ui.pilot_id()==1,"actual human pilot selected")
	if not check(str(ui.actor(ui.applied,1).get("model",""))==str(expedition_model),"exact requested expedition vessel admitted"):
		finish()
		return
	check(host.paused,"new world starts paused")
	if await paint_far_edge():
		release_keys()
		if check(ui.toggle_pause(),"normal Play starts both owners"):
			# Pause/authoring revokes the input lease. Let the ordinary publisher
			# observe neutral before holding pilot controls, as a user must.
			neutral_input_rearmed=await until(func() -> bool: return not host._actor_input_rearm and physical_tick()>0,
				"normal keyboard publisher rearms from released controls",30000)
			if neutral_input_rearmed: await traverse()
	finish()

func finish() -> void:
	recording=false;release_keys()
	var receipt: Dictionary=Catalog._json_value({"diagnostic":"ordinary-reef-five-body-force-accounting-with-actual-completion-readback",
		"source":"45f7b91278fd5c17d88c920fef58ca43be01e483","tree":"56c8c72cbf9216d026dc4bf08805d897369111df",
		"native_sha256":"3f475ef1d5f5e61a9774adb9247cc066da471919aae0b96e1f4725c0eba7f04d","checks":checks,"failures":failures,
		"counts":initial_counts,"furthest_x":furthest_x,"physical_ticks":physical_tick()-start_physical,"completed_count":completed_count,
		"water_checks":water_count,"water_records":water_records,"mean_count":force_count,"means":force_sums,"samples":force_samples})
	var file:=FileAccess.open("/tmp/pixelboats-hydro-native/science/reef-main-corrected-cp10.json",FileAccess.WRITE)
	if file!=null:file.store_string(JSON.stringify(receipt,"\t"));file.close()
	receipt.erase("samples");receipt.erase("water_records")
	print("REEF_CORRECTED_RESULT ",JSON.stringify(receipt))
	if host!=null:host.queue_free();await process_frame;await process_frame
	quit(0 if failures.is_empty() else 1)
