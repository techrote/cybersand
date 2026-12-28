extends "res://tests/test_workbench_flagship_events.gd"

## One new edition per process. Capture and timing runs are separate so that
## synchronous PNG readback never counts against the frame being measured.
const CUT := {
	"tower-l":[[6,281,[508]],[18,598,[550,940,1330]],Rect2i(310,0,1280,720)],
	"tower-xl":[[6,405,[1588]],[18,606,[1630,2090,2550]],Rect2i(1450,0,1280,720)],
	"bunker-l":[[4,321,[994]],[8,666,[1456,1695,1934]],Rect2i(1050,340,1280,720)],
	"bunker-xl":[[4,369,[291]],[8,748,[1916,2186,2456]],Rect2i(1546,434,1280,720)]
}
const SPARK := {"caldera-l":Vector2i(1279,833),"caldera-xl":Vector2i(1679,1113)}
var trial := OS.get_environment("EDITION_TRIAL")
var profile := OS.get_environment("EDITION_TIMING")=="1"

func exercise() -> bool:
	# A selector-free run exercises the surveyed room, coated stroke and reopen.
	if not OS.has_environment("CYBERSAND_FLAGSHIP") and trial.is_empty() and not profile:
		site = "tower-l"
		trial = "edit"
	if not check(site in CUT or site in SPARK,"Choose a Caldera, Shelter or Tower L/XL edition"): return false
	if not check(RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan","Vulkan Forward+"): return false
	var editing := trial=="edit"
	if not check(Maps._install(ui,site,"","",false if editing else null),"Open "+site): return false
	if not await until(func() -> bool: return installed() and not ui.presenting and ui._name.text==site,"Install "+site): return false
	if not check(host.paused and ui.applied.gen_places.places.edition==site,"Paused with edition recipe"): return false
	if not check(bool(ui.breakable.wanted) == (site in CUT and not editing),"Intended mode"): return false
	if editing: return await edit_room()
	ui.navigator.set_compact(true)
	if not ui.workspace_layout.canvas_only: ui.workspace_layout.toggle_canvas()
	for i: int in 10: await process_frame
	if not profile: await capture("01-opening")
	if trial == "bypass": return await bypass()
	if site in SPARK: return await flow()
	var face := trial=="skin"
	var cut: Array = CUT[site][0 if face else 1]
	var view: Rect2i = CUT[site][2]
	if face and not profile:
		view = Rect2i(Vector2i(cut[2][0],cut[1])-Vector2i(260,160),Vector2i(640,360))
	ui.set_camera(0)
	ui._set_view(Vector2(view.position),view.size)
	if not await until(func() -> bool: return ui.breakable.controls_ready(),"Breakable live"): return false
	ctl = host.workbench_mechanics
	if not check(ctl._walls!=null and ctl._walls.owns_sections(),"Surveyed rear sections"): return false
	var tool: Array = ui.breakable.find_children("*","SpinBox",true,false)
	if not check(tool.size()==1,"Blast radius control"): return false
	tool[0].value = cut[0]
	if not check(ui.breakable.radius==cut[0],"Set blast radius"): return false
	if not ui.toggle_pause(): return false
	await spend(36)
	print("STANDING ",site," gave=",ctl.gave," loose=",loose()," fault=",ctl.fault," ",ui.message)
	if not check(ctl.fault.is_empty() and loose()==0 and ctl.gave==0,"No collapse before the cut"): return false
	if profile: await measure("standing",60)
	if not ui.toggle_pause(): return false
	if not profile: await capture("02-standing")
	ctl.settle_for_pause()
	var at := Time.get_ticks_usec()
	for x: int in cut[2]:
		if not check(ui.breakable.blast(Vector2i(x,cut[1])),"Blast at x %d" % x): return false
	evidence.append({"cut_usec":Time.get_ticks_usec()-at,"pattern":cut,"camera":host.camera_origin,"view":host.current_view_size})
	if not ui.toggle_pause(): return false
	if profile:
		await measure("release",60)
		await measure("impact",100)
		await measure("aftermath",270)
	else:
		for turns_: int in [6,12,18,36,92,153,165]:
			await spend(turns_)
			if not check(ctl.active() and ctl.fault.is_empty(),"No hold / "+str(ctl.fault)): return false
			report_frame()
			await capture("03-fall-%03d" % ctl.completed_intervals)
			if site=="tower-xl" and turns_==36 and not check_sheets(not face): return false
	if not check(ctl.fault.is_empty() and peak_body>0,"Physical release / "+str(ctl.fault)): return false
	if not profile:
		if not host.paused: ui.toggle_pause()
		ctl.settle_for_pause()
		await RenderingServer.frame_post_draw
		for id: String in ["scripted","effects"]:
			var surface: CyberDepthLayerSurface = ui.strata.presenter._surfaces[id]
			if not check(surface.displayed_cells().get_image().get_data() == surface.cell_image.get_data(),"Vulkan and accepted " + id + " cut match, all four channels"): return false
		return await reset()
	return true

var peak_body := 0
func report_frame() -> void:
	var weight := 0
	for shard: Dictionary in ctl.material._frame.get("shards",[]):
		if shard.get("has_body",false): weight+=int(shard.structural)
	peak_body=maxi(weight,peak_body)
	var obs := {"turn":ctl.completed_intervals,"loose":loose(),"gave":ctl.gave,"structural":weight}
	print("FALL ",obs)
	evidence.append(obs)

func tally() -> int:
	var sum := 0
	for id: String in ["scripted","effects"]:
		sum += int(ui.strata.presenter._surfaces[id].uploaded_bytes)
	return sum

func measure(label: String, turns_: int) -> void:
	var from: int = ctl.completed_intervals
	var begin := Time.get_ticks_usec()
	var last := begin
	var prior := tally()
	var calls: int = ctl._walls.assignments
	var sent: int = ctl._walls.owner_bytes
	ctl._walls.peak_assignment_usec = 0
	var frames: Array[int] = []
	var worst_at := 0
	var worst := 0
	while ctl.active() and ctl.fault.is_empty() and ctl.completed_intervals < from+turns_:
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append(now-last)
		if now-last>worst:
			worst=now-last
			worst_at=ctl.completed_intervals
		last=now
	var elapsed := last-begin
	if frames.is_empty(): return
	frames.sort()
	var obs := {"stage":label,"turns":ctl.completed_intervals-from,"elapsed_usec":elapsed,
		"turns_s":(ctl.completed_intervals-from)*1000000.0/elapsed,"frames":frames.size(),
		"p50":frames[frames.size()/2],"p95":frames[int((frames.size()-1)*0.95)],
		"p99":frames[int((frames.size()-1)*0.99)],"max":worst,"worst_turn":worst_at}
	obs["uploaded_bytes"]=tally()-prior
	obs["ownership_calls"] = ctl._walls.assignments-calls
	obs["ownership_bytes"] = ctl._walls.owner_bytes-sent
	obs["ownership_max_usec"] = ctl._walls.peak_assignment_usec
	print("TIMING ",obs)
	evidence.append(obs)
	report_frame()

func reset() -> bool:
	var old := host.get_instance_id()
	if not host.paused: ui.toggle_pause()
	if not check(ui.breakable.again(),"Again"): return false
	if not await until(func() -> bool: return is_instance_valid(current_scene) and current_scene.get_instance_id()!=old and current_scene.get("shared_workbench")!=null,"New Main"): return false
	host = current_scene
	ui = host.shared_workbench
	if not await until(func() -> bool: return installed() and ui.breakable.controls_ready(),"Stored start reinstalls"): return false
	ctl = host.workbench_mechanics
	if not check(loose()==0 and ctl.gave==0 and ui.applied.gen_places.places.edition==site,"Reset intact"): return false
	if site=="tower-xl":
		ui.navigator.set_compact(true)
		if not ui.workspace_layout.canvas_only: ui.workspace_layout.toggle_canvas()
		ui.set_camera(0)
		var view: Rect2i = CUT[site][2]
		ui._set_view(Vector2(view.position),view.size)
		for i: int in 6: await process_frame
		await capture("04-again")
		return check_sheets(false)
	return true

# Meridian XL, an authored pane visible through air and a spliced cable
# running past the transfer joint. Both planes sit on the same Play body.
# The bottom cable gland and the other tower must stay on their own sills.
const TRANSFER := [Vector2i(1821,530),Vector2i(2124,530),Vector2i(2469,530)]
const LOUNGE := Vector2i(1916,227)
const LEAD := Vector2i(2124,553)
const GLAND := Vector2i(2124,634)
const WING := Vector2i(3168,420)
# At the eastern splice the two lips can each have less than half of a
# four-cell fixing after the core breaks up. The jamb and cable must leave.
const SPLICE := Vector2i(2366,470)
const CABLE := Vector2i(2366,546)
func check_sheets(moving: bool) -> bool:
	var presenter: Control = ui.strata.presenter
	var grid: Image = ctl._walls._poster.get_image()
	var receipt := {"turn":ctl.completed_intervals,"falling":moving,"slots":[]}
	var beams := {}
	for point: Vector2i in [LOUNGE,LEAD,GLAND,WING,SPLICE,CABLE]+TRANSFER:
		var cell := grid.get_pixelv(point/4)
		var slot := cell.r8+cell.b8*256
		var moving_here: bool = moving and point not in [GLAND,WING]
		if point in TRANSFER: beams[slot] = true
		receipt.slots.append(slot)
		if not check((slot>0 and slot<65535) if moving_here else slot==0,"Owner at %s / slot %d" % [point,slot]): return false
		for id: String in ["effects","scripted"]:
			if id=="scripted" and point not in [LOUNGE,WING,SPLICE,CABLE]: continue
			if id=="effects" and point==CABLE: continue
			var sheet: Dictionary = presenter._worn[id]
			var original: Color = sheet.whole.get_pixelv(point)
			var fixed: Color = presenter._surfaces[id].cell_image.get_pixelv(point)
			if not check(original.r8+original.b8*256>0 and (fixed.r8+fixed.b8==0 if moving_here else fixed==original),"Fixed %s at %s" % [id,point]): return false
			if not moving_here: continue
			var linked := false
			for key: int in sheet.sections._members:
				var member: Dictionary = sheet.sections._members[key]
				if member.node.material.get_shader_parameter("slot")!=slot: continue
				var piece: Dictionary = ctl._overlay.layer._pieces[key]
				var source: Vector2 = Vector2(point)-member.origin
				var target: Vector2 = piece.caster.transform*source
				var wall: Vector2 = member.node.transform*(Vector2(point)-member.start)
				linked = member.node.region_rect.has_point(Vector2(point)) and target.is_equal_approx(wall) and wall.distance_to(Vector2(point))>0.5
				receipt[id+"_"+str(point)] = wall
			if not check(linked,"Same Play pose and %s at %s" % [id,point]): return false
	evidence.append(receipt)
	return check(beams.size()==(3 if moving else 1),"Transfer duct splits with all three truss segments")


func trace_lip(area: Rect2i) -> PackedInt32Array:
	var reply := {}
	var work: Dictionary = ui.paint_editor.art_context_capture(area,func(r: Dictionary) -> void: reply.merge(r))
	if not check(work.ok,"Read crater"): return PackedInt32Array()
	if not await until(func() -> bool: return not reply.is_empty(),"Read crater materials"): return PackedInt32Array()
	if not check(reply.status=="completed","Crater capture"): return PackedInt32Array()
	return reply.materials

func flow() -> bool:
	var tap: Vector2i = SPARK[site]
	var area := Rect2i(tap+Vector2i(101,187),Vector2i(250,150))
	ui.set_camera(0)
	ui._set_view(Vector2(tap-Vector2i(434,211)),Vector2i(1024,576))
	for i: int in 6: await process_frame
	await capture("02-standing")
	var before := await trace_lip(area)
	if not check(before.has(8),"Lava under the flume"): return false
	if not check(ui.paint_editor.commit_cells(PackedInt32Array([tap.x,tap.y,34]),"Spark"),"Spark on the contact"): return false
	if not await until(func() -> bool: return not ui.paint_editor.busy() and not ui.busy(),"Spark committed"): return false
	if not ui.toggle_pause(): return false
	for tick: int in [100,230,475,700]:
		if not await until(func() -> bool: return native_tick()>=tick,"Run discharge"): return false
		await capture("03-discharge-%03d"%tick)
	if not ui.toggle_pause(): return false
	if not await until(func() -> bool: return installed() and host.paused and host.simulation_worker.paint_state().get("paused",false),"Pause reaction"): return false
	var after := await trace_lip(area)
	evidence.append({"tap":tap,"area":area,"stone_before":before.count(13),"stone_after":after.count(13),"steam_after":after.count(22)})
	return check(after.count(13)>before.count(13),"Fresh stone on the melt")

func edit_room() -> bool:
	var recipe: Dictionary = ui.applied.gen_places.duplicate(true)
	ui.open_places()
	var form: Window = ui.places
	await process_frame
	if not check(form._keeping and form._survey.visible and form._room.item_count>0 and form.recipe()==recipe and form._thread==null,"Retain map and show assembly inventory"): return false
	var saved: int = form._room.item_count
	var role: String = str(form._rooms[saved/2][0])
	form._find.text = role
	form._find.text_changed.emit(role)
	if not check(form._room.item_count>0 and form._room.item_count<saved,"Filter original footprint"): return false
	await capture("01-survey",form)
	var area: Rect2i = form._room.get_selected_metadata()
	form._frame.pressed.emit()
	await process_frame
	if not check(not form.visible and ui.paint_editor.selection==area,"Select original footprint"): return false
	await capture("02-framed")
	var mark := area.get_center()
	var stamp := PackedInt32Array()
	for i: int in 8: stamp.append_array(PackedInt32Array([mark.x+i,mark.y,310 | (91 << 16)]))
	if not check(ui.paint_editor.commit_cells(stamp,"Patched blast laminate"),"Paint a new finish"): return false
	if not await until(func() -> bool: return installed() and not ui.paint_editor.busy(),"Stroke"): return false
	var serial: int = host._microscenario_request_serial
	ui._name.text = "survey-"+site
	if not check(ui.save_setup(),"Save "+site+" / "+str(ui.message)): return false
	if not check(ui.load_setup(),"Load "+site+" / "+str(ui.message)): return false
	if not await until(func() -> bool: return host._microscenario_request_serial!=serial and installed() and not ui.presenting,"Reopen"): return false
	if not check(ui.applied.gen_places==recipe,"Same edition after reopen"): return false
	ui.open_places()
	form = ui.places
	if not check(form._keeping and form._thread==null and form._room.item_count==saved,"Recovered inventory without replanning"): return false
	form._again.button_pressed = true
	if not await until(func() -> bool: return form._shown==form._wanted,"Explicit preview"): return false
	if not check(not form.get_ok_button().disabled and form._result.recipe==recipe,"Regenerate exact source / "+form._said.text): return false
	var source := Maps.read(site)
	if not check(form._result.play==source.cells,"Native replay matches packaged Play"): return false
	for id: String in ["scripted","effects","background"]:
		var flat := PackedInt32Array()
		for rect: Array in source.planes[id]: flat.append_array(PackedInt32Array(rect))
		if not check(form._result[id]==flat,"Retain "+id): return false
	form._again.button_pressed = false
	form.hide()
	form.confirmed.emit()
	var asked: Dictionary = ui.request_flatten()
	if not check(asked.get("status")!="refused","Read painted plane"): return false
	if not await until(func() -> bool: return not ui.is_flatten_pending(),"Paint record"): return false
	var cells: PackedByteArray = ui._material_baseline.cells
	var at: int = (mark.y*int(recipe.places.width)+mark.x)*3
	evidence.append({"space":role,"at":mark,"material":cells.decode_u16(at),"finish":cells[at+2]})
	await capture("03-reopen")
	return check(cells.decode_u16(at)==310 and cells[at+2]==91,"Coated edit survives preview and reopen")

# Two distant circuits on the same live World. Leave the central Spark
# contact alone. The large timing runs above deliberately omit readback.
func bypass() -> bool:
	if not check(site=="caldera-xl","The two relief circuits belong to Caldera XL"): return false
	var water := Rect2i(960,796,86,13)
	var runner := Rect2i(3440,1117,320,194)
	var stone := Rect2i(3620,1180,305,231)
	var before := [(await trace_lip(water)).count(3),(await trace_lip(runner)).count(8),(await trace_lip(stone)).count(13)]
	ui.set_camera(0)
	var erased := PackedInt32Array()
	for cap: Rect2i in [Rect2i(750,595,26,15),Rect2i(3454,1104,34,16)]:
		ui._set_view(Vector2(cap.position-Vector2i(240,165)),Vector2i(800,450))
		for i: int in 6: await process_frame
		await capture("02-plug-%d" % cap.position.x)
		for y: int in range(cap.position.y,cap.end.y):
			for x: int in range(cap.position.x,cap.end.x):
				erased.append_array(PackedInt32Array([x,y,0]))
	if not check(ui.paint_editor.commit_cells(erased,"Open relief circuits"),"Erase the plugs"): return false
	if not await until(func() -> bool: return not ui.paint_editor.busy() and not ui.busy(),"Commit the cuts"): return false
	if not ui.toggle_pause(): return false
	for tick: int in [180,460,780,1080]:
		if tick == 460: ui._set_view(Vector2(510,430),Vector2i(800,450))
		if tick == 1080: ui._set_view(Vector2(3214,939),Vector2i(800,450))
		if not await until(func() -> bool: return native_tick()>=tick,"Live transfer"): return false
		await capture("03-bypass-%04d" % tick)
	if not ui.toggle_pause(): return false
	if not await until(func() -> bool: return installed() and host.paused and host.simulation_worker.paint_state().get("paused",false),"Pause circuits"): return false
	var after := [(await trace_lip(water)).count(3),(await trace_lip(runner)).count(8),(await trace_lip(stone)).count(13)]
	evidence.append({"cells":["water admitted","lava in runner","stone at lip"],"before":before,"after":after})
	return check(after[0]>before[0] and after[1]>before[1] and after[2]>before[2],"Independent water, heat and stone / "+str(after))
