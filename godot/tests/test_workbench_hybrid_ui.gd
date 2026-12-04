extends "res://tests/test_workbench_salva_ui.gd"

# The shipped fixed-region environment is reached through its ordinary menu.
# Transactions are requested through routed buttons, never a private World.
func click(control: Button) -> bool:
	if control != null:
		var parent := control.get_parent()
		while parent != null and not parent is ScrollContainer: parent = parent.get_parent()
		if parent is ScrollContainer:
			parent.ensure_control_visible(control)
			await process_frame
	return await super.click(control)

func hybrid() -> Dictionary:
	return host.salva_hybrid_state()

func phase() -> String:
	return str(hybrid().get("phase","inactive"))

func hybrid_count() -> int:
	return int(hybrid().get("particles",{}).get("count",0))

func transfer(amount: int) -> bool:
	var before := hybrid_count()
	if not await open_lab(5): return false
	if not await click(button("Transfer %d" % amount,lab())): return false
	if not await until(func() -> bool: return phase() in ["ready","held","escrow"],"finite native debit and particle admission settle"): return false
	action_receipts.append({"action":"transfer_button","amount":amount,"state":hybrid()})
	return expect(phase()=="ready" and hybrid_count()==before+amount,"routed transfer button conservatively admits requested particles")

func return_liquid(all_transferred: bool) -> bool:
	var before := hybrid_count()
	var before_credit := int(hybrid().native.native_credited)
	if not await open_lab(5): return false
	var title := "Return all transferred Water" if all_transferred else "Return downstream 1"
	if not await click(button(title,lab())): return false
	if not await until(func() -> bool: return phase() in ["retirement_pending","ready","held"],"native return capacity reservation settles"): return false
	if not expect(phase()=="retirement_pending","routed return requests actual deferred retirement"): return false
	expect(hybrid_count()==before and int(hybrid().native.native_credited)==before_credit,"native credit waits for completed particle deletion")
	if not await close_lab(): return false
	if not await click(button("Step [.]")): return false
	if not await until(func() -> bool: return not bench.step_pending and phase() in ["ready","held","escrow"],"completed mechanical retirement and native deposit settle"): return false
	var removed := before if all_transferred else 1
	action_receipts.append({"action":"return_button","all":all_transferred,"state":hybrid(),
		"pending_world_install":host.pending_microscenario_apply.duplicate(true),
		"native_worker_failed":host.simulation_worker.has_failed(),"main_error":host.microscenario_error})
	return expect(phase()=="ready" and hybrid_count()==before-removed \
		and int(hybrid().native.native_credited)==before_credit+removed*13056,"native credit follows actual acknowledged retirement exactly once")

func capture(name_text: String) -> void:
	await super.capture(name_text)
	if not captures.is_empty():
		captures.back()["hybrid"] = hybrid()
		captures.back()["hybrid_particle_bounds"] = str(fluid_bounds(host.salva_hybrid_snapshot()))
		captures.back()["hybrid_presented"] = bench.salva.hybrid_presentation.presented_count
		captures.back()["mechanical_bodies"] = host.physical_actor_session.bodies().size() if host.physical_actor_session != null else 0

