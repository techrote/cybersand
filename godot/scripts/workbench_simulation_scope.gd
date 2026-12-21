extends RefCounted

# One transient execution preference per installed canvas. Camera interest
# controls cellular source scheduling only. Never crop the owned material map.
const MODES := ["whole","visible","buffered","tiles"]
const TITLES := ["Whole canvas","Visible","Visible + border","Buffered tiles"]
const TILE := 64
const PAD := 64
# Signal Reach contains the full authored water body plus the dry banks.
const SIGNAL := Rect2i(3136,0,1280,512)
const LIMIT := 16
var basin := false


var mode := "whole"
var margin := Vector2i(128,128)
var region := Rect2i()
var last_view := Vector2i.ZERO

var generation := -1
var picker := OptionButton.new()
var horizontal := SpinBox.new()
var vertical := SpinBox.new()
var status := Label.new()
var apply_button: Button

func mount(wb: Control, row: Control) -> void:
	wb._label(row,"Simulation")
	picker.name = "SimulationScope"
	wb._picker(row,picker,TITLES,func(_i: int) -> void: _stage())
	wb._spin(row,"X ±",horizontal,0,8192,1,128)
	wb._spin(row,"Y ±",vertical,0,8192,1,128)
	apply_button = wb._button(row,"Apply area",func() -> void:
		wb.set_simulation_scope(MODES[picker.selected], Vector2i(int(horizontal.value),int(vertical.value))))
	status.mouse_filter = Control.MOUSE_FILTER_PASS
	status.tooltip_text = "Cells beyond the selected 64×64 source blocks can pause until re-entry. Neighbour writes and explicit tools still reach them. Actors keep moving and expand the area. New canvases use Whole."
	picker.tooltip_text = status.tooltip_text+" Buffered tiles retain one extra block until you cross the inner boundary."
	row.add_child(status)
	_stage()

func _stage() -> void:
	horizontal.editable = picker.selected >= 2
	vertical.editable = horizontal.editable

# Apply with retained cells can create a new owner for the same document.
# Rebind the applied preference only on the exact acknowledgement, discarding
# the old camera cache. A fresh document always starts at Whole.
func installed(host: Control, retained: bool) -> void:
	if retained and mode != "whole" and _can_limit(host):
		generation = int(host.latest_snapshot.physics_world_generation)
		region = Rect2i()
	else:
		reset()

func _can_limit(host: Control) -> bool:
	return host.latest_snapshot != null and host.latest_snapshot.backend_name == "native-phased" \
		and not host.workbench_mechanical_active() and not host.workbench_mechanical_replacement_required() \
		and not host.has_method("persistent_operation_allowed")

func reset() -> void:
	basin = false

	mode = "whole"
	generation = -1
	region = Rect2i()
	if picker.item_count > 0:
		picker.select(0)
		_stage()

func select(wb: Control, value: String, border: Vector2i) -> bool:
	if value not in MODES or border.x < 0 or border.y < 0 or border.x > 8192 or border.y > 8192:
		return wb.refuse("Select a simulation area and 0–8192 cells per border.")
	var host: Control = wb.host
	if not host.paused or wb.applied.is_empty() or wb.busy() or host.latest_snapshot == null:
		return wb.refuse("Pause and finish any edits before changing the area.")
	if value != "whole" and not _can_limit(host):
		return wb.refuse("Limited simulation needs ordinary phased Workbench play outside Structures and persistent areas.")
	mode = value
	if value != "tiles": basin = false

	margin = border
	generation = int(host.latest_snapshot.physics_world_generation)
	region = Rect2i()
	picker.select(MODES.find(mode))
	horizontal.value = margin.x
	vertical.value = margin.y
	_stage()
	host.update_worker_frame_state()
	wb.message = TITLES[picker.selected]+" requested. Offscreen rules may pause. See Details for the actual area."
	return true

static func grid_cover(rect: Rect2i, bounds: Rect2i) -> Rect2i:
	var lo := Vector2i((Vector2(rect.position)/TILE).floor())*TILE
	var hi := Vector2i((Vector2(rect.end)/TILE).ceil())*TILE
	return Rect2i(lo,hi-lo).intersection(bounds)

