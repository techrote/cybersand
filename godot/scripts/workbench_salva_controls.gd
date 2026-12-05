extends RefCounted

# An authoring/presentation adapter inside ordinary Shared Workbench. It never
# advances physics and never touches live native World storage.
const Scenes = preload("res://scripts/workbench_salva_environments.gd")
const Presentation = preload("res://scripts/workbench_salva_presentation.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const WATER := 3
const OIL := 16
# Native Oil's palette colour (material_appearance_lut 16) and a lighter crest.
const OIL_BODY := Color("4b4348")
const OIL_CREST := Color("7a6c6f")
const MAX_AUTHOR_POINTS := 8192
const MAX_SHAPE_WORK := 262144
var bench: Control
var host: Control
var mode_picker: OptionButton
var contact_toggle: CheckButton
var scene_picker: OptionButton
var status: Label
var presentation: Control
var hybrid_status: Label
var hybrid_presentation: Control
var oil_presentation: Control
var _last_oil_snapshot: Dictionary = {}
var _hybrid_environment: Dictionary = {}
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
var _pending_start_load := false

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
	# Salva core (2026-12-05): big particles cost about as much per tick as the
	# same Water area of small ones but give a bolder, sloshier bulk; one
	# interpolated pixel surface hides the particles.
	_label(row,"Particle size")
	var size_picker := OptionButton.new()
	size_picker.name = "SalvaParticleSize"
	for radius: int in range(1, 21):
		size_picker.add_item("%d%s" % [radius, " · fine" if radius <= 4 else (" · globules" if radius >= 12 else "")], radius)
	size_picker.select(size_picker.get_item_index(int(host.salva_particle_radius())) if host.has_method("salva_particle_radius") else 0)
	size_picker.tooltip_text = "Particle radius in cells. Bigger particles: fewer of them, fewer solver segments, bolder motion. Size 3 at 2 steps costs about a third more than size 5; size 2 is expensive and can leak through thin walls. Changing size needs no particle Water present (Clear particle liquid first)."
	size_picker.item_selected.connect(func(index: int) -> void:
		var receipt: Dictionary = host.salva_set_particle_radius(float(size_picker.get_item_id(index)))
		if not receipt.get("accepted", false):
			size_picker.select(size_picker.get_item_index(int(host.salva_particle_radius())))
		bench.message = str(receipt.get("reason", "")))
	row.add_child(size_picker)
	_label(row,"Steps per tick")
	var steps_picker := OptionButton.new()
	steps_picker.name = "SalvaStepsPerTick"
	steps_picker.add_item("Auto",0)
	for steps: int in [1, 2, 3, 4, 6, 8]: steps_picker.add_item(str(steps),steps)
	steps_picker.select(steps_picker.get_item_index(int(host.salva_steps_override())) if host.has_method("salva_steps_override") else 0)
	steps_picker.tooltip_text = "Salva solver steps per native tick. Auto follows the particle size (2 → 4, 3 → 2, 4 → 4, 5–6 → 2, 7+ → 1). Fewer steps cost less; too few can let fast particles pass thin walls. Applies from the next tick."
	steps_picker.item_selected.connect(func(index: int) -> void:
		bench.message = str(host.salva_set_steps(steps_picker.get_item_id(index)).get("reason","")))
	row.add_child(steps_picker)
	_label(row,"Collider quality")
	var quality := OptionButton.new()
	quality.name = "SalvaColliderQuality"
	for item: Array in [[-1,"Auto · 4-cell"],[0,"Exact native"],[1,"Adaptive · exact hard / packed powder"],[2,"2-cell"],[4,"4-cell"],[8,"8-cell"],[16,"16-cell"]]:
		quality.add_item(item[1],item[0])
	quality.select(quality.get_item_index(int(host.salva_boundary_block())))
	quality.tooltip_text = "Adaptive preserves hard-cell passages and merges exact occupied rectangles; packed powder is approximate. Conservative interaction domains are shown in the status; fixed-region Hybrid Water remains separate. Clear liquid before switching."
	quality.item_selected.connect(func(index: int) -> void:
		var receipt: Dictionary = host.salva_set_boundary_block(quality.get_item_id(index))
		if not receipt.get("accepted",false): quality.select(quality.get_item_index(int(host.salva_boundary_block())))
		bench.message = str(receipt.get("reason","")))
	row.add_child(quality)
	_button(row,"Load start as particles",load_start_as_particles).tooltip_text = "Reload this start with its native Water replaced by particle Water of the chosen size (one even lattice). Terrain and other materials stay native."
	row = HFlowContainer.new()
	page.add_child(row)
	_button(row,"Choose Water brush",select_water)
	_button(row,"Choose Oil brush",select_water.bind(OIL)).tooltip_text = "Paint Salva Oil: a lighter, thicker particle liquid that floats on particle Water."
	_button(row,"Clear particle liquid",clear_liquid).tooltip_text = "Clear externally authored particle Water and Oil. Transferred native Water uses its conservative return controls below."
	var inspect := CheckButton.new()
	inspect.text = "Inspect individual particles"
	inspect.toggled.connect(func(enabled: bool) -> void:
		if presentation != null: presentation.set_inspection(enabled)
		if hybrid_presentation != null: hybrid_presentation.set_inspection(enabled)
		if oil_presentation != null: oil_presentation.set_inspection(enabled))
	row.add_child(inspect)
	row = HFlowContainer.new()
	page.add_child(row)
	jet_x = _spin(row,"New liquid velocity X",0.0)
	jet_y = _spin(row,"Y",0.0)
	_button(row,"Pour at Workbench position",func() -> void: author_disc(Vector2i(bench.entered_position()),WATER,int(bench._brush.value))).tooltip_text = "Uses the ordinary Workbench placement X/Y fields. The adjacent X/Y values here are initial velocity."
	_label(row,"Particle limit")
	limit_field = SpinBox.new()
	limit_field.min_value = 64
	limit_field.max_value = MAX_AUTHOR_POINTS
	limit_field.step = 64
	limit_field.value = requested_limit
	limit_field.value_changed.connect(func(value: float) -> void: set_population_limit(int(value)))
	row.add_child(limit_field)
	_label(page,"Velocity applies only to externally authored liquid. A painted quantity is never also added as native Water. External particles block Save until cleared or reset; transferred Water must complete conservative return. Particle Undo, Fill and mixed clipboard conversion are unsupported.").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status = _label(page,"Native Water selected. Salva is inactive.")
	status.name = "SalvaStatus"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(page,"Hybrid Waterworks · experimental fixed-region exchange")
	_label(page,"Load Hybrid Waterworks above to select its native FreeMass reservoir and fixed transfer regions. Transfer debits native Water before admission. Downstream return waits for actual particle retirement before native credit. External brush liquid remains a separate quantity. No momentum or thermal transfer is claimed.").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row = HFlowContainer.new()
	page.add_child(row)
	for amount: int in [1,4,8]:
		_button(row,"Transfer %d" % amount,hybrid_transfer.bind(amount))
		_button(row,"Return downstream %d" % amount,hybrid_return.bind(amount,false))
	row = HFlowContainer.new()
	page.add_child(row)
	_button(row,"Return all transferred Water",hybrid_return.bind(64,true))
	_button(row,"Retry native deposit",hybrid_retry_deposit)
	contact_toggle = CheckButton.new()
	contact_toggle.name = "SalvaConservativeContactExchange"
	contact_toggle.text = "Auto contact + journaled downstream settling"
	contact_toggle.tooltip_text = "Hybrid Waterworks, radius 4 FreeMass only. Native contact suggestions request one calibrated particle through the existing journal; downstream calm transferred particles return only after confirmed retirement. External Water/Oil stay separate."
	contact_toggle.toggled.connect(_set_contact_exchange)
	row.add_child(contact_toggle)
	_label(page,"Return all is explicit recovery to the fixed native destination. If paused, Step to acknowledge retirement. An occupied destination retains the quantity in escrow; clear valid native capacity and Retry native deposit. Transferred liquid blocks Save and World replacement until every quantity has returned.").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hybrid_status = _label(page,"Hybrid exchange is inactive. Ordinary Salva Flow does not imply hybrid conversion.")
	hybrid_status.name = "HybridWaterStatus"
	hybrid_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	presentation = Presentation.new()
	presentation.name = "SalvaLiquidPresentation"
	host.world_view.add_child(presentation)
	# Native texture draws first; ordinary actor presentation stays above Water.
	if host.physical_actor_overlay != null:
		host.world_view.move_child(presentation,host.physical_actor_overlay.get_index())
	presentation.mount(host)
	presentation.hide()
	# One bounded batch per ownership population, not one node per particle.
	# Both use the exact native view transform and the same Water presentation.
	hybrid_presentation = Presentation.new()
	hybrid_presentation.name = "HybridWaterPresentation"
	host.world_view.add_child(hybrid_presentation)
	if host.physical_actor_overlay != null:
		host.world_view.move_child(hybrid_presentation,host.physical_actor_overlay.get_index())
	hybrid_presentation.mount(host)
	hybrid_presentation.hide()
	# Salva Oil draws after Water so a floating layer reads on top.
	oil_presentation = Presentation.new()
	oil_presentation.name = "SalvaOilPresentation"
	host.world_view.add_child(oil_presentation)
	if host.physical_actor_overlay != null:
		host.world_view.move_child(oil_presentation,host.physical_actor_overlay.get_index())
	oil_presentation.mount(host)
	oil_presentation.set_palette(OIL_BODY,OIL_CREST,Color("b09a8a"))
	oil_presentation.hide()

func owner() -> RefCounted:
	if host == null: return null
	return host.get("workbench_salva") as RefCounted

func oil_owner() -> RefCounted:
	if host == null or not host.has_method("salva_oil"): return null
	return host.call("salva_oil") as RefCounted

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
	var oil := oil_owner()
	if oil != null and int(oil.snapshot().get("count",0)) <= requested_limit: oil.set("particle_limit",requested_limit)
	return true

func _sync_mode() -> void:
	if mode_picker != null: mode_picker.select(1 if is_selected() else 0)

func select_water(material: int = WATER) -> void:
	if bench.paint_editor != null:
		bench.paint_editor.select_material(material)
		bench.paint_editor.select_tool("Brush")
	bench._tool.select(0)
	if not bench.applied.is_empty(): bench.applied.material = material

func handles_material(material: int, selected_material: int = -1) -> bool:
	if not is_selected(): return false
	if selected_material < 0:
		selected_material = int(bench.paint_editor.material_id) if bench.paint_editor != null else int(bench.applied.get("material",-1))
	return material in [WATER, OIL] or (material == 0 and selected_material in [WATER, OIL])

func author_disc(point: Vector2i, material: int, brush_radius: int) -> bool:
	return author_job({"tool":"Brush","anchor":point,"cursor":point,"stroke":[point],"radius":brush_radius,"material":material})

func author_job(job: Dictionary) -> bool:
	var material := int(job.get("material",WATER))
	var service := oil_owner() if material == OIL else owner()
	if service == null or not is_enabled() or not service.is_enabled(): return bench.refuse("Wait for Salva Flow to join the current Workbench mechanical owner before authoring particle liquid.")
	if bench.busy() or not host.pending_microscenario_apply.is_empty(): return bench.refuse("Wait for the current World transaction.")
	var tool := str(job.get("tool",""))
	if tool not in ["Brush","Eraser","Line","Rectangle","Outline"]:
		return bench.refuse("Salva authoring supports Brush, Eraser, Line, Rectangle and Outline. Native Fill, clipboard and Undo do not capture particles.")
	var snapshot: Dictionary = service.snapshot()
	var radius_value := maxf(0.25,float(snapshot.get("radius",4.0)))
	var geometry := _geometry(job,radius_value)
	if not geometry.get("accepted",false): return bench.refuse(str(geometry.reason))
	var receipt: Dictionary
	if material == 0:
		# The eraser retires Water and Oil particles inside the shape.
		var removed := 0
		receipt = {"accepted":true,"removed":0,"reason":"No particles within the eraser."}
		for population: RefCounted in [service, oil_owner()]:
			if population == null or not population.is_enabled(): continue
			var state: Dictionary = population.snapshot()
			var indices := PackedInt32Array()
			var positions: PackedVector2Array = state.get("positions",PackedVector2Array())
			for index: int in positions.size():
				if _contains(positions[index],geometry): indices.append(index)
			if indices.is_empty(): continue
			var erased: Dictionary = population.call("erase_indices",indices,int(state.get("population_revision",-1)))
			if not erased.get("accepted",false):
				receipt = erased
				break
			removed += indices.size()
			receipt = {"accepted":true,"removed":removed,"reason":""}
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
		else ("Particle Oil authored · native Oil unchanged." if material == OIL else "Particle Water authored · native Water unchanged."))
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
	var oil := oil_owner()
	if oil != null and oil.has_owned_liquid():
		var cleared: Dictionary = oil.clear()
		if not cleared.get("accepted",false): return bench.refuse(str(cleared.get("reason","Particle Oil removal refused.")))
	var service := owner()
	if oil != null and oil.has_owned_liquid() and (service == null or not service.has_owned_liquid()):
		bench.message = "Particle removal queued. Play or Step to acknowledge retirement before saving or changing ownership."
		return true
	if service == null or not service.has_owned_liquid():
		bench.message = ("No externally authored particles to clear. Use Return all transferred Water for the separately owned hybrid population."
			if int(_hybrid_state().get("particles",{}).get("count",0)) > 0 else "No externally authored particle liquid to clear.")
		return true
	var receipt: Dictionary = service.clear()
	if not receipt.get("accepted",false): return bench.refuse(str(receipt.get("reason","Particle removal refused.")))
	bench.message = "Particle removal queued. Play or Step to acknowledge retirement before saving or changing ownership."
	return true

