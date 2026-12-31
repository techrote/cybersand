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
			["Cold Berths","cache","8 take from store"+(" or salvage "+game.Rules.Stock.MATERIALS[cfg.material] if cfg.collect else "")],
			["Cinder Mill","mill",game.strip.Handling.caption(deck.handling,"interact")+" switch"+(" or 7 supply hopper #%d" % cfg.store if cfg.supply and cfg.store>0 else "")],
			["Ballast","basin","Pump, siphon or breach   ·   %d / 16 wet" % maxi(0,game.wet)],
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
	_text(31,y,"P  play / pause    ·    WASD  move / climb    ·    %s  jump" % game.strip.Handling.caption(h,"jump"),WHITE,14)
	_text(31,y+20,"Click or %s  use    ·    %s  cycle    ·    G  grip    ·    I  operate" % [game.strip.Handling.caption(h,"trigger"),game.strip.Handling.caption(h,"cycle")],WHITE,14)
	_text(31,y+41,"Pilot a pad to scout. Runner returns control. Log folds this.",STEEL,14)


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
	var ids := ["cache","mill","basin","exit","west","east"]
	var here := map.affine_inverse()*(size*0.5)
	var best := INF
	var label := ""
	for i: int in ids.size():
		if i<3 and (game.jobs[i]!="" or game.restored): continue
		if i==3 and not game.restored: continue
		if i>3 and (cfg.bypass==0 or game.relays[i-4] or game.restored): continue
		var p: Vector2 = game.Rules.area(cfg[ids[i]]).get_center()
		var ink := MINT if i>2 else AMBER
		var screen := map*p
		var dot := screen.clamp(Vector2(16,16),size-Vector2(16,16))
		if dot.distance_to(screen)>5:
			var d := dot.direction_to(screen)
			draw_colored_polygon(PackedVector2Array([dot+d*7,dot-d*5+d.orthogonal()*5,dot-d*5-d.orthogonal()*5]),ink)
		else:
			draw_arc(dot,9,0,TAU,12,Color("0a1522"),4)
			draw_arc(dot,9,0,TAU,12,ink,2)
		if here.distance_to(p)<best:
			best = here.distance_to(p)
			label = game.NAMES[i] if i<3 else ["Transit hub","West relay","East relay"][i-3]
	if game.won: label = "Transit secured   ·   free exploration"
	elif label!="": label += "    %d cells" % int(best)
	_card(292,38)
	_text(26,42,label,MINT)
