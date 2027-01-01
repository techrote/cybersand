extends Control

# Presentation only. The owner publishes a new, copied snapshot on accepted
# readback. Never look inside the live World to draw a status or confirm work.
const Machines = preload("res://scripts/industry_machines.gd")
const Heads = preload("res://scripts/industry_heads.gd")
const Lab = preload("res://scripts/industry_lab.gd")
const Handling = preload("res://scripts/deckwalker_handling.gd")
const ACTIONS := {"machine_place":"Place   J","machine_recover":"Pack   K","machine_use":"Toggle",
	"machine_repair":"Repair   H","machine_load":"Load   7","machine_unload":"Unload   8","refill":"Refill   R","deposit":"Return Water   0"}
var wb: Control
var menu := MenuButton.new()
var supply := Label.new()
var _select := PopupMenu.new()
var _sound := AudioStreamPlayer.new()
var _snapshot := {}
var _receipt := ""
var _issued := 0
var _flash := 0.0
var _point := Vector2.ZERO
var _color := Color.WHITE
var _machine := "stone_grinder"
var _last_hit := -1


func mount(bench: Control, strip: Control) -> void:
	wb = bench
	mouse_filter = MOUSE_FILTER_IGNORE
	name = "IndustryPorts"
	wb.host.world_view.add_child(self)
	clip_contents = true
	_fit()
	strip.add_child(supply)
	supply.modulate = Color("f6cb88")
	strip.add_child(menu)
	menu.flat = false
	menu.focus_mode = Control.FOCUS_NONE
	menu.tooltip_text = "Build or recover a machine. Aim to choose a nearby unit. A packed unit of that kind is placed before a new build."
	var popup := menu.get_popup()
	_select.name = "Construction"
	popup.add_child(_select)
	popup.add_submenu_item("Choose build",_select.name,100)
	for i: int in Machines.KINDS.size():
		_select.add_radio_check_item(Machines.name_for(Machines.KINDS[i]),i)
	_select.id_pressed.connect(_choose)
	for key: String in ACTIONS: popup.add_item(ACTIONS[key],ACTIONS.keys().find(key))
	popup.id_pressed.connect(_command)
	popup.about_to_popup.connect(_menu_opening)
	_sound.stream = _click()
	_sound.max_polyphony = 3
	add_child(_sound)
	reset(false)


static func _click() -> AudioStreamWAV:
	# A short damped mechanical transient. No samples, queue or ambient loop.
	var clip := AudioStreamWAV.new()
	clip.mix_rate = 22050
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var bytes := PackedByteArray()
	bytes.resize(3072)
	var noise := RandomNumberGenerator.new()
	noise.seed = 8402
	for i: int in 1536:
		var envelope := exp(-i/265.0)
		var sample := noise.randf_range(-0.45,0.45)+sin(i*(0.21+i*0.00027))*0.48
		bytes.encode_s16(i*2,int(15600.0*envelope*sample))
	clip.data = bytes
	return clip


func picking() -> bool:
	return menu.get_popup().visible or _select.visible


func _interact() -> String:
	return Handling.caption(wb.applied.deckwalker.handling,"interact")


func _menu_opening() -> void:
	var popup := menu.get_popup()
	var id := ACTIONS.keys().find("machine_use")
	popup.set_item_text(popup.get_item_index(id),"Toggle   "+_interact())
	for i: int in range(1,popup.item_count): popup.set_item_disabled(i,wb.host.paused)
	if not wb.host._actor_input_rearm: wb.host.cancel_playable_course_input()


func _choose(index: int) -> void:
	if index<0 or index>=Machines.KINDS.size(): return
	_machine = Machines.KINDS[index]
	wb.host.industry_kind = _machine
	for i: int in _select.item_count: _select.set_item_checked(i,index==i)
	menu.text = CyberWebCapabilities.menu_label(Machines.name_for(_machine))


func _command(index: int) -> void:
	if index<0 or index>=ACTIONS.size(): return
	if not wb.host.industry_pulse(ACTIONS.keys()[index]):
		wb.deckwalker._tell("Release held controls, then select again" if wb.host._actor_input_rearm else "Resume with the runner to operate")


func _close_picker() -> void:
	if _select.visible: _select.hide()
	if menu.get_popup().visible: menu.get_popup().hide()


func reset(active: bool) -> void:
	_close_picker()
	visible = active
	menu.visible = active
	supply.visible = active
	_snapshot = {}
	_receipt = ""
	_flash = 0
	_last_hit = -1
	if active: _choose(0)
	else: wb.host.industry_kind = ""


static func supply_label(stock: Dictionary, head: Dictionary) -> String:
	var mode := str(stock.get("mode","Syncing")).capitalize()
	if head.is_empty() or stock.is_empty(): return mode
	var id := Heads.ammo(head)
	# An intake still needs space when spending is waived.
	if head.has("collect"):
		if not head.collect: return "Sink"
		id = head.filter
		if id==0: return "Collect"
	elif stock.mode!="finite" or id==0: return mode
	elif not stock.materials: return Heads.Stock.MATERIALS[id]+" unlimited"
	var n: int = stock.amounts.get(id,0)
	var value := String.num(float(n)/maxi(1,stock.water_unit),3) if id==Heads.Stock.WATER else str(n)
	return "%s %s" % [Heads.Stock.MATERIALS[id],value]


