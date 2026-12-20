extends "res://tests/probe_object_shard_p1_rubble.gd"

# Read only. Retain the complete release roster before and after each owner commit.
func _observe(phase: String) -> void:
	super._observe(phase)
	# The first segment of a new tick follows a World update. Comparing
	# against the last native receipt would attribute gravity to a packing step.
	if witness_on and phase == "solver" and config.has("trace_rubble_region"):
		var before: Array = []
		for mc: Dictionary in workshop._owner.m5_presentation_status(true).get("motion",[]):
			before.append([int(mc.position[0]),int(mc.position[1]),mc.velocity_q,
				str(mc.serial),null,mc.subcell_position_q])
		witness[-1]["before_motion"] = before
	if not witness_on or phase != "native":
		return
	var all_cells: Array = []
	for mc: Dictionary in workshop._owner.m5_presentation_status(true).get("motion",[]):
		var p:=Vector2i(int(mc.position[0]),int(mc.position[1]))
		var cell: Dictionary=workshop._world.object_shard_inspect_cell(p)
		all_cells.append([int(mc.serial),p.x,p.y,int(mc.material),str(cell.get("owner","")),int(cell.get("material",-1))])
	witness[-1]["custody"]=all_cells
	witness[-1]["receipt_reason"]=str(workshop._owner._last_native_receipt.get("reason",""))
