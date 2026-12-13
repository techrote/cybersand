extends SceneTree
const Runtime=preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Settings=preload("res://scripts/pixeltanks/pixeltanks_water_settings.gd")
var checks: int=0
var failures: Array[String]=[]
var runs: Array[Dictionary]=[]

func _initialize() -> void: call_deferred("_run")
func check(value: bool, message: String) -> void:
	checks+=1
	if not value:
		failures.append(message)
		printerr("PIXELTANKS_WATER_COUPLING_FAIL: "+message)

func _run() -> void:
	var began: int=Time.get_ticks_usec()
	for index: int in [0,1,6]:
		var started: int=Time.get_ticks_usec()
		var runtime: Node=Runtime.new()
		root.add_child(runtime)
		check(runtime.configure({"vehicle":"amphibian","architecture":"sampled","environment":"amphibious",
			"extent":Vector2i(1024,512),"workers":1,"water":Settings.profile(index)}),"profile %d configures original Amphibious Transition Laboratory" % index)
		if not runtime.active():
			runtime.free()
			continue
		var initial: Dictionary=runtime.world.get_wave_flow_status()
		var first_wet: int=-1
		var wet_turns: int=0
		var thrust_turns: int=0
		var supported_float_turns: int=0
		var partial_turns: int=0
		var native_ms: float=0.0
		var physics_ms: float=0.0
		var coupled_ms: float=0.0
		var finite: bool=true
		var dry_thrust_peak: float=0.0
		var state: Dictionary={}
		for turn: int in range(1500):
			var before: int=runtime.tick
			runtime.step({} if turn<180 else {"drive":1.0},true)
			if runtime.failed or runtime.tick!=before+1: break
			state=runtime.observation()
			var vehicle: Dictionary=state.vehicle
			var fluid: Dictionary=vehicle.get("water",{})
			var wet_area: float=float(fluid.get("wet_area",0.0))
			var wetness: float=float(fluid.get("propulsor_wetness",0.0))
			var thrust: float=float(fluid.get("thrust_force",0.0))
			finite=finite and Vector2(vehicle.position).is_finite() and Vector2(vehicle.linear_velocity).is_finite() and is_finite(float(vehicle.angular_velocity))
			if wet_area>0.01:
				wet_turns+=1
				if first_wet<0: first_wet=runtime.tick
				if wet_area<float(fluid.get("area",0.0))-0.01: partial_turns+=1
				if int(vehicle.contact_count)==0 and Vector2(fluid.get("buoyancy_impulse",Vector2.ZERO)).y<0 and absf(Vector2(vehicle.linear_velocity).y)<5.0:
					supported_float_turns+=1
			if absf(thrust)>0.001: thrust_turns+=1
			if wetness<=0.0: dry_thrust_peak=maxf(dry_thrust_peak,absf(thrust))
			native_ms+=float(state.native_ms)
			physics_ms+=float(state.physics_ms)
			coupled_ms+=float(state.step_ms)
		var final: Dictionary=runtime.world.get_wave_flow_status()
		check(not runtime.failed and runtime.tick==1500 and int(runtime.world.get_tick_index())==1500,"profile %d completes actual coupled native/Rapier turns: %s" % [index,runtime.last_error])
		check(finite,"profile %d keeps physical pose and velocity finite" % index)
		check(first_wet>0 and wet_turns>=60 and partial_turns>=30,"profile %d enters real native Water progressively" % index)
		check(thrust_turns>=60 and dry_thrust_peak<0.0001,"profile %d propulsion follows the actual wet native probe" % index)
		check(str(initial.water_quantity)==str(final.water_quantity),"profile %d conserves all native Water including parcels" % index)
		runs.append({"profile":index,"name":Settings.Shared.WATER_PROFILES[index][0],"native_ticks":runtime.world.get_tick_index(),
			"first_wet_tick":first_wet,"wet_turns":wet_turns,"partial_immersion_turns":partial_turns,"wet_thrust_turns":thrust_turns,
			"supported_float_turns":supported_float_turns,"water_quantity_before":initial.water_quantity,"water_quantity_after":final.water_quantity,
			"position":str(state.get("position",Vector2.ZERO)),"mean_native_ms":native_ms/maxi(1,runtime.tick),
			"mean_rapier_ms":physics_ms/maxi(1,runtime.tick),"mean_coupled_ms":coupled_ms/maxi(1,runtime.tick),
			"elapsed_seconds":(Time.get_ticks_usec()-started)/1000000.0})
		var owner: WeakRef=weakref(runtime.world)
		runtime.close()
		check(owner.get_ref()==null,"profile %d retires wet native owner" % index)
		runtime.free()
	print("PIXELTANKS_CUMULATIVE_WATER_COUPLING "+JSON.stringify({"checks":checks,"failures":failures,"runs":runs,
		"elapsed_seconds":(Time.get_ticks_usec()-began)/1000000.0,
		"scope":"same original vehicle and native course, actual force-driven entry and wet propulsion; solver trajectories may differ; headless simulation cost is not presentation FPS or owner hardware performance"}))
	quit(0 if failures.is_empty() else 1)
