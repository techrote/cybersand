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
	expanded = true
	_arrival = true
	_step = -1
	_health = 0
	_flash = 0
	visible = not game.config.is_empty()


func _process(_dt: float) -> void:
	if game.config.is_empty(): return
	visible = game.visible and (game.config.hud or not game.strip.failed.is_empty())
	if not visible: return
	var rect: Rect2 = wb.host.view_content_rect()
	if position!=rect.position: position = rect.position
	if size!=rect.size: size = rect.size
	if _arrival and not wb.host.paused:
		_arrival = false
		expanded = false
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
			["Cold Berths","cache","8 unload"+(" or salvage "+game.Rules.Stock.MATERIALS[cfg.material] if cfg.collect else "")],
			["Cinder Mill","mill",game.strip.Handling.caption(deck.handling,"interact")+" switch"+(" or 7 supply hopper #%d" % cfg.store if cfg.supply and cfg.store>0 else "")],
			["Ballast","basin","Pump, siphon or breach"+("   ·   %d/16 wet" % game.wet if game.wet>=0 else "")],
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
	_text(31,y+41,"Down + Jump  drop    ·    Pilot  scout    ·    Runner  return",STEEL,14)
	if cfg.mission and size.x>930: _radar(cfg)


func _radar(cfg: Dictionary) -> void:
	# This diagram shows bearings, never an invented path or visibility map.
	var frame := Rect2(size.x-330,14,316,195)
	draw_rect(frame,INK)
	draw_rect(Rect2(frame.position,Vector2(frame.size.x,3)),AMBER)
	_text(int(frame.position.x)+15,43,"DISTRICT    /    BEARINGS",AMBER,14)
	var bounds := Rect2(game.Rules.area(cfg.exit).get_center(),Vector2.ZERO)
	for key: String in POINTS: bounds = bounds.expand(game.Rules.area(cfg[key]).get_center())
	var fig := frame.grow_individual(-47,-52,-46,-33)
	var scale_map := fig.size/bounds.size.max(Vector2.ONE)
	for i: int in 6:
		if i>3 and cfg.bypass==0: continue
		var p: Vector2 = fig.position+(game.Rules.area(cfg[POINTS[i]]).get_center()-bounds.position)*scale_map
		var ink := MINT if i>=3 or game.jobs[i]!="" else AMBER
		draw_circle(p,4,ink)
		_text(int(p.x)-22,int(p.y)+(16 if i!=4 else -8),["Berths","Mill","Ballast","Transit","West","East"][i],ink,12)
	var at: Variant = wb.goal.accepted_root(wb.pilot_id())
	if not at is Vector2:
		var a: Dictionary = wb.actor(wb.applied,wb.pilot_id())
		if a.is_empty(): return
		at = Vector2(a.spawn[0],a.spawn[1])
	var dot: Vector2 = fig.position+(at-bounds.position)*scale_map
	draw_arc(dot.clamp(fig.position,fig.end),7,0,TAU,12,WHITE,2)


func _draw() -> void:
	if game.config.is_empty() or size.x<470 or size.y<194: return
	if Time.get_ticks_msec()<_flash: draw_rect(Rect2(Vector2.ZERO,size),Color("ff8558a0"),false,5)
	if not game.strip.failed.is_empty():
		_card(364,85,AMBER)
		_text(31,46,game.strip.failed,AMBER,18)
		_text(31,78,"Again restores the entire authored start.")
		return
	if expanded:
		_brief()
		return
	if not game.config.mission or wb.host.paused: return
	var cfg: Dictionary = game.config
	var map: Transform2D = wb.host._world_view_screen_transform().affine_inverse()*wb.host.presentation_camera_screen_transform()
	map.origin -= position
	var ids := POINTS
	var here := map.affine_inverse()*(size*0.5)
	var actor: Variant = wb.goal.accepted_root(wb.pilot_id())
	if actor is Vector2: here = actor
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
	if wb.pilot_id()==game.strip._config.actor and not near.is_empty():
		if near.get("kind")=="hopper":
			context = "7 supply    8 take    ·    %d/%d" % [near.stored,near.capacity]
		elif near.get("machine",false):
			context = game.strip.Handling.caption(game.strip._config.handling,"interact")+" operate   ·   "+str(near.state).replace("_"," ")
	_card(242,38 if context=="" else 60)
	_text(26,42,label,MINT)
	if context!="": _text(26,63,context,WHITE,14)
