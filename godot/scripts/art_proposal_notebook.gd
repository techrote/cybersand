extends RefCounted
## Bounded local typed geometry, never a saved native capture or permission.
## Reuse still goes through the session's fresh capture/compiler/preview owners.
const Context = preload("res://scripts/art_world_context.gd")
const Proposal = preload("res://scripts/art_authoring_proposal.gd")
const Transaction = preload("res://scripts/workbench_file_transaction.gd")
const SCHEMA := "cybersand-art-proposal-notebook-v1"
const DEFAULT_PATH := "user://art-proposal-notebook.json"
const MAX_ENTRIES := 24
const MAX_BYTES := 2097152
const MAX_COORDINATE := 65536
var path := DEFAULT_PATH

static func _failure(message: String) -> Dictionary:
	return {"ok":false,"error":message,"entries":[]}

static func payload(raw: Variant) -> Dictionary:
	# Check a value-only envelope even for saved entries. Unknown authority-bearing
	# fields are refused, not stripped and silently treated as trustworthy.
	if not raw is Dictionary or Proposal._unknown(raw,["schema","title","summary","region","assumptions","unresolved","stages"]):
		return _failure("Only typed proposal geometry can be saved; native captures, receipts and permissions are not notebook data.")
	if raw.get("schema") != Proposal.SCHEMA or not Proposal._text(raw.get("title"),128,false) \
			or not Proposal._text(raw.get("summary",""),4096) \
			or not Proposal._texts(raw.get("assumptions",[]),16,512) \
			or not Proposal._texts(raw.get("unresolved",[]),16,512):
		return _failure("Saved proposal metadata does not match the bounded Art schema.")
	var region := Proposal._rectangle(raw.get("region"))
	if not region.has_area() or region.size.x*region.size.y > Context.MAX_CAPTURE_CELLS \
			or region.position.x < 0 or region.position.y < 0 \
			or region.end.x > MAX_COORDINATE or region.end.y > MAX_COORDINATE:
		return _failure("Saved geometry needs its original bounded, nonnegative native region.")
	var stages: Variant = raw.get("stages")
	if not stages is Array or stages.is_empty() or stages.size() > Proposal.MAX_STAGES:
		return _failure("Save between one and eight finite stages.")
	var normalized: Array = []
	var seen := {}
	var operations_count := 0
	var native_operations_count := 0
	for stage: Variant in stages:
		if not stage is Dictionary or Proposal._unknown(stage,["id","title","depends_on","operations"]) \
				or not Proposal._id(stage.get("id")) or seen.has(stage.id) \
				or not Proposal._text(stage.get("title",""),128):
			return _failure("Saved stages need unique bounded IDs, titles and typed geometry.")
		var dependencies: Variant = stage.get("depends_on",[])
		if not dependencies is Array or dependencies.size() > Proposal.MAX_STAGES:
			return _failure("Saved stage dependencies are invalid.")
		var distinct := {}
		for dependency: Variant in dependencies:
			if not dependency is String or not seen.has(dependency) or distinct.has(dependency):
				return _failure("Saved dependencies must name distinct earlier stages.")
			distinct[dependency] = true
		var geometry: Variant = stage.get("operations")
		if not geometry is Array or geometry.is_empty() or geometry.size() > Proposal.MAX_OPERATIONS:
			return _failure("Saved stages need a bounded nonempty operation list.")
		var expanded_operations: Array = []
		for operation: Variant in geometry:
			var expanded := Proposal._expand(operation)
			if not expanded.get("ok",false): return _failure(str(expanded.error))
			for item: Dictionary in expanded.operations:
				# _expand validates integral fields before any cast. JSON reloads
				# numbers as floats, so identity must canonicalize all scalars.
				var canonical := Proposal._translate(item,Vector2i.ZERO)
				for parameter: String in ["radius","width","seed"]:
					if canonical.has(parameter): canonical[parameter] = int(canonical[parameter])
				for parameter: String in ["density","hardness"]:
					if canonical.has(parameter):
						var scalar: Variant = canonical[parameter]
						if not (scalar is int or scalar is float) or not is_finite(float(scalar)) or scalar < 0 or scalar > 1:
							return _failure("Saved airbrush "+parameter+" must be a finite number between 0 and 1.")
						canonical[parameter] = float(scalar)
				expanded_operations.append(canonical)
			operations_count += expanded.operations.size()
			if operations_count > Proposal.MAX_OPERATIONS:
				return _failure("Saved geometry exceeds 64 expanded operations.")
		# Reuse the ordinary primitive validator without rasterization or World
		# access. The notebook envelope is not the future native authorization region.
		var native_plan: RefCounted = Proposal.Plan.new()
		if not native_plan.configure(expanded_operations,Rect2i(0,0,MAX_COORDINATE,MAX_COORDINATE)):
			return _failure("Saved native primitive is invalid: "+str(native_plan.error))
		native_operations_count += int(native_plan.operations.size())
		if native_operations_count > Proposal.MAX_OPERATIONS:
			return _failure("Saved geometry exceeds 64 expanded native operations.")
		normalized.append({"id":str(stage.id),"title":str(stage.get("title","")),
			"depends_on":dependencies.duplicate(),"operations":expanded_operations})
		seen[stage.id] = true
	var value := {"schema":Proposal.SCHEMA,"title":str(raw.title),"summary":str(raw.get("summary","")),
		"region":[region.position.x,region.position.y,region.size.x,region.size.y],
		"assumptions":raw.get("assumptions",[]).duplicate(),"unresolved":raw.get("unresolved",[]).duplicate(),
		"stages":normalized}
	var encoded := JSON.stringify(value,"",true,true)
	if encoded.to_utf8_buffer().size() > Proposal.MAX_TEXT_BYTES:
		return _failure("Saved proposal exceeds the typed geometry byte budget.")
	return {"ok":true,"proposal":value,"id":encoded.sha256_text(),"operations":native_operations_count}

