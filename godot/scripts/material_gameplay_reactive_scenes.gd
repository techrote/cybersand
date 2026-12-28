extends RefCounted

# MATERIAL-INTERACTION-AND-GAMEPLAY-LABORATORY-001, reactive environments.
# Finite Setup-v2 authoring only. Native World owns every subsequent conversion,
# displacement and lifetime; nothing replenishes, animates or fabricates results.
const Setup = preload("res://scripts/workbench_setup.gd")
const IDS := ["mig001_cinderwater_foundry", "mig001_saltworks_reservoir"]
const EXTENT := Vector2i(1024,512)

static func descriptions() -> Array:
	return [
		{"id":IDS[0],"label":"Material gameplay · Cinderwater Foundry",
			"help":"Release the hillside cooling reservoir, ignite the gas bell, then try an emergency deluge. Water travel down the long spillway needs several thousand ticks; observe through4800. Starts paused.",
			"selected_material":3,"brush":3},
		{"id":IDS[1],"label":"Material gameplay · Saltworks Reservoir",
			"help":"Open the upper sluice, compare loose and solid salt, then breach the acid drain. WaveFlow has an observed static-partner chemistry gap; retain adverse results. Starts paused.",
			"selected_material":3,"brush":3},
	]

static func has_scene(id: String) -> bool:
	return id in IDS

static func create(id: String, policy: PackedInt32Array) -> Dictionary:
	if not has_scene(id): return {}
	var data := Setup.fresh(policy,EXTENT)
	data.material = Setup.WATER
	data.brush = 3
	var edits: Array = data.edits
	if id == IDS[0]: _foundry(edits)
	else: _saltworks(edits)
	return data

static func metadata(id: String) -> Dictionary:
	if not has_scene(id): return {}
	var common := {
		"seed":0,
		"seed_context":"Fixed authored geometry; no procedural RNG or native seed override.",
		"extent":[1024,512],
		"configuration":{
			"recommended_water_solver":"WaveFlow",
			"policy_application":"Retains the explicit policy supplied by the Workbench; recipe never changes solver defaults.",
			"sand_wetting":false,"absorption_mechanisms":0,"behaviour_profiles":false,
			"pf_gas":"not required; ordinary local gases are authored material cells",
			"native_workers":"Record the applied worker count for each execution.",
			"thermal_scope":"Authored contact, lifetime and discrete phase rules; no thermodynamic energy-conservation claim."
		},
		"observation_ticks":[0,180,181,360,600,601,900,901,1200],
		"repeat_protocol":"Reload the same authored start with the same complete Water policy and workers, apply the same edits after the named completed tick, and compare outcomes in at least two independent executions.",
		"stability_limit":"Ordinary static building cells do not acquire rigid-body structural mechanics from their appearance."
	}
	if id == IDS[0]:
		common.merge({"title":"Cinderwater Foundry",
			"observation_ticks":[0,180,181,360,600,601,720,900,901,1200,2400,3600,4800],
			"question":"Can one cooling-water release reshape a furnace while finite gas, oil sorption and an emergency deluge produce distinct local consequences?",
			"material_ids":[0,1,2,3,8,16,28,35,36,43,50,53,57,58,62,64,65,66,68,69,71,73,76,77,79,80,81,88,97,100,103,104,117,120,128,132,137],
			"source_expected_products":[4,6,13,22,29,48,65,134,135,136],
			"initial_processes":["Oil reaches the Aerogel filter; each successful sorption consumes one Oil/Vapour neighbour and converts an Aerogel cell to Resin.",
				"The small molten-glass pool touches Lava and can remain hot; the cooling release is finite.",
				"FuelGas rises inside the closed bell; no pressure vessel rupture or real gas equation of state is implied."],
			"optional_comparison":"Repeat only the cooling-release sequence with an explicit bounded PressureFlow profile; keep wetting, gas policy, workers and geometry matched. Do not combine measurements across solver identities."},true)
	else:
		common.merge({"title":"Saltworks Reservoir",
			"question":"Does a finite fresh-water release change its route by weathering salt, earth and an abandoned settling installation, and what does a later acid breach actually remove?",
			"material_ids":[0,1,2,3,12,23,28,32,38,39,43,50,56,58,62,64,65,68,69,71,73,76,77,79,81,88,97,98,99,100,102,103,106,107,109,117],
			"source_expected_products":[4,14,20,23,24,29,37,65],
			"initial_processes":["Upper Water touches both loose Salt and RockSaltBlock. Compare their actual outcomes: bulk-Water scheduling may leave a static partner inactive despite a declared pair reaction.",
				"The downstream ToxicSludge pool remains separated until Water arrives.",
				"The acid vessel uses native Wall for its wetted liner; ChemicalGlass is visual external cladding, not assumed acid-proof."],
			"optional_comparison":"Repeat static Water-contact observations with explicit freemass_v1 to examine the witnessed WaveFlow scheduling gap. Wet Sand is a separate optional configuration: moisture consumes no Water mass, and ordinary saves refuse unsupported experimental state."},true)
	return common

