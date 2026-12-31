extends RefCounted

# Optional, closed Setup extension. Locations are Play cells. Links use
# stable installation IDs and zero-based indices in the liquid gate list.
const Fleet = preload("res://scripts/pressure_fleet.gd")
const Threats = preload("res://scripts/pressure_threats.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const AREAS := ["cache","mill","basin","west","east","exit"]
const NUMBERS := ["version","required","material","hopper","store","dry","gate","spill","left","right","bypass"]
const FLAGS := ["mission","hazards","heal","collect","supply","hud"]


static func fresh() -> Dictionary:
	return {"version":1,"mission":false,"hazards":true,"heal":true,"collect":true,"supply":true,"hud":true,
		"required":3,"material":146,"hopper":0,"store":0,"dry":8,"gate":-1,"spill":-1,"left":-1,"right":-1,
		"bypass":0,"cache":[0,0,16,16],"mill":[0,0,16,16],"basin":[0,0,16,16],
		"west":[0,0,16,16],"east":[0,0,16,16],"exit":[0,0,16,16],
		"fleet":Fleet.fresh(),"threats":Threats.fresh()}


static func tune(handling: Dictionary) -> void:
	# Short run-outs before lift openings, more low-speed steering in
	# rubble. These are authored banks. Original and older starts stay put.
	handling.arcade.merge({"brake":920,"reverse":1810,"air":540,"lead":135,"buffer":175},true)
	handling.physical.merge({"brake":250,"reverse":780,"air":215,"lead":100,"jump":84},true)


static func build(setup: Dictionary) -> void:
	var factory = load("res://scripts/workbench_setup.gd")
	setup.sandbox_capacity = factory.SandboxCapacity.defaults()
	setup.sandbox_capacity.merge({"logical_limit":12,"body_limit":96,"proxy_limit":128},true)
	var value := fresh()
	value.merge({"mission":true,"hopper":1,"store":6,"gate":0,"spill":1,"left":2,"right":3,"bypass":2,
		"cache":[470,316,30,22],"mill":[1485,540,4,11],"basin":[708,784,52,30],
		"west":[459,210,50,36],"east":[1489,210,50,36],"exit":[1636,730,72,52]},true)
	for pad: Array in [["midge",1086,547,0],["needle",760,439,3],["kestrel",1330,438,2],["midge",872,779,0]]:
		var why := Fleet.enlist(setup,value.fleet,pad[0],Vector2(pad[1],pad[2]),pad[3])
		assert(why.is_empty(),why)
	value.threats = Threats.district()
	var starts := [Vector2(562,324),Vector2(1542,536),Vector2(685,768)]
	for i: int in starts.size():
		var foe: Dictionary = factory.instance("acrobat",setup.next_id,starts[i])
		Threats.prepare(foe,value.threats.units[i].kind)
		setup.actors.append(foe)
		setup.next_id += 1
	# A loaded thrust-axis hauler has its own native material store on the
	# service deck. Keep the established pad and encounter IDs stable.
	var cargo := Fleet.enlist(setup,value.fleet,"pxf_helix",Vector2(858,230),2)
	assert(cargo.is_empty(),cargo)
	var deck: Dictionary = setup.deckwalker
	preload("res://scripts/pressure_combat.gd").equip(deck,setup.actors[0])
	tune(deck.handling)
	deck.health = 6
	deck.recovery = 9
	deck.pressure = value


static func problem(value: Variant, setup: Dictionary) -> String:
	var keys := AREAS+NUMBERS+FLAGS+["fleet","threats"]
	if not value is Dictionary or value.size()!=keys.size() or not value.has_all(keys):
		return "Incomplete Pressure rules."
	if not setup.deckwalker.has("industry"): return "Pressure needs Equipment Lab enabled."
	for key: String in FLAGS:
		if not value[key] is bool: return "Invalid Pressure option "+key
	for key: String in NUMBERS:
		if not Fleet._integer(value[key],-1,2147483646): return "Use integers for Pressure rules."
	if value.version!=1 or value.required<1 or value.required>3 or value.bypass<0 or value.bypass>3 \
			or value.dry<1 or value.dry>16 or not Stock.MATERIALS.has(int(value.material)):
		return "Check mission version, jobs, sample threshold and salvage material."
	var extent := Vector2i(setup.extent[0],setup.extent[1])
	for key: String in AREAS:
		var box: Variant = value[key]
		if not box is Array or box.size()!=4: return "Choose a rectangle for "+key
		for i: int in 4:
			if not Fleet._integer(box[i],int(i>=2),8192): return "Check "+key+" bounds."
		if box[0]+box[2]>extent.x or box[1]+box[3]>extent.y: return "Place "+key+" inside the canvas."
	if value.basin[2]<4 or value.basin[3]<4: return "Water sample needs at least 4 × 4 cells."
	var gates := {}
	for key: String in ["gate","spill","left","right"]:
		var index := int(value[key])
		if index==-1: continue
		if gates.has(index) or index>=setup.get("equipment",{}).get("valves",[]).size():
			return "Choose different installed valves or −1 to unlink."
		gates[index] = true
	for key: String in ["hopper","store"]:
		if value[key]==0: continue
		var found := false
		for unit: Dictionary in setup.deckwalker.industry.machines.units:
			if unit.id==value[key] and unit.kind=="hopper" and (key!="hopper" or unit.material==value.material):
				found = true
		if not found: return "Assign an existing compatible "+key+" or use 0."
	var why := Fleet.problem(value.fleet,setup)
	if not why.is_empty(): return why
	return Threats.problem(value.threats,setup.actors,setup.deckwalker.actor)


static func canonical(value: Dictionary) -> void:
	for key: String in NUMBERS: value[key] = int(value[key])
	for key: String in AREAS: value[key] = Array(PackedInt32Array(value[key]))
	value.fleet = Fleet.canonical(value.fleet)
	value.threats = Threats.canonical(value.threats)


static func area(box: Array) -> Rect2:
	return Rect2(box[0],box[1],box[2],box[3])


static func probes(value: Dictionary) -> Array:
	var result := []
	var box := area(value.basin)
	for y: int in 4:
		for x: int in 4:
			result.append(Vector2i(box.position+box.size*Vector2(x+0.5,y+0.5)/4.0))
	return result
