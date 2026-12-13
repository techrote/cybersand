extends RefCounted

# Explicit consumer selection preserves immutable CP05 definition hashes and
# old Wave voyages. Existing hulls retain the original model until selected.
const Boat = preload("res://scripts/pixelboat_profile.gd")

static func hydro(model: StringName) -> Dictionary:
	var result := Boat.hydro_defaults(model)
	result["model"] = "maritime-v2"
	match model:
		&"pixelboat_hydrocraft": result["planing"] = 0.85
		&"pixelboat_rescue": result["planing"] = 0.65
		&"pixelboat_skiff": result["planing"] = 0.40
		&"pixelboat_survey", &"pixelboat_motor": result["planing"] = 0.25
		&"pixelboat_tug": result["planing"] = 0.05
		&"pixelboat_flood_test": result["planing"] = 0.08
		&"pixelboat_barge": result["planing"] = 0.02
		_: result["planing"] = 0.0
	return result

static func role(model: StringName) -> String:
	match model:
		&"pixelboat_skiff": return "Low displacement and modest cargo reserve. Explore sheltered shallows and keep the load balanced."
		&"pixelboat_barge": return "Long, deep cargo hull. Large inertia and displacement favour deliberate transport and stable towing targets."
		&"pixelboat_hydrocraft": return "Light, low-draft planing experiment. Build speed progressively; crest departure and re-entry remain physical."
		&"pixelboat_flood_test": return "Heavy damage and flooding reference. Limited reserve buoyancy makes unequal ingress and recovery visible."
		&"pixelboat_rescue": return "High power in a slender hull. Reach the casualty quickly, then reduce speed before taking up tow-line slack."
		&"pixelboat_tug": return "Short, deep working hull with strong thrust and pitch authority. Tow at low speed and watch attachment moments."
		&"pixelboat_survey": return "Shallow hull with a small dry mass. Use the actual Water tanks and trim for submerged surveys and recovery."
		&"pixelboat_platform": return "Wide engineering hull with large loading reserve. Carry apparatus, recover cargo and provide a stable work station."
		_: return "General-purpose displacement boat. Compare loading, propulsion and equipment before attempting rough water."

static func diving_ballast(model: StringName, mass_multiplier: float = 1.0) -> float:
	# Authored solid loading makes neutral submersion attainable near half of
	# the actual tank capacity. Empty tanks still contain no invented Water.
	var definition := Boat.definition(model)
	var displaced_mass := 0.0
	var dry_mass := 0.0
	var density := float(Boat.hydro_defaults(model).density)
	for part: Dictionary in definition.parts:
		dry_mass += float(part.mass)*mass_multiplier
		for rectangle: Dictionary in part.get("collision_rects",[{"size":part.size}]):
			var size: Vector2 = rectangle.size
			displaced_mass += size.x*size.y*density
	return clampf(displaced_mass-dry_mass-0.55*168.0*density,0.0,float(definition.boat_equipment.ballast_capacity))

static func diving_trim(model: StringName, ballast_mass: float, mass_multiplier: float = 1.0) -> float:
	# Balance actual full-submerged buoyancy and dry loading at level attitude.
	# This only places the authored solid ballast along its finite rail. No
	# runtime righting torque or automatic attitude controller is installed.
	if model not in Boat.IDS or not is_finite(ballast_mass) or ballast_mass<=0.0 \
		or not is_finite(mass_multiplier) or mass_multiplier<=0.0: return 0.0
	var definition:=Boat.definition(model)
	var density: float=Boat.hydro_defaults(model).density
	var displaced: float=0.0
	var buoyant_moment: float=0.0
	var dry_mass: float=0.0
	var dry_moment: float=0.0
	for part: Dictionary in definition.parts:
		var offset: Vector2=part.offset
		var mass: float=float(part.mass)*mass_multiplier
		dry_mass+=mass
		dry_moment+=mass*offset.x
		for rectangle: Dictionary in part.get("collision_rects",[{"size":part.size}]):
			var size: Vector2=rectangle.size
			var water_mass: float=size.x*size.y*density
			var center: Vector2=offset+Vector2(rectangle.get("center",Vector2.ZERO)).rotated(float(part.get("angle",0.0)))
			displaced+=water_mass
			buoyant_moment+=water_mass*center.x
	var rail: float=definition.boat_equipment.ballast_travel
	if displaced<=0.0 or rail<=0.0: return 0.0
	var neutral_water: float=clampf(displaced-dry_mass-ballast_mass,0.0,168.0*density)
	var required_moment: float=buoyant_moment/displaced*(dry_mass+ballast_mass+neutral_water)-dry_moment
	return clampf(required_moment/(ballast_mass*rail),-1.0,1.0)