static func interventions(id: String) -> Array:
	if id == IDS[0]:
		return [
			{"id":"open_cooling_sluice","title":"Open cooling sluice","at_tick":180,
				"edits":[[228,132,7,65,0]],
				"expected_source_behavior":"The retained Water head discharges down the copper-lined spillway. Native Water/Lava contact replaces the roles with Steam/Lava Crust; Water/MoltenGlass gives Steam/Glass. A cooled crust may obstruct subsequent flow."},
			{"id":"ignite_gas_bell","title":"Ignite gas bell","at_tick":600,
				"edits":[[819,207,4,4,6]],
				"expected_source_behavior":"An explicit four-cell-square Fire intervention meets persistent FuelGas inside the bell. FuelGas converts locally to Fire; resulting Smoke has its ordinary bounded lifetime. A visual flash alone does not establish a pressure blast."},
			{"id":"deluge_service_trench","title":"Deluge service trench","at_tick":900,
				"edits":[[752,370,100,8,3]],
				"expected_source_behavior":"Add exactly800 authored full-Water cells above the finite oil/filter trench. Water can displace Oil and extinguish hot neighbours. Aerogel sorption and later Resin curing use their actual native kernels; count those products separately."},
		]
	if id == IDS[1]:
		return [
			{"id":"open_saltworks_sluice","title":"Open saltworks sluice","at_tick":180,
				"edits":[[281,191,7,54,0]],
				"expected_source_behavior":"The finite upper reservoir enters the descending channel. Loose Salt can make Brine. Static Water/RockSalt, earth and iron pairs are declared but were inactive in the WaveFlow witness; compare explicit freemass_v1 before expecting those conversions. Preserve the failed WaveFlow expectations as evidence."},
			{"id":"breach_acid_drain","title":"Breach acid drain","at_tick":600,
				"edits":[[840,195,6,8,0]],
				"expected_source_behavior":"A finite Acid charge falls onto the chalk/marble service ledge and lower installation. Specific pairs can produce Foam/Salt/Dust or Smoke/Rust. Acid's broad finite-strength kernel also removes most non-Wall materials; products alone do not identify the exact consuming path."},
			{"id":"cut_lower_silt_bank","title":"Cut lower silt bank","at_tick":900,
				"edits":[[727,405,18,39,0]],
				"expected_source_behavior":"Remove an18-by39 authored strip from the lower retaining bank to give liquid another route. When Water reaches ToxicSludge, the current pair converts both cells to Water. Brine is a distinct partner and must not be assumed to perform that conversion."},
		]
	return []

static func _r(e: Array, x: int, y: int, w: int, h: int, material: int) -> void:
	if w > 0 and h > 0: e.append([x,y,w,h,material])

static func _line(e: Array, a: Vector2i, b: Vector2i, width: int, material: int) -> void:
	var distance := maxi(absi(b.x-a.x),absi(b.y-a.y))
	for step: int in range(0,distance+1,maxi(1,width-1)):
		var point := Vector2(a).lerp(Vector2(b),float(step)/float(maxi(1,distance)))
		_r(e,int(point.x),int(point.y),width,width,material)

