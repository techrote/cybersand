extends SceneTree

# Isolated physics research.  The frozen public ObjectShard bridge is the
# control.  No native World, cellular owner, renderer or owner-hardware claim.
const Bridge = preload("res://scripts/object_shard_physics_bridge.gd")
const VariantBridge = preload("res://research/variant_bridge.gd")
const FLOOR_Y: float = 128.0
var _errors: Array[String] = []
var _joint: RID = RID()
var _anchor_body: RID = RID()
var _filter_sentinel: RID = RID()
var _local_anchor := Vector2.ZERO
var _world_anchor := Vector2.ZERO

func _init() -> void:
	call_deferred("_run")

func _require(value: bool, message: String) -> bool:
	if not value:
		_errors.append(message)
		push_error(message)
	return value

func _publication(rectangles: Array, revision: int, expected: Dictionary) -> Dictionary:
	var packed := PackedInt32Array()
	var occupied: Array[Vector2i] = []
	var sum_x: float = 0.0
	var sum_y: float = 0.0
	for raw: Array in rectangles:
		var rect := Rect2i(int(raw[0]), int(raw[1]), int(raw[2]), int(raw[3]))
		packed.append_array(PackedInt32Array([rect.position.x, rect.position.y, rect.size.x, rect.size.y]))
		for y: int in range(rect.position.y, rect.end.y):
			for x: int in range(rect.position.x, rect.end.x):
				occupied.append(Vector2i(x, y))
				sum_x += float(x) + 0.5
				sum_y += float(y) + 0.5
	for raw: Array in expected.get("mass_extra_cells",[]):
		var cell := Vector2i(int(raw[0]),int(raw[1]))
		_require(not occupied.has(cell),"mass-only cargo does not overlap structural cells")
		occupied.append(cell)
		sum_x += float(cell.x)+.5
		sum_y += float(cell.y)+.5
	var mass: float = float(occupied.size())
	var com_x: float = sum_x / mass
	var com_y: float = sum_y / mass
	var inertia: float = 0.0
	occupied.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for cell: Vector2i in occupied:
		var dx: float = float(cell.x) + 0.5 - com_x
		var dy: float = float(cell.y) + 0.5 - com_y
		inertia += dx*dx + dy*dy + 1.0/6.0
	_require(mass == float(expected.mass), "independent mass oracle")
	_require(absf(com_x-float(expected.com[0])) < 1e-10 and absf(com_y-float(expected.com[1])) < 1e-10, "independent COM oracle")
	_require(absf(inertia-float(expected.inertia)) < 1e-6, "independent unit-cell inertia oracle")
	return {"session": 1, "id": 1, "generation": 1, "body_generation": 1,
		"transaction": 1, "geometry_revision": revision, "geometry_digest": "research-" + str(revision),
		"material_revision": revision, "rectangles": packed, "mass": mass,
		"com_x": com_x, "com_y": com_y, "inertia": inertia,
		"origin_x": 64.0, "origin_y": 64.0, "width": int(expected.bounds[0]), "height": int(expected.bounds[1]),
		"vx": 0.0, "vy": 0.0, "angular_velocity": 0.0}

