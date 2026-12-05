extends Node2D
## Mechanical-only production evaluator using the shared prepared owner.
const Candidate = preload("res://scripts/rapier_semantic_reconstruction.gd")
const STRIDE: int = 10
const MODES: Array[String] = ["Free body", "Limited pin", "Pin motor", "Damped spring"]
const RETIREMENT_META: StringName = &"_cybersand_physics_retirement_custody_v1"

# Adapt the existing semantic owner's strict resource rows to Main's existing
# value-custody handoff. This owns no scheduler, commands or physical stepping.
class CandidateCustody extends RefCounted:
	var _candidate: RefCounted
	var _id: int
	var _receipt: Dictionary = {}
	func _init(candidate: RefCounted) -> void:
		_candidate = candidate
		_id = candidate.get_instance_id()
	func retry() -> Dictionary:
		if _candidate != null:
			_receipt = _candidate.retire()
			if _receipt.get("complete", false): _candidate = null
		return rows()
	func rows() -> Dictionary:
		var resources: Dictionary = _candidate.resources() if _candidate != null else _receipt.get("after", {})
		return {"owner_id":_id, "complete":resources.get("retirement_complete", false),
			"terrain_rids":int(resources.get("terrain_rids", 0)),
			"retained_worlds":int(resources.get("retained_worlds", 0)),
			"resources":resources, "terrain":_receipt.get("terrain", {}).duplicate(true),
			"scope":"retired semantic owner, raw resources and actual deferred node retirement"}

var _candidate: RefCounted
var _retirements: Array[RefCounted] = []
var _observation: Dictionary = {}
var _snapshot: Dictionary = {}
var _mode: int = 1
var _paused: bool = false
var _sequence: int = 0
var _replacements: int = 0
var _total_steps: int = 0
var _last_usec: int = 0
var _history: Array[Dictionary] = []
var _status: Label
var _notice: Label
var _pause: Button
var _failed: bool = false

func _ready() -> void:
	_retry_retirements()
	var layer := CanvasLayer.new()
	add_child(layer)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	for side: String in ["left", "right", "top"]: margin.add_theme_constant_override("margin_"+side, 28)
	layer.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	var title := Label.new()
	title.text = "CYBERSAND / MECHANICAL CONTINUITY"
	title.add_theme_font_size_override("font_size", 28)
	column.add_child(title)
	var scope := Label.new()
	scope.text = "DRAFT / HOLD    Private preparation · generation-fenced replacement · no native material or solver-cache serialization"
	scope.modulate = Color(0.65,0.77,0.87)
	column.add_child(scope)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	var picker := OptionButton.new()
	for mode: String in MODES: picker.add_item(mode)
	picker.select(_mode)
	picker.item_selected.connect(func(index: int) -> void: select_mode(index))
	row.add_child(picker)
	_pause = button(row,"Pause",func() -> void: set_paused(not _paused))
	button(row,"Single step",func() -> void: set_paused(true); step_once())
	button(row,"Offset impulse",func() -> void: command("impulse"))
	button(row,"Sleep",func() -> void: command("sleep"))
	button(row,"Wake",func() -> void: command("wake"))
	button(row,"Pause + capture",capture_state)
	button(row,"Reconstruct captured",reconstruct)
	button(row,"Fresh assembly",func() -> void: select_mode(_mode))
	button(row,"Physics workshop",func() -> void: get_tree().change_scene_to_file("res://rapier_synthesis.tscn"))
	var changes := HBoxContainer.new()
	changes.add_theme_constant_override("separation",10)
	column.add_child(changes)
	button(changes,"Split free body",func() -> void: structural_change("split"))
	button(changes,"Pin to spring",func() -> void: structural_change("spring"))
	button(changes,"Release joints",func() -> void: structural_change("release"))
	_status = Label.new(); column.add_child(_status)
	_notice = Label.new(); _notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.modulate = Color(0.85,0.79,0.57); column.add_child(_notice)
	select_mode(_mode)

func button(row: HBoxContainer, text: String, action: Callable) -> Button:
	var result := Button.new(); result.text = text; result.pressed.connect(action); row.add_child(result); return result

