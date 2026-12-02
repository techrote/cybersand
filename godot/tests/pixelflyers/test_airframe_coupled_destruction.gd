extends "res://tests/pixelflyers/test_flight_workbench.gd"

# Independent ordinary-host witness. Reuse only the established launcher,
# pause/copy and teardown harness; every aircraft, contact, body replacement,
# native return and material plane is the real production application.
var coupled_stages: Array = []

func _new_case(position: Vector2, velocity: Vector2, omega: float, edits: Array = []) -> Dictionary:
	var candidate := Setup.fresh(PackedInt32Array(ui.applied.liquid_policy),Vector2i(512,512))
	candidate.edits = edits
	candidate.actors = [Setup.instance("pxf_kestrel",1,position)]
	candidate.actors[0]["pixelflyers_motion"] = {"velocity":[velocity.x,velocity.y],"angular_velocity":omega}
	var state: Dictionary = candidate.actors[0].pixelflyers
	state.atmosphere = Atmosphere.preset("clear",Vector2(512,512))
	state.flight.gravity = 0.0
	state.flight.aero_scale = 0.0
	state.flight.angular_damping = 0.0
	state.flight.max_thrust = 0.0
	state.flight.torque = 0.0
	state.assistance = "manual"
	state["impact_damage"] = true
	candidate.selected = 1
	candidate.next_id = 2
	candidate.sandbox_capacity = {"version":1,"logical_limit":32,"body_limit":128,"proxy_limit":2048}
	return candidate

func _install_case(candidate: Dictionary,label: String) -> bool:
	if not await pause(): return false
	var epoch: int = host._physical_epoch
	if not check(ui.apply(candidate),"author "+label): return false
	return await until(func() -> bool: return ready() and host._physical_epoch>epoch,"install "+label,30000)

func _impact_switch(enabled: bool) -> bool:
	if not check(ui.pixelflyers_edit("impact_damage",{"enabled":enabled}),"change impact switch"): return false
	return await until(func() -> bool: return ready() and bool(ui.pixelflyers_snapshot().state.get("impact_damage",not enabled))==enabled,
		"impact switch reaches live aircraft")

func _owned_pending() -> int:
	var result := 0
	for actor: Dictionary in ui.applied.actors:
		var state: Dictionary = host.physical_actor_session.capture_aircraft_state(int(actor.id))
		result += state.get("structure",{}).get("pending",[]).size()
	return result

func _returned_count() -> int:
	var result := 0
	for actor: Dictionary in ui.applied.actors:
		var state: Dictionary = host.physical_actor_session.capture_aircraft_state(int(actor.id))
		result += int(state.get("structure",{}).get("released_cells",0))
	return result

