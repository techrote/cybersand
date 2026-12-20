extends RefCounted

# Saved Workbench composition only. The platform's own stepped collision
# union is the landing surface, with no pad, joint, autopilot or spare clock.
const Setup = preload("res://scripts/workbench_setup.gd")
const Inlet = preload("res://scripts/pixelboat_inlet.gd")
const Scenes = preload("res://scripts/pixelboats_scenes.gd")
const SHIP := "pixelboat_platform"
const AIRCRAFT := "pxf_wisp"


static func build(policy: Variant) -> Dictionary:
	if not ClassDB.class_exists(&"CyberDemoBridge") or not ClassDB.class_exists(&"CyberAircraftStructure"): return {}
	var api: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var water := PackedInt32Array()
	for option: Dictionary in api.liquid_policy_assignment_choices(PackedInt32Array(policy),Setup.WATER):
		if option.get("family") == "freemass_v1" and option.get("variant") == "reference" and option.get("accepted",false):
			water = PackedInt32Array(option.request)
			break
	if water.is_empty(): return {}
	var checked: Dictionary = api.validate_liquid_policy(water)
	if not checked.get("accepted",false): return {}
	var doc := Scenes.create("mechanical_basin",water)
	doc.rule_radius = maxi(2,int(checked.receipt.get("minimum_rule_radius",2)))
	var sea := Scenes.waterline(Setup.extent_of(doc))
	var ship := Setup.instance(SHIP,1,Vector2(184,sea-4))
	ship.options = Inlet.options("balanced",StringName(SHIP),true)
	ship.options.hydromechanics.density = 0.032
	# The unrestrained aircraft slips aft under the trial's 1.2 × thrust.
	# Keep a working launch setting that the pilot can retune in Boating.
	ship.options.boat.thrust_multiplier = 0.8
	# Enough freeboard to take a Wisp, with the outboard foot in real Water.
	# Starting over the forward deck gives a short powered rendezvous.
	doc.actors = [ship,Setup.instance(AIRCRAFT,2,Vector2(194,sea-84))]
	doc.next_id = 3
	doc.selected = 1
	return doc
