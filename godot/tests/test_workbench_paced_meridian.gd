extends "res://tests/test_workbench_session_lifetime.gd"

# Use the same authored gates as Meridian's Fieldwork strip. Open Prism
# first and leave it in flight while Highwater runs on the other side of
# Signal Reach. A completed Highwater survey alone cannot prove the scope.
const PRISM := 6
const HIGHWATER := 2
const COLUMN := Rect2i(6507,190,176,250)
const BASIN := Rect2i(3136,0,1280,512)
var meter := preload("res://tests/workbench_pace_meter.gd").new()
var owners := {}
var scoped := false


func exercise() -> bool:
	if not check(ui.wideworld.create(true,true,true),"Create Meridian / "+ui.message): return false
	if not await until(func() -> bool: return paused_publication() and ui.fieldwork.visible and ui.simulation_scope.basin,"Meridian installed"): return false
	if not check(ui.fieldwork.rows.size()==8 and ui.applied.actors.size()==3,"eight surveys and three actors"): return false
	owners = identity()
	if not await meter.start(host,ui,"meridian"): return false
	scoped = ui.simulation_scope.mode != "whole"
	var done := await _itinerary()
	meter.stop()
	return done


func _itinerary() -> bool:
	if not await _survey(PRISM,"quiet",false,180): return false
	var sealed := await _column("sealed")
	if sealed.is_empty() or not check(sealed.water>0 and sealed.below==0,"Water above a dry Prism cavern"): return false
	if not await _survey(PRISM,"release",true,30): return false
	var moving := await _column("leaving")
	if moving.is_empty() or not check(moving.below>0 and moving.digest!=sealed.digest,"Prism flowing before departure"): return false
	if not await _survey(HIGHWATER,"district",true,180): return false
	var remote := await _column("away")
	if remote.is_empty(): return false
	check(remote.tick>moving.tick and (remote.digest==moving.digest)==scoped,
		"Prism IDs stay fixed outside the active regions" if scoped else "Whole continues the unseen spill")
	if not await _survey(PRISM,"reentry",false,180): return false
	var back := await _column("returned")
	if back.is_empty(): return false
	return check(back.tick>remote.tick and back.digest!=remote.digest and back.lower>0,
		"Water reaches the lower cavern and the crop advances on return")


func _survey(stop: int, label: String, cut: bool, ticks: int) -> bool:
	var field: Control = ui.fieldwork
	if not check(ui.wideworld.visit(stop) and field.locate(),"Frame "+label): return false
	# Until P keeps the end point under the same published-tick control
	# for the short release and the full survey. No artificial stepping.
	field.duration.select(field.duration.get_item_index(0))
	for i: int in 4: await process_frame
	var index: int = field.current
	if not check(index==(6 if stop==PRISM else 3) and field.begin(cut),"Fieldwork "+label+" / "+ui.message): return false
	if not await until(func() -> bool: return field._phase in ["running",""],label+" starts"): return false
	if not check(field._phase=="running" and not host.paused,label+" / "+field.status.text): return false
	var first: int = field._baseline.tick
	meter.mark(label)
	var advanced := await until(func() -> bool: return native_tick()-first>=ticks or host.paused,label+" running")
	var paused: bool = advanced and not host.paused and ui.toggle_pause()
	meter.mark("paused")
	if not check(paused,label+" pause"): return false
	if not await until(func() -> bool: return field._phase.is_empty() and paused_publication() and not ui.paint_editor.art_context_state().busy,label+" readback"): return false
	var result: Dictionary = field.results.get(index,{})
	var ack: Dictionary = host.simulation_worker.workbench_scope_status()
	evidence.append({"window":label,"survey":result,"scope":ack,"camera":host.camera_origin,"view":host.current_view_size})
	if not check(not result.is_empty() and result.from.tick==first and result.to.tick==native_tick() and result.steps>=ticks
			and (result.gate_changed>0)==cut and identity()==owners,label+" / "+field.status.text): return false
	if stop==HIGHWATER: check(result.passed and result.delta>0,"Actual Highwater spill while away")
	if not check(ui.simulation_scope.acknowledged(host,ack,false) and ack.fallback.is_empty()
			and ack.independent==scoped,label+" scope acknowledgement"): return false
	if not scoped: return check(ack.active_cells==8192*512,"Whole active / "+label)
	var basin_live := false
	for rect: Rect2i in ack.regions:
		if rect.encloses(BASIN): basin_live = true
		if stop==HIGHWATER and rect.intersects(COLUMN): return check(false,"Prism included while away")
	return check(basin_live and (stop!=PRISM or ack.requested.encloses(COLUMN)),"Camera plus basin / "+label)


func _column(label: String) -> Dictionary:
	# Read only at a paused publication, outside the metered windows.
	# A dry/wet material ID does not measure fractional liquid mass.
	var source: Dictionary = ui.paint_editor.art_context_state().source
	var receipt := {}
	var request: Dictionary = ui.paint_editor.art_context_capture(COLUMN,func(row: Dictionary) -> void: receipt.merge(row))
	if not check(request.ok,label+" read / "+str(request.get("error",""))): return {}
	if not await until(func() -> bool: return not receipt.is_empty(),label+" column"): return {}
	var cells: PackedInt32Array = receipt.get("materials",PackedInt32Array())
	if not check(receipt.status=="completed" and receipt.source==source and source.generation==owners.generation
			and source.tick==native_tick() and receipt.region==COLUMN and cells.size()==COLUMN.get_area(),label+" native crop"): return {}
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(cells.to_byte_array())
	var row := {"prism":label,"source":source,"tick":source.tick,"region":COLUMN,"digest":digest.finish().hex_encode(),
		"water":cells.count(Setup.WATER),"below":cells.slice((262-COLUMN.position.y)*COLUMN.size.x).count(Setup.WATER),
		"lower":cells.slice((350-COLUMN.position.y)*COLUMN.size.x).count(Setup.WATER)}
	evidence.append(row)
	print("PRISM ",row)
	await capture("prism-"+label)
	return row
