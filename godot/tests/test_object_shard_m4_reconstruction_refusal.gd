extends "res://tests/test_object_shard_m4_capacity_recovery.gd"

# Distinct from native sixteen-body saturation: the real native owner prepares
# a child, then the actual Main Rapier adapter refuses its physical reservation.
# Only the adapter's test-local body budget is reduced. Source cells, revisions,
# poses, native receipts and the authored-rectangle limit are never fabricated.
const Bridge = preload("res://scripts/object_shard_physics_bridge.gd")
var original_capacity: int = 0
var held_bridge: RefCounted
var backend_baseline: Dictionary = {}
const BACKEND_COUNTERS: Array[String] = ["collision_objects","shapes","physics_engine_shapes","spaces",
	"physics_worlds","joints","fluids","ids"]

func _backend_resources() -> Dictionary:
	var result: Dictionary = ClassDB.class_call_static(Bridge.RAPIER,&"get_stats")
	for key: String in BACKEND_COUNTERS:
		f.expect(typeof(result.get(key))==TYPE_INT and int(result[key])>=0,
			"selected Rapier exposes the actual nonnegative resource census for "+key)
	return result

func _owned_wood(source: Dictionary) -> int:
	var count: int = 0
	for shard: Dictionary in source.get("shards",[]):
		if not shard.get("owns_inventory",false): continue
		for material: int in shard.get("materials",PackedByteArray()):
			if material==Setup.WOOD: count += 1
	return count

func _clock() -> Dictionary:
	return {"native_tick":f.tick(),"physical_steps":f.runtime().physical_steps,
		"main_steps":f.host.rapier_bridge.manual_step_count(),
		"actor_tick":f.host.physical_actor_session.tick if f.host.physical_actor_session!=null else -1}

func _resources(bridge: RefCounted) -> Dictionary:
	var body_shapes: int = 0
	var terrain_shapes: int = 0
	var readback_matches: bool = true
	var identities: Array[int] = []
	for row: Dictionary in bridge.bodies.values():
		body_shapes += row.shapes.size()
		identities.append(row.rid.get_id())
		readback_matches = readback_matches and PhysicsServer2D.body_get_shape_count(row.rid)==row.shapes.size()
	for row: Dictionary in bridge.terrain.values():
		terrain_shapes += row.shapes.size()
		identities.append(row.rid.get_id())
		readback_matches = readback_matches and PhysicsServer2D.body_get_shape_count(row.rid)==row.shapes.size()
	return {"bodies":bridge.bodies.size(),"body_shapes":body_shapes,"terrain":bridge.terrain.size(),
		"terrain_shapes":terrain_shapes,"readback_matches":readback_matches,"compound_rids":identities,
		"borrowed_main_space":bridge.space.get_id() if bridge.space.is_valid() else 0}

func _install_refusal_start() -> bool:
	var authored: Dictionary = Setup.fresh(PackedInt32Array(f.bench.applied.liquid_policy),Vector2i(512,512))
	authored.edits = [[0,464,512,48,1],[0,0,3,512,1],[509,0,3,512,1],
		[20,120,8,8,Setup.WOOD],[29,120,8,8,Setup.WOOD],[28,123,1,1,Setup.WOOD]]
	authored.actors = [Setup.instance(Setup.BARREL,1,Vector2(408,432))]
	authored.next_id = 2
	authored.selected = 1
	if not f.expect(f.bench.apply(authored),"ordinary authored dumbbell admitted before physical refusal"): return false
	if not await f.until(f.installed,"refusal specimen World installed") or not f.play(): return false
	if not await f.until(func(): return f.body_count()==1,"connected native dumbbell becomes one real Rapier body"): return false
	return await f.pause()