func _sample(bridge: Variant, rectangles: Array, tick: int, phase: String, body_id: int = 1) -> Dictionary:
	var rid: RID = bridge.bodies[body_id].rid
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var omega: float = float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
	var mass: float = float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_MASS))
	var inertia: float = float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA))
	var com: Vector2 = PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	var world_com: Vector2 = pose * com
	var lowest: float = -INF
	for raw: Array in rectangles:
		for corner: Vector2 in [Vector2(raw[0],raw[1]), Vector2(raw[0]+raw[2],raw[1]),
			Vector2(raw[0],raw[1]+raw[3]), Vector2(raw[0]+raw[2],raw[1]+raw[3])]:
			lowest = maxf(lowest, (pose * corner).y)
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
	var result: Dictionary = {"tick": tick, "phase": phase, "x": pose.origin.x, "y": pose.origin.y,
		"rotation": pose.get_rotation(), "vx": velocity.x, "vy": velocity.y, "omega": omega,
		"sleeping": bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)),
		"floor_penetration": maxf(0.0, lowest-FLOOR_Y), "floor_gap": FLOOR_Y-lowest,
		"reported_contacts": direct.get_contact_count() if direct != null else -1,
		"mass": mass, "inertia": inertia, "com_x": com.x, "com_y": com.y,
		"gravity_scale": float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE)),
		"linear_damping": float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_LINEAR_DAMP)),
		"angular_damping": float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP)),
		"world_com_x": world_com.x, "world_com_y": world_com.y,
		"kinetic_energy": 0.5*mass*float(velocity.length_squared()) + 0.5*inertia*omega*omega,
		"angular_momentum_world_origin": inertia*omega + mass*(world_com.x*velocity.y-world_com.y*velocity.x)}
	if _joint.is_valid() and body_id == 1:
		var actual_anchor: Vector2 = pose * _local_anchor
		result["joint_type"] = PhysicsServer2D.joint_get_type(_joint)
		result["world_anchor_error"] = actual_anchor.distance_to(_world_anchor)
		result["actual_anchor_x"] = actual_anchor.x
		result["actual_anchor_y"] = actual_anchor.y
	return result

func _contact_features(bridge: Variant, tick: int) -> Dictionary:
	var rid: RID = bridge.bodies[1].rid
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
	var contacts: Array = []
	if direct != null:
		for index: int in range(direct.get_contact_count()):
			var shape_index: int = direct.get_contact_local_shape(index)
			var item: Dictionary = {"local_shape_index": shape_index,
				"collider_shape_index": direct.get_contact_collider_shape(index)}
			var position: Vector2 = direct.get_contact_local_position(index)
			var normal: Vector2 = direct.get_contact_local_normal(index)
			var impulse: Vector2 = direct.get_contact_impulse(index)
			item["get_contact_local_position"] = [position.x,position.y]
			item["get_contact_local_normal"] = [normal.x,normal.y]
			item["get_contact_impulse"] = [impulse.x,impulse.y]
			if shape_index >= 0 and shape_index < PhysicsServer2D.body_get_shape_count(rid):
				var shape: RID = PhysicsServer2D.body_get_shape(rid,shape_index)
				var half: Vector2 = PhysicsServer2D.shape_get_data(shape)
				var local_pose: Transform2D = PhysicsServer2D.body_get_shape_transform(rid,shape_index)
				item["shape_rid_id"] = str(shape.get_id())
				item["shape_half_size"] = [half.x,half.y]
				item["shape_local_origin"] = [local_pose.origin.x,local_pose.origin.y]
			else:
				item["shape_index_outside_current_body"] = true
			contacts.append(item)
	return {"tick":tick,"reported_contacts":contacts,"reporting_cap":32}

func _query_cell(bridge: Variant, local_cell: Vector2i, expected: bool) -> Dictionary:
	var rid: RID = bridge.bodies[1].rid
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var point: Vector2 = pose * (Vector2(local_cell)+Vector2(.5,.5))
	var parameters := PhysicsPointQueryParameters2D.new()
	parameters.position = point
	parameters.collide_with_areas = false
	parameters.collide_with_bodies = true
	parameters.collision_mask = 1
	var direct: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(bridge.space)
	var hits: Array = direct.intersect_point(parameters,32)
	var own_hit: bool = false
	for hit: Dictionary in hits:
		own_hit = own_hit or hit.rid == rid
	_require(own_hit==expected,"post-eight-step own-body occupancy query")
	return {"local_cell":[local_cell.x,local_cell.y],"world_point":[point.x,point.y],
		"own_body_hit":own_hit,"expected_own_body_hit":expected,"reported_hits":hits.size()}

