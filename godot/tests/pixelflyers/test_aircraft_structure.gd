extends SceneTree

const Structure = preload("res://scripts/pixelflyers/aircraft_structure.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const Flight = preload("res://scripts/pixelflyers/flight_model.gd")
const Aircraft = preload("res://scripts/pixelflyers/catalogue.gd")
const FragmentContact = preload("res://tests/pixelflyers/fragment_contact_fixture.gd")
var assertions: int = 0
var failures: int = 0
var host: Node2D
var metrics: Dictionary = {}


func _initialize() -> void:
	run.call_deferred()


func expect(condition: bool, reason: String) -> void:
	assertions += 1
	if not condition:
		failures += 1
		push_error("PIXELFLYERS_STRUCTURE: " + reason)


func fixture() -> RefCounted:
	var result = Structure.new()
	var cells := PackedByteArray()
	cells.resize(48 * 20)
	for y: int in range(8, 12):
		for x: int in range(3, 45):
			cells[y * 48 + x] = 114 # Native AluminiumPanel.
	for y: int in range(5, 8):
		for x: int in range(15, 36):
			cells[y * 48 + x] = 87 # Native Plywood.
	var receipt: Dictionary = result.configure(Vector2i(48, 20), cells, [
		{"id": "main_wing", "kind": "aerodynamic", "rect": Rect2i(15, 5, 21, 3)},
		{"id": "propulsion", "kind": "propulsion", "rect": Rect2i(41, 8, 4, 4)}], 0.00001)
	expect(bool(receipt.get("accepted", false)), "native material owner configures")
	return result


func test_value_lifecycle() -> void:
	# IDs are bounded in UTF-8 bytes. Never truncate an invalid ID to a valid one.
	var limit := "\u00e9".repeat(32)
	for label: String in [limit, limit + "x"]:
		var owner = Structure.new()
		var configured: Dictionary = owner.configure(Vector2i(2, 2), PackedByteArray([7, 7, 7, 7]),
			[{"id": label, "kind": "structure", "rect": Rect2i(0, 0, 2, 2)}], 0.00001)
		expect(bool(configured.accepted) == (label == limit), "64-byte region ID accepted, 65 refused")
	var structure: RefCounted = fixture()
	var before: Dictionary = structure.snapshot()
	var copied_mechanical: Dictionary = structure.mechanical_state()
	var first_mechanical: Dictionary = copied_mechanical.duplicate(true)
	copied_mechanical.aerodynamic_surfaces[0].area_fraction = -1.0
	expect(structure.mechanical_state()==first_mechanical,"revision-bound mechanical cache never exposes mutable nested values")
	var receipt: Dictionary = structure.remove_rect(Rect2i(28, 5, 8, 3))
	var after: Dictionary = structure.snapshot()
	expect(receipt.accepted and receipt.changed_cells == 24, "actual material removal receipt")
	expect(after.occupied_cells == before.occupied_cells - 24, "native material occupancy changes")
	var current_mechanical: Dictionary = structure.mechanical_state()
	expect(current_mechanical.revision!=first_mechanical.revision and current_mechanical.occupied_cells==after.occupied_cells,
		"native revision change refreshes cached mechanical view")
	expect(first_mechanical.occupied_cells==before.occupied_cells,"detached mechanical view survives subsequent damage")
	expect(after.mass < before.mass and after.inertia != before.inertia, "mass and inertia follow material geometry")
	expect(Vector2(after.center_of_mass).x < Vector2(before.center_of_mass).x, "COM moves away from removed surface")
	expect(float(after.aerodynamic_surfaces[0].area_fraction) < 1.0, "lift region loses real occupied area")
	expect(after.pending_material_cells == 24 and absf(after.mass_balance_error) < 0.000001, "removed material remains explicitly owned")
	var caller_copy: Dictionary = structure.snapshot()
	caller_copy.cells.fill(0)
	caller_copy.aerodynamic_surfaces[0].area_fraction = 1.0
	expect(structure.snapshot().occupied_cells == after.occupied_cells, "caller cannot mutate native cells")
	expect(structure.mechanical_state().aerodynamic_surfaces[0].area_fraction < 1.0, "nested snapshot mutation is isolated")
	var rebuilds: int = structure.mechanical_state().geometry_rebuilds
	for _i: int in range(100):
		structure.mechanical_state()
	expect(structure.mechanical_state().geometry_rebuilds == rebuilds, "steady flight does not rebuild unchanged geometry")
	var encoded: String = JSON.stringify(structure.export_state())
	var decoded: Variant = JSON.parse_string(encoded)
	expect(decoded is Dictionary, "native state is actual JSON compatible")
	var reopened = Structure.new()
	expect(reopened.restore(decoded).accepted, "damaged state restores after JSON roundtrip")
	expect(reopened.snapshot().cells == after.cells, "reopen keeps exact changed material IDs")
	expect(is_equal_approx(reopened.snapshot().inertia, after.inertia), "reopen recomputes real inertia")
	expect(reopened.pending_parcels(64).size() == 24, "untransferred material survives save/reopen")
	var bad: Dictionary = decoded.duplicate(true)
	bad.released_cells = 24
	expect(not reopened.restore(bad).accepted, "inconsistent ownership ledger refuses transaction")
	expect(reopened.snapshot().cells == after.cells, "refused restore does not replace existing native owner")
	bad = decoded.duplicate(true)
	bad.cells[0] = true
	expect(not reopened.restore(bad).accepted, "Boolean material ID rejected")
	bad = decoded.duplicate(true)
	bad.mass_scale = "0.00001"
	expect(not reopened.restore(bad).accepted, "string numeric mass rejected")
	var pending: Array = reopened.pending_parcels(64)
	var acknowledged := PackedInt64Array([int(pending[0].serial)])
	expect(reopened.acknowledge_materials(acknowledged).accepted, "confirmed real transfer acknowledgement")
	expect(not reopened.acknowledge_materials(acknowledged).accepted, "duplicate transfer refused")
	expect(reopened.snapshot().pending_material_cells == 23 and reopened.snapshot().released_material_cells == 1, "single ownership preserved")
	metrics["geometry_before"] = {"mass": before.mass, "inertia": before.inertia, "cells": before.occupied_cells}
	metrics["geometry_after"] = {"mass": after.mass, "inertia": after.inertia, "cells": after.occupied_cells,
		"aerodynamic_area_fraction": after.aerodynamic_surfaces[0].area_fraction}


func make_body(snapshot: Dictionary, origin: Vector2) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.mass = snapshot.mass
	body.inertia = snapshot.inertia
	body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = snapshot.center_of_mass
	body.gravity_scale = 0.0
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.can_sleep = false
	body.position = origin
	body.collision_layer = 2
	body.collision_mask = 1
	for rect: Dictionary in snapshot.collision_rects:
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		var collider := CollisionShape2D.new()
		collider.shape = shape
		collider.position = rect.center
		body.add_child(collider)
	host.add_child(body)
	return body


func acceleration_witness(snapshot: Dictionary) -> float:
	var body: RigidBody2D = make_body(snapshot, Vector2(200, 200))
	var bridge = Bridge.new()
	var bodies: Array[RigidBody2D] = [body]
	expect(bridge.initialize(host.get_world_2d().space, bodies, PackedVector2Array([Vector2(snapshot.size)])) == OK,
		"native geometry uses actual manual Rapier space")
	bridge.step()
	PhysicsServer2D.body_apply_central_impulse(body.get_rid(), Vector2(10.0, 0.0))
	bridge.step()
	var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	expect(absf(velocity.x - 10.0 / float(snapshot.mass)) < 0.0001, "actual Rapier velocity agrees with material-derived mass")
	expect(is_equal_approx(float(PhysicsServer2D.body_get_param(body.get_rid(), PhysicsServer2D.BODY_PARAM_MASS)), snapshot.mass),
		"backend mass property matches native material")
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
	expect(direct.center_of_mass_local.distance_to(snapshot.center_of_mass) < 0.0001, "backend COM matches native material")
	bridge.shutdown()
	body.free()
	return velocity.x


func test_actual_physics() -> void:
	var structure: RefCounted = fixture()
	var before: Dictionary = structure.snapshot()
	var initial_speed: float = acceleration_witness(before)
	expect(structure.remove_rect(Rect2i(28, 5, 8, 3)).accepted, "physical witness removes wing material")
	var after: Dictionary = structure.snapshot()
	var damaged_speed: float = acceleration_witness(after)
	expect(damaged_speed > initial_speed, "same impulse produces greater acceleration after real material loss")
	metrics["rapier_impulse_before_speed"] = initial_speed
	metrics["rapier_impulse_after_speed"] = damaged_speed
	metrics["rapier_backend"] = str(ProjectSettings.get_setting("physics/2d/physics_engine"))
	var combined: Dictionary = Structure.combine_mass_properties(after, [{"mass": 2.0, "center": Vector2(12, 0), "inertia": 1.0}])
	expect(combined.valid and is_equal_approx(combined.mass, after.mass + 2.0), "cargo adds actual mass")
	expect(combined.center_of_mass.x > after.center_of_mass.x and combined.inertia > after.inertia, "cargo offsets alter COM and inertia")
	expect(not Structure.combine_mass_properties({"mass":1.0,"center_of_mass":Vector2(1e30,0),"inertia":1.0},[]).valid,
		"finite authored coordinates cannot overflow a squared mass moment into a valid state")
	expect(not Structure.combine_mass_properties(after,[{"mass":1.0,"center":Vector2(1e30,0)}]).valid,
		"cargo mass moment overflow refuses before physics publication")
	expect(not Structure.combine_mass_properties({"mass":1.0,"inertia":1e308},[{"mass":1.0,"inertia":1e308}]).valid,
		"individually finite inertias cannot overflow their accumulated property")



func test_native_support_topology() -> void:
	for model: String in Aircraft.ids():
		var state: Dictionary = Aircraft.initial_state(model)
		expect(not state.is_empty(), "catalogue with authored support configures: "+model)
		if state.is_empty(): continue
		var owner: RefCounted = Structure.new()
		expect(owner.restore(state.structure).accepted, "native catalogue support restores: "+model)
		var observed: Dictionary = owner.mechanical_state()
		expect(bool(observed.get("support_topology",false)) and state.structure.version==2,
			"fresh catalogue uses one authoritative version-two topology: "+model)
		expect(is_equal_approx(float(observed.get("control_authority",-1)),1.0),"intact control authority retained: "+model)
		expect(is_equal_approx(float(observed.propulsion_fraction),1.0),"intact propulsion retained: "+model)
		for surface: Dictionary in observed.aerodynamic_surfaces:
			expect(is_equal_approx(float(surface.supported_fraction),1.0) and is_equal_approx(float(surface.attached_fraction),1.0),
				"intact supported and attached area retained: "+model+"/"+str(surface.id))
	var state: Dictionary = Aircraft.initial_state("pxf_kestrel")
	if state.is_empty(): return
	var material: RefCounted = Structure.new()
	expect(material.restore(state.structure).accepted,"Kestrel topology fixture restores")
	var before: Dictionary = material.snapshot()
	expect(material.remove_rect(Rect2i(12,13,1,1)).accepted,"actual one-cell linkage edit")
	var after: Dictionary = material.mechanical_state()
	var tail: Dictionary = after.aerodynamic_surfaces[1]
	expect(tail.id=="tail" and is_equal_approx(float(tail.area_fraction),1.0) and bool(tail.root_connected),
		"fully occupied supported tail survives linkage cut")
	expect(not bool(tail.linkage_connected) and is_zero_approx(float(after.control_authority)) and after.component_count==1,
		"materially connected aircraft loses actual control-chain continuity")
	expect(after.mass<before.mass and not is_equal_approx(float(after.inertia),float(before.inertia)),
		"single native cell removal updates mass and inertia")
	var saved: Variant = JSON.parse_string(JSON.stringify(material.export_state()))
	var reopened: RefCounted = Structure.new()
	expect(reopened.restore(saved).accepted and is_zero_approx(float(reopened.mechanical_state().control_authority)),
		"JSON reconstruction rederives lost control authority")
	var invalid: Dictionary = saved.duplicate(true)
	invalid.support.bindings[5*48+2] = 5*48+4
	invalid.support.bindings[5*48+4] = 5*48+2
	expect(not reopened.restore(invalid).accepted,"cyclic authored support refuses before replacement")
	expect(reopened.snapshot().cells==material.snapshot().cells,"refused support restore retains native cells")
	var legacy: Dictionary = state.structure.duplicate(true)
	legacy.version = 1
	legacy.erase("support")
	for region: Dictionary in legacy.regions:
		region.erase("root")
		region.erase("linkage")
	expect(reopened.restore(legacy).accepted and not reopened.mechanical_state().support_topology,
		"version-one material snapshots retain historical occupancy semantics")
	expect(material.restore(state.structure).accepted and material.remove_rect(Rect2i(8,12,1,1)).accepted,
		"actual one-cell tail spar edit")
	tail = material.mechanical_state().aerodynamic_surfaces[1]
	expect(tail.area_fraction==1.0 and tail.attached_fraction==1.0 and is_equal_approx(float(tail.supported_fraction),11.0/40.0) and not bool(tail.root_connected),
		"severed tail spar leaves only the eleven separately connected linkage cells supported")
	expect(material.restore(state.structure).accepted and material.remove_rect(Rect2i(36,11,1,4)).accepted,
		"sever actual propulsion attachment")
	expect(is_zero_approx(float(material.mechanical_state().propulsion_fraction)),
		"unadmitted disconnected engine cannot continue propelling parent")
	var fragments: Array = material.extract_fragments(1,4)
	expect(fragments.size()==1,"coherent detached engine admitted to one native owner")
	if fragments.size()==1:
		expect(fragments[0].export_state().version==2 and fragments[0].export_state().support.anchors.is_empty(),
			"child does not regenerate missing parent support anchors")
		expect(is_zero_approx(float(fragments[0].mechanical_state().propulsion_fraction)),
			"detached engine remains unavailable after ownership transfer")
		expect(absf(float(fragments[0].snapshot().mass_balance_error))<0.000001 and
			absf(float(material.snapshot().mass_balance_error))<0.000001,"native fragment and parent ledgers remain balanced")
	metrics["native_support_topology"] = {"catalogue_count":Aircraft.ids().size(),"linkage_cut_cells":1,"spar_cut_cells":1,"spar_cut_supported_cells":tail.supported_cells,"spar_cut_authored_cells":tail.authored_cells}

func test_reserved_breakup_and_damage() -> void:
	var state: Dictionary = Aircraft.initial_state("pxf_kestrel")
	if state.is_empty(): return
	var material: RefCounted = Structure.new()
	expect(material.restore(state.structure).accepted and material.remove_rect(Rect2i(36,11,1,4)).accepted,
		"reserve native engine fragment after actual seam cut")
	var before: Dictionary = material.export_state()
	var source: Dictionary = material.snapshot()
	var plan: Dictionary = material.prepare_fragments(37,1,4)
	expect(bool(plan.get("accepted",false)) and plan.fragment_states.size()==1,"native reserves one copied fragment state")
	expect(material.export_state()==before,"preparation leaves actual parent matter and ledger untouched")
	expect(plan.revision==source.revision and plan.signature==source.signature and plan.generation==37,
		"plan binds host generation, native revision and exact source signature")
	var staged_parent: RefCounted = Structure.new()
	var staged_child: RefCounted = Structure.new()
	expect(staged_parent.restore(plan.parent_state).accepted and staged_child.restore(plan.fragment_states[0]).accepted,
		"physical owner can validate exact planned parent and child geometry before adoption")
	expect(Aircraft.mechanical_admission_error(staged_child.snapshot(),{
		"valid":true,"mass":staged_child.snapshot().mass,"center_of_mass":staged_child.snapshot().center_of_mass,
		"inertia":staged_child.snapshot().inertia}).is_empty(),"planned fragment satisfies actual mass/collider admission")
	expect(not material.adopt_fragments(plan,38).accepted and material.export_state()==before,
		"replacement host generation cannot adopt old material reservation")
	var modified: Dictionary = plan.duplicate(true)
	modified.fragment_states[0].mass_scale *= 2.0
	expect(not material.adopt_fragments(modified,37).accepted and material.export_state()==before,
		"modified physically inspected child bytes refuse atomically")
	modified = plan.duplicate(true)
	modified.parent_state.cells[12*48+24] = 0
	expect(not material.adopt_fragments(modified,37).accepted and material.export_state()==before,
		"modified retained parent candidate refuses atomically")
	var accepted: Dictionary = material.adopt_fragments(plan,37)
	expect(accepted.accepted and accepted.fragments.size()==1,"matching reserved breakup adopts one child owner")
	if not bool(accepted.get("accepted",false)) or accepted.fragments.size()!=1: return
	var child: RefCounted = accepted.fragments[0]
	expect(material.export_state()==plan.parent_state and child.export_state()==plan.fragment_states[0],
		"adopted material matches prevalidated candidates exactly")
	expect(not material.adopt_fragments(plan,37).accepted,"committed reservation cannot replay")
	var child_before: Dictionary = child.snapshot()
	var impact: Dictionary = child.damage_disc(Vector2(40.5,12.5),1.5,2,child_before.revision,child_before.signature)
	expect(impact.accepted and impact.changed_cells==2,"child accepts bounded actual second-impact damage")
	expect(child.snapshot().occupied_cells==child_before.occupied_cells-2 and child.pending_parcels(64).size()==2,
		"second-impact material remains in the child's explicit native outbox")
	expect(not child.damage_disc(Vector2(40.5,12.5),1.5,2,child_before.revision,child_before.signature).accepted,
		"stale contact cannot reapply after structural revision changes")
	expect(absf(float(child.snapshot().mass_balance_error))<0.000001,"second-impact child ledger remains balanced")
	metrics["reserved_breakup"] = {"generation":37,"children":1,"second_impact_cells":2,"source_signature":source.signature}


func test_fragment_momentum() -> void:
	var structure: RefCounted = fixture()
	expect(structure.remove_rect(Rect2i(10, 0, 1, 20)).accepted, "cut structural connection")
	var before: Dictionary = structure.snapshot()
	expect(before.component_count == 2, "native connectivity observes detached tail")
	var held: Array = structure.extract_fragments(0)
	expect(held.is_empty() and structure.snapshot().component_count == 2, "no fragment capacity preserves source cells")
	var fragments: Array = structure.extract_fragments(1)
	expect(fragments.size() == 1, "one bounded independent native fragment owner")
	if fragments.is_empty():
		return
	var after: Dictionary = structure.snapshot()
	var fragment: Dictionary = fragments[0].snapshot()
	expect(after.component_count == 1 and after.occupied_cells + fragment.occupied_cells == before.occupied_cells,
		"extraction has exactly one material owner per original cell")
	var velocity := Vector2(31, -12)
	var omega: float = 1.2
	var angle: float = 0.4
	var parent_velocity: Vector2 = Structure.velocity_after_com_shift(velocity, omega, angle, before.center_of_mass, after.center_of_mass)
	var fragment_velocity: Vector2 = Structure.velocity_after_com_shift(velocity, omega, angle, before.center_of_mass, fragment.center_of_mass)
	var momentum: Vector2 = parent_velocity * float(after.mass) + fragment_velocity * float(fragment.mass)
	expect(momentum.distance_to(velocity * float(before.mass)) < 0.0001, "fragment COM velocities preserve total linear momentum")
	var relative_parent: Vector2 = (Vector2(after.center_of_mass) - Vector2(before.center_of_mass)).rotated(angle)
	var relative_fragment: Vector2 = (Vector2(fragment.center_of_mass) - Vector2(before.center_of_mass)).rotated(angle)
	var angular_momentum: float = (float(after.inertia) + float(fragment.inertia)) * omega \
		+ relative_parent.cross(parent_velocity * float(after.mass)) + relative_fragment.cross(fragment_velocity * float(fragment.mass))
	expect(absf(angular_momentum - float(before.inertia) * omega) < 0.0001, "fragment motion preserves total planar angular momentum")
	expect(absf(float(after.mass_balance_error)) < 0.000001 and absf(float(fragment.mass_balance_error)) < 0.000001,
		"both native ledgers balance after ownership transfer")
	metrics["fragment_count"] = fragments.size()
	metrics["fragment_cells"] = fragment.occupied_cells


func test_material_flight_consequence() -> void:
	var structure: RefCounted = fixture()
	var flight = Flight.new()
	var profile: Dictionary = Flight.default_profile("surfaces")
	profile.max_thrust = 0.0
	profile.surfaces.resize(1) # One physical wing isolates its area oracle.
	expect(flight.configure(profile), "material-aware flight model configures")
	var before: Dictionary = structure.mechanical_state()
	var motion: Dictionary = {"position": Vector2(400, 300), "velocity": Vector2(100, 0),
		"angle": -0.1, "angular_velocity": 0.0, "mass": before.mass,
		"inertia": before.inertia, "center_of_mass": before.center_of_mass}
	var air: Dictionary = {"valid": true, "density": 1.0, "wind": Vector2.ZERO}
	var intact: Dictionary = flight.advance(motion, {"glide": true}, air, 1.0 / 60.0, before)
	expect(intact.valid and Vector2(intact.lift).y < 0.0, "actual material geometry supplies useful unpowered lift")
	expect(structure.remove_rect(Rect2i(28, 5, 8, 3)).accepted, "controlled actual geometry change")
	var after: Dictionary = structure.mechanical_state()
	motion.mass = after.mass
	motion.inertia = after.inertia
	motion.center_of_mass = after.center_of_mass
	var damaged: Dictionary = flight.advance(motion, {"glide": true}, air, 1.0 / 60.0, after)
	var fraction: float = float(after.aerodynamic_surfaces[0].area_fraction)
	expect(damaged.valid and Vector2(damaged.lift).length() < Vector2(intact.lift).length(),
		"real material removal changes actual runtime lift")
	expect(Vector2(damaged.surfaces[0].lift).distance_to(Vector2(intact.surfaces[0].lift) * fraction) < 0.001,
		"native occupied-area change gives independent proportional lift oracle")
	expect(absf(float(damaged.aerodynamic_torque) - float(intact.aerodynamic_torque)) > 0.1,
		"changed native centroid and COM change aerodynamic torque")
	metrics["material_flight"] = {"lift_before": intact.lift, "lift_after": damaged.lift,
		"torque_before": intact.aerodynamic_torque, "torque_after": damaged.aerodynamic_torque,
		"remaining_area_fraction": fraction}


func test_native_contact_sampling() -> void:
	var structure = Structure.new()
	var cells := PackedByteArray()
	cells.resize(49)
	for y: int in range(1,6):
		for x: int in range(1,6):
			if x in [1,5] or y in [1,5]: cells[y*7+x] = 107 # Existing GypsumBoard.
	expect(structure.configure(Vector2i(7,7),cells,[{"id":"cargo","kind":"compartment","rect":[2,2,3,3]}]).accepted,
		"native exterior-probe ring configures")
	var before: Dictionary = structure.export_state()
	var probes: Array = structure.contact_candidates(8,0)
	expect(probes.size()==8,"native contact view has the explicit eight-probe bound")
	if probes.size()!=8: return
	expect(structure.contact_candidates(9,0).is_empty() and structure.contact_candidates(8,-1).is_empty(),
		"invalid probe capacity/cursor refused")
	expect(structure.mechanical_state().contact_probe_count==20,"sealed internal faces excluded from cached probes")
	var seen := {}
	for cursor: int in [0,8,16]:
		for probe: Dictionary in structure.contact_candidates(8,cursor):
			seen[str(probe.cell)+str(probe.local_point)] = true
			expect(int(probe.target)==107 and int(probe.revision)==structure.revision(),
				"probe binds actual native material and current revision")
	expect(seen.size()==20,"acknowledged cyclic cursor reaches every native exterior face")
	var chosen: Dictionary = probes[0]
	var preview: Dictionary = structure.preview_contact(chosen.cell,6,0) # Native Fire ID.
	expect(preview.accepted and preview.changed_cells==1,"actual native read-only reaction preview")
	expect(structure.export_state()==before,"preview and copied probes never change native material state")
	probes[0].target = 1
	expect(structure.contact_candidates(1,0)[0].target==107,"caller cannot forge cached native probe targets")
	var rebuilds: int = structure.mechanical_state().geometry_rebuilds
	for cursor: int in range(100): structure.contact_candidates(8,cursor)
	expect(structure.mechanical_state().geometry_rebuilds==rebuilds,"contact sampling never rebuilds unchanged geometry")
	expect(structure.react_contact(chosen.cell,6,0).accepted,"previewed native reaction commits through same owner")
	expect(structure.snapshot().occupied_cells==15 and structure.snapshot().pending_material_cells==1,
		"reaction changes actual structural material and owns its product")
	metrics["native_contact_probes"] = {"initial_faces":20,"cyclic_faces_observed":seen.size(),
		"geometry_rebuilds_during_reads":0,"pending_products":1}


func run() -> void:
	if not ClassDB.class_exists("CyberAircraftStructure"):
		push_error("PIXELFLYERS_STRUCTURE requires a source-matched native build containing CyberAircraftStructure")
		quit(1)
		return
	host = Node2D.new()
	root.add_child(host)
	test_value_lifecycle()
	test_native_support_topology()
	test_reserved_breakup_and_damage()
	metrics["fragment_actual_contacts"] = FragmentContact.new().run(host,expect)
	test_actual_physics()
	test_fragment_momentum()
	test_material_flight_consequence()
	test_native_contact_sampling()
	host.free()
	print(JSON.stringify({"suite": "pixelflyers_structure_runtime", "passed": failures == 0,
		"assertions": assertions, "failures": failures, "metrics": metrics}))
	quit(0 if failures == 0 else 1)
