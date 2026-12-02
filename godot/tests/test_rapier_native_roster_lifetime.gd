extends "res://tests/test_rapier_native_space_authority.gd"

class LifetimeRig extends Node:
	var parts: Array = []
	var treatment: String = ""
	var other: Node
	var calls: Dictionary = {"bodies":0,"rectangles":0}
	func bodies() -> Array:
		var result: Array = parts.duplicate()
		calls.bodies += 1
		if treatment == "bodies_self":
			queue_free()
		elif treatment == "bodies_part":
			result[1].free()
		elif treatment == "bodies_part_queued":
			result[1].queue_free()
		elif treatment == "bodies_rig":
			other.free()
		return result
	func collision_rects(part: int) -> Array:
		var result: Array = [{"center":Vector2.ZERO,"size":Vector2(9,9)}]
		calls.rectangles += 1
		if part == 0 and treatment == "rectangles_self":
			queue_free()
		elif part == 0 and treatment == "rectangles_part":
			parts[1].free()
		elif part == 0 and treatment == "rectangles_part_queued":
			parts[1].queue_free()
		elif part == 0 and treatment == "rectangles_rig":
			other.free()
		return result


class ValueRig extends RefCounted:
	var parts: Array = []
	var rectangles: Variant = [{"center":Vector2.ZERO,"size":Vector2(9,9)}]
	var return_expired_bodies: bool = false
	var expired: Variant
	func bodies() -> Variant:
		return expired if return_expired_bodies else parts
	func collision_rects(_part: int) -> Variant:
		return rectangles


func private_roster(bridge: RefCounted) -> Dictionary:
	return {"members":bridge._members.duplicate(true),"rects":bridge._rects.duplicate(true),
		"geometry":bridge._geometry.duplicate(),"offsets":bridge._actor_body_offsets.duplicate(),
		"counts":bridge._actor_body_counts.duplicate(),"ids":bridge._actor_instance_ids.duplicate(),
		"history":bridge._history.duplicate(true),"accepted":bridge._accepted_samples.duplicate(),
		"session":bridge._session,"epoch":bridge._epoch,"response":bridge._response,
		"serial":bridge._serial,"generation":bridge.generation(),"steps":bridge.manual_step_count()}


func lifetime_specimen(treatment: String, owned: bool) -> void:
	var label := "%s/owned%s" % [treatment,owned]
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var bodies: Array[RigidBody2D] = [create_body(view,Vector2(50.5,50.5)),create_body(view,Vector2(90.5,50.5))]
	var bridge: RefCounted = Bridge.new()
	bridge.production_owned_requested = owned
	check(bridge.initialize(view.world_2d.space,bodies,PackedVector2Array([SIZE,SIZE])) == OK,
		label + ": real owner initializes")
	var rig := LifetimeRig.new()
	rig.parts = bodies.duplicate()
	rig.treatment = treatment
	view.add_child(rig)
	var calls: Dictionary = rig.calls
	var definitions: Array = [{"instance_id":73,"workbench_options":{"response":"LA-SELECTIVE","budget":20.0}}]
	var supplied: Array = [rig]
	var peer: LifetimeRig
	if treatment.ends_with("_rig"):
		rig.parts = [bodies[0]]
		peer = LifetimeRig.new()
		peer.parts = [bodies[1]]
		view.add_child(peer)
		rig.other = peer
		supplied.append(peer)
		definitions.append({"instance_id":74,"workbench_options":{"response":"LA-SELECTIVE","budget":20.0}})
	var before: Dictionary = private_roster(bridge)
	var session_before: int = int(get_meta(Bridge.SESSION_META,0))
	var returned: int = bridge.configure_instances(definitions,supplied,1)
	check(calls.bodies == 1, label + ": actual application provider callback executes")
	check(not bridge._configuring_instances, label + ": callback lifetime cannot latch preparation")
	var retried: int = -1
	if treatment != "unchanged":
		check(returned == ERR_INVALID_DATA, label + ": retired provider or part returns ordinary admission refusal")
		check(private_roster(bridge) == before and int(get_meta(Bridge.SESSION_META,0)) == session_before,
			label + ": retired callback preserves private roster and allocator")
		if "_part" in treatment:
			check((is_instance_valid(bodies[1]) and bodies[1].is_queued_for_deletion()) if treatment.ends_with("_queued")
				else not is_instance_valid(bodies[1]), label + ": callback actually retired registered part")
		else:
			if treatment.ends_with("_self"):
				check(is_instance_valid(rig) and rig.is_queued_for_deletion(), label + ": provider actually requested retirement")
			else:
				check(not is_instance_valid(peer), label + ": callback actually retired later provider")
			var replacement := LifetimeRig.new()
			replacement.parts = bodies.duplicate()
			view.add_child(replacement)
			var retry_definitions: Array = [{"instance_id":73,"workbench_options":{"response":"LA-SELECTIVE","budget":20.0}}]
			retried = bridge.configure_instances(retry_definitions,[replacement],1)
			check(retried == OK, label + ": healthy provider retries unchanged body owner")
	else:
		check(returned == OK, label + ": ordinary live Node provider admits")
	if treatment == "unchanged" or retried == OK:
		var result: Dictionary = response(bridge,2)
		if not result.is_empty():
			check(bridge.apply_packet(1,result.packet) == 2, label + ": admitted Node provider supplies actual native reaction")
			bridge.step()
			check(bridge.manual_step_count() == 1 and Vector2(movement(bodies[0]).linear).length() > EPS,
				label + ": live or retried provider continues mechanical activity")
	records.append({"case":label,"returned":returned,"retried":retried,"calls":calls.duplicate(),
		"configuring":bridge._configuring_instances,"members":bridge._members.size(),"steps":bridge.manual_step_count()})
	bridge.shutdown()
	view.free()


