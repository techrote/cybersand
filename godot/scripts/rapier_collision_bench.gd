extends Node2D
## Visible, bounded collision witnesses using the common production owner.
const Candidate = preload("res://scripts/rapier_semantic_reconstruction.gd")
const Continuity = preload("res://scripts/rapier_continuity_workshop.gd")
const MODES: Array[String] = ["Thin wall / circle", "Thin wall / box", "Moving target / crossing", "Moving target / near miss"]
const RETIREMENT_META: StringName = &"_cybersand_physics_retirement_custody_v1"
const MAX_STEPS: int = 8
var _candidate: RefCounted
var _retirements: Array[RefCounted] = []
var _mode: int = 0
var _authored: Dictionary = {}
var _observation: Dictionary = {}
var _trace: Array[Dictionary] = []
var _replaying: bool = false
var _elapsed: float = 0.0
var _failed: bool = false
var _replacements: int = 0
var _status: Label
var _outcome: Label
var _notice: Label
var _notes: LineEdit
var _play: Button
var _picker: OptionButton

func _ready() -> void:
	_retry_retirements()
	var layer := CanvasLayer.new()
	add_child(layer)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	for side: String in ["left", "right", "top"]: margin.add_theme_constant_override("margin_"+side,28)
	layer.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	margin.add_child(column)
	var title := Label.new()
	title.text = "CYBERSAND / COLLISION BENCH"
	title.add_theme_font_size_override("font_size",28)
	column.add_child(title)
	var scope := Label.new()
	scope.text = "DRAFT / HOLD    One physical turn per step · slow replay · completed motion"
	scope.modulate = Color(0.65,0.77,0.87)
	column.add_child(scope)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	column.add_child(row)
	_picker = OptionButton.new()
	for mode: String in MODES: _picker.add_item(mode)
	_picker.item_selected.connect(select_mode)
	row.add_child(_picker)
	_button(row,"Fresh attempt",func() -> void: select_mode(_mode))
	_button(row,"Single step",func() -> void: set_replaying(false); step_once())
	_play = _button(row,"Slow replay",func() -> void: set_replaying(not _replaying))
	_button(row,"Save observation",func() -> void:
		var result: Dictionary = record_observation(_notes.text)
		_notice.text = "Saved: "+str(result.path) if result.get("ok",false) else str(result.get("reason","Could not save")))
	_button(row,"Physics workshop",func() -> void: get_tree().change_scene_to_file("res://rapier_synthesis.tscn"))
	_notes = LineEdit.new()
	_notes.placeholder_text = "Optional reproduction note; saved locally with exact completed positions and velocities"
	_notes.max_length = 4096
	column.add_child(_notes)
	_status = Label.new(); column.add_child(_status)
	_outcome = Label.new(); column.add_child(_outcome)
	_notice = Label.new()
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.modulate = Color(0.85,0.79,0.57)
	column.add_child(_notice)
	get_viewport().size_changed.connect(queue_redraw)
	_start_initial_attempt.call_deferred()

func _start_initial_attempt() -> void:
	# The actual scene entry point is still being attached while _ready runs.
	# Semantic staging adds its separate World to the SceneTree root, so wait
	# for that parent to finish admitting this scene before staging any owner.
	if not is_inside_tree() or is_queued_for_deletion(): return
	# An explicit request can already have admitted and advanced an attempt
	# before this deferred callback. Readiness must preserve that generation.
	if _candidate == null: select_mode(0)
	print("RAPIER_COLLISION_BENCH_READY ",JSON.stringify({"ok":_candidate!=null and not _failed,
		"scene_path":scene_file_path,"project_path":ProjectSettings.globalize_path("res://"),
		"executable_path":OS.get_executable_path(),"engine":Engine.get_version_info().string,
		"display":DisplayServer.get_name(),"renderer":RenderingServer.get_current_rendering_method()}))

