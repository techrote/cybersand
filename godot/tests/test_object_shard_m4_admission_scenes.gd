extends SceneTree

# Exercise the shipped editable starts in the ordinary World and Main Rapier.
# Geometry-only recipe checks remain a separate, smaller apparatus.
const Fixture = preload("res://tests/support/object_shard_m4_workbench_fixture.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
var checks: int = 0
var failures: Array[String] = []
var specimens: Array[Dictionary] = []
var capture_serial: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _capture(f: RefCounted, scene_id: String, stage: String) -> Dictionary:
	if DisplayServer.get_name()=="headless": return {"rendered":false}
	await RenderingServer.frame_post_draw
	var folder: String = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if folder.is_empty(): return {"rendered":true,"retained":false}
	DirAccess.make_dir_recursive_absolute(folder)
	capture_serial += 1
	var path: String = folder.path_join("inventory-%03d-admission-%s-%s.png"%[capture_serial,scene_id,stage])
	var image: Image = root.get_texture().get_image()
	if not f.expect(image!=null and not image.is_empty(),"actual graphical viewport capture available"): return {}
	if not f.expect(image.save_png(path)==OK,"original graphical specimen capture retained"): return {}
	return {"rendered":true,"retained":true,"path":path,"bytes":FileAccess.get_file_as_bytes(path).size(),
		"sha256":FileAccess.get_sha256(path),"tick":f.tick(),"world_generation":f.frame().get("world_generation"),
		"scope":"original application viewport after the paused coherent publication"}

func _damage(f: RefCounted) -> bool:
	for repeat: int in range(3):
		var target: Dictionary = f.moving_target(Setup.WOOD)
		if not f.expect(not target.is_empty(),"released Wood retains a displayed target for further damage"): return false
		var before: int = f.material_count(Setup.WOOD)
		var result: Dictionary = f.bench.object_shard_m4_action(target.position,"erase",f.runtime().visible_observation(),target)
		if not f.expect(result.get("ok",false),"further ordinary structural edit admitted"): return false
		if not await f.until(func(): return f.bench.object_shard_m4_port.pending_count()==0,"further damage returns a native receipt"): return false
		if not await f.pause(): return false
		if not f.expect(f.material_count(Setup.WOOD)==before-1,"one admitted edit removes precisely one owned Wood cell"): return false
		if not f.play() or not await f.advance(12,"motion continues after a new geometry revision"): return false
		if not await f.pause(): return false
		f.validate_physics()
	return f.failures.is_empty()

func _specimen(scene_id: String, expected: int) -> void:
	var f: RefCounted = Fixture.new(self)
	var observation: Dictionary = {"scene":scene_id,"expected_bodies":expected,"captures":[]}
	if await f.open(scene_id):
		observation.recipe_sha256=JSON.stringify(f.bench.applied).sha256_text()
		await f.validate_quantity_ledger()
		observation.captures.append(await _capture(f,scene_id,"start"))
		if scene_id=="repeated_destruction":
			await f.cut_supports(scene_id)
			await f.pause()
		var tick_before: int = f.tick()
		var steps_before: int = f.runtime().physical_steps
		if f.play() and await f.advance(240,"shipped specimen completes 240 real native intervals") and await f.pause():
			f.expect(f.body_count()==expected,"shipped specimen reaches its actual expected body population")
			f.expect(f.runtime().physical_steps>steps_before and f.tick()>=tick_before+240,
				"native progression includes actual Main physical substeps")
			f.expect(str(f.runtime().held_reason).is_empty(),"ordinary specimen has no unresolved motion hold")
			f.validate_physics()
			if scene_id in ["structural_cut","fragment_garden","repeated_destruction"] and f.failures.is_empty():
				await _damage(f)
			await f.validate_quantity_ledger()
			f.validate_display()
			observation.captures.append(await _capture(f,scene_id,"continued"))
		observation.final_tick=f.tick()
		observation.final_bodies=f.body_count()
		var detail: Dictionary = f.diagnostics()
		observation.diagnostics={"held_reason":detail.get("held_reason"),"phase":detail.get("phase"),
			"physical_steps":detail.get("physical_steps"),"physical_intervals":detail.get("physical_intervals"),
			"motion_recoveries":detail.get("motion_recoveries"),"motion_recovery_failures":detail.get("motion_recovery_failures"),
			"metrics":f.frame().get("metrics",{}),"physics":detail.get("physics",{})}
		observation.display=f.display_witness()
		observation.inventory_witnesses=f.inventory_witnesses
	await f.close()
	checks += f.checks
	for failure: String in f.failures: failures.append(scene_id+": "+failure)
	specimens.append(observation)

func _run() -> void:
	for specimen: Array in [["structural_cut",3],["fragment_garden",6],["resilience_water",2],
		["granular_release",1],["repeated_destruction",3],["population_0",0],["population_1",1],
		["population_3",3],["population_6",6],["population_12",12]]:
		await _specimen(specimen[0],specimen[1])
		if not failures.is_empty(): break
	print(JSON.stringify({"schema":"objectshard-m4-admission-scenes-v1","checks":checks,"failures":failures,
		"specimens":specimens,"rendered":DisplayServer.get_name()!="headless",
		"scope":"actual editable Workbench starts, natural promotion, continued geometry edits and independent quantity witnesses; physical owner acceptance remains separate"}))
	quit(0 if failures.is_empty() else 1)