func _boundary_queries(bridge: Variant, dimensions: Array) -> Array:
	var rid: RID = bridge.bodies[1].rid
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var excluded: Array[RID] = []
	for entry: Dictionary in bridge.terrain.values():excluded.append(entry.rid)
	for entry: Dictionary in bridge.bodies.values():
		if entry.rid!=rid:excluded.append(entry.rid)
	if _anchor_body.is_valid():excluded.append(_anchor_body)
	if _filter_sentinel.is_valid():excluded.append(_filter_sentinel)
	var height: float = float(dimensions[1])
	var definitions: Array = [
		{"name":"bottom_of_leftmost_column","boundary":Vector2(.5,height),"from":Vector2(.5,height+2),"to":Vector2(.5,height-2)},
		{"name":"left_of_bottom_cell","boundary":Vector2(0,height-.5),"from":Vector2(-2,height-.5),"to":Vector2(2,height-.5)}]
	var out: Array = []
	var direct: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(bridge.space)
	for definition: Dictionary in definitions:
		var query := PhysicsRayQueryParameters2D.create(pose*definition.from,pose*definition.to,1,excluded)
		query.collide_with_areas = false
		var hit: Dictionary = direct.intersect_ray(query)
		var expected: Vector2 = pose*definition.boundary
		var row: Dictionary = {"name":definition.name,"expected_world_boundary":[expected.x,expected.y],
			"expected_local_boundary":[definition.boundary.x,definition.boundary.y],"hit":not hit.is_empty()}
		if not hit.is_empty():
			var actual: Vector2 = hit.position
			var local: Vector2 = pose.affine_inverse()*actual
			row["own_body_hit"] = hit.rid==rid
			row["actual_world_boundary"] = [actual.x,actual.y]
			row["actual_local_boundary"] = [local.x,local.y]
			row["world_boundary_error"] = actual.distance_to(expected)
			row["shape_index"] = hit.shape
		out.append(row)
	return out

