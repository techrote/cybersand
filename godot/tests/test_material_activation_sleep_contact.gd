extends "res://tests/test_object_shard_owned_session.gd"

# Exercise the production owner, actual native promotion and post-solver sample.
# No copied activation sequence or test-imposed sleep substitutes for this path.
func sleep_custody(value: Dictionary, label: String) -> bool:
	var owner: RefCounted = value.owner
	var frame: Dictionary = owner.material_snapshot()
	var publication: Dictionary = owner.observe()
	var ids: PackedInt64Array = publication.get("body_ids",PackedInt64Array())
	var states: PackedFloat64Array = publication.get("states",PackedFloat64Array())
	if not check(states.size() == ids.size()*10,label + ": complete immutable sleep publication"): return false
	var equal: bool = true
	for shard: Dictionary in frame.shards:
		var id: int = int(shard.id)
		if not owner._material_bodies.has(id) or not owner._material_bodies[id].active: continue
		var node: RigidBody2D = owner._material_bodies[id].node
		var actual: bool = PhysicsServer2D.body_get_state(node.get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING)
		var slot: int = ids.find(id)
		if not check(slot >= 0,label + ": published body identity"): return false
		equal = equal and actual == bool(shard.sleeping) and actual == (states[slot*10+9] != 0.0)
	return check(equal,label + ": actual, publication and native sleep frontier agree")

func all_asleep(owner: RefCounted) -> bool:
	for record: Dictionary in owner._material_bodies.values():
		if record.active and not bool(PhysicsServer2D.body_get_state((record.node as RigidBody2D).get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING)):
			return false
	return true

func continue_owner(value: Dictionary, count: int, label: String) -> bool:
	for interval: int in range(count):
		if not check(value.owner.synchronize_population().get("accepted",false),label + ": native population ready"): return false
		if not check(value.owner.begin_interval(4).get("accepted",false),label + ": interval begins"): return false
		for segment: int in range(4):
			if not check(value.owner.prepare_segment().get("accepted",false),label + ": segment prepares"): return false
			var result: Dictionary = value.owner.advance_segment()
			if not check(result.get("accepted",false),label + ": actual segment " + str(segment)):
				records.append({"case":label,"interval":interval,"segment":segment,"failure":result})
				return false
			if not sleep_custody(value,label): return false
		if not check(value.owner.complete_interval().get("accepted",false),label + ": native interval completes"): return false
		if not check(value.owner.synchronize_population().get("accepted",false),label + ": continuation ready"): return false
	return true

func activation(workers: int, size: Vector2i) -> void:
	var value: Dictionary = fixture(workers)
	var label: String = "%dx%d/workers%d" % [size.x,size.y,workers]
	if not value.admission.get("accepted",false): close(value);return
	author(value,Vector2i(50,160),size)
	if not check(value.owner.synchronize_population().get("accepted",false),label + ": real native promotion activates"):
		close(value);return
	for record: Dictionary in value.owner._material_bodies.values():
		check(not bool(PhysicsServer2D.body_get_state((record.node as RigidBody2D).get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING)),label + ": activation readback is awake")
	if continue_owner(value,180,label):
		check(all_asleep(value.owner),label + ": solver settles naturally without owner sleep writes")
		check(wood_census(value.owner.material_snapshot()) == size.x*size.y,label + ": exact owned Wood retained")
	records.append({"case":label,"diagnostics":value.owner.material_diagnostics()})
	close(value)

func sleeping_split() -> void:
	var value: Dictionary = fixture()
	if not value.admission.get("accepted",false):close(value);return
	author(value,Vector2i(50,160),Vector2i(9,3))
	if not check(value.owner.synchronize_population().get("accepted",false),"sleeping split: parent promoted"):
		close(value);return
	if not continue_owner(value,180,"sleeping split parent"):close(value);return
	check(all_asleep(value.owner),"sleeping split: parent naturally asleep before native cut")
	var parent: Dictionary = value.owner.material_snapshot().shards[0]
	for y: int in range(int(parent.height)):
		var fresh: Dictionary = value.owner.material_snapshot().shards[0]
		var cell: int = y*int(parent.width)+5
		if cell < fresh.roles.size() and int(fresh.roles[cell]) == 1:
			if not check(value.owner.request_material_action(int(parent.id),cell,"erase").get("ok",false),"sleeping split: native witnessed cut"):
				close(value);return
			if not check(value.owner.synchronize_population(false).get("accepted",false),"sleeping split: geometry acknowledged"):
				close(value);return
	if not check(value.owner.synchronize_population().get("accepted",false),"sleeping split: actual child promoted"):
		close(value);return
	check(int(value.owner.material_diagnostics().get("sleep_requests_awakened",0))>0,"sleeping split: real native sleeping activation was awakened")
	# A paused user edit is a native material transaction, not a contact ACK.
	# Exercise it before the awakened child has consumed any solver time.
	var before_edit: Dictionary = value.owner.material_snapshot()
	var before_wood: int = wood_census(before_edit)
	var before_tick: int = int(value.world.get_tick_index())
	var before_steps: int = int(value.owner._manual_step_count)
	var edited: bool = false
	for child: Dictionary in before_edit.shards:
		if int(child.id) == int(parent.id) or not child.owns_inventory: continue
		for cell: int in range(child.roles.size()):
			if int(child.roles[cell]) != 1: continue
			var action: Dictionary = value.owner.request_material_action(int(child.id),cell,"erase")
			edited = check(action.get("ok",false),"sleeping split: paused edit of newly awakened child accepts exact native witness")
			records.append({"case":"paused sleeping-child edit","receipt":action})
			break
		break
	check(edited,"sleeping split: a fresh child was edited before its first segment")
	check(wood_census(value.owner.material_snapshot()) == before_wood-1,"paused child edit debits exactly one owned Wood cell")
	check(int(value.world.get_tick_index()) == before_tick and int(value.owner._manual_step_count) == before_steps,"paused child edit consumes no native or solver time")
	if not check(value.owner.synchronize_population(false).get("accepted",false),"paused child edit geometry acknowledged"):
		close(value);return
	if continue_owner(value,180,"sleeping split children"):
		check(all_asleep(value.owner),"sleeping split: children naturally quiescent")
		records.append({"case":"sleeping split","diagnostics":value.owner.material_diagnostics(),"wood":wood_census(value.owner.material_snapshot())})
	close(value)

func run() -> void:
	for workers: int in [1,4]:
		activation(workers,Vector2i(1,1))
		activation(workers,Vector2i(3,3))
	sleeping_split()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all real owner leases retired")
	print("MATERIAL_ACTIVATION_SLEEP_CONTACT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,"records":records,"scope":"production owner activation, natural quiescence and exact completed sleep custody"}))
	quit(0 if failures.is_empty() else 1)