func ordinary_impact() -> bool:
	print("PIXELFLYERS_COUPLED_DESTRUCTION_STAGE actual native contact")
	var candidate := _new_case(Vector2(160,180),Vector2(240,0),0.0,[[256,0,2,512,58]])
	if not await _install_case(candidate,"native-wall impact specimen"): return false
	var before: Dictionary = ui.pixelflyers_snapshot()
	var old_body_id: int = host.physical_actor_session.bodies()[0].get_instance_id()
	var old_epoch: int = host._physical_epoch
	var before_ledger: Dictionary = await material_ledger("before actual impact")
	if before_ledger.is_empty(): return false
	var history_begin: int = ui.pixel_flight.damage_history.size()
	if not check(ui.toggle_pause(),"run measured native-wall impact"): return false
	if not await until(func() -> bool:
		if not ready() or host._physical_epoch<=old_epoch: return false
		for receipt: Dictionary in ui.pixel_flight.damage_history.slice(history_begin):
			if bool(receipt.get("accepted",false)) and int(receipt.get("changed_cells",0))>0: return true
		return false,"actual contact reconstructs damaged aircraft",30000): return false
	if not await pause(): return false
	var after: Dictionary = ui.pixelflyers_snapshot()
	var receipts: Array = ui.pixel_flight.damage_history.slice(history_begin).duplicate(true)
	var returned_before := _returned_count()
	var pending_before := _owned_pending()
	check(int(after.observation.pixelflyers.structure.occupied_cells)<int(before.observation.pixelflyers.structure.occupied_cells),
		"actual impulse removes authoritative occupied aircraft material")
	check(float(after.observation.pixelflyers.mass)<float(before.observation.pixelflyers.mass),"actual impact reduces installed Rapier mass")
	check(not is_equal_approx(float(after.observation.pixelflyers.inertia),float(before.observation.pixelflyers.inertia)),"actual impact changes installed Rapier inertia")
	check(not is_instance_id_valid(old_body_id),"obsolete pre-impact physical geometry is retired")
	check(int(after.state.structure.version)==2,"impact preserves authored native support topology")
	check(int(after.observation.pixelflyers.structure.cell_balance_error)==0,"impact native ledger remains exact")
	check(Vector2(after.observation.velocity).is_finite(),"damaged aircraft motion remains finite")
	# The first contact establishes impact admission. Disable further erosion
	# through the ordinary control to isolate native-return accounting below.
	if not await _impact_switch(false): return false
	if not check(ui.toggle_pause(),"resume damaged material owner for native return"): return false
	if not await physics_steps(48,"damaged owner and native outbox continue together"): return false
	if not await pause(): return false
	var after_ledger: Dictionary = await material_ledger("after actual impact and native return")
	if after_ledger.is_empty(): return false
	check(before_ledger.total==after_ledger.total,"impact and actual native return preserve every material identity across all owners")
	check(int(after_ledger.world.get(58,0))==int(before_ledger.world.get(58,0)),"native barrier remains actual unchanged terrain")
	check(_returned_count()>0,"removed matter receives acknowledged actual native placement")
	check(_owned_pending()<=pending_before,"native return does not create additional retained parcels")
	coupled_stages.append({"stage":"ordinary_native_wall_impact","before":before.observation.pixelflyers,
		"after":after.observation.pixelflyers,"receipts":receipts,"old_epoch":old_epoch,"new_epoch":host._physical_epoch,
		"pending_after_reconstruction":pending_before,"returned_after_reconstruction":returned_before,
		"pending_after_continuation":_owned_pending(),"returned_after_continuation":_returned_count(),
		"ledger_before":before_ledger,"ledger_after":after_ledger,
		"scope":"Ordinary Main/Workbench, real native Stone wall, measured Rapier contact impulse, production deferred damage/reconstruction and actual acknowledged native placement. Gravity and aerodynamic forces disabled for attribution; no postlaunch pose or velocity injection."})
	return failures.is_empty()

func reserved_separation() -> bool:
	print("PIXELFLYERS_COUPLED_DESTRUCTION_STAGE supported separation")
	var candidate := _new_case(Vector2(210,210),Vector2(30,-8),0.7)
	candidate.actors[0].pixelflyers.impact_damage = false
	if not await _install_case(candidate,"rotating structural separation specimen"): return false
	var before: Dictionary = ui.body_state(1).duplicate(true)
	var before_state: Dictionary = host.physical_actor_session.capture_aircraft_state(1)
	var before_ledger: Dictionary = await material_ledger("before reserved separation")
	if before_ledger.is_empty(): return false
	var old_body_id: int = host.physical_actor_session.bodies()[0].get_instance_id()
	if not await edit("cut_engine"): return false
	var cut: Dictionary = ui.pixelflyers_snapshot()
	check(float(cut.observation.pixelflyers.structure.propulsion_fraction)==0.0,"ordinary engine-support cut removes actual propulsion availability")
	if not await edit("fragment"): return false
	if not await pause(): return false
	check(ui.applied.actors.size()==2 and host.physical_actor_session.bodies().size()==2,"reserved coherent engine becomes a second ordinary physical body")
	check(not is_instance_id_valid(old_body_id),"separation retires obsolete parent geometry")
	var states: Array = []
	for actor: Dictionary in ui.applied.actors:
		var body: Dictionary = ui.body_state(int(actor.id))
		var structure: Dictionary = host.physical_actor_session.capture_aircraft_state(int(actor.id)).structure
		var expected := Structure.velocity_after_com_shift(before.linear_velocity,float(before.angular_velocity),float(before.rotation),before.center_of_mass,body.center_of_mass)
		check(Vector2(body.linear_velocity).distance_to(expected)<0.01,"parent/child COM velocity preserves separation point motion #"+str(actor.id))
		check(absf(float(body.angular_velocity)-float(before.angular_velocity))<0.0001,"parent/child retains actual angular motion #"+str(actor.id))
		check(Vector2(body.position).distance_to(Vector2(before.position))<0.001,"separation retains common local structure origin #"+str(actor.id))
		states.append({"id":actor.id,"model":actor.model,"body":body,"structure_revision":structure.revision,
			"supported_anchors":structure.get("support",{}).get("anchors",[])})
	var after_ledger: Dictionary = await material_ledger("after reserved separation")
	if after_ledger.is_empty(): return false
	check(before_ledger.total==after_ledger.total,"reserved parent/child/native-outbox custody preserves material identities")
	if not check(ui.toggle_pause(),"continue surviving parent and detached engine"): return false
	if not await physics_steps(48,"all separated owners remain in ordinary coupled simulation"): return false
	if not await pause(): return false
	check(host.physical_actor_session.bodies().size()==2,"both coherent owners survive continued physics")
	for row: Dictionary in states:
		var moved: Dictionary = ui.body_state(int(row.id))
		check(Vector2(moved.position).distance_to(Vector2(row.body.position))>1.0,"ordinary separated owner continues translation #"+str(row.id))
		check(Vector2(moved.linear_velocity).is_finite(),"continued separated motion remains finite #"+str(row.id))
	coupled_stages.append({"stage":"ordinary_reserved_separation","before_body":before,
		"before_structure_version":before_state.structure.version,"states_after_separation":states,
		"ledger_before":before_ledger,"ledger_after":after_ledger,
		"scope":"Ordinary cut-engine and fragment operations with actual native topology, source-bound reservation, two real Rapier bodies, COM velocity inheritance and acknowledged material custody. Continued forty-eight coupled steps; no solver-state injection."})
	return failures.is_empty()

