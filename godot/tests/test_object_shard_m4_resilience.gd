extends SceneTree

# The same ordinary Main/worker/Rapier path used by the owner. Initial material
# recipes are authored; all bodies, motion and receipts are produced live.
# These are conservative reconstructions, never an exact replay of issue #803.
const InputFixture = preload("res://tests/support/object_shard_m4_live_input_fixture.gd")
const Fixture = preload("res://tests/support/object_shard_m4_workbench_fixture.gd")
const Scenes = preload("res://scripts/object_shard_workbench_scenes.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
var f: RefCounted
var input: RefCounted
var evidence: Dictionary = {"cases":[],"owner_snapshot_exact_replay":false}

func _initialize() -> void:
	_run.call_deferred()

func _install(kind: String) -> bool:
	if not await f.pause(): return false
	var data: Dictionary = Scenes.create("resilience_water",PackedInt32Array(f.bench.applied.liquid_policy))
	if kind=="mixed":
		data.edits.append([96,416,256,48,Setup.SAND])
	elif kind in ["exhausted","exhausted_multiple"]:
		# Closed, filled basin: native 3x3 ownership has nine free underlying
		# grid cells. A fractional shift expands its conservative footprint.
		# There is genuinely no Empty relocation destination to invent.
		data.edits = [[0,0,512,512,1],[3,3,506,397,Setup.WATER],
			[3,404,506,60,0],[252,160,3,3,Setup.WOOD]]
		if kind=="exhausted_multiple":
			data.edits.append_array([[300,160,3,3,Setup.WOOD],[348,160,3,3,Setup.WOOD]])
		# Retain the ordinary barrel in the separate dry lower room. Its real
		# completed sample must survive every native refusal exactly once.
	elif kind in ["lava","combined"]:
		data = Scenes.create("resilience_lava",PackedInt32Array(f.bench.applied.liquid_policy))
		if kind=="combined":
			# A removable ordinary shelf separates initial thermal release from
			# the later real fall of those small bodies into dense Water.
			data.edits.append_array([[124,392,160,3,1],[124,395,4,69,1],
				[280,395,4,69,1],[128,410,152,54,Setup.WATER]])
	if not f.expect(f.bench.apply(data),"ordinary authored resilience "+kind+" admitted"): return false
	if not await f.until(f.installed,"resilience material recipe installed"): return false
	f.bench.set_camera(2)
	if not f.play(): return false
	var required: int = 3 if kind=="exhausted_multiple" else 1
	if not await f.until(func(): return f.runtime().owns_terrain() and f.body_count()>=required,
		"native promotion and actual physical ownership begin"): return false
	return await f.pause()

func _positions() -> Dictionary:
	var result: Dictionary = {}
	for body: Dictionary in f.frame().get("shards",[]):
		if body.get("has_body",false):
			result[int(body.id)] = Vector2(float(body.position_x),float(body.position_y))
	return result

static func _track_thermal_motion(tracked: Dictionary, thermal: Dictionary,
		physical_bodies: Array, native_tick: int, opened_tick: int) -> float:
	# Discovery and travel both use actual Rapier diagnostics. The separately
	# published native frame may not yet contain a newly installed fragment.
	var maximum: float = 0.0
	for previous: Dictionary in tracked.values():
		maximum=maxf(maximum,float(previous.maximum_travel))
	if opened_tick<0 or native_tick<opened_tick: return maximum
	for body: Dictionary in physical_bodies:
		var id: int = int(body.get("id",0))
		if id<=0 or not thermal.has(id): continue
		var identity: Dictionary = thermal[id]
		if float(body.get("mass",0.0))<=0.0 or float(body.mass)>2.0 \
			or int(body.get("generation",-1))!=int(identity.get("generation",-2)) \
			or int(body.get("body_generation",-1))!=int(identity.get("body_generation",-2)) \
			or int(body.get("geometry_revision",-1))!=int(identity.get("geometry_revision",-2)) \
			or str(body.get("geometry_digest",""))!=str(identity.get("geometry_digest","missing")):
			continue
		var x: float = float(body.get("x",INF))
		var y: float = float(body.get("y",INF))
		if not is_finite(x) or not is_finite(y): continue
		if not tracked.has(id):
			tracked[id]={"id":id,"generation":int(body.generation),"body_generation":int(body.body_generation),
				"geometry_revision":int(body.geometry_revision),"geometry_digest":str(body.geometry_digest),
				"anchor_native_tick":native_tick,"anchor_x":x,"anchor_y":y,
				"maximum_travel":0.0,"observations":0,"source":"actual_rapier_diagnostics"}
		var item: Dictionary = tracked[id]
		if item.generation!=int(body.generation) or item.body_generation!=int(body.body_generation) \
			or item.geometry_revision!=int(body.geometry_revision) \
			or item.geometry_digest!=str(body.geometry_digest): continue
		var dx: float = x-float(item.anchor_x)
		var dy: float = y-float(item.anchor_y)
		item.maximum_travel=maxf(float(item.maximum_travel),sqrt(dx*dx+dy*dy))
		item.last_native_tick=native_tick
		item.last_x=x
		item.last_y=y
		item.observations=int(item.observations)+1
		maximum=maxf(maximum,float(item.maximum_travel))
	return maximum

func _clocks() -> Dictionary:
	return {"rapier_steps":f.host.rapier_bridge.manual_step_count(),
		"actor_tick":f.host.physical_actor_session.tick,
		"native_tick":int(f.host.simulation_worker.object_shard_owner_frame().get("tick",-1)),
		"material_steps":int(f.runtime().physical_steps),"intervals":int(f.runtime().physical_intervals)}

func _validate_recoveries(recent: Array) -> void:
	f.expect(not recent.is_empty() and recent.size()<=32,"bounded original rejection/projection/ACK evidence retained")
	var ids_per_step: Dictionary = {}
	for event: Dictionary in recent:
		var proof: Dictionary = event.get("refusal",{}).get("motion_diagnostic",{})
		var projection: Dictionary = event.get("physical_constraint",{})
		var observed: Dictionary = projection.get("constraint",{})
		var corrected: Dictionary = observed.get("corrected",{})
		var before: Dictionary = proof.get("before",{})
		var attempted: Dictionary = proof.get("attempted",{})
		var history: Dictionary = event.get("native_contact_history",{})
		f.expect(event.get("native_acknowledged")==true and projection.get("ok")==true \
			and event.get("outcome")=="ActualConstraintNativeAcknowledged",
			"every retained recovery includes an actual final native acknowledgement")
		f.expect(proof.get("stage")=="displacement_plan" and proof.get("predicate") \
			in ["no_destination_within_radius","relocation_probe_budget"],
			"the original rejected predicate is bounded displacement exhaustion")
		f.expect(proof.get("contact_history_pending")==true and proof.get("contact_history_blocked")==false \
			and history.get("committed")==true and history.get("pending")==false and history.get("blocked")==false \
			and history.get("origin_pose_serial")==proof.get("contact_history_origin_pose_serial") \
			and int(history.get("segments",0))>=2 and int(history.get("segments",0))<=17,
			"original actual contact and bounded corrective sweeps commit once under their retained native identity")
		for key: String in ["precommit_refusal","contact_rolled_back","poses_restored","occupancy_unchanged"]:
			f.expect(proof.get(key)==true,"native original refusal proves "+key)
		for key: String in ["material_committed","occupancy_committed","composition_attempted"]:
			f.expect(proof.get(key)==false,"failed native displacement did not commit "+key)
		f.expect(event.get("native_tick_before")==event.get("native_tick_after") \
			and proof.get("semantic_tick_before")==proof.get("semantic_tick_after") \
			and proof.get("material_revision_before")==proof.get("material_revision_after"),
			"constraint resolution grants no native tick or material mutation to the failed transaction")
		f.expect(observed.get("physical_steps_advanced")==0 and observed.get("actor_effects_replayed")==false \
			and projection.get("main_step_serial")==event.get("main_step_serial"),
			"constraint refers to the same actually completed Rapier segment")
		f.expect(int(corrected.get("pose_serial",0))>int(attempted.get("pose_serial",0)) \
			and int(event.get("acknowledged_pose_serial",0))>=int(corrected.get("pose_serial",0)),
			"native acknowledgement consumes a fresh physical readback serial")
		for key: String in ["id","generation","body_generation","geometry_revision"]:
			f.expect(corrected.get(key)==before.get(key),"actual constrained body retains native "+key)
		var policy: String = str(observed.get("target_policy",""))
		var upward: float = float(before.get("y",0.0))-float(corrected.get("y",INF))
		var target_y_valid: bool = absf(upward)<0.00001
		if policy=="static_terrain_monotone_upward":
			var escape: Dictionary = observed.get("guard",{}).get("monotone_escape",{})
			target_y_valid=upward>=0.0 and upward<=4.0 and escape.get("policy")==policy \
				and escape.get("new_contacts")==false and escape.get("endpoint_positive_penetration")==false \
				and float(escape.get("minimum_outward_point_travel",-1.0))>=0.0 \
				and float(escape.get("target_y",INF))==float(corrected.get("y",-INF))
		else:
			f.expect(policy=="previous_native_pose","only named bounded physical constraints are accepted")
		f.expect(absf(float(corrected.get("x",INF))-float(before.get("x",0.0)))<0.00001 \
			and target_y_valid \
			and absf(float(corrected.get("rotation",INF))-float(before.get("rotation",0.0)))<0.00001 \
			and corrected.get("sleeping")==false and corrected.get("vx")==0.0 \
			and corrected.get("vy")==0.0 and corrected.get("angular_velocity")==0.0,
			"actual native-acknowledged pose preserves the material boundary and active dynamic body")
		var step: String = str(event.get("world_generation",0))+":"+str(event.get("main_step_serial",0))
		if not ids_per_step.has(step): ids_per_step[step]=[]
		f.expect(not ids_per_step[step].has(before.get("id")) and ids_per_step[step].size()<16,
			"one completed segment constrains each body at most once within capacity")
		ids_per_step[step].append(before.get("id"))

func _case(kind: String, ticks: int) -> bool:
	if not await _install(kind): return false
	var baseline: Dictionary = await f.validate_quantity_ledger()
	if baseline.is_empty() or not f.failures.is_empty(): return false
	var before: Dictionary = f.diagnostics().duplicate(true)
	var clocks_before: Dictionary = _clocks()
	var initial_positions: Dictionary = _positions()
	var initial_tick: int = f.tick()
	var native_owner: int = int(before.get("native_instance_id",0))
	var max_travel: float = 0.0
	var thermal_fragments: Dictionary = {}
	var thermal_motion: Dictionary = {}
	var floor_open_tick: int = -1
	var small_fragment_travel: float = 0.0
	var samples: Array[Dictionary] = []
	var previous: Dictionary = {}
	var deadline: int = Time.get_ticks_msec()+Fixture.Watchdogs.milliseconds("operation_seconds")
	if not f.play(): return false
	while (f.tick()<initial_tick+ticks or floor_open_tick>=0 and f.tick()<floor_open_tick+120) \
		and Time.get_ticks_msec()<deadline:
		await process_frame
		var diag: Dictionary = f.diagnostics()
		if not str(diag.get("held_reason","")).is_empty(): break
		var row: Dictionary = {"native_tick":f.tick(),"physical_steps":int(diag.get("physical_steps",0)),
			"physical_intervals":int(diag.get("physical_intervals",0)),
			"actor_tick":f.host.physical_actor_session.tick if f.host.physical_actor_session!=null else -1,
			"motion_recoveries":int(diag.get("motion_recoveries",0))}
		if not previous.is_empty():
			for key: String in ["native_tick","physical_steps","physical_intervals","actor_tick"]:
				if int(row[key])<int(previous[key]):
					f.expect(false,"no native/physical/actor clock rewinds during "+kind+": "+key)
		if previous.is_empty() or row.native_tick!=previous.native_tick:
			samples.append(row)
		previous = row
		for body: Dictionary in diag.get("physics",{}).get("bodies",[]):
			if kind in ["lava","combined"] and not initial_positions.has(int(body.id)) \
				and float(body.mass)>0.0 and float(body.mass)<=2.0:
				if not thermal_fragments.has(int(body.id)):
					thermal_fragments[int(body.id)]={"native_tick":f.tick(),"id":body.id,
						"mass":body.mass,"generation":body.generation,"body_generation":body.body_generation,
						"geometry_revision":body.geometry_revision,"geometry_digest":body.geometry_digest,
						"x":body.x,"y":body.y,"rotation":body.rotation}
		if kind=="combined" and floor_open_tick<0 and not thermal_fragments.is_empty():
			f.bench._brush.value = 16
			for x: int in [140,168,196,224,252,276]:
				if not f.expect(f.bench.paint(Vector2i(x,392),0),"ordinary live erosion opens support below thermally released fragments"):
					return false
			floor_open_tick=f.tick()
		small_fragment_travel=_track_thermal_motion(thermal_motion,thermal_fragments,
			diag.get("physics",{}).get("bodies",[]),f.tick(),floor_open_tick)
		for id: int in initial_positions:
			var current: Dictionary = _positions()
			if current.has(id): max_travel=maxf(max_travel,current[id].distance_to(initial_positions[id]))
	if not f.expect(f.tick()>=initial_tick+ticks and str(f.diagnostics().get("held_reason","")).is_empty(),
		kind+" continues actual native semantic progression without a terminal World hold"):
		evidence.cases.append({"kind":kind,"before":before,"failure":f.diagnostics(),"samples":samples})
		return false
	var clocks_at_pause: Dictionary = _clocks()
	if not await f.pause(): return false
	var after: Dictionary = f.diagnostics().duplicate(true)
	var clocks_after: Dictionary = _clocks()
	var final: Dictionary = await f.validate_quantity_ledger()
	if final.is_empty(): return false
	f.expect(int(after.get("native_instance_id",0))==native_owner,"actual native World identity survives "+kind)
	f.expect(int(after.get("physical_steps",0))>int(before.get("physical_steps",0)) \
		and int(after.get("native_pose_acknowledgements",0))>int(before.get("native_pose_acknowledgements",0)),
		kind+" uses genuine completed physical steps and native applied-pose receipts")
	var completed: int = int(clocks_after.intervals)-int(clocks_before.intervals)
	f.expect(int(clocks_at_pause.actor_tick)-int(clocks_before.actor_tick) \
		==int(clocks_at_pause.intervals)-int(clocks_before.intervals) \
		and clocks_after.actor_tick==clocks_at_pause.actor_tick \
		and int(clocks_after.native_tick)-int(clocks_before.native_tick)==completed,
		kind+" preserves running actor time and the existing Pause fence while its final admitted native interval drains")
	f.expect(int(clocks_after.rapier_steps)-int(clocks_before.rapier_steps) \
		==int(clocks_after.material_steps)-int(clocks_before.material_steps),
		kind+" performs no unaccounted Rapier replay while resolving native transactions")
	if kind not in ["lava","combined"]:
		var old_counts: PackedInt64Array = baseline.total_material_counts
		var new_counts: PackedInt64Array = final.total_material_counts
		f.expect(old_counts[Setup.WOOD]==new_counts[Setup.WOOD] and old_counts[Setup.SAND]==new_counts[Setup.SAND],
			kind+" preserves every Wood and Sand carrier across independent raw censuses")
		f.expect(baseline.water.independent_total_quantity==final.water.independent_total_quantity,
			kind+" preserves complete native Water including overfill and actual ballistic parcels")
	else:
		f.expect(int(final.total_material_counts[Setup.WOOD])<int(baseline.total_material_counts[Setup.WOOD]) \
			and not thermal_fragments.is_empty(),
			kind+" proves native thermal Wood destruction and newly released one/two-cell physical bodies")
		f.validate_physics()
		if kind=="combined":
			f.expect(floor_open_tick>=0 and f.tick()>=floor_open_tick+120 and small_fragment_travel>8.0,
				"thermally released small fragments genuinely fall into Water after live support erosion")
			f.expect(int(final.total_material_counts[Setup.WATER])>0,
				"the combined interval retains a real ordinary Water population through thermal interaction")
	if kind in ["exhausted","exhausted_multiple"]:
		f.expect(int(after.get("motion_recoveries",0))>int(before.get("motion_recoveries",0)),
			"genuine finite destination exhaustion executes explicit bounded physical recovery")
		f.expect(int(after.get("motion_recovery_failures",0))==int(before.get("motion_recovery_failures",0)),
			"every attempted local exhaustion recovery closes with no unresolved physical/native failure")
		f.expect(f.body_count()==int(before.body_count) \
			and int(after.native_pose_acknowledgements)-int(before.native_pose_acknowledgements) \
			==(int(after.physical_steps)-int(before.physical_steps))*f.body_count(),
			"exhaustion grants one successful native pose acknowledgement per genuine completed body segment")
	else:
		f.expect(max_travel>8.0,"the "+kind+" carrier genuinely moves through physical space")
	if int(after.get("motion_recoveries",0))>int(before.get("motion_recoveries",0)):
		_validate_recoveries(after.get("recent_motion_recoveries",[]))
	evidence.cases.append({"kind":kind,"before_tick":initial_tick,"after_tick":f.tick(),
		"maximum_body_travel":max_travel,"before":before,"after":after,"samples":samples,
		"clocks_before":clocks_before,"clocks_after":clocks_after,
		"clocks_at_pause":clocks_at_pause,
		"thermal_fragments":thermal_fragments,"floor_open_tick":floor_open_tick,
		"small_fragment_travel":small_fragment_travel,"thermal_motion":thermal_motion,
		"before_inventory":baseline,"after_inventory":final})
	return f.failures.is_empty()

func _live_erosion(callback_delay: float = 0.0) -> bool:
	# Production pointer input gets its edit opportunity before the next
	# Rapier permit; direct exact-cell actions omit that interactive guarantee.
	# A held radius-zero cursor still sweeps between moving endpoints. Terrain
	# groups encountered on that path are separate valid owner transactions.
	if not f.expect(callback_delay>=0.0 and callback_delay<=0.25,"adverse pointer callback delay is bounded"): return false
	var before_inventory: Dictionary = await f.validate_quantity_ledger()
	if before_inventory.is_empty() or not f.failures.is_empty(): return false
	var before_accounting: Dictionary = f.frame().get("accounting",{}).duplicate(true)
	input.select_tool(f.bench.STRUCTURAL_ERASER_TOOL,0)
	var first: int = f.bench.object_shard_m4_port.results.size()
	var original_wood: int = int(before_inventory.total_material_counts[Setup.WOOD])
	var resume_started_usec: int = Time.get_ticks_usec()
	var start: int = 0
	var events_before: int = input.events
	var native_start: int = f.tick()
	var deadline: int = Time.get_ticks_msec()+15000
	var pressed: bool = false
	var applied: int = 0
	var terrain_applied: int = 0
	var terrain_sweep_sent: bool = false
	var terrain_sweep_position := Vector2(330,340)
	var saw_motion: bool = false
	var motion_samples: Array = []
	var waits: Dictionary = {}
	if not f.play(): return false
	while (applied<4 or terrain_applied==0 or not terrain_sweep_sent) \
		and Time.get_ticks_msec()<deadline and f.runtime().held_reason.is_empty():
		var target: Dictionary = f.moving_target(Setup.WOOD)
		if pressed and applied>0 and not terrain_sweep_sent:
			# Exercise mixed owner input deliberately, without relying on a slow
			# host to make the moving endpoint's normal sweep cross Water.
			input.move(terrain_sweep_position)
			terrain_sweep_sent=true
		elif not target.is_empty() and (not terrain_sweep_sent or terrain_applied>0):
			var body: Dictionary = f.runtime().bridge.bodies.get(int(target.owner),{})
			if not body.is_empty():
				var velocity: Vector2 = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
				saw_motion=saw_motion or velocity.length()>2.0
				if velocity.length()>2.0 and motion_samples.size()<16:
					motion_samples.append({"owner":target.owner,"velocity":velocity,"native_tick":f.tick(),
						"source_pose_serial":target.get("pose_serial",0),"source_position":target.position})
			if pressed: input.move(Vector2(target.position))
			else:
				start=Time.get_ticks_usec()
				input.press(Vector2(target.position))
				pressed=true
		var reason: String = f.bench._object_shard_wait_reason
		if not reason.is_empty(): waits[reason]=int(waits.get(reason,0))+1
		if callback_delay>0.0: await create_timer(callback_delay).timeout
		else: await process_frame
		applied=0
		terrain_applied=0
		for index: int in range(first,f.bench.object_shard_m4_port.results.size()):
			var result: Dictionary = f.bench.object_shard_m4_port.results[index]
			var native: Dictionary = result.get("native_receipt",{})
			if result.get("outcome")=="Applied" and native.get("domain","")!="terrain" \
				and not native.get("source_targets",[]).is_empty() and int(native.get("removed_cells",0))>0:
				applied+=1
			elif result.get("outcome")=="Applied" and native.get("domain","")=="terrain" \
				and int(native.get("removed_cells",0))>0: terrain_applied+=1
	if pressed: input.release()
	evidence.live_erosion_attempt={"structural_positive_receipts":applied,"terrain_positive_receipts":terrain_applied,
		"terrain_sweep_sent":terrain_sweep_sent,"saw_motion":saw_motion,"native_tick":f.tick(),
		"held_reason":f.runtime().held_reason,"callback_delay_seconds":callback_delay,
		"elapsed_usec":Time.get_ticks_usec()-resume_started_usec,"last_target":f.moving_target(Setup.WOOD),
		"editing":f.bench.object_shard_edit_diagnostics(),
		"receipts":f.bench.object_shard_m4_port.results.slice(first)}
	if not f.expect(applied>=4 and saw_motion,"continuous ordinary eraser receives four structural native mutations with actual moving-body evidence"): return false
	if not f.expect(terrain_sweep_sent and terrain_applied>0,"the same held stroke includes actual ordinary-terrain mutation before returning to the moving structure"): return false
	if not await input.drain(): return false
	var gesture_completed_usec: int = Time.get_ticks_usec()
	var gesture_completed_tick: int = f.tick()
	var after_inventory: Dictionary = await f.validate_quantity_ledger()
	if after_inventory.is_empty() or not f.failures.is_empty(): return false
	var after_accounting: Dictionary = f.frame().get("accounting",{}).duplicate(true)
	var structural_removed: int = 0
	var terrain_removed: int = 0
	var structural_transactions: Array = []
	var transactions: Dictionary = {}
	var records: Array[Dictionary] = []
	for index: int in range(first,f.bench.object_shard_m4_port.results.size()):
		var receipt: Dictionary = f.bench.object_shard_m4_port.results[index]
		var native: Dictionary = receipt.get("native_receipt",{})
		var transaction: int = int(native.get("transaction_id",0))
		var removed: int = int(native.get("removed_cells",0))
		f.expect(receipt.get("outcome")=="Applied" and native.get("atomicity")=="one_owner" \
			and native.get("accepted")==true and native.get("ok")==true and native.get("operation")=="erase" \
			and native.get("replayed")==false and native.get("partial")==false and transaction>0 \
			and not transactions.has(transaction) and int(native.get("changed_cells",-1))==removed and removed>=0,
			"each live erosion receipt proves one distinct atomic native transaction and exact actual mutation count")
		transactions[transaction]=true
		if native.get("domain","")=="terrain":
			var source_cells: Array = native.get("source_terrain_cells",[])
			var changed_cells: Array = native.get("terrain_changed_cells",[])
			var unique_source: Dictionary = {}
			var unique_changed: Dictionary = {}
			for position: Vector2i in source_cells: unique_source[position]=true
			for position: Vector2i in changed_cells: unique_changed[position]=true
			var subset: bool = true
			for position: Vector2i in changed_cells: subset=subset and unique_source.has(position)
			f.expect(not source_cells.is_empty() \
				and unique_changed.size()==changed_cells.size() and changed_cells.size()==removed and subset \
				and source_cells.size()==int(native.get("requested_cells",-1)) \
				and unique_source.size()==int(native.get("unique_cells",-1)),
				"swept ordinary-terrain erosion debits exactly its unique acknowledged coordinate subset")
			terrain_removed+=removed
		else:
			var targets: Array = native.get("source_targets",[])
			var wood_targets: bool = not targets.is_empty()
			var unique_targets: Dictionary = {}
			for target: Dictionary in targets:
				wood_targets=wood_targets and int(target.get("expected",{}).get("material",-1))==Setup.WOOD \
					and int(target.get("owner",0))==int(native.get("owner",0)) and int(target.get("cell",-1))>=0
				unique_targets[Vector2i(int(target.get("owner",0)),int(target.get("cell",-1)))]=true
			f.expect(wood_targets and int(native.get("owner",0))>0 and targets.size()==int(native.get("requested_cells",-1)) \
				and unique_targets.size()==int(native.get("unique_cells",-1)) \
				and removed<=unique_targets.size() and int(native.get("geometry_revision",0))>0,
				"structural erosion retains exact Wood source cells and the installed geometry revision")
			structural_removed+=removed
			if removed>0:
				structural_transactions.append({"transaction":transaction,"source_pose_serial":native.get("pose_serial",0),
					"source_position":native.get("position"),"removed":removed,"geometry_revision":native.get("geometry_revision",0)})
		records.append(receipt.duplicate(true))
	var accounting_terms: Dictionary = {"setup_created":1,"authored_created":1,"authored_destroyed":-1,
		"world_tick_delta":1,"created":1,"destroyed":-1,"expired":-1,"reset_disposed":-1}
	for key: String in accounting_terms:
		if not f.expect(before_accounting.get(key,PackedInt64Array()).size()==256 \
			and after_accounting.get(key,PackedInt64Array()).size()==256,"live erosion retains complete per-material "+key): return false
	var authored_delta := PackedInt64Array()
	authored_delta.resize(256)
	var all_removed: int = 0
	var mismatches: Array = []
	var water_carrier_delta: Dictionary = {}
	for material: int in range(1,256):
		var expected_delta: int = 0
		for key: String in accounting_terms:
			expected_delta+=int(accounting_terms[key])*(int(after_accounting[key][material])-int(before_accounting[key][material]))
		var observed_delta: int = int(after_inventory.total_material_counts[material])-int(before_inventory.total_material_counts[material])
		authored_delta[material]=int(after_accounting.authored_destroyed[material])-int(before_accounting.authored_destroyed[material])
		all_removed+=authored_delta[material]
		if material==Setup.WATER:
			# Ordinary GCR may transfer stored Water to ballistic parcels before
			# Coordinator brackets World::tick. Its coarse carrier delta omits
			# that transfer; the independent complete quantum ledger above
			# includes stored state, pressure and every ballistic parcel.
			water_carrier_delta={"observed":observed_delta,"coordinator_accounted":expected_delta,
				"scope":"carrier comparison only; GCR ballistic transfers may occur outside the coordinator tick bracket; complete Water quantum equality remains mandatory"}
		if ((material!=Setup.WATER and observed_delta!=expected_delta) or authored_delta[material]<0) and mismatches.size()<8:
			mismatches.append({"material":material,"observed_delta":observed_delta,"accounted_delta":expected_delta,
				"authored_removed":authored_delta[material]})
	f.expect(mismatches.is_empty(),"independent paused raw census closes non-Water materials against native accounting and every authored debit is nonnegative / "+str(mismatches))
	f.expect(all_removed==structural_removed+terrain_removed and structural_transactions.size()>=4,
		"four distinct structural edits plus every terrain edit close the complete authored debit")
	var wood_removed: int = authored_delta[Setup.WOOD]
	f.expect(wood_removed>=structural_removed and wood_removed-structural_removed<=terrain_removed \
		and int(after_inventory.total_material_counts[Setup.WOOD])==original_wood-wood_removed \
		and f.material_count(Setup.WOOD)==original_wood-wood_removed and f.tick()>native_start,
		"live erosion debits the exact per-material Wood inventory while native time continues")
	evidence.live_erosion={"receipts":records,"input_to_publication_usec":gesture_completed_usec-start,
		"resume_to_first_pointer_usec":start-resume_started_usec,
		"paused_verification_usec":Time.get_ticks_usec()-gesture_completed_usec,
		"input_timing_scope":"held pointer start through actual last edit geometry/publication drain; excludes later paused census verification",
		"waiting_callbacks":waits,"actual_pointer_events":input.events-events_before,"removed_wood":wood_removed,
		"structural_removed":structural_removed,"terrain_removed":terrain_removed,"authored_destroyed_delta":authored_delta,
		"water_carrier_delta":water_carrier_delta,
		"terrain_sweep_position":terrain_sweep_position,"terrain_transactions":terrain_applied,
		"structural_transactions":structural_transactions,"motion_samples":motion_samples,"callback_delay_seconds":callback_delay,
		"before_inventory":before_inventory,"after_inventory":after_inventory,
		"before_accounting":before_accounting,"after_accounting":after_accounting,
		"native_tick_before":native_start,"native_tick_at_gesture_completion":gesture_completed_tick,"native_tick_after":f.tick()}
	input.select_tool(0,2)
	return f.failures.is_empty()

func _editing_and_restore(callback_delay: float = 0.0) -> bool:
	# An ordinary paint request may wait while a real interval completes. Record
	# actual drain time; do not treat the waiting label as a persistent defect.
	if not await _install("water"): return false
	if not await _live_erosion(callback_delay): return false
	# The independent census intentionally pauses. Resume before the ordinary
	# Water request so this still exercises a real running admission/drain.
	if not f.play(): return false
	f.bench._brush.value = 2
	var paint_witness: Dictionary = {}
	if not await f.until(func():
		if not paint_witness.is_empty(): return true
		if f.host.paused or not f.runtime()._interval_active or f.runtime().physics_ready(): return false
		var state: Dictionary = f.diagnostics()
		paint_witness.assign({"started_usec":Time.get_ticks_usec(),"phase":state.get("phase"),
			"pending_serial":state.get("pending_serial",0),"motion_lease":state.get("motion_lease",0),
			"native_tick":f.tick(),"physical_steps":f.runtime().physical_steps,"physics_ready":false})
		paint_witness.admitted=f.bench.paint(Vector2i(400,200),Setup.WATER)
		return true,
		"ordinary Water input occurs during an actually unfinished physical/native interval"): return false
	if not f.expect(paint_witness.get("admitted")==true,"ordinary Water painting is admitted while Structures moves"): return false
	var started: int = int(paint_witness.started_usec)
	var waited_for_physics: bool = not bool(paint_witness.physics_ready)
	if not await f.pause(): return false
	var elapsed: int = Time.get_ticks_usec()-started
	f.expect(not f.host.simulation_worker.paint_state().get("legacy_busy",true) \
		and f.bench.object_shard_m4_port.pending_count()==0,
		"ordinary painting drains without stale physical-receipt or editing work")
	await f.validate_quantity_ledger()
	var generation: int = int(f.diagnostics().get("world_generation",0))
	var session: int = int(f.frame().get("session",0))
	if not f.expect(f.bench.restore_start(),"Restore current authored start admitted after adverse interaction"): return false
	if not await f.until(f.installed,"restored authored World installed"): return false
	f.expect(f.body_count()==0 and f.bench.object_shard_m4_port.pending_count()==0,
		"restore retires previous physical bodies and edit transactions")
	if not f.play(): return false
	if not await f.until(func(): return int(f.diagnostics().get("world_generation",0))>generation \
		and int(f.frame().get("session",0))!=session,"restore uses a fresh owner generation and session"): return false
	if not await f.pause(): return false
	evidence.editing = {"paint_to_paused_receipt_usec":elapsed,"physical_receipt_wait_observed":waited_for_physics,
		"actual_interval_at_input":paint_witness,
		"pending":f.bench.object_shard_m4_port.pending_count(),"before_generation":generation,
		"after_generation":f.diagnostics().get("world_generation"),"latency_is_advisory":true}
	return true

func _run() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1920,1080)
	input = InputFixture.new(self)
	f = input.f
	if not await f.open("tower"):
		await _finish(); return
	for kind: String in ["water","mixed","exhausted","exhausted_multiple","water","lava","combined","combined"]:
		var ticks: int = 620 if kind in ["lava","combined"] else 24 if kind in ["exhausted","exhausted_multiple"] else 180
		if not await _case(kind,ticks):
			await _finish(); return
	await _editing_and_restore()
	await _finish()

func _finish() -> void:
	if f==null:
		quit(2); return
	f.validate_display()
	evidence.display = f.display_witness()
	await f.close()
	print(JSON.stringify({"schema":"objectshard-m4-resilience-workbench-v1","checks":f.checks,
		"failures":f.failures,"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"evidence":evidence,"scope":"ordinary authored Water/Sand/lava plus genuine Main Rapier motion, finite destination exhaustion, independent quantity ledgers, edit receipt and restore"}))
	quit(0 if f.failures.is_empty() else 1)