static func _ellipse(e: Array, x: int, y: int, w: int, h: int, material: int) -> void:
	for row: int in range(h):
		var yn := (float(row)+0.5)/float(h)*2.0-1.0
		var half := int(sqrt(maxf(0.0,1.0-yn*yn))*float(w)*0.5)
		_r(e,x+w/2-half,y+row,half*2,1,material)

static func _roof(e: Array, x: int, y: int, w: int, h: int, material: int) -> void:
	for step: int in range(0,w,4):
		var distance := absf(float(step)/float(w)-0.5)*2.0
		_r(e,x+step,y+int(distance*float(h)),4,5,material)

static func _rail(e: Array, x: int, y: int, w: int, material: int = 50) -> void:
	_r(e,x,y,w,2,material)
	for at: int in range(x,x+w,18): _r(e,at,y,2,16,material)

static func _lamp(e: Array, x: int, y: int, material: int = 79) -> void:
	_r(e,x-2,y-2,12,7,62)
	_r(e,x,y,8,2,material)

static func _ground(e: Array) -> void:
	# A rock foundation with a visible irregular horizon, not a sample tray.
	for x: int in range(0,1024,4):
		var y := 466+int(8.0*sin(float(x)*0.023)+4.0*sin(float(x)*0.071))
		_r(e,x,y,4,512-y,100)
		_r(e,x,y,4,3,65)
	_r(e,0,0,2,512,1)
	_r(e,1022,0,2,512,1)
	_r(e,0,510,1024,2,1)

