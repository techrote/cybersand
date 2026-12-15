extends RefCounted

# Authored cell/second motorboat; the native hydromechanical response remains
# generic and opt-in. These values do not assert an SI calibration.
const ID: StringName = &"pixelboat_motor"
const IDS: Array[StringName] = [ID, &"pixelboat_skiff", &"pixelboat_barge", &"pixelboat_hydrocraft", &"pixelboat_flood_test", &"pixelboat_rescue", &"pixelboat_tug", &"pixelboat_survey", &"pixelboat_platform"]
const FORCE: float = 220.0
const MASS: float = 3.5
const NUMERIC_LIMITS := {
	"thrust_multiplier":Vector2(0,3),
	"throttle_slew":Vector2(0.25,10),
	"steering_torque":Vector2(0,12000),
	"pump_multiplier":Vector2(1,4),
	"unweight_multiplier":Vector2(0.1,1),
	"gravity_ramp":Vector2(0.1,30),
	"base_gravity_multiplier":Vector2(0.1,4),
	"angular_damping":Vector2(0,4),
	"anchor_offset_x":Vector2(-24,24),
	"anchor_offset_y":Vector2(-12,12),
	"brace_damping":Vector2(0,12),
	"kick_impulse":Vector2(0,200),
	"kick_cooldown":Vector2(0.1,10),
	"ballast":Vector2(0,12),
	"trim":Vector2(-1,1),
	"thrust_pitch":Vector2(0,4),
	"tether_length":Vector2(4,300),
	"tether_slack":Vector2(0,100),
	"tether_stiffness":Vector2(1,1200),
	"tether_damping":Vector2(0,150),
	"tether_max_force":Vector2(50,12000),
	"break_threshold":Vector2(0,20000),
	"drogue_drag":Vector2(0,60),
	"reel_speed":Vector2(1,80),
	"initial_breach_a":Vector2(0,1),
	"initial_breach_b":Vector2(0,1),
	"initial_breach_a_x":Vector2(-64,64),
	"initial_breach_a_y":Vector2(-64,64),
	"initial_breach_b_x":Vector2(-64,64),
	"initial_breach_b_y":Vector2(-64,64),
	"initial_tank_fill":Vector2(0,1),
	"initial_tank_trim":Vector2(-1,1),
	"shaft_power":Vector2(0,250000)
}


static func boat_defaults() -> Dictionary:
	return {"thrust_multiplier":1.0,"throttle_slew":2.4,"steering_torque":3200.0,
		"pump_multiplier":2.5,"unweight_multiplier":0.2,"gravity_ramp":10.0,
		"base_gravity_multiplier":1.0,"angular_damping":0.04,"anchor_offset_x":0.0,"anchor_offset_y":0.0,
		"brace_damping":3.5,"kick_impulse":42.0,"kick_cooldown":0.8,"ballast":0.0,"trim":0.0,
		"anchor_mode":"laboratory","tether_length":36.0,"tether_slack":4.0,"tether_stiffness":180.0,
		"tether_damping":28.0,"tether_max_force":3500.0,"break_threshold":5000.0,"drogue_drag":8.0,"reel_speed":24.0}


static func hydro_defaults(id: StringName = ID) -> Dictionary:
	var value := {"density":0.02, "drag":1.0, "slam":1.0}
	# New rescue hull only. All five predecessor definitions and equipment
	# retain the original hydro coefficient set.
	if id==&"pixelboat_rescue": value["planing"]=0.65
	return value


static func _range(value: Variant, low: float, high: float) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and float(value)>=low and float(value)<=high


static func validate_boat(value: Variant) -> String:
	if not value is Dictionary or not value.has_all(["thrust_multiplier","throttle_slew"]):
		return "Boat tuning requires thrust multiplier and throttle response."
	for key: Variant in value:
		if key=="anchor_mode":
			if value[key] not in ["laboratory","physical"]: return "Unknown anchor mode."
		elif key=="level_trim":
			if not value[key] is bool: return "Tank level trim must be an explicit switch."
		elif not NUMERIC_LIMITS.has(key): return "Unknown boat tuning field: "+str(key)
		elif not _range(value[key],NUMERIC_LIMITS[key].x,NUMERIC_LIMITS[key].y): return "Boat parameter outside bounded range: "+str(key)
	return ""