func save_block_reason() -> String:
	var service := owner()
	if not _pending_scene.is_empty(): return "Wait for the particle environment to finish installing before saving."
	if bool(_hybrid_state().get("save_refused",false)):
		return "Save refused: transferred Water or unfinished Hybrid Water ownership is not captured. Return all transferred Water, Step to acknowledge retirement, and finish any native deposit before saving."
	var oil := oil_owner()
	if (service != null and service.has_owned_liquid()) or (oil != null and oil.has_owned_liquid()):
		return "Save refused: particle-owned liquid is not captured by authored native saves. Clear the particles and acknowledge retirement with Step, or reset the World first."
	return ""

# Salva core (2026-12-05): the current start, with every native Water cell
# turned into particle Water on one 2r lattice of the selected particle size.
func load_start_as_particles() -> bool:
	if bench.applied.is_empty(): return bench.refuse("Load a start first.")
	if bench.busy() or not host.pending_microscenario_apply.is_empty() or not _pending_scene.is_empty():
		# A particle-size change rebuilds the mechanical owner first: run when it is done.
		_pending_start_load = true
		bench.message = "Load start as particles queued until the current Workbench transaction finishes…"
		return true
	_pending_start_load = false
	var setup: Dictionary = bench.applied.duplicate(true)
	var rects: Dictionary = Setup.rectangles(setup)
	if rects.has("error"): return bench.refuse(str(rects.error))
	var width := int(setup.extent[0])
	var radius: float = host.salva_particle_radius() if host.has_method("salva_particle_radius") else 4.0
	var spacing := maxi(1, int(round(2.0 * radius)))
	var points := _lattice(rects.runs, WATER, width, spacing)
	# Native Oil becomes the lighter Salva Oil population on the same lattice.
	var oil_points := _lattice(rects.runs, OIL, width, spacing) if host.has_method("salva_oil") else PackedVector2Array()
	if points.is_empty() and oil_points.is_empty(): return bench.refuse("This start has no native Water or Oil to convert.")
	var edits: Array = []
	for item: Variant in setup.edits:
		var copy: Array = (item as Array).duplicate()
		if not copy.is_empty() and (int(copy[-1]) == WATER or (int(copy[-1]) == OIL and not oil_points.is_empty())): copy[-1] = 0
		edits.append(copy)
	setup.edits = edits
	if not bench.apply(setup): return false
	_pending_scene = {"id":"start_particles","setup":setup,"regions":[],"points":points,"oil_points":oil_points,
		"camera_origin":host.camera_origin,"view_size":host.current_view_size,
		"help":"Start loaded as particle liquid: %d Water and %d Oil particles of radius %d." % [points.size(), oil_points.size(), int(radius)]}
	_pending_install = true
	bench.message = "Preparing native terrain for particle Water…"
	return true

