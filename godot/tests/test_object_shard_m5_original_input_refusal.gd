extends "res://tests/test_object_shard_m5_matched_contacts.gd"

## Actual input-admission diagnostic. Original fixtures and matched statuses
## are unchanged; no schedule is assigned or rewritten by this fixture.
const ORIGINAL_INPUT_PATH := "res://tests/fixtures/object_shard_m5_common_subset.json"


func raw_world(world: Object, region: Array) -> Dictionary:
	var value: Dictionary = world.diagnostic_snapshot(Vector2i(region[0],region[1]),Vector2i(region[2],region[3]))
	return {"native_instance":str(world.get_instance_id()),"completed_tick":world.get_tick_index(),
		"attempted_tick":value.attempted_ticks,"failed":value.failed,"hash":value.hash,
		"cells":Array(value.cells),"counts":value.counts.duplicate()}


func refusal_case(entry: Dictionary) -> void:
	var original: Dictionary = entry.fixture
	var region: Array = original.world_region
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var owner: RefCounted = MaterialOwner.new()
	var value: Dictionary = {"view":view,"host":host,"world":world,"owner":owner}
	var record: Dictionary = {"case_id":original.case_id,"fixture_sha256":entry.fixture_sha256,
		"original_fixture":original.duplicate(true),"matched_status":"NOT_RUN",
		"execution_status":"SUPPLEMENTARY_ACTUAL_INPUT_ADMISSION_REFUSAL"}
	if not check(world.diagnostic_reset({"extent":Vector2i(region[2],region[3]),"workbench":true,
		"workers":int(original.native_workers)}),"original-input actual native World"):
		records.append(record)
		close(value)
		return
	world.set_simulation_window_enabled(false)
	for terrain: Dictionary in original.terrain_regions:
		var rect: Array = terrain.rect
		check(world.diagnostic_fill_rect(Vector2i(rect[0],rect[1]),Vector2i(rect[2],rect[3]),int(terrain.material)),
			"original-input exact terrain authored before first tick")
	for cell: Dictionary in original.cells:
		check(world.diagnostic_fill_rect(Vector2i(int(original.storage_origin[0])+int(cell.x),
			int(original.storage_origin[1])+int(cell.y)),Vector2i.ONE,int(cell.material)),
			"original-input exact occupied material authored at tick zero")
	var bounds := Rect2i(region[0],region[1],region[2],region[3])
	var zero: Dictionary = {"before":raw_world(world,region)}
	zero["attachment_refusal"] = world.object_shard_attach(bounds)
	zero["after_attachment"] = raw_world(world,region)
	zero["owner_refusal"] = owner.initialize_material_owner(host,world,bounds,60.0)
	zero["after_owner"] = raw_world(world,region)
	zero["owner_initialized"] = owner._initialized
	zero["full_resources"] = owner._material_bodies.size()
	zero["physics_step"] = owner._manual_step_count
	record["at_zero"] = zero
	check(not zero.attachment_refusal.get("ok",false) and not zero.owner_refusal.get("accepted",false),
		"actual completed-zero attachment and owner initialization refused")
	check(world.get_tick_index()==0 and owner._manual_step_count==0 and owner._material_bodies.is_empty(),
		"refused original clock grants no material or physical resource")
	if not check(world.simulation_tick(),"positive control reaches first completed native frontier"):
		records.append(record)
		close(value)
		return
	record["after_first_native_tick"] = raw_world(world,region)
	record["owner_admission"] = owner.initialize_material_owner(host,world,bounds,60.0)
	if not check(record.owner_admission.get("accepted",false),"ordinary first-frontier owner admission"):
		records.append(record)
		close(value)
		return
	record["promotion"] = owner.synchronize_population()
	if not check(record.promotion.get("accepted",false) and owner._material_bodies.size()==1,
		"actual single full body without any additional retained parent"):
		records.append(record)
		close(value)
		return
	var id: int = int(owner._material_bodies.keys()[0])
	var source: Dictionary = owner._find_material(id).duplicate(true)
	var node: RigidBody2D = owner._material_bodies[id].node
	record["source_id"] = str(id)
	record["source"] = source
	record["physical"] = paired_physical(node.get_rid())
	record["inventory"] = complete_inventory(owner)
	record["actual_payload"] = full_payload(owner,id)
	record["native_after_promotion"] = raw_world(world,region)
	record["actual_terrain"] = paired_terrain(owner)
	check(record.actual_payload.get("accepted",false),"actual full-owned birth/due/incarnation observed")
	var refused: Array[Dictionary] = []
	for operation: String in ["inspect","prepare_micro","prepare"]:
		var receipt: Dictionary = owner._m5_operation(operation,node,
			{"id":id,"generation":int(source.generation),"dynamic":true})
		check(not receipt.get("ok",false) and str(receipt.get("outcome",""))=="Unsupported",
			"actual whole-parent M5 capture remains unsupported")
		refused.append({"operation":operation,"receipt":receipt.duplicate(true),
			"inventory":complete_inventory(owner),"source":owner._find_material(id).duplicate(true),
			"physical":paired_physical(node.get_rid()),"native":raw_world(world,region),
			"physics_step":owner._manual_step_count,"pending":owner._m5_pending})
	record["whole_parent_refusals"] = refused
	record["final_payload"] = full_payload(owner,id)
	record["final_tick"] = world.get_tick_index()
	record["final_physics_step"] = owner._manual_step_count
	close(value)
	record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
	record["full_resources_remaining"] = owner._material_bodies.size()
	records.append(record)


func run() -> void:
	var registered: Variant = JSON.parse_string(FileAccess.get_file_as_string(ORIGINAL_INPUT_PATH))
	if not check(registered is Dictionary and registered.cases.size()==3,"three unchanged original input identities"):
		quit(1)
		return
	for entry: Dictionary in registered.cases:
		refusal_case(entry)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"input-refusal actual owners retired")
	print("M5_RENAISSANCE_ORIGINAL_INPUT_REFUSAL ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"matched_executions":0},"",true,true))
	quit(0 if failures.is_empty() else 1)
