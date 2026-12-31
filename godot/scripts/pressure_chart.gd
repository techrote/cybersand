extends Control

# View-only briefing. Coordinates, job marks and text never enter map art.
const MINT := Color("7cf0cd")
const AMBER := Color("f7c477")
const WHITE := Color("e2edf4")
const STEEL := Color("97b2c8")
const INK := Color("091522ef")
var game: Control
var wb: Control
var expanded := true
var _arrival := true
var _step := -1
var _health := 0
var _flash := 0
var _first_play := 0
var overview_only := false
const SKY := Color("85c7ff")
const RED := Color("ff9179")
const POINTS := ["cache","mill","basin","exit","west","east"]
const CAPTIONS := ["Cold Berths","Cinder Mill","Ballast","Transit","West relay","East relay"]


func mount(owner_game: Control) -> void:
	game = owner_game
	wb = game.wb
	name = "TransitLog"
	z_index = 82
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	wb.host.world_view.add_child(self)
	clip_contents = true
	hide()


func reset() -> void:
	expanded = game.config.get("hud",false)
	overview_only = false
	_first_play = 0
	_arrival = true
	_step = -1
	_health = 0
	_flash = 0
	visible = not game.config.is_empty()


func _process(_dt: float) -> void:
	if game.config.is_empty(): return
	visible = game.visible and (game.config.hud or expanded or not game.strip.failed.is_empty())
	if not visible:
		if not wb.host.paused: _arrival = false
		return
	var rect: Rect2 = wb.host.view_content_rect()
	if position!=rect.position: position = rect.position
	if size!=rect.size: size = rect.size
	if _arrival and not wb.host.paused and not overview_only:
		_arrival = false
		expanded = false
		overview_only = false
		_first_play = Time.get_ticks_msec()+4600
	if game.strip.health<_health: _flash = Time.get_ticks_msec()+240
	_health = game.strip.health
	if _step!=game.strip._step or wb.host.paused or Time.get_ticks_msec()<_flash+60:
		_step = game.strip._step
		queue_redraw()


func _text(x: int, y: int, what: String, ink := WHITE, px := 15, width := 425) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x,y),what,HORIZONTAL_ALIGNMENT_LEFT,width,px,ink)


func _card(w: int, h: int, accent := MINT) -> void:
	draw_rect(Rect2(14,14,w,h),INK)
	draw_rect(Rect2(14,14,w,3),accent)


func _brief() -> void:
	var cfg: Dictionary = game.config
	var deck: Dictionary = game.strip._config
	if deck.is_empty(): return
	_card(450,343 if cfg.mission else 176)
	_text(31,44,"PRESSURE    /    "+("TRANSIT SECURED" if game.won else ("SLEEPER TRANSIT" if cfg.mission else "FREE ROAM")),MINT,17)
	if game.won:
		_text(31,70,game.outcome,AMBER)
		_text(31,91,"The lock is open. Stay on to explore or use Again.",WHITE,14)
	elif cfg.mission:
		_text(31,70,"The sleepers lost their transit feed. Reopen the lock.")
		_text(31,91,"Restore %d systems in any order, then enter the hub." % cfg.required,STEEL,14)
	else:
		_text(31,70,"Fly the pads, move loads and experiment with the line.")
	var y := 118
	if cfg.mission:
		var rows := [
			["Cold Berths","cache","8 take"+(" or salvage "+game.Rules.Stock.MATERIALS[cfg.material] if cfg.collect else "")],
			["Cinder Mill","mill",game.strip.Handling.caption(deck.handling,"interact")+" line switch"+(" or 7 supply #%d" % cfg.store if cfg.supply and cfg.store>0 else "")],
			["Ballast","basin","Rim pump, siphon or breach"+("   ·   %d/16 wet" % game.wet if game.wet>=0 else "")],
			["Transit","exit","Bring the runner to the east hub"]]
		for i: int in 4:
			var row: Array = rows[i]
			var done: String = game.jobs[i] if i<3 else ("Secured" if game.won else "")
			var cell := Vector2i(game.Rules.area(cfg[row[1]]).get_center())
			_text(31,y,row[0],MINT if done!="" else AMBER,14)
			_text(31,y+15,"%d, %d" % [cell.x,cell.y],STEEL,12)
			_text(141,y+5,done if done!="" else row[2],WHITE,14,310)
			y += 34
		if cfg.bypass>0:
			_text(31,y+5,"Both upper relays bypass "+game.NAMES[cfg.bypass-1]+"   ·   %d/2" % game.relays.count(true),MINT,14)
		y += 33
	else: y = 99
	var h: Dictionary = deck.handling
	var keys := h.bindings as Dictionary
	var walk := OS.get_keycode_string(keys.left)+"/"+OS.get_keycode_string(keys.right)
	var climb := OS.get_keycode_string(keys.up)+"/"+OS.get_keycode_string(keys.down)
	_text(31,y,"P  play / pause    ·    %s  run    ·    %s  climb    ·    %s  jump" % [walk,climb,OS.get_keycode_string(keys.jump)],WHITE,14)
	var use := OS.get_keycode_string(keys.trigger)
	if cfg.mission: use = "Click or "+use
	_text(31,y+20,"%s  use    ·    %s  cycle    ·    %s  grip    ·    %s  operate" % [use,OS.get_keycode_string(keys.cycle),
		OS.get_keycode_string(deck.industry.grip.key),OS.get_keycode_string(keys.interact)],WHITE,14)
	_text(31,y+41,"Down + Jump  drop    ·    Pilot  steer    ·    View  watch",STEEL,14)


