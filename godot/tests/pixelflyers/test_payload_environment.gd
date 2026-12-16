extends SceneTree

# Real native transfer/fire witnesses and the production worker consume path.
# Recipe checks are separately identified and do not claim large-world rendering.
const Payload = preload("res://scripts/pixelflyers/payload.gd")
const Owner = preload("res://scripts/pixelflyers/payload_owner.gd")
const Environments = preload("res://scripts/pixelflyers/environments.gd")
const Atmosphere = preload("res://scripts/pixelflyers/atmosphere.gd")
const Coupling = preload("res://scripts/rigid_body_coupling.gd")
const Worker = preload("res://scripts/simulation_worker.gd")
var checks := 0
var failures := 0
var records: Array = []

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("PIXELFLYERS_PAYLOAD: "+label)

func native_world(wave: bool = false) -> Object:
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(world!=null,"real native extension required")
	if world==null: return null
	check(world.diagnostic_reset({"extent":Vector2i(128,128),"workers":1,"wave_flow":wave}),"native compact world reset")
	world.set_simulation_window_enabled(false)
	return world

func inventory(count: int = 16, material: int = 3) -> RefCounted:
	var payload := Payload.new()
	check(payload.configure({"version":1,"material":material,"capacity":64,"stock":count,
		"mass_per_cell":0.025,"local_offset":[3,4]}).is_empty(),"valid material inventory")
	return payload

func material_count(world: Object, material: int) -> int:
	var count := 0
	for y: int in range(128):
		for x: int in range(128):
			if int(world.stored_material_at(x,y))==material: count+=1
	return count

func transfers() -> void:
	for wave: bool in [false,true]:
		var world := native_world(wave)
		if world==null: return
		var payload := inventory()
		world.emit_disc(21,20,0,58)
		var before_mass: float = payload.mass_properties().mass
		var result: Dictionary = payload.release_cells(world,Vector2i(128,128),
			[Vector2i(20,20),Vector2i(21,20),Vector2i(22,20),Vector2i(22,20),Vector2i(-1,20)])
		check(result.accepted==2 and payload.stock==14,"only two unoccupied unique cells transfer")
		check(material_count(world,3)==2,"transfers create actual native Water")
		check(is_equal_approx(before_mass-float(payload.mass_properties().mass),0.05),"released material leaves physical mass contract")
		check(payload.telemetry().ledger_closed,"payload supply + collection - release equals stock")
		result = payload.collect_cells(world,Vector2i(128,128),[Vector2i(20,20),Vector2i(22,20)])
		check(result.accepted==2 and payload.stock==16 and material_count(world,3)==0,"native collection reverses ownership exactly")
		var mask := PackedFloat32Array()
		Coupling.append_input(mask,1,Vector2(40,40),0.0,Vector2(8,8),Vector2.ZERO,0.0,1.0,1)
		world.prepare_rigid_body_coupling(mask,false)
		result = payload.release_cells(world,Vector2i(128,128),[Vector2i(40,40)])
		check(result.accepted==0 and payload.stock==16 and world.stored_material_at(40,40)==0,"native body occupancy refuses without loss")
		world.prepare_rigid_body_coupling(PackedFloat32Array(),false)
		world.water_experiment_fill_rect(Vector2i(50,50),Vector2i.ONE,127,0)
		var unit := int(world.get_water_experiment_policy().maximum)
		var partial := int(world.inspect_pressure_cell(Vector2i(50,50)).state_a)
		result = payload.collect_cells(world,Vector2i(128,128),[Vector2i(50,50)])
		check(partial<unit and result.accepted==0 and result.refusal=="partial_or_overfilled_water",
			"partial Water is left intact, never rounded to a full stored cell")
		check(int(world.inspect_pressure_cell(Vector2i(50,50)).state_a)==partial,"refused Water quantity unchanged")
		var snapshot: Dictionary = payload.snapshot()
		var restored := Payload.new()
		check(restored.restore(JSON.parse_string(JSON.stringify(snapshot))).is_empty(),"JSON roundtrip restores full material ledger")
		check(restored.stock==payload.stock and restored.released==payload.released and restored.collected==payload.collected,"persistent counters retained")
		var invalid := snapshot.duplicate(true)
		invalid.stock += 1
		check(not restored.restore(invalid).is_empty() and restored.snapshot()==snapshot,"corrupt ledger refuses atomically")
		var earlier: Dictionary = payload.snapshot()
		check(not payload.configure({"capacity":1,"stock":2}).is_empty() and payload.snapshot()==earlier,"invalid reconfiguration preserves inventory")
		var target := native_world(wave)
		result = payload.release_cells(target,Vector2i(128,128),[Vector2i(20,20)])
		check(result.refusal=="world_replaced" and payload.stock==16,"old inventory cannot silently switch world")
		payload.rebind_world()
		result = payload.release_cells(target,Vector2i(128,128),[Vector2i(20,20)])
		check(result.accepted==1 and payload.stock==15,"deliberate retained-state rebind does not refill")
		records.append({"kind":"native_transfer","wave":wave,"water_unit":unit,"partial_quantity":partial,
			"telemetry":payload.telemetry()})

