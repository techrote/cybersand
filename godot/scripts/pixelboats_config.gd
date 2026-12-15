extends RefCounted

# Authored, value-only configuration for an ordinary Workbench boating start.
# The native owner advances the driver by semantic ticks. No animation phase,
# evolved Water, physical momentum or controller lease is saved here.
const VERSION := 1
const MODEL := "pixelboat_motor"
const KEY := "pixelboats"
# Authored expedition starts use the same Workbench and selected physical vessel.
const EXPEDITIONS := {"archipelago":"pixelboat_rescue","coastal_trench":"pixelboat_tug",
	"reef_passage":"pixelboat_survey","cargo_route":"pixelboat_platform"}
const SCENES := [
	{"id":"neutral_flotation","label":"Neutral flotation / original Water","help":"Compare Inlet Runner, Floating Engineering Platform and Amphibian loading on original Water without impact spray. Use F9 Neutral Flotation to record an unassisted run. Existing Water controls can restart the same geometry with Wave Flow or another law."},
	{"id":"inlet","label":"Wavy Boats inlet","help":"Leave the sheltered harbour, cross the submerged breakwater and meet the swell. Paint or erase the shore while piloting."},
	{"id":"flotation","label":"Still-water harbour","help":"Let the boat settle, change loading, coast and watch the natural rocking. The wave driver starts off."},
	{"id":"wave_tank","label":"Wave tank","help":"A long clear basin for travelling waves, reflection, wave climbing and capsize recovery."},
	{"id":"impacts","label":"Water-entry chamber","help":"The boat and a reference barrel drop into deep Water. Reset selected repeats the drop into the evolving pool."},
	{"id":"current_channel","label":"Opposing-current channel","help":"Compare forward throttle, reverse and neutral against a driven current. Current forcing adds momentum, never Water."},
	{"id":"overtopping","label":"Bow-stuffing basin","help":"Meet a finite raised Water release and bury the bow. This first hull uses solid displacement; open the compartment valves to test true cellular ingress and bilge recovery."},
	{"id":"mechanical_basin","label":"Mechanical Basin","help":"Calm water, measured ballast and repeatable equilibrium, impulse and grounding experiments."},
	{"id":"wave_lab","label":"Wave Laboratory","help":"Controlled native wave forcing, reflected swells and rough-water re-entry."},
	{"id":"constraint_lab","label":"Constraint Laboratory","help":"Anchor, tether, drogue and payload experiments beside a grounding shelf."},
	{"id":"flooding_lab","label":"Flooding Laboratory","help":"Two real Water compartments, independent valves, trim and bilge recovery in deep water."},
	{"id":"channel_run","label":"Channel Run","help":"A compact coastal navigation route through shallow passages and harbour structures."},
	{"id":"long_coast","label":"Long Coast","help":"The principal 1024-high × 8192-wide voyage: ten landmarks, channels, shoals, open water and a distant harbour."},
	{"id":"archipelago","label":"Rocky Archipelago","help":"Rescue a breached survey launch, recover its cargo and cross real skerries between industrial harbours."},
	{"id":"coastal_trench","label":"Coastal Trench","help":"Descend with metered Water ballast, survey a flooded works and recover its cargo through the broken roof."},
	{"id":"reef_passage","label":"Reef Passage","help":"Refloat a damaged skiff with pumps and a real tow line, then negotiate shallow shelves and harbour sills."},
	{"id":"cargo_route","label":"Open Water Cargo Route","help":"Tow an unpowered barge, recover submerged cargo and deliver it to the receiving cradle across the open sound."},
]
const SEAS := [
	{"id":"harbour","label":"Harbour","amplitude":1.5,"period_ticks":180,"current":0.0},
	{"id":"coastal","label":"Coastal","amplitude":6.0,"period_ticks":120,"current":0.0},
	{"id":"rough_inlet","label":"Rough Inlet","amplitude":16.0,"period_ticks":180,"current":-0.5},
	{"id":"opposing_current","label":"Opposing Current","amplitude":10.0,"period_ticks":110,"current":-5.0},
	{"id":"mayhem","label":"Mayhem","amplitude":30.0,"period_ticks":64,"current":-2.0},
]
const FEELS := [
	{"id":"balanced","label":"Balanced","mass":1.0,"inertia":1.0,"drag":1.0,"slam":1.0,"thrust":1.0},
	{"id":"light","label":"Light / lively","mass":0.7,"inertia":0.8,"drag":0.85,"slam":1.0,"thrust":1.0},
	{"id":"loaded","label":"Loaded / deliberate","mass":1.6,"inertia":1.4,"drag":1.15,"slam":1.0,"thrust":1.0},
	{"id":"low_drag","label":"Low-drag comparison","mass":1.0,"inertia":1.0,"drag":0.45,"slam":1.0,"thrust":1.0},
]
const SOLVERS := [
	{"id":"wave","label":"Wave Flow + real spray","family":"freemass_v1","variant":"reference"},
	{"id":"pressure","label":"PressureFlow (experimental marine adapter)","family":"pressure_flow_v1","variant":"cached_dormant"},
	{"id":"pressure_bulk","label":"PF bulk (experimental)","family":"pressure_flow_v1","variant":"cached_dormant"},
	{"id":"current","label":"Current Water comparison","family":"freemass_v1","variant":"reference"},
	{"id":"inertial","label":"Inertial Water comparison","family":"inertial_cellular_v1","variant":"reference"},
]
const FIELDS := ["version","scene","sea","feel","solver","enabled","amplitude","period_ticks","current"]

