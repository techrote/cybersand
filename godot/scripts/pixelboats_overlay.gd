extends Control
const Camera = preload("res://scripts/pixel_camera_transform.gd")
const CompartmentVisual = preload("res://scripts/pixelboats_compartment_visual.gd")
var wb: Control
var options := {"mass":false,"forces":false,"tethers":true,"compartments":false}
var state: Dictionary = {}
var parts: Array = []
var pose := Transform2D.IDENTITY

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func bind(workbench: Control) -> void:
	wb = workbench
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func present(value: Dictionary, _rig: Variant, body: Dictionary) -> void:
	state = value
	parts = body.get("retained_parts",[])
	pose = Transform2D(float(body.get("rotation",0.0)),Vector2(body.get("position",Vector2.ZERO)))
	queue_redraw()

func _point(value: Vector2) -> Vector2:
	return Camera.world_to_local(value,wb.host.presentation_camera_origin(),wb.host.current_view_size,wb.host.view_content_rect())

func _line(a: Vector2,b: Vector2,color: Color,width: float = 1.5) -> void:
	var start := _point(a)
	var end := _point(b)
	if start.is_finite() and end.is_finite(): draw_line(start,end,color,width,true)

func _draw() -> void:
	if wb == null or state.is_empty(): return
	CompartmentVisual.draw_owned_water(self,state.get("flooding",{}),pose,_point,bool(options.compartments))
	var center: Vector2 = state.get("center_of_mass",pose.origin)
	if not center.is_finite(): return
	if options.mass:
		var p := _point(center)
		draw_line(p-Vector2(5,0),p+Vector2(5,0),Color("#ffd37d"),2.0)
		draw_line(p-Vector2(0,5),p+Vector2(0,5),Color("#ffd37d"),2.0)
	if options.forces:
		var weight: Variant = state.get("effective_weight")
		if (weight is float or weight is int) and is_finite(float(weight)):
			_line(center,center+Vector2(0,clampf(float(weight)*0.025,-100.0,100.0)),Color("#f1a576"),2.0)
		var impulse: Variant = state.get("hydro",{}).get("buoyancy_impulse")
		var dt := float(state.get("physics_delta",0.0))
		if impulse is Vector2 and impulse.is_finite() and dt > 0.0:
			_line(center,center+(impulse/dt*0.025).limit_length(100.0),Color("#74dbc8"),2.0)
	if options.tethers:
		var tow: Dictionary = state.get("tow",{})
		if tow.get("state","") == "attached" and tow.get("source_point") is Vector2 and tow.get("target_point") is Vector2:
			var colour := Color("#edab64") if float(tow.get("load",0.0)) > 200.0 else Color("#8bcfbe")
			_line(tow.source_point,tow.target_point,colour,2.0)
		var anchor_state := str(state.get("anchor_state","stowed"))
		var anchor_attachment: Variant = state.get("anchor_attachment")
		var drogue_attachment: Variant = state.get("drogue_attachment")
		if anchor_attachment is Vector2 and anchor_attachment.is_finite():
			if anchor_state == "laboratory" and state.get("anchor_point") is Vector2:
				_line(pose*anchor_attachment,state.anchor_point,Color("#e6c887"))
			elif anchor_state in ["physical","retrieving"]:
				_part_tether(int(state.get("anchor_part",-1)),anchor_attachment,Color("#e6c887"))
		if drogue_attachment is Vector2 and drogue_attachment.is_finite() and str(state.get("drogue_state","stowed")) in ["deployed","retrieving"]:
			_part_tether(int(state.get("drogue_part",-1)),drogue_attachment,Color("#86bce7"))

func _part_tether(part: int, local: Vector2, color: Color) -> void:
	if part < 0 or part >= parts.size(): return
	var target: Variant = parts[part].get("position")
	if target is Vector2: _line(pose*local,target,color)