# One particle per occupied 2r lattice cell of a material (bounded by the
# authoring limit), in canvas run order.
func _lattice(runs: Array, material: int, width: int, spacing: int) -> PackedVector2Array:
	var cells := {}
	for i: int in range(0, runs.size(), 5):
		if int(runs[i+4]) != material: continue
		for y: int in range(int(runs[i+1]), int(runs[i+1]) + int(runs[i+3])):
			for x: int in range(int(runs[i]), int(runs[i]) + int(runs[i+2])): cells[y * width + x] = true
	var points := PackedVector2Array()
	for key: int in cells:
		var x: int = key % width
		var y: int = key / width
		if x % spacing == 0 and y % spacing == 0: points.append(Vector2(x + 0.5 * spacing, y + 0.5 * spacing))
	return points.slice(0, MAX_AUTHOR_POINTS) if points.size() > MAX_AUTHOR_POINTS else points

func load_environment(id: String) -> bool:
	if bench.busy() or bench._liquids == null: return bench.refuse("Wait for the Workbench owner transaction.")
	var policy := PackedInt32Array(bench.applied.get("liquid_policy",[]))
	var previous_water_options: Dictionary = host.workbench_water_options.duplicate(true)
	if id == "hybrid":
		if not host.has_method("salva_hybrid_enable"):
			return bench.refuse("This build does not expose integrated Hybrid Water transactions.")
		var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
		policy = PackedInt32Array(bridge.call("default_liquid_policy"))
		# Only this explicitly selected environment changes the native options.
		# They are staged before apply captures its construction request.
		for key: String in ["workbench_wave_flow","workbench_ballistic","workbench_face_release","workbench_inertial_signed"]:
			host.workbench_water_options[key] = false
	var environment := Scenes.create(id,policy)
	if environment.is_empty(): return bench.refuse("Unknown integrated Salva environment.")
	if not bench.apply(environment.setup):
		host.workbench_water_options = previous_water_options
		return false
	if id == "hybrid":
		bench.water_spray._wave.set_pressed_no_signal(false)
		bench.water_spray._ballistic.set_pressed_no_signal(false)
		bench.water_spray._face.set_pressed_no_signal(false)
		bench.water_spray._signed.set_pressed_no_signal(false)
	_pending_scene = environment
	_pending_install = true
	bench.message = "Preparing native terrain for "+str(Scenes.description(id).label)+"…"
	return true