func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not _require(args.size() == 2, "need input and output paths"):
		quit(2)
		return
	var input: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	if not _require(input is Dictionary, "input JSON dictionary"):
		quit(2)
		return
	if not _require(ClassDB.class_exists(&"RapierPhysicsServer2D"), "accepted Rapier server class"):
		quit(2)
		return
	var variant: String = str(input.variant)
	var bridge: Variant = Bridge.new()
	var mode: String = {"exact_diff_wake": "exact_diff", "staged_full_replace_wake": "staged",
		"reverse_full_replace_wake": "reverse", "detached_full_replace_wake": "detached",
		"detached_full_replace_repin": "detached", "exact_diff_refresh_transforms":"exact_diff",
		"exact_diff_filter_hook":"exact_diff"}.get(variant, "")
	if not mode.is_empty():
		bridge = VariantBridge.new()
		bridge.research_mode = mode
	var result: Dictionary = bridge.initialize(1)
	_require(result.get("ok", false), "bridge initialize: " + str(result))
	result = bridge.install_terrain([{"id": 1, "session": 1, "revision": 1, "digest": "floor",
		"rectangles": PackedInt32Array([-256,int(FLOOR_Y),1024,8])}])
	_require(result.get("ok", false), "floor install: " + str(result))
	var publication: Dictionary = _publication(input.before, 1, input.original_oracle)
	var created: int = Time.get_ticks_usec()
	result = bridge.reserve_body(publication)
	var reservation_usec: int = Time.get_ticks_usec()-created
	_require(result.get("ok", false), "body reserve: " + str(result))
	result = bridge.activate(publication)
	_require(result.get("ok", false), "body activate: " + str(result))
	var rid: RID = bridge.bodies[1].rid
	# All arms in this apparatus revision have the same distant shapeless
	# static sentinel. Only the declared hook arm adds a noninteracting exception.
	_filter_sentinel = PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(_filter_sentinel,PhysicsServer2D.BODY_MODE_STATIC)
	PhysicsServer2D.body_set_space(_filter_sentinel,bridge.space)
	PhysicsServer2D.body_set_state(_filter_sentinel,PhysicsServer2D.BODY_STATE_TRANSFORM,Transform2D(0.0,Vector2(-4096,-4096)))
	if variant == "exact_diff_filter_hook":
		PhysicsServer2D.body_add_collision_exception(rid,_filter_sentinel)
	if input.motion == "free_spin":
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, 0.0)
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(5.0,-2.0))
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.25)
	if input.motion == "pinned":
		# Both real bodies must already belong to the same space.  An empty body_b
		# RID does not create a working pin on the accepted addon.
		_local_anchor = Vector2(float(input.physical_dimensions[0])*.5, 0.0)
		var initial_pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		_world_anchor = initial_pose * _local_anchor
		_anchor_body = PhysicsServer2D.body_create()
		PhysicsServer2D.body_set_mode(_anchor_body, PhysicsServer2D.BODY_MODE_STATIC)
		PhysicsServer2D.body_set_space(_anchor_body, bridge.space)
		PhysicsServer2D.body_set_state(_anchor_body, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0,_world_anchor))
		_joint = PhysicsServer2D.joint_create()
		PhysicsServer2D.joint_make_pin(_joint,_world_anchor,rid,_anchor_body)
		PhysicsServer2D.joint_disable_collisions_between_bodies(_joint,true)
		_require(PhysicsServer2D.joint_get_type(_joint) == PhysicsServer2D.JOINT_TYPE_PIN, "pin installed with actual static anchor")
	var neighbor_count: int = int(input.get("neighbor_bodies",0))
	for neighbor_index: int in range(neighbor_count):
		var neighbor: Dictionary = _publication(input.neighbor_rectangles,1,input.neighbor_oracle)
		neighbor.id = neighbor_index+2
		neighbor.origin_y = 64.0-8.5*float(neighbor_index+1)
		result = bridge.reserve_body(neighbor)
		_require(result.get("ok",false),"neighbor reservation: "+str(result))
		result = bridge.activate(neighbor)
		_require(result.get("ok",false),"neighbor activation: "+str(result))
	var samples: Array = []
	var timings: Array = []
	var contact_observations: Array = []
	var query_observations: Array = []
	var mutation: Dictionary = {}
	var mutation_records: Array = []
	var settle_steps: int = int(input.settle_steps)
	var after_steps: int = int(input.after_steps)
	var total_steps: int = int(input.get("total_steps",settle_steps+after_steps))
	var scheduled: Dictionary = {}
	if input.has("mutations"):
		for change: Dictionary in input.mutations:
			scheduled[int(change.tick)] = change
	else:
		scheduled[settle_steps] = {"rectangles":input.after,"oracle":input.changed_oracle,"revision":2,"erased_cell":[0,0]}
	var contact_ticks: Dictionary = {}
	var query_ticks: Dictionary = {}
	for at: int in scheduled:
		for offset: int in range(-1,8):
			contact_ticks[at+offset] = true
		query_ticks[at+7] = scheduled[at]
	var rectangles: Array = input.before
	for tick: int in range(total_steps):
		if scheduled.has(tick):
			var change: Dictionary = scheduled[tick]
			if input.motion == "slide":
				# Controlled external launch after resting; every arm receives the
				# same COM velocity, no angular impulse, and explicit activation.
				PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(40.0,0.0))
				PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING,false)
			var before_sample: Dictionary = _sample(bridge, rectangles, tick, "before_mutation")
			var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
			var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			var omega: float = float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
			var prior_com: Vector2 = PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
			var old_shapes: Array = bridge.bodies[1].shapes.duplicate()
			var next: Dictionary = publication if variant == "unchanged_control" else _publication(change.rectangles, int(change.revision), change.oracle)
			var begin: int = Time.get_ticks_usec()
			result = bridge.install_geometry(next)
			var install_usec: int = Time.get_ticks_usec()-begin
			var geometry_call_usec: int = install_usec
			var joint_rebind_usec: int = 0
			var shape_transform_refresh_usec: int = 0
			_require(result.get("ok", false), "geometry install: " + str(result))
			if variant == "exact_diff_refresh_transforms":
				# Same exact local transforms, explicitly reissued after COM/mass.
				# A causal cache/pose refresh experiment, not a production policy.
				var refresh_begin: int = Time.get_ticks_usec()
				for shape_index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
					PhysicsServer2D.body_set_shape_transform(rid,shape_index,PhysicsServer2D.body_get_shape_transform(rid,shape_index))
				shape_transform_refresh_usec = Time.get_ticks_usec()-refresh_begin
				install_usec += shape_transform_refresh_usec
			if variant == "detached_full_replace_repin":
				# Causal owner-side control: recreate this explicitly known pin.
				# This does not preserve an arbitrary authored constraint graph,
				# motor settings, callbacks or unknown local anchor semantics.
				var rebind_begin: int = Time.get_ticks_usec()
				PhysicsServer2D.joint_make_pin(_joint,_world_anchor,rid,_anchor_body)
				PhysicsServer2D.joint_disable_collisions_between_bodies(_joint,true)
				joint_rebind_usec = Time.get_ticks_usec()-rebind_begin
				install_usec += joint_rebind_usec
				_require(PhysicsServer2D.joint_get_type(_joint)==PhysicsServer2D.JOINT_TYPE_PIN,"explicit pin reconstruction type")
			_require(PhysicsServer2D.body_get_space(rid) == bridge.space, "mutation preserves space attachment")
			_require(PhysicsServer2D.body_get_mode(rid) == PhysicsServer2D.BODY_MODE_RIGID, "mutation preserves rigid mode")
			_require(is_equal_approx(float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE)),
				float(before_sample.gravity_scale)), "mutation preserves gravity scale")
			if variant == "full_replace_restore_sleep":
				# Deliberate negative historical-policy control; source wakes instead.
				PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, before_sample.sleeping)
			if variant != "unchanged_control":
				rectangles = change.rectangles
			var new_com: Vector2 = PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
			var shift: Vector2 = pose.basis_xform(new_com-prior_com)
			var expected_velocity: Vector2 = velocity + Vector2(-shift.y,shift.x)*omega
			var actual_velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			var retained: int = 0
			for old: RID in old_shapes:
				if old in bridge.bodies[1].shapes:
					retained += 1
			mutation = {"tick":tick,"requested_revision":int(change.revision),"requested_erased_cell":change.erased_cell,
				"actual_shape_count":PhysicsServer2D.body_get_shape_count(rid),
				"install_usec": install_usec, "retained_rids": retained, "before": before_sample,
				"geometry_call_usec":geometry_call_usec,"joint_rebind_usec":joint_rebind_usec,
				"shape_transform_refresh_usec":shape_transform_refresh_usec,
				"joint_explicitly_reconstructed":variant=="detached_full_replace_repin",
				"after": _sample(bridge, rectangles, tick, "after_mutation"),
				"velocity_continuity_error": actual_velocity.distance_to(expected_velocity),
				"geometry_receipt_ok": result.get("ok", false),
				"source_wake_policy_overridden": variant == "full_replace_restore_sleep"}
			if not mode.is_empty():
				mutation["stage_usec"] = bridge.research_stages.duplicate()
			var neighbor_samples: Array = []
			for neighbor_index: int in range(neighbor_count):
				neighbor_samples.append(_sample(bridge,input.neighbor_rectangles,tick,"neighbor_after_mutation",neighbor_index+2))
			mutation["neighbor_samples"] = neighbor_samples
			mutation_records.append(mutation.duplicate(true))
		var before_step: int = int(bridge.timings.rapier_step_usec)
		var before_flush: int = int(bridge.timings.rapier_flush_usec)
		var begin: int = Time.get_ticks_usec()
		result = bridge.step()
		var outer_usec: int = Time.get_ticks_usec()-begin
		if not _require(result.get("ok", false), "bounded bridge step " + str(tick) + ": " + str(result)):
			break
		timings.append([tick,int(bridge.timings.rapier_step_usec)-before_step,
			int(bridge.timings.rapier_flush_usec)-before_flush,outer_usec])
		if tick >= maxi(0,settle_steps-120):
			samples.append(_sample(bridge,rectangles,tick,"settled_control" if tick < settle_steps else "post_mutation"))
		if contact_ticks.has(tick) or tick == total_steps-1:
			contact_observations.append(_contact_features(bridge,tick))
		if query_ticks.has(tick):
			var edited_cell: Array = query_ticks[tick].erased_cell
			query_observations.append({"tick":tick,"erased":_query_cell(bridge,Vector2i(int(edited_cell[0]),int(edited_cell[1])),bool(input.get("expected_probe_cell_hit",variant=="unchanged_control"))),
				"retained":_query_cell(bridge,Vector2i(0,int(input.physical_dimensions[1])-1),true)})
	var output: Dictionary = {"schema": "cybersand.rr002.structural.physics.sequence.trace.v1" if input.has("mutations") else "cybersand.rr002.structural.physics.trace.v2",
		"engine_version": Engine.get_version_info(), "fixture": input, "reservation_usec": reservation_usec,
		"mutation": mutation, "samples": samples, "timings": timings,"contact_observations":contact_observations,
		"mutation_records":mutation_records,
		"query_observations":query_observations,
		"timing_columns": ["tick","rapier_step_usec","query_flush_usec","bridge_step_outer_usec"],
		"errors": _errors, "finished_steps": bridge.steps, "diagnostics": bridge.diagnostics(),
		"ok": _errors.is_empty() and bridge.steps == total_steps and mutation_records.size() == scheduled.size()}
	var neighbor_last: Array = []
	for neighbor_index: int in range(neighbor_count):
		neighbor_last.append(_sample(bridge,input.neighbor_rectangles,total_steps,"neighbor_final",neighbor_index+2))
	output["neighbor_last_samples"] = neighbor_last
	output["filter_hook_control"] = {"sentinel_in_all_arms":true,"sentinel_shapeless":true,"sentinel_position":[-4096,-4096],
		"exception_added":variant=="exact_diff_filter_hook","no_tested_contact_pair_excluded":true,
		"interpretation":"Accepted-addon FILTER_CONTACT_PAIRS hook prevents Rapier contact recycling; source-derived causal control, not production policy."}
	output["boundary_queries_after_final_step"] = _boundary_queries(bridge,input.physical_dimensions)
	if _joint.is_valid():
		output["pin_fixture"] = {"local_anchor":[_local_anchor.x,_local_anchor.y],
			"fixed_world_anchor":[_world_anchor.x,_world_anchor.y],"anchor_has_shape":false,
			"interpretation":"Joint type alone cannot establish that the backend constraint survived; use trajectory anchor error."}
	var physics_settings: Dictionary = {}
	for property: Dictionary in ProjectSettings.get_property_list():
		var key: String = str(property.name)
		if key.begins_with("physics/2d/") or key.begins_with("physics/rapier") or key.begins_with("physics/common/"):
			physics_settings[key] = ProjectSettings.get_setting(key)
	output["registered_physics_settings"] = physics_settings
	output["processor_name"] = OS.get_processor_name()
	output["processor_count"] = OS.get_processor_count()
	var shutdown_begin: int = Time.get_ticks_usec()
	if _joint.is_valid():
		PhysicsServer2D.free_rid(_joint)
		PhysicsServer2D.free_rid(_anchor_body)
	PhysicsServer2D.free_rid(_filter_sentinel)
	bridge.shutdown()
	output["shutdown_usec"] = Time.get_ticks_usec()-shutdown_begin
	var file: FileAccess = FileAccess.open(args[1],FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(output,"\t"))
		file.close()
	else:
		_require(false,"cannot write output")
	print("RR002_STRUCTURAL_PHYSICS ",JSON.stringify({"ok":output.ok,"variant":variant,"shapes":input.before.size(),"errors":_errors}))
	quit(0 if _errors.is_empty() else 1)
