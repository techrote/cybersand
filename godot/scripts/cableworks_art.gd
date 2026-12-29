extends RefCounted

# All geometry comes from the same presented actor frame as the painted parts.
const Tools = preload("res://scripts/cableworks_tools.gd")
const DARK := Color("071420")
const PALE := Color("dbffff")
const HOT := Color("ffae42")
const COOL := Color("39e3ec")
var _last := {}
var _player: AudioStreamPlayer
var _clips := {}

func draw(canvas,part: Dictionary) -> void:
	var line: Dictionary = part.cue.cable
	var scale: float = maxf(1,canvas.size.x / canvas._view_size.x)
	var pose: Transform2D = part.transform
	var root: Vector2 = canvas._point(pose.origin)
	var points: PackedVector2Array = line.points
	var ink := HOT if line.tension > 0 else COOL
	if points.size() > 1:
		points = points.duplicate()
		points[0] = root
		for i in range(1,points.size()): points[i] = canvas._point(points[i])
		canvas.draw_polyline(points,DARK,scale*1.1+1,true)
		canvas.draw_polyline(points,ink,maxf(1.3,scale*0.58),true)
		for i in range(1,points.size()):
			canvas.draw_circle(points[i],2.0*scale,DARK)
			canvas.draw_circle(points[i],1.4*scale,PALE if i < points.size()-1 else ink)
		if line.moving: canvas.draw_arc(points[-1],scale*2.8,0,TAU,20,HOT,1.6,true)
	if line.next.is_finite():
		var target: Vector2 = canvas._point(line.next)
		canvas.draw_arc(target,scale*2.4,0,TAU,16,DARK,3,true)
		canvas.draw_arc(target,scale*2.4,0,TAU,16,PALE,1.3,true)
	if line.jet:
		var tip: Vector2 = root - Vector2.RIGHT * line.jet * scale * 13.0
		canvas.draw_line(root,tip,COOL,3.0*scale,true)
		canvas.draw_line(root,tip,PALE,1.3*scale,true)
	if line.event_time > 0:
		var at: Vector2 = canvas._point(line.event_point)
		var r: float = scale*(3.0+32.0*(0.24-line.event_time))
		var failed: bool = line.event in ["miss","broken","empty"]
		var glow := Color("ff5e66") if failed else PALE if line.event == "release" else HOT
		glow.a = clampf(line.event_time*8,0,1)
		if failed:
			for side in [-1,1]:
				var d := Vector2(1,side)*r*0.6
				canvas.draw_line(at-d,at+d,glow,2,true)
		else: canvas.draw_arc(at,r,0,TAU,24,glow,1.5,true)
		if _last.get(part.actor_id) != line.serial:
			_last[part.actor_id] = line.serial
			_sound(canvas,line.event)
	var kit: Dictionary = part.cue.get("salvage",{})
	for shot: Dictionary in kit.get("shots",[]):
		var at: Vector2 = canvas._point(shot.at)
		var paint: Color = Tools.INK[shot.kind]
		canvas.draw_line(at,canvas._point(shot.from),paint,scale,true)
		canvas.draw_circle(at,scale*2,DARK)
		canvas.draw_circle(at,scale*1.4,paint)
		if shot.kind == Tools.DRONE: canvas.draw_arc(at,scale*10,0,TAU,30,paint,1.5,true)
	var flash: Dictionary = kit.get("flash",{})
	if not flash.is_empty():
		canvas.draw_arc(canvas._point(flash.at),scale*flash.radius,0,TAU,32,HOT if flash.ok else Color.SALMON,flash.ticks/4.0,true)
	if part.cue.has("tripod"):
		var tripod: Dictionary = part.cue.tripod
		if tripod.hold != null:
			canvas.draw_line(root,canvas._point(tripod.hold),HOT,2,true)
			canvas.draw_circle(canvas._point(tripod.hold),scale*1.6,PALE)
		if canvas.painted:
			var hex := PackedVector2Array()
			for v: Vector2 in [Vector2(-5,0),Vector2(-3,-4),Vector2(3,-4),Vector2(5,0),Vector2(3,4),Vector2(-3,4)]:
				hex.append(canvas._point(pose*v))
			canvas.draw_colored_polygon(hex,Color("184b58"))
			hex.append(hex[0])
			canvas.draw_polyline(hex,COOL,scale*0.8,true)
			canvas.draw_line(canvas._point(pose*Vector2(-2,-1)),canvas._point(pose*Vector2(3,-1)),PALE,scale,true)
			canvas.draw_circle(root+pose.y*scale,scale,HOT if tripod.thrust > 0 else COOL)

# Short damped clicks and air transients, once per published event.
func _sound(canvas,kind: String) -> void:
	if DisplayServer.get_name() == "headless": return
	if not is_instance_valid(_player):
		_player = AudioStreamPlayer.new()
		_player.volume_db = -15
		canvas.add_child.call_deferred(_player)
	if not _clips.has(kind):
		var hz: float = {"cast":840,"taut":510,"broken":115,"miss":150,"limit":290,
			"wrap":1100,"release":660,"jet":95,"empty":185}.get(kind,740)
		var wave := AudioStreamWAV.new()
		wave.mix_rate = 22050
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		var samples := PackedByteArray()
		samples.resize(4096)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1086
		for i in 2048:
			var t := i / 22050.0
			var noise := rng.randf_range(-0.6,0.6) * (1.0 if hz < 220 else 0.15)
			samples.encode_s16(i*2,roundi(19000*exp(-47*t)*(sin(TAU*hz*t*(1.0-t*3.4))+noise)))
		wave.data = samples
		_clips[kind] = wave
	_player.stream = _clips[kind]
	_player.play.call_deferred()
