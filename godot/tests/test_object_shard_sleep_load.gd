extends "res://tests/test_owner_playthrough_m5.gd"

# OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001 in the actual Destruction Workshop
# with the production native owner and the selected Rapier backend.
#
# Gallery "Loaded Levers": each Wood lever rests on a RedBrick fulcrum body and
# two terrain caps. A brick module on levers 1 (right arm) and 2 (left arm) is
# cut and its arm island released as moving native rubble (49 carriers each).
# After the rubble settles (and, with Debris sleep, falls asleep) the cap under
# each loaded arm, and under the unloaded control lever 3, is removed.
#
# Arms replay identical owner inputs:
#   awake  Debris sleep off (reference: awake rubble loads through contacts)
#   legacy Debris sleep, Sleeping weight Weightless (#1051 behaviour)
#   wake   Debris sleep, Carried (wake)
#   rest   Debris sleep, Carried (rest)
#
# Rotating a loaded lever soon reaches the existing native contact limit
# (contact_sweep_budget) in every arm, sleep or not. The discriminating
# observation is therefore the lever's early tip, recorded per interval.

const SETTLE_INTERVALS: int = 90
const QUIET_INTERVALS: int = 30
const RESPONSE_INTERVALS: int = 60
const EARLY_INTERVALS: int = 3
const ARMS: Array[Dictionary] = [
	{"name":"awake","sleep":false,"mode":0},
	{"name":"legacy","sleep":true,"mode":0},
	{"name":"wake","sleep":true,"mode":1},
	{"name":"rest","sleep":true,"mode":2},
]
var checks: int = 0
var failures: Array[String] = []
var segments: int = 4


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
	return ok


func _lever_ids() -> Dictionary:
	# Levers are Wood; loads are the 106-cell RedBrick modules; fulcrums are small RedBrick.
	var ids: Dictionary = {}
	for shard: Dictionary in workshop._owner.material_snapshot().shards:
		if not shard.get("has_body", false):
			continue
		var station: int = int(round((float(shard.position_x) + float(shard.width) * 0.5 - 96.0) / 160.0))
		var wood: bool = (shard.get("materials", []) as Array).has(7)
		var key: String = ("lever%d" if wood else ("load%d" if int(shard.structural) >= 90 else "fulcrum%d")) % (station + 1)
		ids[key] = int(shard.id)
	return ids


func _pose(id: int) -> Dictionary:
	for shard: Dictionary in workshop._owner.material_snapshot().shards:
		if int(shard.id) == id:
			var rid: RID = workshop._owner._material_bodies[id].node.get_rid()
			return {"rotation":float(shard.rotation),"angular_velocity":float(shard.angular_velocity),
				"position":[float(shard.position_x),float(shard.position_y)],
				"world_com_x":float(shard.position_x) + float(shard.com_x),
				"sleeping":bool(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING)),
				"constant_force":[PhysicsServer2D.body_get_constant_force(rid).x,PhysicsServer2D.body_get_constant_force(rid).y],
				"constant_torque":PhysicsServer2D.body_get_constant_torque(rid),
				"mass":float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS))}
	return {}


func _levers(ids: Dictionary) -> Dictionary:
	var poses: Dictionary = {}
	for key: String in ["lever1","lever2","lever3"]:
		if ids.has(key):
			poses[key] = _pose(int(ids[key]))
	return poses


func _debris() -> Dictionary:
	var stats: Dictionary = workshop._world.object_shard_m5_status().get("debris_stats", {})
	return {"active":int(workshop._owner.m5_status().get("motion_active", 0)),"asleep":int(stats.get("asleep_now", 0)),
		"sleeps":int(stats.get("sleeps", 0)),"wakes":int(stats.get("wakes", 0))}


