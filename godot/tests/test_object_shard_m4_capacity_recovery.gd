extends SceneTree

# Saturate the real M4 rigid-body budget, mutate one live carrier into two
# islands while no rigid slot is available, then free exactly one slot through
# the existing settled-reabsorption protocol. The deferred child must be
# admitted later without duplicating or losing surviving material.
const Fixture = preload("res://tests/support/object_shard_m4_workbench_fixture.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
var f: RefCounted
var evidence: Dictionary = {}

func _initialize() -> void:
	_run.call_deferred()

func _special_shard() -> Dictionary:
	for shard: Dictionary in f.frame().get("shards",[]):
		if int(shard.get("origin_x",-1))==20 and int(shard.get("origin_y",-1))==120:
			return shard
	return {}

func _shard(id: int) -> Dictionary:
	for shard: Dictionary in f.frame().get("shards",[]):
		if int(shard.get("id",0))==id: return shard
	return {}

func _fragment_child(parent: int) -> Dictionary:
	for shard: Dictionary in f.frame().get("shards",[]):
		if bool(shard.get("fragment",false)) and int(shard.get("source_parent_id",0))==parent:
			return shard
	return {}

func _target_for_source(position: Vector2i) -> Dictionary:
	for shard: Dictionary in f.runtime().publication.get("shards",[]):
		if not shard.get("owns_inventory",false): continue
		var local: Vector2i = position-Vector2i(int(shard.origin_x),int(shard.origin_y))
		if local.x<0 or local.y<0 or local.x>=int(shard.width) or local.y>=int(shard.height): continue
		var index: int = local.y*int(shard.width)+local.x
		if int(shard.roles[index])!=1: continue
		var pose := Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y)))
		var pixel := Vector2i((pose*(Vector2(local)+Vector2(0.5,0.5))).floor())
		for y: int in range(-1,2):
			for x: int in range(-1,2):
				var target: Dictionary = f.runtime().visible_target(pixel+Vector2i(x,y))
				if target.get("owner")==int(shard.id) and target.get("cell")==index: return target
	return {}

func _target_for_shard(shard: Dictionary) -> Dictionary:
	if shard.is_empty(): return {}
	var roles: PackedInt32Array = shard.get("roles",PackedInt32Array())
	var width: int = int(shard.width)
	for index: int in range(roles.size()):
		if int(roles[index])!=1: continue
		var local := Vector2i(index%width,int(index/width))
		var pose := Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y)))
		var pixel := Vector2i((pose*(Vector2(local)+Vector2(0.5,0.5))).floor())
		for y: int in range(-1,2):
			for x: int in range(-1,2):
				var target: Dictionary = f.runtime().visible_target(pixel+Vector2i(x,y))
				if target.get("owner")==int(shard.id) and target.get("cell")==index: return target
	return {}

func _settled_other(parent: int) -> Dictionary:
	for shard: Dictionary in f.frame().get("shards",[]):
		if int(shard.get("id",0))==parent or not shard.get("has_body",false): continue
		var angle: float = wrapf(float(shard.rotation),-PI,PI)
		if int(shard.get("pose_serial",0))>0 and bool(shard.get("sleeping",false)) \
				and Vector2(float(shard.vx),float(shard.vy)).length()<=0.25 \
				and absf(float(shard.angular_velocity))<=0.01 \
				and absf(angle-roundf(angle/(PI/2.0))*(PI/2.0))<=0.001:
			return shard
	return {}