static func _foundry(e: Array) -> void:
	_ground(e)
	# Hillside reservoir and its stepped rock buttress.
	for x: int in range(2,270,4):
		var top := 228+int(float(x)*0.73)+int(7.0*sin(float(x)*0.045))
		_r(e,x,top,4,476-top,100)
		_r(e,x,top,4,3,97)
	_r(e,38,66,7,140,58)
	_r(e,38,197,197,9,58)
	_r(e,228,66,7,140,62)
	_r(e,45,83,183,114,3)
	_r(e,34,59,207,7,62)
	_rail(e,44,42,184)
	_r(e,228,128,7,69,73)
	_r(e,217,126,11,4,76)
	_r(e,235,126,10,4,76)
	_lamp(e,207,72,77)
	for x: int in [61,117,173]: _r(e,x,206,7,25,58)
	# Open gravity spillway: a credible route into the furnace mouth.
	_line(e,Vector2i(234,203),Vector2i(432,331),5,53)
	_line(e,Vector2i(235,209),Vector2i(431,337),3,65)
	for step: int in range(0,5):
		var sx := 255+step*28
		var sy := 221+step*20
		_r(e,sx,sy+5,4,447-sy,57)
		_r(e,sx-3,442,10,5,58)
	# Broken high roof, tall working chimney and a clear central opening.
	# Leave the spillway's real passage open below the upper facade pier.
	_r(e,302,99,8,134,57)
	_r(e,306,99,405,7,64)
	_r(e,316,108,361,2,65)
	for x: int in range(326,700,46): _line(e,Vector2i(x,107),Vector2i(x+32,134),3,62)
	_r(e,694,99,10,248,57)
	_r(e,643,39,13,262,57)
	_r(e,674,39,13,262,57)
	_r(e,639,35,52,6,62)
	_r(e,656,42,18,259,0)
	for y: int in range(72,286,29): _r(e,641,y,48,3,65)
	# A service balcony stops short of the wet spillway.
	_r(e,352,174,236,8,62)
	_rail(e,352,158,236)
	_r(e,355,182,4,60,50)
	_r(e,580,182,4,60,50)
	_lamp(e,372,185)
	_lamp(e,543,185)
	_line(e,Vector2i(361,242),Vector2i(478,282),4,68)
	_r(e,478,282,4,65,68)
	_r(e,490,282,3,55,69)
	# Low furnace with distinct firebrick lining, glass stock and unfired clay.
	_r(e,393,351,10,105,104)
	_r(e,393,448,286,8,104)
	_r(e,668,330,11,126,104)
	_r(e,403,414,265,34,8)
	_r(e,456,402,158,12,36)
	for x: int in [430,481,532,583]:
		_r(e,x,380,18,22,120)
		_r(e,x+1,376,16,4,35)
	_r(e,624,393,32,21,103)
	_r(e,402,451,266,3,76)
	_r(e,400,457,270,7,58)
	# Wall-mounted gantry and suspended mould rack; static cells stay static.
	_r(e,490,268,144,6,62)
	_r(e,492,274,3,54,50)
	_r(e,627,274,3,54,50)
	_r(e,499,324,124,6,66)
	for x: int in range(508,617,23): _r(e,x,316,10,8,28)
	_lamp(e,603,281)
	# Gas bell joined to the service district, with an intact roof and floor.
	_ellipse(e,754,170,184,64,71)
	_ellipse(e,760,176,172,52,0)
	_r(e,754,202,6,108,71)
	_r(e,932,202,6,108,71)
	_r(e,754,304,184,6,62)
	_r(e,760,204,172,27,132)
	_r(e,772,178,148,26,0)
	# A flat inner cap retains a useful readable gas volume below the dome.
	_r(e,760,202,172,2,62)
	_r(e,796,310,7,48,68)
	_r(e,889,310,7,48,68)
	_r(e,804,353,88,5,69)
	_r(e,802,349,12,10,73)
	_lamp(e,925,317,80)
	# Drain and sorbent trench: finite Oil touches an Aerogel filter at rest.
	_r(e,715,397,7,59,58)
	_r(e,715,448,286,8,58)
	_r(e,994,397,7,59,58)
	_r(e,722,420,272,28,16)
	_r(e,856,417,23,31,137)
	_r(e,879,444,110,4,117)
	_r(e,726,449,264,2,76)
	_r(e,723,389,80,8,81)
	_r(e,899,389,94,8,88)
	_rail(e,720,373,82)
	_rail(e,900,373,94)
	for x: int in [738,978]: _r(e,x,310,4,78,62)
	_r(e,721,310,274,5,64)
	_r(e,939,235,54,4,68)
	_r(e,989,235,4,152,68)
	_r(e,935,233,10,8,73)
	_lamp(e,748,319)
	_lamp(e,966,319)
	# Foreground service stairs and scattered, naturally settled granular debris.
	for step: int in range(7): _r(e,284+step*13,442-step*8,16,5,62)
	_r(e,282,447,116,5,58)
	for x: int in range(306,389,4):
		var height := maxi(2,19-absi(x-349)/3)
		_r(e,x,442-height,4,height,2)
	_r(e,697,450,11,14,43)
	_r(e,705,445,6,19,128)

