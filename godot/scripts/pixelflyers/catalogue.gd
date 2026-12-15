extends RefCounted

# Archetypes plus validated JSON state. Native structure owns all aircraft cells.
const Structure = preload("res://scripts/pixelflyers/aircraft_structure.gd")
const Flight = preload("res://scripts/pixelflyers/flight_model.gd")
const Atmosphere = preload("res://scripts/pixelflyers/atmosphere.gd")
const Payload = preload("res://scripts/pixelflyers/payload.gd")
const VERSION := 1
const FRAGMENT := "pxf_fragment"
const PATH := "res://authoring/pixelflyers/catalogue.json"
const CACHE := &"pixelflyers_catalogue_values_v1"
const RECORD_KEYS := ["id","name","description","model","geometry","mass","thrust","torque","wing","payload","material","speed","color"]
const STATE_KEYS := ["version","model","structure","flight","atmosphere","payload","ballast","ballast_offset","trim","flaps","airbrake","glide","assistance","elapsed","energy","unlimited_energy","environment_damage"]

static func _registry() -> Dictionary:
	var loop := Engine.get_main_loop()
	if loop != null and loop.has_meta(CACHE): return loop.get_meta(CACHE)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var result := {"entries":{},"states":{},"error":""}
	if not parsed is Dictionary or not _integer(parsed.get("version"),VERSION,VERSION) or not parsed.get("aircraft") is Array or parsed.aircraft.is_empty() or parsed.aircraft.size()>32:
		result.error = "Invalid PixelFlyers catalogue header/capacity."
	else:
		for entry: Variant in parsed.aircraft:
			if not valid_record(entry) or result.entries.has(str(entry.id)):
				result.entries.clear()
				result.error = "Invalid or duplicate PixelFlyers aircraft record."
				break
			result.entries[str(entry.id)] = entry.duplicate(true)
	if not str(result.error).is_empty(): push_error(result.error)
	if loop != null: loop.set_meta(CACHE,result)
	return result

static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func _integer(value: Variant, low: int, high: int) -> bool:
	return _number(value) and floorf(float(value)) == float(value) and float(value)>=low and float(value)<=high

static func valid_record(value: Variant) -> bool:
	if not value is Dictionary or value.size()!=RECORD_KEYS.size()+(1 if value.has("hydromechanics") else 0): return false
	for key: String in RECORD_KEYS:
		if not value.has(key): return false
	for key: String in ["id","name","description","model","geometry","color"]:
		if not value[key] is String: return false
	if not value.id.begins_with("pxf_") or value.id.length()<5 or value.id.length()>48 or value.id==FRAGMENT: return false
	for character: String in value.id:
		if character not in "abcdefghijklmnopqrstuvwxyz0123456789_": return false
	if value.name.is_empty() or value.name.length()>80 or value.description.is_empty() or value.description.length()>1000: return false
	if value.model not in Flight.MODELS or value.geometry not in ["hover","plane","glider","floatplane"]: return false
	if value.color.length()!=6: return false
	for character: String in value.color.to_lower():
		if character not in "0123456789abcdef": return false
	var ranges := {"mass":[0.1,40.0],"thrust":[0.0,100000.0],"torque":[0.0,100000.0],"wing":[0.0,4096.0],"speed":[0.0,1000.0]}
	for key: String in ranges:
		if not _number(value[key]) or float(value[key])<float(ranges[key][0]) or float(value[key])>float(ranges[key][1]): return false
	if not _integer(value.payload,0,Payload.MAX_CAPACITY) or not _integer(value.material,0,255) or int(value.material) not in Payload.MATERIALS: return false
	if value.geometry=="glider" and float(value.thrust)!=0.0: return false
	if value.has("hydromechanics"):
		# Optional "model" selects an existing qualified Water force policy. A
		# floatplane promising displaced-volume buoyancy uses "maritime-v2", which
		# excludes the legacy per-cell Water contact reaction from support.
		if value.geometry!="floatplane" or not value.hydromechanics is Dictionary: return false
		var with_model: bool = value.hydromechanics.has("model")
		if value.hydromechanics.size()!=3+(1 if with_model else 0): return false
		if with_model and value.hydromechanics.model not in ["wet-surface-v1","maritime-v2"]: return false
		var hydro_ranges := {"density":[0.002,0.08],"drag":[0.0,4.0],"slam":[0.0,4.0]}
		for key: String in hydro_ranges:
			if not value.hydromechanics.has(key) or not _number(value.hydromechanics[key]) or float(value.hydromechanics[key])<float(hydro_ranges[key][0]) or float(value.hydromechanics[key])>float(hydro_ranges[key][1]): return false
	return true

static func ids() -> Array[String]:
	var result: Array[String] = []
	for id: String in _registry().entries: result.append(id)
	return result

