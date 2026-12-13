extends "res://tests/test_pixelboats_renaissance_mechanics.gd"
const BoatKeys=preload("res://scripts/pixelboats_input.gd")
const CRUISE_EXTENT:=Vector2i(1024,256)
var cruise_trials: Array=[]

func actor(mass: float=1.0,position: Vector2=Vector2(104,86),angle: float=0.0) -> Dictionary:
	var value:=super.actor(mass,position,angle)
	value.canvas_extent=CRUISE_EXTENT
	return value

func prepare(sample: Dictionary,wave: bool=true) -> bool:
	var generic:=PackedFloat32Array()
	for member: Dictionary in sample.bodies:
		var offset: int=(int(member.first_proxy)-1)*17
		var values: PackedFloat64Array=sample.states
		generic.append_array(PackedFloat32Array([member.id,values[offset+12],values[offset+13],values[offset+3],values[offset+4],values[offset+5],values[offset+6],values[offset+7],values[offset+8],values[offset+9],values[offset+10]]))
	var options: Dictionary={"workbench_extent":CRUISE_EXTENT,"workbench_response":"LA-SELECTIVE","workbench_sample":sample,
		"region":PackedInt32Array([0,0,CRUISE_EXTENT.x,CRUISE_EXTENT.y]),"intent":"exploratory","definition_hash":checked.hash,
		"initial_bodies":generic,"workbench_worker_threads":1,"workbench_wave_flow":wave}
	var cells:=PackedInt32Array([0,252,1024,4,1,0,0,4,252,1,1020,0,4,252,1,4,96,1016,156,3])
	var token: int=bridge.prepare_liquid_world(world,cells,checked.transport.packed,PackedInt32Array(checked.definition.water_semantics),PackedInt32Array(),bridge.default_liquid_policy(),options)
	return token>0 and bridge.commit_liquid_world(world,token)

func trial(label: String,pilot: bool,cadence: int) -> void:
	if not start_boat() or not steps(180): return
	var initial: Dictionary=session.observation(0)
	var physical_start: int=session.bridge.manual_step_count()
	var samples: Array=[]
	var velocities: Array[float]=[]
	var action: Dictionary={}
	var steady_start:=Vector2.ZERO
	var end: Dictionary=initial
	var completed: int=0
	var progress_tick: int=0
	var progress_x: float=initial.position.x
	var recovery_until: int=-1
	var wet_total: float=0.0
	for index: int in 1500:
		var state: Dictionary=session.observation(0)
		if index%cadence==0:
			var keys: Dictionary={KEY_W:true}
			if pilot:
				if index-progress_tick>=180:
					if state.position.x-progress_x<12.0: recovery_until=index+120
					progress_tick=index
					progress_x=state.position.x
				var heading: float=wrapf(float(state.rotation),-PI,PI)+0.18*float(state.angular_velocity)
				keys.merge({KEY_A:heading>0.045,KEY_D:heading< -0.045,KEY_SHIFT:true,KEY_SPACE:index<recovery_until,KEY_F:index%180<2})
			action=BoatKeys.from_state(keys)
		if index==300: steady_start=state.position
		if not real_step(action): return
		completed=index+1
		end=session.observation(0)
		if index>=300:
			velocities.append(float(end.velocity.x))
			wet_total+=float(end.boat.wetness)
		if index%60==0:
			samples.append({"seconds":completed*DT,"position":end.position,"velocity":end.velocity,"angle":end.rotation,"omega":end.angular_velocity,"wetness":end.boat.wetness})
		if end.position.x>CRUISE_EXTENT.x-100: break
	if not check(completed>=600,"cruise trial retains at least five seconds after the transient"): return
	check(session.bridge.manual_step_count()-physical_start==completed,"every measured cruise tick advances actual Rapier physics")
	check(end.position.x<CRUISE_EXTENT.x-64,"trial ends before the finite basin wall")
	velocities.sort()
	var steady_seconds: float=(completed-300)*DT
	var result: Dictionary={"trial":label,"cadence_ticks":cadence,"steps":completed,"start":initial.position,"end":end.position,
		"elapsed_simulated_seconds":completed*DT,"mean_progress_speed":(end.position.x-initial.position.x)/(completed*DT),
		"steady_progress_speed":(end.position.x-steady_start.x)/steady_seconds,"steady_seconds":steady_seconds,
		"steady_vx_p10":velocities[int(velocities.size()*0.1)],"steady_vx_p50":velocities[int(velocities.size()*0.5)],
		"steady_vx_p90":velocities[int(velocities.size()*0.9)],"steady_mean_propulsor_wetness":wet_total/velocities.size(),"samples":samples}
	result["physical_steps"]=session.bridge.manual_step_count()-physical_start
	result["calm_400s_budget_supported"]=float(result.steady_progress_speed)>=19.5 and float(result.mean_progress_speed)>=19.5
	cruise_trials.append(result)

