extends SceneTree

# Direct owner-boundary regression for the ordinary prepared Workbench.
# A separate final check exercises reuse after a diagnostic terrain owner.
const Contract = preload("res://scripts/microscenario_contract.gd")
const DAM = "res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json"
const SOURCE := Vector2i(91, 99)
const DROP := Vector2i(95, 99)
var world: Variant
var bridge: Variant
var checked: Dictionary
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("WB_TRACKED_TERRAIN " + label)


func sample(epoch: int, serial: int) -> Dictionary:
	var packet := {"session":epoch, "epoch":epoch, "states":PackedFloat64Array(),
		"geometry":PackedFloat64Array(), "bodies":[]}
	for i: int in 3:
		var x := 32 + 16 * i
		packet.states.append_array(PackedFloat64Array([i+1,x,40,0,8,8,0,0,0,1,serial,20,x,40,0.4,1.0/60.0,epoch]))
		packet.geometry.append_array(PackedFloat64Array([0,0,8,8]))
		var member := {"id":i+1, "instance_id":100+i, "generation":epoch, "first_proxy":i+1,
			"count":1, "budget":20.0, "gravity":156.0, "external_drive":false}
		if i == 0: member["tracked_bucket"] = true
		if i == 1: member["tracked_foot"] = true
		packet.bodies.append(member)
	return packet


func prepare(epoch: int, retain := false) -> int:
	var physical := PackedFloat32Array()
	for i: int in 3:
		physical.append_array(PackedFloat32Array([i+1,32+16*i,40,0,8,8,0,0,0,1,1]))
	var settings := {"workbench_extent":Vector2i(256,256), "workbench_response":"LA-SELECTIVE",
		"workbench_sample":sample(epoch, 1), "workbench_retain_cells":retain,
		"region":PackedInt32Array([0,0,256,256]), "intent":"exploratory",
		"definition_hash":checked.hash, "initial_bodies":physical, "workbench_worker_threads":1}
	# A hard strip, a single accessible Sand cell and one deliberately masked
	# hard cell. A masked obstacle must not become a second road surface.
	var cells := PackedInt32Array() if retain else PackedInt32Array([80,100,32,2,1,91,99,1,1,2,32,40,1,1,1])
	return bridge.prepare_liquid_world(world,cells,checked.transport.packed,
		PackedInt32Array(checked.definition.water_semantics),PackedInt32Array(),
		bridge.default_liquid_policy(),settings)


static func command(id: int, kind: String, origin: Vector2i) -> Dictionary:
	return {"kind":kind, "request_id":id, "bucket_id":1, "origin":origin, "radius":0, "max_cells":1}


static func foreign_attempt(target: Object) -> bool:
	# Serialized foreign caller, with the actual owner waiting. No data race.
	return not target.prepare_workbench_tracked_terrain() \
		and target.workbench_track_surface_crop(Vector2i(80,100),Vector2i.ONE).is_empty() \
		and not target.mechanical_terrain_command(command(1,"collect",SOURCE)).accepted \
		and not target.mechanical_cargo_state().ok


func submit(value: Dictionary) -> bool:
	return world.prepare_workbench_coupling(value.states,value.geometry,value.bodies,value.session,value.epoch,false)


func diagnostic_handoff() -> void:
	# Exercise the diagnostic producer on this same adapter. It can still
	# collect on its own live World while an ordinary replacement is pending.
	var reset: bool = world.diagnostic_reset({"extent":Vector2i(256,256),
		"mechanical_world":true, "workbench":true, "workers":1})
	check(reset and world.diagnostic_fill_rect(SOURCE,Vector2i.ONE,2), "diagnostic carrier source")
	if not reset: return
	var token := prepare(5)
	check(token > 0, "ordinary preparation on empty diagnostic carrier")
	if token <= 0: return
	var loaded: Dictionary = world.mechanical_terrain_command(command(1,"collect",SOURCE))
	var inventory: Dictionary = world.mechanical_cargo_state()
	check(loaded.accepted and loaded.remaining == 1 and not bridge.commit_liquid_world(world,token)
		and world.mechanical_cargo_state() == inventory, "late diagnostic collection blocks prepared commit")
	bridge.discard_liquid_world(world,token)
	check(prepare(6) == 0 and world.mechanical_cargo_state() == inventory,
		"loaded diagnostic carrier blocks ordinary preparation")
	var release: Dictionary = world.mechanical_terrain_command(command(2,"release",DROP))
	check(release.accepted and release.released == 1, "diagnostic owner still deposits")
	token = prepare(7)
	check(token > 0 and bridge.commit_liquid_world(world,token), "ordinary successor after diagnostic deposit")
	check(not world.mechanical_cargo_state().ok and not world.diagnostic_fill_rect(DROP,Vector2i.ONE,2)
		and not world.mechanical_terrain_command(command(3,"collect",SOURCE)).accepted,
		"no diagnostic capabilities inherited by ordinary Workbench")
	check(world.prepare_workbench_tracked_terrain() and world.mechanical_cargo_state().last_request_id == 0
		and world.mechanical_cargo_state().parcels.is_empty(), "fresh ordinary terrain after diagnostic owner")


