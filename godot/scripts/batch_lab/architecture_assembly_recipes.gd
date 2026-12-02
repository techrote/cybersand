extends RefCounted
## Finite proposals over the existing module and stage compilers. The arrangement
## image is declared geometry, not a native preflight or construction grant.
const Compiler = preload("res://scripts/batch_lab/architecture_stage_plan.gd")
const Module = preload("res://scripts/batch_lab/native_module.gd")
const Connections = preload("res://scripts/batch_lab/native_module_connections.gd")
const IDS := ["pier-gallery","twin-pier-span"]
const NAMES := ["Pier and bearing gallery · 3 stages","Twin-pier crossing · 5 stages"]
const MAX_PARTS := 5

static func descriptions() -> Array:
	return [
		{"id":IDS[0],"name":NAMES[0],"stages":3,"extent":[96,116],"anchor_offset":[24,100],
			"module_ids":["stepped-foundation","tapered-pier","bearing-cable-gallery"],
			"summary":"Foundation → tapered pier → gallery with one required 24-cell bearing. The anchor is the foundation's top-left cell."},
		{"id":IDS[1],"name":NAMES[1],"stages":5,"extent":[144,120],"anchor_offset":[0,104],
			"module_ids":["stepped-foundation","tapered-pier","twin-bearing-truss"],
			"summary":"Two foundations → two piers → lattice span with two required 24-cell bearings. The anchor is the western foundation's top-left cell."}
	]

static func placement_in_region(recipe_id: String, region: Rect2i) -> Dictionary:
	var index:=IDS.find(recipe_id)
	if index<0: return _failure("Choose a bounded assembly recipe.")
	var descriptor: Dictionary=descriptions()[index]
	var extent:=Vector2i(descriptor.extent[0],descriptor.extent[1])
	var needed:=Vector2i(maxi(region.size.x,extent.x),maxi(region.size.y,extent.y))
	if region.size.x<extent.x or region.size.y<extent.y:
		return {"ok":false,"reason":"This recipe needs at least %d × %d cells; the selected region is %d × %d. Explicitly resize the region or choose a smaller recipe." % [extent.x,extent.y,region.size.x,region.size.y],
			"needed_size":[needed.x,needed.y],"zero_writes":true}
	var top_left:=region.position+Vector2i(int((region.size.x-extent.x)/2),int((region.size.y-extent.y)/2))
	var anchor:=top_left+Vector2i(descriptor.anchor_offset[0],descriptor.anchor_offset[1])
	return {"ok":true,"anchor":[anchor.x,anchor.y],"bounds":Compiler.rect_array(Rect2i(top_left,extent)),"zero_writes":true}

static func _failure(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason,"zero_writes":true}

static func _binding(a: String, face_a: String, b: String, face_b: String) -> Dictionary:
	return {"a":{"instance":a,"connector":face_a},"b":{"instance":b,"connector":face_b}}

static func _stage(library: RefCounted, module_id: String, instance: String, origin: Vector2i,
		region: Rect2i, previous: Array, bindings: Array, title: String) -> Dictionary:
	var module: Dictionary=library.get_module(module_id)
	var stage := Compiler.stage_defaults(instance,region)
	stage.title=title
	stage.intent=title
	stage.depends_on=previous.duplicate()
	stage.materials=[28,58]
	stage.budget.max_checked_cells=int(module.extent[0])*int(module.extent[1])
	stage.modules=[{"module_id":module_id,"module_sha256":module.content_sha256,"instance_id":instance,
		"placement":{"origin":[origin.x,origin.y],"transform":"identity","palette":{}}}]
	stage.module_bindings=bindings.duplicate(true)
	stage.expected_effects="One pinned module. Native preview computes the exact changes; actual connector contacts require readback."
	return stage