func _point(id: int) -> Vector2:
	if id<=0: return Vector2.INF
	var pos: Variant = wb.goal.accepted_root(id)
	if pos is Vector2: return pos
	# Opening at rest has no completed physical pose yet. Never substitute
	# the spawn for a missing body once simulation has started.
	var session: Node = wb.host.physical_actor_session
	if session==null: return Vector2.INF
	var frame: Dictionary = wb.host.workbench_presentation_frame
	if wb._submitted_pick_frame_valid(frame):
		var slot: int = session.slot_for_instance(id)
		if slot<0: return Vector2.INF
		var pose: Variant = frame.poses.get(session.bridge.actor_body_index(slot))
		if pose is Transform2D: return pose.origin
	if session.tick!=0: return Vector2.INF
	var a: Dictionary = wb.actor(wb.applied,id)
	return Vector2(a.spawn[0],a.spawn[1]) if not a.is_empty() else Vector2.INF


func overview() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var f: Control = game.fleet
	var watch: int = game.watch_id()
	for u: Dictionary in f._units.values():
		var guided: bool = u.mode in f.AUTO
		var target: Vector2 = u.target if guided else Vector2.INF
		var refusal: bool = not game.order_notice.is_empty() and game.order_notice.id==u.id \
			and game.order_notice.refused and Time.get_ticks_msec()<game.order_notice.until
		var reason: String = u.reason if guided else ""
		var ink := STEEL
		if guided: ink = MINT
		if watch==u.id: ink = SKY
		if u.mode=="direct": ink = WHITE
		if u.blocked or u.health<45.0: ink = AMBER
		if u.health<=0.0 or refusal: ink = RED
		var detail := reason
		if refusal and reason.is_empty(): detail = "Order refused"
		elif reason.is_empty() and target.is_finite():
			detail = "%d, %d" % [roundi(target.x),roundi(target.y)]
		elif guided and u.steering=="bypass": detail = "Around · "+reason
		elif reason.is_empty() and u.mode=="coast": detail = "No guidance"
		rows.append({"id":u.id,"model":str(u.model).trim_prefix("pxf_").capitalize(),
			"position":Vector2.INF if u.mode=="lost" else _point(u.id),"target":target,"mode":u.mode,"detail":detail,
			"stock":"∞" if u.free else str(u.stock),"health":roundi(u.health),
			"refused":refusal,"ink":ink,"watched":watch==u.id})
	return rows


