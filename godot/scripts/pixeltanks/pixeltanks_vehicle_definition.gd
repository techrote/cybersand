class_name CyberPixelTanksVehicleDefinition
extends RefCounted

# PIXELTANKS schema 1. Units are cells, seconds and authored game mass.
# Entries describe real mechanical differences; equipment is constructed by
# PixelTanksEquipment before the shared Rapier bridge is admitted.
const VERSION: int = 1
const IDS: Array[String] = ["scout", "mammoth", "terraformer", "excavator", "atlas", "proteus", "centipede", "amphibian"]
const ENGINEERING_IDS: Array[String] = ["grading_dozer", "front_loader", "precision_excavator", "recovery_crawler"]
const ARCHITECTURES: Array[String] = ["sampled", "suspended_wheels", "linked_tracks", "raycast_virtual"]
const BOUNDS: Dictionary = {
	"chassis_mass": Vector2(0.25, 80.0),
	"section_gap": Vector2(4.0, 16.0),
	"articulation_limit": Vector2(0.1, 1.1),
	"wheel_radius": Vector2(2.0, 12.0),
	"wheel_mass": Vector2(0.05, 4.0),
	"suspension_rest": Vector2(2.0, 20.0),
	"suspension_travel": Vector2(2.0, 24.0),
	"spring_stiffness": Vector2(5.0, 2000.0),
	"spring_damping": Vector2(0.0, 100.0),
	"drive_torque": Vector2(1.0, 16000.0),
	"target_speed": Vector2(2.0, 160.0),
	"track_inertia": Vector2(1.0, 2000.0),
	"traction_stiffness": Vector2(1.0, 100.0),
	"traction": Vector2(0.01, 2.0),
	"gravity": Vector2(1.0, 500.0),
	"ballast_capacity": Vector2(0.0, 40.0),
	"pump_multiplier": Vector2(1.0, 3.0),
	"unweight_multiplier": Vector2(0.05, 1.0),
}

static func ids() -> Array[String]:
	return IDS.duplicate()

static func workshop_ids() -> Array[String]:
	var result: Array[String] = IDS.duplicate()
	result.append_array(ENGINEERING_IDS)
	return result

static func _engineering_entry(id: String) -> Dictionary:
	var result: Dictionary = {}
	match id:
		"grading_dozer":
			result = entry("terraformer","raycast_virtual")
			result.merge({"chassis_size":Vector2(54,14),"chassis_mass":8.5,"spring_stiffness":165.0,
				"spring_damping":23.0,"drive_torque":4000.0,"target_speed":18.0,"drive_slew":21.0,
				"equipment":{"kind":"blade","blade_width":4.0,"blade_height":18.0,"max_torque":32000.0,"tool_radius":6,"tool_limit":24},
				"tint":Color(0.86,0.53,0.19),"description":"Heavy low-speed grading blade and earthmoving chassis"},true)
		"front_loader":
			result = entry("excavator","raycast_virtual",false)
			result.merge({"chassis_size":Vector2(52,14),"chassis_mass":10.5,"spring_stiffness":210.0,
				"spring_damping":29.0,"drive_torque":4200.0,"target_speed":21.0,"drive_slew":22.0,
				"equipment":{"kind":"excavator","outriggers":false,"boom_length":14.0,"stick_length":10.0,
					"bucket_width":12.0,"bucket_height":8.0,"max_torque":32000.0,"tool_radius":5,"tool_limit":24},
				"tint":Color(0.95,0.70,0.35),"description":"Short-reach high-throughput loading bucket; no stabiliser feet"},true)
		"precision_excavator":
			result = entry("excavator","raycast_virtual",false)
			result.merge({"chassis_size":Vector2(36,10),"chassis_mass":5.5,"wheel_radius":4.5,
				"suspension_rest":6.0,"suspension_travel":9.0,"spring_stiffness":115.0,"spring_damping":18.0,
				"drive_torque":2000.0,"target_speed":16.0,"drive_slew":18.0,
				"equipment":{"kind":"excavator","outriggers":true,"boom_length":14.0,"stick_length":12.0,
					"bucket_width":6.0,"bucket_height":5.0,"actuator_speed":0.7,"tool_radius":2,"tool_limit":6},
				"tint":Color(0.74,0.82,0.36),"description":"Compact fine excavation with a smaller physical bucket and metered transfer"},true)
		"recovery_crawler":
			result = entry("atlas","raycast_virtual")
			result.merge({"chassis_size":Vector2(64,16),"chassis_mass":17.0,"spring_stiffness":300.0,
				"spring_damping":35.0,"drive_torque":6000.0,"target_speed":18.0,"drive_slew":20.0,
				"equipment":{"kind":"none","outriggers":true,"tether_max_force":20000.0,"tether_break_force":30000.0,
					"max_support_force":7000.0,"max_support_power":200000.0,"support_speed":10.0},
				"tint":Color(0.68,0.42,0.29),"description":"Ballasted recovery carrier with powered supports and a higher rated finite winch"},true)
	if result.is_empty(): return result
	result["id"] = id
	result["name"] = id.replace("_"," ").to_upper()
	return result