static func item(items: Array, id: String) -> Dictionary:
	for value: Dictionary in items:
		if str(value.id) == id: return value.duplicate(true)
	return {}

static func defaults(scene: String = "inlet") -> Dictionary:
	var sea := "coastal"
	if scene in ["neutral_flotation","flotation","impacts","mechanical_basin","constraint_lab","flooding_lab"]: sea = "harbour"
	elif scene == "current_channel": sea = "opposing_current"
	elif scene in ["overtopping","wave_lab","long_coast"]: sea = "rough_inlet"
	var profile := item(SEAS,sea)
	return {"version":VERSION,"scene":scene,"sea":sea,"feel":"balanced","solver":"current" if scene=="neutral_flotation" else "wave",
		"enabled":scene not in ["neutral_flotation","flotation","impacts","mechanical_basin","constraint_lab","flooding_lab"],"amplitude":profile.amplitude,
		"period_ticks":profile.period_ticks,"current":profile.current}

static func _number(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= low and float(value) <= high

static func validate(value: Variant) -> String:
	if not value is Dictionary or value.size() != FIELDS.size() or not value.has_all(FIELDS):
		return "Missing or unknown boating settings."
	if not _number(value.version,VERSION,VERSION) or not value.enabled is bool:
		return "Unsupported boating configuration version or driver switch."
	if not value.scene is String or item(SCENES,str(value.scene)).is_empty() \
			or not value.sea is String or item(SEAS,str(value.sea)).is_empty() \
			or not value.feel is String or item(FEELS,str(value.feel)).is_empty():
		return "Unknown boating scene, sea profile or physical profile."
	if not value.solver is String or item(SOLVERS,str(value.solver)).is_empty(): return "Unknown boating Water solver."
	if not _number(value.amplitude,0.0,64.0) or not _number(value.current,-32.0,32.0):
		return "Wave strength or current is outside the bounded driver range."
	if float(value.amplitude)+absf(float(value.current)) > 64.0:
		return "Wave strength plus absolute current must not exceed 64."
	if not _number(value.period_ticks,32,600) or floorf(float(value.period_ticks)) != float(value.period_ticks):
		return "Wave period must be 32–600 whole native ticks."
	return ""

static func with_sea(settings: Dictionary, id: String) -> Dictionary:
	var profile := item(SEAS,id)
	if profile.is_empty(): return {}
	var result := settings.duplicate(true)
	result.sea = id
	result.enabled = true
	for key: String in ["amplitude","period_ticks","current"]: result[key] = profile[key]
	return result

static func canonicalize(settings: Dictionary) -> Dictionary:
	# Call only after validate. JSON parses numbers as doubles; preserve the
	# original authored integer identities in all ordinary save containers.
	var result := settings.duplicate(true)
	for key: String in ["version","period_ticks"]: result[key] = int(result[key])
	for key: String in ["amplitude","current"]: result[key] = float(result[key])
	return result

static func applied_solver(context: Dictionary, water_material: int, world_generation: int) -> String:
	# These are one worker publication's native receipts, not the staged Water
	# Lab controls. Refuse incomplete or retired-owner readbacks rather than
	# relabel a voyage (or enable a Wave actuator) using the previous World.
	var wave: Dictionary = context.get("wave_flow",{})
	var policy: Dictionary = context.get("liquid_solver_policy",{})
	var driver: Dictionary = context.get("water_driver",{})
	var native_generation := int(wave.get("session_generation",-1))
	if world_generation < 0 or native_generation < 0 or not bool(wave.get("healthy",false)) \
			or not wave.get("enabled") is bool \
			or int(policy.get("session_generation",-1)) != native_generation \
			or int(driver.get("session_generation",-1)) != native_generation \
			or int(driver.get("world_generation",-1)) != world_generation:
		return ""
	for assignment: Dictionary in policy.get("assignments",[]):
		if int(assignment.get("material",-1)) != water_material: continue
		var family := str(assignment.get("applied_family",""))
		if bool(wave.enabled): return "wave" if family == "freemass_v1" else ""
		if family == "freemass_v1": return "current"
		if family == "inertial_cellular_v1": return "inertial"
		if family == "pressure_flow_v1":
			var construction: Dictionary = wave.get("construction_options",{})
			# The cumulative native contract uses the canonical name; the donor
			# name is accepted only for an otherwise coherent historical receipt.
			var bulk: Variant = construction.get("pressure_bulk_transport",construction.get("workbench_pressure_bulk"))
			if not bulk is bool: return ""
			if construction.has("pressure_bulk_transport") and construction.has("workbench_pressure_bulk") \
					and construction.pressure_bulk_transport != construction.workbench_pressure_bulk:
				return ""
			return "pressure_bulk" if bulk else "pressure"
	return ""

static func driver(settings: Dictionary, extent: Vector2i, restart: bool = false) -> Dictionary:
	if not validate(settings).is_empty() or extent.x < 128 or extent.y < 128: return {}
	# A submerged strip in the outer water excites the same Water as the boat.
	# Work is bounded to 16×128=2048 faces regardless of total canvas size.
	var x := int(round(extent.x*0.66)) if settings.scene == "long_coast" else extent.x-168
	var y := clampi(int(round(extent.y*0.58))-20,8,extent.y-136)
	return {"enabled":bool(settings.enabled) and settings.solver == "wave","region":Rect2i(x,y,16,128),
		"amplitude":float(settings.amplitude),"period_ticks":int(settings.period_ticks),
		"current":float(settings.current),"restart":restart}
