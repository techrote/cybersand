
func w(l: String) -> void:
	var b: Dictionary = {}; for k: String in host.microscenario_liquid_setup: if k.begins_with("workbench_wave") or k.begins_with("pressure") or k in ["workbench_ballistic","workbench_inertial_signed","workbench_face_release"]: b[k] = host.microscenario_liquid_setup[k]
	print("HAND ",l," opt ",host.workbench_water_options.get("workbench_wave_flow")," built ",b.get("workbench_wave_flow")," ",ui._water_identity(host.tower_context)," requested ",ui.water_spray._requested_water_family()," all ",JSON.stringify(b,"",true).sha256_text().left(12)," loan ",get_tree().has_meta(&"workbench_kettle_water_loan")," staged ",JSON.stringify(ui.districts._water_of(host.workbench_water_options),"",true).sha256_text().left(8)," policy ",hash(ui.applied.liquid_policy))
func to(id: String) -> void:
	var g: int = host.last_uploaded_world_generation; var ok: bool = ui.districts.create() if id == "kettle" else ui.new_canvas() if id == "canvas" else ui.yard.create(id)
	if not ok: print("HAND refused ",id," ",ui.message)
	await until(func() -> bool: return host.last_uploaded_world_generation!=g and fresh() and host.pending_microscenario_apply.is_empty(),id); await wait(20); w(id)
func play_loan() -> bool:
	w("start"); await to("atlas")
	if OS.get_environment("VIA_") == "1": await to("kettle")
	await to("atlas"); await to("canvas"); await to("buckets"); await to("relay"); return true