func follow(host: Control, cache: bool = true) -> Rect2i:
	if mode == "whole": return Rect2i()
	var bounds := Rect2i(Vector2i.ZERO,host.world_extent)
	var origin := Vector2(host.camera_origin)
	var start := Vector2i(origin.floor())
	var end := Vector2i((origin+Vector2(host.current_view_size)).ceil())
	var pad := Vector2i.ZERO if mode == "visible" else margin
	var wanted := Rect2i(start-pad,end-start+2*pad).intersection(bounds)
	if not wanted.has_area(): return Rect2i()
	if mode != "tiles": return wanted
	if last_view != host.current_view_size or not region.encloses(wanted):
		if not cache: return grid_cover(wanted.grow(TILE),bounds)
		last_view = host.current_view_size
		region = grid_cover(wanted.grow(TILE),bounds)
	return region

# Current and preceding accepted proxy envelopes conservatively include the
# sweep. The normal sample validator and native collision rules still apply.
# Each proxy keeps its own swept cover. Only remove enclosed rectangles.
# Merging arbitrary overlapping rectangles could silently fill an L-shaped gap.
static func independent(request: Rect2i, sample: Dictionary, prior: Dictionary, bounds: Rect2i) -> Array:
	if bounds.size != Vector2i(8192,512): return []
	var regions := [request,SIGNAL]
	var sweeps := {}
	for frame: Dictionary in [prior,sample]:
		var states: PackedFloat64Array = frame.get("states",PackedFloat64Array())
		var stride := CyberRigidBodyCoupling.GCR_INPUT_STRIDE
		if states.size()%stride != 0 or (states.is_empty() and not frame.get("bodies",[]).is_empty()): return []
		for offset: int in range(0,states.size(),stride):
			var cover := _cover(states,offset,bounds)
			if not cover.has_area() or not is_finite(states[offset]): return []
			var proxy := states[offset]
			sweeps[proxy] = cover.merge(sweeps[proxy]) if sweeps.has(proxy) else cover
	for sweep: Rect2i in sweeps.values():
		var needed := true
		for rect: Rect2i in regions:
			if rect.encloses(sweep):
				needed = false
				break
		if needed:
			for i: int in range(regions.size()-1,1,-1):
				if sweep.encloses(regions[i]): regions.remove_at(i)
			regions.append(sweep)
	return regions if regions.size() <= LIMIT else []

static func _cover(states: PackedFloat64Array, offset: int, bounds: Rect2i) -> Rect2i:
	var center := Vector2(states[offset+1],states[offset+2])
	var half := Vector2(states[offset+4],states[offset+5])*0.5
	if not center.is_finite() or not half.is_finite() or half.x<=0 or half.y<=0 or center.abs().length()>100000 or half.length()>100000:
		return Rect2i()
	var radius := ceili(half.length())+PAD
	var cover := Rect2i(Vector2i(center.floor()),Vector2i.ONE).grow(radius)
	return grid_cover(cover,bounds) if cover.intersects(bounds) else Rect2i()

static func include_actors(wanted: Rect2i, sample: Dictionary, bounds: Rect2i) -> Rect2i:
	var states: PackedFloat64Array = sample.get("states",PackedFloat64Array())
	var stride := CyberRigidBodyCoupling.GCR_INPUT_STRIDE
	if states.size()%stride != 0 or (states.is_empty() and not sample.get("bodies",[]).is_empty()): return bounds
	for offset: int in range(0,states.size(),stride):
		var cover := _cover(states,offset,bounds)
		if not cover.has_area(): return bounds
		wanted = wanted.merge(cover)
	return wanted.intersection(bounds)

func acknowledged(host: Control, row: Dictionary, cache: bool = true) -> bool:
	if host.latest_snapshot == null or row.get("generation",-1) != host.latest_snapshot.physics_world_generation: return false
	if mode != "whole" and row.generation != generation: return false
	if row.get("requested",Rect2i()) != follow(host,cache): return false
	return basin == (row.get("independent",false) or row.get("fallback","")!="")

func describe(wb: Control) -> String:
	var row: Dictionary = wb.host.simulation_worker.workbench_scope_status()
	var rect: Rect2i = row.get("region",Rect2i())
	var label: String = TITLES[MODES.find(mode)]
	if not acknowledged(wb.host,row): label += " · pending"
	elif mode == "whole" and not rect.has_area(): label = "Whole canvas"
	elif row.get("fallback","") != "": label = "Whole · "+row.fallback
	elif row.get("independent",false):
		label = "Camera + basin · %s cells" % row.active_cells
	elif rect.has_area():
		label += " · %d×%d @ %d,%d" % [rect.size.x,rect.size.y,rect.position.x,rect.position.y]
		if row.get("expanded",false): label += " incl. actors"
	else: label += " · whole"
	status.text = label
	return label
