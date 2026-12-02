extends SceneTree

# Independent investigative fixture, not part of the frozen owner evaluator.
# Acid is stamped only into ordinary unoccupied terrain. No test supplies a
# pose, edits an owned cell as a proxy for Acid, or steps a second physics space.
const Fixture = preload("res://tests/support/object_shard_m4_workbench_fixture.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const NEIGHBOURS = [Vector2i(-1,0),Vector2i(1,0),Vector2i(0,-1),Vector2i(0,1),
	Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]
var f: RefCounted
var evidence: Dictionary = {"trace":[],"releases":[],"acid_stamps":[],"inventory":{},
	"scope":"reconstructed acid-contact specimen; not exact owner replay or admission qualification"}
var origins: Dictionary = {}
var travel: Dictionary = {}
var terrain_contact: bool = false
var shard_contact: bool = false
var acid_adjacent_samples: int = 0
var track_acid: bool = false
var stage: String = "initial"

func _initialize() -> void:
	_run.call_deferred()

func _material_at(point: Vector2i, pixels: PackedByteArray) -> int:
	if not Rect2i(0,0,512,512).has_point(point): return -1
	var channels: int = pixels.size() / (512*512)
	if channels not in [1,2,4] or pixels.size()!=512*512*channels: return -1
	return int(pixels[(point.y*512+point.x)*channels])

func _accounted(name: String, material: int) -> int:
	var values: PackedInt64Array = f.frame().get("accounting",{}).get(name,PackedInt64Array())
	return int(values[material]) if values.size()>material else -1

func _capture_chemistry(label: String) -> void:
	if DisplayServer.get_name()=="headless": return
	var output: String = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if output.is_empty(): return
	var tick_before: int = f.tick()
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if not f.expect(image!=null and not image.is_empty(),label+": original graphical application frame available"): return
	var png: PackedByteArray = image.save_png_to_buffer()
	if not f.expect(not png.is_empty(),label+": original graphical PNG encoded"): return
	var capture: Dictionary = f._retain_inventory_bytes("chemistry-"+label+".png",png)
	if not f.expect(capture.get("retained",false),label+": original graphical application frame retained"): return
	if not evidence.has("captures"): evidence.captures=[]
	capture.merge({"label":label,"rendered":true,
		"width":image.get_width(),"height":image.get_height(),"tick":f.tick(),
		"world_generation":f.frame().get("world_generation"),
		"publication_sequence":f.frame().get("publication_sequence"),"body_count":f.body_count()})
	evidence.captures.append(capture)
	f.expect(f.tick()==tick_before,"graphical capture does not advance the paused semantic owner")

func _install() -> bool:
	var generation: int = int(f.frame().world_generation)
	var data: Dictionary = Setup.fresh(PackedInt32Array(f.bench.applied.liquid_policy),Vector2i(512,512))
	data.actors = f.bench.applied.actors.duplicate(true)
	data.next_id = f.bench.applied.next_id
	data.selected = f.bench.applied.selected
	# Two wooden lobes are connected through the ordinary rooted hard-surface
	# foundation. Each has one narrow Wood neck at the edge of its plinth.
	# The trapped adjacent Acid cell can corrode that neck without a brush
	# overwrite. The offset centres of mass give genuine fall/topple paths.
	# The lower lobe is released first so the upper has a possible body contact.
	data.edits = [[0,464,512,48,1],[0,0,3,512,1],[509,0,3,512,1],
		[210,403,7,61,1],[214,402,1,1,1],[216,402,1,1,Setup.WOOD],
		[216,401,16,1,Setup.WOOD],[232,396,12,6,Setup.WOOD],
		[249,443,7,21,1],[251,442,1,1,1],[249,442,1,1,Setup.WOOD],
		[232,441,18,1,Setup.WOOD],[220,434,24,7,Setup.WOOD]]
	if not f.expect(f.bench.apply(data),"ordinary authored acid specimen admitted"): return false
	if not await f.until(f.installed,"authored specimen installed"): return false
	f.bench.set_camera(2)
	if not f.play(): return false
	if not await f.until(func(): return int(f.frame().get("world_generation",0))>generation \
		and f.diagnostics().get("attached",false),"new actual native World attached to ordinary Main Rapier"): return false
	if not await f.pause(): return false
	if not f.expect(f.body_count()==0 and f.material_count(Setup.WOOD)>0,
		"initial coherent grounded structures have not been promoted"): return false
	evidence.inventory.before = await f.validate_quantity_ledger()
	return not evidence.inventory.before.is_empty() and f.failures.is_empty()

