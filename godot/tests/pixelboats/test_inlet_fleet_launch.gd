extends "res://tests/test_pixelboats_workbench.gd"

# Start with -- --pixelboats --boat-harbour --boat-hull=pixelboat_motor.
# Use a separate profile. This follows the real launch, owner, worker, pilot
# and retained-world paths. The headless harness only supplies window focus.
const Inlet = preload("res://scripts/pixelboat_inlet.gd")
var trial := OS.get_environment("CYBERSAND_BOAT_TRIAL") == "1"

func expect_hull(model: StringName, feel: String) -> void:
	var boats: Variant = ui.pixelboats
	var actor: Dictionary = ui.actor(ui.applied,boats._first_boat())
	var actual: Dictionary = actor.options
	var expected := Inlet.options(feel,model,trial)
	check(actor.model == str(model) and actual == expected,"applied fresh selection "+str(model)+" / "+feel)
	check(host.tower_context.wave_flow.parameters.body_push_by_mass == (0 if trial else 1),"Wave push acknowledged")
	boats.open()
	check(is_equal_approx(boats.heave_calm.value,float(actual.get("flotation_damping",0.0))) and \
		is_equal_approx(boats.pitch_calm.value,float(actual.get("flotation_pitch_damping",0.0))) and \
		is_equal_approx(boats.bow_rise.value,float(actual.boat.get("thrust_pitch",1.0))) and \
		is_equal_approx(boats.response.value,float(actual.boat.throttle_slew)) and \
		is_equal_approx(boats.thrust.value,float(actual.boat.thrust_multiplier)),"ordinary controls read back "+str(model))
	boats.close()

func examine() -> void:
	if not check(ui.applied.pixelboats.scene == "flotation" and ui.applied.extent == [768,512] and \
		host.paused and not ui.pixelboats.pending(),"harbour launch settled, paused and acknowledged"): return
	expect_hull(Boat.ID,"balanced")
	var boats: Variant = ui.pixelboats
	if not check(boats.change_feel("loaded"),"change feel") or not await until(installed,"Loaded acknowledged"): return
	expect_hull(Boat.ID,"loaded")
	for model: StringName in [&"pixelboat_survey",&"pixelboat_hydrocraft",&"pixelboat_flood_test",&"pixelboat_rescue",&"pixelboat_platform"]:
		if not check(boats.load_scene("flotation",{},Vector2i(768,512),model),"replace hull") or not await until(installed,str(model)+" acknowledged"): return
		expect_hull(model,"balanced")
	_sampling = true
	if not check(ui.toggle_pause(),"play Platform") or not await phase("dock",360): return
	key(KEY_W,true)
	if not await phase("thrust",150): return
	key(KEY_W,false)
	key(KEY_S,true)
	if not await phase("counter-thrust",240): return
	key(KEY_S,false)
	check(Vector2(phases[1].end.position).x > Vector2(phases[1].begin.position).x + 10 and \
		Vector2(phases[2].end.linear_velocity).x < 0.0,"physical keyboard thrust and reversal")
	check(ui.toggle_pause(),"pause before tuning")
	_sampling = false
	boats.open()
	boats.heave_calm.value = 0.40
	if not check(boats.apply_hull_fields(),"custom hull edit") or not await until(installed,"edit accepted"): return
	check(is_equal_approx(ui.actor(ui.applied,boats._first_boat()).options.get("flotation_damping",0.0),0.40),"manual tuning remains authoritative")
	boats.close()
	if not check(boats.load_scene("neutral_flotation"),"original control") or not await until(installed,"control acknowledged"): return
	var control: Dictionary = ui.actor(ui.applied,boats._first_boat()).options
	check(not control.has("flotation_damping") and not control.boat.has("thrust_pitch") and \
		not bool(host.tower_context.get("wave_flow",{}).get("enabled",true)),"neutral control still original")

func run() -> void:
	check(Inlet.launch(PackedStringArray(["--pixelboats","--pixelboats-expedition","archipelago"]),true).is_empty(),"expedition isolated")
	check(Inlet.launch(PackedStringArray(["--workbench"]),true).is_empty(),"generic launcher isolated")
	check(Inlet.launch(PackedStringArray(["--pixelboats","--boat-hull=missing"]),trial).has("error"),"unknown hull refused")
	for model: StringName in Boat.IDS:
		check(Inlet.TRIM.has(str(model)) and Boat.validate_boat(Inlet.options("balanced",model,true).boat).is_empty(),"bounded surface tuning "+str(model))
	root.size = Vector2i(1920,1080)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start","inlet")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	if await until(func() -> bool: return host.shared_workbench != null,"Workbench opens"):
		ui = host.shared_workbench
		if await until(installed,"harbour installed"): await examine()
	await finish()