static func has_model(id: String) -> bool:
	return id == FRAGMENT or _registry().entries.has(id)

static func record(id: String) -> Dictionary:
	if id == FRAGMENT: return {"id":FRAGMENT,"name":"Aircraft fragment","description":"Detached native material structure.","speed":0.0,"color":"acb7c2"}
	return _registry().entries.get(id,{}).duplicate(true)

static func definition_hash(id: String) -> String:
	return "pixelflyers-v1:" + JSON.stringify(record(id),"",true,true).sha256_text() if has_model(id) else ""

static func _paint(cells: PackedByteArray, size: Vector2i, rect: Rect2i, material: int) -> void:
	for y: int in range(maxi(0,rect.position.y),mini(size.y,rect.end.y)):
		for x: int in range(maxi(0,rect.position.x),mini(size.x,rect.end.x)): cells[y*size.x+x] = material

static func _initial(id: String) -> Dictionary:
	var entry := record(id)
	if entry.is_empty() or id == FRAGMENT: return {}
	var size := Vector2i(48,24)
	var cells := PackedByteArray()
	cells.resize(size.x*size.y)
	var regions: Array = []
	if entry.geometry == "hover":
		_paint(cells,size,Rect2i(14,7,20,10),7)
		_paint(cells,size,Rect2i(5,10,38,3),28)
		_paint(cells,size,Rect2i(5,6,7,10),7)
		_paint(cells,size,Rect2i(36,6,7,10),7)
		_paint(cells,size,Rect2i(20,7,8,3),35)
		regions = [{"id":"main_wing","kind":"aerodynamic","rect":[5,6,38,11]}, {"id":"engine","kind":"propulsion","rect":[5,6,7,10]}, {"id":"cargo","kind":"compartment","rect":[16,10,16,7]}]
	else:
		_paint(cells,size,Rect2i(5,11,39,4),7)
		_paint(cells,size,Rect2i(14,8,22,3),7)
		_paint(cells,size,Rect2i(2,5,4,10),7)
		_paint(cells,size,Rect2i(37,11,7,4),28)
		_paint(cells,size,Rect2i(28,8,6,3),35)
		if entry.geometry == "glider": _paint(cells,size,Rect2i(10,7,28,1),7)
		if entry.geometry == "floatplane":
			_paint(cells,size,Rect2i(12,15,2,5),28)
			_paint(cells,size,Rect2i(32,15,2,5),28)
			# A broad real material pontoon has enough displaced area to
			# support the loaded aircraft at the shared water density. The
			# earlier narrow skid capsized nose-down in actual Water tests.
			_paint(cells,size,Rect2i(2,16,44,8),7)
		regions = [{"id":"main_wing","kind":"aerodynamic","rect":[10,7,28,4]}, {"id":"tail","kind":"aerodynamic","rect":[2,5,4,10]}, {"id":"engine","kind":"propulsion","rect":[37,11,7,4]}, {"id":"cargo","kind":"compartment","rect":[16,11,14,4]}]
	if entry.geometry == "floatplane":
		regions.append({"id":"float","kind":"structure","rect":[2,16,44,8]})
	if id == "pxf_icarus":
		# Fictional native Fire/GypsumBoard reaction specimen; Wood ignition
		# requires local thermal state, which this contact adapter does not own.
		_paint(cells,size,Rect2i(14,8,22,3),107)
	var structure := Structure.new()
	if not bool(structure.configure(size,cells,regions).get("accepted",false)): return {}
	var scale: float = 0.00001 * float(entry.mass) / float(structure.snapshot().mass)
	if not bool(structure.configure(size,cells,regions,scale).get("accepted",false)): return {}
	var flight := Flight.default_profile(str(entry.model))
	flight.max_thrust = float(entry.thrust)
	flight.torque = float(entry.torque)
	flight.wing_area = float(entry.wing)
	flight.aero_scale = 0.004
	flight.camber = 0.4
	flight.body_drag_area = 8.0 if entry.geometry == "hover" else 5.0
	flight.body_drag_coefficient = 0.22 if entry.geometry == "hover" else 0.08
	flight.angular_damping = 0.7 if id == "pxf_stratus" else (0.55 if id == "pxf_icarus" else 0.35)
	flight.reverse_ratio = 0.45 if entry.geometry == "hover" else 0.0
	flight.surfaces[0].area = float(entry.wing)*0.86
	flight.surfaces[0].camber = 0.4
	flight.surfaces[1].area = float(entry.wing)*0.14
	flight.surfaces[1].offset = [-20.0,-2.0]
	var payload := Payload.new()
	if not payload.configure({"version":1,"material":int(entry.material),"capacity":int(entry.payload),"stock":int(entry.payload),"mass_per_cell":0.008,"local_offset":[0.0,2.0]}).is_empty(): return {}
	# Author the engine line through the initial fully loaded center of mass.
	# This prevents an untouched aircraft from continuously pitching under
	# straight thrust. The mount stays fixed after payload/structure changes,
	# so later COM changes still have real, inspectable propulsion torque.
	var initial_geometry := structure.snapshot()
	var initial_cargo := payload.mass_properties()
	var loaded_properties := Structure.combine_mass_properties(initial_geometry,[{
		"mass":float(initial_cargo.mass),"center":initial_cargo.center_of_mass,"inertia":float(initial_cargo.inertia)}])
	if not bool(loaded_properties.get("valid",false)): return {}
	var loaded_center: Vector2 = loaded_properties.center_of_mass
	flight.thrust_offset = [float(loaded_center.x),-5.0] if entry.geometry == "hover" else [16.5,float(loaded_center.y)]
	return {"version":VERSION,"model":id,"structure":structure.export_state(),"flight":flight,"atmosphere":Atmosphere.default_config(),"payload":payload.snapshot(),"ballast":0.0,"ballast_offset":[Structure.BALLAST_DEFAULT_OFFSET.x,Structure.BALLAST_DEFAULT_OFFSET.y],"trim":0.0,"flaps":false,"airbrake":false,"glide":entry.geometry == "glider","assistance":"manual","elapsed":0.0,"energy":100.0,"unlimited_energy":true,"environment_damage":false}