func installed(candidate: Dictionary) -> void:
	if contact_toggle != null: contact_toggle.set_pressed_no_signal(false)
	_hybrid_environment.clear()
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
	if hybrid_presentation != null: hybrid_presentation.clear()
	if oil_presentation != null: oil_presentation.clear()

func _finish_environment() -> void:
	if _pending_scene.is_empty() or _pending_install or bench.busy(): return
	if not set_enabled(true): return
	# Enable may have admitted a retained owner reconstruction. Seed only after
	# the actual successor and its native collider packet are ready.
	if not is_enabled() or host.rapier_bridge.pending_hard_surface_chunks() > 0: return
	var environment := _pending_scene
	var service := owner()
	if not bool(service.telemetry().get("mutation_ready",false)): return
	if not bool(host.salva_diagnostics().boundary.get("ready",false)): return
	var oil_lattice: PackedVector2Array = environment.get("oil_points", PackedVector2Array())
	var oil := oil_owner()
	if not oil_lattice.is_empty() and (oil == null or not bool(oil.telemetry().get("mutation_ready",false))): return
	if environment.has("hybrid"):
		var receipt: Dictionary = host.call("salva_hybrid_enable")
		if not receipt.get("accepted",false):
			bench.refuse(_reason_text(str(receipt.get("reason","Hybrid Water binding refused."))))
			return
		var state := _hybrid_state()
		if state.get("phase","") in ["unavailable","held"]:
			_pending_scene.clear()
			bench.refuse("Hybrid Water unavailable: "+str(state.get("last_receipt",{}).get("code",state.get("fault","unknown"))))
			return
		if state.get("phase","") != "ready": return
		_hybrid_environment = environment.hybrid.duplicate(true)
		_hybrid_environment["world_generation"] = host.latest_snapshot.physics_world_generation
	var seeded := 0
	var lattice: PackedVector2Array = environment.get("points", PackedVector2Array())
	if not lattice.is_empty(): service.particle_limit = maxi(int(service.particle_limit), mini(MAX_AUTHOR_POINTS, lattice.size()))
	for start: int in range(0, lattice.size(), 2048):
		var admitted: Dictionary = service.admit(lattice.slice(start, mini(start + 2048, lattice.size())))
		if not admitted.get("accepted", false):
			bench.refuse("Particle Water admission refused: " + str(admitted.get("reason", "")))
			_pending_scene.clear()
			return
	seeded = int(service.snapshot().get("count",0))
	if not oil_lattice.is_empty():
		oil.particle_limit = maxi(int(oil.particle_limit), mini(MAX_AUTHOR_POINTS, oil_lattice.size()))
		for start: int in range(0, oil_lattice.size(), 2048):
			var admitted: Dictionary = oil.admit(oil_lattice.slice(start, mini(start + 2048, oil_lattice.size())))
			if not admitted.get("accepted", false):
				bench.refuse("Particle Oil admission refused: " + str(admitted.get("reason", "")))
				_pending_scene.clear()
				return
	var oil_seeded: int = int(oil.snapshot().get("count",0)) if oil != null else 0
	for region: Rect2 in environment.regions:
		var job := {"tool":"Rectangle","anchor":Vector2i(region.position),
			"cursor":Vector2i(region.end)-Vector2i.ONE,"material":WATER,"radius":0}
		if not author_job(job):
			_pending_scene.clear()
			return
		seeded += int(service.snapshot().get("count",0))
	bench._set_view(environment.camera_origin,environment.view_size)
	last_environment = {"id":environment.id,"seeded_count":seeded,"oil_seeded_count":oil_seeded,"native_setup":environment.setup.duplicate(true)}
	bench.message = str(environment.help)
	_pending_scene.clear()

