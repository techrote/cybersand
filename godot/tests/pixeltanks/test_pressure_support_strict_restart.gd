extends "res://tests/pixeltanks/test_pressure_support_product_proofs.gd"
# Original failed supplementary fixture, retained verbatim in all controls,
# initial positions, target distances and turn limits. V4 shared lane proof
# remains independent. No artificial support or terrain reconstruction.
func _strict_restart_case() -> void:
	var runtime: Node = _build_site("mammoth",PACKED_EARTH)
	if not runtime.active():
		runtime.free()
		return
	var ledger: Dictionary = _ledger()
	var initial_count: int = _material_count(runtime,PACKED_EARTH)
	check(_hold(runtime,180,ledger),"lead heavy vehicle settles")
	var lead_forward: Dictionary = _drive(runtime,520.0,3000,0.45,ledger)
	check(bool(lead_forward.reached),"lead Mammoth creates first disturbed traffic lane")
	_trace_bearing(runtime,"strict_before_hold")
	check(_hold(runtime,360,ledger),"lead Mammoth applies sustained load to disturbed ground")
	_trace_bearing(runtime,"strict_after_hold")
	var lead_clear: Dictionary = _drive(runtime,760.0,2200,0.45,ledger)
	check(bool(lead_clear.reached),"lead Mammoth clears following-traffic corridor normally")
	_trace_bearing(runtime,"strict_after_restart")
	var peer: Dictionary = Definitions.entry("mammoth","raycast_virtual")
	check(runtime.spawn_vehicle(peer,Vector2(84,FLOOR-30)),"second loaded Mammoth joins same actual native terrain")
	check(runtime.fleet.size()==2 and runtime.selected_vehicle==1,"following heavy vehicle becomes selected without World replacement")
	check(_hold(runtime,180,ledger),"following Mammoth settles on already disturbed World")
	var follower_forward: Dictionary = _drive(runtime,540.0,3600,0.45,ledger)
	check(bool(follower_forward.reached),"following Mammoth traverses lead vehicle disturbance and sustained-load patch")
	_trace_bearing(runtime,"strict_after_follower")
	var follower_reverse: Dictionary = _drive(runtime,140.0,3400,0.45,ledger)
	check(bool(follower_reverse.reached),"same second Mammoth traverses disturbed lane in opposite direction")
	check(_material_count(runtime,PACKED_EARTH)==initial_count,"shared-ground traffic conserves exact Packed Earth census")
	check(int(ledger.bearing_moves)>0 and int(ledger.moves)>0,"shared-ground traffic retains real deformation and full-footprint redistribution")
	for member: Dictionary in runtime.fleet:
		check(is_equal_approx(float(member.vehicle.observation().get("ballast_mass",0.0)),4.0),"shared-ground Mammoth retains original four-unit ballast")
	evidence.append({"case":"two_heavy_shared_ground","lead_forward":lead_forward,"lead_clear":lead_clear,
		"follower_forward":follower_forward,"follower_reverse":follower_reverse,"ledger":ledger,
		"initial_material":initial_count,"final_material":_material_count(runtime,PACKED_EARTH),
		"fleet":runtime.fleet_observation()})
	await _retire(runtime)


func _run() -> void:
	var before: int = root.get_child_count()
	await _strict_restart_case()
	check(root.get_child_count()==before,"strict restart retires runtime")
	print("STRICT_RESTART_RESULT "+JSON.stringify({"source":OS.get_environment("MECHANOGENESIS_SOURCE_SHA"),"checks":checks,"failures":failures,"steps":total_steps,"evidence":evidence}))
	quit(0 if failures.is_empty() else 1)