func _child_physical_snapshot(id: int) -> Dictionary:
	var native: Dictionary = _shard(id)
	var body: Dictionary = f.runtime().bridge.bodies.get(id,{})
	if native.is_empty() or body.is_empty(): return {"valid":false,"reason":"native or installed child absent"}
	var rid: RID = body.rid
	if not rid.is_valid(): return {"valid":false,"reason":"child RID absent"}
	var displayed: Dictionary = {}
	for row: Dictionary in f.runtime().publication.get("shards",[]):
		if int(row.get("id",0))==id: displayed=row
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var shapes: Array[int] = []
	var installed_shapes: Array[int] = []
	var shape_values: Array[Dictionary] = []
	var geometry_matches: bool = true
	for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
		var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
		var data: Variant = PhysicsServer2D.shape_get_data(shape)
		var local: Transform2D = PhysicsServer2D.body_get_shape_transform(rid,index)
		var matches: bool = false
		var actual_half := Vector2.ZERO
		var offset: int = index*4
		if typeof(data)==TYPE_VECTOR2 and offset+3<native.rectangles.size():
			actual_half=data
			var half := Vector2(float(native.rectangles[offset+2]),float(native.rectangles[offset+3]))*0.5
			var center := Vector2(float(native.rectangles[offset]),float(native.rectangles[offset+1]))+half
			matches=actual_half.is_equal_approx(half) and local.is_equal_approx(Transform2D(0,center))
		geometry_matches=geometry_matches and matches
		shapes.append(shape.get_id())
		shape_values.append({"rid":shape.get_id(),"half_extents":[actual_half.x,actual_half.y],
			"local_transform":[local.x.x,local.x.y,local.y.x,local.y.y,local.origin.x,local.origin.y],
			"matches_native":matches})
	for shape: RID in body.shapes: installed_shapes.append(shape.get_id())
	var mass: float = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS)
	var inertia: float = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA)
	var center: Vector2 = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	var valid: bool = bool(native.get("has_body",false)) and bool(body.get("active",false)) \
		and geometry_matches and not shapes.is_empty() and shapes==installed_shapes and shapes.size()*4==native.rectangles.size() \
		and PhysicsServer2D.body_get_space(rid)==f.runtime().bridge.space \
		and PhysicsServer2D.body_get_mode(rid)==PhysicsServer2D.BODY_MODE_RIGID \
		and PhysicsServer2D.body_get_collision_layer(rid)==1 and PhysicsServer2D.body_get_collision_mask(rid)==1 \
		and body.body_generation==native.body_generation and body.generation==native.generation \
		and body.geometry_revision==native.geometry_revision and native.applied_physics_revision==native.geometry_revision \
		and body.geometry_digest==native.shape_digest \
		and displayed.get("body_generation")==native.body_generation \
		and displayed.get("geometry_revision")==native.geometry_revision \
		and displayed.get("material_revision")==native.material_revision \
		and displayed.get("pose_serial")==native.pose_serial \
		and absf(mass-float(native.mass))<0.001 \
		and center.distance_to(Vector2(float(native.com_x),float(native.com_y)))<0.001 \
		and absf(inertia-float(native.inertia))<=maxf(0.001,float(native.inertia)*0.00001) \
		and pose.origin.distance_to(Vector2(float(native.position_x),float(native.position_y)))<0.001 \
		and absf(wrapf(pose.get_rotation()-float(native.rotation),-PI,PI))<0.0001
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	return {"valid":valid,"id":id,"rid":rid.get_id(),"shape_rids":shapes,"shape_values":shape_values,
		"native_rectangles":native.rectangles,
		"body_generation":native.body_generation,"geometry_revision":native.geometry_revision,
		"material_revision":native.material_revision,"pose_serial":native.pose_serial,
		"mass":mass,"inertia":inertia,"center_of_mass":[center.x,center.y],
		"publication_sequence":f.runtime().publication.get("publication_sequence"),
		"pose":[pose.origin.x,pose.origin.y,pose.get_rotation()],"velocity":[velocity.x,velocity.y],
		"angular_velocity":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"sleeping":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING)}