func _sample(label: String) -> void:
	var frame: Dictionary = f.frame()
	var runtime: Variant = f.runtime()
	var physics: Dictionary = f.diagnostics().get("physics",{})
	var row_by_id: Dictionary = {}
	var terrain_rids: Dictionary = {}
	var shard_rids: Dictionary = {}
	for row: Dictionary in frame.get("shards",[]): row_by_id[int(row.id)] = row
	for entry: Dictionary in runtime.bridge.terrain.values():
		terrain_rids[int(entry.rid.get_id())] = true
	for id: int in runtime.bridge.bodies:
		var entry: Dictionary = runtime.bridge.bodies[id]
		shard_rids[int(entry.rid.get_id())] = id
	var sample: Dictionary = {"stage":label,"tick":f.tick(),"world_generation":frame.get("world_generation"),
		"publication_sequence":frame.get("publication_sequence"),"physical_intervals":runtime.physical_intervals,
		"physical_steps":runtime.physical_steps,"native_acks":runtime.native_pose_acknowledgements,
		"held_reason":runtime.held_reason,"receipt":runtime.last_receipt.duplicate(true),"bodies":[]}
	var pixels: PackedByteArray = f.host.image.get_data() if track_acid else PackedByteArray()
	for body: Dictionary in physics.get("bodies",[]):
		var id: int = int(body.id)
		var row: Dictionary = row_by_id.get(id,{})
		var rid: RID = runtime.bridge.bodies[id].rid
		var transform: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var exact: bool = not row.is_empty() and row.get("owns_inventory",false) and body.get("active",false) \
			and int(row.get("generation",-1))==int(body.generation) \
			and int(row.get("body_generation",-1))==int(body.body_generation) \
			and int(row.get("applied_physics_revision",-1))==int(body.geometry_revision) \
			and int(row.get("geometry_revision",-1))==int(body.geometry_revision) \
			and str(row.get("geometry_digest",""))==str(body.geometry_digest) \
			and Vector2(float(row.get("position_x",INF)),float(row.get("position_y",INF))).distance_to(transform.origin)<0.001 \
			and absf(wrapf(float(row.get("rotation",INF))-transform.get_rotation(),-PI,PI))<0.0001
		f.expect(exact and PhysicsServer2D.body_get_space(rid)==runtime.bridge.space \
			and PhysicsServer2D.body_get_mode(rid)==PhysicsServer2D.BODY_MODE_RIGID \
			and PhysicsServer2D.body_get_collision_layer(rid)==1 and PhysicsServer2D.body_get_collision_mask(rid)==1 \
			and int(body.shape_count)>0,"completed native owner matches enabled real Rapier geometry")
		var key: String = "%d:%d:%d:%d:%d"%[int(frame.get("world_generation",0)),id,
			int(body.generation),int(body.body_generation),int(body.geometry_revision)]
		if not origins.has(key): origins[key]=transform.origin
		travel[key]=maxf(float(travel.get(key,0.0)),Vector2(origins[key]).distance_to(transform.origin))
		var contacts: Array[Dictionary] = []
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
		if direct!=null and exact:
			for index: int in range(direct.get_contact_count()):
				var other: RID = direct.get_contact_collider(index)
				var other_id: int = int(other.get_id())
				var kind: String = "other"
				if terrain_rids.has(other_id):
					kind="terrain"
					terrain_contact=true
				elif shard_rids.has(other_id) and int(shard_rids[other_id])!=id:
					kind="shard"
					shard_contact=true
				contacts.append({"rid":other_id,"kind":kind,"shard_id":shard_rids.get(other_id,-1)})
		var adjacent: int = 0
		if track_acid and exact:
			for cell: int in range(row.materials.size()):
				if int(row.roles[cell])!=1 or int(row.materials[cell])!=Setup.WOOD: continue
				var local := Vector2(float(cell%int(row.width))+0.5,floorf(float(cell)/float(row.width))+0.5)
				var point := Vector2i((transform*local).floor())
				for offset: Vector2i in NEIGHBOURS:
					if _material_at(point+offset,pixels)==Setup.ACID:
						adjacent+=1
						break
		acid_adjacent_samples+=int(adjacent>0)
		sample.bodies.append({"identity":key,"rid":rid.get_id(),"geometry_digest":body.geometry_digest,
			"pose_serial":row.get("pose_serial"),"structural":row.get("structural"),"pose":[transform.origin.x,transform.origin.y,transform.get_rotation()],
			"velocity":[body.vx,body.vy,body.angular_velocity],"sleeping":body.sleeping,"shape_count":body.shape_count,
			"contacts":contacts,"acid_adjacent_wood_cells":adjacent,"exact_identity":exact})
	evidence.trace.append(sample)

