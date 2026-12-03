extends SceneTree

const Specimen = preload("res://scripts/mechanical_material_flight_specimen.gd")
const Forces = preload("res://scripts/mechanical_environmental_forces.gd")
var checks: int = 0
var failures: Array[String] = []
var measurements: Array[Dictionary] = []
var actual_steps: int = 0
var native_ticks: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
	return value

func census(frame: Dictionary) -> int:
	var result: int = int(frame.world_material_counts[7])
	for shard: Dictionary in frame.shards:
		if shard.owns_inventory:
			for material: int in shard.materials:
				result += int(material == 7)
	return result

func material_rows(frame: Dictionary) -> Array:
	var result: Array = []
	for shard: Dictionary in frame.shards:
		var row: Dictionary = {}
		for key: String in ["id", "source_parent_id", "has_body", "lifecycle", "structural", "mass", "com_x", "com_y",
			"inertia", "position_x", "position_y", "rotation", "vx", "vy", "angular_velocity", "sleeping", "geometry_revision"]:
			row[key] = shard[key]
		result.append(row)
	return result

func readback(specimen: RefCounted, label: String) -> Dictionary:
	var frame: Dictionary = specimen.material_snapshot(false)
	check(frame.get("ok", false), label + ":actual native readback")
	check(census(frame) == Specimen.INITIAL_WOOD - specimen.erased_cells, label + ":exact remaining Wood custody")
	check(frame.world_material_counts[7] == 0 and frame.world_material_counts[1] == 2048,
		label + ":single material ownership and unchanged native Stone")
	var ids := PackedInt64Array()
	var total_mass: float = 0.0
	for shard: Dictionary in frame.shards:
		if not shard.has_body:
			continue
		ids.append(int(shard.id))
		check(shard.owns_inventory and shard.structural > 0 and not shard.geometry_pending,
			label + ":live structural force recipients")
		check(shard.applied_physics_revision == shard.geometry_revision, label + ":native geometry acknowledgement")
		var node: RigidBody2D = specimen.owner._material_bodies[int(shard.id)].node
		check(is_equal_approx(node.mass, shard.mass) and is_equal_approx(node.inertia, shard.inertia)
			and node.center_of_mass.is_equal_approx(Vector2(shard.com_x, shard.com_y)),
			label + ":actual mass centre and inertia match inventory")
		total_mass += float(shard.mass)
	check(ids == specimen.snapshot().body_ids, label + ":exact active material mechanical roster")
	check(is_equal_approx(total_mass, float(Specimen.INITIAL_WOOD - specimen.erased_cells)), label + ":material total mass")
	return frame