func read() -> Dictionary:
	if not FileAccess.file_exists(path): return {"ok":true,"entries":[],"error":""}
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null: return _failure("Could not open the proposal notebook. The existing file has been preserved.")
	var size := file.get_length()
	if size <= 0 or size > MAX_BYTES:
		file.close()
		return _failure("The proposal notebook is empty or exceeds 2 MiB. The existing file has been preserved.")
	var bytes := file.get_buffer(size)
	var state := file.get_error()
	file.close()
	var text := bytes.get_string_from_utf8()
	if bytes.size() != size or (state != OK and state != ERR_FILE_EOF) or text.to_utf8_buffer() != bytes:
		return _failure("The proposal notebook could not be read completely as UTF-8. The existing file has been preserved.")
	var parser := JSON.new()
	if parser.parse(text) != OK: return _failure("The proposal notebook contains invalid JSON. The existing file has been preserved.")
	var document: Variant = parser.data
	if not document is Dictionary or Proposal._unknown(document,["schema","entries"]) or document.get("schema") != SCHEMA \
			or not document.get("entries") is Array or document.entries.size() > MAX_ENTRIES:
		return _failure("Unsupported or oversized proposal notebook. The existing file has been preserved.")
	var entries: Array = []
	var ids := {}
	for raw: Variant in document.entries:
		if not raw is Dictionary or Proposal._unknown(raw,["id","label","saved_at_utc","proposal"]) \
				or not Proposal._text(raw.get("label"),128,false) or not Proposal._text(raw.get("saved_at_utc"),32,false):
			return _failure("Notebook entry metadata is invalid. The existing file has been preserved.")
		var checked := payload(raw.get("proposal"))
		if not checked.ok or raw.get("id") != checked.get("id") or ids.has(raw.get("id")):
			return _failure("Notebook geometry or its content identity is invalid. The existing file has been preserved.")
		entries.append({"id":checked.id,"label":str(raw.label),"saved_at_utc":str(raw.saved_at_utc),"proposal":checked.proposal})
		ids[checked.id] = true
	return {"ok":true,"entries":entries,"error":""}

func _write(entries: Array) -> Dictionary:
	var encoded := JSON.stringify({"schema":SCHEMA,"entries":entries},"\t",true,true)
	if encoded.to_utf8_buffer().size() > MAX_BYTES:
		return _failure("Notebook capacity is 2 MiB. Remove an unneeded saved proposal before saving.")
	return Transaction.write_text(path,encoded,MAX_BYTES)

func save_proposal(raw: Variant, label: String) -> Dictionary:
	var checked := payload(raw)
	if not checked.ok: return checked
	label = label.strip_edges()
	if not Proposal._text(label,128,false): return _failure("Give this saved proposal a name of 1–128 characters.")
	var loaded := read()
	if not loaded.ok: return loaded
	var entries: Array = loaded.entries
	var replacement := -1
	for index: int in entries.size():
		if entries[index].id == checked.id: replacement = index
	if replacement < 0 and entries.size() >= MAX_ENTRIES:
		return _failure("The notebook holds 24 proposals. Remove an unneeded entry before saving.")
	var entry := {"id":checked.id,"label":label,"saved_at_utc":Time.get_datetime_string_from_system(true),"proposal":checked.proposal}
	if replacement < 0: entries.push_front(entry)
	else: entries[replacement] = entry
	var saved := _write(entries)
	if saved.ok:
		var reloaded := read()
		if not reloaded.ok:
			return _failure("Notebook bytes were written but could not be verified on reload: "+str(reloaded.error))
		var retained := false
		for recorded: Dictionary in reloaded.entries:
			if recorded.id == checked.id and recorded.label == label: retained = true
		if not retained: return _failure("Notebook bytes were written, but the saved entry changed before reload verification. Inspect the current file before retrying.")
		saved["id"] = checked.id
	return saved

func remove(id: String) -> Dictionary:
	var loaded := read()
	if not loaded.ok: return loaded
	var entries: Array = loaded.entries
	for index: int in entries.size():
		if entries[index].id == id:
			entries.remove_at(index)
			return _write(entries)
	return _failure("That saved proposal is no longer in the notebook. Refresh the list.")

func find(id: String) -> Dictionary:
	var loaded := read()
	if not loaded.ok: return loaded
	for entry: Dictionary in loaded.entries:
		if entry.id == id: return {"ok":true,"entry":entry.duplicate(true)}
	return _failure("That saved proposal is no longer in the notebook. Refresh the list.")

func for_region(id: String, region: Rect2i, align_to_region: bool) -> Dictionary:
	var found := find(id)
	if not found.ok: return found
	var proposal: Dictionary = found.entry.proposal.duplicate(true)
	var original := Proposal._rectangle(proposal.region)
	var target := Rect2i(region.position,original.size) if align_to_region else original
	if not region.has_area() or not region.encloses(target):
		return _failure("Saved geometry does not fit inside the selected authorization region. Choose a suitable region or edit the proposal locally.")
	if align_to_region:
		var offset := target.position-original.position
		for stage: Dictionary in proposal.stages:
			for index: int in stage.operations.size():
				stage.operations[index] = Proposal._translate(stage.operations[index],offset)
		proposal.region = [target.position.x,target.position.y,target.size.x,target.size.y]
	return {"ok":true,"proposal":proposal,"label":found.entry.label,
		"translation":[target.position.x-original.position.x,target.position.y-original.position.y]}