func _radar(cfg: Dictionary) -> void:
	var rows := overview()
	var width := minf(880,size.x-28) if overview_only else minf(512,size.x-492)
	var plot := width*0.43+108 if overview_only else 263.0
	var height := minf(size.y-54,plot+rows.size()*19)
	var left := (size.x-width)*0.5 if overview_only else size.x-width-14
	var frame := Rect2(left,14,width,height)
	var x := int(frame.position.x)+13
	var info := 33+rows.size()*19
	draw_rect(frame,INK)
	draw_rect(Rect2(frame.position,Vector2(width,3)),SKY)
	var pilot: int = wb.pilot_id()
	var watch: int = game.watch_id()
	var header := "Pilot #%d" % pilot if pilot>0 else "Observer"
	if watch>0: header += "   /   View #%d" % watch
	_text(x,40,header,WHITE,14,190)
	var key_text := "View watches  ·  Pilot steers"
	if width>=700: key_text = "Square  runner    Triangle  craft    +  order    Rings  pilot / view    ·    Authored lifts"
	_text(x+202,40,key_text,SKY,13,int(width)-217)
	var runner: int = game.strip._config.actor
	var runner_pos := _point(runner)
	var here := _point(pilot)
	var bounds := Rect2(Vector2.ZERO,Vector2.ZERO)
	var all: Array[Vector2] = []
	if runner_pos.is_finite(): all.append(runner_pos)
	if here.is_finite(): all.append(here)
	if cfg.mission:
		for key: String in POINTS: all.append(game.Rules.area(cfg[key]).get_center())
	for row: Dictionary in rows:
		if row.position.is_finite(): all.append(row.position)
		if row.target.is_finite(): all.append(row.target)
	if not all.is_empty():
		bounds.position = all[0]
		for p: Vector2 in all: bounds = bounds.expand(p)
	var fig := frame.grow_individual(-42,-60,-42,-info-28)
	if fig.size.y>=45:
		var scale_map := fig.size/bounds.size.max(Vector2(24,24))
		var origin := fig.get_center()-bounds.get_center()*scale_map
		if overview_only and width>=700:
			# Authored references only. A severed lip is not live support.
			for leaf: Dictionary in wb.applied.get("structures",{}).get("foreground",[]):
				if leaf.get("traversal","") not in ["ladder","drop"]: continue
				var box: Array = leaf.box
				var mark := Rect2(origin+Vector2(box[0],box[1])*scale_map,
					(Vector2(box[2],box[3])*scale_map).max(Vector2(2,2))).intersection(fig)
				if mark.has_area(): draw_rect(mark,Color(STEEL,0.19 if leaf.traversal=="ladder" else 0.36))
		if cfg.mission:
			for i: int in POINTS.size():
				if i>3 and cfg.bypass==0: continue
				var at: Vector2 = origin+game.Rules.area(cfg[POINTS[i]]).get_center()*scale_map
				var done: bool = game.jobs[i]!="" if i<3 else game.won if i==3 else game.relays[i-4]
				var ink := MINT if done else AMBER
				draw_circle(at,3,ink)
				if game._track.selected==i+1: draw_arc(at,7,0,TAU,16,WHITE,1.5)
				var label: String = ["Berths","Mill","Ballast","Transit","West","East"][i]
				_text(int(at.x)-21,int(at.y)+(16 if i<4 else -7),label,ink,14 if overview_only else 12)
		for row: Dictionary in rows:
			if not row.position.is_finite(): continue
			var at: Vector2 = origin+row.position*scale_map
			if row.target.is_finite():
				var goal: Vector2 = origin+row.target*scale_map
				draw_line(at,goal,Color(row.ink,0.8),1.0)
				draw_line(goal-Vector2(3,0),goal+Vector2(3,0),row.ink,1.5)
				draw_line(goal-Vector2(0,3),goal+Vector2(0,3),row.ink,1.5)
			draw_colored_polygon(PackedVector2Array([at+Vector2(0,-5),at+Vector2(-4,3),at+Vector2(4,3)]),row.ink)
			_text(int(at.x)+12,int(at.y)+4,str(row.id),row.ink,14 if overview_only else 12,36)
			if row.watched: draw_arc(at,10,0,TAU,16,SKY,1.5)
		if runner_pos.is_finite():
			var dot := origin+runner_pos*scale_map
			draw_rect(Rect2(dot-Vector2.ONE*3,Vector2.ONE*6),WHITE)
			if watch==runner: draw_arc(dot,10,0,TAU,16,SKY,1.5)
		if here.is_finite(): draw_arc(origin+here*scale_map,7,0,TAU,16,WHITE,1.5)
	var y := maxi(59,int(frame.end.y)-info+11)
	var wide := width>=700
	if wide and not rows.is_empty():
		draw_line(Vector2(x,y-16),Vector2(frame.end.x-12,y-16),Color(STEEL,0.25))
		_text(x+439,y,"POSITION",STEEL,12)
		_text(x+563,y,"DESTINATION",STEEL,12)
	if rows.is_empty():
		_text(x,y,"Square marks runner    ·    White ring marks pilot",STEEL,13)
		return
	_text(x,y,"PAD   /   HULLS",STEEL,12)
	_text(x+117,y,"HP",STEEL,12)
	_text(x+163,y,"ORDER",STEEL,12)
	_text(x+241,y,"STATE" if wide else "TARGET  /  STATE",STEEL,12)
	for row: Dictionary in rows:
		y += 19
		if y>frame.end.y-5: break
		if row.watched: draw_rect(Rect2(x-6,y-14,width-15,18),Color("31547a80"))
		_text(x,y,"#%d %s ×%s" % [row.id,row.model,row.stock],row.ink,13,115)
		_text(x+117,y,"%d%%" % row.health,row.ink,13,44)
		_text(x+163,y,row.mode.capitalize(),row.ink,13,76)
		if wide:
			var destination := ""
			if row.target.is_finite():
				destination = "%d, %d" % [roundi(row.target.x),roundi(row.target.y)]
				_text(x+563,y,destination,row.ink,13,132)
			if row.position.is_finite():
				_text(x+439,y,"%d, %d" % [roundi(row.position.x),roundi(row.position.y)],row.ink,13,120)
			if row.detail!=destination: _text(x+241,y,row.detail,row.ink,13,190)
		else: _text(x+241,y,row.detail,row.ink,13,int(width)-256)


