extends RefCounted

# The hook, pivots and root all come from the presented frame. Never draw
# a cosmetic catenary through terrain that the clearance solver kept out.
const Tools = preload("res://scripts/cableworks_tools.gd")
const DARK := Color("070f1b")
const PALE := Color("fff8e5")
const HOT := Color("ffad54")
const COOL := Color("86caff")
const CORAL := Color("ff7062")
const ASSIST := Color("dfabff")
var _last := {}
var _player: AudioStreamPlayer
var _clips := {}
var _audible := {}

func draw(canvas,part: Dictionary) -> void:
	var line: Dictionary = part.cue.cable
	var scale: float = canvas.size.x / canvas._view_size.x
	if scale <= 0.0: return
	var pose: Transform2D = part.transform
	var root: Vector2 = canvas._point(pose.origin)
	var radius := clampf(scale*2.45,5.0,16.0)
	var previous: Dictionary = _last.get(part.actor_id,{})
	var tripod: Dictionary = part.cue.get("tripod",{})
	var kit: Dictionary = part.cue.get("salvage",{})
	var visible := Rect2(Vector2.ZERO,canvas.size).grow(12.0*scale).has_point(root)
	_guide(canvas,kit.get("preview",{}),scale)
	_line(canvas,root,line,scale,radius)
	_event(canvas,line,radius)
	_payload(canvas,kit,scale)
	if visible:
		if line.jet:
			_plume(canvas,root,Vector2.LEFT*line.jet,scale,COOL)
		if not tripod.is_empty():
			_tripod(canvas,pose,tripod,scale)
		elif canvas.painted:
			_shell(canvas,pose,line,scale)
	_feedback(canvas,part.actor_id,previous,line,tripod,kit,visible)

func _line(canvas,root: Vector2,line: Dictionary,scale: float,radius: float) -> void:
	var points: PackedVector2Array = line.points
	var load_fraction := clampf(line.get("load",0.0),0.0,1.0)
	var ink := Color("ffc479").lerp(Color("ff813f"),load_fraction) if line.tension > 0.0 else COOL
	var width := clampf(scale*0.45,1.35,3.4) + load_fraction*0.75
	if points.size() > 1:
		points = points.duplicate()
		points[0] = root
		for i in range(1,points.size()): points[i] = canvas._point(points[i])
		canvas.draw_polyline(points,DARK,width+2.0,true)
		if line.get("slack",0.0) > 0.35 and line.tension <= 0.0:
			for i in range(1,points.size()):
				canvas.draw_dashed_line(points[i-1],points[i],ink,width,maxf(5.0,width*3.0),true)
		else:
			canvas.draw_polyline(points,ink,width,true)
		for i in range(1,points.size()-1):
			var s := maxf(2.7,width*1.9)
			_plate(canvas,Transform2D(0.0,points[i]),s,[Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT],PALE)
		var at := points[-1]
		var r := radius*0.59
		canvas.draw_circle(at,r+1.8,DARK)
		canvas.draw_circle(at,r,ink)
		if line.moving:
			_ring(canvas,at,radius*1.11,ink)
		if line.get("assisted",false): canvas.draw_circle(at,r*0.56,ASSIST)
	if line.get("clear_end",Vector2.INF).is_finite() and points.is_empty():
		_reach(canvas,root,canvas._point(line.clear_end),radius)
	if line.next.is_finite():
		var target: Vector2 = canvas._point(line.next)
		var hint := ASSIST if line.get("next_assisted",false) else PALE
		var bounds := Rect2(Vector2.ZERO,canvas.size).grow(-radius-2.0)
		if not bounds.has_area(): return
		if bounds.has_point(target):
			if line.get("next_assisted",false):
				for i in 4:
					_ring(canvas,target,radius,hint,i*PI*0.5+0.2,(i+1)*PI*0.5-0.2)
			else: _ring(canvas,target,radius,hint)
		elif bounds.has_point(root):
			# An edge chevron is shown only when a ray actually found purchase.
			var along := root.direction_to(target)
			var end := target
			for axis in 2:
				if absf(along[axis]) < 0.001: continue
				var side: float = bounds.end[axis] if along[axis]>0.0 else bounds.position[axis]
				var candidate: Vector2 = root + along*(side-root[axis])/along[axis]
				if root.distance_squared_to(candidate)<root.distance_squared_to(end): end = candidate
			_plate(canvas,Transform2D(along.angle(),end),minf(radius,8.0),
				[Vector2(0.7,0),Vector2(-0.6,0.65),Vector2(-0.6,-0.65)],hint)

