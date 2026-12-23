extends RefCounted

## Large authored maps, one for each way of moving. A map is an ordinary four-layer start: its Play
## cells, looks, actors and Course are all editable, and nothing here ticks, spawns or draws.
## Files are made by tools/exemplar_maps/maps.py.
const Setup = preload("res://scripts/workbench_setup.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const FOLDER := "res://data/exemplar_maps"
const MAPS := [
	["kernel","Deep Kernel · Afterimage","Fall through seven biomes of a dead mine to the machine at the bottom. Best with Lighting on."],
	["blackwater","Blackwater Nine · boats","Run a flooded canal city by boat: open the dock, ride the lock surge, light the harbour."],
	["slagline","Slagline · tanks","Drive a dead motorway through a live foundry. Every gap is closed by a reaction you set off."],
	["stack","Stack Nine · flyers","Climb two kilometres of tower, storm drain and hive in a hover craft."],
	["nullgarden","Null Garden · Afterimage","Run, slide and bullet-jump through a flooded biology lab that comes apart behind you."],
]

static func read(id: String) -> Dictionary:
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(FOLDER.path_join(id+".json")))
	if not row is Dictionary or row.get("format") != "cybersand-exemplar-map" or int(row.get("version",0)) != 1: return {"error":"That map file is missing or from another version."}
	if int(row.looks) > CyberMaterialFinish.VERSION: return {"error":"That map uses a newer material look catalogue."}
	var cells := FileAccess.get_file_as_bytes(FOLDER.path_join(id+".play")).decompress(int(row.play.bytes),FileAccess.COMPRESSION_DEFLATE)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	if not cells.is_empty(): hash.update(cells)
	if cells.size() != int(row.play.bytes) or hash.finish().hex_encode() != str(row.play.sha256): return {"error":"The map's Play cells are damaged."}
	row["cells"] = cells
	return row

static func make(row: Dictionary, policy: PackedInt32Array) -> Dictionary:
	var size := Vector2i(int(row.extent[0]),int(row.extent[1]))
	var setup: Dictionary = Setup.fresh(policy,size)
	setup.brush = 4
	for a: Dictionary in row.actors:
		var actor: Dictionary = Setup.instance(str(a.model),setup.actors.size()+1,Vector2(a.x,a.y))
		if a.has("angle"): actor["spawn_rotation_degrees"] = float(a.angle)
		if a.has("assist"): actor.pixelflyers.merge({"assistance":str(a.assist),"unlimited_energy":true,"impact_damage":false,"environment_damage":false},true) # a long climb, not a fuel or repair puzzle
		setup.actors.append(actor)
	setup.next_id = setup.actors.size()+1
	setup.selected = 1 if not setup.actors.is_empty() else 0
	Setup.stamp_looks(setup,true)
	if not row.route.is_empty(): setup[Setup.ROUTE_EVENTS] = row.route.duplicate(true)
	var document: Dictionary = Document.default_document(size)
	document.presentation.enabled = true
	document.presentation.parallax_strength = float(row.parallax)
	document.presentation.fog_strength = float(row.fog)
	# Dressing sits exactly on the Play grid, so rails and ladders stay with their floors.
	for look: Array in [["scripted",0.0],["effects",0.08],["background",0.8]]:
		var plane: Dictionary = Document.plane(document,look[0])
		plane.depth = look[1]
		plane.rectangles = row.planes[look[0]]
	if not row.atmosphere.is_empty():
		document.atmosphere.enabled = true
		document.atmosphere.effects = row.atmosphere
	return {"layered":true,"setup":Setup.canonical_start(setup),"generated":{},"document":Document.canonical(document),
		"baseline":{"schema":1,"extent":size,"cells":row.cells,"sha256":str(row.play.sha256)}}

static func open(wb: Control, id: String) -> bool:
	if wb.applied.is_empty(): return _install(wb,id,"")
	if not wb.host.paused or wb.busy() or wb._camera_gesture_active():
		return wb.refuse("Pause and finish edits before opening a map.")
	var layers: Node = wb.ensure_strata()
	var dialog := ConfirmationDialog.new()
	dialog.transient = true
	dialog.exclusive = true
	dialog.title = "Open this map?"
	dialog.dialog_text = "Replace the current map and its layers?\nUnsaved changes will be lost."
	dialog.ok_button_text = "Open map"
	dialog.confirmed.connect(_install.bind(wb,id,layers.replacement_fence()),CONNECT_DEFERRED)
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible: dialog.queue_free())
	wb.add_child(dialog)
	dialog.popup_centered()
	return true

static func _install(wb: Control, id: String, fence: String) -> bool:
	if not is_instance_valid(wb) or not wb.is_inside_tree(): return false
	var layers: Node = wb.ensure_strata()
	if not fence.is_empty() and (not wb.host.paused or wb.busy() or wb.modal_input_blocked() or fence != layers.replacement_fence()):
		return wb.refuse("The map changed. Open it again to confirm.")
	var row := read(id)
	if row.has("error"): return wb.refuse(row.error)
	var policy: PackedInt32Array = wb._liquids.bridge.default_liquid_policy()
	if not wb.applied.is_empty(): policy = PackedInt32Array(wb.applied.liquid_policy)
	if not layers.load_document(make(row,policy)): return wb.refuse("Map refused: "+str(wb.message))
	wb._pending_pilot_id = 1
	_present.call_deferred(wb,row,wb._pending_request_serial)
	return true

static func _present(wb: Control, row: Dictionary, serial: int) -> void:
	while is_instance_valid(wb) and wb.is_inside_tree() and wb._pending_request_serial == serial: await wb.get_tree().process_frame
	if not is_instance_valid(wb) or not wb.is_inside_tree() or wb.host._microscenario_request_serial != serial: return
	wb._name.text = str(row.id)
	wb._set_view(Vector2(row.view[0],row.view[1]),Vector2i(int(row.view[2]),int(row.view[3])))
	if row.has("lighting"): wb.lighting.suggest(row.lighting)
	wb.message = str(row.title)+" · "+str(row.about)