static func plan(recipe_id: String, library: RefCounted, anchor: Vector2i, region: Rect2i, nonce := "review") -> Dictionary:
	var index := IDS.find(recipe_id)
	if index<0 or library==null: return _failure("Choose one of the two bounded assembly recipes.")
	if not Module.identifier(nonce) or nonce.length()>24: return _failure("Assembly identity must fit 24 identifier characters.")
	if region.size.x<1 or region.size.y<1 or region.size.x>512 or region.size.y>512:
		return _failure("Choose an allowed World region of at most 512 × 512 cells.")
	var required: Dictionary={"stepped-foundation":[48,16],"tapered-pier":[24,64]}
	required["bearing-cable-gallery" if index==0 else "twin-bearing-truss"]=[96,36] if index==0 else [120,40]
	for id: String in required:
		var module: Dictionary=library.get_module(id)
		if module.is_empty(): return _failure("Add curated templates first. This recipe needs "+id+".")
		var valid := Module.validate(module)
		if not valid.get("ok",false) or module.extent!=required[id] or module.format!=Module.FORMAT_V2 or "identity" not in module.allowed_transforms:
			return _failure("The recipe requires the current bounded extent and identity placement of "+id+". Inspect the library revision.")
	var bounds := Rect2i(anchor+Vector2i(-24,-100),Vector2i(96,116)) if index==0 else Rect2i(anchor+Vector2i(0,-104),Vector2i(144,120))
	if not region.encloses(bounds):
		return _failure("Assembly footprint X%d Y%d W%d H%d is outside the allowed region. Move its foundation anchor or explicitly adjust the region." % [bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y])
	var prefix := "assembly-"+nonce
	var stages: Array=[]
	var earlier: Array=[]
	var west_foot := prefix+"-west-foot"
	var west_pier := prefix+"-west-pier"
	stages.append(_stage(library,"stepped-foundation",west_foot,anchor,region,earlier,[],"Place the western bearing foundation."))
	earlier.append(west_foot)
	if index==0:
		stages.append(_stage(library,"tapered-pier",west_pier,anchor+Vector2i(12,-64),region,earlier,
			[_binding(west_pier,"foot",west_foot,"bearing")],"Join the tapered pier to the foundation's full bearing."))
		earlier.append(west_pier)
		var gallery := prefix+"-gallery"
		stages.append(_stage(library,"bearing-cable-gallery",gallery,anchor+Vector2i(-24,-100),region,earlier,
			[_binding(gallery,"pier-bearing",west_pier,"head")],"Attach the gallery's full underside bearing to the verified pier."))
	else:
		var east_foot := prefix+"-east-foot"
		var east_pier := prefix+"-east-pier"
		stages.append(_stage(library,"stepped-foundation",east_foot,anchor+Vector2i(96,0),region,earlier,[],"Place the eastern bearing foundation."))
		earlier.append(east_foot)
		stages.append(_stage(library,"tapered-pier",west_pier,anchor+Vector2i(12,-64),region,earlier,
			[_binding(west_pier,"foot",west_foot,"bearing")],"Join the western pier to its verified foundation."))
		earlier.append(west_pier)
		stages.append(_stage(library,"tapered-pier",east_pier,anchor+Vector2i(108,-64),region,earlier,
			[_binding(east_pier,"foot",east_foot,"bearing")],"Join the eastern pier to its verified foundation."))
		earlier.append(east_pier)
		var span := prefix+"-span"
		stages.append(_stage(library,"twin-bearing-truss",span,anchor+Vector2i(12,-104),region,earlier,
			[_binding(span,"west-bearing",west_pier,"head"),_binding(span,"east-bearing",east_pier,"head")],
			"Join both required span bearings to the two verified native piers."))
	var value:={"format":Compiler.FORMAT,"id":prefix,"name":NAMES[index],"intent":descriptions()[index].summary,
		"stages":stages,"recipe_id":recipe_id,"recipe_bounds":Compiler.rect_array(bounds),
		"provenance":{"kind":"bounded-connected-module-recipe","native_status":"proposed","model_calls":0},
		"scope":"Per-stage native inspection, approval and readback. Declared contacts are not physical-support certificates."}
	var checked := Compiler.validate_plan(value)
	if not checked.get("ok",false): return checked
	var maximum := 0
	for stage: Dictionary in stages: maximum+=int(stage.budget.max_checked_cells)
	return {"ok":true,"plan":checked.plan,"plan_sha256":checked.plan_sha256,"bounds":value.recipe_bounds,
		"stage_count":stages.size(),"maximum_checked_cells":maximum,"zero_writes":true,"approval_policy":"each_stage"}

