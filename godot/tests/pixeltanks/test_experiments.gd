extends SceneTree
const Runtime = preload("res://scripts/pixeltanks/pixeltanks_runtime.gd")
const Experiments = preload("res://scripts/pixeltanks/pixeltanks_experiments.gd")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var semantic_ticks: int = 0

func _initialize() -> void:
	call_deferred("_run")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("PIXELTANKS_EXPERIMENT_FAIL: "+label)

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	for id: String in Experiments.IDS:
		var preset: Dictionary = Experiments.preset(id)
		var runtime: Node = Runtime.new()
		root.add_child(runtime)
		var prepared: bool = runtime.configure(preset.settings)
		expect(prepared,id+": prescribed World and machine construct")
		if prepared: prepared = Experiments.prepare(runtime,id)
		expect(prepared,id+": bounded initial apparatus prepares: "+runtime.last_error)
		if not prepared:
			runtime.close()
			runtime.free()
			await process_frame
			continue
		var initial: Dictionary = runtime.observation()
		var max_mass: float = float(initial.vehicle.get("chassis_mass",0.0))
		var max_loading: float = 1.0
		var min_loading: float = 1.0
		var max_cargo: int = 0
		var max_tension: float = 0.0
		var attached_ticks: int = 0
		var tether_ticks: int = 0
		var max_contacts: int = 0
		for tick: int in range(Experiments.duration(id)):
			var state: Dictionary = runtime.step(Experiments.input_for(id,tick,runtime.observation()),true)
			if runtime.failed: break
			semantic_ticks += 1
			max_mass = maxf(max_mass,float(state.vehicle.get("chassis_mass",0.0)))
			max_loading = maxf(max_loading,float(state.vehicle.get("effective_gravity_multiplier",1.0)))
			min_loading = minf(min_loading,float(state.vehicle.get("effective_gravity_multiplier",1.0)))
			max_cargo = maxi(max_cargo,int(state.equipment.bucket_cells))
			max_contacts = maxi(max_contacts,int(state.vehicle.contact_count))
			max_tension = maxf(max_tension,float(state.equipment.tether.get("tension",0.0)))
			if state.equipment.tether.get("active",false): tether_ticks += 1
			if state.equipment.get("grapple_attached",false): attached_ticks += 1
		var final: Dictionary = runtime.observation()
		expect(not runtime.failed and runtime.tick==Experiments.duration(id),id+": complete declared actual native/Rapier ticks: "+runtime.last_error)
		expect(final.position.is_finite() and final.velocity.is_finite(),id+": finite final state")

		match id:
			"drop": expect(max_contacts>0,"drop: suspension reaches real support")
			"stairs","slope","granular","bulldoze":
				expect(final.position.x>initial.position.x+10.0,id+": actual vehicle makes forward progress")
			"pump": expect(max_loading>1.1,"pump: effective loading increased")
			"unweight": expect(min_loading<0.9,"unweight: effective loading reduced")
			"anchor","winch":
				expect(tether_ticks>0 and max_tension>0.0,id+": real attached tether carries load")
			"ballast":
				expect(max_mass>float(initial.vehicle.get("chassis_mass",0.0)),"ballast: actual inertial mass increased")
			"payload":
				expect(final.body_count>initial.body_count,"payload: released physical body exists")
			"excavation":
				expect(max_cargo>0,"excavation: actual native material entered bucket custody")
				expect(int(final.material.totals.get("released",0))>0,"excavation: stored native material returned to World")
			"crane_load":
				expect(attached_ticks>0,"crane: hook actually acquired the independent fixture")
				expect(not bool(final.equipment.grapple_attached),"crane: final release relinquishes object")
			"physical_tracks":
				expect(int(final.vehicle.joint_count)>=28,"physical tracks: real linked assembly exercised")
		if id=="bulldoze": expect(int(final.material.totals.get("moved",0))>0,"bulldoze: real native grains redistributed")
		rows.append({"id":id,"ticks":runtime.tick,"distance":final.position.x-initial.position.x,
			"max_mass":max_mass,"max_loading":max_loading,"min_loading":min_loading,
			"max_cargo":max_cargo,"tether_ticks":tether_ticks,"max_tension":max_tension,
			"attached_ticks":attached_ticks,"final_position":final.position,
			"material":final.material.totals,"body_count":final.body_count,"vehicle_joint_count":final.vehicle.joint_count,
			"equipment_joint_count":final.equipment.joint_count,"joint_count":int(final.vehicle.joint_count)+int(final.equipment.joint_count)})
		print("PIXELTANKS_EXPERIMENT_PROGRESS "+JSON.stringify(rows[-1]))
		runtime.close()
		runtime.free()
		await process_frame
	print("PIXELTANKS_EXPERIMENTS_RESULT "+JSON.stringify({"schema":1,"checks":checks,"failures":failures,
		"rows":rows,"semantic_ticks":semantic_ticks,"wall_ms":(Time.get_ticks_usec()-started)/1000.0,
		"scope":"unaltered selectable Physics Lab schedules on actual runtime; completion plus explicit effect assertions"}))
	quit(0 if failures.is_empty() else 1)
