extends "res://tests/test_object_shard_m5_compact_recut.gd"

# Actual compact beam resting on an ordinary full-body support. The backend
# often clears contact reports at sleep, so retain the observed contact history
# and require actual peer wake without moving any body at the cut boundary.
func author_support_rect(value: Dictionary, rectangle: Rect2i) -> bool:
	for y: int in range(rectangle.position.y,rectangle.end.y):
		for x: int in range(rectangle.position.x,rectangle.end.x):
			if not check(value.world.object_shard_edit_cell(Vector2i(x,y),43,0,0,200).get("ok",false),"owned-contact actual authored RedBrick"):
				return false
	return true


func cut_at(value: Dictionary, position: Vector2i) -> int:
	for shard: Dictionary in value.owner.material_snapshot().shards:
		if not shard.get("has_body",false): continue
		var local := position-Vector2i(int(shard.position_x),int(shard.position_y))
		if not Rect2i(0,0,int(shard.width),int(shard.height)).has_point(local): continue
		var index: int = local.y*int(shard.width)+local.x
		if int(shard.roles[index])!=1: continue
		var receipt: Dictionary = value.owner.request_material_action(int(shard.id),index,"erase")
		if check(receipt.get("ok",false) and value.owner.synchronize_population(false).get("accepted",false),
				"owned-contact real bridge cut and physical geometry acknowledgement"):
			return int(shard.id)
	return 0


