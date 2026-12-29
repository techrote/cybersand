extends "res://tests/test_workbench_session_lifetime.gd"

const GROUPS := [
	["scout","centipede","amphibian","mammoth"],
	["proteus","atlas","excavator","terraformer"],
	["front_loader","grading_dozer","precision_excavator","recovery_crawler"]
]

func exercise() -> bool:
	var models: Array = Catalog.ids(true)
	var use_trial := "--trial" in OS.get_cmdline_user_args()
	var drive := "--drive" in OS.get_cmdline_user_args()
	for group: Array in GROUPS:
		var doc: Dictionary = Setup.fresh(ui.applied.liquid_policy, Vector2i(1024,512))
		doc.edits.append([0,370,1024,32,Setup.WALL])
		for i: int in group.size():
			var model: String = "pixeltank_"+str(group[i])+"_virtual"
			check(model in models,"catalog "+model)
			var actor := Setup.instance(model,i+1,Vector2(104+i*244,321))
			actor.options.track_trial=use_trial
			doc.actors.append(actor)
		doc.next_id=group.size()+1
		doc.selected=1
		print("GROUP ",group," ",Setup.validate(doc))
		if not check(ui.apply(doc),"apply "+str(group)+" "+str(ui.message)):continue
		if not await until(paused_publication,"group ready"):return false
		if not check(ui.applied.actors[0].model==doc.actors[0].model,"admitted "+str(group)+" "+str(ui.message)):continue
		var cast:=identity()
		ui.set_camera(2)

		check(cast.bodies.size()==Catalog.resource_usage(doc.actors).bodies,"match real body cost")
		for body: Array in cast.bodies:check(body[4]==cast.space,"same space")
		if not check(ui.toggle_pause(),"start"):return false
		if not await advance("settle",74):return false
		for i: int in group.size():
			var id:=i+1
			var state:Dictionary=ui.actor_observation(id).get("pixeltanks",{})
			var pos:Vector2=ui.body_state(id).position
			print("FLEET ",group[i]," ",pos," contacts ",state.get("contact_count",-1)," ",state.get("equipment",{}).get("kind","-"))
			check(state.get("vehicle_id","")==group[i] and pos.y>321 and pos.y<370,"live rig "+str(group[i]))
			if not drive: continue
			if not check(ui.pilot_instance(id),"pilot"):return false
			if not await advance("transfer",4):return false
			var before: Dictionary = host.physical_actor_session.workbench_control(id)
			key(KEY_D,true)
			if not await advance("drive",72):return false
			var after: Dictionary = host.physical_actor_session.workbench_control(id)
			var drive_receipt := {"pilot":ui.pilot_id(),"focus":host._actor_window_has_focus(),
				"modal":ui.modal_input_blocked(),"rearm":host._actor_input_rearm,"key":Input.is_physical_key_pressed(KEY_D),
				"accepted":after.accepted-before.accepted,"rejected":after.rejected-before.rejected,
				"generation":after.generation,"lease":after.lease_remaining,"status":after.status}
			key(KEY_D,false)
			var dx:float=ui.body_state(id).position.x-pos.x
			key(KEY_S,true)
			if not await advance("brake",30):return false
			key(KEY_S,false)
			var brakes:Dictionary=ui.actor_observation(id).pixeltanks
			print("MOVE ",group[i]," dx ",dx," brake speed ",brakes.chassis_speed)
			evidence.append({"vehicle":group[i],"trial":use_trial,"dx":dx,"brake_speed":brakes.chassis_speed,"command":drive_receipt})
			check(dx>1.0,"drive "+str(group[i]))
			check(drive_receipt.pilot==id and drive_receipt.accepted>0,"drive admitted to current pilot "+str(group[i])+" "+str(drive_receipt))

		if not check(ui.toggle_pause(),"stop"):return false
		if not await until(paused_publication,"group paused"):return false
		check(cast==identity(),"roster unchanged")
		await capture("group-"+str(group[0]))
	return true