func body(id: int, point: Vector2, fixed: bool = false) -> Dictionary:
	return {"id":id,"rest_pose":Transform2D(0,point),"pose":Transform2D(0,point),"velocity":Vector2.ZERO,
		"omega":0.0,"sleeping":false,"can_sleep":true,"static":fixed,"mass":2.0,"inertia":693.333333333,
		"com":Vector2.ZERO,"gravity":0.0,"linear_damp":0.0,"angular_damp":0.0,"friction":0.2,"bounce":0.0,
		"layer":1,"mask":0,"ccd":2,
		"shapes":[{"kind":"rectangle","data":Vector2(8,64),"pose":Transform2D.IDENTITY,"disabled":false}]}

func authored(mode: int) -> Dictionary:
	var bodies: Array = []
	var joints: Array = []
	if mode == 0:
		var moving: Dictionary = body(102,Vector2(512,240))
		moving.pose = Transform2D(0.35,moving.pose.origin)
		moving.rest_pose = moving.pose
		moving.velocity = Vector2(16,-8); moving.omega = 0.2; moving.com = Vector2(2,-4)
		bodies.append(moving)
	else:
		var anchor: Dictionary = body(101,Vector2(512,120),true)
		anchor.shapes[0].data = Vector2(10,10)
		var moving: Dictionary = body(102,Vector2(512,157))
		bodies = [anchor,moving]
		if mode in [1,2]:
			moving.gravity = 0.15 if mode == 1 else 0.0
			joints.append({"id":501,"kind":"pin","a":101,"b":102,"anchor_a":Vector2(0,5),"anchor_b":Vector2(0,-32),
				"collisions_disabled":true,"parameters":{"softness":0.0,"lower":-0.9,"upper":0.9,
				"motor_velocity":0.75 if mode == 2 else 0.0,"limit_enabled":mode == 1,"motor_enabled":mode == 2}})
		else:
			moving.pose.origin.y = 240.0
			joints.append({"id":502,"kind":"spring","a":101,"b":102,"anchor_a":Vector2.ZERO,"anchor_b":Vector2.ZERO,
				"collisions_disabled":true,"parameters":{"rest_length":72.0,"stiffness":8.0,"damping":1.0}})
	return {"schema":1,"source_generation":0,"source_step":0,"fixed_delta":1.0/60.0,"bodies":bodies,"joints":joints}

func select_mode(mode: int) -> bool:
	if mode < 0 or mode >= MODES.size(): return false
	var prepared: RefCounted = Candidate.new()
	var result: Dictionary = prepared.stage(get_tree(),authored(mode))
	if result.get("ok",false): result = prepared.activate()
	if not result.get("ok",false):
		_retire_candidate(prepared); record("new_assembly",result); return false
	_retire_candidate(_candidate)
	_candidate = prepared; _mode = mode; _sequence = 0; _snapshot = {}; _failed = false
	_observation = _candidate.observe()
	record("new_assembly",result)
	return true

func frontier() -> Dictionary:
	return {"generation":_candidate.generation(),"physics_step":int(_candidate.observe().get("step",0)),"native_tick":0,
		"native_pending":false,"response_pending":false,"material_pending":false,"replacing":false}

func set_paused(value: bool) -> void:
	_paused = value
	_pause.text = "Resume" if value else "Pause"

func capture_state() -> Dictionary:
	set_paused(true)
	var result: Dictionary = _candidate.capture(frontier())
	if result.get("ok",false): _snapshot = result.state.duplicate(true)
	record("capture",result)
	return result

func reconstruct() -> Dictionary:
	if _snapshot.is_empty():
		var refused := {"ok":false,"reason":"Capture a completed state first"}
		record("reconstruct",refused); return refused
	var prepared: RefCounted = Candidate.new()
	var result: Dictionary = prepared.stage(get_tree(),_snapshot)
	if result.get("ok",false): result = prepared.activate(_candidate,frontier())
	if not result.get("ok",false):
		_retire_candidate(prepared); record("reconstruct",result); return result
	_retire_candidate(_candidate)
	_candidate = prepared; _sequence = 0; _replacements += 1; _snapshot = {}
	_observation = _candidate.observe()
	record("reconstruct",result)
	return result

