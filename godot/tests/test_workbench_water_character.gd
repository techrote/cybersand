extends SceneTree
## Water Lab · Character in the real Workbench: named laws as data, a running World
## changed, ramped, previewed and put back, distance detail, and the lab scenes.
const Laws = preload("res://scripts/workbench_water_laws.gd")
const SpillPanel = preload("res://scripts/workbench_water_spray_panel.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Scenes = preload("res://scripts/workbench_water_character_scenes.gd")
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
var host: Control
var wb: Control
var page: RefCounted
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: run.call_deferred()

func check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		failures.append(what)
		push_error("WATER_CHARACTER: "+what)
	return ok

func until(ready: Callable, what: String) -> bool:
	var limit := Time.get_ticks_msec()+mini(Watchdogs.milliseconds("complex_fixture_seconds"),120000)
	while not ready.call():
		if Time.get_ticks_msec() > limit or host.simulation_worker.has_failed(): return check(false,what+" / "+str(host.microscenario_error))
		await process_frame
	return true

func settled() -> bool:
	return wb != null and not wb.applied.is_empty() and not wb.busy() and host.pending_microscenario_apply.is_empty() and host.latest_snapshot != null

func wave() -> Dictionary: return host.wave_law_state().wave
func law() -> Dictionary: return wave().get("law",{})
func tick() -> int: return int(host.latest_snapshot.tick_index)
func generation() -> int: return int(wave().get("session_generation",-1))
func left() -> int: return int(wave().get("ramp",{}).get("left",-1))

func scene(id: String) -> bool:
	host.paused = true
	var before := generation()
	if not check(wb.load_water_comparison(id),"load "+id+" / "+str(wb.message)): return false
	return await until(func() -> bool: return settled() and generation() != before and not law().is_empty(),"installed "+id)

func ask(options: Dictionary, ticks: int) -> Dictionary:
	var id: int = host.request_wave_law(options,ticks)
	if not check(id > 0,"a law can be asked for"): return {}
	if not await until(func() -> bool: return int(host.wave_law_state().receipt.get("request_id",0)) == id,"an answer"): return {}
	return host.wave_law_state().receipt

func play(ticks: int) -> bool:
	var goal := tick()+ticks
	host.paused = false
	var ok := await until(func() -> bool: return tick() >= goal,"%d ticks" % ticks)
	host.paused = true
	await process_frame
	await process_frame
	return ok

func step() -> bool:
	var at := tick()
	return check(wb.step_once(),"step / "+str(wb.message)) and await until(func() -> bool: return tick() == at+1 and not wb.step_pending,"one step")

# What the panels stage, as the host would send it: spill tuning only beside spill.
func staged() -> Dictionary:
	var options := {}
	for key: String in host.workbench_water_options:
		if not Laws.is_law(key) and key != "workbench_ballistic": continue
		if not host.workbench_water_options.get("workbench_wave_spill",false) and key in host.WAVE_SPILL_TUNING: continue
		options[key] = host.workbench_water_options[key]
	return Laws.whole(options)

func laws_are_data() -> void:
	var exact := Laws.law("exact",{})
	check(not exact.is_empty() and Laws.differences(exact,Laws.gameplay()).is_empty(),"the exact reference is the shipped law")
	for entry: Array in Laws.PROFILES:
		var id: String = entry[0]
		var named := Laws.law(id,exact)
		if id.begins_with("stage:"):
			check(named.is_empty(),id+" is not a Wave law")
			continue
		check(not named.is_empty() and Laws.whole(named) == named,id+" reads back as it was written")
		check(Laws.shaped(named,{"life":0,"flow":0,"spray":0,"glug":0,"rest":0}) == named,id+" with every direction at 0 is itself")
	for key: String in exact: check(not key in host.WAVE_SPOKEN+host.WAVE_SPILL_SPOKEN,"the shipped law does not mention "+key)
	var fast := Laws.law("fast_lip",{})
	check(Laws.blended(exact,fast,0) == exact and Laws.blended(exact,fast,1000) == fast,"a blend ends exactly at both laws")
	check(Laws.shaped(exact,{"rest":100}).get("workbench_wave_rest_ripple",0) > 0,"Rest sets the quiet limit")
	check(Laws.law("quiet",{}).workbench_wave_rest_ripple == 96,"Quiet pools uses 96")
	# The old staging and the law as data must be the same thing.
	for pair: Array in [[5,"exact"],[6,"fast_lip"],[10,"balanced_lip"],[11,"raw"],[12,"hybrid"],[13,"hybrid_smooth"]]:
		check(wb.water_spray.stage_water_profile(pair[0]),"stage "+pair[1])
		check(Laws.differences(staged(),Laws.law(pair[1],{})).is_empty(),"%s is what its profile always staged: %s" % [pair[1],Laws.differences(staged(),Laws.law(pair[1],{}))])
	wb.water_spray.stage_hybrid_anti_spike()
	check(Laws.differences(staged(),Laws.law("hybrid_anti_spike",{})).is_empty(),"the anti-spike trial is unchanged")
	wb.water_spray.stage_water_profile(5)
	for index: int in [0,1,2,3,4,6]:
		var before := staged()
		wb.water_spray._select_wave_preset(index)
		check(Laws.differences(staged(),Laws.law("preset:%d" % index,before)).is_empty(),"preset %d is unchanged" % index)
	wb.water_spray.stage_water_profile(5)

func a_running_world_changes() -> void:
	if not await scene("glug-007"): return
	var first := generation()
	var water := str(wave().water_quantity)
	var shipped := law()
	check(Laws.differences(shipped,Laws.gameplay()).is_empty(),"the scene runs the shipped law")
	if not await play(20): return
	var wanted := Laws.shaped(Laws.gameplay(),{"life":-60,"flow":40})
	check((await ask(wanted,0)).get("accepted",false),"a law is taken at once")
	check(Laws.differences(law(),wanted).is_empty() and generation() == first and str(wave().water_quantity) == water,"it runs in the same World with the same Water")
	# A paused World does not ramp. One step moves one tick of it.
	check((await ask(Laws.gameplay(),30)).get("accepted",false) and left() == 30,"a ramp waits while paused: %d" % left())
	for i: int in 20: await process_frame
	check(left() == 30 and Laws.differences(law(),wanted).is_empty(),"nothing moved in 20 frames")
	if not await step(): return
	check(left() == 29,"one step moves one tick: %d left" % left())
	if not await play(35): return
	check(left() == 0 and law() == shipped,"the ramp ends exactly at the law asked for")
	check(str(wave().water_quantity) == water and generation() == first,"still the same World and Water")
	# A new ramp replaces the old one.
	check((await ask(wanted,300)).get("accepted",false),"a long ramp")
	if not await play(10): return
	check((await ask(shipped,0)).get("accepted",false) and left() == 0 and law() == shipped,"a change at once ends it")
	var refused := func(change: Dictionary, ticks: int, says: String) -> void:
		var options := shipped.duplicate()
		options.merge(change,true)
		var answer := await ask(options,ticks)
		check(not answer.get("accepted",true) and str(answer.get("refusal","")).contains(says),"refused with a reason (%s): %s" % [says,answer.get("refusal","")])
		check(law() == shipped and left() == 0,"and nothing changed")
	await refused.call({"workbench_wave_gain":100000},0,"gains outside")
	await refused.call({"workbench_wave_gain":100000},60,"gains outside")
	await refused.call({"workbench_wave_gain":1.5},0,"integer")
	await refused.call({"workbench_wave_hybrid":true},60,"Hybrid")
	await refused.call({"workbench_ballistic":false},0,"Ballistic Water")
	await refused.call({"workbench_wave_flow":false},0,"Wave Flow on or off")
	var nameless := await ask({"workbench_wave_gain":40},0)
	check(str(nameless.get("refusal","")).contains("names every option"),"half a law is refused: %s" % nameless.get("refusal",""))

func the_page_previews_and_keeps() -> void:
	wb.water_lab.open()
	wb.water_lab.select_tab(5)
	for i: int in 5: await process_frame
	check(wb.water_lab.on_character() and page.page.is_visible_in_tree(),"Character opens")
	page.poll()
	check(page._id(page.profile) == "exact" and not page._touched,"the page names what runs: "+page.profile.text)
	var shipped := law()
	var options: Dictionary = host.workbench_water_options.duplicate(true)
	var setup: Dictionary = host.microscenario_liquid_setup.duplicate(true)
	page.sliders.spray.value = 50
	page.sliders.glug.value = 30
	for i: int in 5: await process_frame
	check(law() == shipped and host.workbench_water_options == options,"moving a slider changes nothing by itself")
	check(page.changed.text.contains("Parcels / tick 128") and page.changed.text.contains("#"+page.AMBER),"it lists what would move: "+page.changed.text)
	page.ramp.value = 0
	page.preview.button_pressed = true
	if not await until(func() -> bool: return Laws.differences(law(),page.wanted()).is_empty(),"preview runs"): return
	check(host.workbench_water_options == options and host.microscenario_liquid_setup == setup,"a preview stages and stores nothing")
	page.sliders.spray.value = 80
	if not await until(func() -> bool: return Laws.differences(law(),page.wanted()).is_empty() and law() != shipped,"preview follows the slider"): return
	if not await play(15): return
	page.preview.button_pressed = false
	if not await until(func() -> bool: return page._asked == 0 and law() == shipped,"preview is put back"): return
	check(page._before.is_empty() and host.workbench_water_options == options,"exactly, and nothing was kept")
	check(int(page.sliders.spray.value) == 80,"the page remembers what it asked for, to compare again")
	# Apply keeps it, over a ramp, for panels and Restore start alike.
	page.ramp.value = 20
	page._touch()
	page.sliders.spray.value = -40
	var wanted: Dictionary = page.wanted().duplicate()
	check(page.keep(),"Apply is taken")
	if not await until(func() -> bool: return page._asked == 0,"Apply is answered"): return
	if not await play(30): return
	check(Laws.differences(law(),wanted).is_empty(),"the kept law runs")
	check(Laws.differences(staged(),wanted).is_empty(),"the other tabs stage it")
	wb.water_spray.refresh(host.tower_context)
	check(not str(wb.water_spray._wave_status.text).contains("STAGED"),"and report no difference: "+str(wb.water_spray._wave_status.text).get_slice("\n",0))
	var before := generation()
	check(wb.restore_start(),"Restore start / "+str(wb.message))
	if not await until(func() -> bool: return settled() and generation() != before and not law().is_empty(),"the start comes back"): return
	check(Laws.differences(law(),wanted).is_empty(),"Restore start keeps the kept law: %s" % [Laws.differences(law(),wanted)])
	# Another Water law needs a rebuild, and the page says so before it is pressed.
	for i: int in page.profile.item_count: if page.profile.get_item_metadata(i) == "hybrid": page.profile.select(i)
	page._touch()
	check(page.apply_button.text == "Rebuild" and page.preview.disabled,"Hybrid asks for a rebuild")
	before = generation()
	check(page.keep(),"rebuild / "+str(wb.message))
	if not await until(func() -> bool: return settled() and generation() != before and int(wave().get("hybrid",{}).get("enabled",0)) == 1,"Hybrid runs"): return
	check(Laws.differences(law(),Laws.law("hybrid",{})).is_empty(),"and it is the #1015 law")
	wb.water_spray.stage_water_profile(5)
	check(wb.apply_liquids(),"back to the shipped law / "+str(wb.message))
	await until(func() -> bool: return settled() and Laws.differences(law(),Laws.gameplay()).is_empty(),"the shipped law runs again")

func an_authored_start_stays_as_it_was() -> void:
	if not await scene("lip-006"): return
	var label := "water-character-%d" % OS.get_process_id()
	wb._name.text = label
	check(wb.save_setup(),"save / "+str(wb.message))
	await until(settled,"saved")
	var path: String = Setup._path(label)
	var bytes := FileAccess.get_file_as_bytes(path)
	check(not bytes.is_empty() and not bytes.get_string_from_utf8().contains("workbench_wave"),"a saved start holds no Wave law")
	var quiet := Laws.law("quiet",{})
	check((await ask(quiet,0)).get("accepted",false),"Quiet pools runs")
	host.adopt_wave_law(quiet)
	check(FileAccess.get_file_as_bytes(path) == bytes,"the file is untouched")
	check(wb.save_setup(),"save again / "+str(wb.message))
	await until(settled,"saved again")
	check(FileAccess.get_file_as_bytes(path) == bytes,"saving under another law writes the same start")
	var before := generation()
	check(wb.load_setup(),"reopen / "+str(wb.message))
	if not await until(func() -> bool: return settled() and generation() != before and not law().is_empty(),"reopened"): return
	check(Laws.differences(law(),quiet).is_empty(),"and it opens under this session's law: %s" % [Laws.differences(law(),quiet)])
	host.adopt_wave_law(Laws.gameplay())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func distance_detail() -> void:
	if not await scene("vast-007"): return
	wb.set_camera(0)
	wb._set_view(Vector2.ZERO,Vector2i(640,360))
	check(not host.simulation_worker._world.wave_detail() and int(wave().detail.coarse)+int(wave().detail.far) == 0,"detail is off")
	var detailed := Laws.changed(Laws.gameplay(),{"workbench_wave_lod":1,"workbench_wave_lod_near":256,"workbench_wave_lod_far":1024,"workbench_wave_lod_hold":10})
	check((await ask(detailed,0)).get("accepted",false),"detail turns on")
	var water := str(wave().water_quantity)
	if not await play(60): return
	var tiers: Dictionary = wave().detail
	check(int(tiers.near) > 0 and int(tiers.coarse) > 0 and int(tiers.far) > 0,"all three laws are at work: %s" % tiers)
	check(str(wave().water_quantity) == water and int(tiers.lost_units) == 0,"no Water is lost")
	page.follow(page._running if not page._running.is_empty() else detailed)
	wb.water_lab.select_tab(5)
	for i: int in 5: await process_frame
	check(page.detail.button_pressed and int(page.near.value) == 256,"the page shows the applied distances")
	page.show_tiers.button_pressed = true
	if not await until(func() -> bool: return not host.wave_law_state().tiers.is_empty(),"tiers arrive"): return
	var list: PackedInt32Array = host.wave_law_state().tiers
	var counted := [0,0,0]
	for at: int in range(0,list.size(),3): counted[list[at+2]] += 1
	check(list.size()%3 == 0 and counted[0] > 0 and counted[2] > 0,"chunks are listed by tier %s" % [counted])
	for i: int in 3: await process_frame
	check(is_instance_valid(page._tiers) and page._tiers.visible and page._tiers.map_rect().has_area(),"the map of tiers is drawn")
	page.show_tiers.button_pressed = false
	for i: int in 2: await process_frame
	check(not page._tiers.visible,"and gone again")
	var lossy := detailed.duplicate()
	lossy.merge({"workbench_wave_lod_crumb":8,"workbench_wave_lod_crumb_limit":1000},true)
	check((await ask(lossy,0)).get("accepted",false),"drops may be lost")
	var all := int(water)
	if not await play(120): return
	var lost := all-int(str(wave().water_quantity))
	check(lost == int(wave().detail.lost_units) and lost <= all/1000,"what is lost is counted and stays under the limit: %d of %d" % [lost,all])
	check((await ask(Laws.gameplay(),0)).get("accepted",false) and Laws.differences(law(),Laws.gameplay()).is_empty(),"detail turns off")

func lab_scenes() -> void:
	for entry: Dictionary in Scenes.SCENES:
		if not await scene(entry.id): continue
		var water := str(wave().water_quantity)
		if not await play(30): continue
		check(bool(wave().healthy) and int(water) > 0 and str(wave().water_quantity) == water,entry.id+" runs and keeps its Water")

func run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	host = current_scene
	wb = host.shared_workbench
	page = wb.water_character
	if await until(func() -> bool: return settled() and not law().is_empty(),"Workbench"):
		for key: String in host.WAVE_SPOKEN+host.WAVE_SPILL_SPOKEN:
			check(not host.workbench_water_options.has(key) and not host.microscenario_liquid_setup.has(key),"nobody set "+key)
		laws_are_data()
		for part: Callable in [a_running_world_changes,the_page_previews_and_keeps,an_authored_start_stays_as_it_was,distance_detail,lab_scenes]:
			var began := Time.get_ticks_msec()
			await part.call()
			print("%s: %d checks so far, %.1f s" % [part.get_method(),checks,(Time.get_ticks_msec()-began)/1000.0])
	host.queue_free()
	await process_frame
	await process_frame
	print("WATER_CHARACTER_RESULT ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
