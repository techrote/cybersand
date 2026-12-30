extends "res://tests/test_cableworks_play.gd"

# -- --map=cableworks --desk --lighting --cable-desk
# Place a shelf and catch its projecting end using normal tool and rope inputs.
const Tools = preload("res://scripts/cableworks_tools.gd")
var samples := {}
var previewed := false
var saw_bank := false
var rejected := false
var attached := false
var clean := false
var pilot_charge := 0.0

func exercise() -> void:
	for step: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		for shape in Tools.BRACES.size():
			var cells := {}
			for rect: Rect2i in Tools.footprint(Vector2i.ZERO,step,shape):
				for x in range(rect.position.x,rect.end.x):
					for y in range(rect.position.y,rect.end.y): cells[Vector2i(x,y)] = true
			check(cells.size() == (36 if shape == 1 else 72) and cells.has(Vector2i.ZERO),"bounded connected footprint")
	controller.turn_finished.connect(place)
	if host.paused: bench.toggle_pause()
	await until(func() -> bool: return turn >= 77 or not controller.active(),"projecting catch",40000)
	controller.turn_finished.disconnect(place)
	check(controller.active() and rig.fault.is_empty(),"active Play owner")
	check(previewed and rejected and saw_bank,"clear, occupied and banked previews")
	check(clean,"optional guide disabled")
	check(cargo.stock[4] == 9 and cargo.history.size() == 1 and cargo.history[0].count == 72,"only accepted brace debited")
	check(attached,"real catch on the projecting end")
	print("BRACE ",samples," ",cargo.history)

func place() -> void:
	turn += 1
	var tool := Tools.BOUNCE if turn < 7 else Tools.BEAM
	var style := 1 if turn < 17 else 3
	var v: Dictionary = rig.observation()
	var guide: Dictionary = cargo.preview
	if turn == 5:
		saw_bank = guide.has("paths") and guide.paths[0].size() > 3
		capture("brace-bank")
	if turn == 11:
		pilot_charge = session._equipment[0].charge
		samples["occupied"] = guide.duplicate()
	if turn == 16:
		rejected = not str(guide.get("reason","")).is_empty() and cargo.stock[4] == 10 and session._equipment[0].charge >= pilot_charge
	if turn == 22:
		previewed = guide.get("rects",[]).size() == 2 and guide.reason.is_empty() and cargo.status().contains("Clear footprint")
		samples["shelf"] = guide.duplicate()
		capture("brace-guide")
	if turn == 28: clean = guide.is_empty()
	if v.rope_attached and v.tension>0 and v.anchor.x>156 and v.anchor.y>161 and not attached:
		attached = true
		samples["caught"] = v.anchor
		capture("brace-hold")
	if turn >= 35: tool = Tools.SEED
	var target := Vector2(145.5,158) if turn < 35 else Vector2(161,162)
	if turn < 17: target = v.centre+Vector2.DOWN*30
	host.command = {"aim":v.centre.direction_to(target),"cw_tool":tool,"cw_brace":style,
		"cw_guide":turn<24 or turn>29,"tool":turn in [12,31],"primary":turn>=39 and turn<64,"reel":1.0}
	bench.cableworks.tool = tool
	bench.cableworks.brace = style
