extends SceneTree

const Contract = preload("res://scripts/microscenario_contract.gd")


func _initialize() -> void:
	var work := Contract.base(Contract.WORKBENCH_ID)
	work.schema_version = 2
	work["extent"] = [512,512]
	work["presentation"] = {"title":"Brush","instructions":"Paint","baseline":"Blank","profile":"Test","duration_ticks":1,"regions":[]}
	work.interest.region = [0,0,512,512]
	var reference := Contract.base("reference/brush")
	for value: int in [58,(35<<16)|72,254,255,256,266,301,302,328]:
		work.rectangles = [15,12,5,6,value]
		var parsed := Contract.validate(work)
		if not parsed.ok or parsed.definition.rectangles != work.rectangles:
			push_error("Workbench lost paint value %d %s"%[value,str(parsed)])
			quit(1)
			return
		reference.rectangles = work.rectangles
		if Contract.validate(reference).ok != (value < 65536):
			push_error("Scenario paint boundary changed for %d"%value)
			quit(1)
			return
	for invalid: Variant in [10,329,(35<<16)|58,(48<<16)|254,65536,16777217,-1,71.8]:
		work.rectangles = [20,21,1,1,invalid]
		if Contract.validate(work).ok:
			push_error("Unexpected Workbench paint value "+str(invalid))
			quit(1)
			return
	print("PASS Workbench construction retains wide IDs and finish values. Scenario rectangles retain IDs.")
	quit()