func _run() -> void:
	f = Fixture.new(self)
	# Materialize the SceneTree's ordinary viewport World before the baseline;
	# it outlives the application host and is not an ObjectShard-owned resource.
	f.expect(root.world_2d.space.is_valid(),"ordinary viewport World exists before the application resource baseline")
	backend_baseline = _backend_resources()
	if not await f.open("tower") or not await _install_refusal_start():
		await _finish(); return
	held_bridge = f.runtime().bridge
	original_capacity = held_bridge.body_capacity
	f.expect(original_capacity==16 and int(f.runtime().capabilities.get("max_bodies",0))==16,
		"native and shared Main structural capacities remain sixteen before fault injection")
	f.expect(Setup.MAX_RUNS==32768 and Setup.MAX_STAMPS==32768 and Bridge.MAX_SHAPES_PER_BODY==512,
		"authored rectangle and per-body collision-shape limits remain distinct and unchanged")
	evidence.baseline_inventory = await f.validate_quantity_ledger()
	f.expect(f.material_count(Setup.WOOD)==129 and _owned_wood(f.frame())==129,
		"all 129 authored Wood cells belong exclusively to the actual native material body")
	var target: Dictionary = _target_for_source(Vector2i(28,123))
	if not f.expect(not target.is_empty(),"one bridge cell has an exact displayed material witness"):
		await _finish(); return
	var parent_id: int = int(target.owner)
	var old_native: int = int(f.runtime().capabilities.native_instance_id)
	var old_generation: int = int(f.frame().world_generation)
	var old_session: int = int(f.frame().session)
	var old_incarnation: int = int(f.frame().world_incarnation)
	var old_observation: Dictionary = f.runtime().visible_observation().duplicate(true)
	var resources_before: Dictionary = _resources(held_bridge)
	var parent_rid: RID = held_bridge.bodies[parent_id].rid
	f.expect(resources_before.readback_matches and int(resources_before.body_shapes)>0,
		"every admitted material and terrain shape has an actual backend readback")
	# Native still has fifteen free body slots. Refusal therefore occurs only
	# at the physical reservation boundary after native child preparation.
	held_bridge.body_capacity = 1
	var queued: Dictionary = f.bench.object_shard_m4_action(target.position,"erase",f.runtime().visible_observation(),target)
	if not f.expect(queued.get("ok",false),"ordinary one-cell destruction enters the actual exclusive owner"):
		await _finish(); return
	if not f.play():
		await _finish(); return
	var deadline: int = Time.get_ticks_msec()+Fixture.Watchdogs.milliseconds("operation_seconds")
	while f.runtime().held_reason.is_empty() and Time.get_ticks_msec()<deadline:
		await process_frame
	if not f.expect(f.runtime().held_reason=="RapierReservationRefused",
		"failed child reconstruction enters an explicit protective reservation hold"):
		await _finish(); return
	var child: Dictionary = _fragment_child(parent_id)
	var parent: Dictionary = _shard(parent_id)
	f.expect(f.runtime().last_receipt.get("detail",{}).get("outcome")=="ShapeCapacity",
		"actual physical capacity refusal is retained as the reason for the hold")
	f.expect(not child.is_empty() and child.get("lifecycle")=="Prepared" and not child.get("owns_inventory",true),
		"prepared native child owns no source inventory before physical reservation")
	f.expect(parent.get("owns_inventory",false) and int(parent.get("islands",0))==2 and _owned_wood(f.frame())==128,
		"parent retains both surviving islands and debits exactly the single destroyed Wood cell")
	f.expect(f.body_count()==1 and held_bridge.bodies[parent_id].rid==parent_rid \
		and not held_bridge.bodies.has(int(child.get("id",0))),
		"refused child creates no collider and retains the existing parent physical lifetime")
	f.expect(int(f.runtime().capabilities.native_instance_id)==old_native and int(f.frame().session)==old_session,
		"refused reconstruction retains its exact native World and structural session")
	var inspection: Dictionary = f.runtime().request_inventory_inspection()
	f.expect(not inspection.get("ok",false) and inspection.get("outcome")=="WaitForPhysicalReceipt",
		"unresolved physical ownership cannot advertise a completed raw inventory census")
	var held_clock: Dictionary = _clock()
	f.expect(held_clock.actor_tick>=0 and not f.bench.actor_observation(1).is_empty(),
		"ordinary actor remains independently admitted beside the refused material child")
	for iteration: int in range(24):
		f.runtime().acquire_interval()
		await process_frame
	f.expect(_clock()==held_clock and not f.runtime().physics_ready(),
		"repeated ordinary admission attempts advance no native, actor or Rapier time while reconstruction is held")
	var resources_held: Dictionary = _resources(held_bridge)
	var backend_held: Dictionary = _backend_resources()
	f.expect(resources_held.readback_matches and resources_held.bodies==1,
		"held native parent retains the actual current collider census")
	f.expect(int(backend_held.collision_objects)>=int(resources_held.bodies)+int(resources_held.terrain) \
		and int(backend_held.shapes)>=int(resources_held.body_shapes)+int(resources_held.terrain_shapes),
		"backend allocation census includes every held material and terrain compound")
	evidence.refusal = {"native_owner":old_native,"session":old_session,"world_generation":old_generation,
		"target":target,"queued":queued,"held_receipt":f.runtime().last_receipt.duplicate(true),
		"parent":parent.duplicate(true),"prepared_child":child.duplicate(true),"owned_wood":_owned_wood(f.frame()),
		"clocks":held_clock,"resources_before":resources_before,"resources_held":resources_held,
		"inventory_refusal":inspection,"backend_baseline":backend_baseline,"backend_held":backend_held,
		"fault":"test-local physical body budget 1; native capacity remains 16"}
	# A capacity disagreement is an integration fault, not successful gameplay.
	# Ordinary whole-World replacement must still retire unrelated resources.
	held_bridge.body_capacity = original_capacity
	if not f.expect(f.bench.restore_start(),"ordinary Restore start remains available after refused child reconstruction"):
		await _finish(); return
	# The general fixture wait deliberately fails immediately on a held owner.
	# Here that is the expected predecessor state while its asynchronous ordinary
	# replacement is in flight, so wait for the actual replacement boundary.
	deadline = Time.get_ticks_msec()+Fixture.Watchdogs.milliseconds("operation_seconds")
	while not f.installed() and Time.get_ticks_msec()<deadline:
		await process_frame
	if not f.expect(f.installed(),"replacement retires the held owner and installs its authored successor"):
		await _finish(); return
	var retired: Dictionary = _resources(held_bridge)
	f.expect(retired.bodies==0 and retired.body_shapes==0 and retired.terrain==0 and retired.terrain_shapes==0,
		"replacement retires every admitted material body and terrain compound from the failed session")
	f.expect(f.bench.object_shard_m4_port.pending_count()==0 and f.runtime().held_reason.is_empty(),
		"replacement retires queued source receipts and clears the failed-owner hold")
	if not f.play() or not await f.until(func(): return f.body_count()>0 and f.runtime().owns_terrain(),
		"fresh ordinary owner can admit physical bodies after exceptional retirement") or not await f.pause():
		await _finish(); return
	f.expect(int(f.frame().world_generation)>old_generation and int(f.frame().session)!=old_session \
		and int(f.frame().world_incarnation)!=old_incarnation \
		and int(f.runtime().capabilities.native_instance_id)!=0,
		"successor uses fresh World generation, incarnation and structural lifetime")
	# Restore may reuse the native adapter object. Its World incarnation and
	# structural session are the retired ownership boundaries, not ObjectID churn.
	var successor_wood: int = f.material_count(Setup.WOOD)
	var stale: Dictionary = f.bench.object_shard_m4_action(target.position,"erase",old_observation,target)
	f.expect(not stale.get("ok",false) and f.material_count(Setup.WOOD)==successor_wood,
		"retired source witness cannot debit the replacement World through a retained adapter")
	var successor_resources: Dictionary = _resources(held_bridge)
	for retired_rid: int in resources_held.compound_rids:
		f.expect(retired_rid not in successor_resources.compound_rids,
			"no retired material or terrain RID is retained by the successor owner")
	f.validate_physics()
	evidence.successor_inventory = await f.validate_quantity_ledger()
	evidence.retirement = {"after_replacement":retired,"successor":successor_resources,
		"world_generation":f.frame().world_generation,"session":f.frame().session,
		"world_incarnation":f.frame().world_incarnation,"native_instance_id":f.runtime().capabilities.native_instance_id,
		"same_native_adapter":int(f.runtime().capabilities.native_instance_id)==old_native,"stale_refusal":stale}
	await _finish()