func run() -> void:
	checked = Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	check(not world.prepare_workbench_tracked_terrain(), "bare World must refuse")
	var token := prepare(1)
	if token <= 0 or not bridge.commit_liquid_world(world,token):
		check(false,"ordinary construction: " + str(bridge.get_last_error()))
		quit(1)
		return
	var revision: int = world.get_revision()
	check(not world.mechanical_cargo_state().ok and not world.mechanical_terrain_command(
		command(1,"collect",SOURCE)).accepted, "ordinary Workbench has no implicit tool authority")
	check(world.prepare_workbench_tracked_terrain() and world.prepare_workbench_tracked_terrain(),
		"explicit allocation and idempotent acquisition")
	check(world.get_revision() == revision and world.tick_index == 0, "no reset, edit or tick")
	var foreign := Thread.new()
	var started := foreign.start(foreign_attempt.bind(world))
	check(started == OK and foreign.wait_to_finish(), "foreign owner cannot acquire or use terrain")
	var crop: PackedByteArray = world.workbench_track_surface_crop(Vector2i(79,99),Vector2i(3,2))
	check(crop == PackedByteArray([0,0,0,0,1,1]), "row-major support image")
	check(world.workbench_track_surface_crop(Vector2i(32,40),Vector2i.ONE) == PackedByteArray([0]),
		"body-covered terrain excluded")
	check(world.workbench_track_surface_crop(Vector2i.ZERO,Vector2i(161,1)).is_empty() and
		world.workbench_track_surface_crop(Vector2i(255,255),Vector2i(2,2)).is_empty(), "crop limits")
	var floor_hit: Dictionary = world.mechanical_terrain_probe(Vector2(82,96),Vector2(82,104))
	check(floor_hit.hit and floor_hit.material_id == 1, "existing mechanical probe reads same cells")
	token = prepare(2)
	check(token > 0 and not world.prepare_workbench_tracked_terrain() and not world.mechanical_terrain_command(
		command(1,"collect",SOURCE)).accepted, "pending replacement fences tool mutation")
	if token > 0: bridge.discard_liquid_world(world,token)
	var loaded: Dictionary = world.mechanical_terrain_command(command(1,"collect",SOURCE))
	check(loaded.accepted and loaded.collected == 1 and loaded.remaining == 1 and
		is_equal_approx(loaded.carried_mass,0.025) and world.material_at(SOURCE.x,SOURCE.y) == 0,
		"one parcel enters carrier custody")
	var held: Dictionary = world.mechanical_cargo_state()
	check(held.ok and held.parcels.size() == 5 and held.parcels[0] == 1 and held.parcels[1] == 2,
		"material tuple retained")
	check(world.prepare_workbench_tracked_terrain() and not world.mechanical_restore_cargo(held) and
		not world.mechanical_refresh_coupling() and not world.mechanical_terrain_command(
			command(1,"collect",SOURCE)).accepted, "reacquisition retains request sequence and cargo")
	check(prepare(3,true) == 0 and prepare(3) == 0 and not world.reset_demo_world(false) and
		not world.diagnostic_reset({}) and not bridge.capture_material_baseline(world).ok and
		world.mechanical_cargo_state() == held, "replacement and flatten cannot strand cargo")
	var packet := sample(1,2)
	packet.states[9] = 1.025
	packet.states[11] = 20.5
	packet.states[17+14] = 0.85
	check(submit(packet), "declared bucket mass and support friction can change")
	var bad := sample(1,3)
	bad.states[34+9] = 1.025
	check(not submit(bad), "ordinary peer mass stays fixed")
	bad.bodies[2]["tracked_bucket"] = true
	check(not submit(bad), "a later sample cannot claim a bucket")
	var blocked: Dictionary = world.mechanical_terrain_command(command(2,"release",Vector2i(82,100)))
	check(blocked.accepted and blocked.released == 0 and blocked.remaining == 1 and
		world.mechanical_cargo_state().parcels == held.parcels, "blocked release preserves the complete parcel")
	var release: Dictionary = world.mechanical_terrain_command(command(3,"release",DROP))
	check(release.accepted and release.released == 1 and release.remaining == 0 and
		world.material_at(DROP.x,DROP.y) == 2 and submit(sample(1,3)), "emptying restores the cell and dry mass")
	token = prepare(4,true)
	check(token > 0 and bridge.commit_liquid_world(world,token) and world.material_at(DROP.x,DROP.y) == 2,
		"retained edit succeeds after deposit")
	check(not world.mechanical_cargo_state().ok and world.prepare_workbench_tracked_terrain() and
		world.mechanical_cargo_state().parcels.is_empty() and world.mechanical_cargo_state().last_request_id == 0,
		"successor starts without predecessor terrain authority or serial")
	diagnostic_handoff()
	print("WORKBENCH_TRACKED_TERRAIN ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(int(not failures.is_empty()))
