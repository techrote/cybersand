extends "res://tests/test_object_shard_owned_session.gd"

# Incumbent force-to-impulse transport witness, never a sleeping-load fix.
const SETTLE_INTERVALS: int = 180
const LOAD: Vector2 = Vector2(0.0, 10.0)

func observe_rid(rid: RID) -> Dictionary:
	var transform: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	return {"sleeping":bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)),
		"position":[transform.origin.x,transform.origin.y],"velocity":[velocity.x,velocity.y],
		"angular_velocity":PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)}

func load_arm(label: String, segments: int, settle: bool, sleeping: bool, load: Vector2) -> Dictionary:
	var value: Dictionary = fixture()
	var owner: RefCounted = value.owner
	var row: Dictionary = {"case":label,"segments":segments,"grounded":settle,
		"requested_sleeping":sleeping,"force":[load.x,load.y]}
	if not check(value.admission.get("accepted",false),label + ":selected owner admitted"):
		close(value)
		return row
	author(value,Vector2i(50,160 if settle else 25),Vector2i(9,3))
	if not check(owner.synchronize_population().get("accepted",false),label + ":body admitted"):
		close(value)
		return row
	for i: int in range(SETTLE_INTERVALS if settle else 0):
		if not check(owner.run_material_interval(4).get("accepted",false),label + ":settling interval"):
			close(value)
			return row
	var snapshot: Dictionary = owner.material_snapshot()
	if not check(snapshot.shards.size() == 1 and wood_census(snapshot) == 27,label + ":exact coherent custody"):
		close(value)
		return row
	var shard: Dictionary = snapshot.shards[0]
	var id: int = int(shard.id)
	if settle:
		check(float(shard.position_y) > 190.0 and float(shard.position_y) < 200.0
			and absf(float(shard.vy)) < 1.0,label + ":resting on native terrain")
	var rid: RID = owner._material_bodies[id].node.get_rid()
	row["mass"] = float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_MASS))
	row["natural"] = observe_rid(rid)
	# Explicitly park or wake *before* the measured interval. Natural sleep is reported separately.
	PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING,sleeping)
	row["before"] = observe_rid(rid)
	check(bool(row.before.sleeping) == sleeping,label + ":initial sleeping flag")
	var commands: Array[Dictionary] = [{"kind":"force","body_id":id,"force":load,"torque":0.0}]
	var before_tick: int = value.world.get_tick_index()
	var before_step: int = owner.observe().step
	var interval: Dictionary = owner.run_material_interval(segments,commands)
	row["accepted"] = interval.get("accepted",false)
	row["reason"] = interval.get("reason","")
	row["after"] = observe_rid(rid)
	row["native_ticks"] = value.world.get_tick_index() - before_tick
	row["solver_segments"] = owner.observe().step - before_step
	check(row.accepted and row.native_ticks == 1 and row.solver_segments == segments,
		label + ":one native boundary and exact selected-solver segment count")
	var after_snapshot: Dictionary = owner.material_snapshot()
	check(wood_census(after_snapshot) == 27 and after_snapshot.shards.size() == 1,
		label + ":no inventory loss or geometry replacement")
	if after_snapshot.shards.size() == 1:
		check(int(after_snapshot.shards[0].id) == id and owner._material_bodies[id].node.get_rid() == rid,
			label + ":same logical body and RID")
	close(value)
	return row

# This is an authenticated native terrain edit, not a synthetic sleep flag transition.
func withdrawal_control() -> Dictionary:
	var label: String = "settled_support_withdrawal"
	var row: Dictionary = {"case":label}
	var value: Dictionary = fixture()
	var owner: RefCounted = value.owner
	if not check(value.admission.get("accepted",false),label + ":owner admitted"):
		close(value)
		return row
	author(value,Vector2i(50,160),Vector2i(9,3))
	if not check(owner.synchronize_population().get("accepted",false),label + ":body admitted"):
		close(value)
		return row
	for i: int in range(SETTLE_INTERVALS):
		if not check(owner.run_material_interval(4).get("accepted",false),label + ":settling interval"):
			close(value)
			return row
	var snapshot: Dictionary = owner.material_snapshot()
	if not check(snapshot.shards.size() == 1 and wood_census(snapshot) == 27,label + ":exact coherent custody"):
		close(value)
		return row
	var id: int = int(snapshot.shards[0].id)
	var rid: RID = owner._material_bodies[id].node.get_rid()
	row["before"] = observe_rid(rid)
	check(row.before.sleeping,label + ":naturally settled asleep")
	var expected_cells: Array[Vector2i] = []
	for y: int in range(200,208):
		for x: int in range(42,66):
			expected_cells.append(Vector2i(x,y))
	var native_tick: int = value.world.get_tick_index()
	var solver_step: int = owner.observe().step
	var result: Dictionary = owner.request_world_support_removal(expected_cells)
	row["removed_cells"] = result.get("removed_cells",0)
	row["woken_bodies"] = result.get("woken_bodies",[])
	row["removal_reason"] = result.get("reason","")
	row["after_edit"] = observe_rid(rid)
	check(result.get("accepted",false) and result.get("committed",false)
		and row.removed_cells == expected_cells.size(),label + ":native terrain withdrawal committed")
	check(row.woken_bodies.has(id) and not row.after_edit.sleeping
		and row.after_edit.position == row.before.position,label + ":same body wakes without fabricated displacement")
	check(value.world.get_tick_index() == native_tick and owner.observe().step == solver_step,
		label + ":edit consumes no native tick or solver segment")
	var fall: Dictionary = owner.run_material_interval(4)
	row["after_solver"] = observe_rid(rid)
	check(fall.get("accepted",false) and float(row.after_solver.position[1]) > float(row.before.position[1])
		and float(row.after_solver.velocity[1]) > 0.0,label + ":next real solver interval falls")
	check(wood_census(owner.material_snapshot()) == 27,label + ":withdrawal preserves Wood custody")
	close(value)
	return row