func run() -> void:
	var value: Dictionary = fixture(0,1,156.0)
	var native_library: String = "res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"
	var rapier_library: String = "res://addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if OS.get_name()=="Windows" else "res://addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"
	var record: Dictionary = {"schema":"cybersand.owner-recut-owned-support.v1","generations":[],"contact_history":[],
		"source_id":OS.get_environment("CYBERSAND_M5_SOURCE"),"engine":Engine.get_version_info(),
		"native_library":native_library,"rapier_library":rapier_library,
		"runtime_sha256":FileAccess.get_sha256(native_library),"rapier_sha256":FileAccess.get_sha256(rapier_library),
		"script_sha256":FileAccess.get_sha256("res://tests/test_owner_playthrough_m5_recut_support.gd")}
	if value.valid:
		author_support_rect(value,Rect2i(18,212,40,6))
		for block: int in range(8): author_support_rect(value,Rect2i(20+block*4,190,3,3))
		for neck: int in range(7): author_support_rect(value,Rect2i(23+neck*4,191,1,1))
		for index: int in range(14): author_support_rect(value,Rect2i(70+index*28,160,3,3))
		check(value.owner.synchronize_population().get("accepted",false) and value.owner._material_bodies.size()==16,
			"owned-contact existing sixteen full-body limit")
		var support_id: int = 0
		for shard: Dictionary in value.owner.material_snapshot().shards:
			if int(shard.structural)==240: support_id = int(shard.id)
		check(support_id>0,"owned-contact actual240-cell moving support")
		var source_id: int = cut_at(value,Vector2i(35,191))
		var transferred: Dictionary = value.owner.request_m5_microfragment(source_id)
		check(transferred.get("accepted",false) and int(transferred.get("microfragment_atoms",0))==39,
			"owned-contact actual39-cell compact beam release")
		record["transfer"] = transferred
		if transferred.get("accepted",false) and support_id>0:
			var support: RigidBody2D = value.owner._material_bodies[support_id].node
			var support_rid: RID = support.get_rid()
			var contact_seen: bool = false
			var settled: bool = false
			for interval: int in range(600):
				var advanced: Dictionary = value.owner.run_material_interval(4)
				if not check(advanced.get("accepted",false),"owned-contact actual settling"):
					record["failure"] = advanced
					break
				var compact: Dictionary = value.owner.m5_status().microfragments[0]
				var contact: bool = str(support_rid.get_id()) in compact.physical.contact_resource_ids
				contact_seen = contact_seen or contact
				if contact and record.contact_history.size()<8:
					record.contact_history.append({"tick":value.world.get_tick_index(),"source":compact.observation,
						"contacts":compact.physical.contact_resource_ids,"support":paired_physical(support_rid)})
				if contact_seen and compact.observation.sleeping and bool(PhysicsServer2D.body_get_state(support_rid,PhysicsServer2D.BODY_STATE_SLEEPING)):
					settled = true
					break
			check(contact_seen and settled,"owned-contact both bodies actually settle after recorded mutual contact")
			record["contact_seen"] = contact_seen
			record["settled"] = settled
			if settled:
				for generation: int in range(2):
					var chosen: Dictionary = {}
					for compact: Dictionary in value.owner.m5_status().microfragments:
						if compact.active and compact.inventory.size()==(39 if generation==0 else 19):
							chosen = compact
							break
					if not check(not chosen.is_empty(),"owned-contact next actual generation exists"): break
					var selected: Dictionary = chosen.inventory[chosen.inventory.size()/2]
					var before_tick: int = value.world.get_tick_index()
					var before_step: int = value.owner._manual_step_count
					var before_support: Dictionary = paired_physical(support_rid)
					var receipt: Dictionary = value.owner.request_m5_micro_split(int(chosen.slot),int(selected.local_index),"",chosen.observation,selected)
					var after: Dictionary = value.owner.m5_status()
					var after_support: Dictionary = paired_physical(support_rid)
					record.generations.append({"source":chosen,"selected_atom":selected,"before_tick":before_tick,
						"before_physics_step":before_step,"support_before":before_support,"receipt":receipt,
						"after_tick":value.world.get_tick_index(),"after_physics_step":value.owner._manual_step_count,
						"support_after":after_support,"after":after})
					if not check(receipt.get("accepted",false),"owned-contact resting recut completes"):
						break
					check(value.world.get_tick_index()==before_tick and value.owner._manual_step_count==before_step,
						"owned-contact cut consumes no simulation time")
					check(before_support.pose==after_support.pose and before_support.velocity==after_support.velocity and
						before_support.shapes==after_support.shapes and not after_support.sleeping,
						"owned-contact support actually wakes without pose velocity or shape mutation")
					check(int(after.compact_split.peer_wake.woken_count)==18+generation,"owned-contact exact bounded wake population")
					for compact: Dictionary in after.microfragments:
						if compact.active: check(not compact.observation.sleeping and not compact.physical.sleeping,
							"owned-contact native and actual surviving compact wake agree")
					for interval: int in range(240):
						var advanced: Dictionary = value.owner.run_material_interval(4)
						if not check(advanced.get("accepted",false),"owned-contact children continue solved motion"):
							record["failure"] = advanced
							break
				var final: Dictionary = value.owner.m5_status()
				var populations: Array[int] = []
				for compact: Dictionary in final.microfragments:
					if compact.active: populations.append(compact.inventory.size())
				populations.sort()
				check(populations==[9,9,19] and census(value.owner)==442,"owned-contact exact three sinks and retained material")
				record["final"] = final
				record["final_material43"] = census(value.owner)
		if value.owner._m5_split_pending:
			record["explicit_disposal"] = value.owner.dispose_m5_micro_split_owner()
			value.world = null
			value.view.free()
		else: close(value)
	else: close(value)
	record["ok"] = failures.is_empty()
	record["checks"] = checks
	record["failures"] = failures
	var directory: String = OS.get_environment("CYBERSAND_M5_OWNER_EVIDENCE")
	if not directory.is_empty():
		DirAccess.make_dir_recursive_absolute(directory)
		var file: FileAccess = FileAccess.open(directory.path_join("recut-owned-support.json"),FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(record,"\t",true,true)); file.close()
	print("OWNER_PLAYTHROUGH_M5_RECUT_SUPPORT_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"generations":record.generations.size(),"output":directory}))
	quit(0 if failures.is_empty() else 1)
