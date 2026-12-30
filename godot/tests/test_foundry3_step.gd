extends "res://tests/test_foundry3.gd"
## Two independent STEP presses. A patched corner follows PC0 away and back.


func _initialize() -> void:
	if not install(2,false,"foundry3"):
		quit(1)
		return
	for x in [550,581]:
		world.emit_disc(x,197,2,0)
	# Enable the previously dark top right pixel of PC0.
	world.emit_disc(242,1214,0,294)
	var patched: Array = BADGES[0].duplicate()
	patched[0] |= 1
	var issues := []
	var was_high := false
	for t in range(1,17801):
		match t:
			2200,10000: world.emit_disc(581,197,2,16)
			9760: world.emit_disc(581,197,2,0)
		advance(1)
		var high := level(767,1036)>=240
		if high and not was_high:
			issues.append(issue())
			print("Manual WR ",t," ",issues.back())
		was_high=high
		if t in [2100,9600,17800]:
			print("Manual t=",t," PC=",pc()," RAM=",mem()," pixels=",badge())
			require(badge()==(BADGES[1] if t==9600 else patched),"Only PC0 shows the patched pixel")
			match t:
				2100: require(issues.is_empty() and mem()==[0,0,0,0] and pc()==0,"Dark clock")
				9600: require(issues==[ADD] and mem()==[1,0,0,0] and pc()==1,"One step while held")
				17800: require(issues==[ADD,LOAD] and mem()==[1,6,0,0] and pc()==0,"Dry rearm and second step")
	print("FOUNDRY III manual errors ",errors)
	quit(1 if errors else 0)