func fire_suppression() -> void:
	var world := native_world()
	var control := native_world()
	if world==null or control==null: return
	for target: Object in [world,control]:
		check(target.diagnostic_fill_rect(Vector2i(49,49),Vector2i(4,3),58),"native enclosed contact fixture")
		target.emit_disc(50,50,0,6)
		target.emit_disc(51,50,0,0)
	var payload := inventory(1)
	var transfer: Dictionary = payload.release_cells(world,Vector2i(128,128),[Vector2i(51,50)])
	check(transfer.accepted==1 and payload.stock==0,"suppression water came from finite aircraft inventory")
	var steps := 0
	for tick: int in range(8):
		check(world.simulation_tick() and control.simulation_tick(),"native cellular chemistry advances")
		steps += 1
		if int(world.material_at(51,50))==22: break
	check(world.material_at(50,50)==4 and world.material_at(51,50)==22,"native Fire + delivered Water produces Smoke + Steam")
	check(control.material_at(50,50)==6,"undelivered control retains Fire over same semantic steps")
	records.append({"kind":"native_fire_suppression","steps":steps,"treated":[world.material_at(50,50),world.material_at(51,50)],
		"control_fire":control.material_at(50,50),"released":payload.released,"ledger_closed":payload.telemetry().ledger_closed})

func sample(serial: int, session: int = 1, payload_state: Dictionary = {}) -> Dictionary:
	var states := PackedFloat64Array([1,40,40,0,8,8,0,0,0,1,serial,10,40,40,0.4,1.0/60.0,session])
	var config := {"version":1,"material":2,"capacity":64,"stock":16,"mass_per_cell":0.025,"local_offset":[3,4]} \
		if payload_state.is_empty() else payload_state
	return {"session":session,"epoch":1,"states":states,"geometry":PackedFloat64Array([0,0,8,8]),
		"bodies":[{"instance_id":1,"actor_instance_id":1,"actor_slot":0,"generation":1}],
		"pixelflyers":[{"instance_id":1,"generation":1,"payload":config,"operation":"release","outlet":Vector2(50,50),"count":4}]}