func _step(label: String) -> bool:
	var target: int = f.tick()+1
	if not f.expect(f.bench.step_once(),"ordinary paused Step admitted"): return false
	if not await f.until(func(): return f.tick()>=target,"real native and Main physics interval completes"): return false
	if not await f.pause(): return false
	if not f.expect(f.tick()==target,"exactly one completed semantic tick with genuine native progression"): return false
	_sample(label)
	return f.failures.is_empty()

func _stamp_acid(point: Vector2i, allow_covered_refusal: bool = false) -> bool:
	var material: int = _material_at(point,f.host.image.get_data())
	if not f.expect(material in [0,Setup.ACID] and int(f.runtime().visible_target(point).get("owner",0))==0,
		"Acid placement is on actual ordinary Empty/Acid, not an owned cell or Wood"): return false
	var wood_before: int = f.material_count(Setup.WOOD)
	var acid_before: int = f.material_count(Setup.ACID)
	var tick_before: int = f.tick()
	# The ordinary brush radius has a minimum of two. Use the public exact-cell
	# Paint Editor instead; it validates protection, native stored before/after,
	# the source fence, and the ordinary authored history rectangle budget.
	var editor: Control = f.bench.paint_editor
	var prior_receipt: int = int(editor.last_receipt.get("operation_id",-1))
	if not f.expect(editor.commit_cells(PackedInt32Array([point.x,point.y,Setup.ACID]),"Acid investigation: exact ordinary cell"),
		"ordinary exact-cell Acid input admitted"): return false
	if not await f.until(func(): return not editor.busy() and int(editor.last_receipt.get("operation_id",-1))>prior_receipt,
		"exact-cell native Acid edit returns a new completion receipt"): return false
	if not await f.pause(): return false
	var receipt: Dictionary = editor.last_receipt.duplicate(true)
	evidence.acid_stamps.append({"stage":stage,"position":[point.x,point.y],"previous_material":material,
		"tick_before":tick_before,"tick_after":f.tick(),"wood_before":wood_before,"wood_after":f.material_count(Setup.WOOD),
		"acid_before":acid_before,"acid_after":f.material_count(Setup.ACID),"native_edit":receipt})
	if allow_covered_refusal and receipt.get("status")=="refused" and str(receipt.get("reason","")).contains("covered cells"):
		f.expect(int(receipt.get("applied",-1))==0 and int(receipt.get("changed",-1))==0
			and f.material_count(Setup.WOOD)==wood_before and f.material_count(Setup.ACID)==acid_before
			and f.tick()==tick_before,"covered-cell refusal leaves both inventories and native tick unchanged")
		return false
	if not f.expect(receipt.get("status")=="completed" and receipt.get("kind")=="edit" \
		and int(receipt.get("requested_cells",-1))==1 and int(receipt.get("applied",-1))==1 \
		and receipt.get("cells")==PackedInt32Array([point.x,point.y,Setup.ACID]) \
		and receipt.get("before")==PackedInt32Array([material]) \
		and receipt.get("after")==PackedInt32Array([Setup.ACID]) \
		and int(receipt.get("tick",-1))==tick_before,
		"native exact-cell receipt proves Acid only replaced ordinary Empty/Acid"): return false
	return f.expect(f.tick()==tick_before and f.material_count(Setup.WOOD)==wood_before \
		and f.material_count(Setup.ACID)==acid_before+int(material==0) \
		and _material_at(point,f.host.image.get_data())==Setup.ACID,
		"Acid authoring changed exactly the admitted Acid inventory and did not erase Wood")