func isolated_recipient() -> Dictionary:
	var label: String = "two_settled_recipients_one_load"
	var row: Dictionary = {"case":label}
	var value: Dictionary = fixture()
	var owner: RefCounted = value.owner
	if not check(value.admission.get("accepted",false),label + ":owner admitted"):
		close(value)
		return row
	author(value,Vector2i(50,160),Vector2i(9,3))
	author(value,Vector2i(122,160),Vector2i(9,3))
	if not check(owner.synchronize_population().get("accepted",false),label + ":two bodies admitted"):
		close(value)
		return row
	for i: int in range(SETTLE_INTERVALS):
		if not check(owner.run_material_interval(4).get("accepted",false),label + ":settling interval"):
			close(value)
			return row
	var snapshot: Dictionary = owner.material_snapshot()
	if not check(snapshot.shards.size() == 2 and wood_census(snapshot) == 54,label + ":separate native inventories"):
		close(value)
		return row
	var a: Dictionary = snapshot.shards[0]
	var b: Dictionary = snapshot.shards[1]
	if float(a.position_x) > float(b.position_x):
		var previous: Dictionary = a
		a = b
		b = previous
	var selected: RID = owner._material_bodies[int(a.id)].node.get_rid()
	var unrelated: RID = owner._material_bodies[int(b.id)].node.get_rid()
	row["selected_before"] = observe_rid(selected)
	row["unrelated_before"] = observe_rid(unrelated)
	check(row.selected_before.sleeping and row.unrelated_before.sleeping,
		label + ":both distinct owners naturally asleep")
	var commands: Array[Dictionary] = [{"kind":"force","body_id":int(a.id),"force":LOAD,"torque":0.0}]
	var answer: Dictionary = owner.run_material_interval(4,commands)
	row["accepted"] = answer.get("accepted",false)
	row["selected_after"] = observe_rid(selected)
	row["unrelated_after"] = observe_rid(unrelated)
	check(row.accepted and not row.selected_after.sleeping and row.unrelated_after.sleeping,
		label + ":command wakes selected body only")
	check(row.unrelated_after == row.unrelated_before and wood_census(owner.material_snapshot()) == 54,
		label + ":unrelated pose, velocity and shared material census unchanged")
	close(value)
	return row

func run() -> void:
	var settled_zero: Dictionary = load_arm("settled_parked_zero",4,true,true,Vector2.ZERO)
	var settled_load: Dictionary = load_arm("settled_parked_load",4,true,true,LOAD)
	var awake_load: Dictionary = load_arm("settled_awake_load",4,true,false,LOAD)
	records.append_array([settled_zero,settled_load,awake_load])
	if settled_zero.has("after") and settled_load.has("after"):
		check(settled_zero.after.sleeping,"parked zero-load control stays asleep")
		check(not settled_load.after.sleeping,"nonzero incumbent transport explicitly wakes settled owner")
	for segments: int in [1,4,8]:
		var free_zero: Dictionary = load_arm("free_zero",segments,false,false,Vector2.ZERO)
		var free_load: Dictionary = load_arm("free_load",segments,false,false,LOAD)
		records.append_array([free_zero,free_load])
		if free_zero.has("after") and free_load.has("after"):
			var dv: float = float(free_load.after.velocity[1]) - float(free_zero.after.velocity[1])
			free_load["matched_delta_v_y"] = dv
			var mass: float = float(free_load.mass)
			var expected: float = LOAD.y / (60.0 * mass) if mass > 0.0 else NAN
			free_load["ideal_delta_v_y_no_damping"] = expected
			check(is_finite(dv) and is_finite(expected) and absf(dv-expected) <= 0.003 * expected,
				"free body: measured differential matches one 60 Hz impulse within 0.3%")
	records.append(withdrawal_control())
	records.append(isolated_recipient())
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"all owned material sessions retired")
	print("OBJECT_SHARD_INCUMBENT_LOAD ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"scope":"current transport only; intentionally parked owner; no sleeping-grain load bridge",
		"failures":failures,"records":records}))
	quit(0 if failures.is_empty() else 1)