func _notice() -> void:
	var now := Time.get_ticks_msec()
	var text := ""
	var ink := SKY
	if not game.order_notice.is_empty() and now<game.order_notice.until:
		var n: Dictionary = game.order_notice
		if n.refused or n.text!=wb.message:
			var prefix := "#%d   " % n.id if n.id>0 and not str(n.text).contains("#%d" % n.id) else ""
			text = prefix+str(n.text)
			if n.refused: ink = RED
	if text.is_empty() and not expanded and not wb.host.paused:
		var watch: int = game.watch_id()
		var pilot: int = wb.pilot_id()
		if watch>0 and watch!=pilot:
			text = "Watching #%d   ·   %s   ·   View → Follow pilot to return" % [watch,"Piloting #%d" % pilot if pilot>0 else "Observer"]
		elif now<_first_play and not game.fleet._units.is_empty():
			text = "Log  overview    ·    View  scout a pad    ·    Pilot  take control"
	if text.is_empty(): return
	var width := minf(size.x-28,ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+28)
	var left := (size.x-width)*0.5
	draw_rect(Rect2(left,size.y-42,width,30),INK)
	draw_rect(Rect2(left,size.y-42,3,30),ink)
	_text(roundi(left)+13,int(size.y)-22,text,ink,14,int(width)-22)


func bearing_origin(fallback: Vector2) -> Vector2:
	var watch: int = game.watch_id()
	var observed := _point(watch if watch>0 else wb.pilot_id())
	return observed if observed.is_finite() else fallback


func _draw() -> void:
	if game.config.is_empty() or size.x<470 or size.y<194: return
	if Time.get_ticks_msec()<_flash: draw_rect(Rect2(Vector2.ZERO,size),Color("ff8558a0"),false,5)
	if not game.strip.failed.is_empty():
		_card(364,85,AMBER)
		_text(31,46,game.strip.failed,AMBER,18)
		_text(31,78,"Again restores the entire authored start.")
		return
	if expanded:
		if not overview_only: _brief()
		if overview_only or size.x>=870: _radar(game.config)
		_notice()
		return
	_notice()
	if not game.config.mission or wb.host.paused: return
	var cfg: Dictionary = game.config
	var map: Transform2D = wb.host._world_view_screen_transform().affine_inverse()*wb.host.presentation_camera_screen_transform()
	map.origin -= position
	var ids := POINTS
	var here := bearing_origin(map.affine_inverse()*(size*0.5))
	var watch: int = game._track.selected-1
	var best := INF
	var label := ""
	for i: int in ids.size():
		if watch>=0:
			if i!=watch: continue
		else:
			if i<3 and (game.jobs[i]!="" or game.restored): continue
			if i==3 and not game.restored: continue
			if i>3 and (cfg.bypass==0 or game.relays[i-4] or game.restored): continue
		var p: Vector2 = game.Rules.area(cfg[ids[i]]).get_center()
		var ink := MINT if i>2 else AMBER
		var screen := map*p
		var centre := size*0.5
		var ray := screen-centre
		var ratio := ray.abs()/(centre-Vector2(16,16))
		var dot := centre+ray/maxf(1.0,maxf(ratio.x,ratio.y))
		if dot.distance_to(screen)>5:
			var d := dot.direction_to(screen)
			draw_colored_polygon(PackedVector2Array([dot+d*7,dot-d*5+d.orthogonal()*5,dot-d*5-d.orthogonal()*5]),ink)
		else:
			draw_arc(dot,9,0,TAU,12,Color("0a1522"),4)
			draw_arc(dot,9,0,TAU,12,ink,2)
		if here.distance_to(p)<best:
			best = here.distance_to(p)
			label = CAPTIONS[i]
	if game.won: label = "Transit secured   ·   free exploration"
	elif label!="": label += "    %d cells" % int(best)
	var context := ""
	var session: Node = wb.host.physical_actor_session
	if session==null or session.industry_actor<0: return
	var near: Dictionary = session._equipment[session.industry_actor]._interaction
	if game.watch_id() in [0,wb.pilot_id()] and wb.pilot_id()==game.strip._config.actor and not near.is_empty():
		if near.get("kind")=="hopper":
			context = "7 supply    8 take    ·    %d/%d" % [near.stored,near.capacity]
		elif near.get("machine",false):
			context = game.strip.Handling.caption(game.strip._config.handling,"interact")+" operate   ·   "+str(near.state).replace("_"," ")
	if context=="" and best<74 and not game.won:
		if label.begins_with("Cinder Mill"): context = "Processor here · find the line switch"
		if label.begins_with("Ballast"): context = "Rim pump, siphon or breach"
	_card(275,38 if context=="" else 60)
	_text(26,42,label,MINT,15,253)
	if context!="": _text(26,63,context,WHITE,14,253)
