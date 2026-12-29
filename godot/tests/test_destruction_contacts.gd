extends "res://tests/test_workbench_mechanical_shared.gd"

# Use the ordinary Breakable switch and an actual shared-space Scout.
# A small hole changes owned mass and addressable cells, but the solver's
# existing simplified outline bridges it. The slab must still land on the tank.
func shared() -> void:
	var tank: RigidBody2D = host.physical_actor_session.bodies().front()
	var space := PhysicsServer2D.body_get_space(tank.get_rid())
	bench.breakable.want(true)
	if not await until(func() -> bool: return bench.breakable.awake,"Breakable ready"): return
	var owner: RefCounted = controller.material._owner
	var world: Object = controller.material._world
	check(owner._space == space and owner.served_covers and owner.outline_covers,"shared Rapier outlines")
	owner.shared_contact_trace_enabled = true
	var deck := PackedInt32Array([64,192,64,4])
	var boxes := PackedFloat32Array([65,190,70,194, 110,190,117,194, 127.5,191.5,130,193.5])
	var cut := PackedInt32Array([64,192,3,4, 68,192,59,4])
	check(world.cover_lost(deck,cut,Transform2D.IDENTITY,boxes) == PackedInt32Array([0,2]),"a split rectangle wakes only where support was lost")
	check(world.cover_lost(deck,PackedInt32Array([64,192,10,4,74,192,54,4]),Transform2D.IDENTITY,boxes).is_empty(),"repartitioning does not wake sleepers")
	if not check(controller.sever([Vector2i(64,210)]).get("accepted",false),"release the timber directly above Scout"): return
	if not await _advance(3): return
	var rows: Array = controller.material._frame.shards
	if not check(rows.size() == 1,"one slab comes loose"): return
	var slab: Dictionary = rows.front()
	var id := int(slab.id)
	var body: Dictionary = owner._material_bodies[id]
	var rid: RID = body.node.get_rid()
	var shape := PhysicsServer2D.body_get_shape(rid,0)
	var before: PackedFloat32Array = body.placed
	var tick: int = world.get_tick_index()
	var removed: Dictionary = controller.material.action("erase",id,int(slab.width)*6+24)
	if not check(removed.get("accepted",false),"interior edit"): return
	check(body.placed == before and shape == PhysicsServer2D.body_get_shape(rid,0),"intact outer contact retained")
	check(body.revision > slab.geometry_revision and body.node.mass == slab.mass-1 and world.get_tick_index() == tick,"physical mass and geometry acknowledged without delay")
	var pending: Dictionary = world.object_shard_pending_snapshot()
	check(pending.shards.is_empty() and pending.retained_ids.has(id),"no outstanding edits and slab still owned")
	check(world.object_shard_sync_snapshot().shards.size() == 1,"full synchronization snapshot still available")
	if not await _advance(162): return
	var hits: Array = owner.shared_contact_trace()
	var peak := 0.0
	for hit: Dictionary in hits: peak = maxf(peak,hit.impulse.length())
	check(peak > 0 and owner._material_bodies.has(id) and body.node.get_rid() == rid,"the slab exchanged real impulse with Scout and kept its body")
	records.append({"slab":id,"mass":body.node.mass,"hits":hits.size(),"peak_impulse":peak,"turn":controller.completed_intervals})