# A short crossbar ends an empty sight line. Don't paint a full circle
# over the level or imply a possible catch through an intervening body.
func _reach(canvas,root: Vector2,tip: Vector2,r: float) -> void:
	if not Rect2(Vector2.ZERO,canvas.size).has_point(root): return
	var axis := root.direction_to(tip)
	var normal := axis.orthogonal()
	var length := root.distance_to(tip)
	if length < 4*r: return
	for i in [0.25,0.5,0.75]:
		var p := root.lerp(tip,i)
		if p.distance_to(root) < 3*r: continue
		canvas.draw_line(p-axis*2.0,p+axis*2.0,Color(DARK,0.7),3.0,true)
		canvas.draw_line(p-axis*2.0,p+axis*2.0,Color(PALE,0.8),1.3,true)
	var bar := normal*clampf(r*0.82,5.0,10.0)
	canvas.draw_line(tip-bar,tip+bar,DARK,4.0,true)
	canvas.draw_line(tip-bar,tip+bar,CORAL,2.0,true)

func _ring(canvas,point: Vector2,r: float,c: Color,a: float=0.0,b: float=TAU) -> void:
	canvas.draw_arc(point,r,a,b,24,DARK,3.4,true)
	canvas.draw_arc(point,r,a,b,24,c,1.55,true)

func _event(canvas,line: Dictionary,radius: float) -> void:
	if line.event_time <= 0 or line.event in ["jet","wrap","unwrap"]: return
	var at: Vector2 = canvas._point(line.event_point)
	var r: float = radius*(1.2+10.0*(0.24-line.event_time))
	var failed: bool = line.event in ["miss","broken","empty"]
	var glow := CORAL if failed else PALE if line.event == "release" else HOT
	glow.a = clampf(line.event_time*6.0,0.0,1.0)
	if failed:
		for side in [-1,1]:
			var d := Vector2(1,side)*r*0.56
			canvas.draw_line(at-d,at+d,Color(DARK,glow.a),4,true)
			canvas.draw_line(at-d,at+d,glow,2.2,true)
	else:
		canvas.draw_arc(at,r,0,TAU,24,glow,1.5,true)

func _payload(canvas,kit: Dictionary,scale: float) -> void:
	for shot: Dictionary in kit.get("shots",[]):
		var at: Vector2 = canvas._point(shot.at)
		var paint: Color = Tools.INK[shot.kind]
		canvas.draw_line(at,canvas._point(shot.from),paint,maxf(scale,1.0),true)
		canvas.draw_circle(at,maxf(3.0,scale*1.65)+1.0,DARK)
		canvas.draw_circle(at,maxf(2.0,scale*1.5),paint)
		if shot.kind == Tools.DRONE: canvas.draw_arc(at,scale*10,0,TAU,30,paint,1.5,true)
	var flash: Dictionary = kit.get("flash",{})
	if not flash.is_empty():
		canvas.draw_arc(canvas._point(flash.at),scale*flash.radius,0,TAU,32,HOT if flash.ok else Color.SALMON,flash.ticks/4.0,true)

# A tiny high-contrast panel on the physical hull, with hardware unique
# to the active profile. Keep hook arm, mount, feet and limb poses visible.
func _plate(canvas,pose: Transform2D,scale: float,vertices: Array,color: Color) -> void:
	var path := PackedVector2Array()
	for v: Vector2 in vertices: path.append(pose*(v*scale))
	canvas.draw_colored_polygon(path,color)
	path.append(path[0])
	canvas.draw_polyline(path,DARK,clampf(scale*0.47,1.3,3.0),true)

