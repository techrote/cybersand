extends SceneTree

# WB800 cross-runtime digest witness: deterministic Workbench prepared
# construction + commit + ticks under the loaded runtime, printing every
# identity a physical-hash change could affect. Run under the B and C DLLs and
# diff the DIGEST lines.

const Setup = preload("res://scripts/workbench_setup.gd")
const Contract = preload("res://scripts/microscenario_contract.gd")

var bridge: Object
var checked: Dictionary

func mixed(side: int) -> Dictionary:
	var setup: Dictionary = Setup.fresh(bridge.default_liquid_policy(),Vector2i(side,side))
	if side == 2048:
		setup.edits = [[0,side-16,side,16,58],[0,0,16,side,58],[side-16,0,16,side,58],
			[32,side-240,112,224,3],[160,side-80,144,64,3],[320,side-48,side-336,32,3],
			[256,side-112,8,96,58],[112,side-272,112,8,58],
			[768,side-192,192,176,CyberCellWorld.SAND],[1104,side-256,16,240,58],[1120,side-224,224,208,3],
			[600,900,40,3]]
	else:
		setup.edits = [[0,side-8,side,8,58],[0,0,8,side,58],[side-8,0,8,side,58],
			[24,side-200,160,190,3],[220,side-120,8,112,58],[260,side-60,200,50,3],[300,200,60,60,CyberCellWorld.SAND]]
	return setup

func run_case(label: String, side: int, wave: bool, ticks: int) -> void:
	var setup := mixed(side)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not world.diagnostic_reset({"workers":4}):
		print("DIGEST %s reset_failed" % label); return
	var options := {"workbench_extent":Vector2i(side,side),"workbench_response":str(setup.response),
		"workbench_sample":{"session":1,"epoch":1,"states":PackedFloat64Array(),
			"geometry":PackedFloat64Array(),"bodies":[],"emitters":[]},
		"region":PackedInt32Array([0,0,side,side]),"intent":"exploratory","definition_hash":checked.hash}
	if wave: options.workbench_wave_flow = true
	var runs := PackedInt32Array(Setup.rectangles(setup).runs)
	var token: int = bridge.prepare_liquid_world(world,runs,checked.transport.packed,
		PackedInt32Array(checked.definition.water_semantics),PackedInt32Array(),
		PackedInt32Array(setup.liquid_policy),options)
	if token <= 0:
		print("DIGEST %s prepare_refused %s" % [label,bridge.get_last_error()]); return
	if not bridge.commit_liquid_world(world,token):
		print("DIGEST %s commit_refused %s" % [label,bridge.get_last_error()]); return
	var receipt: Dictionary = world.get_applied_liquid_construction_receipt()
	var keys: Array = receipt.keys()
	keys.sort()
	for key: Variant in keys:
		var value: Variant = receipt[key]
		var text: String
		if value is String or value is int or value is bool or value is float: text = str(value)
		else: text = str(value).sha256_text()
		print("DIGEST %s receipt.%s=%s" % [label,key,text])
	print("DIGEST %s t0 physical=%s version=%s" % [label,str(world.get_physical_state_hash()),str(world.get_physical_state_hash_version())])
	for t: int in range(1,ticks+1):
		world.simulation_tick()
		if t % 10 == 0 or t == ticks:
			print("DIGEST %s t%d physical=%s" % [label,t,str(world.get_physical_state_hash())])

func _initialize() -> void:
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	checked = Contract.validate(Contract.parse(FileAccess.get_file_as_string(
		"res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	print("DIGEST runtime compression=%s" % CyberDemoBridge.get_sha256_compression())
	run_case("mixed2048-wave",2048,true,30)
	run_case("mixed2048-plain",2048,false,20)
	run_case("wave512",512,true,60)
	print("DIGEST done")
	quit(0)