func _hybrid_state() -> Dictionary:
	return host.call("salva_hybrid_state") if host != null and host.has_method("salva_hybrid_state") else {}

func _hybrid_ready() -> bool:
	if _hybrid_environment.is_empty() or host.latest_snapshot == null \
			or int(_hybrid_environment.get("world_generation",-1)) != host.latest_snapshot.physics_world_generation:
		return bench.refuse("Load Hybrid Waterworks to author the fixed native reservoir, outlet and return regions in this World.")
	if bench.busy() or not host.pending_microscenario_apply.is_empty():
		return bench.refuse("Wait for the current Workbench transaction.")
	return true

func _hybrid_result(receipt: Dictionary, accepted_message: String) -> bool:
	if not receipt.get("accepted",false): return bench.refuse(_reason_text(str(receipt.get("reason","Hybrid transaction refused."))))
	bench.message = accepted_message
	return true

func _set_contact_exchange(enabled: bool) -> void:
	var receipt: Dictionary = host.call("salva_set_contact_exchange",enabled,_hybrid_environment)
	if not receipt.get("accepted",false):
		contact_toggle.set_pressed_no_signal(false)
		bench.refuse(str(receipt.get("reason","Contact exchange refused.")))
	else: bench.message = str(receipt.get("reason",""))

