extends RefCounted
## Read-only library recommendations against one copied native inspection.
## Every suggestion returns to the existing snap preview/approval pathway.
const Module = preload("res://scripts/batch_lab/native_module.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Connections = preload("res://scripts/batch_lab/native_module_connections.gd")
const MAX_MODULES := 64
const MAX_ATTEMPTS := 32
const MAX_MATCHES := 8
const MAX_SCAN_CELLS := 262144

static func _reference(connector: Dictionary) -> Dictionary:
	return {"instance":connector.module_instance,"connector":connector.id}

static func _used_partners(target: Dictionary, inventory: Dictionary) -> int:
	var count := 0
	var reference := _reference(target)
	for contact: Dictionary in inventory.get("reserved_contacts",[]):
		if contact.get("a")==reference or contact.get("b")==reference: count+=1
	return count

static func is_target_available(target: Dictionary, inventory: Dictionary) -> bool:
	return target.get("module_format")==Module.FORMAT_V2 and _used_partners(target,inventory)<int(target.get("capacity",1))

static func suggested_target_index(inventory: Dictionary) -> int:
	var targets: Array=inventory.get("targets",[])
	for prefer_up: bool in [true,false]:
		for index: int in range(targets.size()-1,-1,-1):
			var target: Dictionary=targets[index]
			if not is_target_available(target,inventory): continue
			if prefer_up and target.get("facing")!=[0,-1]: continue
			return index
	return -1

static func _declared_match(source: Dictionary, target: Dictionary) -> bool:
	if source.get("role")!=target.get("role") or (source.get("kind")=="line")!=(target.get("kind")=="line"): return false
	var shared := false
	for tag: String in source.get("compatibility",[]):
		if tag in target.get("compatibility",[]): shared=true; break
	if not shared: return false
	var a: String=str(source.get("polarity","neutral"))
	var b: String=str(target.get("polarity","neutral"))
	return (a=="neutral" and b=="neutral") or (a=="socket" and b=="receptor") or (a=="receptor" and b=="socket")

static func _bindings(inventory: Dictionary) -> Array:
	var references: Dictionary={}
	for connector: Dictionary in inventory.targets:
		references[Module.json_bytes(_reference(connector)).get_string_from_utf8()]=true
	var bindings: Array=[]
	for contact: Dictionary in inventory.get("reserved_contacts",[]):
		if references.has(Module.json_bytes(contact.a).get_string_from_utf8()) and references.has(Module.json_bytes(contact.b).get_string_from_utf8()):
			bindings.append({"a":contact.a.duplicate(),"b":contact.b.duplicate()})
	return bindings

static func find(library: RefCounted, inventory: Dictionary, inspection: Dictionary, target: Dictionary, preferred: Vector2i) -> Dictionary:
	var refusal:={"ok":false,"matches":[],"zero_writes":true}
	if library==null or not inventory.get("ok",false) or not inspection.get("ok",false) or inspection.get("stale",true) \
		or inventory.get("source_sha256")!=inspection.get("source_sha256") or inventory.get("generation")!=inspection.get("generation"):
		refusal.reason="Inspect native targets again; the source snapshot is absent or stale."
		return refusal
	var targets: Array=inventory.get("targets",[])
	if targets.size()>Connections.MAX_CONNECTORS or target not in targets or target.get("module_format")!=Module.FORMAT_V2:
		refusal.reason="Select a current V2 native contact in a region with at most 512 connector descriptors."
		return refusal
	var matches: Array=[]
	var reasons: Array=[]
	var attempts := 0
	var scanned := 0
	var modules_seen := 0
	var truncated := false
	var bindings := _bindings(inventory)
	for summary: Dictionary in library.summaries():
		if modules_seen>=MAX_MODULES or attempts>=MAX_ATTEMPTS or matches.size()>=MAX_MATCHES:
			truncated=true
			break
		modules_seen+=1
		var module: Dictionary=library.get_module(summary.id)
		if module.get("format")!=Module.FORMAT_V2: continue
		var area := int(module.extent[0])*int(module.extent[1])
		for source: Dictionary in module.attachments:
			if not _declared_match(source,target): continue
			if attempts>=MAX_ATTEMPTS or matches.size()>=MAX_MATCHES or scanned+area>MAX_SCAN_CELLS:
				truncated=true
				break
			var controls:={"region":inspection.region,"projected_cells":inspection.cells,
				"protected":[],"clearances":[],"allowed_materials":Setup.MATERIALS.duplicate(),"max_cells":262144,
				"transforms":module.allowed_transforms.duplicate(),"source_instance":"next-part-"+str(attempts),
				"existing_connectors":targets,"bindings":bindings,"reserved_contacts":inventory.get("reserved_contacts",[]),
				"preferred_origin":[preferred.x,preferred.y],"limit":2,
				"search_budget":mini(16,int((MAX_SCAN_CELLS-scanned)/area))}
			var answer:=Connections.snap_candidates(module,str(source.id),target,controls)
			attempts+=1
			scanned+=int(answer.get("scan_cells",0))
			truncated=truncated or bool(answer.get("truncated",false))
			for candidate: Dictionary in answer.get("candidates",[]):
				matches.append({"module_id":module.id,"name":module.name,"module_sha256":module.content_sha256,
					"source_connector":source.id,"target":_reference(target),"candidate":candidate.duplicate(true),
					"clearance_count":module.clearances.size()})
				if matches.size()>=MAX_MATCHES: break
			for reason: String in answer.get("reasons",[]):
				if reason not in reasons and reasons.size()<6: reasons.append(reason)
		if scanned>=MAX_SCAN_CELLS: truncated=true; break
	return {"ok":true,"matches":matches,"attempts":attempts,"scan_cells":scanned,"modules_seen":modules_seen,
		"truncated":truncated,"reasons":reasons,"zero_writes":true,
		"source_sha256":inspection.source_sha256,"generation":inspection.generation,"region":inspection.region.duplicate(),
		"target":_reference(target),"scope":"Finite fitting suggestions on copied material, with declared contacts and clearances. Native permissions, protection and current source are rechecked by stage preview and approval."}
