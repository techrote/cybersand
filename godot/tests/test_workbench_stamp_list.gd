extends SceneTree
# Checking a whole list of stamps must give the answer that checking each one gives.
const Setup = preload("res://scripts/workbench_setup.gd")

func _init() -> void:
	var size := Vector2i(640,360)
	var good := [[0,0,640,360,1],[639,359,1,1,3],[10.0,20.0,30.0,40.0,53.0],[5,5,2,3],[600,300,24,53]]
	var odd := [[0,0,641,1,1],[1,0,640,1,1],[-1,0,2,2,1],[0,0,0,1,1],[0,0,1,361,1],[0,360,1,1,1],[0.5,0,1,1,1],[0,0,1,1,1.5],[0,0,1,1,-1],
		[0,0,1,1,70000],[1,0,9223372036854775807,1,1],[0,1,1,9223372036854775807,1],[0,0,1,1,255],[0,0,1,1],[5,5,25,1],[0,0,1],[],[NAN,0,1,1,1],[0,INF,1,1,1],["0",0,1,1,1],[0,0,1,1,null],[true,0,1,1,1],[0,0,1,1,1,1],null,"box",7]
	var wrong := []
	if not Setup._stamps_valid([],size) or not Setup._stamps_valid(good,size): wrong.append("good list")
	for stamp: Variant in good+odd:
		var one: bool = Setup._stamp_valid(stamp,size)
		var box: bool = stamp is Array and stamp.size() == 5
		# First in the list, and again after its material has become a known one.
		for list: Array in [[stamp],[[0,0,1,1,1],[0,0,1,1,53.0],stamp]]:
			if Setup._stamps_valid(list,size) != one or Setup._stamps_valid(list,size,true) != (one and box): wrong.append(stamp)
	if not wrong.is_empty(): push_error("Stamp list differs: "+str(wrong))
	print("STAMP_LIST ",good.size()+odd.size()," stamps, differing ",wrong.size())
	quit(0 if wrong.is_empty() else 1)