func update_hud(gear: Dictionary, runner: bool) -> void:
	menu.visible = visible and runner
	supply.visible = visible and runner
	if not supply.visible:
		_close_picker()
		return
	var stock: Dictionary = gear.get("stock",{})
	var head: Dictionary = gear.get("industry",{})
	supply.text = supply_label(stock,head)
	supply.tooltip_text = Lab.bins(stock)+"\nAim to select · J place · K pack · "+_interact()+" switch · H repair · 7 / 8 transfer"
	var near: Dictionary = gear.get("interaction",{})
	if near.get("machine",false):
		supply.tooltip_text += "\n%s #%d · %s · %d cycles · %d/%d stored" % [
			Machines.name_for(near.kind),near.id,near.state,near.cycles,near.stored,near.capacity]


func step(session: Node, consecutive: bool, is_runner: bool) -> int:
	if not visible or session.industry_actor<0: return 0
	var slot: int = session.industry_actor
	var mount_owner = session._equipment[slot]
	_snapshot = mount_owner._machines
	var receipt: Dictionary = mount_owner.last_receipt
	var token: String = receipt.get("request_id","")
	if token!=_receipt and is_runner and consecutive and receipt.get("accepted",false) \
			and receipt.get("body_id")==mount_owner.body_id and receipt.get("equipment_epoch")==mount_owner.equipment_epoch:
		var head: Dictionary = mount_owner._head()
		var pose: Dictionary = session._rigs[slot].equipment_mount_state()
		if not head.is_empty() and not pose.is_empty():
			_point = pose.muzzle
			_color = head.color
			_flash = head.flash
			_issued = Time.get_ticks_msec()
			if head.volume>0.0 and DisplayServer.get_name()!="headless":
				_sound.volume_db = linear_to_db(head.volume)
				_sound.pitch_scale = head.pitch
				_sound.play()
	_receipt = token
	queue_redraw()
	var damage := 0
	if session.industry_tick>_last_hit:
		_last_hit = session.industry_tick
		if is_runner and consecutive:
			for hit: Dictionary in session.industry_hits:
				if hit.owner==hit.target or hit.get("target_body_id",0)<=0: continue
				if hit.target==slot: damage += ceili(float(hit.get("damage",10))/10)
				elif hit.owner==slot: wb.deckwalker._tell("Contact · "+Heads.Catalog.name_for(hit.usable_index))
	return damage


func _fit() -> void:
	var viewport: Rect2 = wb.host.view_content_rect()
	if position!=viewport.position: position = viewport.position
	if size!=viewport.size: size = viewport.size


func _process(_dt: float) -> void:
	if not visible: return
	_fit()
	if _flash>0 or wb.host.paused:
		if Time.get_ticks_msec()-_issued>105: _flash=0
		queue_redraw()


func _draw() -> void:
	if _snapshot.is_empty() or not is_instance_valid(wb): return
	var map: Transform2D = wb.host._world_view_screen_transform().affine_inverse()*wb.host.presentation_camera_screen_transform()
	map.origin -= position
	Machines.draw(self,_snapshot,map)
	# Distinguish the three common frames at gameplay zoom. The fill
	# gauge, contact and paired rolls track the real accepted values.
	for u: Dictionary in _snapshot.units:
		if u.packed_by>=0 or not u.built or u.damage>0: continue
		var box: Rect2 = map*Rect2(u.box)
		if box.size.x<10: continue
		var center := box.get_center()
		var d := map.x.length()
		var ink := Color("6effcb") if u.signal else Color("ffb354") if u.active else Color("92aec4")
		draw_rect(box.grow(-0.4*d),Color("172334"))
		match u.kind:
			"hopper":
				var fill := box.grow(-d*0.6)
				var h: float = fill.size.y*float(u.stored)/u.capacity
				draw_rect(fill,ink,false,1)
				draw_rect(Rect2(fill.position.x,fill.end.y-h,fill.size.x,h),ink)
			"switch","sensor":
				draw_line(center+Vector2(0,d*0.6),center+Vector2(d if u.signal else -d,-d),ink,2)
				draw_circle(center+Vector2(0,d*0.6),d*0.52,ink)
			_:
				for x: float in [-0.84,0.84]:
					draw_circle(center+Vector2(x*d,0),d*0.56,ink,false,maxf(1,d*0.32))
	if _flash>0:
		var elapsed := clampf((Time.get_ticks_msec()-_issued)/105.0,0,1)
		draw_arc(map*_point,(1+elapsed*3)*map.x.length(),0,TAU,14,Color(_color,minf(1,(1-elapsed)*_flash)),2)