static func resolved_tuning(value: Dictionary) -> Dictionary:
	if not validate_boat(value).is_empty(): return {}
	var result:=boat_defaults()
	result.merge(value,true)
	return result


static func validate_hydro(value: Variant) -> String:
	if not value is Dictionary or not value.has_all(["density","drag","slam"]):
		return "Water-body tuning requires density, drag and entry resistance."
	if value.size()!=3+int(value.has("planing"))+int(value.has("model")):
		return "Unknown Water-body tuning field."
	if not _range(value.density,0.002,0.08) or not _range(value.drag,0.0,4.0) or not _range(value.slam,0.0,4.0):
		return "Water density must be 0.002–0.08; drag and entry resistance must be 0–4."
	if value.has("planing") and not _range(value.planing,0.0,1.0): return "Planing correction must be 0–1."
	if value.has("model") and (not value.model is String or value.model not in ["wet-surface-v1","maritime-v2"]): return "Unknown hydromechanical model."
	return ""


static func controls() -> String:
	return "W/Up thrust; S/Down reverse; A/D/Left/Right pitch torque. Ctrl Pump; Space Unweight; both neutral. Shift Brace; F Kick; X anchor; B ballast; Q/E trim; G drop payload; C drogue; V bilge. Thrust requires actual Water."

static func vessel_parameters(id: StringName = ID) -> Dictionary:
	match id:
		&"pixelboat_skiff": return {"name":"Light Skiff","scale":Vector2(0.8,0.85),"mass":2.2,"thrust":190.0,"torque":1600.0,"ballast_capacity":3.0,"colour":Color(0.94,0.77,0.28)}
		&"pixelboat_barge": return {"name":"Heavy Barge","scale":Vector2(1.4,1.25),"mass":7.2,"thrust":350.0,"torque":5500.0,"ballast_capacity":10.0,"colour":Color(0.42,0.64,0.69)}
		&"pixelboat_hydrocraft": return {"name":"Experimental Hydrocraft","scale":Vector2(1.0,0.8),"mass":2.8,"thrust":390.0,"torque":3200.0,"ballast_capacity":4.0,"colour":Color(0.78,0.39,0.92)}
		&"pixelboat_flood_test": return {"name":"Flooding Test Vessel","scale":Vector2.ONE,"mass":5.8,"thrust":250.0,"torque":3400.0,"ballast_capacity":6.0,"colour":Color(0.37,0.83,0.64)}
		&"pixelboat_rescue": return {"name":"Coastal Rescue Runner","scale":Vector2(1.05,0.82),"mass":3.0,"thrust":430.0,"torque":3900.0,"ballast_capacity":3.0,"colour":Color(1.0,0.27,0.12)}
		&"pixelboat_tug": return {"name":"Harbour Tug","scale":Vector2(0.92,1.35),"mass":6.2,"thrust":480.0,"torque":6400.0,"ballast_capacity":7.0,"colour":Color(0.93,0.63,0.18)}
		&"pixelboat_survey": return {"name":"Shallow Survey Launch","scale":Vector2(1.12,0.65),"mass":2.4,"thrust":210.0,"torque":2100.0,"ballast_capacity":2.0,"colour":Color(0.22,0.82,0.78)}
		&"pixelboat_platform": return {"name":"Floating Engineering Platform","scale":Vector2(1.65,1.15),"mass":8.5,"thrust":310.0,"torque":5700.0,"ballast_capacity":12.0,"colour":Color(0.64,0.70,0.35)}
		_: return {"name":"Workboat / Inlet Runner","scale":Vector2.ONE,"mass":MASS,"thrust":FORCE,"torque":3200.0,"ballast_capacity":6.0,"colour":Color(0.96,0.38,0.16)}