func command(kind: String) -> Dictionary:
	var values: Dictionary
	if kind == "impulse":
		values = {"kind":"impulse_at","body_id":102,"impulse":Vector2(18,-8),"offset":Vector2(0,24)}
	else:
		values = {"kind":"sleep","body_id":102,"sleeping":kind == "sleep"}
	var result: Dictionary = _candidate.submit_commands({"generation":_candidate.generation(),"sequence":_sequence+1,
		"target_step":int(_candidate.observe().step)+1,"commands":[values]})
	if result.get("accepted",false): _sequence += 1
	record("command_"+kind,result)
	return result

func structural_change(kind: String) -> Dictionary:
	set_paused(true)
	var captured: Dictionary = _candidate.capture(frontier())
	if not captured.get("ok",false):
		record("structural_"+kind,captured); return captured
	var expected: Dictionary = captured.state
	var replacement: Dictionary = expected.duplicate(true)
	var refused := {"ok":false,"reason":"unsupported_structural_request"}
	if kind == "release":
		if replacement.joints.is_empty():
			record("structural_"+kind,refused); return refused
		replacement.joints.clear()
	elif kind == "spring":
		if replacement.joints.size()!=1 or replacement.joints[0].kind!="pin":
			record("structural_"+kind,refused); return refused
		var first: Dictionary = replacement.bodies[0]
		var second: Dictionary = replacement.bodies[1]
		var distance: float = first.pose.origin.distance_to(second.pose.origin)
		replacement.joints[0] = {"id":501,"kind":"spring","a":101,"b":102,
			"anchor_a":Vector2.ZERO,"anchor_b":Vector2.ZERO,"collisions_disabled":true,
			"parameters":{"rest_length":maxf(8.0,distance*0.75),"stiffness":8.0,"damping":1.0}}
	elif kind == "split":
		if not replacement.joints.is_empty() or replacement.bodies.size()!=1:
			refused.reason = "Use the free body assembly; coupled native material is outside this bench"
			record("structural_"+kind,refused); return refused
		var original: Dictionary = replacement.bodies[0].duplicate(true)
		var separation: float = float(original.shapes[0].data.y)*0.25
		var remaining_inertia: float = float(original.inertia)-float(original.mass)*separation*separation
		if remaining_inertia<=0.0:
			refused.reason = "Authored inertia cannot support this bounded split"
			record("structural_"+kind,refused); return refused
		replacement.bodies.clear()
		for side: int in [-1,1]:
			var fragment: Dictionary = original.duplicate(true)
			var offset: Vector2 = original.pose.basis_xform(Vector2(0,side*separation))
			fragment.id = 102 if side<0 else 103
			fragment.pose.origin += offset
			fragment.rest_pose.origin += original.rest_pose.basis_xform(Vector2(0,side*separation))
			fragment.velocity += Vector2(-offset.y,offset.x)*float(original.omega)
			fragment.mass = float(original.mass)*0.5
			fragment.inertia = remaining_inertia*0.5
			fragment.shapes[0].data.y *= 0.5
			replacement.bodies.append(fragment)
	else:
		record("structural_"+kind,refused); return refused
	var prepared: RefCounted = Candidate.new()
	var result: Dictionary = prepared.stage_transaction(get_tree(),expected,replacement)
	if result.get("ok",false): result = prepared.activate(_candidate,frontier())
	if not result.get("ok",false):
		_retire_candidate(prepared); record("structural_"+kind,result); return result
	_retire_candidate(_candidate)
	_candidate = prepared; _sequence = 0; _replacements += 1; _snapshot = {}
	_observation = _candidate.observe()
	record("structural_"+kind,result)
	return result

func step_once() -> Dictionary:
	if _candidate == null or _failed: return {"accepted":false,"reason":"unavailable"}
	var started: int = Time.get_ticks_usec()
	var result: Dictionary = _candidate.advance()
	_last_usec = Time.get_ticks_usec()-started
	if not result.get("accepted",false):
		_failed = true; record("step",result); return result
	_total_steps += 1; _observation = _candidate.observe()
	update_status(); queue_redraw()
	return result