func _shell(canvas,pose: Transform2D,line: Dictionary,scale: float) -> void:
	var t := Transform2D(pose.get_rotation(),canvas._point(pose.origin))
	var heavy: bool = line.profile == "cw_winchbug"
	# At overview zoom, keep the pilot larger than a hook marker without
	# shifting the mount, shoes or line away from their physical poses.
	var s := maxf(1.9 if heavy else 2.25,scale)
	match line.profile:
		"cw_winchbug","cw_hauler":
			var half := 5.0 if heavy else 3.0
			_plate(canvas,t,s,[Vector2(-half,-1.7),Vector2(-half+1.0,-3.1),Vector2(half-1.0,-3.1),
				Vector2(half,-1.7),Vector2(half,2.7),Vector2(-half,2.7)],HOT if heavy else CORAL)
			var hub := t.origin
			var r := 2.65*s if heavy else 2.1*s
			var wheel := Vector2.from_angle(t.get_rotation()-float(line.get("payout",0.0))*0.44)
			canvas.draw_circle(hub,r,DARK)
			canvas.draw_circle(hub,r*0.68,Color("576578"))
			canvas.draw_line(hub-wheel*r*0.62,hub+wheel*r*0.62,PALE,maxf(1.8,s*0.55),true)
			if heavy:
				var paint := PALE if line.get("gear",1.0)>1.0 else DARK
				for side: float in [-1.0,1.0]:
					canvas.draw_line(t*(Vector2(3.75*side,-1.4)*s),t*(Vector2(3.75*side,1.25)*s),paint,maxf(1.2,s*0.74),true)
		"cw_sidejet":
			var wing := COOL.lerp(PALE,clampf(2.3-scale,0.0,0.55))
			_plate(canvas,t,s,[Vector2(-2,-2.6),Vector2(2,-2.6),Vector2(2.7,2),Vector2(-2.7,2)],Color("365d9e"))
			for side: float in [-1.0,1.0]:
				_plate(canvas,t,s,[Vector2(1.5*side,-1.0),Vector2(4.25*side,-2.1),Vector2(4.25*side,1.8),
					Vector2(1.5*side,1.2)],wing)
			canvas.draw_circle(t.origin,s*0.74,PALE)
		_:
			_plate(canvas,t,s,[Vector2(-2.9,-1.7),Vector2(-1.1,-3.2),Vector2(2.7,-1.7),Vector2(2.5,1.2),
				Vector2(0,3.15),Vector2(-2.75,1.55)],PALE)
			canvas.draw_line(t*(Vector2(-1.65,-0.75)*s),t*(Vector2(2.1,-0.5)*s),DARK,s*1.2,true)
			canvas.draw_circle(t*(Vector2(1.0,-0.6)*s),maxf(0.8,s*0.44),COOL)

func brake_shoe(canvas,part: Dictionary,line: Dictionary) -> void:
	var pose: Transform2D = part.transform
	var scale: float = canvas.size.x / canvas._view_size.x
	var span: float = part.size.x * 0.4
	var a: Vector2 = canvas._point(pose*Vector2(-span,0.5))
	var b: Vector2 = canvas._point(pose*Vector2(span,0.5))
	var slip: float = absf(line.slip)
	canvas.draw_line(a,b,DARK,maxf(2.5,scale*1.65),true)
	canvas.draw_line(a,b,CORAL if slip>4.0 else PALE,maxf(1.4,scale*0.85),true)
	if scale>1.8:
		for n: float in [0.15,0.5,0.85]:
			var tooth := a.lerp(b,n)
			canvas.draw_line(tooth-pose.y*scale,tooth+pose.y*scale*0.65,DARK,maxf(1.0,scale*0.48),true)

func _plume(canvas,root: Vector2,dir: Vector2,scale: float,paint: Color) -> void:
	var size := maxf(1.1,scale)
	var side := dir.orthogonal()*size*1.75
	var nozzle := root+dir*size*2.2
	var tip := nozzle+dir*size*10.0
	canvas.draw_colored_polygon(PackedVector2Array([nozzle-side,tip,nozzle+side]),paint)
	canvas.draw_line(nozzle,nozzle.lerp(tip,0.74),PALE,maxf(1.3,size*0.86),true)

func _tripod(canvas,pose: Transform2D,state: Dictionary,scale: float) -> void:
	var s := maxf(1.25,scale)
	var t := Transform2D(pose.get_rotation(),canvas._point(pose.origin))
	var direction: Vector2 = state.get("thrust_dir",Vector2.ZERO)
	if state.thrust > 0.0 and not direction.is_zero_approx():
		_plume(canvas,t.origin,-direction.normalized(),s,CORAL if state.phase=="twist" else COOL)
	if canvas.painted:
		var hull := maxf(1.9,scale)
		_plate(canvas,t,hull,[Vector2(-5,0),Vector2(-3,-4),Vector2(3,-4),Vector2(5,0),Vector2(3,4),Vector2(-3,4)],PALE)
		_plate(canvas,t,hull,[Vector2(-3.7,-0.3),Vector2(-2.3,-2.65),Vector2(2.3,-2.65),Vector2(3.7,-0.3),
			Vector2(1.95,2.45),Vector2(-1.95,2.45)],Color("293657"))
		canvas.draw_line(t*(Vector2(-1.5,-0.8)*hull),t*(Vector2(2,-0.8)*hull),CORAL if state.phase in ["twist","scrabble"] else COOL,hull*1.14,true)
		canvas.draw_circle(t*(Vector2(0.0,1.2)*hull),maxf(1.0,hull*0.7),HOT if state.phase=="coil" else PALE)
	var toes: PackedVector2Array = state.get("toes",PackedVector2Array())
	for i in toes.size():
		var foot := 2+i*2
		var toe: Vector2 = canvas._point(toes[i])
		if foot == state.claw: continue
		if state.get("snag",-1)==foot:
			_ring(canvas,toe,1.62*s,CORAL)
		elif state.get("seeking",-1)==foot:
			_ring(canvas,toe,1.8*s,ASSIST,0.05,PI-0.05)
		elif int(state.get("planted",0)) & (1<<foot):
			canvas.draw_line(toe-Vector2.RIGHT*s,toe+Vector2.RIGHT*s,DARK,maxf(2.6,s*1.15),true)
			canvas.draw_line(toe-Vector2.RIGHT*s,toe+Vector2.RIGHT*s,PALE,maxf(1.3,s*0.64),true)
	if state.hold != null:
		var at: Vector2 = canvas._point(state.hold)
		var point: Vector2 = canvas._point(state.get("grip_point",state.hold))
		if at.distance_squared_to(point)>0.04:
			canvas.draw_line(point,at,DARK,4,true)
			canvas.draw_line(point,at,HOT,2,true)
		_ring(canvas,at,1.9*s,HOT)
		canvas.draw_circle(at,0.68*s,PALE)