func _finish() -> void:
	if held_bridge!=null and original_capacity>0: held_bridge.body_capacity = original_capacity
	if f!=null:
		f.validate_display()
		evidence.display_coherence=f.display_witness()
		evidence.inventory_witnesses=f.inventory_witnesses
		await f.close()
	if held_bridge!=null:
		var closed: Dictionary = _resources(held_bridge)
		f.expect(closed.bodies==0 and closed.body_shapes==0 and closed.terrain==0 and closed.terrain_shapes==0 \
			and closed.borrowed_main_space==0,"natural host shutdown leaves no admitted bridge resource or borrowed-space reference")
		evidence.closed_resources=closed
		var backend_closed: Dictionary = _backend_resources()
		for key: String in BACKEND_COUNTERS:
			f.expect(backend_closed[key]==backend_baseline[key],
				"natural host shutdown restores the actual backend resource baseline for "+key)
		evidence.backend_closed=backend_closed
		# Deliberately allocate one untracked backend shape after all owners are
		# closed. Empty bridge maps must not conceal it from the independent census.
		var orphan_control: RID = PhysicsServer2D.rectangle_shape_create()
		PhysicsServer2D.shape_set_data(orphan_control,Vector2.ONE)
		var untracked: Dictionary = _backend_resources()
		f.expect(int(untracked.shapes)==int(backend_closed.shapes)+1 \
			and int(untracked.ids)==int(backend_closed.ids)+1 and held_bridge.bodies.is_empty(),
			"deliberate untracked backend shape is detected despite empty bridge bookkeeping")
		PhysicsServer2D.free_rid(orphan_control)
		var cleaned_control: Dictionary = _backend_resources()
		f.expect(cleaned_control==backend_closed,"negative-control backend shape is independently retired without residue")
		evidence.backend_negative_control={"untracked_shape":untracked,"cleaned":cleaned_control}
	print(JSON.stringify({"schema":"objectshard-m4-reconstruction-refusal-v1","checks":f.checks,"failures":f.failures,
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"evidence":evidence,
		"scope":"actual native-prepared fragment, refused Rapier reservation, retained source custody, whole-World recovery and exact selected-backend resource retirement"}))
	quit(0 if f.failures.is_empty() else 1)