func cruise_input_witnesses() -> void:
	var diagonal: Dictionary=BoatKeys.from_state({KEY_W:true,KEY_D:true})
	check(diagonal.move==Vector2(1,-1),"keyboard thrust and steering remain independent axes")
	check(BoatKeys.from_state({KEY_UP:true,KEY_LEFT:true}).move==Vector2(-1,-1),"arrow-key controls retain full independent axes")
	var base: Dictionary={"move":Vector2(0.3,-0.4),"primary":true,"secondary":true,"auxiliary":true}
	var copied: Dictionary=base.duplicate(true)
	var analogue: Dictionary=BoatKeys.from_state({},base)
	check(analogue.move==base.move and base==copied,"unclaimed analogue/base movement is preserved without mutation")
	check(analogue.boat.unweight and analogue.boat.brace and analogue.boat.drogue,"gamepad capability mapping is preserved")
	check(BoatKeys.from_state({KEY_W:true},base).move==Vector2(0.3,-1),"keyboard thrust preserves unclaimed analogue steering")
	check(BoatKeys.from_state({KEY_D:true},base).move==Vector2(1,-0.4),"keyboard steering preserves unclaimed analogue thrust")
	check(BoatKeys.from_state({KEY_W:true,KEY_S:true,KEY_A:true,KEY_D:true},base).move==Vector2.ZERO,"opposing digital commands cancel their claimed axes")
	var admitted: Dictionary=Session.normalized_action(diagonal,true)
	check(admitted.move==Vector2(1,-1),"actual boat admission retains full thrust during torque steering")
	check(is_equal_approx(Vector2(Session.normalized_action({"move":Vector2(1,-1)}).move).length(),1.0),"ordinary nonboat movement retains radial normalization")
	check(is_equal_approx(Vector2(Session.normalized_flight_action({"move":Vector2(1,-1)}).move).length(),1.0),"existing flight input contract is unchanged")
	check(Session.normalized_action({"move":[4,-3]},true).move==Vector2(1,-1),"boat admission bounds both axes independently")
	check(Session.normalized_action({"move":Vector2(NAN,0)},true).is_empty(),"nonfinite boat movement is refused")
	var controller:=BoatController.new()
	check(controller.configure(Boat.boat_defaults()),"real boat force controller configures")
	var forward: Dictionary={}
	for tick: int in 60: forward=controller.advance(Session.normalized_action(BoatKeys.from_state({KEY_W:true}),true),0.0,Vector2(-26,8),1.0,DT)
	var steering: Dictionary=controller.advance(admitted,0.0,Vector2(-26,8),1.0,DT)
	check(steering.force==forward.force and Vector2(steering.force).x>200.0,"steering no longer reduces actual requested wet thrust")
	check(float(steering.steering_torque)==3200.0,"full keyboard steering still applies the configured independent torque")

func run() -> void:
	cruise_input_witnesses()
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	host=Node2D.new()
	root.add_child(host)
	if failures==0: trial("normal_W",false,1)
	if failures==0: trial("principal_pilot_60Hz",true,1)
	if failures==0: trial("principal_pilot_15Hz",true,4)
	check(cruise_trials.size()==3,"all three real runtime cruise trials completed")
	var pilot_budget: bool=cruise_trials.size()>1 and bool(cruise_trials[1].calm_400s_budget_supported)
	var require_budget: bool="--require-pilot-budget" in OS.get_cmdline_user_args()
	if require_budget: check(pilot_budget,"principal pilot meets the 19.5-cell/s necessary calm-water journey budget")
	if session!=null:
		session.close()
		session.free()
	host.free()
	var result: Dictionary={"suite":"pixelboats_cruise","passed":failures==0,"checks":checks,"failures":failures,
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"world_height":CRUISE_EXTENT.y,"world_width":CRUISE_EXTENT.x,
		"semantic_steps":semantic_steps,"semantic_delta":DT,"settling_steps_per_trial":180,"pilot_budget_required":require_budget,
		"pilot_400s_calm_budget_supported":pilot_budget,"trials":cruise_trials,
		"qualification_scope":"Headless calm-water mechanics and input-cadence witness. No rendered throughput or long-world traversal claim."}
	print("PIXELBOATS_CRUISE_RESULT ",JSON.stringify(plain(result)))
	quit(1 if failures else 0)
