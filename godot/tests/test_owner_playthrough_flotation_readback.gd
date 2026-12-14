extends "res://tests/observe_owner_playthrough_flotation.gd"

# Actual native/Rapier loading, current sample custody and ordinary release
# controls. These verify the readback contract, not graphical flotation quality.
func run() -> void:
	if not check(ClassDB.class_exists("CyberDemoBridge") and ClassDB.class_exists("RapierPhysicsServer2D"),"native and Rapier runtime available"):
		quit(1)
		return
	checked = Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	host = Node2D.new()
	root.add_child(host)
	selected_spray = "full"
	if start_boat(1.0,Vector2(168,Scenes.waterline(BASIN)-10)):
		var rig: Variant = session._rigs[0]
		check(not bool(rig.pixelboat_state().flotation.available),"unsampled launch does not claim measured flotation")
		var water: String = world.get_wave_flow_status().water_quantity
		for tick: int in 60:
			if not step_action({"move":Vector2.ZERO,"boat":{},"effort":1.0}): break
		var initial: Dictionary = rig.pixelboat_state()
		var measured: Dictionary = initial.flotation
		check(bool(measured.available) and int(measured.observed_parts)==5,"current hull and all four attached equipment bodies are observed")
		check(is_equal_approx(float(measured.full_displacement_area),555.0) and is_equal_approx(float(measured.full_displacement_mass),11.1),"capacity includes actual compound hull and attached geometry")
		check(absf(float(initial.attached_mass)-5.37)<0.00001 and absf(float(measured.effective_weight)-837.72)<0.001,"whole-assembly weight includes separately owned equipment mass")
		check(is_equal_approx(float(measured.coupled_delta),session.bridge.fixed_delta()) and is_equal_approx(float(measured.fluid_gravity),156.0),"force conversion uses the actual coupled interval and fluid gravity")
		check(absf(float(measured.hull_length)-49.0)<0.001 and absf(float(measured.hull_depth)-12.0)<0.001 \
			and absf(float(measured.hull_mean_draft)*float(measured.hull_length)-float(rig._hydro_observation.wet_area))<0.001,
			"mean draft observes the actual hull alone, with native dimensions and wet area")
		var summed := Vector2.ZERO
		for row: Dictionary in world.workbench_coupling_results().rows:
			summed += Vector2(row.hydromechanics.buoyancy_impulse)/DT
		check(Vector2(measured.buoyancy_force).distance_to(summed)<0.001,"displayed lift sums actual native per-body receipts")
		var recorder: RefCounted = preload("res://scripts/pixelboats_lab.gd").new()
		recorder.observe(initial,{"physics_tick":session.tick,"native_tick":world.get_tick_index(),"physics_delta":DT})
		var recorded: Dictionary = recorder.snapshot().history[0]
		check(is_equal_approx(float(recorded.full_displacement_mass),11.1) and is_equal_approx(float(recorded.coupled_delta),DT) and is_equal_approx(float(recorded.hull_mean_draft),float(measured.hull_mean_draft)),"session history retains full-assembly capacity, measured hull draft and actual timestep")
		check(is_equal_approx(float(recorded.assembly_buoyancy_force_y),Vector2(measured.buoyancy_force).y) and is_equal_approx(float(recorded.assembly_com_x),Vector2(initial.assembly_center_of_mass).x),"history retains measured whole-assembly lift and COM")
		var csv_path := "user://owner-flotation-readback.csv"
		check(recorder.export_csv(csv_path) and FileAccess.get_file_as_string(csv_path).contains("required_submerged_fraction") and FileAccess.get_file_as_string(csv_path).contains("hull_mean_draft"),"ordinary CSV export includes flotation diagnosis and measured draft")
		var native_hash: String = world.get_physical_state_hash()
		var observation: Dictionary = session.observation(0).duplicate(true)
		check(rig.pixelboat_state()==initial and native_hash==world.get_physical_state_hash() and observation==session.observation(0),"repeated diagnostic reads do not change Water, motion or control state")
		for tick: int in 30:
			if not step_action({"move":Vector2.ZERO,"boat":{"pump":true},"effort":1.0}): break
		var pumped: Dictionary = rig.pixelboat_state()
		check(is_equal_approx(float(pumped.gravity_multiplier),2.5) and is_equal_approx(float(pumped.attached_mass),float(initial.attached_mass)),"ordinary Pump changes weight without inventing inertial mass")
		check(bool(pumped.flotation.overloaded) and float(pumped.flotation.required_submerged_fraction)>1.0 and float(pumped.flotation.full_buoyancy_reserve)<0.0,"Pump overload is explicit when full displaced Water cannot support effective weight")
		check(is_equal_approx(float(pumped.flotation.full_buoyancy_force),float(measured.full_buoyancy_force)),"Pump leaves fluid gravity and full hydrostatic capacity unchanged")
		for tick: int in 30:
			if not step_action({"move":Vector2.ZERO,"boat":{},"effort":1.0}): break
		check(not bool(rig.pixelboat_state().flotation.overloaded),"intentional Pump release restores the measured flotation reserve")
		if step_action({"move":Vector2.ZERO,"boat":{"drop":true},"effort":1.0}):
			var released: Dictionary = rig.pixelboat_state()
			check(int(released.payload_count)==1 and int(released.flotation.attached_parts)==4,"ordinary payload release removes its physical body from assembly accounting")
			check(absf(float(released.attached_mass)-4.87)<0.00001 and is_equal_approx(float(released.flotation.full_displacement_area),539.0),"released mass and displacement leave together; detached body's hydro is not counted twice")
		check(world.get_wave_flow_status().water_quantity==water,"diagnostic and control sequence conserves closed native Water")
		print("OWNER_FLOTATION_READBACK ",JSON.stringify(plain({"initial":initial,"pumped":pumped,"released":rig.pixelboat_state()})))
	if session != null:
		session.close()
		session.free()
	host.free()
	print("OWNER_PLAYTHROUGH_FLOTATION_READBACK ",JSON.stringify({"checks":checks,"failures":failures,"ok":failures==0}))
	quit(1 if failures else 0)