func _stop_auto_contact() -> void:
	if contact_toggle != null and contact_toggle.button_pressed:
		contact_toggle.set_pressed_no_signal(false)
		host.call("salva_set_contact_exchange",false,{})

func hybrid_transfer(amount: int) -> bool:
	if not _hybrid_ready(): return false
	_stop_auto_contact()
	var points: PackedVector2Array = _hybrid_environment.inlet
	return _hybrid_result(host.call("salva_hybrid_convert",_hybrid_environment.source,
		points.slice(0,clampi(amount,1,8)),Vector2.ZERO),
		"Native Water debit requested. The receipt will confirm admission or exact native refund; external Water brush quantity is unchanged.")

func hybrid_return(amount: int, all_transferred: bool = false) -> bool:
	if not _hybrid_ready(): return false
	_stop_auto_contact()
	var region: Rect2 = _hybrid_environment.pickup
	if all_transferred:
		var snapshot: Dictionary = host.call("salva_hybrid_snapshot")
		var positions: PackedVector2Array = snapshot.get("positions",PackedVector2Array())
		if positions.is_empty(): return bench.refuse("No transferred particles remain. Retry native deposit if quantity is held in escrow.")
		var low := positions[0]
		var high := positions[0]
		for point: Vector2 in positions:
			if not point.is_finite(): return bench.refuse("A nonfinite particle observation requires corrective engineering; ownership remains held.")
			low = low.min(point)
			high = high.max(point)
		region = Rect2(low,high-low).grow(1.0)
	return _hybrid_result(host.call("salva_hybrid_return",_hybrid_environment.destination,region,clampi(amount,1,64)),
		"Transferred Water return requested. Step or Play to acknowledge particle retirement before native credit.")

