extends RefCounted

# Uses the cumulative Water Lab's exact profile indices and parameter metadata.
# Native admission remains authoritative; this helper only stages fresh-world
# inputs for the mature tank scenario constructor.
const Shared = preload("res://scripts/workbench_water_spray_panel.gd")
const PF_SPINS := [
	["pressure_bulk_ballistic_pour","PF pour cells / tick",0,32,1,0],
	["pressure_gas_compartment_capacity","PF gas compartments",1024,2048,1024,1024],
	["pressure_gas_cadence","PF gas cadence",1,16,1,1],
	["pressure_gas_atmosphere_recheck","PF atmosphere recheck",0,64,1,0],
	["pressure_gas_atmosphere_cells","PF atmosphere cells",256,16384,256,16384],
]
const GENERAL_SWITCHES := [
	["workbench_ballistic","Ballistic Water"],
	["workbench_face_release","Generic face release"],
	["workbench_fine_cores","Fine scheduling cores (32)"],
]
const PF_SWITCHES := [
	["pressure_bulk_transport","PF bulk transport"],
	["pressure_bulk_inertia","PF bulk inertia"],
]
const FACE_SPINS = Shared.FACE_SPINS

static func profile(index: int) -> Dictionary:
	if index < 0 or index >= Shared.WATER_PROFILES.size(): return {}
	var entry: Array = Shared.WATER_PROFILES[index]
	var options := {"workbench_wave_flow":bool(entry[1]),
		"workbench_ballistic":int(entry[3])>0,"workbench_face_release":false,
		"pressure_bulk_transport":bool(entry[2]),"pressure_bulk_ballistic_pour":int(entry[3]),
		"pressure_bulk_inertia":bool(entry[4])}
	if bool(entry[1]):
		for spec: Array in Shared.WAVE_SPINS: options[spec[0]]=int(spec[5])
		if index == 11:
			for spec: Array in Shared.SPILL_SWITCHES: options[spec[0]]=false
		else:
			var gameplay: Dictionary = ClassDB.class_call_static(&"CyberNativeCellWorld",&"gameplay_water_options")
			for spec: Array in Shared.WAVE_SPINS: options[spec[0]]=int(gameplay.get(spec[0],spec[5]))
			for spec: Array in Shared.SPILL_SWITCHES: options[spec[0]]=bool(gameplay.get(spec[0],false))
			# The shared Water Lab stages gameplay through the same spill bundle.
			options["workbench_wave_spill"]=true
			options["workbench_wave_spill_parcels"]=true
			options["workbench_ballistic"]=true
			for spec: Array in Shared.SPILL_SPINS: options[spec[0]]=int(gameplay.get(spec[0],spec[5]))
			if index == 6: options.merge(Shared.FAST_LIP_DRAIN,true)
			elif index == 12 or index == 13:
				options.merge(Shared.WAVE_HYBRID,true)
				if index == 13: options[Shared.HYBRID_SLOT_KEY]=Shared.HYBRID_SMOOTH_SLOT
			elif index == 10:
				options.merge({"workbench_wave_coast":128,"workbench_wave_substeps":2,
					"workbench_wave_spill_launch_speed":384,"workbench_wave_spill_launch_budget":512},true)
	return {"profile":index,"options":options,"gas":false}

static func native_options(request: Variant) -> Dictionary:
	if not request is Dictionary: return {"ok":false,"reason":"Water settings must be a dictionary."}
	var settings: Dictionary = profile(0) if request.is_empty() else request.duplicate(true)
	if not settings.get("profile") is int or int(settings.profile)<0 or int(settings.profile)>=Shared.WATER_PROFILES.size():
		return {"ok":false,"reason":"Unknown Water reference profile."}
	if not settings.get("options") is Dictionary or not settings.get("gas",false) is bool:
		return {"ok":false,"reason":"Malformed Water options or gas selection."}
	var options: Dictionary = settings.options.duplicate(true)
	var allowed: Dictionary = {"workbench_wave_flow":"bool"}
	for spec: Array in GENERAL_SWITCHES+PF_SWITCHES+Shared.SPILL_SWITCHES: allowed[spec[0]]="bool"
	for spec: Array in PF_SPINS+FACE_SPINS+Shared.WAVE_SPINS+Shared.SPILL_SPINS: allowed[spec[0]]="int"
	allowed[Shared.HYBRID_SLOT_KEY]="int"
	for key: Variant in options:
		if not key is String or not allowed.has(key):
			return {"ok":false,"reason":"Unsupported Water setting: "+str(key)}
		if (allowed[key]=="bool" and not options[key] is bool) or (allowed[key]=="int" and not options[key] is int):
			return {"ok":false,"reason":"Wrong value type for Water setting: "+str(key)}
	var wave: bool = bool(options.get("workbench_wave_flow",false))
	if options.has(Shared.HYBRID_SLOT_KEY):
		if not wave or not bool(options.get("workbench_wave_hybrid",false)) or not bool(options.get("workbench_wave_spill",false)):
			return {"ok":false,"reason":"Drain slot requires enabled Wave Hybrid with Waterwall spill."}
		if int(options[Shared.HYBRID_SLOT_KEY])<0 or int(options[Shared.HYBRID_SLOT_KEY])>32:
			return {"ok":false,"reason":"Drain slot must be an integer from 0 to 32."}
	var index: int = int(settings.profile)
	if wave != bool(Shared.WATER_PROFILES[index][1]):
		return {"ok":false,"reason":"The selected reference and staged solver disagree."}
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var policy: PackedInt32Array = bridge.default_liquid_policy()
	var family: String = "freemass_v1" if wave or index==0 else "pressure_flow_v1"
	var variant: String = "reference" if family=="freemass_v1" else "cached_dormant"
	var found := false
	for choice: Dictionary in bridge.liquid_policy_assignment_choices(policy,3):
		if choice.get("family")==family and choice.get("variant")==variant and bool(choice.get("accepted",false)):
			policy=PackedInt32Array(choice.request)
			found=true
			break
	if not found: return {"ok":false,"reason":"The native catalogue does not admit this Water solver."}
	if family=="pressure_flow_v1":
		var gas: Dictionary = bridge.liquid_policy_with_pressure_gas(policy,bool(settings.get("gas",false)))
		if not bool(gas.get("accepted",false)): return {"ok":false,"reason":"Native PressureFlow gas admission refused."}
		policy=PackedInt32Array(gas.request)
	options["liquid_policy"]=policy
	return {"ok":true,"options":options,"settings":settings}

static func applied(world: Object) -> Dictionary:
	if world == null: return {}
	return {"source":"authoritative native World","tick":int(world.get_tick_index()),
		"policy":world.get_liquid_solver_policy(),"wave":world.get_wave_flow_status(),
		"workers":int(world.get_worker_threads())}