static func initial_state(id: String) -> Dictionary:
	if not ClassDB.class_exists("CyberAircraftStructure"): return {}
	var registry := _registry()
	if not registry.states.has(id): registry.states[id] = _initial(id)
	return registry.states[id].duplicate(true)

static func validate_state(value: Variant, id: String) -> String:
	if not value is Dictionary or value.size() != STATE_KEYS.size()+int(value.has("actuators"))+int(value.has("impact_damage")): return "Aircraft state fields."
	for key: Variant in value:
		if key not in STATE_KEYS and key not in ["actuators","impact_damage"]: return "Unknown aircraft state field."
	if value.has("impact_damage") and not value.impact_damage is bool: return "Invalid impact damage switch."
	if not _integer(value.get("version"),VERSION,VERSION) or not value.get("model") is String or value.get("model") != id or not has_model(id): return "Aircraft identity/version."
	if not value.flight is Dictionary or not Flight.validate(value.flight).is_empty(): return "Invalid flight configuration."
	if value.has("actuators") and not Flight.validate_continuation(value.actuators,value.flight).is_empty(): return "Invalid aircraft actuator continuation."
	var atmo := Atmosphere.new()
	if not value.atmosphere is Dictionary or not atmo.configure(value.atmosphere): return "Invalid atmosphere."
	var structure := Structure.new()
	if not value.structure is Dictionary or not bool(structure.restore(value.structure).get("accepted",false)): return "Invalid native structure."
	if int(structure.snapshot().occupied_cells) == 0: return "Empty aircraft cannot own a rigid body."
	var payload := Payload.new()
	if not value.payload is Dictionary or not payload.restore(value.payload).is_empty(): return "Invalid payload ledger."
	for key: String in ["ballast","trim","elapsed","energy"]:
		if not (value[key] is float or value[key] is int) or not is_finite(float(value[key])): return "Nonfinite aircraft state."
	if float(value.ballast)<0.0 or float(value.ballast)>20.0 or absf(float(value.trim))>1.0 or float(value.elapsed)<0.0 or float(value.elapsed)>315360000.0 or float(value.energy)<0.0 or float(value.energy)>100.0: return "Aircraft state range."
	if not value.ballast_offset is Array or value.ballast_offset.size()!=2: return "Ballast offset."
	for number: Variant in value.ballast_offset:
		if not (number is float or number is int) or not is_finite(float(number)) or absf(float(number))>64.0: return "Ballast offset."
	for key: String in ["flaps","airbrake","glide","unlimited_energy","environment_damage"]:
		if not value[key] is bool: return "Aircraft switch type."
	if value.assistance not in Flight.ASSISTANCE: return "Aircraft assistance mode."
	var geometry := structure.snapshot()
	var cargo := payload.mass_properties()
	var ballast := Structure.ballast_mass_properties(float(value.ballast),Vector2(value.ballast_offset[0],value.ballast_offset[1]))
	var properties := Structure.combine_mass_properties(geometry,[ballast,
		{"mass":float(cargo.mass),"center":cargo.center_of_mass,"inertia":float(cargo.inertia)}])
	var mass_error := mechanical_admission_error(geometry,properties)
	if not mass_error.is_empty(): return mass_error
	# Inventory transfers must remain admissible after the native World has
	# already accepted ownership. The fixed compartment centre makes COM
	# monotone between empty/full endpoints; inertia and mass peak when full.
	for cargo_mass: float in [0.0,float(payload.capacity)*float(payload.mass_per_cell)]:
		var endpoint := Structure.combine_mass_properties(geometry,[ballast,
			{"mass":cargo_mass,"center":cargo.center_of_mass,"inertia":cargo_mass/6.0}])
		mass_error = mechanical_admission_error(geometry,endpoint)
		if not mass_error.is_empty(): return "Payload range: "+mass_error
	return ""