func _arm(arm: Dictionary) -> Dictionary:
	var row: Dictionary = {"arm":arm.name,"segments":segments}
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = Gallery.scenario_for_key("loaded-levers")
	workshop._debris_sleep = arm.sleep
	workshop._sleep_load_mode = arm.mode
	workshop._replace_world()
	workshop._segments = segments
	await process_frame
	await process_frame
	if not check(not workshop._stopped, "%s: Loaded Levers authored" % arm.name):
		row["notice"] = workshop._notice.text
		return row
	var ids: Dictionary = _lever_ids()
	row["ids"] = ids
	if not check(ids.has("lever1") and ids.has("lever2") and ids.has("lever3") and ids.has("load1")
			and ids.has("load2") and ids.has("fulcrum3"), "%s: levers, fulcrums and loads discovered" % arm.name):
		return row
	for load_key: String in ["load1","load2"]:
		# Owner order as in the Tower route: cut the fresh authored parent and
		# release its smaller arm island as moving native rubble.
		var before: int = int(workshop._owner.m5_status().get("motion_active", 0))
		var released: bool = await cut_and_release(int(ids[load_key]), false)
		check(released and int(workshop._owner.m5_status().get("motion_active", 0)) == before + 49,
			"%s: %s arm island released as 49 native carriers" % [arm.name, load_key])
	var settled: int = 0
	for i: int in range(SETTLE_INTERVALS):
		if not workshop._step():
			break
		settled += 1
	check(settled == SETTLE_INTERVALS, "%s: rubble settles without a hold" % arm.name)
	row["settled"] = _debris()
	# Quiet window: cost and the actual impulse awake rubble delivers through owner contacts.
	var quiet_started: int = Time.get_ticks_usec()
	var quiet: int = 0
	var contact_impulse: float = 0.0
	for i: int in range(QUIET_INTERVALS):
		if not workshop._step():
			break
		quiet += 1
		for receipt: Dictionary in workshop._world.object_shard_m5_status().get("native_contact", {}).get("receipts", []):
			contact_impulse -= float(receipt.native_impulse[1])
	check(quiet == QUIET_INTERVALS, "%s: quiet window completes" % arm.name)
	row["quiet_usec_per_interval"] = float(Time.get_ticks_usec() - quiet_started) / maxf(1.0, float(quiet))
	row["contact_impulse_per_interval"] = contact_impulse / maxf(1.0, float(quiet))
	row["load_status"] = workshop._owner.debris_sleep_load_status(true)
	row["before"] = _levers(ids)
	# Remove the cap under each loaded arm and under the unloaded control.
	var removed: Array = []
	for group: int in [1, 2, 5]:
		workshop._gallery_support_group = group
		var receipt: Dictionary = workshop._remove_gallery_supports()
		var drained: bool = await drain()
		var cleared: bool = receipt.get("accepted", false) and drained and workshop._cleared_support_groups.has(group)
		for point: Vector2i in Gallery.support_cells(workshop._gallery_recipe, group):
			cleared = cleared and workshop._world.stored_material_at(point.x, point.y) == 0
		removed.append({"group":group,"cleared":cleared,"notice":workshop._notice.text})
		check(cleared, "%s: support group %d withdrawn under native rubble" % [arm.name, group])
	row["removed"] = removed
	var early: Array = []
	var response: int = 0
	for i: int in range(RESPONSE_INTERVALS):
		if not workshop._step():
			break
		response += 1
		if i < EARLY_INTERVALS:
			var poses: Dictionary = _levers(ids)
			var sample: Dictionary = {"interval":i + 1}
			for key: String in poses:
				sample[key] = [float(poses[key].rotation), float(poses[key].angular_velocity)]
			early.append(sample)
	row["early"] = early
	row["response_intervals"] = response
	row["response_stop"] = "" if response == RESPONSE_INTERVALS else str(workshop._terminal_interval_failure.get("reason", workshop._notice.text))
	row["after"] = _levers(ids)
	row["final"] = _debris()
	row["final_load_status"] = workshop._owner.debris_sleep_load_status(true)
	workshop._retire_world()
	workshop.free()
	await process_frame
	return row


func _early_rotation(row: Dictionary, key: String) -> float:
	var early: Array = row.get("early", [])
	return float(early[-1][key][0]) if early.size() == EARLY_INTERVALS and early[-1].has(key) else NAN


