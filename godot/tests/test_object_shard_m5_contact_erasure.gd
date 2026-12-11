extends "res://tests/test_object_shard_m5_micro_contacts.gd"

## Actual compact on a sleeping full support. All subsequent motion is solved.
func author_contact_rectangle(value: Dictionary, rectangle: Rect2i) -> bool:
	for y: int in range(rectangle.position.y,rectangle.end.y):
		for x: int in range(rectangle.position.x,rectangle.end.x):
			if not check(value.world.object_shard_edit_cell(Vector2i(x,y),43,0,0,200).get("ok",false),"contact-erasure authored material"):
				return false
	return true

func contact_support_fixture() -> Dictionary:
	var value: Dictionary = fixture(0,1,156.0)
	if not value.valid:
		return value
	value.valid = false
	if not author_contact_rectangle(value,Rect2i(18,212,16,6)):
		return value
	for rectangle: Rect2i in [Rect2i(20,190,3,3),Rect2i(24,190,3,3),Rect2i(23,191,1,1)]:
		if not author_contact_rectangle(value,rectangle):
			return value
	for index: int in range(14):
		if not author_contact_rectangle(value,Rect2i(70+index*28,160,3,3)):
			return value
	if not check(value.owner.synchronize_population().get("accepted",false)
		and value.owner._material_bodies.size()==16,"contact-erasure ordinary full capacity"):
		return value
	for shard: Dictionary in value.owner.material_snapshot().shards:
		var occupied: int = 0
		for role: int in shard.roles:
			occupied += int(role == 1)
		if occupied == 96:
			value["support_id"] = int(shard.id)
	if not check(value.has("support_id"),"contact-erasure exact96-cell support"):
		return value
	var source: int = cut_at(value,Vector2i(23,191))
	if not check(source > 0,"contact-erasure real bridge cut"):
		return value
	var transfer: Dictionary = value.owner.request_m5_microfragment(source)
	value["transfer"] = transfer.duplicate(true)
	if not check(transfer.get("accepted",false) and int(transfer.get("microfragment_atoms",0))==9,
		"contact-erasure actual compact custody"):
		return value
	value["source_id"] = source
	value.valid = true
	return value

func contact_full_snapshot(owner: RefCounted, id: int) -> Dictionary:
	for shard: Dictionary in owner.material_snapshot().shards:
		if int(shard.id)==id:
			return shard.duplicate(true)
	return {}

func contact_cells(shard: Dictionary) -> Array[int]:
	var cells: Array[int] = []
	for index: int in range(shard.get("roles",[]).size()):
		if int(shard.roles[index])==1:
			cells.append(index)
	return cells

func contact_local_cover(node: RigidBody2D, width: int) -> Dictionary:
	var covered: Dictionary = {}
	var rid: RID = node.get_rid()
	for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
		var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
		var half: Vector2 = PhysicsServer2D.shape_get_data(shape)
		var transform: Transform2D = PhysicsServer2D.body_get_shape_transform(rid,index)
		var start: Vector2 = transform.origin-half
		var size: Vector2 = half*2.0
		if (PhysicsServer2D.shape_get_type(shape)!=PhysicsServer2D.SHAPE_RECTANGLE
			or transform.x!=Vector2.RIGHT or transform.y!=Vector2.DOWN
			or start.x!=floorf(start.x) or start.y!=floorf(start.y)
			or size.x!=floorf(size.x) or size.y!=floorf(size.y)):
			return {"valid":false}
		for y: int in range(int(start.y),int(start.y+size.y)):
			for x: int in range(int(start.x),int(start.x+size.x)):
				var cell: int = y*width+x
				covered[cell] = int(covered.get(cell,0))+1
	return {"valid":true,"cells":covered}