func refused_native_return() -> bool:
	print("PIXELFLYERS_COUPLED_DESTRUCTION_STAGE refused native placement")
	var candidate := _new_case(Vector2(210,210),Vector2.ZERO,0.0,[[222,209,1,4,58]])
	var state: Dictionary = candidate.actors[0].pixelflyers
	state.impact_damage = false
	var authored := Structure.new()
	if not check(authored.restore(state.structure).accepted,"restore native blocked-return specimen"): return false
	if not check(authored.remove_rect(Rect2i(36,11,1,4)).accepted,"native removal owns four blocked parcels"): return false
	state.structure = authored.export_state()
	if not await _install_case(candidate,"outbox obstructed by actual native terrain"): return false
	var before: Dictionary = ui.body_state(1).duplicate(true)
	var blocked_receipts: Array = []
	if not check(ui.toggle_pause(),"run blocked material owner"): return false
	if not await until(func() -> bool:
		var packet: Dictionary = host.latest_snapshot.lab_context.get("pixelflyers_payload",{})
		for row: Dictionary in packet.get("actors",[]):
			if int(row.get("instance_id",0))==1 and row.get("debris_refused",[]).size()==4 \
					and row.debris_refused.all(func(value: Dictionary) -> bool: return str(value.reason)=="occupied"):
				blocked_receipts.assign(row.debris_refused.duplicate(true))
				return true
		return false,"native terrain refuses all four actual placement requests"): return false
	if not await pause(): return false
	check(blocked_receipts.size()==4,"capture all actual refused placement receipts")
	check(_owned_pending()==4 and _returned_count()==0,"refused placement leaves all four parcels source-owned")
	for refusal: Dictionary in blocked_receipts:
		check(str(refusal.reason)=="occupied","placement refusal reports actual occupied native destination")
	var blocked_ledger: Dictionary = await material_ledger("blocked native material return")
	if blocked_ledger.is_empty(): return false
	# A real retained-World reconstruction must not erase the refusal or treat
	# a prepared native packet as an acknowledgement.
	if not await edit("ballast",{"value":0.0}): return false
	check(_owned_pending()==4 and _returned_count()==0,"refused parcels survive ordinary owner reconstruction")
	var retained_ledger: Dictionary = await material_ledger("blocked return after reconstruction")
	if retained_ledger.is_empty(): return false
	check(blocked_ledger.total==retained_ledger.total,"refused native return remains conserved through reconstruction")
	# Clear exactly the four authored Stone cells through the existing bounded
	# worker command. This explicit terrain erasure is accounted below; the
	# main-thread test never writes or reads the mutable native World directly.
	var worker = host.simulation_worker
	var revision: int = worker.paint_state().revision
	if not check(worker.queue_emit_cells(PackedInt32Array([222,209,222,210,222,211,222,212]),0),"admit bounded native obstruction clearance"): return false
	if not await until(func() -> bool: return int(worker.paint_state().revision)>revision,"native owner applies obstruction clearance"): return false
	if not check(ui.toggle_pause(),"resume native placement after actual obstruction clearance"): return false
	if not await until(func() -> bool: return ready() and _owned_pending()==0,"cleared destinations receive later native placement acknowledgements",10000):
		coupled_stages.append({"stage":"blocked_return_failure","snapshot":ui.pixelflyers_snapshot(),
			"body":ui.body_state(1),"receipts":host.latest_snapshot.lab_context.get("pixelflyers_payload",{})})
		return false
	release_keys()
	if not await pause(): return false
	var after: Dictionary = ui.body_state(1).duplicate(true)
	var placed_ledger: Dictionary = await material_ledger("blocked parcels subsequently placed")
	if placed_ledger.is_empty(): return false
	check(_returned_count()==4,"each previously refused parcel has exactly one source acknowledgement")
	var expected: Dictionary = blocked_ledger.total.duplicate()
	expected.erase(58)
	check(int(blocked_ledger.total.get(58,0))==4 and not placed_ledger.total.has(58),"explicit clearance removes only four authored Stone cells")
	check(expected==placed_ledger.total,"later placement conserves every aircraft material across actual native and body owners")
	coupled_stages.append({"stage":"ordinary_refused_native_return","refusals":blocked_receipts,
		"before_body":before,"after_body":after,"ledger_blocked":blocked_ledger,
		"ledger_reconstructed":retained_ledger,"ledger_placed":placed_ledger,
		"explicit_terrain_consumption":{"material":58,"cells":4},
		"scope":"Four real native parcels initially target an occupied Stone seam, remain source-owned across retained-World reconstruction, then return after a bounded worker command clears the obstruction. Four intentionally erased Stone cells are separately accounted. No synthetic acknowledgement or direct mutable-World access."})
	return failures.is_empty()

