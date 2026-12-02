extends "res://tests/pixeltanks/test_mechanogenesis_locomotion.gd"
## A paused reconstruction has no completed contact sample until a real turn.
const ArticulatedVehicle = preload("res://scripts/pixeltanks/pixeltanks_articulated_vehicle.gd")

func _run() -> void:
	var original_children: int = root.get_child_count()
	for id: String in ["scout", "centipede"]:
		var host := Node2D.new()
		root.add_child(host)
		var vehicle: Node2D = ArticulatedVehicle.new() if id == "centipede" else Vehicle.new()
		host.add_child(vehicle)
		check(vehicle.configure(Definitions.entry(id, "raycast_virtual"), Vector2(100, 100), host.get_world_2d().space) == OK, id + " observation owner configures")
		var bridge: RefCounted = Bridge.new()
		check(bridge.initialize(host.get_world_2d().space, vehicle.bodies(), vehicle.body_sizes()) == OK, id + " observation bridge admits")
		var f: Dictionary = {"host": host, "vehicle": vehicle, "bridge": bridge}
		check(not bool(vehicle.refresh_observation().contact_observation_valid), id + " constructor contacts are unmeasured")
		await process_frame
		check(not bool(vehicle.refresh_observation().contact_observation_valid), id + " paused frame cannot fabricate contact sample")
		vehicle.advance({"drive": 1.0}, DT)
		check(not bool(vehicle.refresh_observation().contact_observation_valid), id + " force request is not a completed contact observation")
		bridge.step()
		ticks += 1
		var completed: Dictionary = vehicle.complete_step()
		check(bool(completed.contact_observation_valid) and int(completed.contact_count) == 0 and is_zero_approx(float(completed.traction_force_model)), id + " actual airborne zero contact is measured and has no traction")
		var saved: Dictionary = vehicle.capture_state()
		check(vehicle.restore_state(saved), id + " semantic pose reconstruction admits")
		check(not bool(vehicle.refresh_observation().contact_observation_valid), id + " semantic reconstruction invalidates prior contact sample")
		await process_frame
		check(not bool(vehicle.refresh_observation().contact_observation_valid), id + " restored paused frame stays unmeasured")
		var next: Dictionary = _vehicle_steps(f, {"brake": true}, 1)
		check(bool(next.last.contact_observation_valid) and int(next.last.contact_count) == 0, id + " next actual completed turn renews even absent-support observation")
		if id == "centipede":
			check(bool(vehicle._rear.refresh_observation().contact_observation_valid), "Centipede both section samples complete")
			var rear_saved: Dictionary = vehicle._rear.capture_state()
			check(vehicle._rear.restore_state(rear_saved), "Centipede rear-only reconstruction admits")
			check(not bool(vehicle.refresh_observation().contact_observation_valid), "Centipede aggregate rejects stale rear sample while front remains complete")
		evidence.append({"vehicle": id, "restored": true, "completed_airborne_contact_count": completed.contact_count})
		_destroy_vehicle(f)
		await process_frame
	check(root.get_child_count() == original_children, "observation fixtures retire all owners")
	print("MECHANOGENESIS_OBSERVATION " + JSON.stringify({"checks": checks, "failures": failures, "physics_steps": ticks, "observations": evidence, "vehicle_sha256": FileAccess.get_sha256("res://scripts/pixeltanks/pixeltanks_vehicle.gd"), "articulated_sha256": FileAccess.get_sha256("res://scripts/pixeltanks/pixeltanks_articulated_vehicle.gd")}))
	quit(0 if failures.is_empty() else 1)
