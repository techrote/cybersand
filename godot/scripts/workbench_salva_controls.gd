extends RefCounted

# An authoring/presentation adapter inside ordinary Shared Workbench. It never
# advances physics and never touches live native World storage.
const Scenes = preload("res://scripts/workbench_salva_environments.gd")
const Presentation = preload("res://scripts/workbench_salva_presentation.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const WATER := 3
const MAX_AUTHOR_POINTS := 8192
const MAX_SHAPE_WORK := 262144
var bench: Control
var host: Control
var mode_picker: OptionButton
var scene_picker: OptionButton
var status: Label
var presentation: Control
var jet_x: SpinBox
var jet_y: SpinBox
var limit_field: SpinBox
var requested_limit := 2048
var _pending_scene: Dictionary = {}
var _pending_install := false
var _last_status_ms := -1000
var _last_snapshot: Dictionary = {}
var last_authoring: Dictionary = {}
var last_environment: Dictionary = {}

func mount(workbench: Control, pages: Dictionary) -> void:
	bench = workbench
	host = bench.host
	var solvers: Control = pages["solvers"]
	var row := HFlowContainer.new()
	solvers.add_child(row)
	solvers.move_child(row,1)
	_label(row,"Water brush ownership")
	mode_picker = OptionButton.new()
	mode_picker.name = "WaterRepresentation"
	mode_picker.add_item("Native cellular Water",0)
	mode_picker.add_item("Salva Flow · experimental",1)
	mode_picker.tooltip_text = "Salva authors particle-owned Water in this Workbench. Existing native Water retains its selected native law."
	mode_picker.item_selected.connect(func(index: int) -> void: set_enabled(index == 1))
	row.add_child(mode_picker)
	_button(row,"Particle controls",func() -> void:
		for index: int in bench.water_lab.tabs.get_tab_count():
			if bench.water_lab.tabs.get_tab_title(index) == "Salva Flow":
				bench.water_lab.select_tab(index))
	var page: Control = pages["salva"]
	var note := _label(page,"Select Salva Flow in Solvers & scenes. Water Brush, Line, Rectangle and Outline author particles; the same tools still draw native terrain when another material is selected. With Water selected, Eraser removes particles. Select Hard wall to erase terrain. Existing Play / Pause and Step advance everything together.")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row = HFlowContainer.new()
	page.add_child(row)
	_label(row,"Editable environment")
	scene_picker = OptionButton.new()
	scene_picker.name = "SalvaEnvironment"
	for scene: Dictionary in Scenes.SCENES: scene_picker.add_item(scene.label)
	row.add_child(scene_picker)
	_button(row,"Load / reset environment",func() -> void: load_environment(str(Scenes.SCENES[scene_picker.selected].id)))
	row = HFlowContainer.new()
	page.add_child(row)
	_button(row,"Choose Water brush",select_water)
	_button(row,"Clear particle liquid",clear_liquid)
	var inspect := CheckButton.new()
	inspect.text = "Inspect individual particles"
	inspect.toggled.connect(func(enabled: bool) -> void:
		if presentation != null: presentation.set_inspection(enabled))
	row.add_child(inspect)
	row = HFlowContainer.new()
	page.add_child(row)
	jet_x = _spin(row,"New liquid velocity X",0.0)
	jet_y = _spin(row,"Y",0.0)
	_button(row,"Pour at X/Y",func() -> void: author_disc(Vector2i(bench.entered_position()),WATER,int(bench._brush.value)))
	_label(row,"Particle limit")
	limit_field = SpinBox.new()
	limit_field.min_value = 64
	limit_field.max_value = MAX_AUTHOR_POINTS
	limit_field.step = 64
	limit_field.value = requested_limit
	limit_field.value_changed.connect(func(value: float) -> void: set_population_limit(int(value)))
	row.add_child(limit_field)
	_label(page,"Velocity applies only to externally authored liquid. A painted quantity is never also added as native Water. Live particles and unfinished retirement block Save; Clear or reset first. Particle Undo, Fill and mixed clipboard conversion are unsupported.").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status = _label(page,"Native Water selected. Salva is inactive.")
	status.name = "SalvaStatus"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	presentation = Presentation.new()
	presentation.name = "SalvaLiquidPresentation"
	host.world_view.add_child(presentation)
	# Native texture draws first; ordinary actor presentation stays above Water.
	if host.physical_actor_overlay != null:
		host.world_view.move_child(presentation,host.physical_actor_overlay.get_index())
	presentation.mount(host)
	presentation.hide()

func owner() -> RefCounted:
	if host == null: return null
	return host.get("workbench_salva") as RefCounted

func is_enabled() -> bool:
	var service := owner()
	return service != null and service.is_enabled()

func is_selected() -> bool:
	if host != null and host.has_method("salva_diagnostics"):
		var diagnostics: Dictionary = host.call("salva_diagnostics")
		return bool(diagnostics.get("selected",false))
	return is_enabled()

func set_enabled(enabled: bool) -> bool:
	if bench.busy() or bench.applied.is_empty():
		_sync_mode()
		return bench.refuse("Wait for Workbench to finish installing its World.")
	if not host.has_method("salva_set_enabled"):
		_sync_mode()
		return bench.refuse("This runtime does not expose the integrated Salva owner.")
	bench.cancel_stroke()
	var receipt: Dictionary = host.call("salva_set_enabled",enabled)
	_sync_mode()
	if not bool(receipt.get("accepted",false)):
		return bench.refuse(_reason_text(str(receipt.get("reason","Salva selection refused."))))
	if enabled:
		owner().set("particle_limit",requested_limit)
		select_water()
		bench.message = ("Salva Flow selected · Water tools author particles in this World. Native terrain and existing native Water keep their authority."
			if is_enabled() else "Preparing Salva Flow in this Workbench mechanical owner. Water authoring waits for admission.")
	else:
		bench.message = "Native Water authoring selected."
	return true

func set_population_limit(value: int) -> bool:
	var service := owner()
	if service != null and int(service.snapshot().get("count",0)) > value:
		limit_field.set_value_no_signal(requested_limit)
		return bench.refuse("The limit cannot be lower than the live particle population. Clear some particles first.")
	requested_limit = clampi(value,64,MAX_AUTHOR_POINTS)
	if service != null: service.set("particle_limit",requested_limit)
	return true

func _sync_mode() -> void:
	if mode_picker != null: mode_picker.select(1 if is_selected() else 0)

func select_water() -> void:
	if bench.paint_editor != null:
		bench.paint_editor.select_material(WATER)
		bench.paint_editor.select_tool("Brush")
	bench._tool.select(0)
	if not bench.applied.is_empty(): bench.applied.material = WATER

func handles_material(material: int, selected_material: int = -1) -> bool:
	if not is_selected(): return false
	if selected_material < 0:
		selected_material = int(bench.paint_editor.material_id) if bench.paint_editor != null else int(bench.applied.get("material",-1))
	return material == WATER or (material == 0 and selected_material == WATER)

func author_disc(point: Vector2i, material: int, brush_radius: int) -> bool:
	return author_job({"tool":"Brush","anchor":point,"cursor":point,"stroke":[point],"radius":brush_radius,"material":material})

func author_job(job: Dictionary) -> bool:
	var service := owner()
	if service == null or not is_enabled(): return bench.refuse("Wait for Salva Flow to join the current Workbench mechanical owner before authoring Water.")
	if bench.busy() or not host.pending_microscenario_apply.is_empty(): return bench.refuse("Wait for the current World transaction.")
	var tool := str(job.get("tool",""))
	if tool not in ["Brush","Eraser","Line","Rectangle","Outline"]:
		return bench.refuse("Salva authoring supports Brush, Eraser, Line, Rectangle and Outline. Native Fill, clipboard and Undo do not capture particles.")
	var snapshot: Dictionary = service.snapshot()
	var radius_value := maxf(0.25,float(snapshot.get("radius",4.0)))
	var geometry := _geometry(job,radius_value)
	if not geometry.get("accepted",false): return bench.refuse(str(geometry.reason))
	var material := int(job.get("material",WATER))
	var receipt: Dictionary
	if material == 0:
		var indices := PackedInt32Array()
		var positions: PackedVector2Array = snapshot.get("positions",PackedVector2Array())
		for index: int in positions.size():
			if _contains(positions[index],geometry): indices.append(index)
		if indices.is_empty():
			receipt = {"accepted":true,"removed":0,"reason":"No particles within the eraser."}
		elif service.has_method("erase_indices"):
			receipt = service.call("erase_indices",indices,int(snapshot.get("population_revision",-1)))
		else:
			return bench.refuse("This runtime does not support the particle-shape retirement contract.")
	else:
		var planned := _plan_points(geometry,snapshot,radius_value)
		if not planned.get("accepted",false): return bench.refuse(str(planned.reason))
		var velocity := Vector2(float(jet_x.value),float(jet_y.value))
		var points: PackedVector2Array = planned.points
		if points.is_empty():
			receipt = {"accepted":true,"admitted":0,"requested":0,"reason":"Existing particles already occupy this brush footprint."}
		else:
			var admitted := 0
			var declined := 0
			for start: int in range(0,points.size(),2048):
				var batch: Dictionary = service.admit(points.slice(start,mini(start+2048,points.size())),velocity)
				if not batch.get("accepted",false):
					if admitted == 0: receipt = batch
					else: receipt = {"accepted":true,"admitted":admitted,"requested":points.size(),
						"reason":"Partial placement: %d particles added; the remaining request was refused (%s)." % [admitted,_reason_text(str(batch.get("reason","")))]}
					break
				admitted += int(batch.get("admitted",0))
				declined += int(batch.get("refused_points",0))
				receipt = {"accepted":true,"admitted":admitted,"requested":points.size(),
					"reason":"%d particles added; %d occupied or unavailable placements refused." % [admitted,declined]}
	last_authoring = receipt.duplicate(true)
	last_authoring["external_authoring"] = true
	last_authoring["native_quantity_debit"] = 0
	if not receipt.get("accepted",false): return bench.refuse(_reason_text(str(receipt.get("reason","Particle authoring refused."))))
	bench.message = ("Particle retirement queued · Step or Play to confirm removal." if material == 0
		else "Particle Water authored · native Water unchanged.")
	if not str(receipt.get("reason","")).is_empty(): bench.message += " " + str(receipt.reason)
	return true

func _geometry(job: Dictionary, particle_radius: float) -> Dictionary:
	var anchor_value := Vector2(job.get("anchor",Vector2.ZERO))+Vector2(0.5,0.5)
	var cursor_value := Vector2(job.get("cursor",anchor_value-Vector2(0.5,0.5)))+Vector2(0.5,0.5)
	var tool := str(job.get("tool","Brush"))
	var brush_radius := float(job.get("radius",0))
	var samples: Array[Vector2] = []
	if tool in ["Brush","Eraser"]:
		for point: Vector2i in job.get("stroke",[]): samples.append(Vector2(point)+Vector2(0.5,0.5))
	if samples.is_empty(): samples.append(anchor_value)
	if samples.back() != cursor_value: samples.append(cursor_value)
	if samples.size() > 4096: return {"accepted":false,"reason":"Particle stroke exceeds 4096 samples."}
	var low := anchor_value.min(cursor_value)
	var high := anchor_value.max(cursor_value)
	for point: Vector2 in samples:
		low = low.min(point)
		high = high.max(point)
	var width := maxf(brush_radius,particle_radius*0.5)
	if tool in ["Rectangle","Outline"]:
		low -= Vector2(0.5,0.5)
		high += Vector2(0.5,0.5)
	else:
		low -= Vector2.ONE*width
		high += Vector2.ONE*width
	return {"accepted":true,"tool":tool,"samples":samples,"radius":width,
		"bounds":Rect2(low,high-low),"anchor":anchor_value,"cursor":cursor_value}

func _contains(point: Vector2, geometry: Dictionary) -> bool:
	var bounds: Rect2 = geometry.bounds
	if not bounds.grow(0.001).has_point(point): return false
	if geometry.tool == "Rectangle": return true
	if geometry.tool == "Outline":
		return minf(minf(point.x-bounds.position.x,bounds.end.x-point.x),
			minf(point.y-bounds.position.y,bounds.end.y-point.y)) <= float(geometry.radius)
	var samples: Array = geometry.samples
	if samples.size() == 1: return point.distance_squared_to(samples[0]) <= float(geometry.radius)*float(geometry.radius)
	for index: int in samples.size()-1:
		var from: Vector2 = samples[index]
		var difference: Vector2 = Vector2(samples[index+1])-from
		var weight := clampf((point-from).dot(difference)/maxf(difference.length_squared(),0.000001),0.0,1.0)
		if point.distance_squared_to(from+difference*weight) <= float(geometry.radius)*float(geometry.radius): return true
	return false

func _plan_points(geometry: Dictionary, snapshot: Dictionary, particle_radius: float) -> Dictionary:
	var spacing := particle_radius*2.0
	var bounds: Rect2 = geometry.bounds
	var extent := Vector2(Setup.extent_of(bench.applied))
	bounds = bounds.intersection(Rect2(Vector2.ZERO,extent))
	if not bounds.has_area(): return {"accepted":false,"reason":"Particle brush is outside the World."}
	var low := Vector2i((bounds.position/spacing).floor())
	var high := Vector2i((bounds.end/spacing).ceil())
	var work := (high.x-low.x+1)*(high.y-low.y+1)*maxi(1,geometry.samples.size())
	if work > MAX_SHAPE_WORK: return {"accepted":false,"reason":"Particle shape planning budget reached; draw a smaller shape."}
	var occupied := {}
	var existing: PackedVector2Array = snapshot.get("positions",PackedVector2Array())
	for point: Vector2 in existing:
		var key := Vector2i((point/spacing).floor())
		if not occupied.has(key): occupied[key] = []
		occupied[key].append(point)
	var points := PackedVector2Array()
	for y: int in range(low.y,high.y+1):
		for x: int in range(low.x,high.x+1):
			var point := (Vector2(x,y)+Vector2(0.5,0.5))*spacing
			if not _contains(point,geometry) or not Rect2(Vector2.ZERO,extent).has_point(point): continue
			if _near_existing(point,occupied,spacing): continue
			points.append(point)
			if points.size() > MAX_AUTHOR_POINTS: return {"accepted":false,"reason":"Particle shape exceeds the 8192-particle authoring bound."}
	# A one-cell brush still authors one particle; its physical radius is fixed
	# by the actual mechanical World and is shown in the readback.
	if points.is_empty() and bounds.size.x < spacing and bounds.size.y < spacing:
		var point: Vector2 = geometry.anchor
		if not _near_existing(point,occupied,spacing): points.append(point)
	return {"accepted":true,"points":points}

func _near_existing(point: Vector2, occupied: Dictionary, spacing: float) -> bool:
	var key := Vector2i((point/spacing).floor())
	for y: int in range(-1,2):
		for x: int in range(-1,2):
			for other: Vector2 in occupied.get(key+Vector2i(x,y),[]):
				if point.distance_squared_to(other) < spacing*spacing*0.81: return true
	return false

func clear_liquid() -> bool:
	var service := owner()
	if service == null or not service.has_owned_liquid():
		bench.message = "No particle liquid to clear."
		return true
	var receipt: Dictionary = service.clear()
	if not receipt.get("accepted",false): return bench.refuse(str(receipt.get("reason","Particle removal refused.")))
	bench.message = "Particle removal queued. Play or Step to acknowledge retirement before saving or changing ownership."
	return true

func save_block_reason() -> String:
	var service := owner()
	if not _pending_scene.is_empty(): return "Wait for the particle environment to finish installing before saving."
	if service != null and service.has_owned_liquid():
		return "Save refused: particle-owned liquid is not captured by authored native saves. Clear the particles and acknowledge retirement with Step, or reset the World first."
	return ""

func load_environment(id: String) -> bool:
	if bench.busy() or bench._liquids == null: return bench.refuse("Wait for the Workbench owner transaction.")
	var environment := Scenes.create(id,PackedInt32Array(bench.applied.get("liquid_policy",[])))
	if environment.is_empty(): return bench.refuse("Unknown integrated Salva environment.")
	if not bench.apply(environment.setup): return false
	_pending_scene = environment
	_pending_install = true
	bench.message = "Preparing native terrain for "+str(Scenes.description(id).label)+"…"
	return true

func installed(candidate: Dictionary) -> void:
	if not _pending_scene.is_empty():
		var requested: Dictionary = _pending_scene.setup
		if candidate.get("extent",[]) == requested.extent and candidate.get("edits",[]) == requested.edits \
				and candidate.get("actors",[]) == requested.actors:
			_pending_install = false
		else:
			# New/Load cannot inherit an older environment's deferred seeds.
			_pending_scene.clear()
			_pending_install = false
	if presentation != null: presentation.clear()

func _finish_environment() -> void:
	if _pending_scene.is_empty() or _pending_install or bench.busy(): return
	if not set_enabled(true): return
	# Enable may have admitted a retained owner reconstruction. Seed only after
	# the actual successor and its native collider packet are ready.
	if not is_enabled() or host.rapier_bridge.pending_hard_surface_chunks() > 0: return
	var environment := _pending_scene
	var service := owner()
	var seeded := 0
	for region: Rect2 in environment.regions:
		var job := {"tool":"Rectangle","anchor":Vector2i(region.position),
			"cursor":Vector2i(region.end)-Vector2i.ONE,"material":WATER,"radius":0}
		if not author_job(job):
			_pending_scene.clear()
			return
		seeded += int(service.snapshot().get("count",0))
	bench._set_view(environment.camera_origin,environment.view_size)
	last_environment = {"id":environment.id,"seeded_count":seeded,"native_setup":environment.setup.duplicate(true)}
	bench.message = str(environment.help)
	_pending_scene.clear()

func refresh() -> void:
	if host == null: return
	if _pending_install and host.pending_microscenario_apply.is_empty() and bench._pending_request_serial == 0:
		_pending_scene.clear()
		_pending_install = false
	_finish_environment()
	var service := owner()
	if service != null:
		_last_snapshot = service.snapshot()
		presentation.present(_last_snapshot)
	elif presentation != null: presentation.clear()
	if Time.get_ticks_msec()-_last_status_ms < 200: return
	_last_status_ms = Time.get_ticks_msec()
	_sync_mode()
	if not is_enabled():
		status.text = ("Preparing Salva Flow in this Workbench mechanical owner…"
			if is_selected() else "Native Water authoring selected · Salva is inactive.")
		return
	status.text = "Salva Flow · %d particles · %d retiring · radius %.3f cells · %d completed mechanical steps · %.6f s advanced\nObservation %.3f ms · particle presentation %.3f ms. Native and particle Water coexist under separate ownership; this is not a qualified Hybrid Flow mode." % [
		int(_last_snapshot.get("count",0)),int(_last_snapshot.get("pending_retire",0)),float(_last_snapshot.get("radius",0.0)),
		int(_last_snapshot.get("steps",0)),float(_last_snapshot.get("advanced_seconds",0.0)),
		float(_last_snapshot.get("observation_usec",0))/1000.0,float(presentation.last_render_usec)/1000.0]
	var reason := str(_last_snapshot.get("reason",_last_snapshot.get("fault","")))
	if host.rapier_bridge.pending_hard_surface_chunks() > 0:
		status.text += "\nInstalling native terrain boundaries; particle authoring waits for completion."
	elif not str(_last_snapshot.get("fault","")).is_empty(): status.text += "\n"+str(_last_snapshot.fault)

func _reason_text(reason: String) -> String:
	match reason:
		"terrain_not_committed": return "Native terrain is still being installed. Wait for the current terrain update."
		"population_boundary_unavailable": return "Wait for the current mechanical step or particle retirement to complete."
		"particle_capacity": return "Particle capacity reached. Increase the limit or clear some liquid."
		"occupied_or_capacity": return "The brush footprint is occupied by terrain, bodies or particles, or the particle limit was reached."
		"clear_particle_liquid_and_complete_its_retirement_first": return "Clear the particle liquid and press Step to confirm its retirement before returning to native Water authoring."
		"workbench_physical_owner_unavailable": return "The shared Workbench mechanical owner is not ready yet."
	return reason

func _label(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	parent.add_child(label)
	return label

func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void:
		bench._commit_field(button.get_viewport())
		action.call())
	parent.add_child(button)
	return button

func _spin(parent: Control, text: String, value: float) -> SpinBox:
	_label(parent,text)
	var spin := SpinBox.new()
	spin.min_value = -600
	spin.max_value = 600
	spin.step = 10
	spin.value = value
	parent.add_child(spin)
	return spin
