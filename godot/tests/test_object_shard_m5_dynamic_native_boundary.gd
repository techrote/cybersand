extends "res://tests/test_object_shard_m5_dynamic_destruction.gd"

## Native claims share the retained parent's padded storage region. A local
## moving cut must not turn empty padding into a material write or native sink.

func dynamic_snapshot(value: Dictionary, id: int) -> Dictionary:
	var result: Dictionary = super.dynamic_snapshot(value,id)
	var cells: Array[Dictionary] = []
	for claim: Dictionary in result.m5.get("motion",[]):
		var at := Vector2i(int(claim.position[0]),int(claim.position[1]))
		cells.append({"serial":str(claim.serial),"x":at.x,"y":at.y,
			"actual":value.world.object_shard_inspect_cell(at),
			"stored_material":value.world.stored_material_at(at.x,at.y),
			"mask":value.world.rigid_body_id_at(at.x,at.y)})
	result["native_readback"] = cells
	return result


func run() -> void:
	var value: Dictionary = fixture(16,2,0.0)
	if not value.valid:
		close(value)
		quit(1)
		return
	var owner: RefCounted = value.owner
	for item: Dictionary in owner._material_bodies.values():
		item.node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		item.node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		item.node.linear_damp = 0.0
		item.node.angular_damp = 0.0
	var native_parent: int = cut(value,1)
	var compact_parent: int = cut(value,0)
	var native: Dictionary = owner.request_m5_transfer(native_parent,true)
	var compact: Dictionary = owner.request_m5_microfragment(compact_parent)
	var record: Dictionary = {"case_id":"M5-R2-moving-native-padding-boundary-001",
		"initial_native_transfer":native.duplicate(true),"initial_compact_transfer":compact.duplicate(true),
		"source_id":str(native_parent),"events":[],"launch_rows":[],"continuation_rows":[]}
	if check(native.get("accepted",false) and compact.get("accepted",false),"native-boundary independent prior material transfers"):
		record["initial"] = dynamic_snapshot(value,native_parent)
		var commands: Array[Dictionary] = [{"kind":"impulse","body_id":native_parent,
			"impulse":Vector2(0.0,-3.0)*float(record.initial.physical.mass),
			"torque":float(record.initial.physical.inertia)*0.75}]
		if dynamic_advance(value,native_parent,4,record.launch_rows,commands):
			for iteration: int in range(2):
				var payload: Dictionary = full_payload(owner,native_parent)
				var chosen: int = -1
				var greatest_x: int = -1
				for atom: Dictionary in payload.source.atoms:
					var x: int = int(atom.local_index)%int(payload.bounds[2])
					if x>greatest_x:
						greatest_x = x
						chosen = int(atom.local_index)
				if not dynamic_cut(value,native_parent,chosen,"moving-native-padding-cut-%d" % iteration,record.events):
					break
			if check(record.events.size()==2,"both bounded nearby-native cuts executed"):
				dynamic_advance(value,native_parent,2,record.continuation_rows)
			record["final"] = dynamic_snapshot(value,native_parent)
	var helper: RefCounted = owner._m5_micro_destination
	close(value)
	record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
	record["helper_resources_retired"] = helper!=null and helper._slots.is_empty() and helper._shapes.is_empty()
	check(record.has("final") and record.helper_resources_retired,"nearby-native completed witness and actual disposal")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"nearby-native owner lease retired")
	print("M5_DYNAMIC_NATIVE_BOUNDARY_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":[record],"scope":"actual moving full-parent local cuts near native claims; conservative material custody"},"",true,true))
	quit(0 if failures.is_empty() else 1)