func _continue_recovered_child(id: int) -> bool:
	var before: Dictionary = _child_physical_snapshot(id)
	evidence.post_return_motion={"before":before}
	if not f.expect(before.valid,"newly admitted child has exact native and actual backend geometry"): return false
	var rid: RID = f.runtime().bridge.bodies[id].rid
	var before_tick: int = f.tick()
	var before_intervals: int = f.runtime().physical_intervals
	var before_steps: int = f.runtime().physical_steps
	if not f.play() or not await f.advance(24,"recovered child continues through twenty-four genuine native intervals") \
		or not await f.pause(): return false
	var after: Dictionary = _child_physical_snapshot(id)
	if not f.expect(after.valid and after.rid==before.rid and after.shape_rids==before.shape_rids \
		and after.body_generation==before.body_generation and after.geometry_revision==before.geometry_revision \
		and after.material_revision==before.material_revision and int(after.pose_serial)>int(before.pose_serial) \
		and int(after.publication_sequence)>int(before.publication_sequence),
		"same recovered child collider survives with newer acknowledged native pose and displayed publication"): return false
	f.expect(f.tick()>=before_tick+24 and f.runtime().physical_intervals>=before_intervals+24 \
		and f.runtime().physical_steps>before_steps and f.runtime().held_reason.is_empty() \
		and f.body_count()==16 and f.material_count(7)==1088,
		"post-return native and physical clocks advance without a hold or inventory change")
	var query := PhysicsTestMotionParameters2D.new()
	query.from=PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	query.motion=Vector2(0,0.1)
	query.margin=0.001
	query.recovery_as_collision=true
	var contact := PhysicsTestMotionResult2D.new()
	var hit: bool = PhysicsServer2D.body_test_motion(rid,query,contact)
	var kind: String = "none"
	if hit:
		for terrain: Dictionary in f.runtime().bridge.terrain.values():
			if terrain.rid==contact.get_collider_rid(): kind="terrain"
		for other: Dictionary in f.runtime().bridge.bodies.values():
			if other.rid!=rid and other.rid==contact.get_collider_rid(): kind="coherent body"
	var distance: float = Vector2(before.pose[0],before.pose[1]).distance_to(Vector2(after.pose[0],after.pose[1]))
	var angle: float = absf(wrapf(float(after.pose[2])-float(before.pose[2]),-PI,PI))
	var moved: bool = distance>0.01 or angle>0.0001
	var supported: bool = hit and kind!="none" and contact.get_collision_normal().y < -0.5
	var stationary_supported: bool = supported and Vector2(after.velocity[0],after.velocity[1]).length()<=0.25 \
		and absf(float(after.angular_velocity))<=0.01
	f.expect(moved or stationary_supported,"continued recovered child has observed motion or actual supported stationary contact")
	# Only after the untouched admitted child completed its positive window and
	# contact query, remove its actual collider at this final paused boundary.
	# Restore the same resources/transforms without an intervening callback.
	var shapes: Array[RID] = []
	var transforms: Array[Transform2D] = []
	for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
		shapes.append(PhysicsServer2D.body_get_shape(rid,index))
		transforms.append(PhysicsServer2D.body_get_shape_transform(rid,index))
	PhysicsServer2D.body_clear_shapes(rid)
	var missing_collider: Dictionary = _child_physical_snapshot(id)
	for index: int in range(shapes.size()):
		PhysicsServer2D.body_add_shape(rid,shapes[index],transforms[index])
	var restored: Dictionary = _child_physical_snapshot(id)
	f.expect(not missing_collider.valid and missing_collider.shape_rids.is_empty() \
		and restored.valid and restored.shape_rids==after.shape_rids and restored.rid==after.rid,
		"real missing-collider negative is rejected and original child geometry restores after the positive witness")
	evidence.post_return_motion={"before":before,"after":after,"missing_collider_control":missing_collider,
		"restored":restored,"native_intervals":f.tick()-before_tick,
		"physical_intervals":f.runtime().physical_intervals-before_intervals,"physical_steps":f.runtime().physical_steps-before_steps,
		"distance":distance,"angle_change":angle,"observed_motion":moved,"supported_contact":supported,
		"stationary_supported_contact":stationary_supported,"negative_control_after_positive":true,
		"contact_kind":kind,"contact_normal":contact.get_collision_normal() if hit else Vector2.ZERO,
		"scope":"actual continued integration; an already settled child is not forced to move"}
	return f.failures.is_empty()

func _install_saturated_start() -> bool:
	if not await f.pause(): return false
	var authored: Dictionary = Setup.fresh(PackedInt32Array(f.bench.applied.liquid_policy),Vector2i(512,512))
	authored.edits = [[0,464,512,48,1],[0,0,3,512,1],[509,0,3,512,1],
		[20,120,8,8,7],[29,120,8,8,7],[28,123,1,1,7]]
	for i: int in range(15):
		var x: int = 54+i*28
		var y: int = 112+(i%3)*28
		authored.edits.append([x,y,8,8,7])
	if not f.expect(f.bench.apply(authored),"capacity fixture admitted through ordinary Workbench apply"): return false
	if not await f.until(f.installed,"capacity fixture World installed"): return false
	f.bench.set_camera(2)
	if not f.play(): return false
	if not await f.until(func(): return f.runtime().owns_terrain(),"ordinary owner adopts capacity fixture terrain"): return false
	if not await f.until(func(): return f.body_count()==16,"all sixteen supported M4 material-body slots are occupied"): return false
	if not await f.pause(): return false
	return f.expect(int(f.runtime().capabilities.get("max_bodies",0))==16 and f.body_count()==16,
		"advertised and actual rigid-body capacity agree at sixteen")

