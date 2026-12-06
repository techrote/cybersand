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