static func entry(id: String, architecture: String = "sampled", owner_refinement: bool = true) -> Dictionary:
	if id in ENGINEERING_IDS:
		return _engineering_entry(id) if architecture == "raycast_virtual" else {}
	if id not in IDS or architecture not in ARCHITECTURES:
		return {}
	var result: Dictionary = {
		"schema_version": VERSION, "id": id, "name": id.to_upper(),
		"track_architecture": architecture, "fidelity": "laboratory" if architecture == "linked_tracks" else "production" if architecture == "sampled" else "advanced",
		"chassis_size": Vector2(40, 10),
		"chassis_mass": 3.0, "wheel_count": 4, "wheel_radius": 4.5,
		"section_count": 1, "section_gap": 8.0, "articulation_limit": 0.65,
		"wheel_mass": 0.28, "suspension_rest": 7.0, "suspension_travel": 10.0,
		"spring_stiffness": 70.0, "spring_damping": 10.0,
		"drive_torque": 1100.0, "target_speed": 46.0, "track_inertia": 32.0,
		"traction_stiffness": 14.0, "traction": 0.95, "gravity": 156.0,
		"ballast_capacity": 4.0, "pump_multiplier": 2.0,
		"unweight_multiplier": 0.20, "equipment": {"kind": "none"},
		"tint": Color(0.40, 0.78, 0.67), "description": "Light exploration crawler",
	}
	match id:
		"mammoth":
			result.merge({"chassis_size": Vector2(60, 16), "chassis_mass": 12.0,
				"wheel_radius": 6.0, "wheel_mass": 0.8, "suspension_rest": 10.0,
				"suspension_travel": 14.0, "spring_stiffness": 190.0,
				"spring_damping": 26.0, "drive_torque": 4600.0,
				"target_speed": 29.0, "track_inertia": 180.0,
				"traction_stiffness": 34.0, "ballast_capacity": 16.0,
				"tint": Color(0.80, 0.58, 0.32), "description": "Heavy transport and loading experiments"}, true)
		"terraformer":
			result.merge({"chassis_size": Vector2(48, 13), "chassis_mass": 7.0,
				"wheel_radius": 5.0, "wheel_mass": 0.5,
				"spring_stiffness": 140.0, "spring_damping": 20.0,
				"drive_torque": 3300.0, "target_speed": 24.0,
				"track_inertia": 95.0, "traction_stiffness": 25.0,
				"ballast_capacity": 8.0, "equipment": {"kind": "blade"},
				"tint": Color(0.92, 0.67, 0.23), "description": "Low-speed material-moving blade platform"}, true)
		"excavator":
			result.merge({"chassis_size": Vector2(48, 14), "chassis_mass": 9.0,
				"wheel_radius": 5.5, "wheel_mass": 0.6,
				"spring_stiffness": 190.0, "spring_damping": 25.0,
				"drive_torque": 3600.0, "target_speed": 20.0,
				"track_inertia": 125.0, "traction_stiffness": 28.0,
				"ballast_capacity": 10.0, "equipment": {"kind": "excavator"},
				"tint": Color(0.92, 0.75, 0.25), "description": "Powered boom, stick and material bucket"}, true)
		"atlas":
			result.merge({"chassis_size": Vector2(56, 15), "chassis_mass": 12.0,
				"wheel_radius": 6.0, "wheel_mass": 0.8,
				"suspension_rest": 9.0, "suspension_travel": 13.0,
				"spring_stiffness": 240.0, "spring_damping": 28.0,
				"drive_torque": 4400.0, "target_speed": 22.0,
				"track_inertia": 180.0, "traction_stiffness": 32.0,
				"ballast_capacity": 14.0, "equipment": {"kind": "crane", "outriggers": true},
				"tint": Color(0.53, 0.67, 0.90), "description": "Recovery, powered lifting and stabilisation"}, true)
		"proteus":
			result.merge({"chassis_size": Vector2(44, 11), "chassis_mass": 4.5,
				"suspension_rest": 10.0, "suspension_travel": 16.0,
				"spring_stiffness": 80.0, "spring_damping": 14.0,
				"drive_torque": 2000.0, "target_speed": 38.0,
				"track_inertia": 70.0, "traction_stiffness": 20.0,
				"ballast_capacity": 8.0, "tint": Color(0.77, 0.49, 0.89),
				"description": "Long-travel active-suspension laboratory crawler"}, true)
		"centipede":
			result.merge({"chassis_size": Vector2(36, 10), "chassis_mass": 3.3,
				"section_count": 2, "wheel_mass": 0.25, "suspension_rest": 8.0,
				"wheel_count": 3 if architecture == "raycast_virtual" else 4,
				"suspension_travel": 12.0, "spring_stiffness": 80.0,
				"spring_damping": 12.0, "drive_torque": 1600.0,
				"target_speed": 35.0, "track_inertia": 48.0,
				"traction_stiffness": 18.0, "ballast_capacity": 5.0,
				"tint": Color(0.48, 0.73, 0.32),
				"description": "Two driven suspended chassis sections with a limited mechanical hinge"}, true)
		"amphibian":
			result.merge({"chassis_size": Vector2(48, 14), "chassis_mass": 5.0,
				"wheel_radius": 5.0, "wheel_mass": 0.5, "suspension_rest": 8.0,
				"suspension_travel": 12.0, "spring_stiffness": 115.0,
				"spring_damping": 16.0, "drive_torque": 2200.0,
				"target_speed": 36.0, "track_inertia": 80.0,
				"traction_stiffness": 24.0, "ballast_capacity": 8.0,
				"hydromechanics": {"density": 0.02, "drag": 1.0, "slam": 1.0},
				"water_propulsor": {"local_x": -16.8, "local_y": 8.5,
					"maximum_force": 250.0, "target_speed": 22.0, "gain": 30.0},
				"tint": Color(0.26, 0.67, 0.78),
				"description": "Experimental native-buoyancy crawler with water-gated stern propulsion"}, true)
	if architecture=="raycast_virtual":
		var profiles: Dictionary={"scout":Vector2(14,46),"mammoth":Vector2(8,35),"terraformer":Vector2(12,30),
			"excavator":Vector2(10,22),"atlas":Vector2(9,24),"proteus":Vector2(14,76),"centipede":Vector2(10,45),"amphibian":Vector2(12,60)}
		result["drive_response"]=profiles[id].x
		result["drive_slew"]=profiles[id].y
		result["fidelity"]="selected virtual traction"
		if id in ["mammoth","atlas","proteus"]:
			result["initial_ballast_mass"]=2.0 if id=="proteus" else 4.0
		if owner_refinement and id == "excavator":
			# Real support geometry and finite rear stock keep the loaded arm
			# inside its bearing span. The hydraulic ratio trades half target
			# speed for twice stall torque at the SAME rated positive power.
			# Track motor ratings, native bucket capacity and derived machines
			# retain their independent definitions.
			result.merge({"support_span_ratio":1.0,"projected_wheel_radius":true,
				"rigid_footprint_normals":true,"spring_damping":40.0,
				"initial_ballast_mass":2.0,"initial_ballast_offset_x":-16.8},true)
			result.equipment.merge({"carrier_dry_mass":9.0,"max_torque":48000.0,
				"actuator_speed":0.6,"max_actuator_power":345600.0},true)
	return result