func _release(point: Vector2i,label: String) -> bool:
	stage=label
	var count_before: int = f.body_count()
	var wood_before: int = f.material_count(Setup.WOOD)
	var authored_before: int = _accounted("authored_destroyed",Setup.WOOD)
	var start: int = f.tick()
	# These are precomputed native stream-40/lifecycle-191 samples for the
	# actual two neck coordinates, NOT extra chemistry or supplied poses.
	# Fresh Acid is authored immediately before a known legal opportunity.
	# The previous retained frozen campaign demonstrated missed-lane sleep:
	# repeated no-op Acid paint never reactivated the trapped source.
	var due_ticks: PackedInt32Array = PackedInt32Array([42,58,70,78,80,90,102,154,160,168,220,222,224,234,252,272,274,276,290,294,302,358,378,418,422,430,448,454,518,542,558,622,624,626,628,630,666,688,690]) if point==Vector2i(250,442) else PackedInt32Array([3,43,61,71,91,125,145,155,205,271,277,281,345,351,359,363,385,395,399,405,443,451,455,459,469,497,519,525,537,551,577,587,591,609,651,655,657,665])
	var due: int = -1
	for t: int in due_ticks:
		if t>f.tick():
			due=t
			break
	if not f.expect(due>f.tick(),"bounded fresh Acid neck opportunity available"): return false
	while f.tick()<due-1:
		if not await _step(label+"_await_selected_lane"): return false
	var neck: Vector2i = point+Vector2i(-1,0) if point==Vector2i(250,442) else point+Vector2i(1,0)
	if not f.expect(_material_at(neck,f.host.image.get_data())==Setup.WOOD,"selected grounded neck is ordinary Wood"): return false
	if not await _stamp_acid(point): return false
	if not await _step(label): return false
	var neck_after: int = _material_at(neck,f.host.image.get_data())
	evidence.releases.append({"stage":label+"_selected_kernel_tick","tick":f.tick(),"neck":[neck.x,neck.y],
		"neck_after":neck_after,"wood_before":wood_before,"wood_after":f.material_count(Setup.WOOD),
		"authored_wood_debit_before":authored_before,"authored_wood_debit_after":_accounted("authored_destroyed",Setup.WOOD)})
	if not f.expect(f.tick()==due and neck_after!=Setup.WOOD and f.material_count(Setup.WOOD)==wood_before-1 \
		and _accounted("authored_destroyed",Setup.WOOD)==authored_before,
		"ordinary selected Acid kernel removes precisely the grounded neck before discovery"): return false
	for interval: int in range(160):
		if f.body_count()>count_before:
			evidence.releases.append({"stage":label,"ticks":f.tick()-start,"bodies_before":count_before,
				"bodies_after":f.body_count(),"wood_before":wood_before,"wood_after":f.material_count(Setup.WOOD),
				"authored_wood_debit_before":authored_before,"authored_wood_debit_after":_accounted("authored_destroyed",Setup.WOOD)})
			return f.expect(f.material_count(Setup.WOOD)<wood_before and authored_before>=0 \
				and _accounted("authored_destroyed",Setup.WOOD)==authored_before,
				"natural Acid severance releases real native inventory without authored Wood deletion")
		if not await _step(label): return false
	evidence.releases.append({"stage":label,"outcome":"release_not_established","ticks":f.tick()-start,
		"wood_before":wood_before,"wood_after":f.material_count(Setup.WOOD),"bodies":f.body_count()})
	return f.expect(false,"bounded Acid specimen did not establish release; not proof of lost collision")

