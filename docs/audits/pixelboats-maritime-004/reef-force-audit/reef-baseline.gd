extends "res://tests/test_pixelboats_large_world.gd"

var force_samples: Array=[]
var previous_momentum:=Vector2.ZERO
var force_sums: Dictionary={}
var force_count: int=0

func assembly_momentum() -> Vector2:
	var value:=Vector2.ZERO
	for part: RigidBody2D in host.physical_actor_session._rigs[0]._parts:
		value+=part.mass*Vector2(PhysicsServer2D.body_get_state(part.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY))
	return value

func traverse() -> void:
	first_x=float(ui.body_state(1).position.x)
	furthest_x=first_x
	start_native=native_tick();start_physical=physical_tick();begun_usec=Time.get_ticks_usec()
	initial_counts=counts();initial_memory=memory()
	var last_tick:=physical_tick()
	var last_report:=Time.get_ticks_msec()
	previous_momentum=assembly_momentum()
	force_sums={"velocity_x":0.0,"propulsion_x":0.0,"kick_x":0.0,"native_x":0.0,"momentum_rate_x":0.0,"residual_x":0.0,"wetness":0.0,"hull_resistance_x":0.0,"gear_resistance_x":0.0}
	while Time.get_ticks_msec()<started_ms+WALL_LIMIT_MS and physical_tick()-start_physical<3600:
		var tick:=physical_tick()
		if tick==last_tick:await process_frame;continue
		var delta: float=float(tick-last_tick)/60.0
		check(tick-last_tick==1,"diagnostic observes each real completed Main transaction")
		last_tick=tick
		var state: Dictionary=ui.body_state(1)
		var obs: Dictionary=ui.actor_observation(1)
		var boat: Dictionary=obs.boat
		var p: Vector2=state.position
		furthest_x=maxf(furthest_x,p.x)
		var now_momentum:=assembly_momentum()
		var native_force:=Vector2.ZERO
		var rows: Array=[]
		var parts: Array=host.physical_actor_session._rigs[0]._parts
		var application: Dictionary=host.physical_actor_session.bridge.last_application
		for index: int in range(5):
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
		var momentum_rate: Vector2=(now_momentum-previous_momentum)/delta
		var residual: Vector2=momentum_rate-native_force-prop-kick-gravity
		previous_momentum=now_momentum
		var other_bodies: Array=[]
		for rig_index: int in range(1,host.physical_actor_session._rigs.size()):
			var rig: Variant=host.physical_actor_session._rigs[rig_index]
			for part: RigidBody2D in rig._parts:
				var direct:=PhysicsServer2D.body_get_direct_state(part.get_rid())
				other_bodies.append({"actor":rig_index,"rid":part.get_rid().get_id(),"mass":part.mass,"position":direct.transform.origin,"velocity":direct.linear_velocity})
		var record: Dictionary={"tick":tick,"position":p,"velocity":state.linear_velocity,"angle":state.rotation,"omega":state.angular_velocity,
			"propulsion_force":prop,"kick_force":kick,"momentum_rate":momentum_rate,"native_force":native_force,"residual_force":residual,
			"wetness":boat.wetness,"gravity":gravity,"parts":rows,"others":other_bodies}
		if tick%30==0:force_samples.append(record)
		if tick-start_physical>=2400:
			force_count+=1
			force_sums.velocity_x+=Vector2(state.linear_velocity).x;force_sums.propulsion_x+=prop.x;force_sums.kick_x+=kick.x
			force_sums.native_x+=native_force.x;force_sums.momentum_rate_x+=momentum_rate.x;force_sums.residual_x+=residual.x
			force_sums.wetness+=float(boat.wetness);force_sums.hull_resistance_x+=Vector2(rows[0].resistance_force).x
			for index: int in range(1,5):force_sums.gear_resistance_x+=Vector2(rows[index].resistance_force).x
		if Time.get_ticks_msec()-last_report>=30000:
			print("REEF_FORCE_PROGRESS ",JSON.stringify(Catalog._json_value(record)))
			last_report=Time.get_ticks_msec()
		var heading: float=wrapf(float(state.rotation),-PI,PI)+0.18*float(state.angular_velocity)
		key(KEY_W,true);key(KEY_A,heading>0.045);key(KEY_D,heading< -0.045);key(KEY_SHIFT,true)
		key(KEY_F,(tick-start_physical)%180<2)
		await process_frame
	release_keys()
	final_counts=counts();final_memory=memory()
	if force_count>0:
		for k: String in force_sums:force_sums[k]/=force_count

func finish() -> void:
	release_keys()
	var receipt: Dictionary=Catalog._json_value({"diagnostic":"ordinary-reef-five-body-force-accounting","source":"5aa111e23bc50752e4edd08764562264191a5de7",
		"native_sha256":"3f475ef1d5f5e61a9774adb9247cc066da471919aae0b96e1f4725c0eba7f04d","checks":checks,"failures":failures,
		"counts":initial_counts,"furthest_x":furthest_x,"physical_ticks":physical_tick()-start_physical,"mean_count":force_count,"means":force_sums,"samples":force_samples})
	var file:=FileAccess.open("/tmp/pixelboats-hydro-native/science/reef-main-five-body-cp08.json",FileAccess.WRITE)
	if file!=null:file.store_string(JSON.stringify(receipt,"\t"));file.close()
	receipt.erase("samples")
	print("REEF_FORCE_RESULT ",JSON.stringify(receipt))
	if host!=null:host.queue_free();await process_frame;await process_frame
	quit(0 if failures.is_empty() else 1)