func worker_ownership() -> void:
	var worker := Worker.new()
	check(worker._world.get_class()=="CyberNativeCellWorld","production worker owns actual native World")
	check(worker._world.diagnostic_reset({"extent":Vector2i(128,128),"workers":1}),"worker compact native fixture")
	worker._workbench_extent = Vector2i(128,128)
	worker._paused = false
	worker._workbench_sample = sample(1)
	worker._consume_workbench_emissions(false,worker._workbench_sample)
	var first: Dictionary = worker._pixelflyers_payloads.receipt()
	check(first.actors.size()==1 and first.actors[0].telemetry.stock==12,"production consume debits worker inventory")
	worker._consume_workbench_emissions(false,worker._workbench_sample)
	var duplicate: Dictionary = worker._pixelflyers_payloads.receipt()
	check(duplicate.actors[0].telemetry.stock==12 and duplicate.outcomes[0].refusal=="duplicate_or_stale_sample","same native pose sample cannot emit twice")
	worker._workbench_sample = sample(2)
	worker.cancel_workbench_emission()
	worker._consume_workbench_emissions(false,worker._workbench_sample)
	check(worker._pixelflyers_payloads.receipt().actors[0].telemetry.stock==12,"focus/pause emission cancellation fences material writes")
	worker._pixelflyers_payload_cancelled = false
	worker._workbench_sample = sample(3)
	worker._workbench_sample.pixelflyers[0].outlet = Vector2(70,70)
	worker.set_physical_actor_epoch(1)
	check(worker.cancel_physical_actor_effects(1,0),"actor-specific cancellation admitted")
	worker._consume_workbench_emissions(false,worker._workbench_sample)
	check(worker._pixelflyers_payloads.receipt().actors[0].telemetry.stock==12 and worker._world.material_at(70,70)==0,
		"actor lease cancellation fences previously sampled payload operations")
	worker._pixelflyers_cancelled_instances.clear()
	worker._pixelflyers_payload_cancelled = false
	worker._workbench_sample = sample(4)
	worker._workbench_sample.pixelflyers[0].outlet = Vector2(72,72)
	worker.stop_worker()
	worker._consume_workbench_emissions(false,worker._workbench_sample)
	check(worker._pixelflyers_payloads.receipt().actors[0].telemetry.stock==12 and worker._world.material_at(72,72)==0,
		"stopped owner fences retained held payload without resetting compartment stock")
	var snapshot: Dictionary = first.actors[0].state
	worker._pixelflyers_payloads.reset()
	worker._pixelflyers_cancelled_instances.clear()
	worker._pixelflyers_payload_cancelled = false
	worker._workbench_sample = sample(1,2,snapshot)
	worker._workbench_sample.pixelflyers[0].outlet = Vector2(60,60)
	worker._consume_workbench_emissions(false,worker._workbench_sample)
	var retained: Dictionary = worker._pixelflyers_payloads.receipt()
	check(retained.actors[0].telemetry.stock==8 and retained.actors[0].telemetry.supplied==16,
		"retained-world graph reconstruction carries stock and supply, never duplicates refill")
	worker._workbench_sample = sample(3,1)
	worker._consume_workbench_emissions(false,worker._workbench_sample)
	check(worker._pixelflyers_payloads.receipt().refusal=="retired_session","old session cannot reanimate its material authority")
	records.append({"kind":"production_worker_material_owner","first":first,"retained":retained})

func recipes() -> void:
	var summaries := []
	for id: String in Environments.IDS:
		for extent: Vector2i in Environments.CANVASES:
			var definition := Environments.build(id,extent,123)
			check(not definition.is_empty(),"recipe constructs "+id+" "+str(extent))
			if definition.is_empty(): continue
			check(definition.edits.size()<=32768,"native rectangle budget respected")
			check(Atmosphere.validate(definition.atmosphere).is_empty(),"atmosphere configuration shares actual field contract")
			check(Rect2(Vector2.ZERO,Vector2(extent)).has_point(definition.spawn),"spawn inside declared canvas")
			for edit: Array in definition.edits:
				check(Rect2i(Vector2i.ZERO,extent).encloses(Rect2i(edit[0],edit[1],edit[2],edit[3])),"all native edits inside exact extent")
			check(definition.landmarks.size()>=3,"meaningful exploratory landmarks")
			check(definition.construction_cells<extent.x*extent.y*2,"finite sparse construction work")
			summaries.append({"id":id,"extent":[extent.x,extent.y],"rectangles":definition.edits.size(),
				"construction_cells":definition.construction_cells,"volatile_material_cells":definition.volatile_material_cells})
	check(Environments.build("unknown").is_empty() and Environments.build("skyline",Vector2i(123,123)).is_empty(),"unsupported recipes/extents refuse")
	records.append({"kind":"recipe_admission_only","cases":summaries})