func exercise_contact_erasure(value: Dictionary, record: Dictionary, support: int, support_node: RigidBody2D, support_rid: RID) -> void:
	var owner: RefCounted = value.owner
	var initial: Dictionary = contact_full_snapshot(owner,support)
	var cells: Array[int] = contact_cells(initial)
	var expected: Dictionary = {}
	for cell: int in cells:
		expected[cell] = 1
	var before: Dictionary = actual_micro(owner)
	var compact_rid: RID = owner._m5_micro_destination._slots.values()[0].rid
	var compact_transform: Transform2D = before.transform
	var compact_velocity: Vector2 = before.velocity
	var compact_angular: float = float(before.angular_velocity)
	var compact_atoms: Array = owner.m5_status().microfragment.inventory.duplicate(true)
	var tick: int = value.world.get_tick_index()
	var step: int = owner._manual_step_count
	var material: int = census(owner)
	record["before_erasure"] = {"tick":tick,"step":step,"material43":material,"cells":cells,
		"support_instance_id":str(support_node.get_instance_id()),"support_resource_id":str(support_rid.get_id()),
		"compact":numeric_actual(before),"compact_atoms":compact_atoms}
	for index: int in range(cells.size()):
		var original_transform: Transform2D = PhysicsServer2D.body_get_state(support_rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var edited: Dictionary = owner.request_material_action(support,cells[index],"erase")
		if not check(edited.get("accepted",edited.get("ok",false)),"contact-erasure actual contact-supported deletion"):
			record["failure"] = edited.duplicate(true)
			record["refusal_preserves_custody"] = census(owner)==material-index and actual_micro(owner).transform==compact_transform
			return
		var synchronized: Dictionary = owner.synchronize_population(false)
		if not check(synchronized.get("accepted",false),"contact-erasure actual geometry or retirement acknowledgement"):
			record["failure"] = synchronized.duplicate(true)
			return
		expected.erase(cells[index])
		var current: Dictionary = actual_micro(owner)
		check(value.world.get_tick_index()==tick and owner._manual_step_count==step,"contact-erasure zero consumed time")
		check(census(owner)==material-index-1,"contact-erasure exact authorized census debit")
		check(owner.m5_status().microfragment.inventory==compact_atoms,"contact-erasure complete compact custody")
		check(current.transform==compact_transform and current.velocity==compact_velocity
			and float(current.angular_velocity)==compact_angular,"contact-erasure no compact pose or velocity mutation")
		var subset: bool = false
		if not expected.is_empty():
			var cover: Dictionary = contact_local_cover(support_node,int(initial.width))
			subset = cover.get("valid",false) and cover.get("cells",{})==expected
			check(PhysicsServer2D.body_get_state(support_rid,PhysicsServer2D.BODY_STATE_TRANSFORM)==original_transform,
				"contact-erasure surviving full transform unchanged")
		else:
			subset = not owner._material_bodies.has(support) and not is_instance_valid(support_node)
		check(subset,"contact-erasure exact surviving collider subset or real final resource retirement")
		record.erasure.append({"cell":cells[index],"remaining":expected.size(),"tick":value.world.get_tick_index(),
			"step":owner._manual_step_count,"material43":census(owner),"compact_sleeping":current.sleeping,
			"exact_surviving_subset":subset,"receipt":edited.duplicate(true)})
	check(not bool(PhysicsServer2D.body_get_state(compact_rid,PhysicsServer2D.BODY_STATE_SLEEPING)),
		"contact-erasure sleeping compact wakes at unchanged clock")
	check(owner._material_bodies.size()==15,"contact-erasure retired full slot removed once")
	record["after_erasure"] = {"compact":numeric_actual(actual_micro(owner)),"tick":value.world.get_tick_index(),
		"step":owner._manual_step_count,"material43":census(owner),"full_count":owner._material_bodies.size()}
	var maximum_fall: float = 0.0
	var continued: int = 0
	for interval: int in range(120):
		var advanced: Dictionary = owner.run_material_interval(4)
		if not check(advanced.get("accepted",false),"contact-erasure gravity continuation"):
			record["failure"] = advanced.duplicate(true)
			break
		continued += 1
		var current: Dictionary = actual_micro(owner)
		maximum_fall = maxf(maximum_fall,Transform2D(current.transform).origin.y-compact_transform.origin.y)
		check(not support_rid.get_id() in current.contact_resource_ids,"contact-erasure deleted support manifold absent")
		check(census(owner)==material-cells.size() and owner.m5_status().microfragment.inventory==compact_atoms,
			"contact-erasure falling material custody")
		if interval<8 or interval%20==0 or interval==119:
			record.falling.append({"interval":interval+1,"compact":numeric_actual(current),"tick":value.world.get_tick_index(),
				"step":owner._manual_step_count,"fall":maximum_fall})
	check(continued==120 and maximum_fall>3.0,"contact-erasure falls through at least half the removed six-cell support")
	record["completed_falling_intervals"] = continued
	record["maximum_fall_cells"] = maximum_fall

func run() -> void:
	var value: Dictionary = contact_support_fixture()
	var record: Dictionary = {"schema":"cybersand.objectshard004.contact-erasure.v1",
		"scope":"actual selected same-World compact-on-full sleeping support erasure", "settling":[],"erasure":[],"falling":[]}
	if value.valid:
		var owner: RefCounted = value.owner
		var support: int = int(value.support_id)
		var support_node: RigidBody2D = owner._material_bodies[support].node
		var support_rid: RID = support_node.get_rid()
		var saw_contact: bool = false
		var settled: bool = false
		for interval: int in range(600):
			var advanced: Dictionary = owner.run_material_interval(4)
			if not check(advanced.get("accepted",false),"contact-erasure actual settling interval"):
				record["failure"] = advanced
				break
			var compact: Dictionary = actual_micro(owner)
			var contact: bool = support_rid.get_id() in compact.get("contact_resource_ids",[])
			saw_contact = saw_contact or contact
			var sleeping: bool = bool(compact.get("sleeping",false))
			var support_sleeping: bool = bool(PhysicsServer2D.body_get_state(support_rid,PhysicsServer2D.BODY_STATE_SLEEPING))
			if interval%30==0 or (sleeping and support_sleeping):
				record.settling.append({"interval":interval+1,"compact":numeric_actual(compact),"contact":contact,"support_sleeping":support_sleeping})
			if saw_contact and sleeping and support_sleeping:
				settled = true
				break
		record["actual_support_contact"] = saw_contact
		record["actual_sleeping_stack"] = settled
		if check(settled and saw_contact,"contact-erasure actual sleeping supported compact"):
			exercise_contact_erasure(value,record,support,support_node,support_rid)
		record["transfer"] = value.transfer
	close(value)
	record["checks"] = checks
	record["failures"] = failures
	record["ok"] = failures.is_empty()
	print("M5_CONTACT_ERASURE_RESULT ",JSON.stringify(record,"",true,true))
	quit(0 if failures.is_empty() else 1)
