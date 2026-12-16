extends SceneTree
const Current = preload("res://scripts/pixelflyers/flight_model.gd")
const Legacy = preload("res://scripts/pixelflyers/legacy_flight_model.gd")
var checked := 0
var mismatches: Array[String] = []
func _initialize() -> void:
	for model: String in Legacy.MODELS:
		var old = Legacy.new()
		var new = Current.new()
		var profile: Dictionary = Legacy.default_profile(model)
		if not old.configure(profile) or not new.configure(profile):
			mismatches.append("configuration: "+model)
			continue
		for step: int in range(1500):
			var pose := {"position":Vector2(100.0+step*0.2,400.0),"velocity":Vector2(30.0+step%193,-25.0+step%51),"angle":-0.5+float(step%100)/100.0,"angular_velocity":float(step%13-6)*0.17,"mass":2.0,"inertia":200.0,"center_of_mass":Vector2(1.5,-0.2)}
			var controls := {"thrust":float(step%70)/70.0,"torque":float(step%41-20)/20.0,"pump":step%19==0,"brace":step%11==0,"flaps":step%23<3,"airbrake":step%31<2,"boost":step%107<5,"assistance":Legacy.ASSISTANCE[(step/250) as int]}
			var air := {"valid":true,"density":0.5+float(step%61)/122.0,"wind":Vector2(float(step%29-14),float(step%17-8))}
			var before: Dictionary = old.advance(pose,controls,air,1.0/60.0)
			var after: Dictionary = new.advance(pose,controls,air,1.0/60.0)
			before.erase("aerodynamic_usec")
			after.erase("aerodynamic_usec")
			after.erase("manual_control_scale")
			checked+=1
			if before!=after:
				mismatches.append(model+"/"+str(step))
				if mismatches.size()==8: break
	print("POST976_LEGACY_FLIGHT="+JSON.stringify({"passed":mismatches.is_empty(),"comparisons":checked,"mismatches":mismatches,"scope":"same-process force receipts with legacy profiles and all assistance modes; excludes timing and newly exposed zero-default control scale","engine":Engine.get_version_info().string}))
	quit(0 if mismatches.is_empty() else 1)