func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--segments="):
			segments = clampi(int(arg.trim_prefix("--segments=")), 1, 16)
	var rows: Dictionary = {}
	for arm: Dictionary in ARMS:
		rows[arm.name] = await _arm(arm)
	var control: float = absf(_early_rotation(rows.awake, "lever3"))
	for name: String in rows:
		var row: Dictionary = rows[name]
		check(row.get("early", []).size() == EARLY_INTERVALS, "%s: early response observed before any hold" % name)
		check(absf(_early_rotation(row, "lever3") - _early_rotation(rows.awake, "lever3")) < 1e-5,
			"%s: unloaded control identical across arms" % name)
	var awake: float = _early_rotation(rows.awake, "lever1")
	var legacy: float = _early_rotation(rows.legacy, "lever1")
	var wake: float = _early_rotation(rows.wake, "lever1")
	var rest: float = _early_rotation(rows.rest, "lever1")
	check(awake > 4.0 * control, "awake rubble tips its lever (%.5f vs control %.5f)" % [awake, control])
	check(legacy < 2.0 * control, "weightless sleeping rubble leaves its lever like the control (%.5f)" % legacy)
	check(wake > 0.4 * awake and wake > 3.0 * legacy, "Carried (wake) restores the tip (%.5f)" % wake)
	check(rest > 0.25 * awake and rest > 1.5 * legacy, "Carried (rest) restores the tip (%.5f)" % rest)
	# Sustained response: the carried modes keep tipping after the first wake
	# (displacement hysteresis); weightless rubble never moves its lever.
	for name: String in ["wake","rest"]:
		var after: Dictionary = rows[name].get("after", {})
		if after.has("lever1") and after.has("lever2"):
			check(float(after.lever1.rotation) > 0.02 and float(after.lever2.rotation) < -0.02,
				"%s: both loaded levers tip towards their rubble (%.3f, %.3f)" % [name, float(after.lever1.rotation), float(after.lever2.rotation)])
			check(absf(float(after.lever3.rotation)) < 0.005, "%s: unloaded control stays level" % name)
		check(int(rows[name].final_load_status.get("displacement_wakes", "0")) > 0, "%s: displacement hysteresis released the tipping cohort" % name)
	if rows.legacy.has("after"):
		check(absf(float(rows.legacy.after.lever1.rotation)) < 0.005 and absf(float(rows.legacy.after.lever2.rotation)) < 0.005,
			"legacy: weightless rubble leaves both levers level")
	# Sleep census and delivery identity.
	for name: String in ["legacy","wake","rest"]:
		check(int(rows[name].settled.asleep) >= 70, "%s: settled rubble sleeps (%d)" % [name, int(rows[name].settled.asleep)])
	check(int(rows.awake.settled.asleep) == 0, "awake: no sleeper")
	check(int(rows.legacy.load_status.get("delivered_carriers", "0")) == 0, "legacy delivers nothing")
	var rest_before: Dictionary = rows.rest.before
	var rest_rows: Array = rows.rest.load_status.get("applied", [])
	check(rest_rows.size() == 2, "rest: two loaded levers carry a held force")
	if rest_before.has("lever1") and rest_before.has("lever2"):
		var t1: float = float(rest_before.lever1.constant_torque)
		var t2: float = float(rest_before.lever2.constant_torque)
		check(t1 > 0.0 and t2 < 0.0 and absf(t1 + t2) <= 1e-3 * absf(t1), "rest: mirrored loads give mirrored moments (%.1f, %.1f)" % [t1, t2])
		check(absf(float(rest_before.lever1.constant_force[1]) - 49.0 * 60.0) < 1e-3, "rest: held weight equals 49 carriers x 60")
		check(bool(rest_before.lever1.sleeping), "rest: a loaded lever sleeps under its held weight")
		check(float(rest_before.lever3.constant_force[1]) == 0.0, "rest: unloaded lever carries nothing")
	if rows.wake.before.has("lever1"):
		check(not bool(rows.wake.before.lever1.sleeping), "wake: a loaded lever is kept awake")
		check(float(rows.wake.before.lever1.constant_force[1]) == 0.0, "wake: no held force")
	# No residue: the force each lever still holds is exactly what the ledger says it added.
	for name: String in rows:
		var held: float = 0.0
		for key: String in rows[name].get("after", {}):
			held += float(rows[name].after[key].constant_force[1])
		var recorded: float = 0.0
		for applied: Dictionary in rows[name].get("final_load_status", {}).get("applied", []):
			recorded += float(applied.force)
		check(absf(held - recorded) < 1e-3, "%s: held force equals recorded contribution (%.1f / %.1f)" % [name, held, recorded])
	for name: String in rows:
		check(int(rows[name].final_load_status.get("stale_receipts", "0")) == 0, "%s: no stale receipt delivered" % name)
	print("OBJECTSHARD_SLEEP_LOAD ", JSON.stringify({"schema":"cybersand.objectshard.sleep-load.levers.v1",
		"checks":checks,"failures":failures,"ok":failures.is_empty(),"segments":segments,
		"early_lever1":{"awake":awake,"legacy":legacy,"wake":wake,"rest":rest,"control":control},
		"rows":rows,"engine":Engine.get_version_info().string,"backend":PhysicsServer2D.get_class()}))
	quit(0 if failures.is_empty() else 1)