static func mechanical_admission_error(geometry: Dictionary, properties: Dictionary) -> String:
	if not bool(properties.get("valid",false)): return "Invalid combined aircraft mass properties."
	var mass := float(properties.mass)
	var inertia := float(properties.inertia)
	var center: Vector2 = properties.center_of_mass
	# Match native publication admission; retain smaller valid inertias exactly.
	if not is_finite(mass) or mass<0.000000001 or mass>1000.0 or not is_finite(inertia) or inertia<0.000000001 or inertia>1000000000.0 or not center.is_finite():
		return "Aircraft mass or inertia exceeds native physical admission."
	# Pinned Rapier/godot-rust treats magnitudes below 1e-5 as zero when
	# computing inverse mass/inertia. Refuse that domain instead of inventing
	# a larger inertia; valid small material fragments retain exact values.
	if is_zero_approx(mass) or is_zero_approx(inertia):
		return "Aircraft mass or inertia is numerically zero to the pinned physical backend."
	for rect: Dictionary in geometry.collision_rects:
		var offset := Vector2(rect.center)-center
		if not offset.is_finite() or absf(offset.x)>64.0 or absf(offset.y)>64.0:
			return "Aircraft centre of mass exceeds native collider-offset admission."
	return ""

static func definition(id: String, state: Dictionary = {}) -> Dictionary:
	if state.is_empty(): state = initial_state(id)
	if not validate_state(state,id).is_empty(): return {}
	var structure := Structure.new()
	structure.restore(state.structure)
	var geometry := structure.snapshot()
	var payload := Payload.new()
	payload.restore(state.payload)
	var cargo := payload.mass_properties()
	var properties := Structure.combine_mass_properties(geometry,[Structure.ballast_mass_properties(float(state.ballast),Vector2(state.ballast_offset[0],state.ballast_offset[1])),{"mass":float(cargo.mass),"center":cargo.center_of_mass,"inertia":float(cargo.inertia)}])
	if not bool(properties.get("valid",false)): return {}
	var bounds := Rect2()
	var first := true
	for rect: Dictionary in geometry.collision_rects:
		var area := Rect2(Vector2(rect.center)-Vector2(rect.size)*0.5,Vector2(rect.size))
		bounds = area if first else bounds.merge(area)
		first = false
	var entry := record(id)
	var color := Color(str(entry.color))
	return {"id":StringName(id),"name":str(entry.name),"description":str(entry.description),"controls":"W/S thrust • A/D torque • Ctrl pump • Space unweight • Shift brace • F boost • V dispense","color":color,"equipment_preparation":"none","equipment_managed":true,
		"parts":[{"id":"chassis","offset":Vector2.ZERO,"size":bounds.size,"mass":float(properties.mass),"center_of_mass":properties.center_of_mass,"inertia":float(properties.inertia),"angle":0.0,"shape":"rectangle_union","collision_rects":geometry.collision_rects,"native_mask":"matching_rectangle_union","friction":0.65,"bounce":0.02,"role":"hull","color":color}],
		"joints":[],"mounts":[],"bounds":bounds,"body_size":bounds.size,"spawn_floor_clearance":bounds.end.y+3.0,"spawn_radius":maxf(bounds.size.x,bounds.size.y)*0.5+2.0,"part_count":1,
		"profile":{"movement":"pixelflyers","gravity":float(state.flight.gravity),"air_drag":0.0,"angular_drag":0.0},"pixelflyers":state.duplicate(true),"material_runs":geometry.material_runs,"initial_speed":float(entry.speed),"limitations":["Planar game-scale aerodynamics.","Whole-cell cargo begins at rest.","Structure changes reconstruct at a safe boundary."]}

static func input_valid(value: Variant) -> bool:
	if not value is Dictionary: return false
	for key: Variant in value:
		if key in ["thrust","torque","trim"]:
			if not (value[key] is float or value[key] is int) or not is_finite(float(value[key])) or absf(float(value[key]))>1.0: return false
		elif key in ["pump","unweight","brace","boost","airbrake","flaps","glide","dispense","collect"]:
			if not value[key] is bool: return false
		else: return false
	return true