func record(operation: String, result: Dictionary) -> void:
	var row := {"operation":operation,"ok":result.get("ok",result.get("accepted",false)),
		"reason":result.get("reason",""),"generation":_candidate.generation() if _candidate != null else 0}
	_history.append(row)
	if _history.size()>32: _history.pop_front()
	_notice.text = "%s: %s. Capture covers public mechanics; native matter and opaque solver caches are outside this bench." % [operation,str(row.reason)]
	update_status(); queue_redraw()

func status() -> Dictionary:
	return {"ok":not _failed,"mode":MODES[_mode],"generation":_candidate.generation() if _candidate != null else 0,
		"step":int(_observation.get("step",0)),"total_steps":_total_steps,"replacements":_replacements,
		"paused":_paused,"captured":not _snapshot.is_empty(),"last_step_usec":_last_usec,
		"observations":_observation.duplicate(true),"history":_history.duplicate(true),
		"retirements":retirement_rows(),
		"scope":"mechanical-only authored assembly; no native World or material ownership"}

func update_status() -> void:
	if _status == null: return
	_status.text = "Generation %d    Completed step %d    Total steps %d    Reconstructed %d    Captured %s    Step %.3f ms" % [
		_candidate.generation() if _candidate != null else 0,int(_observation.get("step",0)),_total_steps,_replacements,str(not _snapshot.is_empty()),float(_last_usec)/1000.0]

func _physics_process(_delta: float) -> void:
	_retry_retirements()
	if not _paused and not _failed: step_once()

func _retire_candidate(candidate: RefCounted) -> void:
	if candidate == null: return
	var custody := CandidateCustody.new(candidate)
	if not custody.retry().get("complete", false): _retirements.append(custody)

func _retry_retirements() -> void:
	var tree: SceneTree = get_tree()
	if tree.has_meta(RETIREMENT_META):
		for custody: RefCounted in tree.get_meta(RETIREMENT_META):
			if not _retirements.has(custody): _retirements.append(custody)
		tree.remove_meta(RETIREMENT_META)
	var pending: Array[RefCounted] = []
	for custody: RefCounted in _retirements:
		if not custody.retry().get("complete", false): pending.append(custody)
	_retirements = pending

func retirement_rows() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for custody: RefCounted in _retirements: result.append(custody.rows())
	return result

func _handoff_retirements() -> void:
	_retry_retirements()
	if _retirements.is_empty(): return
	get_tree().set_meta(RETIREMENT_META, _retirements.duplicate())
	print("RAPIER_EVALUATOR_RETIREMENT_HANDOFF ", JSON.stringify(retirement_rows()))
	_retirements.clear()

func _draw() -> void:
	var size: Vector2 = get_viewport_rect().size
	var zoom: float = minf((size.x-80.0)/1024.0,(size.y-300.0)/512.0)
	var origin := Vector2((size.x-1024.0*zoom)*0.5,280)
	draw_rect(Rect2(origin,Vector2(1024,512)*zoom),Color(0.035,0.055,0.085))
	var states: PackedFloat64Array = _observation.get("states",PackedFloat64Array())
	var ids: PackedInt64Array = _observation.get("body_ids",PackedInt64Array())
	var points: Dictionary = {}
	for offset: int in range(0,states.size(),STRIDE):
		var point := Vector2(states[offset],states[offset+1])
		var dimensions := Vector2(states[offset+7],states[offset+8])
		var id: int = ids[offset/STRIDE]
		points[id] = point
		draw_set_transform(origin+point*zoom,states[offset+2],Vector2.ONE*zoom)
		var color := Color(0.95,0.7,0.3) if id==101 else (Color(0.42,0.51,0.60) if states[offset+9]!=0 else Color(0.30,0.72,0.92))
		draw_rect(Rect2(-dimensions*0.5,dimensions),color)
		draw_line(Vector2.ZERO,Vector2(dimensions.x*0.5,0),Color(0.04,0.12,0.2),1.2)
	draw_set_transform(Vector2.ZERO)
	if points.has(101) and points.has(102):
		draw_line(origin+points[101]*zoom,origin+points[102]*zoom,Color(0.9,0.75,0.45,0.5),2.0)

func _exit_tree() -> void:
	_retire_candidate(_candidate)
	_candidate = null
	_handoff_retirements()