func continuing_fragment_impacts() -> bool:
	print("PIXELFLYERS_COUPLED_DESTRUCTION_STAGE continuing fragment impacts")
	var candidate := _new_case(Vector2(100,100),Vector2(180,100),0.35,[[256,0,2,300,58],[0,300,512,2,58]])
	if not await _install_case(candidate,"coherent fragment second-impact course"): return false
	if not await edit("cut_engine") or not await edit("fragment"): return false
	if not check(ui.applied.actors.size()==2,"second-impact course admits one coherent engine child"): return false
	var fragment_id: int = ui.applied.actors[1].id
	var before: Dictionary = host.physical_actor_session.capture_aircraft_state(fragment_id)
	var before_body: Dictionary = ui.body_state(fragment_id).duplicate(true)
	var before_ledger: Dictionary = await material_ledger("before continuing fragment impacts")
	if before_ledger.is_empty(): return false
	var history_begin: int = ui.pixel_flight.damage_history.size()
	var contact_records: Array = []
	var observed_history := history_begin
	var initial_epoch: int = host._physical_epoch
	if not check(ui.toggle_pause(),"fly coherent child through the ordinary contact course"): return false
	var deadline := Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<deadline:
		if ui.pixel_flight.damage_history.size()>observed_history:
			for receipt: Dictionary in ui.pixel_flight.damage_history.slice(observed_history):
				if int(receipt.get("instance_id",-1))!=fragment_id or int(receipt.get("changed_cells",0))<=0: continue
				contact_records.append({"receipt":receipt.duplicate(true),"epoch":host._physical_epoch,
					"body_at_admission":ui.body_state(fragment_id).duplicate(true)})
			observed_history = ui.pixel_flight.damage_history.size()
		if contact_records.size()>=2 and ready(): break
		if host.simulation_worker.has_failed() or not host._workbench_frame_error.is_empty(): break
		await process_frame
	if not check(contact_records.size()>=2,"admitted coherent child produces two actual damage-causing contacts"):
		coupled_stages.append({"stage":"fragment_second_impact_failure","contacts":contact_records,
			"history":ui.pixel_flight.damage_history.slice(history_begin),"body":ui.body_state(fragment_id)})
		return false
	if not await pause(): return false
	var after: Dictionary = host.physical_actor_session.capture_aircraft_state(fragment_id)
	var after_body: Dictionary = ui.body_state(fragment_id).duplicate(true)
	var after_ledger: Dictionary = await material_ledger("after continuing fragment impacts")
	if after_ledger.is_empty(): return false
	var initial_cells := 0
	var remaining_cells := 0
	for material: int in before.structure.cells:
		if material!=0: initial_cells += 1
	for material: int in after.structure.cells:
		if material!=0: remaining_cells += 1
	check(remaining_cells>0 and remaining_cells<initial_cells,"repeated damage retains a valid nonempty coherent owner")
	check(float(after_body.mass)<float(before_body.mass),"second-impact child geometry installs its reduced physical mass")
	check(int(after.structure.revision)>int(before.structure.revision),"continued fragment damage advances authoritative geometry revisions")
	check(host._physical_epoch>initial_epoch and Vector2(after_body.position).distance_to(Vector2(before_body.position))>20.0,
		"coherent child traverses native environment across real owner replacements")
	check(before_ledger.total==after_ledger.total,"two fragment impacts preserve all native/body/outbox material identities")
	check(Vector2(after_body.linear_velocity).is_finite() and is_finite(float(after_body.angular_velocity)),"twice-damaged child remains physically finite")
	coupled_stages.append({"stage":"ordinary_continuing_fragment_impacts","fragment_id":fragment_id,
		"before_body":before_body,"after_body":after_body,"initial_cells":initial_cells,"remaining_cells":remaining_cells,
		"contacts":contact_records,"ledger_before":before_ledger,"ledger_after":after_ledger,
		"scope":"A reserved native engine child continues in an ordinary coupled course containing native walls and its surviving parent. Two separately admitted measured impulses change its authoritative material and physical geometry through ordinary host reconstruction. This fixture does not classify each contact collider; no test-authored contact or postlaunch body mutation."})
	return failures.is_empty()