func _run() -> void:
	f = Fixture.new(self)
	if not await f.open("tower") or not await _install_saturated_start():
		await _finish()
		return
	if not f.expect(f.whole_canvas_coherent() and f.material_count(7)==1089,
		"the complete 512-by-512 canvas and sixteen carriers contain all 1089 authored Wood cells"):
		await _finish()
		return
	var before_inventory: Dictionary = await f.validate_quantity_ledger()
	var before_counts: PackedInt64Array = before_inventory.get("total_material_counts",PackedInt64Array())
	if not f.expect(before_counts.size()>7 and before_counts[7]==1089,
		"independent raw World and owned inventories confirm the authored Wood baseline"):
		await _finish()
		return
	# Do not identify the carrier by authored storage origin: promotion/geometry
	# publication may normalize retained storage. The exact displayed bridge-cell
	# witness is the production ownership identity and remains valid after that
	# normalization.
	var target: Dictionary = _target_for_source(Vector2i(28,123))
	if not f.expect(not target.is_empty(),"single bridge cell has an exact displayed native witness"):
		await _finish()
		return
	var parent_id: int = int(target.owner)
	var parent: Dictionary = _shard(parent_id)
	if not f.expect(parent_id>0 and not parent.is_empty(),"bridge witness resolves its connected saturated parent"):
		await _finish()
		return
	var before_wood: int = f.material_count(7)
	if not f.expect(f.whole_canvas_coherent() and before_wood==1089,
		"the latest source-bound census still contains all authored Wood before the edit"):
		await _finish()
		return
	var before_identity: Dictionary = f.runtime().visible_observation().duplicate(true)
	var before_native_instance: int = int(f.runtime().capabilities.get("native_instance_id",0))
	evidence.before_edit = {"material_count":before_wood,"image_extent":f.host.image.get_size(),
		"source":before_identity,"native_instance_id":before_native_instance,"target":target.duplicate(true),
		"next_transaction":f.runtime().publication.get("next_transaction")}
	var before_refusals: int = int(f.frame().get("metrics",{}).get("fragment_refusals",0))
	var before_results: int = f.bench.object_shard_m4_port.results.size()
	var queued: Dictionary = f.bench.object_shard_m4_action(target.position,"erase",f.runtime().visible_observation(),target)
	var wait_condition_observed: bool = f.bench.object_shard_m4_port.pending_count()>0 or not f.runtime().physics_ready()
	if not f.expect(queued.get("ok",false) and f.bench.object_shard_m4_port.pending_count()==1,
		"paused saturated edit queues one authenticated owner transaction"):
		await _finish()
		return
	if not await f.until(func(): return f.bench.object_shard_m4_port.results.size()>before_results \
			and f.bench.object_shard_m4_port.pending_count()==0 and f.runtime().physics_ready() and f.coherent() \
			and f.bench.object_shard_m4_port.latest_edit_presented(f.runtime().publication,f.runtime().capabilities),
		"paused WaitingForPhysicalReceipt condition drains to an installed coherent receipt"):
		await _finish()
		return
	var terminal: Dictionary = f.bench.object_shard_m4_port.results[before_results]
	f.expect(terminal.get("outcome")=="Applied","capacity-saturated bridge removal has an Applied native receipt")
	# An authenticated Applied receipt may arrive while Main still retains a
	# coherent older material publication. Match this transaction and its actual
	# installed geometry before taking the independent one-cell census.
	if not await f.pause():
		await _finish()
		return
	var native_receipt: Dictionary = terminal.get("native_receipt",{})
	var visible: Dictionary = f.runtime().publication
	var visible_parent: Dictionary = {}
	for candidate: Dictionary in visible.get("shards",[]):
		if int(candidate.get("id",0))==parent_id: visible_parent=candidate
	var installed_parent: Dictionary = f.runtime().bridge.bodies.get(parent_id,{})
	var transaction: int = int(native_receipt.get("transaction_id",0))
	f.expect(transaction>0 and int(visible.get("next_transaction",0))>transaction,
		"displayed publication independently follows the exact acknowledged edit transaction")
	f.expect(before_native_instance!=0 and native_receipt.get("native_instance_id")==before_native_instance \
		and f.runtime().capabilities.get("native_instance_id")==before_native_instance,
		"bridge removal retains its exact native World owner")
	for key: String in ["world_generation","session","owner_epoch","shard_session","world_incarnation","transport_generation"]:
		f.expect(before_identity.has(key) and native_receipt.get(key)==before_identity[key] \
			and visible.get(key)==before_identity[key],"acknowledged and displayed bridge removal preserve "+key)
	f.expect(native_receipt.get("owner")==parent_id and visible_parent.get("id")==parent_id \
		and native_receipt.get("generation")==target.get("generation") \
		and native_receipt.get("body_generation")==target.get("body_generation") \
		and visible_parent.get("generation")==target.get("generation") \
		and visible_parent.get("body_generation")==target.get("body_generation") \
		and installed_parent.get("generation")==target.get("generation") \
		and installed_parent.get("body_generation")==target.get("body_generation"),
		"receipt, displayed carrier and installed body retain the exact target lifetime")
	var acknowledged_geometry: int = int(native_receipt.get("geometry_revision",0))
	f.expect(acknowledged_geometry>int(target.get("geometry_revision",0)) \
		and int(native_receipt.get("material_revision",0))>int(target.get("material_revision",0)) \
		and visible_parent.get("geometry_revision")==acknowledged_geometry \
		and visible_parent.get("applied_physics_revision")==acknowledged_geometry \
		and installed_parent.get("geometry_revision")==acknowledged_geometry \
		and visible_parent.get("material_revision")==native_receipt.get("material_revision"),
		"exact acknowledged material and collider revisions are installed before the Wood census")
	var visible_materials: PackedByteArray = visible_parent.get("materials",PackedByteArray())
	var edited_cell: int = int(target.get("cell",-1))
	f.expect(edited_cell>=0 and native_receipt.get("cell")==edited_cell \
		and edited_cell<visible_materials.size() and visible_materials[edited_cell]==0,
		"the exact witnessed bridge cell is Empty in the acknowledged visible carrier")
	f.expect(f.whole_canvas_coherent() and f.material_count(7)>=0,
		"post-edit Wood census observes the complete coherent canvas")
	evidence.after_edit = {"material_count":f.material_count(7),"image_extent":f.host.image.get_size(),
		"source":f.runtime().visible_observation(),"next_transaction":visible.get("next_transaction"),
		"native_receipt":native_receipt.duplicate(true),"installed_geometry_revision":installed_parent.get("geometry_revision")}
	f.expect(wait_condition_observed,"the saturated paused edit actually entered the physical-receipt wait boundary")
	f.expect(f.body_count()==16,"no seventeenth rigid body is fabricated while capacity is full")
	f.expect(f.material_count(7)==before_wood-1,"only the intentionally erased bridge cell leaves Wood inventory")
	if not f.play() or not await f.advance(1,"one real interval after saturated edit") or not await f.pause():
		await _finish()
		return
	if not await f.until(func():
		var current: Dictionary = _shard(parent_id)
		return not current.is_empty() and bool(current.get("fragment_deferred",false)) and bool(current.get("split_pending",false)),
		"split is explicitly deferred in its physical parent when all body slots are occupied"):
		await _finish()
		return
	var deferred: Dictionary = _shard(parent_id)
	f.expect(int(deferred.get("islands",0))>=2 and f.body_count()==16,
		"deferred parent retains the disconnected islands without exceeding body capacity")
	f.expect(int(f.frame().get("metrics",{}).get("fragment_refusals",0))>before_refusals,
		"native metrics record the BodySlots fragmentation refusal")
	evidence.saturated = {"body_count":f.body_count(),"parent":deferred.duplicate(true),
		"edit_receipt":terminal.duplicate(true),"wait_condition_observed":wait_condition_observed,
		"fragment_refusals":f.frame().get("metrics",{}).get("fragment_refusals",0)}
	await f.validate_quantity_ledger()
	if not f.failures.is_empty():
		await _finish()
		return

	if not f.play() or not await f.advance(120,"saturated carriers receive real physical settling time"):
		await _finish()
		return
	if not await f.until(func(): return not _settled_other(parent_id).is_empty(),
		"an unrelated saturated carrier settles slowly and quarter-turn aligned"):
		await _finish()
		return
	if not await f.pause():
		await _finish()
		return
	var settled: Dictionary = _settled_other(parent_id)
	var settle_target: Dictionary = _target_for_shard(settled)
	if not f.expect(not settle_target.is_empty(),"settled slot donor has an exact displayed structural witness"):
		await _finish()
		return
	var reabsorb: Dictionary = f.runtime().request_reabsorption(settle_target.position)
	if not f.expect(reabsorb.get("ok",false),"existing settled-reabsorption protocol accepts one slot donor"):
		await _finish()
		return
	if not await f.until(func(): return f.runtime().last_reabsorption_receipt.get("applied",false),
		"freeze, World credit, physical retirement and terrain acknowledgement release the donor slot"):
		await _finish()
		return
	var returned: Dictionary = f.runtime().last_reabsorption_receipt.duplicate(true)
	f.expect(returned.get("world_committed",false) and int(returned.get("retired_inventory_cells",-1))==0,
		"slot donor retires only after World owns every returned material cell")
	evidence.reabsorption = {"donor_id":settled.get("id"),"receipt":returned,
		"body_count_at_observation":f.body_count()}

	if not f.play():
		await _finish()
		return
	if not await f.until(func(): return f.body_count()==16 and not _fragment_child(parent_id).is_empty() \
			and not bool(_shard(parent_id).get("fragment_deferred",true)),
		"deferred split consumes the newly available slot and becomes a real child body"):
		await _finish()
		return
	if not await f.pause():
		await _finish()
		return
	var child: Dictionary = _fragment_child(parent_id)
	f.expect(int(child.get("source_parent_id",0))==parent_id and child.get("has_body",false),
		"recovered child preserves the exact native parent ownership transfer")
	f.expect(f.material_count(7)==before_wood-1,
		"reabsorption and delayed fragmentation preserve every surviving Wood cell")
	evidence.recovered = {"body_count":f.body_count(),"parent":_shard(parent_id).duplicate(true),
		"child":child.duplicate(true),"material_count":f.material_count(7)}
	if not await _continue_recovered_child(int(child.id)):
		await _finish()
		return
	await f.validate_quantity_ledger()
	if not f.failures.is_empty():
		await _finish()
		return

	var old_generation: int = int(f.diagnostics().get("world_generation",0))
	var old_session: int = int(f.frame().get("session",0))
	if not f.expect(f.bench.restore_start(),"whole authored start replacement is admitted from saturated live ownership"):
		await _finish()
		return
	if not await f.until(f.installed,"replacement authored World is committed"):
		await _finish()
		return
	f.expect(f.body_count()==0 and f.bench.object_shard_m4_port.pending_count()==0,
		"scene replacement retires every previous physical body and pending edit receipt before new play")
	if not f.play():
		await _finish()
		return
	if not await f.until(func(): return int(f.diagnostics().get("world_generation",0))>old_generation \
			and int(f.frame().get("session",0))!=old_session,
		"replacement owns a fresh World generation and shard session"):
		await _finish()
		return
	await f.pause()
	evidence.replacement = {"old_generation":old_generation,"new_generation":f.diagnostics().get("world_generation",0),
		"old_session":old_session,"new_session":f.frame().get("session",0),
		"pending":f.bench.object_shard_m4_port.pending_count()}
	await _finish()

func _finish() -> void:
	f.validate_display()
	evidence.display_coherence = f.display_witness()
	evidence.inventory_witnesses = f.inventory_witnesses
	await f.close()
	print(JSON.stringify({"schema":"objectshard-m4-capacity-recovery-v1",
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"checks":f.checks,"failures":f.failures,"evidence":evidence,
		"scope":"actual ordinary Workbench 16-body saturation, paused edit receipt, deferred split, settled reabsorption slot release and owner replacement"}))
	quit(0 if f.failures.is_empty() else 1)
