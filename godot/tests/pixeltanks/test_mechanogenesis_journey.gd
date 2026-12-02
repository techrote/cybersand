extends SceneTree

# Actual ordinary Expedition travel, bounded strut commands and successive real
# terrain-winch recoveries. No terrain editing, synthetic contacts or pose edits.
const Runtime=preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Definitions=preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Persistence=preload("res://scripts/pixeltanks/pixeltanks_persistence.gd")
const DT:float=1.0/60.0
var checks:int=0
var failures:Array[String]=[]
var steps:int=0
var relocated:int=0
var maximum_examined:int=0
var maximum_queries:int=0
var maximum_history:int=0
var maximum_history_bytes:int=0
var maximum_pitch:float=0.0
var supported:Dictionary={}
var regions:Dictionary={}
var samples:Array=[]
var recoveries:Array=[]
var transaction_failure:String=""

func _initialize()->void: call_deferred("_run")

func check(value:bool,label:String)->void:
	checks+=1
	if not value:
		failures.append(label)
		push_error(label)

func _source()->Dictionary:
	var paths:Array[String]=["scripts/pixeltanks/pixeltanks_vehicle.gd","scripts/pixeltanks/pixeltanks_vehicle_definition.gd","scripts/pixeltanks/pixeltanks_runtime.gd","scripts/pixeltanks/pixeltanks_metrics.gd","scripts/pixeltanks/pixeltanks_persistence.gd","scripts/pixeltanks/pixeltanks_terrain.gd","scripts/pixeltanks/pixeltanks_equipment.gd","scripts/pixeltanks/pixeltanks_worlds.gd","scripts/pixeltanks/pixeltanks_expedition.gd","scripts/machinery_lab/equipment.gd","scripts/machinery_lab/machinery_runtime.gd","track_lab/models/raycast_track.gd","tests/pixeltanks/test_mechanogenesis_journey.gd"]
	if OS.get_name()=="Windows":
		paths.append_array(["addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll","addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"])
	elif OS.get_name()=="Linux":
		paths.append_array(["addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so","addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"])
	var result:Dictionary={}
	for path:String in paths: result[path]=FileAccess.get_sha256("res://"+path)
	return result

func _advance(runtime:Node,controls:Dictionary)->Dictionary:
	var before:int=runtime.tick
	var physics_before:int=runtime.bridge.manual_step_count()
	var state:Dictionary=runtime.step(controls,true)
	steps+=runtime.tick-before
	var soil:Dictionary=state.material.get("terramechanics",{})
	if runtime.failed or runtime.tick!=before+1 or int(state.native_tick)!=runtime.tick or runtime.bridge.manual_step_count()!=physics_before+1:
		transaction_failure="one complete native/Rapier/semantic turn: "+runtime.last_error
	elif not bool(soil.get("ok",false)) or int(soil.get("tick",-1))!=before:
		transaction_failure="native soil receipt missing from exact completed turn"
	elif int(soil.get("lost_cells",-1))!=0 or int(soil.get("removed_cells",-1))!=int(soil.get("deposited_cells",-2)):
		transaction_failure="native relocated quantity is not conserved"
	elif int(soil.get("removed_cells",99))>48 or int(soil.get("examined_cells",99999))>24576 or int(soil.get("recovery_protection_violations",1))!=0:
		transaction_failure="native move/examination/recovery-protection bound exceeded"
	for row:Dictionary in runtime.vehicle.raycast_contact_rows():
		if absf(float(row.traction_applied))>float(row.terrain_mu)*float(row.normal_load)+.0001:
			transaction_failure="station friction capacity exceeded"
		if not bool(row.contact) and (not is_zero_approx(float(row.normal_load)) or not is_zero_approx(float(row.traction_applied))):
			transaction_failure="missing contact supplied force"
	if int(state.vehicle.native_contact_queries)>20:
		transaction_failure="four-station bounded native probe count exceeded"
	if not is_equal_approx(float(state.vehicle.mass),3.0):
		transaction_failure="unloaded Scout assembly mass changed"
	var recovery:Dictionary=state.equipment.recovery
	var effort:Dictionary=recovery.get("step",{})
	if float(effort.get("applied_tension",0.0))>float(recovery.limits.max_force)+.001 or float(effort.get("motor_power",0.0))>float(recovery.limits.max_motor_power)+.01:
		transaction_failure="actual tether force or powered-reel rating exceeded"
	relocated+=int(soil.get("removed_cells",0))
	maximum_examined=maxi(maximum_examined,int(soil.get("examined_cells",0)))
	maximum_queries=maxi(maximum_queries,int(state.vehicle.native_contact_queries))
	maximum_history=maxi(maximum_history,int(soil.get("history_count",0)))
	maximum_history_bytes=maxi(maximum_history_bytes,int(soil.get("history_storage_bytes",0)))
	maximum_pitch=maxf(maximum_pitch,absf(float(state.vehicle.rotation)))
	regions[int(floorf(float(state.position.x)/256.0))]=true
	for contact:Dictionary in state.vehicle.wheels:
		if bool(contact.get("supported",contact.get("contact",false))):
			var material:int=int(contact.get("material_id",-1))
			supported[material]=int(supported.get(material,0))+1
	return state