func run() -> void:
	var started := Time.get_ticks_usec()
	transfers()
	fire_suppression()
	worker_ownership()
	debris_transfer()
	atmospheric_contacts()
	recipes()
	var result := {"suite":"pixelflyers-payload-environment/v1","checks":checks,"failures":failures,
		"elapsed_ms":float(Time.get_ticks_usec()-started)/1000.0,"engine":Engine.get_version_info(),
		"platform":OS.get_name(),"records":records,"scope":"Actual native transfers/fire and production worker consumer; large-world recipes are admission only."}
	var evidence := OS.get_environment("PIXELFLYERS_PAYLOAD_EVIDENCE")
	if not evidence.is_empty():
		var file := FileAccess.open(evidence,FileAccess.WRITE)
		if file!=null:
			file.store_string(JSON.stringify(result,"\t"))
			file.close()
	print("PIXELFLYERS_PAYLOAD_RESULT "+JSON.stringify({"checks":checks,"failures":failures,"elapsed_ms":result.elapsed_ms}))
	quit(1 if failures>0 else 0)

func debris_transfer() -> void:
	var Structure = load("res://scripts/pixelflyers/aircraft_structure.gd")
	var structure: RefCounted = Structure.new()
	var cells := PackedByteArray()
	cells.resize(32)
	cells.fill(114)
	check(structure.configure(Vector2i(8,4),cells,[],0.00001).accepted,"native structural debris fixture")
	check(structure.remove_rect(Rect2i(0,0,4,1)).accepted,"structural material enters native owned outbox")
	var world := native_world()
	var owner := Owner.new()
	var input := sample(1)
	input.pixelflyers[0].operation = ""
	input.pixelflyers[0].debris = []
	for parcel: Dictionary in structure.pending_parcels(8):
		input.pixelflyers[0].debris.append({"serial":parcel.serial,"material":parcel.material,"point":Vector2(64,64)+Vector2(parcel.local_position)})
	var result := owner.consume(world,Vector2i(128,128),input,false)
	check(result.actors[0].debris_accepted.size()==4 and material_count(world,114)==4,"paused settlement inserts actual removed native materials")
	check(structure.snapshot().pending_material_cells==4,"source outbox waits for native World receipt")
	check(structure.acknowledge_materials(result.actors[0].debris_accepted).accepted,"successful World receipts retire source ownership")
	check(structure.snapshot().pending_material_cells==0 and structure.snapshot().released_material_cells==4,"structure transfer ledger closes")
	var duplicate := owner.consume(world,Vector2i(128,128),input,false)
	check(duplicate.actors[0].debris_accepted.size()==4 and material_count(world,114)==4,"replayed transfer receipt never duplicates material")
	var recovered: RefCounted = Structure.new()
	check(recovered.restore(JSON.parse_string(JSON.stringify(structure.export_state()))).accepted,"post-ack structural state reopens")
	check(recovered.pending_parcels(8).is_empty(),"reopened structure cannot re-emit already settled parcels")
	world.emit_disc(20,20,0,58)
	check(recovered.remove_rect(Rect2i(4,0,1,1)).accepted,"second immutable native parcel")
	var parcel: Dictionary = recovered.pending_parcels(8)[0]
	input = sample(2)
	input.pixelflyers[0].operation = ""
	input.pixelflyers[0].debris = [{"serial":parcel.serial,"material":parcel.material,"point":Vector2(20,20)}]
	result = owner.consume(world,Vector2i(128,128),input,false)
	check(result.actors[0].debris_accepted.is_empty() and recovered.snapshot().pending_material_cells==1,"blocked debris stays source-owned")
	world.emit_disc(20,20,0,0)
	input.states[10] = 3
	result = owner.consume(world,Vector2i(128,128),input,false)
	check(result.actors[0].debris_accepted.size()==1 and world.stored_material_at(20,20)==114,"previously blocked parcel retries after genuine free space")
	check(recovered.acknowledge_materials(result.actors[0].debris_accepted).accepted and recovered.snapshot().pending_material_cells==0,"retry has exactly one acknowledgement")
	records.append({"kind":"native_structure_to_world","released_cells":recovered.snapshot().released_material_cells,
		"world_material_cells":material_count(world,114),"structure_mass_error":recovered.snapshot().mass_balance_error})