# Edge-triggered sounds. A held claw, paused frame, or line near the
# tension threshold must not chatter or repeatedly restart a long sound.
func _feedback(canvas,id: int,previous: Dictionary,line: Dictionary,tripod: Dictionary,kit: Dictionary,visible: bool) -> void:
	var phase: String = tripod.get("phase","")
	var claw: int = tripod.get("claw",-1)
	var flash: Dictionary = kit.get("flash",{})
	var ticks: int = flash.get("ticks",0)
	var low: bool = line.get("gear",1.0)>1.0
	if visible and DisplayServer.get_name() != "headless":
		if line.event_time>0.0 and previous.get("serial",-1)!=line.serial:
			_sound(canvas,line.event)
		elif claw>=0 and previous.get("claw",-1)!=claw:
			_sound(canvas,"claw")
		elif phase in ["burst","twist"] and phase!=previous.get("phase",""):
			_sound(canvas,"jet")
		elif low and not previous.get("low",false):
			_sound(canvas,"low")
		elif ticks>int(previous.get("ticks",0)) and flash.get("ok",false):
			_sound(canvas,"impact")
	_last[id] = {"serial":line.serial,"phase":phase,"claw":claw,"ticks":ticks,"low":low}

func _guide(canvas,preview: Dictionary,scale: float) -> void:
	if preview.is_empty(): return
	if preview.has("rects"):
		var tint := COOL if preview.reason.is_empty() else CORAL
		for rect: Rect2i in preview.rects:
			var footprint := Rect2(canvas._point(Vector2(rect.position)),Vector2(rect.size)*scale)
			canvas.draw_rect(footprint,Color(tint,0.19))
			canvas.draw_rect(footprint,DARK,false,3.0)
			canvas.draw_rect(footprint,tint,false,1.3)
	else:
		var colour := Color(Tools.INK[preview.kind],0.76)
		for path: PackedVector2Array in preview.paths:
			for i in range(1,path.size()):
				var point: Vector2 = canvas._point(path[i])
				canvas.draw_circle(point,2.0,DARK)
				canvas.draw_circle(point,1.2,colour)
			if path.size() < 12: _ring(canvas,canvas._point(path[-1]),maxf(3.0,1.2*scale),colour)


func _sound(canvas,kind: String) -> void:
	var now := Time.get_ticks_msec()
	if now < int(_audible.get(kind,0)): return
	_audible[kind] = now + (190 if kind in ["taut","wrap","unwrap","claw","low"] else 68)
	if not is_instance_valid(_player):
		_player = AudioStreamPlayer.new()
		_player.volume_db = -16
		canvas.add_child.call_deferred(_player)
	if not _clips.has(kind):
		var hz: float = {"cast":840,"taut":510,"broken":115,"miss":175,"limit":290,"low":136,
			"wrap":1100,"unwrap":620,"claw":430,"release":660,"jet":95,"impact":86,"empty":185}.get(kind,740)
		var wave := AudioStreamWAV.new()
		wave.mix_rate = 22050
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		var samples := PackedByteArray()
		var air := kind in ["jet","broken","impact","release"]
		samples.resize(6400 if air else 4096)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1086
		var noise := 0.0
		for i in samples.size()/2:
			var t := i / 22050.0
			noise = lerpf(noise,rng.randf_range(-1.0,1.0),0.33)
			var envelope := exp((-32.0 if air else -58.0)*t)
			var metal := sin(TAU*hz*t*(1.0-t*2.4))
			var signal_value := 0.52*metal + noise*(1.0 if air else 0.23)
			samples.encode_s16(i*2,roundi(19400.0*envelope*signal_value))
		wave.data = samples
		_clips[kind] = wave
	_player.stream = _clips[kind]
	_player.play.call_deferred()
