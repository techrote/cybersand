extends Control

## How much liquid was in each watched place along a try: A whole, B broken, one colour a place, and
## a tick where something was done. What was counted on the way, never what was worked out.
const INKS := [Color("8fc8ff"),Color("ffcb80"),Color("86e08a"),Color("e58cff")]
var variants: RefCounted


func refresh() -> void:
	var any := false
	for slot: String in ["A","B"]: any = any or not _told(slot).get("watch",[]).is_empty()
	visible = any
	custom_minimum_size.y = 74 if any else 0
	tooltip_text = "Liquid in the watched places, step by step. A is the whole line, B the broken one. Ticks are where something was done."
	queue_redraw()


func _told(slot: String) -> Dictionary: return variants.slots[slot].get("seen",{}).get("told",{}) if variants.ours(slot) else {}


func _draw() -> void:
	var area := Rect2(Vector2(2,2),size-Vector2(4,14))
	draw_rect(area,Color(0.05,0.08,0.11))
	var long := 60.0
	for slot: String in ["A","B"]: long = maxf(long,float(_told(slot).get("turns",0)))
	for slot: String in ["A","B"]:
		var told := _told(slot)
		for i: int in told.get("watch",[]).size():
			var row: Dictionary = told.watch[i]
			var most := maxf(1.0,float(row.of))
			var line := PackedVector2Array()
			for p: Array in row.line: line.append(area.position+Vector2(float(p[0])/long*area.size.x,(1.0-float(p[1])/most)*area.size.y))
			if line.size() < 2: continue
			if slot == "A": draw_polyline(line,INKS[i%INKS.size()],1.5)
			else: for k: int in line.size()-1: draw_dashed_line(line[k],line[k+1],INKS[i%INKS.size()],1.5,4.0)
		for act: Dictionary in told.get("acts",[]):
			if act.what not in ["done","partly"]: continue
			var x := area.position.x+float(act.turn)/long*area.size.x
			draw_line(Vector2(x,area.end.y),Vector2(x,area.end.y+(5.0 if slot == "A" else 9.0)),Color("70e5cf"),1.0)
	var font := get_theme_default_font()
	draw_string(font,Vector2(area.position.x,size.y-1),"0",HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color("7fa3b5"))
	draw_string(font,Vector2(area.end.x-40,size.y-1),"%d steps" % int(long),HORIZONTAL_ALIGNMENT_RIGHT,40,9,Color("7fa3b5"))