func run() -> void:
	started_usec = Time.get_ticks_usec()
	native_sha256_start = FileAccess.get_sha256(native_path())
	root.size = Vector2i(1920,1080)
	root.gui_embed_subwindows = true
	if await launcher():
		if "--fragment-impact-only" in OS.get_cmdline_user_args(): await continuing_fragment_impacts()
		elif await ordinary_impact() and await refused_native_return() and await reserved_separation(): await continuing_fragment_impacts()
	await finish()

func finish() -> void:
	release_keys()
	if is_instance_valid(host):
		var worker = host.simulation_worker
		var owner_id := host.get_instance_id()
		host.queue_free()
		await process_frame
		await process_frame
		check(not is_instance_id_valid(owner_id) and not worker._thread.is_started(),"ordinary host teardown joins simulation and retires owner")
	var result := {"complete":true,"checks":checks,"failures":failures,"stages":coupled_stages,
		"diagnostics":diagnostics,"wall_seconds":float(Time.get_ticks_usec()-started_usec)/1000000.0,
		"runtime":Engine.get_version_info().string,"display":DisplayServer.get_name(),
		"native_sha256":FileAccess.get_sha256(native_path()),"native_sha256_start":native_sha256_start,
		"scope":"Actual ordinary-host coupled structural-destruction and material-return witness; local or hosted runtime identity is supplied independently. No claim of owner physical Windows acceptance."}
	var path := OS.get_environment("PIXELFLYERS_COUPLED_DESTRUCTION_EVIDENCE")
	if not path.is_empty():
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file!=null: file.store_string(JSON.stringify(result,"\t")); file.close()
	print("PIXELFLYERS_COUPLED_DESTRUCTION_RESULT "+JSON.stringify({"complete":true,"checks":checks,"failures":failures,
		"stages":coupled_stages.size(),"wall_seconds":result.wall_seconds,"native_sha256":result.native_sha256}))
	quit(1 if not failures.is_empty() else 0)