static func _saltworks(e: Array) -> void:
	_ground(e)
	# Limestone roof with stepped caverns, thin hanging mineral ledges and shafts.
	for x: int in range(2,1022,4):
		var depth := 30+int(11.0*sin(float(x)*0.018)+7.0*sin(float(x)*0.057))
		_r(e,x,0,4,depth,38)
		_r(e,x,depth,4,2,99)
	for index: int in range(17):
		var x := 22+index*59
		var height := 13+(index*17)%34
		for inset: int in range(0,12,2): _r(e,x+inset,28,24-inset*2,height-inset,38)
	# Elevated lake and hillside: contact salt makes early unassisted change.
	for x: int in range(2,289,4):
		var top := 247+int(float(x)*0.53)+int(5.0*sin(float(x)*0.041))
		_r(e,x,top,4,479-top,39)
		_r(e,x,top,4,4,56)
	_r(e,28,101,8,153,38)
	_r(e,28,245,260,9,38)
	_r(e,281,104,7,150,62)
	_r(e,36,139,245,106,3)
	_r(e,68,229,74,16,106)
	_r(e,140,235,55,10,106)
	# Loose salt is an active partner; the adjacent solid lens is the contrast.
	_r(e,210,222,25,20,23)
	_r(e,281,187,7,58,73)
	_r(e,272,184,26,4,76)
	_rail(e,35,103,244)
	_r(e,31,121,251,5,62)
	_lamp(e,257,128,77)
	# The spillway bends past weatherable banks and exposed abandoned supports.
	_line(e,Vector2i(288,250),Vector2i(467,337),5,39)
	for step: int in range(0,9):
		var x := 304+step*18
		var y := 261+step*9
		_r(e,x,y+5,9,6,109 if step%2 == 0 else 102)
		_r(e,x,y+11,5,454-y,38)
	_r(e,440,339,46,9,103)
	_r(e,446,348,6,73,102)
	# Settling hall: angled roof, sparse columns and weatherable floor patches.
	_roof(e,474,136,270,38,64)
	_r(e,490,173,8,175,43)
	_r(e,724,173,8,175,43)
	_r(e,498,173,226,5,62)
	_r(e,506,179,3,89,50)
	_r(e,714,179,3,89,50)
	_r(e,503,268,215,7,62)
	_rail(e,503,252,215)
	_lamp(e,526,281)
	_lamp(e,688,281)
	_r(e,496,349,231,8,58)
	_r(e,516,349,58,8,107)
	_r(e,574,349,62,8,102)
	_r(e,636,349,60,8,109)
	_r(e,509,357,6,87,117)
	_r(e,699,357,6,87,117)
	_line(e,Vector2i(515,361),Vector2i(698,418),3,50)
	_r(e,536,287,149,5,68)
	_r(e,681,287,4,47,68)
	_r(e,540,293,5,39,69)
	_r(e,675,327,15,7,73)
	# Two connected low basins; the silt bank is deliberately weatherable.
	_r(e,465,404,8,52,58)
	_r(e,465,448,526,8,58)
	_r(e,984,367,7,89,58)
	for x: int in range(474,728,4):
		var high := 7+int(8.0*(1.0+sin(float(x)*0.035)))
		_r(e,x,448-high,4,high,2)
	_r(e,727,405,18,43,109)
	_r(e,745,438,239,10,32)
	_r(e,776,427,18,11,117)
	_r(e,891,422,13,16,28)
	_r(e,915,430,42,8,106)
	# Narrow timber inspection route with an erodible plaster reveal.
	_r(e,744,363,239,6,81)
	_r(e,754,369,5,50,88)
	_r(e,971,369,5,62,88)
	_rail(e,747,347,235)
	_r(e,766,369,8,37,107)
	# Suspended service vessel. Only its inner Wall liner is acid-resistant.
	_r(e,801,107,78,6,62)
	_r(e,803,113,4,90,71)
	_r(e,875,113,4,90,71)
	_r(e,807,113,4,90,1)
	_r(e,871,113,4,90,1)
	_r(e,807,195,68,8,1)
	_r(e,811,136,60,59,12)
	_r(e,835,196,16,6,76)
	_r(e,840,195,6,8,1)
	_r(e,815,203,5,56,62)
	_r(e,864,203,5,56,62)
	_r(e,804,259,76,5,62)
	_r(e,835,259,18,5,0)
	_lamp(e,884,117)
	# A chalk/marble work ledge lies directly under the breach, not in a tray.
	_r(e,796,294,90,10,99)
	_r(e,819,304,23,17,98)
	_r(e,848,304,22,17,99)
	_r(e,790,291,6,37,62)
	_r(e,886,291,6,37,62)
	_r(e,790,328,102,4,62)
	_r(e,828,328,30,4,0)
	_line(e,Vector2i(891,290),Vector2i(951,247),4,68)
	_r(e,950,212,4,39,68)
	_r(e,943,207,17,7,73)
	# Moss, fallen timber and detached rock establish an overgrown working place.
	for x: int in range(61,268,27): _r(e,x,255+(x*3)%16,17,2,97)
	_r(e,355,437,48,6,88)
	_line(e,Vector2i(356,432),Vector2i(397,413),4,88)
	_r(e,376,448,31,8,98)
	_r(e,942,456,47,6,43)
	_r(e,447,421,14,9,65)