func atmospheric_contacts() -> void:
	var world := native_world()
	world.emit_disc(50,50,0,6)
	var owner := Owner.new()
	var input := sample(1)
	input.pixelflyers[0].operation = ""
	input.pixelflyers[0].contacts = [{"cell":Vector2i(2,3),"point":Vector2(50.5,50.5),"target":7,"revision":4}]
	var result := owner.consume(world,Vector2i(128,128),input,false,true)
	check(result.contact_reads==0 and result.actors[0].contacts_sample==-1,"new contact owner begins its bounded sampling interval")
	input.states[10] = 16
	check(owner.pending(input,false),"environment contact sampling remains pending when pilot emissions are cancelled")
	result = owner.consume(world,Vector2i(128,128),input,false,true)
	check(result.contact_reads==1 and result.actors[0].contacts_scanned==1 and result.actors[0].contacts_sample==16,"actual contact read carries a cursor acknowledgement")
	var contact: Dictionary = result.actors[0].contacts[0]
	check(contact.cell==[2,3] and contact.environment_material==6 and contact.structure_revision==4 and contact.sample==16 \
		and contact.roll==posmod(16*73+2*31+3*97+17,256),"actual Fire observation is bound to material cell, geometry revision, pose sample and deterministic roll")
	check(world.stored_material_at(50,50)==6 and result.actors[0].state.stock==16,"read-only contact sampling neither consumes environment nor dispenses cargo")
	result = owner.consume(world,Vector2i(128,128),input,false,true)
	check(result.contact_reads==0 and result.actors[0].contacts_sample==16,"duplicate pose replays copied contact acknowledgement without another read")
	input.states[10] = 17
	result = owner.consume(world,Vector2i(128,128),input,false,true)
	check(result.contact_reads==0 and result.actors[0].contacts_sample==16,"coalesced publications retain last scan receipt through cooldown")
	input.states[10] = 31
	result = owner.consume(world,Vector2i(128,128),input,false,false)
	check(result.contact_reads==0,"paused environment cannot create a new reaction contact")
	input.states[10] = 32
	result = owner.consume(world,Vector2i(128,128),input,false,true)
	check(result.contact_reads==1 and result.actors[0].contacts_sample==32,"running environmental sampling resumes independently of pilot input")
	input.states[10] = 47
	input.pixelflyers[0].contacts[0].point = Vector2(-1,50)
	result = owner.consume(world,Vector2i(128,128),input,false,true)
	check(result.contact_reads==1 and result.actors[0].contacts_scanned==1 and result.actors[0].contacts.is_empty(),"out-of-world candidates consume bounded cursor budget without fabricating contact")
	input.states[10] = 62
	input.pixelflyers[0].contacts[0].cell = Vector2i(64,0)
	result = owner.consume(world,Vector2i(128,128),input,false,true)
	check(result.refusal=="contact_value" and owner._last_samples[1]==47,"invalid contact envelope refuses before touching owner sample state")
	# Nine actors compete for a 64-read budget. The ninth remains due and is
	# served next sample while already-served actors are in their cooldown.
	var population := Owner.new()
	input = sample(1)
	input.pixelflyers.clear()
	input.bodies.clear()
	for id: int in range(1,10):
		var entry: Dictionary = sample(1).pixelflyers[0]
		entry.instance_id = id
		entry.operation = ""
		entry.contacts = []
		for index: int in 8: entry.contacts.append({"cell":Vector2i(index,id),"point":Vector2(50.5,50.5),"target":7,"revision":1})
		input.pixelflyers.append(entry)
		input.bodies.append({"actor_instance_id":id,"actor_slot":id-1})
	population.consume(world,Vector2i(128,128),input,false,true)
	input.states[10] = 16
	result = population.consume(world,Vector2i(128,128),input,false,true)
	check(result.contact_reads==64 and result.actors[-1].contacts_scanned==0,"population contact reads honor the global budget")
	input.states[10] = 17
	result = population.consume(world,Vector2i(128,128),input,false,true)
	check(result.contact_reads==8 and result.actors[-1].contacts_scanned==8 and result.actors[-1].contacts_sample==17,"budget-deferred aircraft receives service without cursor aliasing")
	check(world.stored_material_at(50,50)==6,"all contact observations preserve their actual environmental source")
	records.append({"kind":"native_environment_contact","first_contact":contact,"actors":9,"maximum_reads_per_sample":64,
		"deferred_actor_scan_sample":result.actors[-1].contacts_sample,"environment_material_after":world.stored_material_at(50,50)})