func hybrid_retry_deposit() -> bool:
	if not _hybrid_ready(): return false
	_stop_auto_contact()
	return _hybrid_result(host.call("salva_hybrid_retry_deposit",_hybrid_environment.destination),
		"Retrying exact native deposition into the fixed return region. Unaccepted quantity stays in escrow.")

func refresh() -> void:
	if host == null: return
	if _pending_install and host.pending_microscenario_apply.is_empty() and bench._pending_request_serial == 0:
		_pending_scene.clear()
		_pending_install = false
	_finish_environment()
	if _pending_start_load and not bench.busy() and host.pending_microscenario_apply.is_empty() and _pending_scene.is_empty() 			and (not is_selected() or is_enabled()):
		load_start_as_particles()
	var service := owner()
	if service != null:
		_last_snapshot = service.snapshot()
		presentation.present(_last_snapshot)
	elif presentation != null: presentation.clear()
	var oil := oil_owner()
	if oil != null and oil_presentation != null:
		_last_oil_snapshot = oil.snapshot()
		oil_presentation.present(_last_oil_snapshot)
	else:
		_last_oil_snapshot = {}
		if oil_presentation != null: oil_presentation.clear()
	if hybrid_presentation != null:
		if host.has_method("salva_hybrid_snapshot"):
			hybrid_presentation.present(host.call("salva_hybrid_snapshot"))
		else: hybrid_presentation.clear()
	if Time.get_ticks_msec()-_last_status_ms < 200: return
	_last_status_ms = Time.get_ticks_msec()
	_sync_mode()
	_refresh_hybrid_status()
	if not is_enabled():
		status.text = ("Preparing Salva Flow in this Workbench mechanical owner…"
			if is_selected() else "Native Water authoring selected · Salva is inactive.")
		return
	status.text = "Salva Flow · %d Oil particles · " % int(_last_oil_snapshot.get("count",0))
	status.text += "%d external particles · %d retiring · radius %.3f cells · %d completed mechanical intervals · %.6f s advanced\nObservation %.3f ms · particle presentation %.3f ms. External authoring and transferred native Water have separate ownership." % [
		int(_last_snapshot.get("count",0)),int(_last_snapshot.get("pending_retire",0)),float(_last_snapshot.get("radius",0.0)),
		int(_last_snapshot.get("steps",0)),float(_last_snapshot.get("advanced_seconds",0.0)),
		float(_last_snapshot.get("observation_usec",0))/1000.0,float(presentation.last_render_usec)/1000.0]
	status.text += "\n%d solver segments in the last interval; %d since mechanical owner %d was admitted." % [
		int(_last_snapshot.get("solver_segments",0)),int(_last_snapshot.get("solver_segment_count",0)),
		int(_last_snapshot.get("owner_generation",-1))]
	status.text += " Water preset: reference density %.1f; XSPH coefficient %.3f." % [
		float(_last_snapshot.get("density",0.0)),float(_last_snapshot.get("xsph_viscosity",0.0))]
	if host.rapier_bridge.pending_hard_surface_chunks() > 0:
		status.text += "\nInstalling native terrain boundaries; particle authoring waits for completion."
	elif not str(_last_snapshot.get("fault","")).is_empty(): status.text += "\n"+str(_last_snapshot.fault)

	var diagnostics: Dictionary = host.salva_diagnostics()
	var terrain: Dictionary = diagnostics.get("boundary",{})
	status.text += "\nSalva boundary: mode %d · %d shapes · worker %.3f ms · install %.3f ms · %s" % [int(terrain.get("block",0)),int(terrain.get("shapes",0)),float(terrain.get("native_ms",0.0)),float(terrain.get("last_process_usec",0))/1000.0,"ready" if terrain.get("ready",false) else "pending / unavailable"]

	var contact: Dictionary = diagnostics.get("contact_exchange",{})
	if contact_toggle != null: contact_toggle.set_pressed_no_signal(bool(contact.get("enabled",false)))
	status.text += "\nWet/dry Sand and nominal erosion; native Water transfer through journal only. Oil/thermal transfer held. Auto contact: "+("on" if contact.get("enabled",false) else "off")