func value_specimen(treatment: String, owned: bool) -> void:
	var label := "expired_value/%s/owned%s" % [treatment,owned]
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var bodies: Array[RigidBody2D] = [create_body(view,Vector2(50.5,50.5)),create_body(view,Vector2(90.5,50.5))]
	var bridge: RefCounted = Bridge.new()
	bridge.production_owned_requested = owned
	check(bridge.initialize(view.world_2d.space,bodies,PackedVector2Array([SIZE,SIZE])) == OK,
		label + ": real owner initializes")
	var expired: Variant = Node.new()
	expired.free()
	check(not is_instance_valid(expired),label + ": stale authoring Object actually retired")
	var definitions: Array = []
	var rigs: Array = []
	for index: int in range(2):
		var rig := ValueRig.new()
		rig.parts = [bodies[index]]
		rig.expired = expired
		rigs.append(rig)
		definitions.append({"instance_id":73 + index,"workbench_options":{"response":"LA-SELECTIVE","budget":20.0}})
	var healthy_definitions: Array = definitions.duplicate(true)
	match treatment:
		"definition": definitions[1] = expired
		"options": definitions[1].workbench_options = expired
		"response": definitions[1].workbench_options.response = expired
		"bodies": rigs[1].return_expired_bodies = true
		"rectangles": rigs[1].rectangles = expired
		"rectangle": rigs[1].rectangles = [expired]
		"center": rigs[1].rectangles = [{"center":expired,"size":SIZE}]
		"size": rigs[1].rectangles = [{"center":Vector2.ZERO,"size":expired}]
	var before: Dictionary = private_roster(bridge)
	var session_before: int = int(get_meta(Bridge.SESSION_META,0))
	var returned: int = bridge.configure_instances(definitions,rigs,1)
	check(returned == ERR_INVALID_DATA,label + ": stale Object in value slot returns ordinary refusal")
	check(not bridge._configuring_instances and private_roster(bridge) == before
		and int(get_meta(Bridge.SESSION_META,0)) == session_before,
		label + ": invalid value preserves complete roster and allocator")
	rigs[1].return_expired_bodies = false
	rigs[1].rectangles = [{"center":Vector2.ZERO,"size":SIZE}]
	var retried: int = bridge.configure_instances(healthy_definitions,rigs,1)
	check(retried == OK,label + ": corrected authoring values retry the unchanged owner")
	if retried == OK:
		var result: Dictionary = response(bridge,2)
		if not result.is_empty():
			check(bridge.apply_packet(1,result.packet) == 2,label + ": corrected values admit actual native response")
			bridge.step()
			check(bridge.manual_step_count() == 1 and Vector2(movement(bodies[0]).linear).length() > EPS,
				label + ": corrected values continue mechanical activity")
	records.append({"case":label,"returned":returned,"retried":retried,"members":bridge._members.size(),
		"steps":bridge.manual_step_count()})
	bridge.shutdown()
	view.free()


func run() -> void:
	for owned: bool in [false,true]:
		for treatment: String in ["unchanged","bodies_self","rectangles_self","bodies_part","rectangles_part",
			"bodies_rig","rectangles_rig","bodies_part_queued","rectangles_part_queued"]:
			lifetime_specimen(treatment,owned)
		for treatment: String in ["definition","options","response","bodies","rectangles","rectangle","center","size"]:
			value_specimen(treatment,owned)
	await process_frame
	check((get_meta(Bridge.LEASES_META,{}) as Dictionary).is_empty(), "all callback-lifetime owner leases retire")
	print("RAPIER_NATIVE_ROSTER_LIFETIME ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records}))
	quit(0 if failures.is_empty() else 1)