static func declared_layout(value: Dictionary, library: RefCounted) -> Dictionary:
	if library==null: return _failure("Choose the library used by this assembly proposal.")
	var valid := Compiler.validate_plan(value)
	if not valid.get("ok",false): return valid
	if value.stages.size()>MAX_PARTS: return _failure("The assembly arrangement is bounded to five parts.")
	var bounds := Compiler.rect(value.get("recipe_bounds"))
	if bounds.size.x<1 or bounds.size.y<1 or bounds.size.x>512 or bounds.size.y>512:
		return _failure("The arrangement needs a bounded declared footprint.")
	var cells := PackedByteArray()
	cells.resize(bounds.get_area()*2)
	var connectors: Array=[]
	var bindings: Array=[]
	var clearances: Array=[]
	var count := 0
	for stage: Dictionary in value.stages:
		if not stage.get("modules") is Array or stage.modules.size()!=1 or not stage.modules[0] is Dictionary:
			return _failure("An assembly arrangement has one pinned part per stage.")
		var reference: Dictionary=stage.modules[0]
		if not reference.has_all(["module_id","module_sha256","instance_id","placement"]) or not Module.identifier(reference.instance_id) or not reference.placement is Dictionary:
			return _failure("Assembly parts need a pinned identity and typed placement.")
		var module: Dictionary=library.get_module(reference.module_id)
		if module.get("content_sha256")!=reference.module_sha256: return _failure("A recipe part changed; review the assembly again.")
		var compiled := Module.compile(module,reference.placement,{"region":bounds,"allowed_materials":[28,58],"protected":[],"max_cells":262144})
		if not compiled.get("ok",false): return compiled
		for offset: int in range(0,compiled.cells.size(),3):
			var local := Vector2i(compiled.cells[offset],compiled.cells[offset+1])-bounds.position
			var at := (local.y*bounds.size.x+local.x)*2
			if cells.decode_u16(at)!=0: return _failure("Declared recipe parts overlap. No assembly was admitted.")
			cells.encode_u16(at,int(compiled.cells[offset+2]))
			count+=1
		for connector: Dictionary in compiled.connections:
			var item:=connector.duplicate(true)
			item.module_instance=reference.instance_id
			connectors.append(item)
		bindings.append_array(stage.get("module_bindings",[]))
		clearances.append_array(compiled.clearances)
	for raw: Array in clearances:
		var clearance:=Compiler.rect(raw)
		for y: int in range(clearance.position.y,clearance.end.y):
			for x: int in range(clearance.position.x,clearance.end.x):
				var local:=Vector2i(x,y)-bounds.position
				if cells.decode_u16((local.y*bounds.size.x+local.x)*2)!=0:
					return _failure("Declared assembly violates a part's clearance.")
	var connected:=Connections.resolve(connectors,bindings,{"region":Compiler.rect_array(bounds),"projected_cells":cells})
	if not connected.get("ok",false): return connected
	return {"ok":true,"cells":cells,"region":Compiler.rect_array(bounds),"occupied_cells":count,
		"declared_contacts":connected.contacts,"zero_writes":true,"native_verified":false,
		"scope":"Declared arrangement only, on an empty drawing plane. Existing World material, ownership and protection have not been inspected; preview each native stage."}