func _refresh_hybrid_status() -> void:
	var state := _hybrid_state()
	if not state.get("enabled",false):
		hybrid_status.text = "Hybrid exchange is inactive. Ordinary Salva Flow does not imply hybrid conversion."
		return
	var native: Dictionary = state.get("native",{})
	var particles: Dictionary = state.get("particles",{})
	hybrid_status.text = "Experimental Hybrid Water · %s · %d / %d transferred particles\nNative quantity units: %d debited · %d credited · %d particle-owned · %d escrow · %d awaiting retirement\nAccount balanced: %s · %d units per particle · last transaction: %s · %.3f ms" % [
		str(state.get("phase","unknown")),int(particles.get("count",0)),int(particles.get("particle_limit",64)),
		int(native.get("native_debited",0)),int(native.get("native_credited",0)),int(native.get("particle_quantity",0)),
		int(native.get("escrow_quantity",0)),int(native.get("pending_retirement_quantity",0)),
		str(native.get("balanced",false)),int(native.get("particle_units",0)),
		str(state.get("last_receipt",{}).get("code","pending")),float(state.get("operation_usec",0))/1000.0]
	var particle_receipt: Dictionary = state.get("last_particle_receipt",{})
	if not particle_receipt.is_empty() and not particle_receipt.get("accepted",false):
		hybrid_status.text += "\nLast particle request refused: "+_reason_text(str(particle_receipt.get("reason","Inspect the native ledger before retrying.")))
	if not str(state.get("fault","")).is_empty(): hybrid_status.text += "\nOwnership held: "+str(state.fault)

func diagnostic_line() -> String:
	# Existing F3 diagnostics can reuse these detached completed observations.
	# This does not read live backend arrays or advance either simulation owner.
	if not is_selected(): return ""
	var transferred := int(_hybrid_state().get("particles",{}).get("count",0))
	return "SALVA %d external + %d transferred · %d intervals / %.3fs · %d solver segments in owner %d · last observation %.3fms / splat upload %.3fms" % [
		int(_last_snapshot.get("count",0)),transferred,int(_last_snapshot.get("steps",0)),
		float(_last_snapshot.get("advanced_seconds",0.0)),int(_last_snapshot.get("solver_segment_count",0)),
		int(_last_snapshot.get("owner_generation",-1)),
		float(_last_snapshot.get("observation_usec",0))/1000.0,
		float(presentation.last_render_usec+hybrid_presentation.last_render_usec)/1000.0]

func _reason_text(reason: String) -> String:
	match reason:
		"terrain_not_committed": return "Native terrain is still being installed. Wait for the current terrain update."
		"population_boundary_unavailable": return "Wait for the current mechanical step or particle retirement to complete."
		"peer_particle_boundary_unavailable": return "Wait for the shared liquid step to finish, then retry this placement."
		"particle_capacity": return "Particle capacity reached. Increase the limit or clear some liquid."
		"occupied_or_capacity": return "The brush footprint is occupied by terrain, bodies or particles, or the particle limit was reached."
		"clear_particle_liquid_and_complete_its_retirement_first": return "Clear the particle liquid and press Step to confirm its retirement before returning to native Water authoring."
		"workbench_physical_owner_unavailable": return "The shared Workbench mechanical owner is not ready yet."
		"hybrid_transfer_boundary_unavailable": return "Wait for the current Hybrid Water transaction to complete. Step if particle retirement is pending."
		"no_particles_in_return_region": return "No transferred particles are in the downstream pickup region. Play to let them arrive, or use Return all transferred Water for explicit recovery."
		"no_recoverable_escrow": return "No recoverable native deposit is waiting. Check the Hybrid Water receipt."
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
