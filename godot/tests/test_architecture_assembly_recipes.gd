extends SceneTree
## Independent static graph/bounds controls. These do not claim native execution.
const Catalogue=preload("res://scripts/batch_lab/native_module_catalogue.gd")
const Parts=preload("res://scripts/batch_lab/architecture_workflow_parts.gd")
const Recipes=preload("res://scripts/batch_lab/architecture_assembly_recipes.gd")
const Module=preload("res://scripts/batch_lab/native_module.gd")
const Compiler=preload("res://scripts/batch_lab/architecture_stage_plan.gd")
var checks:=0
var failures: Array[String]=[]

func _initialize() -> void:
	run.call_deferred()

func check(value: bool,label: String) -> bool:
	checks+=1
	if not value: failures.append(label); push_error("ARCHITECTURE_ASSEMBLY_RECIPES: "+label)
	return value

func occupied(cells: PackedByteArray) -> int:
	var count:=0
	for offset: int in range(0,cells.size(),2):
		if cells.decode_u16(offset)!=0: count+=1
	return count

func component_count(cells: PackedByteArray, extent: Vector2i) -> int:
	var visited:=PackedByteArray()
	visited.resize(extent.x*extent.y)
	var components:=0
	for at: int in visited.size():
		if visited[at]!=0 or cells.decode_u16(at*2)==0: continue
		components+=1
		var queue:=PackedInt32Array([at])
		visited[at]=1
		var head:=0
		while head<queue.size():
			var current:=queue[head]
			head+=1
			var point:=Vector2i(current%extent.x,int(current/extent.x))
			for delta: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var adjacent:=point+delta
				if not Rect2i(Vector2i.ZERO,extent).has_point(adjacent): continue
				var next:=adjacent.y*extent.x+adjacent.x
				if visited[next]==0 and cells.decode_u16(next*2)!=0:
					visited[next]=1
					queue.append(next)
	return components

func run() -> void:
	var initial_region:=Rect2i(16,16,128,128)
	var fit:=Recipes.placement_in_region("pier-gallery",initial_region)
	check(fit.get("ok",false) and fit.anchor==[56,122] and initial_region.encloses(Compiler.rect(fit.bounds)),"default region fits the whole gallery recipe by moving only its foundation anchor")
	check(initial_region==Rect2i(16,16,128,128),"fitting does not enlarge the selected region")
	var too_small:=Recipes.placement_in_region("twin-pier-span",initial_region)
	check(not too_small.ok and too_small.needed_size==[144,128],"five-part recipe explains the minimum explicit region resize")
	check(Recipes.placement_in_region("twin-pier-span",Rect2i(16,16,144,128)).ok,"explicitly wider region can contain the complete twin-pier recipe")
	check(not Recipes.placement_in_region("unknown",initial_region).ok,"anchor assistance refuses unknown recipe")
	var original:=Catalogue.template_library()
	var additions:=Parts.template_library()
	if not check(original.get("ok",false) and additions.get("ok",false),"both source libraries validate"): finish(); return
	check(original.library.count()==40 and additions.library.count()==2,"original forty and separate two-part extension")
	for summary: Dictionary in additions.library.summaries():
		check(not summary.get("native_readback_verified",true),"projected part carries no volatile native qualification: "+str(summary.id))
		var module: Dictionary=additions.library.get_module(summary.id)
		check(module.provenance.native_construction_status=="not-executed","source provenance is explicit: "+str(summary.id))
		check(original.library.add(module).ok,"new identity added without changing the original catalogue: "+str(summary.id))
	check(original.library.count()==42,"combined library has forty-two distinct source identities")
	var gallery: Dictionary=original.library.get_module("bearing-cable-gallery")
	var span: Dictionary=original.library.get_module("twin-bearing-truss")
	check(occupied(Module.validate(gallery).cells)==934,"gallery has the independently counted 934 cells")
	check(occupied(Module.validate(span).cells)==1877,"span has the independently counted 1877 cells")
	check(component_count(Module.validate(gallery).cells,Vector2i(96,36))==1,"complete gallery geometry is one four-neighbour component")
	check(component_count(Module.validate(span).cells,Vector2i(120,40))==1,"complete lattice span is one four-neighbour component")
	var required:=0
	for connector: Dictionary in span.attachments:
		if connector.required:
			required+=1
			check(connector.contact.policy=="full" and connector.contact.minimum_cells==24,"each span bearing requires its whole 24-cell face")
	check(required==2,"two distinct required span bearings")
	for index: int in Recipes.IDS.size():
		var built:=Recipes.plan(Recipes.IDS[index],original.library,Vector2i(200,250),Rect2i(128,128,256,256),"static-"+str(index))
		if not check(built.get("ok",false),"finite connected recipe admitted: "+Recipes.IDS[index]): continue
		check(built.stage_count==[3,5][index] and built.approval_policy=="each_stage","native approval remains per stage")
		var prior: Array=[]
		for stage: Dictionary in built.plan.stages:
			check(stage.depends_on==prior,"ordered dependencies retain every earlier native stage")
			check(not str(stage.get("title","")).is_empty() and stage.title!=stage.id,"routine stage review has a meaningful title instead of a generated identity")
			check(stage.materials==[28,58] and stage.budget.max_checked_cells<=4800,"finite material and per-stage cell bounds")
			prior.append(stage.id)
		var layout:=Recipes.declared_layout(built.plan,original.library)
		if not check(layout.get("ok",false),"declared layout resolves its explicit connector graph"): continue
		check(layout.zero_writes and not layout.native_verified,"declared image is not native evidence")
		check(layout.occupied_cells==[2486,4981][index],"complete declared geometry has independently counted occupancy")
		check(component_count(layout.cells,Compiler.rect(layout.region).size)==1,"complete declared multipart arrangement forms one face-connected component")
		check(layout.declared_contacts.size()==[2,4][index],"complete declared graph has the expected separate bindings")
		for contact: Dictionary in layout.declared_contacts:
			check(contact.cell_count==24 and contact.contract=="face-adjacent-grid-v2","complete 24-cell face contact in proposed graph")
		var altered: Dictionary=built.plan.duplicate(true)
		altered.stages.back().modules[0].module_sha256="0".repeat(64)
		check(not Recipes.declared_layout(altered,original.library).get("ok",true),"changed module identity refuses the arrangement")
		altered=built.plan.duplicate(true)
		altered.stages.back().modules[0].placement.origin[1]+=1
		check(not Recipes.declared_layout(altered,original.library).get("ok",true),"one-cell contact displacement cannot silently remain a matched assembly")
	check(not Recipes.plan("unknown",original.library,Vector2i(200,250),Rect2i(128,128,256,256)).ok,"unknown recipe refused")
	check(not Recipes.plan("pier-gallery",original.library,Vector2i(10,10),Rect2i(0,0,64,64)).ok,"region is never silently expanded")
	check(not Recipes.plan("pier-gallery",original.library,Vector2i(200,250),Rect2i(128,128,256,256),"unsafe/id").ok,"malformed instance namespace refused")
	var malformed:={"format":Compiler.FORMAT,"id":"bad","intent":"bad","stages":[{"id":"part","depends_on":[]}],"recipe_bounds":[0,0,32,32]}
	check(not Recipes.declared_layout(malformed,original.library).get("ok",true),"malformed arrangement refuses without promoting geometry")
	finish()

func finish() -> void:
	print("ARCHITECTURE_ASSEMBLY_RECIPES: %d checks, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