static func definition(id: StringName = ID) -> Dictionary:
	if id not in IDS: return {}
	var vessel:=vessel_parameters(id)
	var scale: Vector2=vessel.scale
	var hull_mass: float=vessel.mass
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
		rectangle.center*=scale
		rectangle.size*=scale
		var weight: float = rectangle.size.x*rectangle.size.y
		area+=weight
		centroid+=rectangle.center*weight
	centroid/=area
	var inertia: float = 0.0
	var bounds := Rect2()
	for index: int in range(rectangles.size()):
		var rectangle: Dictionary = rectangles[index]
		rectangle.center-=centroid
		var weight: float = hull_mass*rectangle.size.x*rectangle.size.y/area
		inertia+=weight*(rectangle.size.length_squared()/12.0+rectangle.center.length_squared())
		var rect := Rect2(rectangle.center-rectangle.size*0.5,rectangle.size)
		bounds=rect if index==0 else bounds.merge(rect)
	# A submerged outboard foot retains Water contact with carried bow gear.
	# Its native wetness still gates all normal thrust; this adds no air thrust.
	var mount: Vector2 = Vector2(-26,8)*scale-centroid
	var colour: Color=vessel.colour
	var hull_bounds:=bounds
	var parts: Array[Dictionary]=[{"id":"hull","offset":Vector2.ZERO,"size":bounds.size,"mass":hull_mass,"inertia":inertia,
		"angle":0.0,"shape":"rectangle_union","collision_rects":rectangles,"friction":0.42,"bounce":0.0,"role":"hull","color":colour}]
	var joints: Array[Dictionary]=[]
	var cargo: Array[Dictionary]=[
		{"id":"payload_stern","role":"boat_payload","offset":Vector2(-9,10),"size":Vector2(4,4),"mass":0.5,"color":Color(0.64,0.52,0.37)},
		{"id":"payload_bow","role":"boat_payload","offset":Vector2(7,10),"size":Vector2(4,4),"mass":0.5,"color":Color(0.64,0.52,0.37)},
		{"id":"physical_anchor","role":"boat_anchor","offset":Vector2(29,2),"size":Vector2(3,4),"mass":0.75,"color":Color(0.48,0.51,0.55)},
		{"id":"drogue","role":"boat_drogue","offset":Vector2(-29,2),"size":Vector2(4,4),"mass":0.12,"color":Color(0.93,0.84,0.51)}]
	for equipment: Dictionary in cargo:
		equipment.offset=Vector2(equipment.offset)*scale-centroid
		equipment["angle"]=0.0
		equipment["friction"]=0.75
		equipment["bounce"]=0.0
		var index: int=parts.size()
		parts.append(equipment)
		bounds=bounds.merge(Rect2(equipment.offset-equipment.size*0.5,equipment.size))
		for side: float in [-1.0,1.0]:
			joints.append({"id":str(equipment.id)+("_a" if side<0 else "_b"),"type":"rotary","a":0,"b":index,
				"anchor":Vector2(equipment.offset)+Vector2(side*1.2,0),"softness":0.0,"max_force":5000.0,"limits_enabled":false})
	var tuning:=boat_defaults()
	tuning.steering_torque=float(vessel.torque)
	return {"id":id,"name":vessel.name,"set":&"setBoats","theme":"Pixelboats",
		"version":2,"representation":"articulated-rapier","experimental":true,
		"description":"Compact stepped-hull motorboat with distributed flotation, stern propulsion and free pitching. Pilot the actual simulated water.",
		"color":colour,"channels":["movement","effort","trim","boat"],
		"controller_id":"pixelboats/hydromechanics/v3","equipment_preparation":"none","equipment_managed":true,
		"hydromechanics":hydro_defaults(id),"boat":tuning,"boat_thrust":float(vessel.thrust),"propulsor_mount":mount,
		"boat_equipment":{"anchor_attachment":Vector2(17,-3)*scale-centroid,"drogue_attachment":Vector2(-23,-2)*scale-centroid,
			"ballast_capacity":float(vessel.ballast_capacity),"ballast_travel":11.0*scale.x,"ballast_height":2.0*scale.y,"hull_bounds":hull_bounds},
		"parts":parts,"joints":joints,"mounts":[],"part_count":parts.size(),
		"profile":{"movement":"boat","gravity":156.0,"air_drag":0.015,"angular_drag":0.04,"fleet_markings":"pixelboat"},
		"script":{"kind":"neutral_conformance"},"bounds":bounds,"body_size":bounds.size,
		"spawn_floor_clearance":bounds.end.y+2.0,"spawn_radius":maxf(bounds.position.length(),bounds.end.length())+2.0,
		"controls":controls(),"limitations":[
			"Bounded vessel-local Water compartments exchange real material; no trapped-air pressure model.",
			"Native waterline reconstruction and surface resistance are bounded approximations in cell units; exact momentum conservation is not claimed.",
			"Two-dimensional pitch mechanics; finite physical payload and equipment. No passengers or structural destruction."]}