func complete_sequence(workers: int, segments: int) -> String:
	var label: String = "workers%d/segments%d" % [workers, segments]
	var specimen: RefCounted = Specimen.new()
	var admitted: Dictionary = specimen.initialize(self, workers, segments)
	if not check(admitted.get("ok", false), label + ":actual native material glider admitted"):
		measurements.append({"case": label, "admission": admitted})
		specimen.retire()
		return ""
	var first: Dictionary = readback(specimen, label + "/initial")
	var parent_id: int = first.shards[0].id
	var parent_rid: RID = specimen.owner._material_bodies[parent_id].node.get_rid()
	var initial_tick: int = specimen.native.get_tick_index()
	var contact_turns: int = 0
	var first_contact: int = -1
	var trace: Array = []
	var rows: Array = []
	var completed: int = 0
	for step: int in range(600):
		if step in [60, 90, 120]:
			var old_adapter: RefCounted = specimen.adapter
			var old_sample: Dictionary = old_adapter.sample()
			check(old_sample.get("ok", false), label + ":sample before damage")
			var changed: Dictionary = specimen.damage("sever_tail" if step == 120 else "erode_wing")
			check(changed.get("ok", false) and changed.get("removed") == (3 if step == 120 else 4),
				label + ":actual progressive erasure/separation")
			check(specimen.last.erased_cells == specimen.erased_cells and specimen.last.plan.is_empty()
				and specimen.last.active_bodies == specimen.snapshot().body_ids.size(),
				label + ":damage publishes fresh counts and retires obsolete force drawings")
			check(not old_adapter.prepare(old_sample.get("ticket", 0), []).get("ok", false),
				label + ":old geometry/roster ticket retired")
			check(specimen.owner._material_bodies[parent_id].node.get_rid() == parent_rid,
				label + ":parent geometry replacement preserves identity")
			readback(specimen, label + "/damage%d" % step)
			check(specimen.native.get_tick_index() == initial_tick + step, label + ":damage consumes no semantic time")
		var result: Dictionary = specimen.turn({"drive": 0.0, "steer": 0.0, "brake": false})
		if not check(result.get("ok", false), label + ":complete native/mechanical interval"):
			measurements.append({"case": label, "failed_step": step, "result": result})
			break
		completed += 1
		actual_steps += segments
		native_ticks += 1
		check(specimen.snapshot().step == completed * segments, label + ":one authoritative segment count")
		check(specimen.native.get_tick_index() == initial_tick + completed, label + ":one native tick per interval")
		check(absf(specimen.elapsed - completed / 60.0) < 0.0000001, label + ":aggregate elapsed time")
		var frame: Dictionary = readback(specimen, label)
		if int(result.terrain_response_observations) > 0:
			contact_turns += 1
			if first_contact < 0: first_contact = step
		trace.append({"step": step, "state": Array(specimen.snapshot().states), "wood": census(frame),
			"terrain_response_observations": result.terrain_response_observations})
		if step in [0, 59, 60, 90, 119, 120, 180, 300, 420, 599]:
			rows.append({"step": step, "native_tick": frame.tick, "material": material_rows(frame),
				"terrain_responses": result.terrain_response_observations, "terrain_impulse_readback": result.terrain_impulse,
				"surfaces": result.plan.bodies})
		for plan: Dictionary in result.plan.bodies:
			check(plan.model.valid and plan.model.thrust == Vector2.ZERO and not plan.model.powered,
				label + ":unpowered distributed flight")
			for surface: Dictionary in plan.model.surfaces:
				check(surface.spatial_air_sample and surface.area_fraction >= 0.0 and surface.area_fraction <= 1.0,
					label + ":centroid-specific field sample")
		if step >= 120:
			check(frame.shards.size() == 2 and specimen.snapshot().body_ids.size() == 2, label + ":continuing fragment roster")
			for plan: Dictionary in result.plan.bodies:
				if int(plan.id) == parent_id:
					check(is_equal_approx(plan.material.aerodynamic_surfaces[0].area_fraction, 161.0 / 169.0)
						and plan.material.aerodynamic_surfaces[1].area_fraction == 0.0 and plan.material.body_drag_area == 26.0,
						label + ":parent retains exact wing and no detached tail area")
				else:
					check(plan.material.control_authority == 0.0 and plan.material.aerodynamic_surfaces[0].area_fraction == 0.0
						and plan.material.aerodynamic_surfaces[1].area_fraction == 1.0 and plan.material.body_drag_area == 9.0,
						label + ":child retains native tail provenance with passive forces")
	var final: Dictionary = specimen.material_snapshot(false)
	check(completed == 600, label + ":entire physical sequence completed")
	check(first_contact >= 0 and contact_turns > 30, label + ":actual repeated terrain impulse response")
	for shard: Dictionary in final.shards:
		if shard.has_body:
			check(Vector2(shard.vx, shard.vy).length() < 0.1 and absf(shard.angular_velocity) < 0.01,
				label + ":fragments settle following actual landing")
			check(shard.position_y > 170.0, label + ":gravity and terrain change completed pose")
	var digest: String = JSON.stringify(trace).sha256_text()
	measurements.append({"case": label, "completed_intervals": completed, "solver_segments": completed * segments,
		"native_ticks": completed, "trace_sha256": digest, "first_terrain_response_interval": first_contact,
		"terrain_response_intervals": contact_turns, "erased_cells": specimen.erased_cells,
		"remaining_wood": census(final), "checkpoints": rows,
		"sleep_scope": "external aero is continuously sampled; no sleeping-flight admission claimed"})
	check(specimen.retire().get("complete", false), label + ":material World and owner resources retire")
	return digest