static func validate(value: Variant) -> String:
	if not value is Dictionary:
		return "vehicle definition must be an object"
	var definition: Dictionary = value
	if definition.get("schema_version") != VERSION:
		return "unsupported vehicle schema"
	if str(definition.get("id", "")).is_empty():
		return "missing vehicle identity"
	if str(definition.get("track_architecture", "")) not in ARCHITECTURES:
		return "unsupported track architecture"
	var size: Variant = definition.get("chassis_size")
	if not size is Vector2 or not size.is_finite() or size.x < 16.0 or size.x > 96.0 or size.y < 4.0 or size.y > 32.0:
		return "invalid chassis geometry"
	if typeof(definition.get("wheel_count")) != TYPE_INT or int(definition.wheel_count) < 2 or int(definition.wheel_count) > 6:
		return "wheel count outside 2..6"
	if typeof(definition.get("section_count", 1)) != TYPE_INT or int(definition.get("section_count", 1)) not in [1, 2]:
		return "section count outside 1..2"
	if str(definition.track_architecture) == "raycast_virtual" and int(definition.wheel_count) * int(definition.get("section_count", 1)) > 6:
		return "raycast_virtual admits at most six contact stations across the assembly"
	if definition.has("projected_wheel_radius") and not definition.projected_wheel_radius is bool:
		return "projected wheel radius selection must be boolean"
	if definition.has("rigid_footprint_normals") and not definition.rigid_footprint_normals is bool:
		return "rigid footprint normal selection must be boolean"
	if definition.has("footprint_normals") and not definition.footprint_normals is bool:
		return "footprint normal selection must be boolean"
	for key: String in BOUNDS:
		var number: Variant = definition.get(key)
		if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(number)):
			return "nonfinite or missing " + key
		var bounds: Vector2 = BOUNDS[key]
		if float(number) < bounds.x or float(number) > bounds.y:
			return key + " outside admitted bounds"
	if definition.has("initial_ballast_mass"):
		var stock: Variant = definition.initial_ballast_mass
		if str(definition.track_architecture) != "raycast_virtual":
			return "finite initial ballast stock requires raycast_virtual"
		if typeof(stock) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(stock)) or float(stock) < 0.0 or float(stock) > float(definition.ballast_capacity):
			return "initial ballast stock outside authored capacity"
		if float(stock) > 0.0 and float(stock) <= 0.001:
			return "positive initial ballast stock must exceed the release threshold"
	# TRACKED-GROUND-002: track runs exist only in the raycast model. Sampled and
	# linked tracks would ignore them, then capture a differing live zero that
	# restore refuses, so the authored keys are refused up front.
	for key: String in ["approach_run","approach_angle","approach_reach","approach_terrain","traction_control"]:
		if definition.has(key) and str(definition.track_architecture) != "raycast_virtual":
			return "track runs require raycast_virtual: "+key
	if definition.has("approach_terrain") and str(definition.approach_terrain) not in ["coupled","rigid"]:
		return "invalid bounded control approach_terrain"
	var optional_bounds: Dictionary={"drive_response":Vector2(1,24),"brake_response":Vector2(1,30),
		"drive_slew":Vector2(0,float(definition.target_speed)*8),"drive_force":Vector2(1,40000),"brake_force":Vector2(1,40000),"brake_power":Vector2(1,8000000),"deck_friction":Vector2(0,1),"damping_scale":Vector2(0.5,4),"suspension_actuator_speed":Vector2(0,24),
		"support_span_ratio":Vector2(0.6,1.0),"approach_run":Vector2(0,1),"approach_angle":Vector2(15,75),"approach_reach":Vector2(0.6,1.25),"traction_control":Vector2(0,1)}
	for key: String in optional_bounds:
		if not definition.has(key): continue
		var number: Variant=definition[key]
		if typeof(number) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(number)) or float(number)<optional_bounds[key].x or float(number)>optional_bounds[key].y:
			return "invalid bounded control "+key
	if definition.has("initial_ballast_offset_x"):
		var offset: Variant = definition.initial_ballast_offset_x
		if not definition.has("initial_ballast_mass") or float(definition.initial_ballast_mass) <= 0.001:
			return "fixed ballast mount requires positive finite constructor stock"
		if typeof(offset) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(offset)) or absf(float(offset)) > Vector2(size).x * 0.45:
			return "fixed ballast mount lies outside the admitted hull span"
	if float(definition.suspension_rest) > float(definition.suspension_travel):
		return "rest extension exceeds travel"
	if definition.has("hydromechanics"):
		if not definition.hydromechanics is Dictionary or definition.hydromechanics.size() != 3:
			return "hydromechanics requires density, drag and slam"
		var hydro_bounds: Dictionary = {"density": Vector2(0.002, 0.08), "drag": Vector2(0.0, 4.0), "slam": Vector2(0.0, 4.0)}
		for key: String in hydro_bounds:
			var number: Variant = definition.hydromechanics.get(key)
			if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(number)) or float(number) < hydro_bounds[key].x or float(number) > hydro_bounds[key].y:
				return "invalid hydro " + key
		if not definition.get("water_propulsor") is Dictionary or definition.water_propulsor.size() != 5:
			return "hydromechanics requires a bounded authored propulsor"
		var propulsion_bounds: Dictionary = {"local_x": Vector2(-128.0, 128.0), "local_y": Vector2(-128.0, 128.0), "maximum_force": Vector2(0.0, 2000.0), "target_speed": Vector2(0.0, 60.0), "gain": Vector2(0.0, 200.0)}
		for key: String in propulsion_bounds:
			var number: Variant = definition.water_propulsor.get(key)
			if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(number)) or float(number) < propulsion_bounds[key].x or float(number) > propulsion_bounds[key].y:
				return "invalid propulsor " + key
	elif definition.has("water_propulsor"):
		return "water propulsion requires native hydromechanics"
	if not definition.get("equipment") is Dictionary:
		return "equipment must be an object"
	return ""