func exercise() -> void:
	if not await open_lab(5): return
	if not await pick(bench.salva.scene_picker,3): return
	if not await click(button("Load / reset environment",lab())): return
	if not await until(func() -> bool:
		return installed() and (phase() in ["unavailable","held"] \
			or (bench.salva.last_environment.get("id","")=="hybrid" and phase()=="ready")),"actual Hybrid Waterworks menu installation"): return
	if not expect(phase()=="ready","Hybrid environment binds supported native FreeMass policy"): return
	expect(not bool(host.workbench_water_options.get("workbench_wave_flow",true)) \
		and not bool(host.workbench_water_options.get("workbench_ballistic",true)),"explicit Hybrid environment turns off unsupported native overlays")
	expect(int(hybrid().native.particle_units)==13056,"nominal selected-runtime volume lattice is visible")
	expect(int(hybrid().particles.particle_limit)==64,"fixed-region converted population has a bounded admission limit")
	expect(host.physical_actor_session != null and host.physical_actor_session.bodies().size()==1,"Hybrid environment places ordinary pinned catalogue wheel")
	if not await close_lab(): return
	var materials := await inspect_native(Rect2i(36,42,80,48))
	expect(3 in materials,"Hybrid source contains actual authored native Water")
	var native_tick: int = host.latest_snapshot.tick_index
	if not await transfer(8): return
	if not await close_lab(): return
	expect(int(fluid().get("count",-1))==0,"transferred Water never duplicates external-authoring population")
	expect(int(hybrid().native.particle_quantity)==104448 and bool(hybrid().native.balanced),"native debit and transferred ownership balance exactly")
	if not await until(func() -> bool: return bench.salva.hybrid_presentation.presented_count==8,"transferred liquid uses actual shared pixel presentation"): return
	bench._name.text = "hybrid-refused-"+str(Time.get_ticks_usec())
	if not await click(button("Save start [Ctrl+S]")): return
	expect(bench.message.contains("transferred Water") and not FileAccess.file_exists(SetupData._path(bench._name.text)),"ordinary Save explains unresolved transferred ownership and creates no file")
	var generation: int = host.latest_snapshot.physics_world_generation
	if not await click(button("New blank")): return
	expect(host.latest_snapshot.physics_world_generation==generation and hybrid_count()==8 \
		and host.pending_microscenario_apply.is_empty(),"New blank cannot silently destroy native quantity in particle ownership")
	await capture("hybrid-source-and-inlet")
	if not await advance(90): return
	expect(host.latest_snapshot.tick_index>native_tick+60,"ordinary native World advances between transfer commands")
	var pickup := Rect2(260,208,188,36)
	var downstream := 0
	for point: Vector2 in host.salva_hybrid_snapshot().get("positions",PackedVector2Array()):
		if pickup.has_point(point): downstream += 1
	expect(downstream>0,"actual transferred liquid reaches authored downstream pickup")
	await capture("hybrid-live-mechanics")
	if downstream>0 and not await return_liquid(false): return
	if not await return_liquid(true): return
	for amount: int in [4,1]:
		if not await transfer(amount): return
		if not await close_lab(): return
		if not await advance(4): return
		if not await return_liquid(true): return
	var ledger: Dictionary = hybrid().native
	expect(int(ledger.native_debited)==169728 and int(ledger.native_credited)==169728 \
		and int(ledger.particle_quantity)==0 and int(ledger.escrow_quantity)==0 \
		and bool(ledger.balanced),"three routed cycles return all13particle-equivalents exactly")
	expect(not bool(hybrid().save_refused),"settled native ownership releases the hybrid save fence")
	await capture("hybrid-native-return")
	if not await open_lab(0): return
	if not await pick(bench.salva.mode_picker,0): return
	if not await close_lab(): return
	expect(not bench.salva.is_enabled(),"settled hybrid circulation permits ordinary native authoring")
	if not await click(button("New blank")): return
	if not await until(installed,"ordinary replacement after fully credited return"): return
	expect(host.latest_snapshot.physics_world_generation!=generation,"ordinary new World owns a fresh generation after hybrid settlement")

func finish() -> void:
	var native_hash_after := FileAccess.get_sha256(runtime_native_path)
	expect(not runtime_native_sha256.is_empty() and native_hash_after==runtime_native_sha256,"native payload remains unchanged throughout actual Hybrid UI execution")
	var receipt := {"schema":"workbench-hybrid-ui-v1","source_commit":OS.get_environment("GITHUB_SHA"),
		"project_path":ProjectSettings.globalize_path("res://"),"executable_path":OS.get_executable_path(),
		"scope":"Ordinary Workbench environment menu and routed transfer/return controls; live native World; exact quantity lattice. No physical-owner or momentum acceptance.",
		"graphical":DisplayServer.get_name()!="headless","physical_owner_acceptance":false,
		"godot":Engine.get_version_info().string,"display":DisplayServer.get_name(),
		"renderer":renderer_identity(),
		"native_sha256":runtime_native_sha256,"native_sha256_after":native_hash_after,
		"assertions":assertions,"failures":failures,"captures":captures,"actions":action_receipts}
	var file := FileAccess.open(output.path_join("workbench-hybrid-ui.json"),FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(receipt,"\t")+"\n")
		file.close()
	else: expect(false,"write actual Hybrid UI receipt")
	if is_instance_valid(host): host.queue_free()
	await process_frame
	await process_frame
	print("WORKBENCH_HYBRID_UI ",JSON.stringify({"assertions":assertions,"failures":failures,"captures":captures.size()}))
	quit(int(failures>0 or captures.size()!=3))
