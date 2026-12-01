extends RefCounted

# Authored cell/second motorboat; the native hydromechanical response remains
# generic and opt-in. These values do not assert an SI calibration.
const ID: StringName = &"pixelboat_motor"
const IDS: Array[StringName] = [ID]
const FORCE: float = 220.0
const MASS: float = 3.5


static func boat_defaults() -> Dictionary:
	return {"thrust_multiplier":1.0, "throttle_slew":2.4}


static func hydro_defaults() -> Dictionary:
	return {"density":0.02, "drag":1.0, "slam":1.0}


static func _range(value: Variant, low: float, high: float) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and float(value)>=low and float(value)<=high


static func validate_boat(value: Variant) -> String:
	if not value is Dictionary or value.size()!=2 or not value.has_all(["thrust_multiplier","throttle_slew"]):
		return "Boat tuning requires thrust multiplier and throttle response."
	if not _range(value.thrust_multiplier,0.0,3.0) or not _range(value.throttle_slew,0.25,10.0):
		return "Boat thrust must be 0–3 and throttle response 0.25–10 per second."
	return ""


static func validate_hydro(value: Variant) -> String:
	if not value is Dictionary or value.size()!=3 or not value.has_all(["density","drag","slam"]):
		return "Water-body tuning requires density, drag and entry resistance."
	if not _range(value.density,0.002,0.08) or not _range(value.drag,0.0,4.0) or not _range(value.slam,0.0,4.0):
		return "Water density must be 0.002–0.08; drag and entry resistance must be 0–4."
	return ""


static func controls() -> String:
	return "W / Up / Space: forward thrust. S / Down: reverse. A/D or Left/Right: rotate. Shift: thrust boost (1.5x). Q/E: optional propulsor trim (±12°). Release: coast. Airborne steering torque is allowed; airborne thrust is not."


static func definition() -> Dictionary:
	# Nonoverlapping rectangles form the actual stepped keel, stern and rising
	# bow. Recenter the complete rigid shape about its uniform-density centroid;
	# the visual and native/Rapier collider share these exact rectangles.
	var rectangles: Array[Dictionary] = [
		{"center":Vector2(-21,0),"size":Vector2(6,8)},
		{"center":Vector2(-14,0),"size":Vector2(8,12)},
		{"center":Vector2(0,0),"size":Vector2(20,12)},
		{"center":Vector2(13,-1),"size":Vector2(6,10)},
		{"center":Vector2(18.5,-2.5),"size":Vector2(5,7)},
		{"center":Vector2(23,-4),"size":Vector2(4,4)},
	]
	var area: float = 0.0
	var centroid := Vector2.ZERO
	for rectangle: Dictionary in rectangles:
		var weight: float = rectangle.size.x*rectangle.size.y
		area+=weight
		centroid+=rectangle.center*weight
	centroid/=area
	var inertia: float = 0.0
	var bounds := Rect2()
	for index: int in range(rectangles.size()):
		var rectangle: Dictionary = rectangles[index]
		rectangle.center-=centroid
		var weight: float = MASS*rectangle.size.x*rectangle.size.y/area
		inertia+=weight*(rectangle.size.length_squared()/12.0+rectangle.center.length_squared())
		var rect := Rect2(rectangle.center-rectangle.size*0.5,rectangle.size)
		bounds=rect if index==0 else bounds.merge(rect)
	var mount: Vector2 = Vector2(-26,4)-centroid
	var colour := Color(0.96,0.38,0.16)
	return {"id":ID,"name":"Inlet Runner","set":&"setBoats","theme":"Pixelboats",
		"version":1,"representation":"articulated-rapier","experimental":true,
		"description":"Compact stepped-hull motorboat with distributed flotation, stern propulsion and free pitching. Pilot the actual simulated water.",
		"color":colour,"channels":["movement","effort","trim","primary","secondary"],
		"controller_id":"pixelboats/body-axis-torque/v2","equipment_preparation":"none","equipment_managed":true,
		"hydromechanics":hydro_defaults(),"boat":boat_defaults(),"propulsor_mount":mount,
		"parts":[{"id":"hull","offset":Vector2.ZERO,"size":bounds.size,"mass":MASS,
			"inertia":inertia,"angle":0.0,"shape":"rectangle_union","collision_rects":rectangles,
			"friction":0.42,"bounce":0.0,"role":"hull","color":colour}],
		"joints":[],"mounts":[],"part_count":1,
		"profile":{"movement":"boat","gravity":156.0,"air_drag":0.015,"angular_drag":0.015,"fleet_markings":"pixelboat"},
		"script":{"kind":"neutral_conformance"},"bounds":bounds,"body_size":bounds.size,
		"spawn_floor_clearance":bounds.end.y+2.0,"spawn_radius":maxf(bounds.position.length(),bounds.end.length())+2.0,
		"controls":controls(),"limitations":[
			"Solid displaced-volume hull: cockpit markings do not supply a flooding compartment or trapped-air pressure.",
			"Native waterline reconstruction and surface resistance are bounded approximations in cell units; exact momentum conservation is not claimed.",
			"No self-righting torque, direct velocity controller, passengers or structural destruction."]}
