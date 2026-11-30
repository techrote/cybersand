extends SceneTree

# Apparatus validation only. Force results come from the production flight model;
# these fixed observations do not qualify trajectories or Rapier integration.
const Lab = preload("res://scripts/pixelflyers/lab_experiments.gd")
const Flight = preload("res://scripts/pixelflyers/flight_model.gd")
const Atmosphere = preload("res://scripts/pixelflyers/atmosphere.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks+=1
	if not value:
		failures+=1
		push_error("PIXELFLYERS_LAB: "+label)

func run() -> void:
	var field := Atmosphere.new()
	var model := Flight.new()
	check(model.configure(Flight.default_profile("surfaces")),"production aerodynamic model configured")
	var motion := {"position":Vector2(100,100),"velocity":Vector2(100,0),"angle":0.0,
		"angular_velocity":0.0,"mass":2.0,"inertia":100.0,"center_of_mass":Vector2.ZERO}
	for id: String in Lab.IDS:
		var definition := Lab.definition(id)
		check(not definition.is_empty(),"preset definition "+id)
		check(field.configure(Atmosphere.preset(definition.weather)),"preset atmospheric field "+id)
		for tick: int in [0,60,119,120,149,150,179,180,209,210,239,240,299,300,359,360,449,450,599]:
			var controls := Lab.controls_at(id,tick)
			var result := model.advance(motion,controls,field.sample(motion.position,float(tick)/60.0),1.0/60.0)
			check(result.get("valid",false),"preset uses actual admitted flight input "+id+"/"+str(tick)+" "+str(result.get("reason","")))
			for event: Dictionary in Lab.events_at(id,tick): check(event.tick==tick,"event dispatch is exact semantic tick")
	check(Lab.events_at("material_release",120).size()==1 and Lab.events_at("material_release",121).is_empty(),"payload event cannot repeat outside its declared tick")
	var recorder := Lab.new()
	check(recorder.begin("thrust_response",{"source":"test","runtime":"actual flight helper"}),"bounded session recorder starts")
	for tick: int in range(1400):
		motion.position = Vector2(100.0+float(tick)*0.01,100)
		motion.velocity = Vector2(100.0+float(tick)*0.01,0)
		var result := model.advance(motion,Lab.controls_at("thrust_response",tick),field.sample(motion.position,float(tick)/60.0),1.0/60.0)
		check(recorder.record(tick,1.0/60.0,motion,result,{}, {},{"step_usec":12.0}),"bounded observed sample accepted")
	var summary := recorder.summary()
	var retained := recorder.samples()
	check(summary.samples_recorded==1400 and summary.samples_retained==1024 and retained.size()==1024,"history ring does not grow after capacity")
	check(retained[0].tick==376 and retained[-1].tick==1399,"bounded history preserves chronological order")
	check(not retained[-1].has("body_count") and not retained[-1].has("memory_bytes"),"unavailable telemetry is absent rather than fabricated")
	check(not recorder.record(1399,1.0/60.0,motion) and not recorder.record(1300,1.0/60.0,motion),"duplicate and stale semantic samples refused")
	motion.velocity = Vector2(INF,0)
	check(not recorder.record(1400,1.0/60.0,motion),"nonfinite kinematics refused")
	retained[0].tick = -1
	check(recorder.samples()[0].tick==376,"published history is an owned copy")
	var path := "user://pixelflyers-lab-apparatus-test.json"
	check(recorder.export_json(path).is_empty(),"explicit bounded JSON export")
	var loaded: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(loaded is Dictionary and loaded.samples.size()==1024 and loaded.refused_samples==3,"export readback matches observations")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var extreme := Lab.new()
	check(extreme.begin("thrust_response"),"extreme finite observation session")
	motion.velocity = Vector2(1.0e30,-1.0e30)
	check(extreme.record(0,1.0/60.0,motion,{"drag":Vector2(-1.0e30,1.0e30)}),"finite large observations remain admitted")
	var extreme_row: Dictionary = extreme.samples()[0]
	check(is_finite(float(extreme_row.speed)) and is_finite(float(extreme_row.drag_magnitude)),"derived norms do not overflow Vector2 precision")
	print("PIXELFLYERS_LAB_RESULT "+JSON.stringify({"checks":checks,"failures":failures,"presets":Lab.IDS.size(),"samples":summary.samples_recorded,"retained":summary.samples_retained,
		"scope":"Input and observation apparatus; trajectory qualification belongs to actual Rapier runtime."}))
	quit(1 if failures>0 else 0)