func _sample(state:Dictionary)->void:
	var row:Dictionary={"tick":state.tick,"position":state.position,"pitch":state.vehicle.rotation,"speed":state.vehicle.get("travel_speed",0.0),"traction":state.vehicle.get("traction_force_model",0.0),"normal_load":state.vehicle.normal_load_estimate,"contacts":state.vehicle.wheels,"soil":state.material.terramechanics,"tether":state.equipment.tether}
	samples.append(row)
	print("JOURNEY_PROGRESS "+JSON.stringify({"tick":state.tick,"position":state.position,"moves":relocated,"history":maximum_history,"tether":state.equipment.tether}))

func _collect_mechanics(node:Node,identities:Array[int])->void:
	if node is RigidBody2D or node is Joint2D: identities.append(node.get_instance_id())
	for child:Node in node.get_children(): _collect_mechanics(child,identities)

func _retired(identities:Array[int])->bool:
	for identity:int in identities:
		if is_instance_id_valid(identity): return false
	return true

func _run()->void:
	check(ClassDB.class_exists("RapierPhysicsServer2D") and ClassDB.class_exists("CyberNativeCellWorld"),"journey requires the selected real native and Rapier owners")
	var source_before:Dictionary=_source()
	var original_children:int=root.get_child_count()
	var runtime:Node=Runtime.new()
	root.add_child(runtime)
	var configured:bool=runtime.configure({"definition":Definitions.entry("scout","raycast_virtual"),"environment":"expedition","extent":Vector2i(8192,1024),"workers":1})
	check(configured,"ordinary 8192 by 1024 Expedition configures")
	if not configured:
		print(runtime.last_error)
		runtime.free()
		quit(1)
		return
	var state:Dictionary=runtime.observation()
	var origin:Vector2=state.position
	var furthest:float=origin.x
	var advance_mark:float=origin.x
	var stalled:int=0
	var last_attachment:int=-1000
	var active_recovery:int=-1
	var failed_attachment_attempts:int=0
	for turn:int in range(12000):
		var position:Vector2=state.position
		var pump:bool=(position.x>=320.0 and position.x<500.0) or (position.x>=2300.0 and position.x<3000.0)
		# Use the owner's Precision setting on the disturbed depot apron.
		var controls:Dictionary={"drive":(0.25 if position.x<300.0 else 1.0) if turn>=90 else 0.0,"brake":turn<90,"pump":pump}
		var attached:bool=bool(state.equipment.tether.get("active",false))
		var attempted:bool=false
		var release_requested:bool=false
		var recovery_zone:bool=(position.x>2300.0 and position.x<2460.0) or (position.x>2600.0 and position.x<2980.0)
		if recovery_zone and stalled>120 and not attached and turn-last_attachment>120:
			controls["winch"]=true
			controls["aim"]=Vector2(1.0,.35) if position.x<2600.0 else Vector2(1.0,-.25)
			last_attachment=turn
			attempted=true
		if attached:
			controls["reel"]=1.0
			if (position.x<2600.0 and position.x>2480.0) or (position.x>=2600.0 and position.x>Vector2(state.equipment.tether.point).x-35.0):
				controls["winch"]=true
				release_requested=true
		state=_advance(runtime,controls)
		if not transaction_failure.is_empty(): break
		var now_attached:bool=bool(state.equipment.tether.get("active",false))
		if attempted and now_attached:
			active_recovery=recoveries.size()
			recoveries.append({"start_tick":runtime.tick,"start_position":position,"aim":controls.aim,"anchor":state.equipment.tether.point,"initial_length":state.equipment.tether.length,"limits":state.equipment.recovery.limits,"turns":0,"peak_force":0.0,"peak_motor_power":0.0,"released":false})
		elif attempted: failed_attachment_attempts+=1
		if active_recovery>=0:
			var effort:Dictionary=state.equipment.recovery.get("step",{})
			var record:Dictionary=recoveries[active_recovery]
			record.turns+=1
			record.peak_force=maxf(float(record.peak_force),float(effort.get("applied_tension",0.0)))
			record.peak_motor_power=maxf(float(record.peak_motor_power),float(effort.get("motor_power",0.0)))
			if release_requested and not now_attached:
				record["released"]=true
				record["finish_tick"]=runtime.tick
				record["finish_position"]=state.position
				active_recovery=-1
		furthest=maxf(furthest,float(state.position.x))
		if float(state.position.x)>advance_mark+1.0:
			advance_mark=state.position.x
			stalled=0
		else: stalled+=1
		if turn%600==0 or float(state.position.x)>3600.0:
			_sample(state)
			await process_frame
		if stalled>=1200 or float(state.position.x)>3600.0: break
	check(transaction_failure.is_empty(),"every requested journey turn conserves native matter and bounded real physical effort: "+transaction_failure)
	check(float(state.position.x)>3600.0 and float(state.position.x)-origin.x>3400.0,"continuous ordinary Scout traversal reaches the far rocky ridge")
	check(regions.size()>=14,"continuous traversal crosses at least thirteen former 256-cell region boundaries")
	check(relocated>1000 and maximum_history>2000 and maximum_history<=16384,"long route retains bounded sparse soil history and actual conservative displacement")
	check(int(supported.get(56,0))>0 and int(supported.get(2,0))>0 and int(supported.get(13,0))>0 and int(supported.get(39,0))>0,"actual contacts encounter PackedEarth Sand Stone and sandstone bedrock")
	check(recoveries.size()>=2 and active_recovery<0,"successive real terrain recoveries complete and release")
	for i:int in range(recoveries.size()):
		var recovery:Dictionary=recoveries[i]
		check(bool(recovery.released) and Vector2(recovery.get("finish_position",Vector2.ZERO)).x-Vector2(recovery.start_position).x>60.0,"terrain winch "+str(i)+" physically advances its machine before release")
		check(float(recovery.peak_force)>1.0 and float(recovery.peak_motor_power)>1.0,"terrain winch "+str(i)+" uses actual finite force and powered reeling")
		check(Vector2(recovery.anchor).distance_to(Vector2(recovery.start_position))<205.0,"terrain winch "+str(i)+" uses actual bounded forward attachment reach")
	var arrival:Dictionary={"tick":runtime.tick,"position":state.position,"furthest_x":furthest,"native_receipt":state.material.terramechanics}
	var continuity:Dictionary={"attempted":false}
	if failures.is_empty():
		for turn:int in range(180):
			state=_advance(runtime,{"brake":true})
			if not transaction_failure.is_empty(): break
		runtime.set_paused(true)
		var saved:Dictionary=runtime.capture_state()
		check(bool(saved.get("ok",false)),"far-route native and mechanical continuation captures")
		if bool(saved.get("ok",false)):
			var save_path:String=OS.get_environment("CYBERSAND_MECHANOGENESIS_JOURNEY_SAVE")
			var file_receipt:Dictionary={}
			if not save_path.is_empty():
				file_receipt=Persistence.save(runtime,save_path)
				check(bool(file_receipt.get("ok",false)),"ordinary far-route continuation file saves and reads back")
			var old_mechanics:Array[int]=[]
			_collect_mechanics(runtime,old_mechanics)
			var old_world:int=runtime.world.get_instance_id()
			var before:Dictionary=runtime.observation()
			var restored:bool=runtime.restore_state(saved)
			check(restored,"far-route semantic continuation reconstructs")
			continuity={"attempted":true,"restored":restored,"saved_tick":saved.tick,"native_bytes":PackedByteArray(saved.native).size(),"soil_bytes":PackedByteArray(saved.terramechanics).size()}
			if not file_receipt.is_empty(): continuity["file"]=file_receipt
			if restored:
				var reopened:Dictionary=runtime.capture_state()
				var after:Dictionary=runtime.observation()
				continuity["position_error"]=Vector2(before.position).distance_to(Vector2(after.position))
				continuity["velocity_error"]=Vector2(before.vehicle.linear_velocity).distance_to(Vector2(after.vehicle.linear_velocity))
				continuity["soil_equal"]=saved.terramechanics==reopened.terramechanics
				continuity["native_equal"]=saved.native==reopened.native
				check(bool(continuity.soil_equal) and bool(continuity.native_equal),"full native matter and sparse soil history survive far-route reconstruction exactly")
				check(float(continuity.position_error)<.001 and float(continuity.velocity_error)<.001 and runtime.tick==int(saved.tick),"far-route semantic pose motion and turn identity survive reconstruction")
				check(_retired(old_mechanics) and not is_instance_id_valid(old_world),"successful reconstruction retires every previous mechanical and native owner")
				await process_frame
				# A synchronous backend observation alone misses construction
				# transforms overwriting restored poses on the next tree flush.
				# Always compare with the actual saved far-route origin.
				var resumed_origin:Vector2=before.position
				var after_frame:Dictionary=runtime.observation()
				continuity["post_frame_position_error"]=resumed_origin.distance_to(Vector2(after_frame.position))
				continuity["post_frame_velocity_error"]=Vector2(before.vehicle.linear_velocity).distance_to(Vector2(after_frame.vehicle.linear_velocity))
				check(float(continuity.post_frame_position_error)<.001 and float(continuity.post_frame_velocity_error)<.001,"far-route pose and motion survive the actual scene-frame boundary")
				for turn:int in range(180):
					state=_advance(runtime,{"drive":.5})
					if turn==0:
						continuity["first_step_distance"]=resumed_origin.distance_to(Vector2(state.position))
						check(float(continuity.first_step_distance)<2.0 and float(state.position.x)>3500.0,"first reconstructed physical turn starts at the saved far-route pose")
					if not transaction_failure.is_empty(): break
				continuity["resumed_distance"]=float(state.position.x)-resumed_origin.x
				check(transaction_failure.is_empty() and float(continuity.resumed_distance)>40.0 and float(continuity.resumed_distance)<80.0,"reconstructed machine resumes actual coupled exploration without pose edits")
	check(transaction_failure.is_empty(),"continuation keeps exact coupled progress and conservative bounded transactions")
	var final_state:Dictionary=runtime.observation()
	var mechanics:Array[int]=[]
	_collect_mechanics(runtime,mechanics)
	var native_identity:int=runtime.world.get_instance_id()
	runtime.close()
	runtime.free()
	check(_retired(mechanics) and not is_instance_id_valid(native_identity) and root.get_child_count()==original_children,"journey retires every actual body joint and native World")
	var source_after:Dictionary=_source()
	check(source_before==source_after,"journey runtime source remains unchanged throughout qualification")
	var report:Dictionary={"schema_version":1,"checks":checks,"failures":failures,"godot":Engine.get_version_info(),"platform":OS.get_name(),"source_files_sha256":source_before,"source_stable":source_before==source_after,"coupled_steps":steps,"extent":[8192,1024],"origin":origin,"arrival":arrival,"finish":final_state.position,"relocated_cells":relocated,"maximum_examined":maximum_examined,"maximum_queries":maximum_queries,"maximum_history":maximum_history,"maximum_history_bytes":maximum_history_bytes,"maximum_pitch":maximum_pitch,"supported_materials":supported,"visited_256_cell_columns":regions.keys(),"recoveries":recoveries,"failed_attachment_attempts":failed_attachment_attempts,"continuity":continuity,"samples":samples,"physical_owner_acceptance":false,"scope":"Continuous 3440-cell ordinary Expedition journey, 25% Precision departure through x300, bounded Pump and successive actual terrain-winch recoveries, far-route semantic continuation. No terrain or admitted-body pose edits. Full 8192-cell completion is not claimed."}
	var output:String=OS.get_environment("CYBERSAND_MECHANOGENESIS_JOURNEY_REPORT")
	if not output.is_empty():
		var file:FileAccess=FileAccess.open(output,FileAccess.WRITE)
		check(file!=null,"journey receipt opens")
		if file!=null:
			report.checks=checks
			file.store_string(JSON.stringify(report,"\t")+"\n")
			file.close()
	print("MECHANOGENESIS_JOURNEY "+JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