func _find_exposures() -> Array[Dictionary]:
	var pixels: PackedByteArray = f.host.image.get_data()
	var candidates: Array[Dictionary] = []
	var seen: Dictionary = {}
	for row: Dictionary in f.frame().get("shards",[]):
		if not row.get("owns_inventory",false) or not row.get("has_body",false): continue
		var transform := Transform2D(float(row.rotation),Vector2(float(row.position_x),float(row.position_y)))
		for cell: int in range(row.materials.size()):
			if int(row.roles[cell])!=1 or int(row.materials[cell])!=Setup.WOOD: continue
			var local := Vector2(float(cell%int(row.width))+0.5,floorf(float(cell)/float(row.width))+0.5)
			var point := Vector2i((transform*local).floor())
			for offset: Vector2i in NEIGHBOURS:
				var candidate: Vector2i = point+offset
				if seen.has(candidate) or _material_at(candidate,pixels)!=0: continue
				if int(f.runtime().visible_target(candidate).get("owner",0))!=0: continue
				seen[candidate]=true
				# Prefer sources naturally obstructed below and beside a body.
				# The native editor fence remains authoritative; the display
				# can miss conservative sub-cell mask coverage.
				var score: int = 0
				for down: Vector2i in [Vector2i(0,1),Vector2i(-1,1),Vector2i(1,1)]:
					var p: Vector2i = candidate+down
					if _material_at(p,pixels)>0 or int(f.runtime().visible_target(p).get("owner",0))!=0: score+=3
				candidates.append({"owner":int(row.id),"position":candidate,"cell":cell,
					"geometry_revision":row.geometry_revision,"score":score})
	candidates.sort_custom(func(x: Dictionary,y: Dictionary) -> bool: return int(x.score)>int(y.score))
	return candidates

func _owned_wood(owner: int) -> int:
	for row: Dictionary in f.frame().get("shards",[]):
		if int(row.id)!=owner or not row.get("owns_inventory",false): continue
		var count: int = 0
		for cell: int in range(row.materials.size()):
			if int(row.roles[cell])==1 and int(row.materials[cell])==Setup.WOOD: count+=1
		return count
	return -1

func _post_separation() -> bool:
	stage="post_separation_acid"
	var corrected: bool = OS.get_environment("CYBERSAND_EXPECT_ACID_OWNERSHIP_CONTINUITY")=="1"
	var total_wood_before: int = f.material_count(Setup.WOOD)
	var authored_before: int = _accounted("authored_destroyed",Setup.WOOD)
	var destroyed_before: int = _accounted("destroyed",Setup.WOOD)
	var exposure_before: int = acid_adjacent_samples
	var admitted: int = 0
	var attempts: int = 0
	var tried: Dictionary = {}
	var candidate: Dictionary = {}
	track_acid=true
	# Finite probe, not an authoring override: each refused source is retained
	# and each admitted source is a genuine World Acid cell. Re-sample actual
	# current geometry before each new source; never use an old pose or ID.
	for batch: int in range(24):
		var stamped: bool = false
		for choice: Dictionary in _find_exposures():
			var p: Vector2i = choice.position
			if tried.has(p): continue
			tried[p]=true
			attempts+=1
			if await _stamp_acid(p,true):
				candidate=choice
				admitted+=1
				stamped=true
				break
			if not f.failures.is_empty(): return false
			if attempts>=192: break
		if not stamped: break
		for interval: int in range(16):
			if not await _step(stage): return false
		if corrected and _accounted("destroyed",Setup.WOOD)>destroyed_before: break
		if not corrected and acid_adjacent_samples>exposure_before: break
		if attempts>=192: break
	track_acid=false
	var exposed: int = acid_adjacent_samples-exposure_before
	var total_wood_after: int = f.material_count(Setup.WOOD)
	var destroyed_after: int = _accounted("destroyed",Setup.WOOD)
	evidence.post_separation={"candidate":candidate,"attempts":attempts,"admitted":admitted,
		"adjacent_completed_samples":exposed,"total_wood_before":total_wood_before,"total_wood_after":total_wood_after,
		"owned_destroyed_before":destroyed_before,"owned_destroyed_after":destroyed_after,
		"authored_wood_before":authored_before,"authored_wood_after":_accounted("authored_destroyed",Setup.WOOD),
		"outcome":"owned_corrosion_observed" if destroyed_after>destroyed_before else ("exposure_not_established" if exposed==0 else "no_observed_owned_erosion")}
	if not f.expect(admitted>0,"at least one actual native Acid source admitted beside detached body"): return false
	if corrected:
		if not f.expect(destroyed_before>=0 and destroyed_after>destroyed_before
			and total_wood_before-total_wood_after==destroyed_after-destroyed_before
			and _accounted("authored_destroyed",Setup.WOOD)==authored_before,
			"actual detached Acid corrosion debits owner Wood, with no authored Wood deletion"): return false
	else:
		if not f.expect(exposed>0 or destroyed_after>destroyed_before,"frozen detached Acid opportunity observed"): return false
	# Finite non-erosion is not proof of collision loss or of a general material law.
	# A separate explicit Cut confirms the existing native edit/rebuild control.
	stage="authored_cut_control"
	var target: Dictionary = f.moving_target(Setup.WOOD)
	if not f.expect(not target.is_empty(),"remaining owned Wood has an exact displayed control target"): return false
	var cut_before: int = f.material_count(Setup.WOOD)
	var request: Dictionary = f.bench.object_shard_m4_action(target.position,"erase",f.runtime().visible_observation(),target)
	if not f.expect(request.get("ok",false),"separate ordinary authored Cut control admitted"): return false
	if not await f.until(func(): return f.bench.object_shard_m4_port.pending_count()==0,"Cut receipt completes"): return false
	if not await f.pause(): return false
	var receipt: Dictionary = f.bench.object_shard_m4_port.results.back().duplicate(true)
	evidence.authored_cut_control={"source":target,"receipt":receipt,"wood_before":cut_before,"wood_after":f.material_count(Setup.WOOD)}
	if not f.expect(receipt.get("outcome")=="Applied" and f.material_count(Setup.WOOD)==cut_before-1,
		"actual authored control debits exactly one Wood; not Acid credit"): return false
	return await _step(stage)