static func portable(definition: Dictionary) -> Dictionary:
	var result: Dictionary = definition.duplicate(true)
	var size: Vector2 = result.get("chassis_size", Vector2.ZERO)
	result["chassis_size"] = [size.x, size.y]
	var color: Color = result.get("tint", Color.WHITE)
	result["tint"] = [color.r, color.g, color.b, color.a]
	return result

static func from_portable(value: Dictionary) -> Dictionary:
	var result: Dictionary = value.duplicate(true)
	for key: String in ["section_count", "section_gap", "articulation_limit"]:
		if not result.has(key): result[key] = {"section_count": 1, "section_gap": 8.0, "articulation_limit": 0.65}[key]
	for key: String in ["schema_version", "wheel_count", "section_count"]:
		var number: Variant = result.get(key)
		if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(number)) or float(number) != floorf(float(number)):
			return {}
		result[key] = int(number)
	var size: Variant = result.get("chassis_size")
	if not size is Array or size.size() != 2:
		return {}
	for number: Variant in size:
		if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(number)):
			return {}
	result["chassis_size"] = Vector2(float(size[0]), float(size[1]))
	var color: Variant = result.get("tint", [0.4, 0.78, 0.67, 1.0])
	if not color is Array or color.size() != 4:
		return {}
	for number: Variant in color:
		if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(number)):
			return {}
	result["tint"] = Color(float(color[0]), float(color[1]), float(color[2]), float(color[3]))
	return result if validate(result).is_empty() else {}