func aerodynamic_control(enabled: bool) -> Dictionary:
	var specimen: RefCounted = Specimen.new()
	var admitted: Dictionary = specimen.initialize(self, 1, 4, 30.0, enabled, false)
	check(admitted.get("ok", false), "aerodynamic positive/negative control admission")
	for step: int in range(120):
		var result: Dictionary = specimen.turn({"drive": 0.0, "steer": 0.0, "brake": false})
		if not check(result.get("ok", false), "actual control interval"):
			measurements.append({"case": "aerodynamic_control", "enabled": enabled, "failed_step": step, "result": result})
			break
		actual_steps += 4
		native_ticks += 1
	var final: Dictionary = specimen.material_snapshot(false).shards[0]
	var value: Dictionary = {"case": "aerodynamic_control", "enabled": enabled,
		"x": final.position_x, "y": final.position_y, "vx": final.vx, "vy": final.vy,
		"mass": final.mass, "native_tick": specimen.native.get_tick_index()}
	measurements.append(value)
	check(specimen.retire().get("complete", false), "control resources retire")
	return value

func boundary_controls() -> void:
	var refused: RefCounted = Specimen.new()
	check(not refused.initialize(self, 1, 16).get("ok", false), "donor minimum duration refuses sixteen segments before admission")
	check(refused.resources().retained_worlds == 0, "unsupported timing allocates no World")
	var specimen: RefCounted = Specimen.new()
	check(specimen.initialize(self).get("ok", false), "boundary fixture admits")
	var owner: RefCounted = specimen.owner
	var sample: Dictionary = specimen.adapter.sample()
	check(sample.get("ok", false), "idle native property planning capture")
	var id: int = sample.snapshot.body_ids[0]
	var node: RigidBody2D = owner._material_bodies[id].node
	var mass: float = node.mass
	node.mass = mass + 1.0
	check(not owner.capture_for_commands().get("ok", false), "out-of-contract mass change refuses planning")
	node.mass = mass
	check(owner.capture_for_commands().get("ok", false), "restored native property permits fresh planning")
	var native_generation: int = owner._material_bodies[id].native.body_generation
	owner._material_bodies[id].native.body_generation = native_generation + 1
	check(not owner.capture_for_commands().get("ok", false), "wrong material body generation refuses capture")
	owner._material_bodies[id].native.body_generation = native_generation
	var session: int = owner._material_session
	owner._material_session += 1
	check(not owner.capture_for_commands().get("ok", false), "wrong native material session refuses capture")
	owner._material_session = session
	check(owner.begin_interval(4).get("accepted", false), "boundary interval begin")
	check(not specimen.adapter.sample().get("ok", false), "ready boundary refuses planning")
	check(owner.prepare_segment().get("accepted", false), "actual native prepare")
	sample = specimen.adapter.sample()
	check(sample.get("ok", false) and is_equal_approx(sample.segment_delta, 1.0 / 240.0), "prepared owner command duration")
	var body: Dictionary = sample.bodies[id]
	var model: Dictionary = specimen._controllers[id].advance({"position": body.pose.origin, "velocity": Vector2(28, 3),
		"angle": body.pose.get_rotation(), "angular_velocity": body.omega, "mass": body.mass,
		"inertia": body.inertia, "center_of_mass": body.com}, {},
		{"valid": true, "density": 1.0, "wind": Vector2.ZERO}, sample.segment_delta,
		specimen._material(owner.consumer_material_frame().shards[0]))
	check(Forces.flight(sample, id, model).get("ok", false), "large native-mass distributed wrench translates")
	model.total_torque += 1.0
	check(not Forces.flight(sample, id, model).get("ok", false), "incorrect torque remains refused without tolerance widening")
	model.total_torque -= 1.0
	var adapter_before_damage: RefCounted = specimen.adapter
	check(adapter_before_damage.prepare(sample.ticket, Forces.flight(sample, id, model).intents).get("ok", false),
		"actual prepared-segment distributed force plan retained")
	var before_damage: Dictionary = specimen.snapshot()
	check(not specimen.damage("erode_wing").get("ok", false) and specimen.snapshot() == before_damage,
		"prepared native phase refuses geometry edits without consuming a step")
	check(owner.cancel_interval().get("accepted", false), "unconsumed prepared interval cancellation")
	check(specimen.damage("erode_wing").get("ok", false), "native wing damage after cancellation")
	check(not adapter_before_damage.submit(sample.ticket).get("ok", false), "prepared force plan cannot cross changed native geometry")
	check(specimen.turn({}).get("ok", false), "cancellation followed by actual flight interval")
	actual_steps += 4
	native_ticks += 1
	var before_ignition: Dictionary = owner.material_snapshot(false).shards[0]
	var ignite_cell: int = -1
	for cell: int in range(before_ignition.roles.size()):
		if int(before_ignition.roles[cell]) == 1:
			ignite_cell = cell
			break
	sample = specimen.adapter.sample()
	check(sample.get("ok", false), "fresh native revision sample before material-state mutation")
	var material_plan: Dictionary = specimen.adapter.prepare(sample.ticket,
		[{"kind": "central_wrench", "body_id": id, "vector": Vector2(1, 0), "torque": 0.0}])
	check(material_plan.get("ok", false), "retain force plan before native material-state mutation")
	var ignition: Dictionary = owner.request_material_action(id, ignite_cell, "ignite")
	check(ignition.get("ok", false), "actual native Wood ignition changes owned material state")
	var after_ignition: Dictionary = owner.material_snapshot(false).shards[0]
	check(after_ignition.material_revision > before_ignition.material_revision, "native material revision advanced")
	check(after_ignition.geometry_revision == before_ignition.geometry_revision,
		"material-state-only mutation leaves mechanical geometry revision unchanged")
	check(not specimen.adapter.submit(sample.ticket).get("ok", false), "material-state revision refuses old force plan")
	var refreshed: Dictionary = specimen.adapter.sample()
	check(refreshed.get("ok", false) and refreshed.consumer_frontier != sample.consumer_frontier,
		"new sample captures authoritative changed material frontier")
	check(refreshed.snapshot.step == sample.snapshot.step, "refused stale material plan never advances mechanics")
	measurements.append({"case": "native_material_revision_boundary", "ignition": ignition,
		"material_revision_before": before_ignition.material_revision, "material_revision_after": after_ignition.material_revision,
		"geometry_revision_before": before_ignition.geometry_revision, "geometry_revision_after": after_ignition.geometry_revision})
	check(specimen.retire().get("complete", false), "boundary fixture retires")
	check(not owner.capture_for_commands().get("ok", false), "retired native owner refuses capture")

func run() -> void:
	boundary_controls()
	var first: String = complete_sequence(1, 4)
	var parallel: String = complete_sequence(4, 4)
	check(not first.is_empty() and first == parallel, "matched one/four native worker complete physical traces")
	complete_sequence(1, 8)
	var enabled: Dictionary = aerodynamic_control(true)
	var disabled: Dictionary = aerodynamic_control(false)
	check(float(disabled.y) > float(enabled.y) + 20.0 and float(disabled.vy) > float(enabled.vy) + 15.0,
		"actual aero alters descent against disabled-aero control")
	check((get_meta(&"_cybersand_physics_space_leases_v1", {}) as Dictionary).is_empty(), "all material flight leases released")
	print("MECHANICAL_MATERIAL_FLIGHT ", JSON.stringify({"ok": failures.is_empty(), "checks": checks,
		"failures": failures, "actual_steps": actual_steps, "native_ticks": native_ticks, "measurements": measurements,
		"scope": "same-World Wood damage, fragments, unchanged donor aero and actual terrain reaction; full PixelFlyers remains separate"}))
	quit(0 if failures.is_empty() else 1)