func _run() -> void:
	f=Fixture.new(self)
	if await f.open("tower") and await _install():
		if await _release(Vector2i(250,442),"lower_acid_neck"):
			for interval: int in range(60):
				if not await _step("lower_fall"): break
			if f.failures.is_empty() and await _release(Vector2i(215,402),"upper_acid_neck"):
				var base_intervals: int = int(f.runtime().physical_intervals)
				var base_steps: int = int(f.runtime().physical_steps)
				var base_acks: int = int(f.runtime().native_pose_acknowledgements)
				for interval: int in range(120):
					if not await _step("post_release_contacts"): break
				evidence.completed_progress={"intervals":int(f.runtime().physical_intervals)-base_intervals,
					"segments":int(f.runtime().physical_steps)-base_steps,"native_acks":int(f.runtime().native_pose_acknowledgements)-base_acks}
				if f.failures.is_empty():
					f.expect(evidence.completed_progress.intervals==120 and evidence.completed_progress.segments==480 \
						and evidence.completed_progress.native_acks>0,"120 genuine completed post-release intervals and native pose receipts")
					f.validate_physics()
					await _post_separation()
		if f.runtime()!=null and str(f.runtime().held_reason).is_empty():
			evidence.inventory.after=await f.validate_quantity_ledger()
	# These are separate observational gates; an unestablished contact opportunity
	# is not diagnosed as a physics regression, and no authored Cut earns Acid credit.
	evidence.travel_by_exact_geometry=travel
	evidence.terrain_contact=terrain_contact
	evidence.shard_contact=shard_contact
	var motion: bool = false
	for distance: float in travel.values(): motion=motion or distance>1.0
	evidence.measured_motion=motion
	evidence.physical_contact_disposition="observed" if terrain_contact and shard_contact and motion else "not_fully_established"
	if f.host!=null:
		f.validate_display()
		evidence.final_diagnostics=f.diagnostics()
		evidence.display=f.display_witness()
	evidence.inventory_witnesses=f.inventory_witnesses
	await f.close()
	print(JSON.stringify({"schema":"objectshard-m4-acid-severance-investigation-v1",
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"checks":f.checks,
		"failures":f.failures,"evidence":evidence}))
	quit(0 if f.failures.is_empty() and terrain_contact and shard_contact and motion else 1)