func _button(row: HBoxContainer, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text; button.pressed.connect(action); row.add_child(button)
	return button

func _body(id: int, point: Vector2, velocity: Vector2, shape: String, data: Variant, fixed: bool = false) -> Dictionary:
	var inertia: float = 0.5*float(data)*float(data) if shape=="circle" else (data.x*data.x+data.y*data.y)/12.0
	return {"id":id,"rest_pose":Transform2D(0,point),"pose":Transform2D(0,point),"velocity":velocity,
		"omega":0.0,"sleeping":false,"can_sleep":false,"static":fixed,"mass":1.0,"inertia":inertia,
		"com":Vector2.ZERO,"gravity":0.0,"linear_damp":0.0,"angular_damp":0.0,"friction":0.0,"bounce":0.0,
		"layer":1,"mask":1,"ccd":2 if id==101 else 0,
		"shapes":[{"kind":shape,"data":data,"pose":Transform2D.IDENTITY,"disabled":false}]}

func authored(mode: int) -> Dictionary:
	var bodies: Array
	if mode<2:
		bodies = [_body(101,Vector2(16,32),Vector2(12000,0),"circle",1.0) if mode==0 else
			_body(101,Vector2(16,32),Vector2(12000,0),"rectangle",Vector2(10,10)),
			_body(202,Vector2(128,32),Vector2.ZERO,"rectangle",Vector2(1,64),true)]
	else:
		bodies = [_body(101,Vector2(-500,0),Vector2(30000,0),"circle",5.0),
			_body(202,Vector2(-250,-250 if mode==2 else -500),Vector2(0,30000),"rectangle",Vector2(4,160))]
	return {"schema":1,"source_generation":0,"source_step":0,"fixed_delta":1.0/60.0,"bodies":bodies,"joints":[]}

func select_mode(mode: int) -> bool:
	if mode<0 or mode>=MODES.size(): return false
	set_replaying(false)
	var model: Dictionary = authored(mode)
	var prepared: RefCounted = Candidate.new()
	var result: Dictionary = prepared.stage(get_tree(),model)
	if result.get("ok",false): result = prepared.activate()
	if not result.get("ok",false):
		_retire(prepared)
		_notice.text = "Preparation refused: "+str(result.get("reason","unknown"))
		return false
	if _candidate != null: _replacements += 1
	_retire(_candidate)
	_candidate = prepared; _mode = mode; _authored = model; _failed = false
	_observation = _candidate.observe(); _trace = [_observation.duplicate(true)]
	_picker.select(mode)
	_notice.text = "Step once to inspect impact. Slow replay displays five unchanged physical turns per wall second, then stops after eight. Lines connect completed poses; they do not show solver substeps."
	_update_status(); queue_redraw()
	return true

func set_replaying(value: bool) -> void:
	_replaying = value; _elapsed = 0.0
	if _play != null: _play.text = "Stop replay" if value else "Slow replay"

func step_once() -> Dictionary:
	if _candidate == null or _failed: return {"accepted":false,"reason":"unavailable"}
	if int(_observation.get("step",0))>=MAX_STEPS:
		set_replaying(false); return {"accepted":false,"reason":"eight_step_limit"}
	var result: Dictionary = _candidate.advance()
	if not result.get("accepted",false):
		_failed = true; set_replaying(false)
		_notice.text = "Step refused: "+str(result.get("reason","unknown")); return result
	_observation = _candidate.observe(); _trace.append(_observation.duplicate(true))
	if int(_observation.step)>=MAX_STEPS: set_replaying(false)
	_update_status(); queue_redraw()
	return result

func collision_observation() -> Dictionary:
	if _trace.size()<2: return {"executed":false,"scope":"No collision outcome exists before a completed turn"}
	var first: PackedFloat64Array = _trace[1].states
	var a: Vector2 = Vector2(first[3],first[4])
	var b: Vector2 = Vector2(first[13],first[14])
	var velocity_changed: bool = a.distance_to(_authored.bodies[0].velocity)>0.01 or b.distance_to(_authored.bodies[1].velocity)>0.01 or absf(first[5])>0.01 or absf(first[15])>0.01
	var free_a: Vector2 = _authored.bodies[0].pose.origin+_authored.bodies[0].velocity/60.0
	var free_b: Vector2 = _authored.bodies[1].pose.origin+_authored.bodies[1].velocity/60.0
	# CCD can limit displacement before the following contact solve changes
	# velocity. Report both witnesses rather than falsely requiring an impulse
	# in the first turn of every supported fixed-target collision.
	var displacement_changed: bool = Vector2(first[0],first[1]).distance_to(free_a)>0.01 or Vector2(first[10],first[11]).distance_to(free_b)>0.01
	var changed: bool = velocity_changed or displacement_changed
	var result := {"executed":true,"response_in_first_turn":changed,
		"velocity_response_first_turn":velocity_changed,"displacement_response_first_turn":displacement_changed,
		"first_mover_velocity":a,"first_target_velocity":b,
		"scope":"Departure from authored free motion in completed displacement or velocity; not a direct impulse measurement, general CCD qualification or owner acceptance"}
	if _mode<2:
		var half_width: float = 1.0 if _mode==0 else 5.0
		var maximum_x: float = -INF
		for row: Dictionary in _trace: maximum_x = maxf(maximum_x,float(row.states[0]))
		result.maximum_mover_center_x = maximum_x
		result.penetration_px = maxf(0.0,maximum_x+half_width-127.5)
		result.allowed_penetration_px = 0.25
		result.predicate_met = changed and float(result.penetration_px)<=0.25
		result.expectation = "Contact response; penetration no greater than 0.25 px"
	else:
		result.expected_contact = _mode==2
		result.predicate_met = changed if _mode==2 else not changed
		result.linear_momentum_error = (a+b-Vector2(30000,30000)).length()
		result.expectation = "A response in the first crossing turn" if _mode==2 else "Free motion: paths cross at different times"
	return result

func status() -> Dictionary:
	return {"scene_operational":not _failed,"mode":_mode,"name":MODES[_mode],
		"generation":_candidate.generation() if _candidate != null else 0,
		"step":int(_observation.get("step",0)),"fixed_delta":1.0/60.0,"replacements":_replacements,
		"authored":_authored.duplicate(true),"observation":_observation.duplicate(true),
		"completed_trace":_trace.duplicate(true),"collision_observation":collision_observation(),
		"retirements":retirement_rows(),"owner_physical_acceptance":false,
		"scope":"Mechanical-only production owner; no native World. Unsupported collision outcomes remain visible."}

func _update_status() -> void:
	if _candidate==null: return
	_status.text = "%s    Generation %d    Completed turns %d / %d    Bodies 2    Moving body CCD on · target CCD off" % [MODES[_mode],_candidate.generation(),int(_observation.step),MAX_STEPS]
	var result: Dictionary = collision_observation()
	if not result.executed:
		_outcome.text = "Ready. No collision result has been inferred from the initial picture."
		_outcome.modulate = Color(0.65,0.77,0.87)
	else:
		_outcome.text = ("Observed condition met. Target: " if result.predicate_met else "Observed limitation. Target: ")+str(result.expectation)
		if result.has("penetration_px"): _outcome.text += "    Maximum penetration %.4f px" % result.penetration_px
		else: _outcome.text += "    Mover velocity %s · target velocity %s" % [str(result.first_mover_velocity),str(result.first_target_velocity)]
		_outcome.modulate = Color(0.45,0.87,0.70) if result.predicate_met else Color(1.0,0.63,0.34)

func record_observation(note: String, output_directory: String = "user://rapier-synthesis-evaluation") -> Dictionary:
	if note.length()>4096: return {"ok":false,"reason":"Note exceeds 4096 characters"}
	var directory: String = ProjectSettings.globalize_path(output_directory)
	if DirAccess.make_dir_recursive_absolute(directory)!=OK: return {"ok":false,"reason":"Cannot create report directory"}
	var path: String = directory.path_join("collision-%d-%d.json" % [_mode,Time.get_ticks_usec()])
	var report: Dictionary = status()
	report.merge({"schema":"cybersand.rapier-production.owner-collision-observation.v1","note":note,
		"recorded_utc":Time.get_datetime_string_from_system(true),"engine":Engine.get_version_info().string,
		"executable_path":OS.get_executable_path(),"renderer":RenderingServer.get_current_rendering_method(),
		"platform":OS.get_name(),"video_adapter":RenderingServer.get_video_adapter_name()})
	var manifest: String = OS.get_executable_path().get_base_dir().path_join("physics-package.json")
	if FileAccess.file_exists(manifest):
		report.package_manifest_sha256 = FileAccess.get_sha256(manifest)
		report.package_identity_scope = "Scene reads identity; the shipped launcher independently verifies the complete package"
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file==null: return {"ok":false,"reason":"Cannot open report"}
	file.store_string(JSON.stringify(report,"\t")+"\n"); file.flush()
	var error: Error = file.get_error(); file.close()
	if error==OK: preload("res://scripts/export_path_actions.gd").show_for(_status,path)
	return {"ok":error==OK,"path":path,"reason":error_string(error)}

func _physics_process(delta: float) -> void:
	_retry_retirements()
	if not _replaying: return
	_elapsed += delta
	if _elapsed>=0.2:
		_elapsed -= 0.2; step_once()

func _draw() -> void:
	if _trace.is_empty(): return
	var plot := Rect2(Vector2(48,310),Vector2(maxf(100,get_viewport_rect().size.x-96),maxf(100,get_viewport_rect().size.y-366)))
	draw_rect(plot,Color(0.035,0.055,0.085))
	draw_rect(plot,Color(0.22,0.34,0.45),false,1.0)
	var bounds := Rect2(Vector2(_trace[0].states[0],_trace[0].states[1]),Vector2.ZERO)
	for row: Dictionary in _trace:
		for offset: int in [0,10]: bounds = bounds.expand(Vector2(row.states[offset],row.states[offset+1]))
	bounds = bounds.grow(100 if _mode>=2 else 38)
	var zoom: float = minf((plot.size.x-60)/maxf(bounds.size.x,1),(plot.size.y-60)/maxf(bounds.size.y,1))
	var origin: Vector2 = plot.get_center()-bounds.get_center()*zoom
	for slot: int in range(2):
		var color := Color(0.35,0.80,1.0) if slot==0 else Color(1.0,0.69,0.28)
		for turn: int in range(1,_trace.size()):
			var before: PackedFloat64Array = _trace[turn-1].states
			var after: PackedFloat64Array = _trace[turn].states
			draw_line(origin+Vector2(before[slot*10],before[slot*10+1])*zoom,origin+Vector2(after[slot*10],after[slot*10+1])*zoom,Color(color,0.45),2.0)
		var shape: Dictionary = _authored.bodies[slot].shapes[0]
		for turn: int in [0,_trace.size()-1]:
			var values: PackedFloat64Array = _trace[turn].states
			draw_set_transform(origin+Vector2(values[slot*10],values[slot*10+1])*zoom,values[slot*10+2],Vector2.ONE*zoom)
			var ink := Color(color,0.25) if turn==0 and _trace.size()>1 else color
			if shape.kind=="circle": draw_circle(Vector2.ZERO,float(shape.data),ink)
			else: draw_rect(Rect2(-Vector2(shape.data)*0.5,Vector2(shape.data)),ink)
			draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	draw_string(ThemeDB.fallback_font,plot.position+Vector2(18,24),"BLUE: moving body    AMBER: target    Faint: initial pose    Lines: completed-pose samples",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color(0.7,0.8,0.9))

func _retire(candidate: RefCounted) -> void:
	if candidate==null: return
	var custody := Continuity.CandidateCustody.new(candidate)
	if not custody.retry().get("complete",false): _retirements.append(custody)

func retirement_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for custody: RefCounted in _retirements: rows.append(custody.rows())
	return rows

func _retry_retirements() -> void:
	if get_tree().has_meta(RETIREMENT_META):
		for custody: RefCounted in get_tree().get_meta(RETIREMENT_META):
			if not _retirements.has(custody): _retirements.append(custody)
		get_tree().remove_meta(RETIREMENT_META)
	var pending: Array[RefCounted] = []
	for custody: RefCounted in _retirements:
		if not custody.retry().get("complete",false): pending.append(custody)
	_retirements = pending

func _exit_tree() -> void:
	_retire(_candidate); _candidate = null
	_retry_retirements()
	if not _retirements.is_empty(): get_tree().set_meta(RETIREMENT_META,_retirements.duplicate())
	_retirements.clear()
